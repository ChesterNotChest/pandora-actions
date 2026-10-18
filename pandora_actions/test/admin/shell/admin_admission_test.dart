import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/shell/admin_login_gate.dart';
import 'package:pandora_actions/admin/shell/admin_nav_rail.dart';
import 'package:pandora_actions/admin/shell/admin_routes.dart';
import 'package:pandora_actions/admin/shell/admin_session.dart';
import 'package:pandora_actions/admin/shell/admin_work_area.dart';

import 'support/admin_shell_test_support.dart';

/// 主规格「管理端登录须具备职位准入资格」的行为验证。
void main() {
  group('允许的职位', () {
    testWidgets('管理员、创始人、部门老总、团队长均可进入管理端工作区', (tester) async {
      const positions = <AdminPosition>[
        AdminPosition.administrator,
        AdminPosition.founder,
        AdminPosition.departmentHead,
        AdminPosition.teamLead,
      ];

      for (final position in positions) {
        await pumpAdminApp(
          tester,
          session: admittedSession(position: position),
        );

        expect(
          find.byType(AdminWorkArea),
          findsOneWidget,
          reason: '${position.label} 未进入工作区',
        );
        expect(
          find.byType(AdminLoginGate),
          findsNothing,
          reason: '${position.label} 不应停留在登录页',
        );
        expect(find.text('职位：${position.label}'), findsOneWidget);
      }
    });
  });

  group('拒绝员工', () {
    testWidgets('员工凭正确凭据不进入工作区并提示没有管理端登录资格', (tester) async {
      final session = FakeAdminSessionPort(
        initial: AdminSessionSnapshot.deniedBy(
          AdminDenialReason.notEligiblePosition,
          principal: const AdminPrincipal(
            userId: 'u-employee-1',
            displayName: '员工丙',
            position: AdminPosition.employee,
          ),
        ),
      );

      await pumpAdminApp(tester, session: session);

      expect(find.byType(AdminWorkArea), findsNothing);
      expect(find.byType(AdminNavRail), findsNothing);
      expect(find.textContaining('没有管理端登录资格'), findsOneWidget);
      // 不是“登录成功但没有权限”：没有工作区、没有导航、没有业务数据。
      expect(find.text('测试页面：首页'), findsNothing);
    });

    testWidgets('员工直接访问深层地址仍停在登录页', (tester) async {
      final session = FakeAdminSessionPort(
        initial: AdminSessionSnapshot.deniedBy(
          AdminDenialReason.notEligiblePosition,
          principal: const AdminPrincipal(
            userId: 'u-employee-1',
            displayName: '员工丙',
            position: AdminPosition.employee,
          ),
        ),
      );

      await pumpAdminApp(
        tester,
        session: session,
        initialLocation: AdminRoutes.organization,
      );

      expect(find.text('测试页面：组织'), findsNothing);
      expect(find.textContaining('没有管理端登录资格'), findsOneWidget);
    });
  });

  group('准入不扩大业务权限', () {
    testWidgets('获准入的老总与队长也只得到页面上下文，外壳不代发业务动作', (tester) async {
      for (final position in <AdminPosition>[
        AdminPosition.departmentHead,
        AdminPosition.teamLead,
      ]) {
        await pumpAdminApp(
          tester,
          session: admittedSession(position: position),
          initialLocation: AdminRoutes.goals,
        );

        expect(find.text('测试页面：目标'), findsOneWidget);
        for (final action in <String>['新建目标', '编辑', '归档', '删除', '移出配置']) {
          expect(
            find.text(action),
            findsNothing,
            reason: '${position.label} 登录不应获得业务动作 $action',
          );
        }
      }
    });
  });

  group('准入结论尚未取得', () {
    testWidgets('恢复会话期间不展示工作区，也不跳到登录页', (tester) async {
      final session = FakeAdminSessionPort(
        initial: AdminSessionSnapshot.checking,
      );

      await pumpAdminApp(
        tester,
        session: session,
        initialLocation: AdminRoutes.personnel,
      );

      expect(find.byType(AdminWorkArea), findsNothing);
      expect(find.byType(AdminNavRail), findsNothing);
      expect(find.byType(AdminLoginGate), findsNothing);
      expect(find.text('测试页面：人员'), findsNothing);
      expect(find.textContaining('正在确认管理端准入'), findsOneWidget);
    });

    testWidgets('结论到达后按结论进入工作区或返回登录页', (tester) async {
      final session = FakeAdminSessionPort(
        initial: AdminSessionSnapshot.checking,
      );

      await pumpAdminApp(
        tester,
        session: session,
        initialLocation: AdminRoutes.personnel,
      );
      expect(find.textContaining('正在确认管理端准入'), findsOneWidget);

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

      expect(find.byType(AdminWorkArea), findsOneWidget);
      expect(find.text('测试页面：人员'), findsOneWidget);
      expect(find.textContaining('正在确认管理端准入'), findsNothing);
    });
  });

  group('降级后退出管理端', () {
    testWidgets('下一次管理端请求被拒后清除管理端登录态并返回登录页', (tester) async {
      final session = admittedSession(
        position: AdminPosition.teamLead,
        displayName: '队长丁',
      );

      await pumpAdminApp(
        tester,
        session: session,
        initialLocation: AdminRoutes.personnel,
      );
      expect(find.text('测试页面：人员'), findsOneWidget);
      expect(session.adminSessionActive, isTrue);

      await session.reportAdmissionDenied(
        AdminDenialReason.downgradedToEmployee,
      );
      await tester.pumpAndSettle();

      // 工作区不再展示，回到管理端登录页。
      expect(find.byType(AdminWorkArea), findsNothing);
      expect(find.byType(AdminNavRail), findsNothing);
      expect(find.byType(AdminLoginGate), findsOneWidget);
      expect(find.textContaining('管理端登录态已清除'), findsOneWidget);
      // 管理端登录态被清除一次；员工端会话不受影响。
      expect(session.clearAdminSessionCalls, 1);
      expect(session.adminSessionActive, isFalse);
      expect(session.fieldSessionActive, isTrue);
    });

    testWidgets('重新登录后工作区恢复且提示消失', (tester) async {
      final session = admittedSession();
      await pumpAdminApp(tester, session: session);

      await session.reportAdmissionDenied(
        AdminDenialReason.downgradedToEmployee,
      );
      await tester.pumpAndSettle();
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

      expect(find.byType(AdminWorkArea), findsOneWidget);
      expect(find.byType(AdminLoginGate), findsNothing);
      expect(find.textContaining('管理端登录态已清除'), findsNothing);
    });

    testWidgets('普通业务权限不足不触发退出管理端', (tester) async {
      final session = admittedSession(position: AdminPosition.departmentHead);
      final context = await pumpAdminAppAndCaptureContext(
        tester,
        session: session,
      );

      // 已认证但无权（FORBIDDEN）不是准入拒绝：不调用 reportAdmissionDenied。
      expect(session.reportAdmissionDeniedCalls, 0);
      expect(AdminSessionScope.sessionOf(context), same(session));
      expect(find.byType(AdminWorkArea), findsOneWidget);
    });
  });

  group('管理端登录状态说明', () {
    test('无资格时提示没有管理端登录资格', () {
      final snapshot = AdminSessionSnapshot.deniedBy(
        AdminDenialReason.notEligiblePosition,
      );
      expect(adminLoginStatusMessage(snapshot, null), contains('没有管理端登录资格'));
    });

    test('降级时说明已清除管理端登录态且员工端不受影响', () {
      final snapshot = AdminSessionSnapshot.deniedBy(
        AdminDenialReason.downgradedToEmployee,
      );
      final message = adminLoginStatusMessage(snapshot, null);
      expect(message, contains('管理端登录态已清除'));
      expect(message, contains('员工端登录不受影响'));
    });

    test('后端未连接时报告不可用而不是成功', () {
      expect(
        adminLoginStatusMessage(AdminSessionSnapshot.backendUnavailable, null),
        contains('未连接'),
      );
    });

    test('守卫记录的提示优先于端口说明', () {
      const notice = AdminAccessNotice(
        status: AdminAdmissionStatus.deniedDowngraded,
        message: '已退出管理端：职位已变更。',
      );
      final snapshot = AdminSessionSnapshot.deniedBy(
        AdminDenialReason.downgradedToEmployee,
      );
      expect(adminLoginStatusMessage(snapshot, notice), '已退出管理端：职位已变更。');
    });
  });
}
