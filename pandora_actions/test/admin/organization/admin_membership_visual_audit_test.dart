import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/organization/organization_models.dart';
import 'package:pandora_actions/admin/features/organization/widgets/organization_common.dart';
import 'package:pandora_actions/admin/features/personnel/personnel_models.dart';
import 'package:pandora_actions/admin/pages/admin_organization_page.dart';
import 'package:pandora_actions/admin/pages/admin_personnel_page.dart';
import 'package:pandora_actions/admin/shell/admin_routes.dart';

import '../personnel/support/fake_personnel_repository.dart'
    as personnel_support;
import '../ui_audit/web_ui_audit_support.dart';
import 'organization_test_support.dart';

/// 组织成员闭环的真实 Widget 渲染证据。
///
/// 这不是像素基线：用真实外壳、真实页面、完整部门成员关系，在用户要求的两个
/// 桌面尺寸与 light/dark 下渲染 PNG；断言只覆盖可证明的布局问题（异常、动作越界、
/// 详情不可用）。
void main() {
  const sizes = <Size>[Size(1493, 722), Size(1531, 730)];
  final output = _outputDirectory();

  for (final size in sizes) {
    for (final brightness in <Brightness>[Brightness.light, Brightness.dark]) {
      final viewport = viewportToken(size);
      final tone = brightness == Brightness.light ? 'light' : 'dark';
      testWidgets('组织页成员维护 $viewport $tone：真实渲染并输出截图', (
        WidgetTester tester,
      ) async {
        await pumpAuditPage(
          tester,
          viewport: size,
          location: AdminRoutes.organization,
          brightness: brightness,
          page: AdminOrganizationPage(
            repository: FakeOrganizationRepository(
              overview: auditMembershipOverview(),
            ),
            initialDepartmentId: 'd-product',
            onOpenPersonnel: (_) async {},
          ),
        );

        final errors = drainLayoutExceptions(tester);
        expect(errors, isEmpty, reason: '组织成员页 $viewport $tone 不应有布局异常');
        expect(find.byKey(OrganizationKeys.detail), findsOneWidget);
        expect(
          find.byKey(OrganizationKeys.addDepartmentMember),
          findsOneWidget,
        );
        expect(
          find.byKey(OrganizationKeys.departmentMemberRow('u-m1')),
          findsOneWidget,
        );
        final detail = tester.getRect(find.byKey(OrganizationKeys.detail));
        final add = tester.getRect(
          find.byKey(OrganizationKeys.addDepartmentMember),
        );
        expect(add.left, greaterThanOrEqualTo(detail.left));
        expect(add.right, lessThanOrEqualTo(detail.right));
        expect(add.bottom, lessThanOrEqualTo(detail.bottom));
        auditMeasure('membership.detail.$viewport.$tone', detail);
        auditMeasure('membership.add.$viewport.$tone', add);

        final path = await captureAuditPng(
          tester,
          'org-membership-$viewport-$tone',
          directory: output,
        );
        expect(File(path).existsSync(), isTrue);
        auditNote('membership screenshot=$path');
      });
    }
  }

  // 入口与布局补充证据：团队成员页、部门/团队添加表单、人员详情。
  // 只新增这四类场景，不重做已有部门页图片。
  for (final brightness in <Brightness>[Brightness.light, Brightness.dark]) {
    final tone = brightness == Brightness.light ? 'light' : 'dark';

    testWidgets('组织团队页 $tone：成员维护入口与布局', (WidgetTester tester) async {
      await pumpAuditPage(
        tester,
        viewport: const Size(1493, 722),
        location: AdminRoutes.organization,
        brightness: brightness,
        page: AdminOrganizationPage(
          repository: FakeOrganizationRepository(
            overview: auditMembershipOverview(),
          ),
          initialTeamId: 't-growth',
          onOpenPersonnel: (_) async {},
        ),
      );
      expect(drainLayoutExceptions(tester), isEmpty);
      expect(find.text('团队 · 归属部门：产品与体验设计部'), findsOneWidget);
      expect(find.byKey(OrganizationKeys.addMember), findsOneWidget);
      expect(find.byKey(OrganizationKeys.memberRow('u-m1')), findsOneWidget);
      final path = await captureAuditPng(
        tester,
        'org-team-members-1493x722-$tone',
        directory: output,
      );
      expect(File(path).existsSync(), isTrue);
      auditNote('team members screenshot=$path');
    });

    testWidgets('添加部门成员表单 $tone：真实渲染', (WidgetTester tester) async {
      await pumpAuditPage(
        tester,
        viewport: const Size(1493, 722),
        location: AdminRoutes.organization,
        brightness: brightness,
        page: AdminOrganizationPage(
          repository: FakeOrganizationRepository(
            overview: auditMembershipOverview(),
          ),
          initialDepartmentId: 'd-product',
          onOpenPersonnel: (_) async {},
        ),
      );
      await tester.tap(find.byKey(OrganizationKeys.addDepartmentMember));
      await tester.pumpAndSettle();
      expect(drainLayoutExceptions(tester), isEmpty);
      expect(find.byKey(OrganizationKeys.dialog), findsOneWidget);
      expect(find.textContaining('部门「产品与体验设计部」'), findsWidgets);
      final path = await captureAuditPng(
        tester,
        'org-add-department-member-1493x722-$tone',
        directory: output,
      );
      expect(File(path).existsSync(), isTrue);
      auditNote('add department dialog screenshot=$path');
    });

    testWidgets('添加团队成员表单 $tone：真实渲染', (WidgetTester tester) async {
      await pumpAuditPage(
        tester,
        viewport: const Size(1493, 722),
        location: AdminRoutes.organization,
        brightness: brightness,
        page: AdminOrganizationPage(
          repository: FakeOrganizationRepository(
            overview: auditMembershipOverview(),
          ),
          initialTeamId: 't-growth',
          onOpenPersonnel: (_) async {},
        ),
      );
      await tester.tap(find.byKey(OrganizationKeys.addMember));
      await tester.pumpAndSettle();
      expect(drainLayoutExceptions(tester), isEmpty);
      expect(find.byKey(OrganizationKeys.dialog), findsOneWidget);
      expect(find.textContaining('团队「增长与体验平台组」'), findsWidgets);
      final path = await captureAuditPng(
        tester,
        'org-add-team-member-1493x722-$tone',
        directory: output,
      );
      expect(File(path).existsSync(), isTrue);
      auditNote('add team dialog screenshot=$path');
    });

    testWidgets('人员详情归属 $tone：真实渲染', (WidgetTester tester) async {
      await pumpAuditPage(
        tester,
        viewport: const Size(1493, 722),
        location: AdminRoutes.personnel,
        brightness: brightness,
        page: AdminPersonnelPage(
          repository: personnel_support.FakePersonnelRepository(
            records: <Personnel>[
              personnel_support.testPersonnel(id: 'u-m1', name: '周予安'),
            ],
          ),
          viewer: personnel_support.adminViewer,
          organizationRepository: FakeOrganizationRepository(
            overview: auditMembershipOverview(),
          ),
          initialUserId: 'u-m1',
          onOpenOrganization: ({
            String? userId,
            String? departmentId,
            String? teamId,
          }) async {},
        ),
      );
      expect(drainLayoutExceptions(tester), isEmpty);
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.text('部门与团队归属'), findsOneWidget);
      expect(
        find.byKey(const Key('personnel-affiliation-department-d-product')),
        findsOneWidget,
      );
      final path = await captureAuditPng(
        tester,
        'personnel-membership-detail-1493x722-$tone',
        directory: output,
      );
      expect(File(path).existsSync(), isTrue);
      auditNote('personnel detail screenshot=$path');
    });
  }

  // 负责人缺部门：原表单错误区的恢复入口 + 显式确认窗口。
  testWidgets('负责人缺部门恢复入口与确认窗口 1493x722 light', (WidgetTester tester) async {
    await pumpAuditPage(
      tester,
      viewport: const Size(1493, 722),
      location: AdminRoutes.organization,
      page: AdminOrganizationPage(
        repository: FakeOrganizationRepository(
          overview: auditMembershipOverview(),
        ),
        initialTeamId: 't-growth',
        onOpenPersonnel: (_) async {},
      ),
    );
    await tester.tap(find.byKey(OrganizationKeys.assignLeader));
    await pumpUntilDialogSubmittable(tester);
    await selectPersonOption(
      tester,
      OrganizationKeys.formField(OrgFieldIds.leader),
      '梁知行（团队长）',
    );
    await tester.tap(find.byKey(OrganizationKeys.dialogSubmit));
    await pumpUntilKey(tester, OrganizationKeys.joinDepartment);
    final join = find.byKey(OrganizationKeys.joinDepartment);
    await tester.ensureVisible(join);
    await tester.tap(join);
    await pumpUntilKey(tester, OrganizationKeys.joinDepartmentDialog);
    await tester.pumpAndSettle();

    expect(drainLayoutExceptions(tester), isEmpty);
    expect(find.textContaining('梁知行'), findsWidgets);
    expect(find.textContaining('产品与体验设计部'), findsWidgets);
    expect(find.textContaining('请再次提交原操作'), findsWidgets);
    final path = await captureAuditPng(
      tester,
      'org-recovery-join-department-1493x722-light',
      directory: output,
    );
    expect(File(path).existsSync(), isTrue);
    auditNote('recovery confirmation screenshot=$path');
  });
}

Directory _outputDirectory() {
  final current = Directory.current;
  final repoRoot = current.path.endsWith('pandora_actions')
      ? current.parent
      : current;
  final output = Directory(
    <String>[
      repoRoot.path,
      '.cache',
      'ui-audit',
      'admin-membership-final',
    ].join(Platform.pathSeparator),
  );
  output.createSync(recursive: true);
  return output;
}

OrganizationOverview auditMembershipOverview() {
  const admin = OrgPerson(
    id: 'u-admin-1',
    name: '安管·管理员甲',
    position: OrgPosition.admin,
    departmentIds: <String>{'d-product', 'd-service'},
  );
  const departmentHead = OrgPerson(
    id: 'u-head-product',
    name: '林知远',
    position: OrgPosition.departmentHead,
    departmentIds: <String>{'d-product'},
  );
  const teamLead = OrgPerson(
    id: 'u-lead-growth',
    name: '陈望舒',
    position: OrgPosition.teamLeader,
    departmentIds: <String>{'d-product'},
  );
  const member1 = OrgPerson(
    id: 'u-m1',
    name: '周予安',
    position: OrgPosition.employee,
    departmentIds: <String>{'d-product'},
  );
  const member2 = OrgPerson(
    id: 'u-m2',
    name: '沈听澜',
    position: OrgPosition.employee,
    departmentIds: <String>{'d-product'},
  );
  const member3 = OrgPerson(
    id: 'u-m3',
    name: '顾南乔',
    position: OrgPosition.employee,
    departmentIds: <String>{'d-product'},
  );
  const serviceHead = OrgPerson(
    id: 'u-head-service',
    name: '许清和',
    position: OrgPosition.departmentHead,
    departmentIds: <String>{'d-service'},
  );
  const serviceMember = OrgPerson(
    id: 'u-service-1',
    name: '梁知行',
    position: OrgPosition.teamLeader,
    departmentIds: <String>{'d-service'},
  );
  const growthTeam = OrgTeam(
    id: 't-growth',
    name: '增长与体验平台组',
    departmentId: 'd-product',
    leader: teamLead,
    members: <OrgPerson>[member1, member2],
  );
  const serviceTeam = OrgTeam(
    id: 't-service',
    name: '企业服务设计组',
    departmentId: 'd-service',
    leader: serviceMember,
    members: <OrgPerson>[serviceMember],
  );
  const productDepartment = OrgDepartment(
    id: 'd-product',
    name: '产品与体验设计部',
    leader: departmentHead,
    teams: <OrgTeam>[growthTeam],
    members: <OrgPerson>[departmentHead, teamLead, member1, member2, member3],
  );
  const serviceDepartment = OrgDepartment(
    id: 'd-service',
    name: '企业服务部',
    leader: serviceHead,
    teams: <OrgTeam>[serviceTeam],
    members: <OrgPerson>[serviceHead, serviceMember],
  );
  return OrganizationOverview(
    viewer: const OrganizationViewer(
      userId: 'u-admin-1',
      displayName: '安管·管理员甲',
      position: OrgPosition.admin,
    ),
    snapshot: const OrganizationSnapshot(
      departments: <OrgDepartment>[productDepartment, serviceDepartment],
      directory: <OrgPerson>[
        admin,
        departmentHead,
        teamLead,
        member1,
        member2,
        member3,
        serviceHead,
        serviceMember,
      ],
    ),
  );
}
