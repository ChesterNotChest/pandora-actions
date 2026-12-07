import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/admin/features/personnel/widgets/personnel_detail_pane.dart';

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:pandora_actions/admin/loading/admin_font_manifest_bootstrap.dart';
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
  setUpAll(() async {
    await AdminPageBindings.loadAllBusinessCode();
  });
  testWidgets('组织人员上下文双向刷新', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final personnel = FakePersonnelRepository(
      records: <Personnel>[
        testPersonnel(id: 'u-1', name: '张三'),
        testPersonnel(id: 'u-2', name: '李四'),
      ],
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
      _routerApp(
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

    expect(find.byType(PersonnelDetailPane), findsOneWidget);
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
    expect(find.byKey(OrganizationKeys.tree).hitTestable(), findsOneWidget);
    expect(find.byType(AlertDialog).hitTestable(), findsNothing);
    expect(find.textContaining('从人员详情进入'), findsWidgets);

    // 通过实际拖拽回部门成员栈，保留部门。
    final member = find.text('张三').hitTestable().first;
    final destination = find.byKey(
      const ValueKey('org.drop.departmentMember.d1'),
    );
    await tester.ensureVisible(destination);
    await tester.pumpAndSettle();
    await tester.dragFrom(
      tester.getCenter(member),
      tester.getCenter(destination) - tester.getCenter(member),
    );
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(organization.placements, hasLength(1));

    await tester.tap(returnButton);
    await tester.pumpAndSettle(
      const Duration(milliseconds: 50),
      EnginePhase.sendSemanticsUpdate,
      const Duration(seconds: 10),
    );

    expect(find.byType(PersonnelDetailPane), findsOneWidget);
    expect(find.text('张三'), findsWidgets);
    expect(find.textContaining('A 组'), findsNothing);
    expect(find.textContaining('研发部 · 部门成员'), findsOneWidget);
    await tester.tap(find.byKey(const Key('personnel-row-u-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('personnel-row-u-2')));
    await tester.pumpAndSettle();
    expect(personnel.calls, contains('load(u-2)'));
  });

  testWidgets('非详情入口从组织返回仍刷新当前人员', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final personnel = FakePersonnelRepository(
      records: [testPersonnel(id: 'u-1', name: '张三')],
    );
    await tester.pumpWidget(
      _routerApp(
        session: admittedSession(),
        dependencies: AdminPageDependencies(
          home: const UnconnectedAdminHomeRepository(),
          organization: FakeOrganizationRepository(overview: routerOverview()),
          personnel: personnel,
          goals: const UnavailableAdminGoalRepository(),
          goalArchive: const UnavailableGoalArchiveRepository(),
          audit: const UnavailableAdminAuditRepository(),
        ),
        bindings: AdminPageBindings.production,
        initialLocation: '/personnel?userId=u-1',
      ),
    );
    await tester.pumpAndSettle();
    final before = personnel.calls.where((call) => call == 'load(u-1)').length;
    // Create-and-assign navigation does not run the detail pane's organization action.
    unawaited(
      GoRouter.of(tester.element(find.byType(PersonnelDetailPane)))
          .push<void>('/org?userId=u-1&from=personnel'),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(OrganizationKeys.returnToOrigin));
    await tester.pumpAndSettle();
    expect(
      personnel.calls.where((call) => call == 'load(u-1)').length,
      greaterThan(before),
    );
    expect(find.byType(PersonnelDetailPane), findsOneWidget);
  });

  testWidgets('从组织成员进入人员页直接选中该成员', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final personnel = FakePersonnelRepository(
      records: [
        testPersonnel(id: 'u-2', name: '李四'),
        testPersonnel(id: 'u-1', name: '张三'),
      ],
    );
    final dependencies = AdminPageDependencies(
      home: const UnconnectedAdminHomeRepository(),
      organization: FakeOrganizationRepository(overview: routerOverview()),
      personnel: personnel,
      goals: const UnavailableAdminGoalRepository(),
      goalArchive: const UnavailableGoalArchiveRepository(),
      audit: const UnavailableAdminAuditRepository(),
    );
    await tester.pumpWidget(
      _routerApp(
        session: admittedSession(),
        dependencies: dependencies,
        bindings: AdminPageBindings.production,
        initialLocation: '/org?deptId=d1',
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('张三').hitTestable().first);
    await tester.pumpAndSettle();
    expect(find.byType(PersonnelDetailPane), findsOneWidget);
    expect(
      tester
          .widget<PersonnelDetailPane>(find.byType(PersonnelDetailPane))
          .userId,
      'u-1',
    );
    expect(personnel.calls, contains('load(u-1)'));
  });

  for (final returnPath in ['侧栏', '系统返回']) {
    testWidgets('组织返回后可再次选择同人和不同人：$returnPath', (tester) async {
      tester.view.physicalSize = const Size(1400, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final personnel = FakePersonnelRepository(
        records: [
          testPersonnel(id: 'u-1', name: '张三'),
          testPersonnel(id: 'u-2', name: '李四'),
        ],
      );
      final dependencies = AdminPageDependencies(
        home: const UnconnectedAdminHomeRepository(),
        organization: FakeOrganizationRepository(overview: routerOverview()),
        personnel: personnel,
        goals: const UnavailableAdminGoalRepository(),
        goalArchive: const UnavailableGoalArchiveRepository(),
        audit: const UnavailableAdminAuditRepository(),
      );
      await tester.pumpWidget(
        _routerApp(
          session: admittedSession(),
          dependencies: dependencies,
          bindings: AdminPageBindings.production,
          initialLocation: '/personnel?userId=u-1',
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('personnel-search')), '张');
      await tester.tap(find.byTooltip('搜索'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('personnel-sort-realName')));
      await tester.pumpAndSettle();
      final link = find.byKey(const Key('personnel-affiliation-department-d1'));
      await tester.ensureVisible(link);
      await tester.tap(link);
      await tester.pumpAndSettle();
      expect(find.byKey(OrganizationKeys.tree), findsOneWidget);
      if (returnPath == '侧栏') {
        await tester.tap(find.byKey(const Key('admin-nav-personnel')));
      } else {
        await tester.binding.handlePopRoute();
      }
      await tester.pumpAndSettle();
      expect(find.byType(PersonnelDetailPane), findsOneWidget);
      expect(
        tester
            .widget<PaperTextField>(find.byKey(const Key('personnel-search')))
            .controller!
            .text,
        '张',
      );
      expect(find.text('姓名 ↑'), findsOneWidget);
      await tester.tap(find.byKey(const Key('personnel-row-u-1')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('personnel-search')), '');
      await tester.tap(find.byTooltip('搜索'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('personnel-row-u-2')));
      await tester.pumpAndSettle();
      expect(personnel.calls, contains('load(u-2)'));
      expect(
        tester
            .widget<PersonnelDetailPane>(find.byType(PersonnelDetailPane))
            .userId,
        'u-2',
      );
    });
  }

  testWidgets('侧栏离页前确认资料草稿，取消保留且放弃后导航', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final personnel = FakePersonnelRepository(
      records: [testPersonnel(id: 'u-1', name: '张三', phone: '13800138000')],
    );
    final dependencies = AdminPageDependencies(
      home: const UnconnectedAdminHomeRepository(),
      organization: FakeOrganizationRepository(overview: routerOverview()),
      personnel: personnel,
      goals: const UnavailableAdminGoalRepository(),
      goalArchive: const UnavailableGoalArchiveRepository(),
      audit: const UnavailableAdminAuditRepository(),
    );
    await tester.pumpWidget(
      _routerApp(
        session: admittedSession(),
        dependencies: dependencies,
        bindings: AdminPageBindings.production,
        initialLocation: '/personnel?userId=u-1',
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('编辑资料'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('personnel-inline-name')),
      '张五',
    );
    await tester.tap(find.byKey(const Key('admin-nav-organization')));
    await tester.pumpAndSettle();
    expect(find.text('尚有未保存的资料'), findsOneWidget);
    await tester.tap(find.text('继续编辑'));
    await tester.pumpAndSettle();
    expect(find.text('张五'), findsOneWidget);
    expect(find.byType(PersonnelDetailPane), findsOneWidget);
    await tester.tap(find.byKey(const Key('admin-nav-organization')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('放弃修改'));
    await tester.pumpAndSettle();
    expect(find.byKey(OrganizationKeys.tree), findsOneWidget);
    expect(personnel.updateCallCount, 0);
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
      _routerApp(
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

AdminApp _routerApp({
  required AdminSessionPort session,
  required AdminPageDependencies dependencies,
  required AdminPageBindings bindings,
  required String initialLocation,
}) {
  return AdminApp(
    session: session,
    dependencies: dependencies,
    bindings: bindings,
    initialLocation: initialLocation,
    fontManifestLoader: () async => primaryOnlyAdminWebFontManifest(),
    preparation: FakeAdminWorkspacePreparation(),
  );
}

OrganizationOverview routerOverview() {
  const member = OrgPerson(
    id: 'u-1',
    name: '张三',
    position: OrgPosition.employee,
    departmentId: 'd1',
    teamId: 't1',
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
