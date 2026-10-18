import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../router/app_router.dart';
import 'auth_session.dart';
import 'auth_session_controller.dart';

/// 守卫判定结果。
enum AuthGate {
  /// 放行。
  allow,

  /// 未登录或准入不足：回登录页。
  redirectToLogin,

  /// 已登录却访问登录页：回首页。
  redirectToHome,

  /// 会话仍在恢复中：放行渲染，由外壳显示占位；恢复完成后会重新判定。
  wait,
}

/// 纯函数守卫判定，便于在不启动路由的情况下穷举边界。
///
/// [requiresAdminAdmission] 只允许管理端使用：员工端会话的准入是
/// [AdminAdmission.notApplicable]，传 true 会导致员工端永远回登录页。
AuthGate decideAuthGate({
  required AuthStatus status,
  required bool isSignedIn,
  required AdminAdmission adminAdmission,
  required bool requiresAuthentication,
  required bool requiresAdminAdmission,
  required bool isLoginRoute,
}) {
  final admissionOk =
      !requiresAdminAdmission || adminAdmission.allowsAdminWorkspace;

  if (isLoginRoute) {
    if (!isSignedIn || !admissionOk) {
      // 已登出，或已登录但准入不足（例如刚被降级）：停在登录页。
      return AuthGate.allow;
    }
    return AuthGate.redirectToHome;
  }

  if (!requiresAuthentication) {
    return AuthGate.allow;
  }
  if (status == AuthStatus.unknown || status == AuthStatus.restoring) {
    return AuthGate.wait;
  }
  if (!isSignedIn) {
    return AuthGate.redirectToLogin;
  }
  if (!admissionOk) {
    // 管理端准入不足：不得进入工作区（真正的授权判定仍在服务端）。
    return AuthGate.redirectToLogin;
  }
  return AuthGate.allow;
}

/// go_router `redirect` 适配器。
///
/// 使用方式：
/// ```dart
/// final guard = AuthRouteGuard(controller: session);
/// GoRouter(routes: routes, redirect: guard.call, refreshListenable: session);
/// ```
class AuthRouteGuard {
  AuthRouteGuard({
    required this.controller,
    this.requiresAuthentication = true,
    this.requiresAdminAdmission = false,
    this.loginPath = AppRoutes.login,
    this.homePath = AppRoutes.root,
  }) {
    if (requiresAdminAdmission && !controller.endpoint.isAdmin) {
      throw ArgumentError(
        'requiresAdminAdmission 只允许用于管理端路由表'
        '（当前入口：${controller.endpoint.name}）。',
      );
    }
  }

  final AuthSessionController controller;
  final bool requiresAuthentication;
  final bool requiresAdminAdmission;
  final String loginPath;
  final String homePath;

  String? redirect(BuildContext context, GoRouterState state) {
    final gate = decideAuthGate(
      status: controller.state.status,
      isSignedIn: controller.isSignedIn,
      adminAdmission: controller.adminAdmission,
      requiresAuthentication: requiresAuthentication,
      requiresAdminAdmission: requiresAdminAdmission,
      isLoginRoute: AppRoutes.isLoginLocation(state.matchedLocation),
    );
    switch (gate) {
      case AuthGate.allow:
      case AuthGate.wait:
        return null;
      case AuthGate.redirectToLogin:
        return loginPath;
      case AuthGate.redirectToHome:
        return homePath;
    }
  }

  /// 可直接作为 `GoRouter(redirect: ...)` 传入。
  FutureOr<String?> call(BuildContext context, GoRouterState state) =>
      redirect(context, state);
}
