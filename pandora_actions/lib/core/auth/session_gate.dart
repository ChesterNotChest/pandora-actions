import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';

import '../runtime/runtime_scope.dart';
import '../ui/paper_ui.dart';
import 'auth_route_guard.dart';
import 'auth_session_controller.dart';
import 'login/shared_login_page.dart';

/// 会话门：没有有效会话就**不渲染工作区**。
///
/// 给两端外壳的最小接线（不要求外壳自己写鉴权逻辑）：
///
/// ```dart
/// // 员工端（field-navigation 的 FieldApp.sessionGate 槽位）
/// FieldApp(sessionGate: SessionGate.wrapper());
///
/// // 管理端（admin-shell 的 AdminLoginPageBuilder 槽位 + 工作区门禁）
/// AdminApp(loginBuilder: (context) =>
///     const SharedLoginPage(variant: LoginVariant.admin));
/// // 工作区子树：SessionGate(requiresAdminAdmission: true, child: workspace)
/// ```
///
/// 行为：
/// - 会话恢复中（[AuthStatus.unknown]/[AuthStatus.restoring]）显示轻量占位，
///   既不放行工作区，也不闪登录页；
/// - 未登录 → 共用登录界面（可用 [loginBuilder] 覆盖），登录成功后自动切换，
///   无需外壳做跳转；
/// - 已登录但管理端准入不足（含被降级）→ 回到登录界面，不渲染工作区；
/// - 缺少运行时上下文或把管理端开关用到员工端时，显示明确的接线错误提示，
///   而不是悄悄放行。
class SessionGate extends StatelessWidget {
  const SessionGate({
    super.key,
    required this.child,
    this.requiresAdminAdmission = false,
    this.loginBuilder,
    this.restoringBuilder,
    this.controller,
  });

  /// 通过会话门后才渲染的内容（通常是一个端的工作区）。
  final Widget child;

  /// 仅管理端使用：要求后端准入为 granted。
  final bool requiresAdminAdmission;

  final WidgetBuilder? loginBuilder;
  final WidgetBuilder? restoringBuilder;

  /// 省略时取自 [RuntimeScope]。
  final AuthSessionController? controller;

  /// 生成 `Widget Function(BuildContext, Widget)` 形式的门，
  /// 可直接交给员工端外壳的 `sessionGate` 槽位。
  static Widget Function(BuildContext context, Widget child) wrapper({
    bool requiresAdminAdmission = false,
    WidgetBuilder? loginBuilder,
    WidgetBuilder? restoringBuilder,
    AuthSessionController? controller,
  }) =>
      (context, child) => SessionGate(
        requiresAdminAdmission: requiresAdminAdmission,
        loginBuilder: loginBuilder,
        restoringBuilder: restoringBuilder,
        controller: controller,
        child: child,
      );

  /// 接线问题只进开发日志，不给用户看实现细节。
  static void _reportWiringIssue(String detail) {
    if (kDebugMode) {
      debugPrint('[SessionGate] 接线问题：$detail');
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = controller ?? RuntimeScope.maybeOf(context)?.session;
    if (session == null) {
      _reportWiringIssue(
        'SessionGate 未取得 AuthSessionController：'
        '缺少 RuntimeScope 或显式 controller。',
      );
      return const _SessionGateNotice(message: '暂时无法确认登录状态，请稍后重试。');
    }
    if (requiresAdminAdmission && !session.endpoint.isAdmin) {
      _reportWiringIssue(
        'SessionGate 的 requiresAdminAdmission 用于 ${session.endpoint.name} 会话；'
        '该开关只允许管理端使用。',
      );
      return const _SessionGateNotice(message: '暂时无法确认登录状态，请稍后重试。');
    }

    return ListenableBuilder(
      listenable: session,
      builder: (context, _) {
        final gate = decideAuthGate(
          status: session.state.status,
          isSignedIn: session.isSignedIn,
          adminAdmission: session.adminAdmission,
          requiresAuthentication: true,
          requiresAdminAdmission: requiresAdminAdmission,
          isLoginRoute: false,
        );
        switch (gate) {
          case AuthGate.allow:
          case AuthGate.redirectToHome:
            return child;
          case AuthGate.wait:
            return restoringBuilder?.call(context) ??
                const _SessionGateRestoring();
          case AuthGate.redirectToLogin:
            final builder = loginBuilder;
            if (builder != null) {
              return builder(context);
            }
            return SharedLoginPage(
              variant: session.endpoint.isAdmin
                  ? LoginVariant.admin
                  : LoginVariant.field,
              sessionController: session,
            );
        }
      },
    );
  }
}

/// 恢复会话期间的占位：不使用工作区，也不把未登录误判成已登录。
class _SessionGateRestoring extends StatelessWidget {
  const _SessionGateRestoring();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(height: 16),
            Text('正在恢复登录状态…', style: theme.textTheme.bodyMedium),
          ],
        ),
      ),
    );
  }
}

/// 接线错误提示：必须可见，不得静默降级为放行。
class _SessionGateNotice extends StatelessWidget {
  const _SessionGateNotice({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              PaperIcon(
                PaperGlyph.warning,
                color: theme.colorScheme.error,
                size: 20,
                semanticLabel: '提示',
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  message,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
