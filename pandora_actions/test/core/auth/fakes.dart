import 'package:pandora_actions/core/auth/auth_repository.dart';
import 'package:pandora_actions/core/auth/auth_session.dart';
import 'package:pandora_actions/core/auth/auth_session_controller.dart';
import 'package:pandora_actions/core/auth/session_store.dart';
import 'package:pandora_actions/core/auth/session_user.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/runtime/client_endpoint.dart';
import 'package:pandora_actions/core/runtime/runtime_info.dart';
import 'package:pandora_actions/core/runtime/runtime_scope.dart';

/// 显式测试替身。**只用于测试**，不得成为生产回退。
SessionUser fakeUser({
  String id = '7',
  String username = 'zhangsan',
  String displayName = '张三',
  String? positionName = '员工',
  String? departmentName,
}) =>
    SessionUser(
      id: id,
      username: username,
      displayName: displayName,
      positionName: positionName,
      departmentName: departmentName,
    );

AuthSession fakeSession({
  ClientEndpoint endpoint = ClientEndpoint.field,
  String token = 'token-abc',
  SessionUser? user,
  DateTime? issuedAt,
  DateTime? expiresAt,
  AdminAdmission adminAdmission = AdminAdmission.notApplicable,
}) =>
    AuthSession(
      endpoint: endpoint,
      token: token,
      user: user ?? fakeUser(),
      issuedAt: issuedAt ?? DateTime(2026, 11, 1, 9),
      expiresAt: expiresAt,
      adminAdmission: adminAdmission,
    );

AuthSession fakeAdminSession({
  AdminAdmission admission = AdminAdmission.granted,
  String token = 'admin-token',
}) =>
    fakeSession(
      endpoint: ClientEndpoint.admin,
      token: token,
      adminAdmission: admission,
    );

/// 可编排的鉴权端口替身：可指定结果、失败与延迟，并记录调用次数。
class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({
    this.endpoint = ClientEndpoint.field,
    this.session,
    this.loginFailure,
    this.logoutFailure,
    this.refreshFailure,
    this.loginDelay = Duration.zero,
  });

  @override
  final ClientEndpoint endpoint;

  /// 登录/校验成功时返回的会话；为空时构造一个默认会话。
  AuthSession? session;

  AppFailure? loginFailure;
  AppFailure? logoutFailure;
  AppFailure? refreshFailure;
  Duration loginDelay;

  int loginCalls = 0;
  int logoutCalls = 0;
  int refreshCalls = 0;
  String? lastUsername;
  String? lastPassword;
  AuthSession? lastLogoutSession;

  @override
  Future<AuthSession> login({
    required String username,
    required String password,
  }) async {
    loginCalls++;
    lastUsername = username;
    lastPassword = password;
    if (loginDelay > Duration.zero) {
      await Future<void>.delayed(loginDelay);
    }
    final failure = loginFailure;
    if (failure != null) {
      throw failure;
    }
    return session ?? fakeSession(endpoint: endpoint);
  }

  @override
  Future<void> logout(AuthSession session) async {
    logoutCalls++;
    lastLogoutSession = session;
    final failure = logoutFailure;
    if (failure != null) {
      throw failure;
    }
  }

  @override
  Future<AuthSession> refreshSession(AuthSession session) async {
    refreshCalls++;
    final failure = refreshFailure;
    if (failure != null) {
      throw failure;
    }
    return this.session ?? session;
  }
}

/// 可编排失败的会话存储替身。
class FailingSessionStore implements SessionStore {
  FailingSessionStore({
    this.readFailure,
    this.writeFailure,
    this.clearFailure,
    AuthSession? initial,
  }) : stored = initial;

  AppFailure? readFailure;
  AppFailure? writeFailure;
  AppFailure? clearFailure;

  AuthSession? stored;
  int readCount = 0;
  int writeCount = 0;
  int clearCount = 0;

  @override
  Future<AuthSession?> read(ClientEndpoint endpoint) async {
    readCount++;
    final failure = readFailure;
    if (failure != null) {
      throw failure;
    }
    return stored;
  }

  @override
  Future<void> write(ClientEndpoint endpoint, AuthSession session) async {
    writeCount++;
    final failure = writeFailure;
    if (failure != null) {
      throw failure;
    }
    stored = session;
  }

  @override
  Future<void> clear(ClientEndpoint endpoint) async {
    clearCount++;
    final failure = clearFailure;
    if (failure != null) {
      throw failure;
    }
    stored = null;
  }
}

/// 键值存储替身：用于验证 SecureSessionStore 的键隔离与损坏记录处理。
class MemoryKeyValueStore implements SecureKeyValueStore {
  MemoryKeyValueStore([Map<String, String>? initial])
      : values = <String, String>{...?initial};

  final Map<String, String> values;
  int readCount = 0;
  int writeCount = 0;
  int deleteCount = 0;

  @override
  Future<String?> read(String key) async {
    readCount++;
    return values[key];
  }

  @override
  Future<void> write(String key, String value) async {
    writeCount++;
    values[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    deleteCount++;
    values.remove(key);
  }
}

/// 组装一个最小可用的运行时上下文（不调用 runApp）。
RuntimeHandle fakeRuntimeHandle({
  ClientEndpoint endpoint = ClientEndpoint.field,
  AuthRepository? repository,
  SessionStore? store,
  bool isWeb = false,
  bool isRelease = false,
  Map<String, String> defines = const <String, String>{},
}) {
  final authRepository = repository ?? FakeAuthRepository(endpoint: endpoint);
  final sessionStore = store ?? FailingSessionStore();
  return RuntimeHandle(
    info: RuntimeInfo.resolve(
      endpoint: endpoint,
      defines: defines,
      isWeb: isWeb,
      isRelease: isRelease,
      isProfile: false,
      startedAt: DateTime(2026, 11, 1, 8, 30),
    ),
    authRepository: authRepository,
    session: AuthSessionController(
      endpoint: endpoint,
      repository: authRepository,
      store: sessionStore,
    ),
    sessionStore: sessionStore,
  );
}
