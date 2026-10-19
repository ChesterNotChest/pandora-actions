import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/auth/auth_repository.dart';
import 'package:pandora_actions/core/auth/auth_session.dart';
import 'package:pandora_actions/core/auth/auth_session_controller.dart';
import 'package:pandora_actions/core/auth/session_store.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/runtime/client_endpoint.dart';

import 'fakes.dart';

/// 读取永不自动完成的存储：用于验证恢复期间的竞态处理。
class _PendingSessionStore implements SessionStore {
  final Completer<AuthSession?> completer = Completer<AuthSession?>();

  @override
  Future<AuthSession?> read(ClientEndpoint endpoint) => completer.future;

  @override
  Future<void> write(ClientEndpoint endpoint, AuthSession session) async {}

  @override
  Future<void> clear(ClientEndpoint endpoint) async {}
}

/// 可分别卡住登录返回与 /me 返回的仓库，用于复现旧响应覆盖新会话。
class _ControllableAuthRepository implements AuthRepository {
  _ControllableAuthRepository({
    required this.endpoint,
    required this.loginSession,
    required this.refreshCompleter,
  });

  @override
  final ClientEndpoint endpoint;

  AuthSession loginSession;
  final Completer<AuthSession> refreshCompleter;
  int loginCalls = 0;
  int refreshCalls = 0;

  @override
  Future<AuthSession> login({
    required String username,
    required String password,
  }) async {
    loginCalls++;
    return loginSession;
  }

  @override
  Future<void> logout(AuthSession session) async {}

  @override
  Future<AuthSession> refreshSession(AuthSession session) {
    refreshCalls++;
    return refreshCompleter.future;
  }
}

/// clear 可挂起的存储：验证旧 clear 不会删除新登录的 write。
class _BlockingClearSessionStore implements SessionStore {
  _BlockingClearSessionStore(this.stored);

  AuthSession? stored;
  final Completer<void> clearStarted = Completer<void>();
  final Completer<void> clearRelease = Completer<void>();
  int writeCount = 0;
  int clearCount = 0;

  @override
  Future<AuthSession?> read(ClientEndpoint endpoint) async => stored;

  @override
  Future<void> write(ClientEndpoint endpoint, AuthSession session) async {
    writeCount++;
    stored = session;
  }

  @override
  Future<void> clear(ClientEndpoint endpoint) async {
    clearCount++;
    if (!clearStarted.isCompleted) {
      clearStarted.complete();
    }
    await clearRelease.future;
    stored = null;
  }
}

void main() {
  AuthSessionController buildController({
    ClientEndpoint endpoint = ClientEndpoint.field,
    AuthRepository? repository,
    SessionStore? store,
    DateTime Function()? clock,
  }) {
    final controller = AuthSessionController(
      endpoint: endpoint,
      repository: repository ?? FakeAuthRepository(endpoint: endpoint),
      store: store ?? FailingSessionStore(),
      clock: clock,
    );
    addTearDown(controller.dispose);
    return controller;
  }

  group('启动恢复会话（不预取业务数据）', () {
    test('本机有有效会话时恢复为已登录，且不发起任何后端请求', () async {
      final repository = FakeAuthRepository();
      final store = FailingSessionStore(initial: fakeSession());
      final controller = buildController(repository: repository, store: store);

      await controller.restore();

      expect(controller.state.status, AuthStatus.signedIn);
      expect(controller.user?.displayName, '张三');
      expect(repository.loginCalls, 0);
      expect(repository.refreshCalls, 0);
      expect(repository.logoutCalls, 0);
      expect(store.readCount, 1);
    });

    test('没有本机会话时为未登录', () async {
      final controller = buildController();

      await controller.restore();

      expect(controller.state.status, AuthStatus.signedOut);
      expect(controller.isSignedIn, isFalse);
      expect(controller.state.failure, isNull);
    });

    test('本机存储读取失败时如实上报，不静默当作未登录', () async {
      final store = FailingSessionStore(
        readFailure: AppFailure.storage(message: '安全存储不可用。'),
      );
      final controller = buildController(store: store);

      await controller.restore();

      expect(controller.state.status, AuthStatus.signedOut);
      expect(controller.state.failure?.kind, FailureKind.storage);
      expect(controller.state.persistenceWarning, isNotNull);
    });

    test('会话已过期时清除本机记录并要求重新登录', () async {
      final expired = fakeSession(expiresAt: DateTime(2026, 10, 31));
      final store = FailingSessionStore(initial: expired);
      final controller = buildController(
        store: store,
        clock: () => DateTime(2026, 11, 1),
      );

      await controller.restore();

      expect(controller.state.status, AuthStatus.signedOut);
      expect(controller.state.failure?.kind, FailureKind.unauthorized);
      expect(controller.state.failure?.userMessage, contains('已过期'));
      expect(store.stored, isNull);
    });

    test('管理端残留的非准入会话不得进入工作区', () async {
      final stored = fakeAdminSession(admission: AdminAdmission.unavailable);
      final store = FailingSessionStore(initial: stored);
      final controller = buildController(
        endpoint: ClientEndpoint.admin,
        repository: FakeAuthRepository(endpoint: ClientEndpoint.admin),
        store: store,
      );

      await controller.restore();

      expect(controller.state.status, AuthStatus.signedOut);
      expect(controller.state.failure?.kind, FailureKind.admissionDenied);
      expect(controller.canEnterAdminWorkspace, isFalse);
      expect(store.stored, isNull, reason: '非准入会话必须被清除，不能留在本机');
    });

    test('员工端会话不要求管理端准入', () async {
      final controller = buildController(
        store: FailingSessionStore(initial: fakeSession()),
      );

      await controller.restore();

      expect(controller.isSignedIn, isTrue);
      expect(controller.adminAdmission, AdminAdmission.notApplicable);
      expect(controller.canEnterAdminWorkspace, isFalse);
    });
  });

  group('登录', () {
    test('员工端登录成功后写入本机会话', () async {
      final repository = FakeAuthRepository();
      final store = FailingSessionStore();
      final controller = buildController(repository: repository, store: store);

      final outcome = await controller.login(
        username: '  zhangsan  ',
        password: 'secret',
      );

      expect(outcome, isA<AuthLoginSucceeded>());
      final success = outcome as AuthLoginSucceeded;
      expect(success.persisted, isTrue);
      expect(success.persistenceWarning, isNull);
      expect(controller.isSignedIn, isTrue);
      expect(repository.lastUsername, 'zhangsan', reason: '账号应去除首尾空白');
      expect(store.stored, isNotNull);
    });

    test('未连接后端时登录失败：绝不伪装成功，也不写本机存储', () async {
      const repository = UnavailableAuthRepository(
        endpoint: ClientEndpoint.field,
        reason: '鉴权适配器未接入',
      );
      final store = FailingSessionStore();
      final controller = buildController(repository: repository, store: store);

      final outcome = await controller.login(username: 'u', password: 'p');

      expect(outcome, isA<AuthLoginFailed>());
      expect(
        (outcome as AuthLoginFailed).failure.kind,
        FailureKind.backendUnavailable,
      );
      expect(controller.state.status, AuthStatus.signedOut);
      expect(controller.isSignedIn, isFalse);
      expect(store.writeCount, 0);
      // 用户只看到普通不可用文案；原因留在开发记录里。
      expect(controller.state.failure?.userMessage, '登录暂时不可用，请稍后重试。');
      expect(controller.state.failure?.developerDetail, contains('鉴权适配器未接入'));
    });

    test('凭据错误时保持未登录并保留失败原因', () async {
      final repository = FakeAuthRepository(
        loginFailure: AppFailure.unauthorized(
          code: 'UNAUTHENTICATED',
          message: '登录信息无效或已过期',
        ),
      );
      final controller = buildController(repository: repository);

      final outcome = await controller.login(username: 'u', password: 'bad');

      expect(
        (outcome as AuthLoginFailed).failure.kind,
        FailureKind.unauthorized,
      );
      expect(controller.isSignedIn, isFalse);
      expect(controller.state.failure?.userMessage, '登录信息无效或已过期');
    });

    test('登录成功但本机保存失败时如实警告，不宣称完全成功', () async {
      final store = FailingSessionStore(
        writeFailure: AppFailure.storage(message: '写入失败。'),
      );
      final controller = buildController(store: store);

      final outcome = await controller.login(username: 'u', password: 'p');

      expect(outcome, isA<AuthLoginSucceeded>());
      final success = outcome as AuthLoginSucceeded;
      expect(success.persisted, isFalse);
      expect(success.persistenceWarning?.kind, FailureKind.storage);
      expect(controller.state.persistenceWarning, isNotNull);
      expect(controller.isSignedIn, isTrue);
    });

    test('处理中再次提交会被拒绝，不会产生第二次登录请求', () async {
      final repository = FakeAuthRepository(
        loginDelay: const Duration(milliseconds: 200),
      );
      final controller = buildController(repository: repository);

      final first = controller.login(username: 'u', password: 'p');
      final second = await controller.login(username: 'u', password: 'p');

      expect((second as AuthLoginFailed).failure.kind, FailureKind.busy);
      expect(await first, isA<AuthLoginSucceeded>());
      expect(repository.loginCalls, 1);
    });

    test('恢复会话期间提交登录时提示如实，不冒充登录请求在途', () async {
      final repository = FakeAuthRepository(
        loginDelay: const Duration(milliseconds: 50),
      );
      final store = _PendingSessionStore();
      final controller = buildController(repository: repository, store: store);
      unawaited(controller.restore());

      final outcome = await controller.login(username: 'u', password: 'p');

      expect((outcome as AuthLoginFailed).failure.kind, FailureKind.busy);
      expect(outcome.failure.userMessage, contains('正在恢复登录状态'));
      expect(repository.loginCalls, 0);

      store.completer.complete(null);
      await Future<void>.delayed(Duration.zero);
    });

    test('恢复结果不会覆盖恢复期间完成的登录', () async {
      final repository = FakeAuthRepository();
      final store = _PendingSessionStore();
      final controller = buildController(repository: repository, store: store);
      unawaited(controller.restore());

      // 恢复仍在进行时先完成一次登录。
      await controller.logout();
      final outcome = await controller.login(username: 'fresh', password: 'p');
      expect(outcome, isA<AuthLoginSucceeded>());

      // 旧记录这时才返回：不得把刚登录的会话覆盖掉。
      store.completer.complete(fakeSession(user: fakeUser(displayName: '旧记录')));
      await Future<void>.delayed(Duration.zero);

      expect(controller.isSignedIn, isTrue);
      expect(controller.user?.displayName, '张三');
    });
  });

  group('管理端独立准入', () {
    test('准入通过才进入工作区', () async {
      final controller = buildController(
        endpoint: ClientEndpoint.admin,
        repository: FakeAuthRepository(
          endpoint: ClientEndpoint.admin,
          session: fakeAdminSession(),
        ),
      );

      final outcome = await controller.login(username: 'boss', password: 'p');

      expect(outcome, isA<AuthLoginSucceeded>());
      expect(controller.adminAdmission, AdminAdmission.granted);
      expect(controller.canEnterAdminWorkspace, isTrue);
    });

    test('准入被拒时不进入工作区且不持久化', () async {
      final store = FailingSessionStore();
      final controller = buildController(
        endpoint: ClientEndpoint.admin,
        repository: FakeAuthRepository(
          endpoint: ClientEndpoint.admin,
          loginFailure: AppFailure.admissionDenied(),
        ),
        store: store,
      );

      final outcome = await controller.login(username: 'staff', password: 'p');

      expect(
        (outcome as AuthLoginFailed).failure.kind,
        FailureKind.admissionDenied,
      );
      expect(controller.state.failure?.userMessage, '没有管理端登录资格。');
      expect(controller.isSignedIn, isFalse);
      expect(store.writeCount, 0);
    });

    test('后端未给出准入结论时失败关闭', () async {
      final store = FailingSessionStore();
      final controller = buildController(
        endpoint: ClientEndpoint.admin,
        repository: FakeAuthRepository(
          endpoint: ClientEndpoint.admin,
          session: fakeAdminSession(admission: AdminAdmission.unavailable),
        ),
        store: store,
      );

      final outcome = await controller.login(username: 'boss', password: 'p');

      expect(
        (outcome as AuthLoginFailed).failure.kind,
        FailureKind.admissionUnavailable,
      );
      expect(controller.isSignedIn, isFalse);
      expect(store.writeCount, 0);
    });

    test('返回的会话属于另一端时拒绝该会话', () async {
      // 仓库返回员工端会话，但控制器是管理端：必须拒绝，不能建成管理端会话。
      final controller = buildController(
        endpoint: ClientEndpoint.admin,
        repository: FakeAuthRepository(
          endpoint: ClientEndpoint.admin,
          session: fakeSession(endpoint: ClientEndpoint.field),
        ),
        store: FailingSessionStore(),
      );

      final outcome = await controller.login(username: 'u', password: 'p');

      expect(
        (outcome as AuthLoginFailed).failure.kind,
        FailureKind.malformedResponse,
      );
      expect(controller.isSignedIn, isFalse);
      // 对外是普通失败文案；入口不匹配的细节只在开发记录里。
      expect(controller.state.failure?.userMessage, '登录未成功，请重试。');
      expect(controller.state.failure?.developerDetail, contains('不匹配'));
    });
  });

  group('退出（服务端撤销优先）', () {
    test('撤销成功后清除本机会话', () async {
      final repository = FakeAuthRepository();
      final store = FailingSessionStore(initial: fakeSession());
      final controller = buildController(repository: repository, store: store);
      await controller.restore();

      final ok = await controller.logout();

      expect(ok, isTrue);
      expect(repository.logoutCalls, 1);
      expect(repository.lastLogoutSession?.token, 'token-abc');
      expect(controller.state.status, AuthStatus.signedOut);
      expect(store.stored, isNull);
    });

    test('撤销失败时不宣称退出完成，保留会话并允许重试', () async {
      final repository = FakeAuthRepository(
        logoutFailure: AppFailure.network(message: '网络不可达'),
      );
      final store = FailingSessionStore(initial: fakeSession());
      final controller = buildController(repository: repository, store: store);
      await controller.restore();

      final ok = await controller.logout();

      expect(ok, isFalse);
      expect(controller.isSignedIn, isTrue);
      expect(controller.state.failure?.kind, FailureKind.network);
      expect(store.stored, isNotNull, reason: '撤销未确认前不得删除本机凭据');

      repository.logoutFailure = null;
      expect(await controller.logout(), isTrue);
      expect(controller.isSignedIn, isFalse);
    });

    test('撤销成功但本机清除失败时给出警告', () async {
      final store = FailingSessionStore(
        initial: fakeSession(),
        clearFailure: AppFailure.storage(message: '删除失败'),
      );
      final controller = buildController(store: store);
      await controller.restore();

      final ok = await controller.logout();

      expect(ok, isTrue);
      expect(controller.isSignedIn, isFalse);
      expect(controller.state.persistenceWarning?.kind, FailureKind.storage);
    });

    test('未登录时退出是幂等的', () async {
      final repository = FakeAuthRepository();
      final controller = buildController(repository: repository);

      expect(await controller.logout(), isTrue);
      expect(repository.logoutCalls, 0);
    });
  });

  group('请求层失败回调与降级', () {
    test('401 清除本机会话', () async {
      final store = FailingSessionStore(initial: fakeSession());
      final controller = buildController(store: store);
      await controller.restore();

      await controller.handleFailure(AppFailure.unauthorized());

      expect(controller.isSignedIn, isFalse);
      expect(controller.state.failure?.kind, FailureKind.unauthorized);
      expect(store.stored, isNull);
    });

    test('普通 403 只记录失败，不登出也不清存储', () async {
      final store = FailingSessionStore(initial: fakeSession());
      final controller = buildController(store: store);
      await controller.restore();

      await controller.handleFailure(AppFailure.forbidden());

      expect(controller.isSignedIn, isTrue);
      expect(controller.state.failure?.kind, FailureKind.forbidden);
      expect(store.stored, isNotNull);
    });

    test('401 清除存储失败时保留可见警告，状态已退出登录', () async {
      final store = FailingSessionStore(
        initial: fakeSession(),
        clearFailure: AppFailure.storage(message: '删除失败'),
      );
      final controller = buildController(store: store);
      await controller.restore();

      await controller.handleFailure(AppFailure.unauthorized());

      expect(controller.isSignedIn, isFalse);
      expect(controller.state.persistenceWarning?.kind, FailureKind.storage);
      expect(store.stored, isNotNull, reason: '清除失败本身不应被静默');
    });

    test('网络或契约失败不会把用户登出', () async {
      final store = FailingSessionStore(initial: fakeSession());
      final controller = buildController(store: store);
      await controller.restore();

      await controller.handleFailure(AppFailure.backendUnavailable());
      await controller.handleFailure(AppFailure.network());

      expect(controller.isSignedIn, isTrue);
      expect(store.stored, isNotNull);
      expect(controller.state.failure?.kind, FailureKind.network);
    });

    test('管理端准入被拒时清除管理端会话', () async {
      final store = FailingSessionStore(initial: fakeAdminSession());
      final controller = buildController(
        endpoint: ClientEndpoint.admin,
        repository: FakeAuthRepository(endpoint: ClientEndpoint.admin),
        store: store,
      );
      await controller.restore();
      expect(controller.isSignedIn, isTrue);

      await controller.handleFailure(AppFailure.admissionDenied());

      expect(controller.isSignedIn, isFalse);
      expect(store.stored, isNull);
      expect(controller.state.failure?.userMessage, '没有管理端登录资格。');
    });

    test('员工端不因管理端准入结果退出', () async {
      final store = FailingSessionStore(initial: fakeSession());
      final controller = buildController(store: store);
      await controller.restore();

      await controller.handleFailure(AppFailure.admissionDenied());

      expect(controller.isSignedIn, isTrue);
      expect(store.stored, isNotNull);
    });

    test('降级只清管理端键：员工端会话与存储保持不变', () async {
      final keyValueStore = MemoryKeyValueStore();
      final store = SecureSessionStore(keyValueStore: keyValueStore);
      await store.write(ClientEndpoint.field, fakeSession());
      await store.write(ClientEndpoint.admin, fakeAdminSession());

      final fieldController = buildController(
        store: SecureSessionStore(keyValueStore: keyValueStore),
      );
      final adminController = buildController(
        endpoint: ClientEndpoint.admin,
        repository: FakeAuthRepository(endpoint: ClientEndpoint.admin),
        store: SecureSessionStore(keyValueStore: keyValueStore),
      );
      await fieldController.restore();
      await adminController.restore();
      expect(fieldController.isSignedIn, isTrue);
      expect(adminController.isSignedIn, isTrue);

      await adminController.handleFailure(AppFailure.admissionDenied());

      expect(adminController.isSignedIn, isFalse);
      expect(
        keyValueStore.values.containsKey(
          SecureSessionStore.storageKeyFor(ClientEndpoint.admin),
        ),
        isFalse,
      );
      expect(
        keyValueStore.values.containsKey(
          SecureSessionStore.storageKeyFor(ClientEndpoint.field),
        ),
        isTrue,
        reason: '管理端降级不得影响员工端登录态',
      );

      final rechecked = buildController(
        store: SecureSessionStore(keyValueStore: keyValueStore),
      );
      await rechecked.restore();
      expect(rechecked.isSignedIn, isTrue);
      expect(rechecked.user?.displayName, '张三');
    });

    test('仓库端与控制器端不一致时立即报错，避免两端串用', () {
      expect(
        () => AuthSessionController(
          endpoint: ClientEndpoint.admin,
          repository: FakeAuthRepository(endpoint: ClientEndpoint.field),
          store: FailingSessionStore(),
        ),
        throwsArgumentError,
      );
    });
  });

  group('会话校验（进入受保护页面时按需）', () {
    test('校验通过时更新会话并写回本机', () async {
      final repository = FakeAuthRepository(
        session: fakeSession(user: fakeUser(displayName: '张三丰')),
      );
      final store = FailingSessionStore(initial: fakeSession());
      final controller = buildController(repository: repository, store: store);
      await controller.restore();

      final outcome = await controller.validateSession();

      expect(outcome, isA<AuthValidationValid>());
      expect(controller.user?.displayName, '张三丰');
      expect(repository.refreshCalls, 1);
      expect(store.stored?.user.displayName, '张三丰');
    });

    test('网络故障时结论为不确定：不得当作已登出', () async {
      final repository = FakeAuthRepository(
        refreshFailure: AppFailure.network(),
      );
      final store = FailingSessionStore(initial: fakeSession());
      final controller = buildController(repository: repository, store: store);
      await controller.restore();

      final outcome = await controller.validateSession();

      expect(outcome, isA<AuthValidationInconclusive>());
      expect(controller.isSignedIn, isTrue);
      expect(store.stored, isNotNull);
    });

    test('服务端判定凭据失效时拒绝并清除本机状态', () async {
      final repository = FakeAuthRepository(
        refreshFailure: AppFailure.unauthorized(),
      );
      final store = FailingSessionStore(initial: fakeSession());
      final controller = buildController(repository: repository, store: store);
      await controller.restore();

      final outcome = await controller.validateSession();

      expect(outcome, isA<AuthValidationRejected>());
      expect(controller.isSignedIn, isFalse);
      expect(store.stored, isNull);
    });

    test('管理端校验返回非准入会话时拒绝进入工作区', () async {
      final repository = FakeAuthRepository(
        endpoint: ClientEndpoint.admin,
        session: fakeAdminSession(admission: AdminAdmission.unavailable),
      );
      final store = FailingSessionStore(initial: fakeAdminSession());
      final controller = buildController(
        endpoint: ClientEndpoint.admin,
        repository: repository,
        store: store,
      );
      await controller.restore();

      final outcome = await controller.validateSession();

      expect(outcome, isA<AuthValidationRejected>());
      expect(controller.isSignedIn, isFalse);
      expect(controller.canEnterAdminWorkspace, isFalse);
    });

    test('未登录时校验直接拒绝', () async {
      final controller = buildController();

      expect(await controller.validateSession(), isA<AuthValidationRejected>());
    });
  });

  group('并发时序：旧校验/旧清除不得覆盖新登录', () {
    test('校验挂起时新登录成功：旧成功回包不覆盖新会话', () async {
      final refresh = Completer<AuthSession>();
      final repository = _ControllableAuthRepository(
        endpoint: ClientEndpoint.field,
        loginSession: fakeSession(
          token: 'token-B',
          user: fakeUser(displayName: '新会话B'),
        ),
        refreshCompleter: refresh,
      );
      final store = FailingSessionStore(
        initial: fakeSession(
          token: 'token-A',
          user: fakeUser(displayName: '旧会话A'),
        ),
      );
      final controller = buildController(repository: repository, store: store);
      await controller.restore();

      final validation = controller.validateSession();
      await Future<void>.delayed(Duration.zero);
      final loginOutcome = await controller.login(
        username: 'B',
        password: 'pw',
      );
      expect(loginOutcome, isA<AuthLoginSucceeded>());
      expect(controller.session?.token, 'token-B');

      refresh.complete(
        fakeSession(
          token: 'token-A',
          user: fakeUser(displayName: '旧校验结果'),
        ),
      );
      final outcome = await validation;

      expect(outcome, isA<AuthValidationInconclusive>());
      expect(controller.session?.token, 'token-B');
      expect(controller.user?.displayName, '新会话B');
      expect(store.stored?.token, 'token-B');
      // B 登录写了一次；旧 A 校验结果没有再次写入覆盖它。
      expect(store.writeCount, 1);
    });

    test('校验挂起时新登录成功：旧 401 不清新会话', () async {
      final refresh = Completer<AuthSession>();
      final repository = _ControllableAuthRepository(
        endpoint: ClientEndpoint.field,
        loginSession: fakeSession(token: 'token-B'),
        refreshCompleter: refresh,
      );
      final store = FailingSessionStore(initial: fakeSession(token: 'token-A'));
      final controller = buildController(repository: repository, store: store);
      await controller.restore();

      final validation = controller.validateSession();
      await Future<void>.delayed(Duration.zero);
      await controller.login(username: 'B', password: 'pw');

      refresh.completeError(AppFailure.unauthorized());
      final outcome = await validation;

      expect(outcome, isA<AuthValidationInconclusive>());
      expect(controller.isSignedIn, isTrue);
      expect(controller.session?.token, 'token-B');
      expect(store.stored?.token, 'token-B');
      expect(store.clearCount, 0, reason: '旧 401 不应清理新会话的存储');
    });

    test('旧 401 清除挂起后开始新登录：clear 结束不误删新 write', () async {
      final store = _BlockingClearSessionStore(fakeSession(token: 'token-A'));
      final repository = _ControllableAuthRepository(
        endpoint: ClientEndpoint.field,
        loginSession: fakeSession(token: 'token-B'),
        refreshCompleter: Completer<AuthSession>(),
      );
      final controller = buildController(repository: repository, store: store);
      await controller.restore();

      final clearFailure = controller.handleFailure(AppFailure.unauthorized());
      await store.clearStarted.future;

      final login = controller.login(username: 'B', password: 'pw');
      expect(controller.state.status, AuthStatus.signingIn);
      store.clearRelease.complete();

      await clearFailure;
      final outcome = await login;

      expect(outcome, isA<AuthLoginSucceeded>());
      expect(controller.state.status, AuthStatus.signedIn);
      expect(controller.session?.token, 'token-B');
      expect(store.stored?.token, 'token-B');
      expect(store.clearCount, 1);
      expect(store.writeCount, 1);
    });
  });

  group('状态提示的清理', () {
    test('清除失败提示后不再展示', () async {
      final controller = buildController(
        repository: FakeAuthRepository(loginFailure: AppFailure.network()),
      );
      await controller.login(username: 'u', password: 'p');
      expect(controller.state.failure, isNotNull);

      controller.clearFailure();

      expect(controller.state.failure, isNull);
    });
  });
}
