import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/auth/auth_route_guard.dart';
import 'package:pandora_actions/core/auth/auth_session.dart';
import 'package:pandora_actions/core/auth/auth_session_controller.dart';
import 'package:pandora_actions/core/runtime/client_endpoint.dart';

import 'fakes.dart';

void main() {
  group('登录守卫判定（纯函数）', () {
    AuthGate decide({
      AuthStatus status = AuthStatus.signedIn,
      bool isSignedIn = true,
      AdminAdmission admission = AdminAdmission.granted,
      bool requiresAuthentication = true,
      bool requiresAdminAdmission = false,
      bool isLoginRoute = false,
    }) =>
        decideAuthGate(
          status: status,
          isSignedIn: isSignedIn,
          adminAdmission: admission,
          requiresAuthentication: requiresAuthentication,
          requiresAdminAdmission: requiresAdminAdmission,
          isLoginRoute: isLoginRoute,
        );

    test('未登录访问受保护页面 → 回登录页', () {
      expect(
        decide(status: AuthStatus.signedOut, isSignedIn: false),
        AuthGate.redirectToLogin,
      );
    });

    test('恢复会话期间放行渲染（由外壳显示占位），不得当作未登录', () {
      expect(
        decide(status: AuthStatus.restoring, isSignedIn: false),
        AuthGate.wait,
      );
      expect(
        decide(status: AuthStatus.unknown, isSignedIn: false),
        AuthGate.wait,
      );
    });

    test('已登录访问公开页面 → 放行', () {
      expect(
        decide(requiresAuthentication: false),
        AuthGate.allow,
      );
    });

    test('已登录访问登录页 → 回首页，避免停在登录页', () {
      expect(decide(isLoginRoute: true), AuthGate.redirectToHome);
    });

    test('未登录或准入不足时停留在登录页', () {
      expect(
        decide(status: AuthStatus.signedOut, isSignedIn: false, isLoginRoute: true),
        AuthGate.allow,
      );
      expect(
        decide(
          admission: AdminAdmission.denied,
          isLoginRoute: true,
          requiresAdminAdmission: true,
        ),
        AuthGate.allow,
      );
    });

    test('管理端准入不足 → 不得进入工作区', () {
      expect(
        decide(
          admission: AdminAdmission.denied,
          requiresAdminAdmission: true,
        ),
        AuthGate.redirectToLogin,
      );
      expect(
        decide(
          admission: AdminAdmission.unavailable,
          requiresAdminAdmission: true,
        ),
        AuthGate.redirectToLogin,
      );
    });

    test('员工端不要求管理端准入：员工会话照常放行', () {
      expect(
        decide(admission: AdminAdmission.notApplicable),
        AuthGate.allow,
      );
    });
  });

  group('守卫接线', () {
    test('员工端守卫拒绝把管理端准入开关用在员工端', () {
      final controller = AuthSessionController(
        endpoint: ClientEndpoint.field,
        repository: FakeAuthRepository(),
        store: FailingSessionStore(),
      );
      addTearDown(controller.dispose);

      expect(
        () => AuthRouteGuard(
          controller: controller,
          requiresAdminAdmission: true,
        ),
        throwsArgumentError,
      );
    });

    test('未登录时管理端守卫指向登录路径', () {
      final controller = AuthSessionController(
        endpoint: ClientEndpoint.admin,
        repository: FakeAuthRepository(endpoint: ClientEndpoint.admin),
        store: FailingSessionStore(),
      );
      addTearDown(controller.dispose);
      final guard = AuthRouteGuard(
        controller: controller,
        requiresAdminAdmission: true,
      );

      expect(guard.loginPath, '/login');
      expect(guard.homePath, '/');
    });
  });
}
