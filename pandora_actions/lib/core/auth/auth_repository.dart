import '../errors/app_failure.dart';
import '../runtime/client_endpoint.dart';
import '../runtime/runtime_info.dart';
import 'auth_session.dart';

/// 鉴权端口。
///
/// 生产实现必须由服务端派生的 OpenAPI 契约生成适配器后接入（当前两份
/// OpenAPI 均为空，因此默认实现是 [UnavailableAuthRepository]）。
/// 页面只依赖本端口，不直接发请求、不自造端点、不手写传输 DTO。
///
/// 失败一律抛 [AppFailure]：
/// - 凭据错误 → [FailureKind.unauthorized]；
/// - 管理端准入被拒（含职位降级）→ [FailureKind.admissionDenied]；
/// - 契约未就绪 → [FailureKind.backendUnavailable]。
abstract interface class AuthRepository {
  /// 本适配器所属入口。控制器会校验它与入口一致，防止两端串用。
  ClientEndpoint get endpoint;

  /// 登录。凭据正确但管理端准入被拒时，由适配器在返回的会话中标注
  /// [AdminAdmission.denied]（或直接抛 [AppFailure.admissionDenied]）。
  Future<AuthSession> login({
    required String username,
    required String password,
  });

  /// 退出：必须让服务端撤销当前会话凭据，失败时抛 [AppFailure]。
  /// 只清本机状态不算退出完成。
  Future<void> logout(AuthSession session);

  /// 校验并刷新会话（进入受保护页面时按需调用）。
  Future<AuthSession> refreshSession(AuthSession session);
}

/// 由父集成注入真实适配器的工厂；返回 null 表示当前没有可用实现。
typedef AuthRepositoryFactory = AuthRepository Function(RuntimeInfo info);

/// 未连接适配器时的默认实现：每个动作都明确失败。
///
/// 它绝不返回伪会话、伪成功或空结果，也绝不自动进入任何工作区。
/// 对外文案统一收敛为「暂时不可用」；[reason] 只作为开发记录放进
/// [AppFailure.developerDetail]，不显示给用户。
class UnavailableAuthRepository implements AuthRepository {
  const UnavailableAuthRepository({
    this.endpoint = ClientEndpoint.field,
    this.reason,
  });

  @override
  final ClientEndpoint endpoint;

  /// 不可用的具体原因（开发记录用，例如「鉴权适配器未接入」）。
  final String? reason;

  static const String _code = 'AUTH_UNAVAILABLE';

  String? get _detail =>
      reason == null || reason!.isEmpty ? 'AuthRepository 未接入' : reason;

  AppFailure get loginFailure => AppFailure.backendUnavailable(
        code: _code,
        message: '登录暂时不可用，请稍后重试。',
        developerDetail: _detail,
      );

  AppFailure get logoutFailure => AppFailure.backendUnavailable(
        code: _code,
        message: '退出暂时无法完成，请稍后重试。',
        developerDetail: _detail,
      );

  AppFailure get refreshFailure => AppFailure.backendUnavailable(
        code: _code,
        message: '暂时无法校验登录状态，请稍后重试。',
        developerDetail: _detail,
      );

  @override
  Future<AuthSession> login({
    required String username,
    required String password,
  }) async =>
      throw loginFailure;

  @override
  Future<void> logout(AuthSession session) async => throw logoutFailure;

  @override
  Future<AuthSession> refreshSession(AuthSession session) async =>
      throw refreshFailure;
}
