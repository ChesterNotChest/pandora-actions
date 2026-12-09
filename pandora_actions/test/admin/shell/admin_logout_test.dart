import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/shell/admin_auth_adapter.dart';
import 'package:pandora_actions/admin/shell/admin_login_gate.dart';
import 'package:pandora_actions/admin/shell/admin_nav_rail.dart';
import 'package:pandora_actions/admin/shell/admin_routes.dart';
import 'package:pandora_actions/admin/shell/admin_session.dart';
import 'package:pandora_actions/admin/shell/admin_work_area.dart';
import 'package:pandora_actions/core/auth/auth.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/runtime/client_endpoint.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import '../../core/auth/fakes.dart';
import '../../core/auth/in_memory_session_store.dart';
import 'support/admin_shell_test_support.dart';

/// 主规格「管理端侧栏提供登出入口」的行为验证。
void main() {
  Finder logoutButton() => find.byKey(AdminSessionFooter.logoutButtonKey);

  group('侧栏底部登出入口', () {
    testWidgets('桌面与窄屏侧栏底部都可见，且非管理员职位也显示', (tester) async {
      addTearDown(tester.view.reset);
      for (final Size size in <Size>[
        const Size(1280, 800),
        const Size(720, 640),
      ]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;

        final session = admittedSession(
          position: AdminPosition.teamLead,
          displayName: '队长丁',
        );
        await pumpAdminApp(
          tester,
          session: session,
          initialLocation: AdminRoutes.home,
        );

        if (size.width < 760) {
          await tester.tap(
            find.byKey(const ValueKey<String>('admin-open-navigation')),
          );
          await tester.pumpAndSettle();
        }
        expect(
          find.descendant(
            of: find.byType(AdminNavRail),
            matching: logoutButton(),
          ),
          findsOneWidget,
          reason: '$size 下侧栏缺少登出入口',
        );
        expect(
          find.descendant(
            of: find.byType(AdminNavRail),
            matching: find.text('登出'),
          ),
          findsOneWidget,
          reason: '$size 下缺少明确的登出文字',
        );

        final PaperButton button = tester.widget<PaperButton>(logoutButton());
        expect(button.label, '登出');
        expect(button.icon, PaperGlyph.logout);
        expect(button.variant, PaperButtonVariant.secondary);
        expect(button.onPressed, isNotNull);
        expect(find.text('队长丁 · 团队长'), findsOneWidget);

        final Rect rail = tester.getRect(find.byType(AdminNavRail));
        final Rect identity = tester.getRect(find.text('队长丁 · 团队长'));
        final Rect logout = tester.getRect(logoutButton());
        expect(logout.left, greaterThanOrEqualTo(rail.left));
        expect(logout.right, lessThanOrEqualTo(rail.right + 0.01));
        expect(logout.bottom, lessThanOrEqualTo(rail.bottom + 0.01));
        expect(logout.top, greaterThan(identity.bottom));
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('点击先确认；取消保持登录，确认调用注入的退出动作并回登录页', (tester) async {
      final session = admittedSession(displayName: '管理员甲');
      await pumpAdminApp(
        tester,
        session: session,
        initialLocation: AdminRoutes.home,
      );

      await tester.tap(logoutButton());
      await tester.pumpAndSettle();

      expect(find.text('退出登录？'), findsOneWidget);
      expect(find.text('取消'), findsOneWidget);
      expect(find.text('确认退出'), findsOneWidget);
      expect(session.logoutCalls, 0);

      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();

      expect(find.text('退出登录？'), findsNothing);
      expect(session.logoutCalls, 0);
      expect(find.byType(AdminWorkArea), findsOneWidget);
      expect(find.byType(AdminLoginGate), findsNothing);

      await tester.tap(logoutButton());
      await tester.pumpAndSettle();
      await tester.tap(find.text('确认退出'));
      await tester.pumpAndSettle();

      expect(session.logoutCalls, 1);
      expect(session.adminSessionActive, isFalse);
      expect(session.fieldSessionActive, isTrue);
      expect(find.byType(AdminWorkArea), findsNothing);
      expect(find.byType(AdminLoginGate), findsOneWidget);
    });
  });

  group('复用真实会话退出流程', () {
    Future<
      (AuthSessionControllerAdminPort, FakeAuthRepository, InMemorySessionStore)
    >
    buildRealAdapter({AppFailure? logoutFailure}) async {
      final store = InMemorySessionStore();
      await store.write(
        ClientEndpoint.field,
        fakeSession(user: fakeUser(displayName: '员工甲')),
      );
      await store.write(
        ClientEndpoint.admin,
        fakeSession(
          endpoint: ClientEndpoint.admin,
          token: 'admin-token',
          adminAdmission: AdminAdmission.granted,
          user: fakeUser(
            id: 'u-team-1',
            username: 'team01',
            displayName: '队长丁',
            positionName: '团队长',
          ),
        ),
      );
      final repository = FakeAuthRepository(
        endpoint: ClientEndpoint.admin,
        logoutFailure: logoutFailure,
      );
      final controller = AuthSessionController(
        endpoint: ClientEndpoint.admin,
        repository: repository,
        store: store,
      );
      addTearDown(controller.dispose);
      await controller.restore();
      final adapter = AuthSessionControllerAdminPort(controller);
      addTearDown(adapter.dispose);
      return (adapter, repository, store);
    }

    testWidgets('确认后服务端撤销、清管理端本机会话并回登录页，员工端会话不变', (tester) async {
      final (adapter, repository, store) = await buildRealAdapter();
      await pumpAdminApp(
        tester,
        session: adapter,
        initialLocation: AdminRoutes.personnel,
      );
      expect(find.text('队长丁 · 团队长'), findsOneWidget);

      await tester.tap(logoutButton());
      await tester.pumpAndSettle();
      await tester.tap(find.text('确认退出'));
      await tester.pumpAndSettle();

      expect(repository.logoutCalls, 1);
      expect(repository.lastLogoutSession?.token, 'admin-token');
      expect(store.contains(ClientEndpoint.admin), isFalse);
      expect(store.contains(ClientEndpoint.field), isTrue);
      expect(find.byType(AdminWorkArea), findsNothing);
      expect(find.byType(AdminLoginGate), findsOneWidget);
    });

    testWidgets('撤销失败时保持登录并显示可重试提示，不宣称退出完成', (tester) async {
      final (adapter, repository, store) = await buildRealAdapter(
        logoutFailure: AppFailure.network(message: '退出请求暂时失败。'),
      );
      await pumpAdminApp(
        tester,
        session: adapter,
        initialLocation: AdminRoutes.personnel,
      );

      await tester.tap(logoutButton());
      await tester.pumpAndSettle();
      await tester.tap(find.text('确认退出'));
      await tester.pumpAndSettle();

      expect(repository.logoutCalls, 1);
      expect(store.contains(ClientEndpoint.admin), isTrue);
      expect(find.byType(AdminWorkArea), findsOneWidget);
      expect(find.byType(AdminLoginGate), findsNothing);
      expect(find.text('退出未完成，请重试。'), findsOneWidget);
      expect(find.text('登出'), findsOneWidget);
    });

    testWidgets('撤销结果无法确认（超时）时同样保持登录，不宣称退出完成', (tester) async {
      final (adapter, repository, store) = await buildRealAdapter(
        logoutFailure: AppFailure.timeout(message: '退出请求超时，结果未知。'),
      );
      await pumpAdminApp(
        tester,
        session: adapter,
        initialLocation: AdminRoutes.personnel,
      );

      await tester.tap(logoutButton());
      await tester.pumpAndSettle();
      await tester.tap(find.text('确认退出'));
      await tester.pumpAndSettle();

      expect(repository.logoutCalls, 1);
      expect(store.contains(ClientEndpoint.admin), isTrue);
      expect(find.byType(AdminWorkArea), findsOneWidget);
      expect(find.byType(AdminLoginGate), findsNothing);
      expect(find.text('退出未完成，请重试。'), findsOneWidget);
      expect(find.text('登出'), findsOneWidget);
    });
  });
}
