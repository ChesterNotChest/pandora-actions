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
    OrgPosition memberPosition = OrgPosition.employee,
  }) {
    final member = OrgPerson(
      id: memberId,
      name: memberName,
      position: memberPosition,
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

    testWidgets('展示多部门与多团队归属，不覆盖多对多关系', (tester) async {
      const OrgPerson member = OrgPerson(
        id: 'u-multi',
        name: '多归属',
        position: OrgPosition.employee,
        departmentIds: <String>{'d1', 'd2'},
      );
      const OrgDepartment d1 = OrgDepartment(
        id: 'd1',
        name: '研发部',
        leader: personDeptHead,
        teams: <OrgTeam>[
          OrgTeam(
            id: 't1',
            name: 'A 组',
            departmentId: 'd1',
            leader: personLead1,
            members: <OrgPerson>[personMember1, member],
          ),
        ],
        members: <OrgPerson>[
          personDeptHead,
          personLead1,
          personMember1,
          member,
        ],
      );
      const OrgDepartment d2 = OrgDepartment(
        id: 'd2',
        name: '市场部',
        leader: personDeptHead2,
        teams: <OrgTeam>[
          OrgTeam(
            id: 't3',
            name: 'C 组',
            departmentId: 'd2',
            leader: personLeadOtherDept,
            members: <OrgPerson>[personOtherDept, member],
          ),
        ],
        members: <OrgPerson>[personDeptHead2, personOtherDept, member],
      );
      final repository = FakePersonnelRepository(
        records: <Personnel>[testPersonnel(id: 'u-multi', name: '多归属')],
      );
      await pumpPage(
        tester,
        repository: repository,
        overview: overviewFixture(departments: const <OrgDepartment>[d1, d2]),
        initialUserId: 'u-multi',
        onOpenOrganization: ({
          String? userId,
          String? departmentId,
          String? teamId,
        }) async {},
      );

      expect(find.textContaining('研发部 · 部门成员'), findsOneWidget);
      expect(find.textContaining('市场部 · 部门成员'), findsOneWidget);
      expect(find.textContaining('A 组（研发部）· 团队成员'), findsOneWidget);
      expect(find.textContaining('C 组（市场部）· 团队成员'), findsOneWidget);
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

    testWidgets('部门老总可维护本人负责部门的普通成员', (tester) async {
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
        findsOneWidget,
      );
    });

    testWidgets('部门老总可把普通无归属人员指向本人部门分配入口', (tester) async {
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
        findsOneWidget,
        reason: '普通员工在本人负责部门的合法分配范围',
      );
    });

    testWidgets('部门老总可维护本部门团队的普通成员', (tester) async {
      final repository = FakePersonnelRepository(
        records: <Personnel>[testPersonnel(id: 'u-1', name: '张三')],
      );
      await pumpPage(
        tester,
        repository: repository,
        viewer: headViewer,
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
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('personnel-affiliation-team-t1')),
        findsOneWidget,
      );
    });

    testWidgets('无维护资格时只呈现归属文本，不提供部门或团队写入口', (tester) async {
      final repository = FakePersonnelRepository(
        records: <Personnel>[testPersonnel(id: 'u-1', name: '张三')],
      );
      await pumpPage(
        tester,
        repository: repository,
        viewer: headViewer,
        overview: overviewFor(
          viewer: const OrganizationViewer(
            userId: 'u-employee',
            displayName: '员工甲',
            position: OrgPosition.employee,
          ),
        ),
        initialUserId: 'u-1',
        onOpenOrganization: ({
          String? userId,
          String? departmentId,
          String? teamId,
        }) async {},
      );

      expect(find.textContaining('研发部 · 部门成员'), findsOneWidget);
      expect(find.textContaining('A 组（研发部）· 团队成员'), findsOneWidget);
      expect(
        find.byKey(const Key('personnel-affiliation-department-d1')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('personnel-affiliation-team-t1')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('personnel-affiliation-assign')),
        findsNothing,
      );
    });

    testWidgets('部门老总对其他部门的归属不提供写入口', (tester) async {
      final repository = FakePersonnelRepository(
        records: <Personnel>[testPersonnel(id: 'u-other', name: '外部己')],
      );
      await pumpPage(
        tester,
        repository: repository,
        viewer: headViewer,
        overview: overviewFixture(
          viewer: departmentHeadViewer,
          departments: const <OrgDepartment>[departmentD1, departmentD2],
        ),
        initialUserId: 'u-other',
        onOpenOrganization: ({
          String? userId,
          String? departmentId,
          String? teamId,
        }) async {},
      );

      expect(find.textContaining('市场部 · 部门成员'), findsOneWidget);
      expect(find.textContaining('C 组（市场部）· 团队成员'), findsOneWidget);
      expect(
        find.byKey(const Key('personnel-affiliation-department-d2')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('personnel-affiliation-team-t3')),
        findsNothing,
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

    testWidgets('管理员/创始人目标不提供部门或团队维护入口', (tester) async {
      final repository = FakePersonnelRepository(
        records: <Personnel>[testPersonnel(id: 'u-1', name: '张三')],
      );
      await pumpPage(
        tester,
        repository: repository,
        overview: overviewFor(memberPosition: OrgPosition.admin),
        initialUserId: 'u-1',
        onOpenOrganization: ({
          String? userId,
          String? departmentId,
          String? teamId,
        }) async {},
      );

      expect(find.textContaining('研发部 · 部门成员'), findsOneWidget);
      expect(
        find.byKey(const Key('personnel-affiliation-department-d1')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('personnel-affiliation-team-t1')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('personnel-affiliation-assign')),
        findsNothing,
      );
    });

    testWidgets('部门老总目标只提供部门入口，不提供团队入口', (tester) async {
      final repository = FakePersonnelRepository(
        records: <Personnel>[testPersonnel(id: 'u-1', name: '张三')],
      );
      await pumpPage(
        tester,
        repository: repository,
        overview: overviewFor(memberPosition: OrgPosition.departmentHead),
        initialUserId: 'u-1',
        onOpenOrganization: ({
          String? userId,
          String? departmentId,
          String? teamId,
        }) async {},
      );

      expect(
        find.byKey(const Key('personnel-affiliation-department-d1')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('personnel-affiliation-team-t1')),
        findsNothing,
      );
    });
  });

  group('新增后继续分配', () {
    Future<void> createWithPosition(
      WidgetTester tester, {
      required String username,
      required String name,
      required String position,
    }) async {
      await tester.tap(find.widgetWithText(PaperButton, '新建人员').first);
      await pumpFrames(tester);
      await tester.enterText(
        find.byKey(const Key('personnel-form-username')),
        username,
      );
      await tester.enterText(
        find.byKey(const Key('personnel-form-name')),
        name,
      );
      await tester.enterText(
        find.byKey(const Key('personnel-form-idcard')),
        '110101199001011237',
      );
      await tester.tap(find.byKey(const Key('personnel-form-position')));
      await pumpFrames(tester);
      await tester.tap(find.text(position).last);
      await pumpFrames(tester);
      await tester.tap(find.widgetWithText(PaperButton, '创建人员'));
      await pumpFrames(tester, frames: 40);
      await tester.tap(find.widgetWithText(PaperButton, '我已交付，关闭'));
      await pumpFrames(tester);
    }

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
      await tester.enterText(
        find.byKey(const Key('personnel-form-idcard')),
        '110101199001011237',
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
      await tester.enterText(
        find.byKey(const Key('personnel-form-idcard')),
        '110101199001011237',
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

    testWidgets('部门老总创建后只提供部门继续分配', (tester) async {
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

      await createWithPosition(
        tester,
        username: 'head-new',
        name: '新老总',
        position: '部门老总',
      );

      expect(find.text('继续分配部门？'), findsOneWidget);
      expect(find.textContaining('加入部门后才能继续加入团队'), findsNothing);
      await tester.tap(find.byKey(const Key('personnel-assignment-continue')));
      await pumpFrames(tester);
      expect(calls.single, 'u-new-1');
    });

    testWidgets('管理员创建后不提供继续分配入口', (tester) async {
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

      await createWithPosition(
        tester,
        username: 'admin-new',
        name: '新管理员',
        position: '管理员',
      );

      expect(find.textContaining('继续分配'), findsNothing);
      expect(calls, isEmpty);
      expect(repository.createCallCount, 1);
    });

    testWidgets('创始人创建后不提供继续分配入口', (tester) async {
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

      await createWithPosition(
        tester,
        username: 'founder-new',
        name: '新创始人',
        position: '创始人',
      );

      expect(find.textContaining('继续分配'), findsNothing);
      expect(calls, isEmpty);
      expect(repository.createCallCount, 1);
    });
  });
}

/// 允许测试替换组织端口实例（需要改写失败状态后重试）。
class OrganizationRepositoryOverride {
  OrganizationRepositoryOverride(this.repository);

  final FakeOrganizationRepository repository;
}
