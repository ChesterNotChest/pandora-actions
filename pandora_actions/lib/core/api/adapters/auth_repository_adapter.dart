import '../../auth/auth_repository.dart';
import '../../runtime/runtime_info.dart';

/// 接口适配隔离层（**暂定**）。
///
/// 用户决定：业务 API 后置（见 QUESTIONS Q-96）。因此本轮：
/// - 不手写端点、不手写请求/响应 DTO、不依赖生成 client 的方法名；
/// - `openapi/openapi.json` 与 `lib/core/api/generated/**` 保持契约级/暂定状态，
///   服务端实现尚未审核，不作为本轮前端完成的前置条件；
/// - 生产默认实现恒为 [UnavailableAuthRepository]：登录、退出、会话校验
///   都明确报告「暂时不可用」，绝不伪登录、绝不自动进入工作区。
///
/// 未来接入点只有这里一处：契约审核通过后，由父在本文件实现一个基于生成
/// client 的 [AuthRepository]（Bearer 注入、统一 ApiResponse 失败解码都在
/// `core/api/adapters/` 内完成），页面、控制器、登录界面都不需要改动。
class AuthRepositoryAdapter {
  const AuthRepositoryAdapter._();

  /// 是否已接真实业务接口。当前恒为 false（契约暂定）。
  static bool get isContractConnected => false;

  /// 未接入的**开发记录**原因：只进 [AppFailure.developerDetail] 与开发日志，
  /// 不出现在用户可见文案里（用户只会看到「登录暂时不可用，请稍后重试。」）。
  static const String pendingReason = '鉴权适配器未接入（AuthRepositoryAdapter）';

  /// 创建当前入口的鉴权端口。
  ///
  /// 必须在 [RuntimeInfo.endpoint] 上创建，保证两端会话与准入隔离。
  static AuthRepository create(RuntimeInfo info) {
    assert(
      !isContractConnected,
      '契约接通后请在此返回真实适配器，并同时把 isContractConnected 置为 true。',
    );
    return UnavailableAuthRepository(
      endpoint: info.endpoint,
      reason: pendingReason,
    );
  }
}
