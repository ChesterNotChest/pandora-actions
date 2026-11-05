import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/admin_app.dart';
import 'package:pandora_actions/admin/features/audit/audit_repository.dart';
import 'package:pandora_actions/admin/features/goal/goal_repository.dart';
import 'package:pandora_actions/admin/features/goal_archive/goal_archive_repository.dart';
import 'package:pandora_actions/admin/features/home/admin_home_repository.dart';
import 'package:pandora_actions/admin/features/organization/organization_models.dart';
import 'package:pandora_actions/admin/features/organization/widgets/organization_common.dart';
import 'package:pandora_actions/admin/features/personnel/personnel_models.dart';
import 'package:pandora_actions/admin/shell/admin_page_bindings.dart';
import 'package:pandora_actions/admin/shell/admin_page_dependencies.dart';
import 'package:pandora_actions/admin/shell/admin_session.dart';

import '../personnel/support/fake_personnel_repository.dart' hide adminViewer;
import '../shell/support/admin_shell_test_support.dart';
import 'organization_test_support.dart';

/// 真实 production bindings + GoRouter 的跨页闭环：
/// 人员详情 -> 组织页（弹层不得挡住目的页）-> 明确返回 -> 原人员详情刷新。
void main() {
  OrganizationOverview routerOverview() {
    const member = OrgPerson(
      id: 'u-1',
      name: '张三',
      position: OrgPosition.employee,
      departmentIds: <String>{'d1'},
    );
    const team = OrgTeam(
      id: 't1',
      name: 'A 组',
      departmentId: 'd1',
      leader: personLead1,
      members: <OrgPerson>[member],
    );
    const department = OrgDepartment(
      id: 'd1',
      name: '研发部',
      leader: personDeptHead,
      teams: <OrgTeam>[team],
      members: <OrgPerson>[personDeptHead, personLead1, member],
    );
    return const OrganizationOverview(
      viewer: adminViewer,
      snapshot: OrganizationSnapshot(
        departments: <OrgDepartment>[department],
        directory: <OrgPerson>[personDeptHead, personLead1, member],
      ),
    );
  }

  testWidgets('人员详情进入组织维护，返回按钮可取回并刷新原人员详情', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final personnel = FakePersonnelRepository(
      records: <Personnel>[testPersonnel(id: 'u-1', name: '张三')],
    );
    final organization = FakeOrganizationRepository(overview: routerOverview());
    final dependencies = AdminPageDependencies(
      home: const UnconnectedAdminHomeRepository(),
      organization: organization,
      personnel: personnel,
      goals: const UnavailableAdminGoalRepository(),
      goalArchive: const UnavailableGoalArchiveRepository(),
      audit: const UnavailableAdminAuditRepository(),
    );

    await tester.pumpWidget(
      AdminApp(
        session: admittedSession(),
        dependencies: dependencies,
        bindings: AdminPageBindings.production,
        initialLocation: '/personnel?userId=u-1',
      ),
    );
    await tester.pumpAndSettle(
      const Duration(milliseconds: 50),
      EnginePhase.sendSemanticsUpdate,
      const Duration(seconds: 10),
    );

    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text('张三'), findsWidgets);
    final departmentLink = find.byKey(
      const Key('personnel-affiliation-department-d1'),
    );
    await tester.ensureVisible(departmentLink);
    await tester.pumpAndSettle();
    await tester.tap(departmentLink);
    await tester.pumpAndSettle(
      const Duration(milliseconds: 50),
      EnginePhase.sendSemanticsUpdate,
      const Duration(seconds: 10),
    );

    // 目的页必须可交互，旧弹层不得盖住组织页。
    final returnButton = find.byKey(OrganizationKeys.returnToOrigin);
    expect(returnButton.hitTestable(), findsOneWidget);
    expect(find.byKey(OrganizationKeys.detail).hitTestable(), findsOneWidget);
    expect(find.byType(AlertDialog).hitTestable(), findsNothing);
    expect(find.textContaining('从人员详情进入'), findsWidgets);

    // 在组织页真实移除团队成员关系，返回后人员详情应重新读取。
    await tester.tap(find.byKey(OrganizationKeys.teamNode('t1')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(OrganizationKeys.removeMember('u-1')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(OrganizationKeys.removeMember('u-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(OrganizationKeys.dialogSubmit));
    await tester.pumpAndSettle();
    expect(find.byKey(OrganizationKeys.memberRow('u-1')), findsNothing);

    await tester.tap(returnButton);
    await tester.pumpAndSettle(
      const Duration(milliseconds: 50),
      EnginePhase.sendSemanticsUpdate,
      const Duration(seconds: 10),
    );

    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text('张三'), findsWidgets);
    expect(find.textContaining('A 组'), findsNothing);
    expect(find.textContaining('研发部 · 部门成员'), findsOneWidget);
  });

  testWidgets('同一用户职位变化会重建组织页并重新读取', (tester) async {
    final personnel = FakePersonnelRepository(
      records: <Personnel>[testPersonnel(id: 'u-1', name: '张三')],
    );
    final organization = FakeOrganizationRepository(overview: routerOverview());
    final dependencies = AdminPageDependencies(
      home: const UnconnectedAdminHomeRepository(),
      organization: organization,
      personnel: personnel,
      goals: const UnavailableAdminGoalRepository(),
      goalArchive: const UnavailableGoalArchiveRepository(),
      audit: const UnavailableAdminAuditRepository(),
    );
    final session = admittedSession();
    await tester.pumpWidget(
      AdminApp(
        session: session,
        dependencies: dependencies,
        bindings: AdminPageBindings.production,
        initialLocation: '/org',
      ),
    );
    await tester.pumpAndSettle(
      const Duration(milliseconds: 50),
      EnginePhase.sendSemanticsUpdate,
      const Duration(seconds: 10),
    );
    expect(organization.loadCount, 1);

    session.emit(
      const AdminSessionSnapshot(
        status: AdminAdmissionStatus.admitted,
        principal: AdminPrincipal(
          userId: 'u-admin-1',
          displayName: '管理员甲',
          position: AdminPosition.departmentHead,
        ),
      ),
    );
    await tester.pumpAndSettle(
      const Duration(milliseconds: 50),
      EnginePhase.sendSemanticsUpdate,
      const Duration(seconds: 10),
    );

    expect(organization.loadCount, 2, reason: '同一用户职位变化必须形成新页面代际');
  });
}
