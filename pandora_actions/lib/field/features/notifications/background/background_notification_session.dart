import 'package:http/http.dart' as http;
import 'package:pandora_actions/core/api/adapters/auth_repository_adapter.dart';
import 'package:pandora_actions/core/api/backend_api.dart';
import 'package:pandora_actions/core/auth/auth_repository.dart';
import 'package:pandora_actions/core/auth/auth_session.dart';
import 'package:pandora_actions/core/auth/session_store.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/runtime/client_endpoint.dart';

import '../../../api/backend_api_field_api.dart';
import '../../../api/field_api.dart';
import '../api/notification_api_repository.dart';
import '../notification_repository.dart';

/// 后台能力必须停止的原因。只有这些原因会清理本能力状态；
/// TLS/网络失败不是停止原因，保留登录和已发布通知等待退避。
enum BackgroundNotificationStopReason {
  /// 本机没有可读的员工端会话。
  noSession,

  /// 业务 401 后 refresh 也明确 401。
  refreshUnauthorized,

  /// 当前账号被服务端明确禁止。
  forbidden,

  /// 持久会话中的账号与任务/状态绑定的账号不一致。
  ownerMismatch,

  /// 状态在发布前被关闭、替换或删除。
  stateChanged,
}

class BackgroundNotificationStop implements Exception {
  const BackgroundNotificationStop(this.reason, [this.failure]);
  final BackgroundNotificationStopReason reason;
  final AppFailure? failure;

  @override
  String toString() => 'BackgroundNotificationStop(${reason.name})';
}

/// 后台读取边界。
///
/// 生产实现由 [BackgroundNotificationSession] 提供；测试可提供只转发到
/// 受控 `NotificationRepository` 的实现，但生产路径必须走真实
/// `BackendApi`/`BackendApiFieldApi`/`NotificationApiRepository`。
abstract interface class BackgroundNotificationGateway {
  Future<T> withRepository<T>(
    Future<T> Function(NotificationRepository repository) action,
  );
}

/// WorkManager 后台会话。
///
/// 只读 `SecureSessionStore.field`；刷新后的 [AuthSession] 仅保留在内存，
/// 不写回、也不清除前台凭据。业务 401 时允许一次正常 refresh，随后用同一
/// `BackendApi`/`FieldApi` 新建 `NotificationApiRepository` 重试本次动作。
class BackgroundNotificationSession implements BackgroundNotificationGateway {
  factory BackgroundNotificationSession({
    required Uri apiBaseUrl,
    required String ownerUserId,
    required int enableGeneration,
    required AuthSession initialSession,
    SessionStore store = const SecureSessionStore(),
    BackendApi? backend,
    AuthRepository? authRepository,
    FieldApi? fieldApi,
    NotificationRepository Function(FieldApi api)? repositoryFactory,
    http.Client? httpClient,
  }) => BackgroundNotificationSession._(
    apiBaseUrl: apiBaseUrl,
    ownerUserId: ownerUserId,
    enableGeneration: enableGeneration,
    initialSession: initialSession,
    sessionStore: store,
    backend: backend,
    authRepository: authRepository,
    fieldApi: fieldApi,
    repositoryFactory: repositoryFactory,
    httpClient: httpClient,
  );

  BackgroundNotificationSession._({
    required this.apiBaseUrl,
    required this.ownerUserId,
    required this.enableGeneration,
    required AuthSession initialSession,
    required this.sessionStore,
    BackendApi? backend,
    AuthRepository? authRepository,
    FieldApi? fieldApi,
    NotificationRepository Function(FieldApi api)? repositoryFactory,
    http.Client? httpClient,
  }) : _current = initialSession,
       _ownsBackend = backend == null,
       _repositoryFactory =
           repositoryFactory ?? ((field) => NotificationApiRepository(field)) {
    _backend =
        backend ??
        BackendApi(
          baseUrl: apiBaseUrl,
          token: () => _current?.token,
          httpClient: httpClient,
        );
    _fieldApi =
        fieldApi ??
        BackendApiFieldApi.forBackground(
          backend: _backend,
          currentUserId: () => _current?.user.id,
        );
    _authRepository =
        authRepository ??
        BackendAuthRepository(endpoint: ClientEndpoint.field, api: _backend);
  }

  /// 从持久会话打开；没有会话返回 null，账号不一致直接停止。
  static Future<BackgroundNotificationSession?> open({
    required Uri apiBaseUrl,
    required String ownerUserId,
    required int enableGeneration,
    SessionStore store = const SecureSessionStore(),
    http.Client? httpClient,
  }) async {
    final session = await store.read(ClientEndpoint.field);
    if (session == null) return null;
    if (session.user.id != ownerUserId) {
      throw const BackgroundNotificationStop(
        BackgroundNotificationStopReason.ownerMismatch,
      );
    }
    return BackgroundNotificationSession(
      apiBaseUrl: apiBaseUrl,
      ownerUserId: ownerUserId,
      enableGeneration: enableGeneration,
      initialSession: session,
      store: store,
      httpClient: httpClient,
    );
  }

  final Uri apiBaseUrl;
  final String ownerUserId;
  final int enableGeneration;

  final SessionStore sessionStore;
  final NotificationRepository Function(FieldApi api) _repositoryFactory;
  final bool _ownsBackend;

  late final AuthRepository _authRepository;
  late final BackendApi _backend;
  late final FieldApi _fieldApi;

  AuthSession? _current;
  bool _refreshed = false;
  bool _disposed = false;

  /// 真实后台读取使用的同一共享 BackendApi；测试用它断言显式基地址。
  BackendApi get backend => _backend;

  FieldApi get fieldApi => _fieldApi;

  AuthSession? get currentSession => _current;

  /// 只读持久会话并校验收到的账号；不写入/清除任何凭据。
  Future<bool> verifyOwner() async {
    final durable = await sessionStore.read(ClientEndpoint.field);
    return durable != null &&
        durable.user.id == ownerUserId &&
        _current?.user.id == ownerUserId;
  }

  @override
  Future<T> withRepository<T>(
    Future<T> Function(NotificationRepository repository) action,
  ) async {
    final session = _current;
    if (session == null || session.user.id != ownerUserId) {
      throw const BackgroundNotificationStop(
        BackgroundNotificationStopReason.noSession,
      );
    }
    try {
      return await _withClassifiedRepository(action);
    } on AppFailure catch (failure) {
      if (failure.kind != FailureKind.unauthorized || _refreshed) rethrow;
      await _refreshOnce();
      // 重试路径也必须经过 forbidden 分类；否则业务 403 会以普通
      // AppFailure 冒泡，poller 只会退避而不会停止本能力。
      return await _withClassifiedRepository(action);
    }
  }

  Future<T> _withClassifiedRepository<T>(
    Future<T> Function(NotificationRepository repository) action,
  ) async {
    final repository = _repositoryFactory(_fieldApi);
    try {
      return await action(repository);
    } on AppFailure catch (failure) {
      if (failure.kind == FailureKind.forbidden) {
        throw BackgroundNotificationStop(
          BackgroundNotificationStopReason.forbidden,
          failure,
        );
      }
      rethrow;
    } finally {
      repository.dispose();
    }
  }

  Future<void> _refreshOnce() async {
    final previous = _current;
    if (previous == null) {
      throw const BackgroundNotificationStop(
        BackgroundNotificationStopReason.noSession,
      );
    }
    _refreshed = true;
    final AuthSession refreshed;
    try {
      refreshed = await _authRepository.refreshSession(previous);
    } on AppFailure catch (failure) {
      if (failure.kind == FailureKind.unauthorized ||
          failure.kind == FailureKind.admissionDenied) {
        throw BackgroundNotificationStop(
          BackgroundNotificationStopReason.refreshUnauthorized,
          failure,
        );
      }
      if (failure.kind == FailureKind.forbidden) {
        throw BackgroundNotificationStop(
          BackgroundNotificationStopReason.forbidden,
          failure,
        );
      }
      // TLS/网络/超时等：保留登录与状态，交给本轮失败退避。
      rethrow;
    }
    if (refreshed.user.id != ownerUserId) {
      throw const BackgroundNotificationStop(
        BackgroundNotificationStopReason.ownerMismatch,
      );
    }
    // 只在内存替换 access；不写回 SecureSessionStore。
    _current = refreshed;
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    if (_ownsBackend) _backend.close();
  }
}
