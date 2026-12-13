import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/admin_app.dart';
import 'package:pandora_actions/admin/shell/admin_login_gate.dart';
import 'package:pandora_actions/admin/shell/admin_nav_rail.dart';
import 'package:pandora_actions/admin/shell/admin_page_bindings.dart';
import 'package:pandora_actions/admin/shell/admin_routes.dart';
import 'package:pandora_actions/admin/shell/admin_session.dart';
import 'package:pandora_actions/admin/shell/admin_work_area.dart';

import 'support/admin_shell_test_support.dart';

/// 管理端路由的深链、准入重定向与边界验证。
void main() {
  group('管理端路由', () {
    testWidgets('客户导入直达在准入后进入且未准入回登录页', (tester) async {
      await tester.runAsync(() => AdminPageBindings.loadAllBusinessCode());
      await pumpAdminApp(
        tester,
        session: admittedSession(),
        bindings: AdminPageBindings.production,
        initialLocation: '/customer-import',
      );
      expect(find.text('选择 Excel'), findsOneWidget);
      expect(find.byType(AdminWorkArea), findsOneWidget);
      for (final session in [
        FakeAdminSessionPort(),
        FakeAdminSessionPort(
          initial: AdminSessionSnapshot.deniedBy(
            AdminDenialReason.notEligiblePosition,
          ),
        ),
      ]) {
        await pumpAdminApp(
          tester,
          session: session,
          initialLocation: '/customer-import',
        );
        expect(find.byType(AdminLoginGate), findsOneWidget);
        expect(find.byType(AdminWorkArea), findsNothing);
      }
    });
    testWidgets('未认证时深层地址被送回登录页而不是工作区', (tester) async {
      final session = FakeAdminSessionPort(
        initial: const AdminSessionSnapshot(
          status: AdminAdmissionStatus.unauthenticated,
        ),
      );

      await pumpAdminApp(
        tester,
        session: session,
        initialLocation: AdminRoutes.personnel,
      );

      expect(find.byType(AdminLoginGate), findsOneWidget);
      expect(find.byType(AdminNavRail), findsNothing);
      expect(find.byType(AdminWorkArea), findsNothing);
      expect(find.text('测试页面：人员'), findsNothing);
    });

    testWidgets('已准入时访问 /login 回到首页', (tester) async {
      await pumpAdminApp(
        tester,
        session: admittedSession(),
        initialLocation: AdminRoutes.login,
      );

      expect(find.text('测试页面：首页'), findsOneWidget);
      expect(find.byType(AdminNavRail), findsOneWidget);
    });

    testWidgets('登录成功后从登录页进入首页', (tester) async {
      final session = FakeAdminSessionPort(
        initial: const AdminSessionSnapshot(
          status: AdminAdmissionStatus.unauthenticated,
        ),
      );

      await pumpAdminApp(
        tester,
        session: session,
        initialLocation: AdminRoutes.personnel,
      );
      expect(find.byType(AdminLoginGate), findsOneWidget);

      session.emit(
        AdminSessionSnapshot(
          status: AdminAdmissionStatus.admitted,
          principal: const AdminPrincipal(
            userId: 'u-admin-1',
            displayName: '管理员甲',
            position: AdminPosition.administrator,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(AdminLoginGate), findsNothing);
      expect(find.text('测试页面：首页'), findsOneWidget);
    });

    testWidgets('已准入时未知路径在工作区内显示未找到页面', (tester) async {
      await pumpAdminApp(
        tester,
        session: admittedSession(),
        initialLocation: '/not-a-page',
      );

      expect(find.byType(AdminNavRail), findsOneWidget);
      expect(find.byType(AdminWorkArea), findsOneWidget);
      expect(find.text('找不到该页面'), findsOneWidget);
    });

    testWidgets('未准入时未知路径不泄露工作区', (tester) async {
      await pumpAdminApp(
        tester,
        session: FakeAdminSessionPort(
          initial: const AdminSessionSnapshot(
            status: AdminAdmissionStatus.unavailable,
          ),
        ),
        initialLocation: '/not-a-page',
      );

      expect(find.byType(AdminLoginGate), findsOneWidget);
      expect(find.byType(AdminNavRail), findsNothing);
      expect(find.text('找不到该页面'), findsNothing);
    });

    testWidgets('未连接适配器时报告登录不可用且不自动进入工作区', (tester) async {
      // 默认端口：未接入后端适配器。
      await tester.pumpWidget(const AdminApp());
      await tester.pumpAndSettle();

      expect(find.byType(AdminLoginGate), findsOneWidget);
      expect(find.byType(AdminNavRail), findsNothing);
      expect(find.textContaining('管理端登录暂不可用'), findsOneWidget);
    });

    testWidgets('注入的共用登录界面替代默认登录视图', (tester) async {
      await pumpAdminApp(
        tester,
        session: FakeAdminSessionPort(
          initial: const AdminSessionSnapshot(
            status: AdminAdmissionStatus.unauthenticated,
          ),
        ),
        loginBuilder: (context) =>
            const Scaffold(body: Center(child: Text('共用登录界面'))),
      );

      expect(find.text('共用登录界面'), findsOneWidget);
      expect(find.byType(AdminLoginGate), findsNothing);
    });

    test('tasksRouteAndPageBindingsRemoved', () {
      expect(AdminRoutes.businessPaths, isNot(contains('/tasks')));
      expect(AdminRoutes.isWorkspacePath('/tasks'), isFalse);
      expect(AdminRoutes.capabilities.containsKey('/tasks'), isFalse);
      expect(AdminPageBindings.production.forPath('/tasks'), isNull);
    });

    testWidgets('系统信息旧地址不再提供页面，系统日志仍保留', (tester) async {
      expect(AdminRoutes.businessPaths, isNot(contains('/system')));
      expect(AdminPageBindings.production.forPath('/system'), isNull);
      expect(AdminRoutes.businessPaths, contains(AdminRoutes.audit));
      await pumpAdminApp(
        tester,
        session: admittedSession(),
        initialLocation: '/system',
      );
      expect(find.text('找不到该页面'), findsOneWidget);
      expect(find.text('系统信息'), findsNothing);
    });

    testWidgets('归档任务只读例外与普通tasks路由隔离', (tester) async {
      await pumpAdminApp(
        tester,
        session: admittedSession(),
        initialLocation: '/tasks',
      );

      expect(find.byType(AdminNavRail), findsOneWidget);
      expect(find.byType(AdminWorkArea), findsOneWidget);
      expect(find.text('找不到该页面'), findsOneWidget);
      // 不渲染任务页面，也不静默跳回首页冒充成功。
      expect(find.text('测试页面：首页'), findsNothing);
      expect(find.text('测试页面：任务'), findsNothing);
    });

    test('管理端路由不含员工端路径', () {
      const fieldPaths = <String>[
        '/calendar',
        '/journal',
        '/personal-top-tasks',
        '/ai',
        '/profile',
      ];
      for (final path in AdminRoutes.businessPaths) {
        expect(fieldPaths.contains(path), isFalse, reason: '$path 属于员工端');
      }
      expect(AdminRoutes.businessPaths.length, 8);
      expect(
        AdminRoutes.capabilities.keys.toSet(),
        AdminRoutes.businessPaths.toSet(),
      );
    });
  });
}
