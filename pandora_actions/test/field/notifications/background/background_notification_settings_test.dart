import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pandora_actions/core/api/backend_api.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/field/api/backend_api_field_api.dart';
import 'package:pandora_actions/field/features/notifications/api/notification_api_repository.dart';
import 'package:pandora_actions/field/features/notifications/background/background_notification_poller.dart';
import 'package:pandora_actions/field/features/notifications/background/background_notification_state_store.dart';
import 'package:pandora_actions/field/features/notifications/background/background_notification_workmanager.dart';
import 'package:pandora_actions/field/features/notifications/notification_repository.dart';
import 'package:workmanager/workmanager.dart';
import 'package:pandora_actions/core/runtime/runtime_scope.dart';
import 'package:pandora_actions/field/api/field_data_sources.dart';
import 'package:pandora_actions/field/field_app.dart';
import 'package:pandora_actions/field/navigation/field_page_slots.dart';

import '../../../core/auth/fakes.dart';
import '../../../core/auth/in_memory_session_store.dart';

import 'background_test_support.dart';

const String _owner = '7';
const String _baseUrl = 'https://api.test.local';

class _SettingsRepository extends NotificationRepository {
  _SettingsRepository(this.handler);
  final Future<NotificationPageData> Function(int page, bool conditional)
  handler;
  final List<(int, bool)> calls = <(int, bool)>[];

  @override
  Future<NotificationPageData> page(
    int page, {
    NotificationInboxFilter filter = NotificationInboxFilter.all,
    NotificationCategory category = NotificationCategory.all,
    bool conditional = false,
  }) {
    calls.add((page, conditional));
    return handler(page, conditional);
  }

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

class _SettingsRig {
  _SettingsRig({this.permissionGranted = true}) {
    platform.permissionGranted = permissionGranted;
  }

  final bool permissionGranted;
  final MemorySecureKeyValueStore memory = MemorySecureKeyValueStore();
  final FakeBackgroundPlatform platform = FakeBackgroundPlatform();
  late final BackgroundNotificationStateStore stateStore = memoryStateStore(
    memory,
  );
  var clearConditionalCacheCalls = 0;

  BackgroundNotificationSessionCoordinator controller(
    NotificationRepository repository, {
    String? apiBaseUrl = _baseUrl,
    String ownerUserId = _owner,
    String? Function()? currentOwnerUserId,
    VoidCallback? clearConditionalCache,
  }) => BackgroundNotificationSessionCoordinator(
    platform: platform,
    stateStore: stateStore,
    repository: repository,
    ownerUserId: ownerUserId,
    apiBaseUrl: apiBaseUrl,
    clock: () => DateTime.utc(2026, 12, 5, 2),
    currentOwnerUserId: currentOwnerUserId,
    clearConditionalCache:
        clearConditionalCache ?? () => clearConditionalCacheCalls++,
  );

  Future<void> seedEnabled({int generation = 11}) => stateStore.write(
    BackgroundNotificationState(
      ownerUserId: _owner,
      enableGeneration: generation,
      enabled: true,
      baselineCompleted: true,
      seenIds: {1},
      publishedIds: {1},
      lastCompletedAt: DateTime.utc(2026, 12, 5, 1),
      lastAttemptAt: DateTime.utc(2026, 12, 5, 1),
    ),
  );
}

Future<NotificationPageData> Function(int, bool) successfulPage(
  List<NotificationItem> items,
) =>
    (_, _) async => testPage(items: items, total: items.length, last: true);

Future<void> _waitUntil(bool Function() condition) async {
  for (var i = 0; i < 100 && !condition(); i++) {
    await Future<void>.delayed(Duration.zero);
  }
  expect(condition(), isTrue, reason: '等待测试异步边界超时');
}

void main() {
  test('前台暂停后协调器拒绝新检查', () async {
    final rig = _SettingsRig();
    await rig.seedEnabled();
    final repository = _SettingsRepository(successfulPage(const []));
    final coordinator = rig.controller(repository);
    addTearDown(coordinator.dispose);
    await coordinator.start();
    expect(repository.calls, isEmpty);
    expect(foregroundNotificationFrequency, const Duration(minutes: 1));
    expect(backgroundNotificationFrequency, const Duration(minutes: 15));
    await coordinator.resume();
    expect(repository.calls, isNotEmpty);
    final beforePause = repository.calls.length;
    coordinator.pauseForeground();
    await coordinator.start(requestPermission: false, checkNow: true);
    expect(repository.calls, hasLength(beforePause));
  });

  test('仅请求标准OS通知权限', () async {
    final rig = _SettingsRig();
    rig.platform.notificationsOn = false;
    final repository = _SettingsRepository(successfulPage(const []));
    final controller = rig.controller(repository);
    addTearDown(controller.dispose);
    await controller.start();
    expect(rig.platform.events, contains('requestPermission'));
    expect(await rig.stateStore.permissionRequested(), isTrue);
    await controller.resume();
    expect(
      rig.platform.events.where((e) => e == 'requestPermission'),
      hasLength(1),
    );
  });

  test('权限拒绝不阻塞业务且不重复请求', () async {
    final rig = _SettingsRig(permissionGranted: false);
    rig.platform.notificationsOn = false;
    final repository = _SettingsRepository(successfulPage(const []));
    final controller = rig.controller(repository);
    await controller.start();
    await controller.resume();
    controller.dispose();
    final restored = rig.controller(repository);
    addTearDown(restored.dispose);
    await restored.start();
    expect(restored.enabled, isFalse);
    expect(
      rig.platform.events.where((e) => e == 'requestPermission'),
      hasLength(1),
    );
    expect(repository.calls, isEmpty);
    expect(rig.platform.registrations, isEmpty);
  });

  test('首次基线成功后才注册唯一任务', () async {
    final rig = _SettingsRig();
    final gate = Completer<NotificationPageData>();
    final repository = _SettingsRepository((_, _) => gate.future);
    final controller = rig.controller(repository);
    addTearDown(controller.dispose);
    final start = controller.start();
    await _waitUntil(() => repository.calls.isNotEmpty);
    expect(rig.platform.registrations, isEmpty);
    gate.complete(testPage(items: [testNotification(1)], total: 1, last: true));
    await start;
    expect(controller.enabled, isTrue);
    expect(repository.calls.every((c) => !c.$2), isTrue);
    expect(rig.platform.registrations, hasLength(1));
    expect(rig.platform.shown, isEmpty);
  });

  test('基线网络失败下次resume重试', () async {
    final rig = _SettingsRig();
    var fail = true;
    final repository = _SettingsRepository((_, _) async {
      if (fail) throw AppFailure.network();
      return testPage(items: [], total: 0, last: true);
    });
    final controller = rig.controller(repository);
    addTearDown(controller.dispose);
    await controller.start();
    expect(rig.platform.registrations, isEmpty);
    expect(await rig.stateStore.read(_owner), isNull);
    fail = false;
    await controller.resume();
    expect(controller.enabled, isTrue);
    expect(rig.platform.registrations, hasLength(1));
  });

  test('基线失败不注册且不忙等', () async {
    final rig = _SettingsRig();
    final repository = _SettingsRepository(
      (_, _) async => throw AppFailure.network(),
    );
    final controller = rig.controller(repository);
    addTearDown(controller.dispose);
    await controller.start();
    await Future<void>.delayed(Duration.zero);
    expect(repository.calls, hasLength(1));
    expect(controller.busy, isFalse);
    expect(rig.platform.registrations, isEmpty);
  });

  test('已有基线跨重启复用', () async {
    final rig = _SettingsRig();
    await rig.seedEnabled(generation: 42);
    final repository = _SettingsRepository(successfulPage(const []));
    final controller = rig.controller(repository);
    addTearDown(controller.dispose);
    await controller.start();
    expect(repository.calls, isEmpty);
    await controller.resume();
    expect(repository.calls, isNotEmpty);
    expect(rig.platform.registrations, hasLength(1));
    expect(rig.platform.registrations.single['enableGeneration'], 42);
    expect((await rig.stateStore.read(_owner))?.seenIds, {1});
  });

  test('系统设置恢复授权后自动启用', () async {
    final rig = _SettingsRig(permissionGranted: false);
    rig.platform.notificationsOn = false;
    final repository = _SettingsRepository(successfulPage(const []));
    final controller = rig.controller(repository);
    addTearDown(controller.dispose);
    await controller.start();
    expect(controller.enabled, isFalse);
    rig.platform.notificationsOn = true;
    await controller.resume();
    expect(controller.enabled, isTrue);
    expect(rig.platform.registrations, hasLength(1));
    expect(
      rig.platform.events.where((e) => e == 'requestPermission'),
      hasLength(1),
    );
    await controller.stop();
    expect(await rig.stateStore.permissionRequested(), isTrue);
  });

  for (final mode in [
    '登录成功自动启动后台协调',
    '恢复会话自动启动后台协调',
    '未登录不启动后台协调',
    '前台resume检查权限并自动启用',
    '前台每分钟与恢复立即检查',
    '基线在途退出也立即清理',
  ]) {
    testWidgets(mode, (tester) async {
      final rig = _SettingsRig();
      final gate = Completer<NotificationPageData>();
      final pending = mode == '基线在途退出也立即清理';
      final repository = _SettingsRepository(
        pending ? (_, _) => gate.future : successfulPage(const []),
      );
      final oldPlatform = BackgroundNotifications.platform;
      final oldStore = BackgroundNotifications.stateStore;
      BackgroundNotifications.platform = rig.platform;
      BackgroundNotifications.stateStore = rig.stateStore;
      addTearDown(() {
        BackgroundNotifications.platform = oldPlatform;
        BackgroundNotifications.stateStore = oldStore;
      });
      final store = InMemorySessionStore();
      if (mode == '恢复会话自动启动后台协调') {
        await store.write(fakeSession().endpoint, fakeSession());
      }
      final runtime = fakeRuntimeHandle(
        repository: FakeAuthRepository(),
        store: store,
        defines: {'PANDORA_API_BASE_URL': _baseUrl},
      );
      addTearDown(runtime.dispose);
      await runtime.session.restore();
      final sources = FieldDataSources.fromApi(
        BackendApiFieldApi.forBackground(
          backend: BackendApi(
            baseUrl: Uri.parse(_baseUrl),
            token: () => 'token',
          ),
          currentUserId: () => _owner,
        ),
      );
      final data = FieldDataSources(
        homeRepository: sources.homeRepository,
        taskOverviewRepository: sources.taskOverviewRepository,
        notificationRepository: repository,
        calendarRepository: sources.calendarRepository,
        journalRepository: sources.journalRepository,
        personalTopTasksRepository: sources.personalTopTasksRepository,
        taskDetailRepository: sources.taskDetailRepository,
        assigneeDirectory: sources.assigneeDirectory,
        aiRepository: sources.aiRepository,
        profileRepository: sources.profileRepository,
      );
      if (mode == '前台resume检查权限并自动启用') {
        rig.platform.notificationsOn = false;
        rig.platform.permissionGranted = false;
      }
      await tester.pumpWidget(
        RuntimeScope(
          handle: runtime,
          child: FieldApp(
            dataSources: data,
            slots: FieldPageSlots(
              home: (_) => const Scaffold(body: Text('工作区')),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      if (mode != '恢复会话自动启动后台协调' && mode != '未登录不启动后台协调') {
        await runtime.session.login(username: 'zhangsan', password: 'secret');
        await tester.pumpAndSettle();
      }
      if (mode == '前台每分钟与恢复立即检查') {
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pumpAndSettle();
        final resumed = repository.calls.length;
        expect(resumed, greaterThan(1));
        await tester.pump(const Duration(seconds: 30));
        expect(repository.calls, hasLength(resumed));
        await tester.pump(const Duration(seconds: 31));
        await tester.pumpAndSettle();
        expect(repository.calls.length, greaterThan(resumed));
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        final paused = repository.calls.length;
        await tester.pump(const Duration(minutes: 2));
        expect(repository.calls, hasLength(paused));
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pumpAndSettle();
        expect(repository.calls.length, greaterThan(paused));
        expect(rig.platform.registrations, hasLength(1));
      }
      if (mode == '前台resume检查权限并自动启用') {
        expect(rig.platform.registrations, isEmpty);
        rig.platform.notificationsOn = true;
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pumpAndSettle();
      }
      expect(
        rig.platform.registrations,
        mode == '未登录不启动后台协调' || pending ? isEmpty : hasLength(1),
      );
      expect(
        find.byKey(const ValueKey('background-notification-switch')),
        findsNothing,
      );
      if (mode != '未登录不启动后台协调') {
        await runtime.session.logout();
        await tester.pumpAndSettle();
        expect(rig.platform.scheduled, isFalse);
        expect(rig.platform.cancelPeriodicCalls, greaterThanOrEqualTo(1));
        expect(await rig.stateStore.read(_owner), isNull);
        if (pending) {
          gate.complete(testPage(items: [], total: 0, last: true));
          await tester.pumpAndSettle();
          expect(rig.platform.registrations, isEmpty);
          expect(await rig.stateStore.read(_owner), isNull);
        }
      }
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  test('通知渠道work_updates小图标初始化', () async {
    final notifications = FakeLocalNotificationsDriver();
    final workmanager = FakeWorkmanagerDriver();
    final platform = AndroidBackgroundNotificationPlatform(
      workmanager: workmanager,
      notifications: notifications,
    );

    await platform.initialize(onPayload: (_) {});
    await platform.show(testNotification(5), ownerUserId: _owner);

    expect(backgroundNotificationChannelId, 'work_updates');
    expect(backgroundNotificationIcon, 'ic_stat_notification');
    expect(notifications.initializeCalls, 1);
    expect(notifications.channelCalls, 1);
    expect(notifications.shown.single['id'], stableBackgroundNotificationId(5));
    expect(notifications.shown.single['payload'], '$_owner:5');
  });

  test('退出停止并取消通知', () async {
    final rig = _SettingsRig();
    await rig.seedEnabled();
    final repository = _SettingsRepository(successfulPage(const []));
    final controller = rig.controller(repository);
    addTearDown(controller.dispose);
    await controller.start();

    await controller.stop();

    expect(rig.platform.cancelPeriodicCalls, 1);
    expect(rig.platform.cancelAllCalls, 1);
    expect(await rig.stateStore.read(_owner), isNull);
    expect(rig.clearConditionalCacheCalls, 1);
    expect(controller.enabled, isFalse);
  });

  test('登录后首次基线只建已见集合', () async {
    final rig = _SettingsRig();
    final repository = _SettingsRepository(
      successfulPage([
        testNotification(1),
        testNotification(2, readAt: DateTime.utc(2026, 12, 5, 1)),
      ]),
    );
    final controller = rig.controller(repository);
    addTearDown(controller.dispose);

    await controller.start();

    expect(rig.platform.shown, isEmpty);
    final state = await rig.stateStore.read(_owner);
    expect(state?.seenIds, {1, 2});
    expect(state?.publishedIds, isEmpty);
    expect(rig.platform.registrations, hasLength(1));
  });

  test('退出切号取消WorkManager唯一任务', () async {
    final rig = _SettingsRig();
    await rig.seedEnabled();
    await rig.stateStore.write(
      BackgroundNotificationState(
        ownerUserId: '8',
        enableGeneration: 12,
        enabled: true,
        baselineCompleted: true,
        seenIds: {9},
      ),
    );

    await BackgroundNotifications.onSessionChanged(
      previousUserId: _owner,
      nextUserId: '8',
      notificationPlatform: rig.platform,
      store: rig.stateStore,
    );

    expect(rig.platform.cancelPeriodicCalls, 1);
    expect(rig.platform.cancelAllCalls, 1);
    expect(await rig.stateStore.read(_owner), isNull);
    expect(await rig.stateStore.read('8'), isNotNull);
  });

  test('权限撤销后停止并清理', () async {
    final rig = _SettingsRig();
    await rig.seedEnabled();
    final repository = _SettingsRepository(successfulPage(const []));
    final controller = rig.controller(repository);
    addTearDown(controller.dispose);
    await controller.start();
    expect(controller.enabled, isTrue);

    rig.platform.notificationsOn = false;
    await controller.resume();

    expect(controller.enabled, isFalse);
    expect(rig.platform.cancelPeriodicCalls, 1);
    expect(rig.platform.cancelAllCalls, 1);
    expect(await rig.stateStore.read(_owner), isNull);
  });

  test('登录后自动注册唯一15分钟CONNECTED任务', () async {
    final workmanager = FakeWorkmanagerDriver();
    final platform = AndroidBackgroundNotificationPlatform(
      workmanager: workmanager,
      notifications: FakeLocalNotificationsDriver(),
    );

    await platform.registerPeriodic(
      apiBaseUrl: _baseUrl,
      ownerUserId: _owner,
      enableGeneration: 11,
    );

    final registration = workmanager.registrations.single;
    expect(registration['uniqueName'], backgroundNotificationUniqueName);
    expect(registration['taskName'], backgroundNotificationTaskName);
    expect(registration['frequency'], const Duration(minutes: 15));
    expect(registration['networkType'], NetworkType.connected);
    expect(
      registration['existingWorkPolicy'],
      ExistingPeriodicWorkPolicy.update,
    );
    expect(registration['inputData'], {
      'apiBaseUrl': _baseUrl,
      'ownerUserId': _owner,
      'enableGeneration': 11,
    });

    await platform.cancelPeriodic();
    expect(workmanager.cancelCalls, 1);
  });

  test('Android-only初始化WorkManager', () async {
    final iosPlatform = FakeBackgroundPlatform();
    await BackgroundNotifications.bootstrapMain(
      isWeb: false,
      platformName: TargetPlatform.iOS,
      notificationPlatform: iosPlatform,
    );
    expect(iosPlatform.events, isEmpty);

    final webPlatform = FakeBackgroundPlatform();
    await BackgroundNotifications.bootstrapMain(
      isWeb: true,
      platformName: TargetPlatform.android,
      notificationPlatform: webPlatform,
    );
    expect(webPlatform.events, isEmpty);

    final androidPlatform = FakeBackgroundPlatform();
    await BackgroundNotifications.bootstrapMain(
      isWeb: false,
      platformName: TargetPlatform.android,
      notificationPlatform: androidPlatform,
    );
    expect(androidPlatform.events, contains('initialize'));
    expect(androidPlatform.events, contains('initializeWorkmanager'));
  });

  test('callbackDispatcher初始化与取消', () async {
    final workmanager = FakeWorkmanagerDriver();
    final platform = AndroidBackgroundNotificationPlatform(
      workmanager: workmanager,
      notifications: FakeLocalNotificationsDriver(),
    );

    await BackgroundNotifications.bootstrapMain(
      isWeb: false,
      platformName: TargetPlatform.android,
      notificationPlatform: platform,
    );

    expect(workmanager.initializeCalls, 1);
    expect(workmanager.dispatcher, callbackDispatcher);
    await platform.cancelPeriodic();
    expect(workmanager.cancelCalls, 1);
  });

  test('基线未完成时切号不注册也不写状态', () async {
    final rig = _SettingsRig();
    final gate = Completer<NotificationPageData>();
    final repository = _SettingsRepository((_, _) => gate.future);
    var owner = '7';
    final controller = rig.controller(
      repository,
      currentOwnerUserId: () => owner,
    );
    addTearDown(controller.dispose);

    final enabling = controller.start();
    await _waitUntil(() => repository.calls.isNotEmpty);
    owner = '8';
    gate.complete(testPage(items: [testNotification(1)], total: 1, last: true));
    await enabling;

    expect(rig.platform.registrations, isEmpty);
    expect(await rig.stateStore.read(_owner), isNull);
    expect(controller.enabled, isFalse);
  });

  test('基线未完成时注销后重新启用只注册一次', () async {
    final rig = _SettingsRig();
    final gate = Completer<NotificationPageData>();
    var pageHandler = (int page, bool conditional) => gate.future;
    final repository = _SettingsRepository((page, conditional) {
      return pageHandler(page, conditional);
    });
    var owner = '7';
    final controller = rig.controller(
      repository,
      currentOwnerUserId: () => owner,
    );
    addTearDown(controller.dispose);

    final firstEnable = controller.start();
    await _waitUntil(() => repository.calls.isNotEmpty);
    owner = '';
    gate.complete(testPage(items: [testNotification(1)], total: 1, last: true));
    await firstEnable;
    expect(rig.platform.registrations, isEmpty);
    expect(await rig.stateStore.read(_owner), isNull);

    owner = '7';
    pageHandler = (_, _) async =>
        testPage(items: [testNotification(1)], total: 1, last: true);
    await controller.start();

    expect(rig.platform.registrations, hasLength(1));
    expect(await rig.stateStore.read(_owner), isNotNull);
    expect(controller.enabled, isTrue);
  });

  test('退出清空真实条件读取缓存', () async {
    final requests = <http.Request>[];
    final client = MockClient((request) async {
      requests.add(request);
      if (request.headers.containsKey('If-None-Match')) {
        return http.Response('', 304, headers: const {'etag': '"v1"'});
      }
      return http.Response(
        jsonEncode({
          'success': true,
          'data': {
            'items': [_notificationJson(1)],
            'last': true,
            'total': 1,
          },
        }),
        200,
        headers: const {'content-type': 'application/json', 'etag': '"v1"'},
      );
    });
    final backend = BackendApi(
      baseUrl: Uri.parse(_baseUrl),
      token: () => 'token',
      httpClient: client,
    );
    final fieldApi = BackendApiFieldApi.forBackground(
      backend: backend,
      currentUserId: () => _owner,
    );
    final repository = NotificationApiRepository(fieldApi);
    addTearDown(repository.dispose);
    addTearDown(backend.close);
    final rig = _SettingsRig();
    await rig.seedEnabled();
    final controller = rig.controller(
      repository,
      clearConditionalCache: backend.clearConditionalCache,
    );
    addTearDown(controller.dispose);

    await controller.start();
    await repository.page(0, conditional: true);
    await controller.stop();
    expect(await rig.stateStore.read(_owner), isNull);
    expect(rig.platform.cancelPeriodicCalls, 1);
    final before = requests.length;
    await repository.page(0, conditional: true);
    expect(requests.length, greaterThan(before));
    expect(requests.last.headers['If-None-Match'], isNull);
  });

  test('关闭与迟到注册串行后无残留任务', () async {
    final rig = _SettingsRig();
    final gate = Completer<void>();
    rig.platform.firstRegisterGate = gate;
    final repository = _SettingsRepository(
      successfulPage([testNotification(1)]),
    );
    final controller = rig.controller(repository);
    addTearDown(controller.dispose);

    final enabling = controller.start();
    await _waitUntil(() => rig.platform.registerCalls == 1);
    await controller.stop();
    expect(controller.enabled, isFalse);
    expect(rig.platform.cancelPeriodicCalls, 0);

    gate.complete();
    await enabling;
    await _waitUntil(() => rig.platform.cancelPeriodicCalls >= 1);

    expect(rig.platform.scheduled, isFalse);
    expect(await rig.stateStore.read(_owner), isNull);
  });

  test('A注册在途切号B开启后旧A迟到不取消B', () async {
    final rig = _SettingsRig();
    final gate = Completer<void>();
    rig.platform.firstRegisterGate = gate;
    final repositoryA = _SettingsRepository(
      successfulPage([testNotification(1)]),
    );
    final a = rig.controller(
      repositoryA,
      ownerUserId: '7',
      currentOwnerUserId: () => '7',
    );
    final enablingA = a.start();
    await _waitUntil(() => rig.platform.registerCalls == 1);

    final stopA = BackgroundNotifications.onSessionChanged(
      previousUserId: '7',
      nextUserId: '8',
      notificationPlatform: rig.platform,
      store: rig.stateStore,
    );
    a.dispose();
    final repositoryB = _SettingsRepository(
      successfulPage([testNotification(2)]),
    );
    final b = rig.controller(
      repositoryB,
      ownerUserId: '8',
      currentOwnerUserId: () => '8',
    );
    addTearDown(b.dispose);
    final enablingB = b.start();

    gate.complete();
    await enablingA;
    await stopA;
    await enablingB;
    await _waitUntil(
      () => rig.platform.scheduled && rig.platform.lastOwner == '8',
    );

    expect(rig.platform.cancelPeriodicCalls, 1);
    expect(rig.platform.scheduled, isTrue);
    expect(rig.platform.lastOwner, '8');
    expect(await rig.stateStore.read('7'), isNull);
    expect(await rig.stateStore.read('8'), isNotNull);
    expect(b.enabled, isTrue);
  });
}

Map<String, Object?> _notificationJson(int id) => <String, Object?>{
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
