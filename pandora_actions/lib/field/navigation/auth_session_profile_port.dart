import 'package:pandora_actions/core/auth/auth.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/field/features/profile/profile_repository.dart';

/// 把共享会话控制器适配成「我的」页的 [ProfileSessionPort]。
///
/// 「我的」页 owner 在共享会话发布前定义了最小端口；这里用**一层适配器**接上
/// 真实 [AuthSessionController]，页面构造签名与页面实现都不改，也不出现
/// 第二套会话逻辑。
///
/// * [revokeCurrentSession] → [AuthSessionController.logout]：由控制器调用
///   `AuthRepository.logout` 完成**服务端撤销**；撤销未获确认时抛出，
///   页面据此如实报告「撤销未成功」，绝不只清本机就宣称已退出。
/// * [clearLocalSession] → 同一控制器：退出成功后本机凭据已由控制器清除，
///   故这里是幂等确认；仍有会话说明撤销未完成，不能宣称已退出。
class AuthSessionProfilePort implements ProfileSessionPort {
  const AuthSessionProfilePort(this.controller);

  final AuthSessionController controller;

  @override
  Future<void> revokeCurrentSession() async {
    final bool revoked = await controller.logout();
    if (revoked) return;
    final AppFailure? failure = controller.state.failure;
    throw ProfileSessionRevokeFailure(
      failure?.userMessage ?? '服务端未确认会话已撤销，请重试。',
      isRetryable: failure?.isRetryable ?? true,
    );
  }

  @override
  Future<void> clearLocalSession() async {
    if (controller.state.session == null) return;
    throw ProfileSessionRevokeFailure(
      controller.state.failure?.userMessage ?? '会话尚未撤销，本机凭据保留。',
      isRetryable: true,
    );
  }

  /// 改密成功后服务端已撤销全部 session：不再发 logout 假请求，直接把当前
  /// 本机会话按明确的 401 失效语义清掉，让路由守卫回到登录页。
  @override
  Future<void> clearLocalSessionAfterPasswordChange() async {
    if (controller.state.session == null) return;
    await controller.handleFailure(
      AppFailure.unauthorized(message: '密码已修改，请使用新密码重新登录。'),
    );
    if (controller.state.session != null) {
      throw const ProfileSessionRevokeFailure(
        '密码已修改，但本机会话未能自动退出，请手动重新登录。',
        isRetryable: false,
      );
    }
  }
}

/// 会话撤销未获服务端确认时抛出的失败（页面据此提示可重试）。
class ProfileSessionRevokeFailure implements Exception {
  const ProfileSessionRevokeFailure(this.message, {this.isRetryable = true});

  final String message;
  final bool isRetryable;

  @override
  String toString() => 'ProfileSessionRevokeFailure: $message';
}
