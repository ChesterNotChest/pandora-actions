import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pandora_actions/core/auth/auth_repository.dart';
import 'package:pandora_actions/core/auth/auth_session.dart';
import 'package:pandora_actions/core/auth/session_user.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/runtime/client_endpoint.dart';
import 'package:pandora_actions/core/runtime/runtime_scope.dart';
import 'package:pandora_actions/field/features/notifications/notification_pages.dart';
import 'package:pandora_actions/field/field_app.dart';
import 'package:pandora_actions/field/features/notifications/background/background_notification_poller.dart';
import 'package:pandora_actions/field/features/notifications/background/background_notification_session.dart';
import 'package:pandora_actions/field/features/notifications/background/background_notification_state_store.dart';
import 'package:pandora_actions/field/features/notifications/background/background_notification_workmanager.dart';
import 'package:pandora_actions/field/features/notifications/notification_repository.dart';
import 'package:pandora_actions/field/navigation/field_routes.dart';

import '../../../core/auth/in_memory_session_store.dart';
import '../../navigation/support/field_auth_harness.dart';
import 'background_test_support.dart';

const String _base = 'https://api.test.local';
const String _oldToken = 'old-token';
const String _newToken = 'new-token';

class _HttpRig {
  _HttpRig({
    this.notificationsRefresh401 = false,
    this.tlsFailure = false,
    this.retryForbidden = false,
  });

  final bool notificationsRefresh401;
  final bool tlsFailure;
  final bool retryForbidden;
  final List<http.Request> requests = <http.Request>[];
  final InMemorySessionStore store = InMemorySessionStore();
  late final AuthSession session = AuthSession(
    endpoint: ClientEndpoint.field,
    token: _oldToken,
    refreshToken: 'refresh-token',
    user: const SessionUser(
      id: '7',
      username: 'zhangsan',
      displayName: '张三',
      positionName: '员工',
    ),
    issuedAt: DateTime.utc(2026, 12, 5, 1),
    expiresAt: DateTime.utc(2026, 12, 5, 3),
  );
  late final http.Client client = MockClient(_handle);
  bool _refreshed = false;

  Future<void> init() => store.write(ClientEndpoint.field, session);

  BackgroundNotificationSession newSession({int generation = 1}) =>
      BackgroundNotificationSession(
        apiBaseUrl: Uri.parse(_base),
        ownerUserId: '7',
        enableGeneration: generation,
        initialSession: session,
        store: store,
        httpClient: client,
      );

  Future<http.Response> _handle(http.Request request) async {
    requests.add(request);
    if (tlsFailure) {
      throw HandshakeException('TLS handshake failed');
    }
    final authorization = request.headers['Authorization'];
    final path = request.url.path;
    if (path == '/api/notifications') {
      if (authorization == 'Bearer $_oldToken' && !_refreshed) {
        return _error(401, 'UNAUTHENTICATED');
      }
      if (notificationsRefresh401) {
        return _error(401, 'UNAUTHENTICATED');
      }
      if (retryForbidden && _refreshed) {
        return _error(403, 'FORBIDDEN');
      }
      return _json({
        'items': [_notification(1)],
        'last': true,
        'total': 1,
      });
    }
    if (path == '/api/auth/me') {
      return _error(401, 'UNAUTHENTICATED');
    }
    if (path == '/api/auth/refresh') {
      if (notificationsRefresh401) {
        return _error(401, 'UNAUTHENTICATED');
      }
      _refreshed = true;
      return _json({
        'token': _newToken,
        'refreshToken': 'refresh-token',
        'user': {
          'userId': 7,
          'username': 'zhangsan',
          'realName': '张三',
          'position': '员工',
        },
        'expiresAt': '2026-12-05T05:00:00Z',
      });
    }
    throw StateError('unexpected request ${request.method} $path');
  }

  http.Response _json(Object? data) => http.Response(
    jsonEncode({'success': true, 'data': data}),
    200,
    headers: const {'content-type': 'application/json'},
  );

  http.Response _error(int status, String code) => http.Response(
    jsonEncode({
      'success': false,
      'error': {'code': code, 'message': '认证失败'},
    }),
    status,
    headers: const {'content-type': 'application/json'},
  );

  Map<String, Object?> _notification(int id) => <String, Object?>{
    'id': id,
    'title': '新通知',
    'summary': '请查看',
    'eventType': 'TASK_COMMENT_CREATED',
    'resolutionState': 'NOT_REQUIRED',
    'occurredAt': '2026-12-05T01:00:00.000Z',
    'readAt': null,
    'canVisitTarget': true,
    'canProcess': false,
    'targetAvailability': 'AVAILABLE',
  };
}

class _SwitchAuthRepository implements AuthRepository {
  @override
  ClientEndpoint get endpoint => ClientEndpoint.field;

  @override
  Future<AuthSession> login({
    required String username,
    required String password,
  }) async => AuthSession(
    endpoint: endpoint,
    token: 'token-$username',
    user: SessionUser(
      id: username.toUpperCase(),
      username: username,
      displayName: username,
    ),
    issuedAt: DateTime.utc(2026, 12, 5, 1),
  );

  @override
  Future<void> logout(AuthSession session) async {}

  @override
  Future<AuthSession> refreshSession(AuthSession session) async => session;
}

class _GenerationGateway implements BackgroundNotificationGateway {
  _GenerationGateway(this.items);
  final List<NotificationItem> items;

  @override
  Future<T> withRepository<T>(
    Future<T> Function(NotificationRepository repository) action,
  ) async => action(_Repo(items));
}

class _Repo extends NotificationRepository {
  _Repo(this.items);
  final List<NotificationItem> items;

  @override
  Future<NotificationPageData> page(
    int page, {
    NotificationInboxFilter filter = NotificationInboxFilter.all,
    NotificationCategory category = NotificationCategory.all,
    bool conditional = false,
  }) async => NotificationPageData(items, true, total: items.length);

  @override
  Future<NotificationItem> detail(int id) => throw UnimplementedError();
  @override
  Future<int> unreadCount() => throw UnimplementedError();
  @override
  Future<void> markRead(int id) => throw UnimplementedError();
  @override
  Future<void> markUnread(int id) => throw UnimplementedError();
  @override
  Future<void> delete(int id) => throw UnimplementedError();
}

void main() {
  test('显式apiBaseUrl注入不依赖RuntimeHandle', () async {
    final rig = _HttpRig();
    await rig.init();
    final session = rig.newSession();
    addTearDown(session.dispose);

    expect(session.backend.baseUrl, Uri.parse(_base));
    final page = await session.withRepository(
      (repository) => repository.page(0),
    );

    expect(page.items.single.id, 1);
    expect(rig.requests.map((request) => request.url.host).toSet(), {
      'api.test.local',
    });
  });

  test('后台只读field不写回', () async {
    final rig = _HttpRig();
    await rig.init();
    final initialWrites = rig.store.writeCount;
    final session = rig.newSession();
    addTearDown(session.dispose);

    await session.withRepository((repository) => repository.page(0));

    expect(rig.store.writeCount, initialWrites);
    expect(rig.store.clearCount, 0);
    expect(rig.store.contains(ClientEndpoint.field), isTrue);
  });

  test('真实401刷新后新仓储重试', () async {
    final rig = _HttpRig();
    await rig.init();
    final initialWrites = rig.store.writeCount;
    final session = rig.newSession();
    addTearDown(session.dispose);

    final page = await session.withRepository(
      (repository) => repository.page(0),
    );

    expect(page.items.single.id, 1);
    expect(session.currentSession?.token, _newToken);
    expect(rig.store.writeCount, initialWrites);
    expect(rig.requests.map((request) => request.url.path), [
      '/api/notifications',
      '/api/auth/me',
      '/api/auth/refresh',
      '/api/notifications',
    ]);
    expect(rig.requests[3].headers['Authorization'], 'Bearer $_newToken');
  });

  test('业务401刷新后重试403停止本能力', () async {
    final rig = _HttpRig(retryForbidden: true);
    await rig.init();
    final session = rig.newSession();
    addTearDown(session.dispose);

    await expectLater(
      session.withRepository((repository) => repository.page(0)),
      throwsA(
        isA<BackgroundNotificationStop>().having(
          (stop) => stop.reason,
          'reason',
          BackgroundNotificationStopReason.forbidden,
        ),
      ),
    );
    expect(session.currentSession?.token, _newToken);
    expect(rig.store.contains(ClientEndpoint.field), isTrue);
    expect(rig.store.clearCount, 0);
  });

  test('旧账号回调不得取消新账号任务', () async {
    final rig = _HttpRig();
    await rig.init();
    final sessionStore = InMemorySessionStore();
    await sessionStore.write(
      ClientEndpoint.field,
      rig.session.copyWith(
        user: const SessionUser(id: '8', username: 'other', displayName: '他人'),
      ),
    );
    final memory = MemorySecureKeyValueStore();
    final stateStore = memoryStateStore(memory);
    await stateStore.write(
      BackgroundNotificationState(
        ownerUserId: '7',
        enableGeneration: 1,
        enabled: true,
        baselineCompleted: true,
        seenIds: {1},
      ),
    );
    final platform = FakeBackgroundPlatform();

    final handled = await executeBackgroundNotificationTask(
      backgroundNotificationTaskName,
      {'apiBaseUrl': _base, 'ownerUserId': '7', 'enableGeneration': 1},
      notificationPlatform: platform,
      store: stateStore,
      sessionStore: sessionStore,
    );

    expect(handled, isTrue);
    expect(platform.cancelPeriodicCalls, 0);
    expect(platform.cancelAllCalls, 0);
    final state = await stateStore.read('7');
    expect(state?.enabled, isTrue);
    expect(state?.seenIds, {1});
  });

  test('refresh401停止本能力', () async {
    final rig = _HttpRig(notificationsRefresh401: true);
    await rig.init();
    final session = rig.newSession();
    addTearDown(session.dispose);

    await expectLater(
      session.withRepository((repository) => repository.page(0)),
      throwsA(
        isA<BackgroundNotificationStop>().having(
          (stop) => stop.reason,
          'reason',
          BackgroundNotificationStopReason.refreshUnauthorized,
        ),
      ),
    );
    expect(rig.store.contains(ClientEndpoint.field), isTrue);
    expect(rig.store.clearCount, 0);
  });

  for (final refresh401 in [true, false]) {
    test(refresh401 ? 'refresh401取消任务通知并保留前台会话' : '业务403清理通知能力但不登出', () async {
      final rig = _HttpRig(
        notificationsRefresh401: refresh401,
        retryForbidden: !refresh401,
      );
      await rig.init();
      final stateStore = memoryStateStore(MemorySecureKeyValueStore());
      await stateStore.write(
        BackgroundNotificationState(
          ownerUserId: '7',
          enableGeneration: 1,
          enabled: true,
          baselineCompleted: true,
          seenIds: {1},
          publishedIds: {1},
        ),
      );
      final platform = FakeBackgroundPlatform();
      final writesBefore = rig.store.writeCount;
      await executeBackgroundNotificationTask(
        backgroundNotificationTaskName,
        {'apiBaseUrl': _base, 'ownerUserId': '7', 'enableGeneration': 1},
        notificationPlatform: platform,
        store: stateStore,
        sessionStore: rig.store,
        sessionFactory: ({
          required apiBaseUrl,
          required ownerUserId,
          required enableGeneration,
        }) async => rig.newSession(),
      );
      expect(platform.cancelPeriodicCalls, 1);
      expect(platform.cancelAllCalls, 1);
      expect(await stateStore.read('7'), isNull);
      expect(rig.store.contains(ClientEndpoint.field), isTrue);
      expect(rig.store.clearCount, 0);
      expect(rig.store.writeCount, writesBefore);
    });
  }

  for (final resume in [false, true]) {
    test(resume ? '网络失败下次resume重试' : '网络失败结束本轮不忙等待', () async {
      final rig = _HttpRig(tlsFailure: true);
      await rig.init();
      final stateStore = memoryStateStore(MemorySecureKeyValueStore());
      await stateStore.write(
        BackgroundNotificationState(
          ownerUserId: '7',
          enableGeneration: 1,
          enabled: true,
          baselineCompleted: true,
          seenIds: {1},
        ),
      );
      final platform = FakeBackgroundPlatform();
      await executeBackgroundNotificationTask(
        backgroundNotificationTaskName,
        {'apiBaseUrl': _base, 'ownerUserId': '7', 'enableGeneration': 1},
        notificationPlatform: platform,
        store: stateStore,
        sessionStore: rig.store,
        sessionFactory: ({
          required apiBaseUrl,
          required ownerUserId,
          required enableGeneration,
        }) async => rig.newSession(),
      );
      expect(rig.requests, hasLength(1));
      expect(platform.cancelPeriodicCalls, 0);
      expect((await stateStore.read('7'))?.enabled, isTrue);
      expect(platform.shown, isEmpty);
      if (resume) {
        final coordinator = BackgroundNotificationSessionCoordinator(
          platform: platform,
          stateStore: stateStore,
          repository: _Repo([testNotification(1), testNotification(2)]),
          ownerUserId: '7',
          apiBaseUrl: _base,
        );
        addTearDown(coordinator.dispose);
        await coordinator.start();
        await coordinator.resume();
        expect(platform.shown.map((e) => e.id), [2]);
        expect((await stateStore.read('7'))?.seenIds, {1, 2});
      }
    });
  }

  test('TLS失败不登出', () async {
    final rig = _HttpRig(tlsFailure: true);
    await rig.init();
    final initialWrites = rig.store.writeCount;
    final session = rig.newSession();
    addTearDown(session.dispose);

    await expectLater(
      session.withRepository((repository) => repository.page(0)),
      throwsA(
        isA<AppFailure>().having(
          (failure) => failure.kind,
          'kind',
          FailureKind.network,
        ),
      ),
    );
    expect(rig.store.contains(ClientEndpoint.field), isTrue);
    expect(rig.store.clearCount, 0);
    expect(rig.store.writeCount, initialWrites);
    expect(session.currentSession?.token, _oldToken);
  });

  test('发布前owner或generation不匹配停止', () async {
    final memory = MemorySecureKeyValueStore();
    final stateStore = memoryStateStore(memory);
    final presenter = FakeBackgroundPlatform();
    final rig = _HttpRig();
    await rig.init();
    final session = rig.newSession();
    addTearDown(session.dispose);
    await stateStore.write(
      BackgroundNotificationState(
        ownerUserId: '7',
        enableGeneration: 1,
        enabled: true,
        baselineCompleted: true,
        seenIds: {1},
      ),
    );

    final poller = BackgroundNotificationPoller(
      gateway: _GenerationGateway([testNotification(1), testNotification(2)]),
      stateStore: stateStore,
      presenter: presenter,
      ownerUserId: '7',
      enableGeneration: 1,
      canPublish: (_) async => session.verifyOwner(),
    );
    await rig.store.write(
      ClientEndpoint.field,
      rig.session.copyWith(
        user: const SessionUser(id: '8', username: 'other', displayName: '他人'),
      ),
    );
    final stopped = await poller.poll();

    expect(stopped.status, BackgroundNotificationPollStatus.stopped);
    expect(stopped.stopReason, BackgroundNotificationStopReason.stateChanged);
    expect(presenter.shown, isEmpty);
    expect(presenter.cancelled, isEmpty);

    final generationMismatch = BackgroundNotificationPoller(
      gateway: _GenerationGateway([testNotification(1)]),
      stateStore: stateStore,
      presenter: presenter,
      ownerUserId: '7',
      enableGeneration: 2,
      canPublish: (_) async => true,
    );
    final generationResult = await generationMismatch.poll();
    expect(generationResult.status, BackgroundNotificationPollStatus.stopped);
    expect(
      generationResult.stopReason,
      BackgroundNotificationStopReason.stateChanged,
    );
    expect(presenter.shown, isEmpty);
  });

  test('退出换号停止并取消全部通知', () async {
    final memory = MemorySecureKeyValueStore();
    final stateStore = memoryStateStore(memory);
    final platform = FakeBackgroundPlatform();
    await stateStore.write(
      BackgroundNotificationState(
        ownerUserId: '7',
        enableGeneration: 1,
        enabled: true,
        baselineCompleted: true,
        seenIds: {1},
      ),
    );
    await stateStore.write(
      BackgroundNotificationState(
        ownerUserId: '8',
        enableGeneration: 2,
        enabled: true,
        baselineCompleted: true,
        seenIds: {9},
      ),
    );
    var clearedCache = false;

    await BackgroundNotifications.onSessionChanged(
      previousUserId: '7',
      nextUserId: '8',
      notificationPlatform: platform,
      store: stateStore,
      clearConditionalCache: () => clearedCache = true,
    );

    expect(platform.cancelPeriodicCalls, 1);
    expect(platform.cancelAllCalls, 1);
    expect(await stateStore.read('7'), isNull);
    expect((await stateStore.read('8'))?.seenIds, {9});
    expect(clearedCache, isTrue);
  });

  test('账号不一致丢弃系统通知跳转', () {
    final taps = BackgroundNotificationTaps();
    taps.hold('7:5');

    final target = taps.consume(currentUserId: '8', sessionRestored: true);

    expect(target, isNull);
    expect(taps.pendingPayload, isNull);
  });

  test('冷启动session恢复前不丢弃launch payload', () async {
    final original = BackgroundNotifications.taps;
    final taps = BackgroundNotificationTaps();
    BackgroundNotifications.taps = taps;
    addTearDown(() => BackgroundNotifications.taps = original);
    final notifications = FakeLocalNotificationsDriver()
      ..launchPayloadValue = '7:5';
    final platform = AndroidBackgroundNotificationPlatform(
      workmanager: FakeWorkmanagerDriver(),
      notifications: notifications,
    );

    await BackgroundNotifications.bootstrapMain(
      isWeb: false,
      platformName: TargetPlatform.android,
      notificationPlatform: platform,
    );

    expect(taps.pendingPayload, '7:5');
    expect(taps.consume(currentUserId: null, sessionRestored: false), isNull);
    expect(taps.pendingPayload, '7:5');
  });

  testWidgets('冷启动保留payload等待session恢复和router ready后消费', (tester) async {
    final original = BackgroundNotifications.taps;
    final taps = BackgroundNotificationTaps();
    BackgroundNotifications.taps = taps;
    addTearDown(() => BackgroundNotifications.taps = original);
    final notifications = FakeLocalNotificationsDriver()
      ..launchPayloadValue = '7:5';
    final platform = AndroidBackgroundNotificationPlatform(
      workmanager: FakeWorkmanagerDriver(),
      notifications: notifications,
    );
    await BackgroundNotifications.bootstrapMain(
      isWeb: false,
      platformName: TargetPlatform.android,
      notificationPlatform: platform,
    );

    final router = GoRouter(
      initialLocation: FieldRoutes.home,
      routes: [
        GoRoute(
          path: FieldRoutes.home,
          builder: (_, _) => const SizedBox.shrink(),
        ),
        GoRoute(
          path: FieldRoutes.notificationDetail,
          builder: (_, state) =>
              Text(state.pathParameters['notificationId'] ?? ''),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    expect(taps.consume(currentUserId: null, sessionRestored: false), isNull);
    final target = taps.consume(currentUserId: '7', sessionRestored: true);
    expect(target, isNotNull);
    router.go(target!.location);
    await tester.pumpAndSettle();
    expect(
      router.routerDelegate.currentConfiguration.uri.toString(),
      '/notifications/5',
    );
    expect(taps.consume(currentUserId: '7', sessionRestored: true), isNull);
  });

  testWidgets('延迟帧切号后不把A的payload路由到B', (tester) async {
    final original = BackgroundNotifications.taps;
    final taps = BackgroundNotificationTaps();
    BackgroundNotifications.taps = taps;
    addTearDown(() => BackgroundNotifications.taps = original);
    final runtime = await FieldAuthHarness.signedOutRuntime(
      repository: _SwitchAuthRepository(),
    );
    addTearDown(runtime.dispose);
    await tester.pumpWidget(
      RuntimeScope(handle: runtime, child: const FieldApp()),
    );
    await tester.pumpAndSettle();

    await runtime.session.login(username: 'a', password: 'secret');
    await tester.pumpAndSettle();
    taps.hold('A:5');

    // 不立即建帧：在同一个延迟窗口内退出 A 并登录 B。
    await runtime.session.logout();
    await runtime.session.login(username: 'b', password: 'secret');
    await tester.pumpAndSettle();

    expect(find.byType(NotificationDetailPage), findsNothing);
    expect(taps.pendingPayload, isNull);
  });

  testWidgets('热启动onDidReceiveNotificationResponse进入既有路由', (tester) async {
    final taps = BackgroundNotificationTaps();
    final notifications = FakeLocalNotificationsDriver();
    final platform = AndroidBackgroundNotificationPlatform(
      workmanager: FakeWorkmanagerDriver(),
      notifications: notifications,
    );
    await platform.initialize(onPayload: taps.hold);
    notifications.onPayload?.call('7:9');
    expect(taps.pendingPayload, '7:9');

    final router = GoRouter(
      initialLocation: FieldRoutes.home,
      routes: [
        GoRoute(
          path: FieldRoutes.home,
          builder: (_, _) => const SizedBox.shrink(),
        ),
        GoRoute(
          path: FieldRoutes.notificationDetail,
          builder: (_, state) =>
              Text(state.pathParameters['notificationId'] ?? ''),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    final target = taps.consume(currentUserId: '7', sessionRestored: true);
    expect(target, isNotNull);
    router.go(target!.location);
    await tester.pumpAndSettle();
    expect(
      router.routerDelegate.currentConfiguration.uri.toString(),
      '/notifications/9',
    );
  });
}
