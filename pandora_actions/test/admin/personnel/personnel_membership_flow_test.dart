import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/organization/organization_failure.dart';
import 'package:pandora_actions/admin/features/organization/organization_models.dart';
import 'package:pandora_actions/admin/features/personnel/personnel_models.dart';
import 'package:pandora_actions/admin/pages/admin_personnel_page.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import '../organization/organization_test_support.dart' hide adminViewer;
import 'support/fake_personnel_repository.dart';

void main() {
  Future<void> pumpFrames(WidgetTester tester, {int frames = 30}) async {
    for (int i = 0; i < frames; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> pumpPage(
    WidgetTester tester, {
    required FakePersonnelRepository repository,
    required OrganizationOverview overview,
    PersonnelOperator? viewer = adminViewer,
    String? initialUserId,
    Future<void> Function({
      String? userId,
      String? departmentId,
      String? teamId,
    })?
    onOpenOrganization,
    OrganizationRepositoryOverride? organizationOverride,
  }) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final organization =
        organizationOverride?.repository ??
        FakeOrganizationRepository(overview: overview);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: MediaQuery(
          data: const MediaQueryData(size: Size(1400, 900)),
          child: AdminPersonnelPage(
            repository: repository,
            viewer: viewer,
            organizationRepository: organization,
            initialUserId: initialUserId,
            onOpenOrganization: onOpenOrganization,
          ),
        ),
      ),
    );
    await pumpFrames(tester);
  }

  const orgAdminViewer = OrganizationViewer(
    userId: 'u-admin',
    displayName: '安管',
    position: OrgPosition.admin,
  );

  OrganizationOverview overviewFor({
    OrganizationViewer viewer = orgAdminViewer,
    bool includeMember = true,
    String memberId = 'u-1',
    String memberName = '张三',
  }) {
    final member = OrgPerson(
      id: memberId,
      name: memberName,
      position: OrgPosition.employee,
      departmentIds: includeMember ? <String>{'d1'} : const <String>{},
    );
    final team = OrgTeam(
      id: 't1',
      name: 'A 组',
      departmentId: 'd1',
      leader: personLead1,
      members: includeMember ? <OrgPerson>[member] : const <OrgPerson>[],
    );
    final department = OrgDepartment(
      id: 'd1',
      name: '研发部',
      leader: personDeptHead,
      teams: <OrgTeam>[team],
      members: includeMember
          ? <OrgPerson>[personDeptHead, personLead1, member]
          : <OrgPerson>[personDeptHead, personLead1],
    );
    return OrganizationOverview(
      viewer: viewer,
      snapshot: OrganizationSnapshot(
        departments: <OrgDepartment>[department],
        directory: <OrgPerson>[personDeptHead, personLead1, member],
      ),
    );
  }

  group('人员详情部门与团队归属', () {
    testWidgets('展示真实多部门/团队角色，并可携带用户与节点进入维护', (tester) async {
      final repository = FakePersonnelRepository(
        records: <Personnel>[
          testPersonnel(id: 'u-2', name: '李四'),
          testPersonnel(id: 'u-1', name: '张三'),
        ],
      );
      final calls = <Map<String, String?>>[];
      await pumpPage(
        tester,
        repository: repository,
        overview: overviewFor(),
        initialUserId: 'u-1',
        onOpenOrganization:
            ({String? userId, String? departmentId, String? teamId}) async {
              calls.add(<String, String?>{
                'userId': userId,
                'departmentId': departmentId,
                'teamId': teamId,
              });
            },
      );

      final dialog = find.byType(AlertDialog);
      expect(dialog, findsOneWidget);
      expect(
        find.descendant(of: dialog, matching: find.text('张三')),
        findsWidgets,
        reason: '按 userId 直接打开指定人员，而不是列表首位',
      );
      expect(find.text('部门与团队归属'), findsOneWidget);
      expect(find.textContaining('研发部 · 部门成员'), findsOneWidget);
      expect(find.textContaining('A 组（研发部）· 团队成员'), findsOneWidget);

      await tester.tap(
        find.byKey(const Key('personnel-affiliation-department-d1')),
      );
      await pumpFrames(tester);
      expect(calls.single['userId'], 'u-1');
      expect(calls.single['departmentId'], 'd1');
      expect(repository.listCallCount, greaterThan(1), reason: '返回后刷新列表');

      await tester.tap(find.byKey(const Key('personnel-affiliation-team-t1')));
      await pumpFrames(tester);
      expect(calls.last['teamId'], 't1');
    });

    testWidgets('空归属显示成功空结果与分配入口，不提供失败重试', (tester) async {
      final repository = FakePersonnelRepository(
        records: <Personnel>[testPersonnel(id: 'u-1', name: '张三')],
      );
      final calls = <String?>[];
      await pumpPage(
        tester,
        repository: repository,
        overview: overviewFor(includeMember: false),
        initialUserId: 'u-1',
        onOpenOrganization:
            ({String? userId, String? departmentId, String? teamId}) async {
              calls.add(userId);
            },
      );

      expect(
        find.byKey(const Key('personnel-affiliation-empty')),
        findsOneWidget,
      );
      expect(find.text('该人员暂无部门或团队归属。'), findsOneWidget);
      expect(
        find.byKey(const Key('personnel-affiliation-retry')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('personnel-affiliation-assign')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('personnel-affiliation-assign')));
      await pumpFrames(tester);
      expect(calls.single, 'u-1');
    });

    testWidgets('归属读取失败显示真实失败并可重试恢复', (tester) async {
      final repository = FakePersonnelRepository(
        records: <Personnel>[testPersonnel(id: 'u-1', name: '张三')],
      );
      final organization = FakeOrganizationRepository(
        overview: overviewFor(),
        overviewError: OrganizationFailures.backendUnavailable,
      );
      await pumpPage(
        tester,
        repository: repository,
        overview: overviewFor(),
        initialUserId: 'u-1',
        organizationOverride: OrganizationRepositoryOverride(organization),
      );

      expect(find.textContaining('组织数据暂时不可用'), findsOneWidget);
      final retry = find.byKey(const Key('personnel-affiliation-retry'));
      expect(retry, findsOneWidget);

      organization.overviewError = null;
      await tester.tap(retry);
      await pumpFrames(tester);
      expect(find.textContaining('研发部 · 部门成员'), findsOneWidget);
      expect(
        find.byKey(const Key('personnel-affiliation-retry')),
        findsNothing,
      );
    });

    testWidgets('部门老总对普通成员不显示部门维护入口', (tester) async {
      final repository = FakePersonnelRepository(
        records: <Personnel>[testPersonnel(id: 'u-1', name: '张三')],
      );
      await pumpPage(
        tester,
        repository: repository,
        overview: overviewFor(
          viewer: const OrganizationViewer(
            userId: 'u-head1',
            displayName: '老总甲',
            position: OrgPosition.departmentHead,
          ),
        ),
        initialUserId: 'u-1',
        onOpenOrganization: ({
          String? userId,
          String? departmentId,
          String? teamId,
        }) async {},
      );

      expect(
        find.byKey(const Key('personnel-affiliation-department-d1')),
        findsNothing,
      );
    });

    testWidgets('部门老总不会把普通无归属人员指向可分配入口', (tester) async {
      final repository = FakePersonnelRepository(
        records: <Personnel>[testPersonnel(id: 'u-1', name: '张三')],
      );
      await pumpPage(
        tester,
        repository: repository,
        overview: overviewFor(
          viewer: const OrganizationViewer(
            userId: 'u-head1',
            displayName: '老总甲',
            position: OrgPosition.departmentHead,
          ),
          includeMember: false,
        ),
        initialUserId: 'u-1',
        onOpenOrganization: ({
          String? userId,
          String? departmentId,
          String? teamId,
        }) async {},
      );

      expect(
        find.byKey(const Key('personnel-affiliation-empty')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('personnel-affiliation-assign')),
        findsNothing,
        reason: '普通员工不是本人负责部门的团队负责人，不能分配部门',
      );
    });

    testWidgets('团队长对本人负责团队显示成员维护入口', (tester) async {
      final repository = FakePersonnelRepository(
        records: <Personnel>[testPersonnel(id: 'u-1', name: '张三')],
      );
      await pumpPage(
        tester,
        repository: repository,
        overview: overviewFor(
          viewer: const OrganizationViewer(
            userId: 'u-lead1',
            displayName: '队长乙',
            position: OrgPosition.teamLeader,
          ),
        ),
        initialUserId: 'u-1',
        onOpenOrganization: ({
          String? userId,
          String? departmentId,
          String? teamId,
        }) async {},
      );

      expect(
        find.byKey(const Key('personnel-affiliation-team-t1')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('personnel-affiliation-department-d1')),
        findsNothing,
      );
    });
  });

  group('新增后继续分配', () {
    testWidgets('创建成功交付密码后可继续进入组织分配', (tester) async {
      final repository = FakePersonnelRepository();
      final calls = <String?>[];
      await pumpPage(
        tester,
        repository: repository,
        overview: overviewFor(includeMember: false),
        onOpenOrganization:
            ({String? userId, String? departmentId, String? teamId}) async {
              calls.add(userId);
            },
      );

      await tester.tap(find.widgetWithText(PaperButton, '新建人员').first);
      await pumpFrames(tester);
      await tester.enterText(
        find.byKey(const Key('personnel-form-username')),
        'wang-wu',
      );
      await tester.enterText(
        find.byKey(const Key('personnel-form-name')),
        '王五',
      );
      await tester.tap(find.byKey(const Key('personnel-form-position')));
      await pumpFrames(tester);
      await tester.tap(find.text('员工').last);
      await pumpFrames(tester);
      await tester.tap(find.widgetWithText(PaperButton, '创建人员'));
      await pumpFrames(tester, frames: 40);

      expect(find.textContaining('生成初始密码'), findsOneWidget);
      expect(find.text('人员已创建'), findsOneWidget);
      await tester.tap(find.widgetWithText(PaperButton, '我已交付，关闭'));
      await pumpFrames(tester);

      expect(find.text('继续分配部门与团队？'), findsOneWidget);
      await tester.tap(find.byKey(const Key('personnel-assignment-continue')));
      await pumpFrames(tester);

      expect(calls.single, 'u-new-1');
      expect(repository.createCallCount, 1);
    });

    testWidgets('选择稍后分配不影响人员创建结果', (tester) async {
      final repository = FakePersonnelRepository();
      await pumpPage(
        tester,
        repository: repository,
        overview: overviewFor(includeMember: false),
        onOpenOrganization: ({
          String? userId,
          String? departmentId,
          String? teamId,
        }) async {},
      );

      await tester.tap(find.widgetWithText(PaperButton, '新建人员').first);
      await pumpFrames(tester);
      await tester.enterText(
        find.byKey(const Key('personnel-form-username')),
        'zhao-liu',
      );
      await tester.enterText(
        find.byKey(const Key('personnel-form-name')),
        '赵六',
      );
      await tester.tap(find.byKey(const Key('personnel-form-position')));
      await pumpFrames(tester);
      await tester.tap(find.text('员工').last);
      await pumpFrames(tester);
      await tester.tap(find.widgetWithText(PaperButton, '创建人员'));
      await pumpFrames(tester, frames: 40);
      await tester.tap(find.widgetWithText(PaperButton, '我已交付，关闭'));
      await pumpFrames(tester);
      await tester.tap(find.byKey(const Key('personnel-assignment-later')));
      await pumpFrames(tester);

      expect(repository.records.map((person) => person.name), contains('赵六'));
      expect(find.text('继续分配部门与团队？'), findsNothing);
    });
  });
}

/// 允许测试替换组织端口实例（需要改写失败状态后重试）。
class OrganizationRepositoryOverride {
  OrganizationRepositoryOverride(this.repository);

  final FakeOrganizationRepository repository;
}
