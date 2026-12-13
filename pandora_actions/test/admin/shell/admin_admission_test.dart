import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/shell/admin_auth_adapter.dart';
import 'package:pandora_actions/admin/shell/admin_login_gate.dart';
import 'package:pandora_actions/admin/shell/admin_nav_rail.dart';
import 'package:pandora_actions/admin/shell/admin_routes.dart';
import 'package:pandora_actions/admin/shell/admin_session.dart';
import 'package:pandora_actions/admin/shell/admin_work_area.dart';
import 'package:pandora_actions/core/auth/auth.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';

import '../../api_admin/support/test_admin_api.dart';
import '../customers/import_test_support.dart';
import 'support/admin_shell_test_support.dart';

/// 主规格「管理端登录不按职位拦截」的行为验证。
void main() {
  group('管理端登录不按职位拦截', () {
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

    testWidgets('employeeCanEnterAdminWorkspace', (tester) async {
      final session = admittedSession(
        position: AdminPosition.employee,
        displayName: '员工丙',
      );

      await pumpAdminApp(tester, session: session);

      // 服务端签发准入后，员工与其它职位一样进入工作区。
      expect(find.byType(AdminWorkArea), findsOneWidget);
      expect(find.byType(AdminNavRail), findsOneWidget);
      expect(find.byType(AdminLoginGate), findsNothing);
      expect(find.text('职位：员工'), findsOneWidget);
      // 不出现按职位预设的固定拒绝。
      expect(find.textContaining('当前职位不能登录管理端'), findsNothing);
      expect(find.textContaining('职位不足'), findsNothing);
    });

    testWidgets('positionChangeDoesNotClearAdminSession', (tester) async {
      final session = admittedSession(
        position: AdminPosition.teamLead,
        displayName: '队长丁',
      );

      await pumpAdminApp(
        tester,
        session: session,
        initialLocation: AdminRoutes.personnel,
      );
      expect(find.byType(AdminWorkArea), findsOneWidget);
      expect(session.adminSessionActive, isTrue);

      // 职位变化只改变身份事实；服务端没有撤销管理端会话。
      session.emit(
        const AdminSessionSnapshot(
          status: AdminAdmissionStatus.admitted,
          principal: AdminPrincipal(
            userId: 'u-admin-1',
            displayName: '队长丁',
            position: AdminPosition.employee,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(AdminWorkArea), findsOneWidget);
      expect(find.byType(AdminLoginGate), findsNothing);
      expect(find.text('队长丁 · 员工'), findsOneWidget);
      expect(session.clearAdminSessionCalls, 0);
      expect(session.adminSessionActive, isTrue);
      expect(session.fieldSessionActive, isTrue);
    });
  });

  group('准入不扩大业务权限', () {
    testWidgets('客户导入FORBIDDEN不触发退出管理端', (tester) async {
      final session = admittedSession();
      final backend = MockBackend()
        ..handler = (_) async => apiFail('FORBIDDEN', '无权', status: 403);
      await pumpImport(tester, session, backend);
      await tester.pumpAndSettle();
      await tester.tap(find.text('预览'));
      await tester.pumpAndSettle();
      expect(backend.requests.single.url.path, '/api/customers/import/preview');
      expect(find.text('当前账号无权导入客户。'), findsOneWidget);
      expect(find.byType(AdminWorkArea), findsOneWidget);
      expect(session.adminSessionActive, isTrue);
      expect(session.clearAdminSessionCalls, 0);
      expect(session.reportAdmissionDeniedCalls, 0);
    });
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
      expect(find.textContaining('正在确认管理端登录'), findsOneWidget);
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
      expect(find.textContaining('正在确认管理端登录'), findsOneWidget);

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
      expect(find.textContaining('正在确认管理端登录'), findsNothing);
    });
  });

  group('服务端拒绝准入后退出管理端', () {
    testWidgets('服务端明确拒绝准入后清除管理端登录态并返回登录页', (tester) async {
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
      expect(find.textContaining('管理端会话已失效'), findsOneWidget);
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
      expect(find.textContaining('管理端会话已失效'), findsNothing);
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
    test('准入被服务端拒绝时不把原因归为职位', () {
      final snapshot = AdminSessionSnapshot.deniedBy(
        AdminDenialReason.notEligiblePosition,
      );
      final message = adminLoginStatusMessage(snapshot, null);
      expect(message, contains('管理端登录未被接受'));
      expect(message, contains('请重新登录'));
      expect(message, isNot(contains('职位')));
    });

    test('服务端撤销会话时提示重新登录且不归因职位', () {
      final snapshot = AdminSessionSnapshot.deniedBy(
        AdminDenialReason.downgradedToEmployee,
      );
      final message = adminLoginStatusMessage(snapshot, null);
      expect(message, contains('管理端会话已失效'));
      expect(message, contains('请重新登录'));
      expect(message, isNot(contains('职位')));
    });

    test('unknownWrongDisabled_showSameAuthFailure', () {
      // 服务端对未知账号、错误密码与停用账号统一返回 UNAUTHENTICATED；
      // 管理端只看到同一认证失败，不推断账号存在性或停用原因。
      final states = <AuthSessionState>[
        for (final _ in <String>['unknown', 'wrong-password', 'disabled'])
          const AuthSessionState(
            status: AuthStatus.signedOut,
            failure: AppFailure(
              FailureKind.unauthorized,
              message: '登录信息无效或已过期',
            ),
          ),
      ];

      final snapshots = states.map(mapAdminSessionState).toList();
      for (final snapshot in snapshots) {
        expect(snapshot.status, AdminAdmissionStatus.unauthenticated);
        expect(snapshot.isAdmitted, isFalse);
        expect(snapshot.isDenied, isFalse);
        expect(snapshot.principal, isNull);
      }

      final messages = snapshots
          .map((snapshot) => adminLoginStatusMessage(snapshot, null))
          .toSet();
      expect(messages, hasLength(1));
      expect(messages.single, isNot(contains('职位')));
      expect(messages.single, isNot(contains('停用')));
      expect(messages.single, isNot(contains('不存在')));
    });

    test('后端未连接时报告不可用而不是成功', () {
      expect(
        adminLoginStatusMessage(AdminSessionSnapshot.backendUnavailable, null),
        contains('暂不可用'),
      );
    });

    test('守卫记录的提示优先于端口说明', () {
      const notice = AdminAccessNotice(
        status: AdminAdmissionStatus.deniedDowngraded,
        message: '已退出管理端：会话已失效。',
      );
      final snapshot = AdminSessionSnapshot.deniedBy(
        AdminDenialReason.downgradedToEmployee,
      );
      expect(adminLoginStatusMessage(snapshot, notice), '已退出管理端：会话已失效。');
    });
  });
}
