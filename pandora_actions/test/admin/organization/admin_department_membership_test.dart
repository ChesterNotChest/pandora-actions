import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/organization/organization_models.dart';
import 'package:pandora_actions/admin/features/organization/widgets/organization_common.dart';
import 'package:pandora_actions/admin/features/organization/widgets/organization_dialogs.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';

import 'organization_test_support.dart';

void main() {
  group('部门成员关系闭环', () {
    testWidgets('管理员：部门加入 -> 团队加入 -> 团队移除 -> 部门移除', (tester) async {
      final fake = adminRepository();
      await pumpOrganizationPage(tester, repository: fake);
      expect(find.byKey(OrganizationKeys.addDepartmentMember), findsOneWidget);
      expect(
        find.byKey(OrganizationKeys.departmentMemberRow('u-nodep')),
        findsNothing,
      );

      // 1. 加入部门。
      await tester.tap(find.byKey(OrganizationKeys.addDepartmentMember));
      await pumpUntilDialogSubmittable(tester);
      await selectPersonOption(
        tester,
        OrganizationKeys.formField(OrgFieldIds.member),
        '无部门庚（员工）',
      );
      await tester.tap(find.byKey(OrganizationKeys.dialogSubmit));
      await pumpUntilDialogClosed(tester);
      await pumpUntilKey(
        tester,
        OrganizationKeys.departmentMemberRow('u-nodep'),
      );
      expect(fake.departmentMemberAdditions.single.departmentId, 'd1');
      expect(fake.departmentMemberAdditions.single.userId, 'u-nodep');

      // 2. 加入团队（候选现在是真实部门成员）。
      await tester.tap(find.byKey(OrganizationKeys.teamNode('t1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(OrganizationKeys.addMember));
      await pumpUntilDialogSubmittable(tester);
      await selectPersonOption(
        tester,
        OrganizationKeys.formField(OrgFieldIds.member),
        '无部门庚（员工）',
      );
      await tester.tap(find.byKey(OrganizationKeys.dialogSubmit));
      await pumpUntilDialogClosed(tester);
      await pumpUntilKey(tester, OrganizationKeys.memberRow('u-nodep'));
      expect(fake.memberAdditions.single.teamId, 't1');
      expect(fake.memberAdditions.single.userId, 'u-nodep');

      // 3. 移除团队关系。
      await tester.tap(find.byKey(OrganizationKeys.removeMember('u-nodep')));
      await pumpUntilDialogSubmittable(tester);
      await tester.tap(find.byKey(OrganizationKeys.dialogSubmit));
      await pumpUntilDialogClosed(tester);
      await pumpUntil(
        tester,
        () => find
            .byKey(OrganizationKeys.memberRow('u-nodep'))
            .evaluate()
            .isEmpty,
        describe: '团队移除后成员行消失',
      );
      expect(fake.memberRemovals.single.userId, 'u-nodep');

      // 4. 回到部门并移除部门关系。
      await tester.tap(find.byKey(OrganizationKeys.departmentNode('d1')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(OrganizationKeys.removeDepartmentMember('u-nodep')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(OrganizationKeys.removeDepartmentMember('u-nodep')),
      );
      await pumpUntilDialogSubmittable(tester);
      expect(find.textContaining('只影响该人员在这个部门的归属'), findsOneWidget);
      await tester.tap(find.byKey(OrganizationKeys.dialogSubmit));
      await pumpUntilDialogClosed(tester);
      await pumpUntil(
        tester,
        () => find
            .byKey(OrganizationKeys.departmentMemberRow('u-nodep'))
            .evaluate()
            .isEmpty,
        describe: '部门移除后成员行消失',
      );
      expect(fake.departmentMemberRemovals.single.departmentId, 'd1');
      expect(fake.departmentMemberRemovals.single.userId, 'u-nodep');
      expect(find.byKey(OrganizationKeys.actionFeedback), findsOneWidget);
    });

    testWidgets('取消部门成员写入不调用仓库', (tester) async {
      final fake = adminRepository();
      await pumpOrganizationPage(tester, repository: fake);
      await tester.tap(find.byKey(OrganizationKeys.addDepartmentMember));
      await pumpUntilDialogSubmittable(tester);
      await tester.tap(find.byKey(OrganizationKeys.dialogCancel));
      await pumpUntilDialogClosed(tester);

      expect(fake.departmentMemberAdditions, isEmpty);
      expect(
        fake.calls.where((call) => call == 'addDepartmentMember'),
        isEmpty,
      );
    });

    testWidgets('空部门成员显示空结果且不提供失败重试', (tester) async {
      const OrgDepartment emptyDepartment = OrgDepartment(
        id: 'd-empty',
        name: '空部门',
        leader: personDeptHead,
      );
      final fake = FakeOrganizationRepository(
        overview: overviewFixture(
          departments: const <OrgDepartment>[emptyDepartment],
        ),
      );
      await pumpOrganizationPage(tester, repository: fake);

      expect(find.text('空部门'), findsWidgets);
      expect(find.text('该部门暂无成员。'), findsOneWidget);
      expect(find.textContaining('失败'), findsNothing);
      expect(find.text('重试'), findsNothing);
    });

    testWidgets('团队长与员工看不到部门关系写入口', (tester) async {
      await pumpOrganizationPage(
        tester,
        repository: repositoryForViewer(teamLeaderViewer),
      );
      expect(find.byKey(OrganizationKeys.addDepartmentMember), findsNothing);
      expect(
        find.byKey(OrganizationKeys.removeDepartmentMember('u-m1')),
        findsNothing,
      );

      await pumpOrganizationPage(
        tester,
        repository: repositoryForViewer(employeeViewer),
      );
      expect(find.byKey(OrganizationKeys.addDepartmentMember), findsNothing);
      expect(
        find.byKey(OrganizationKeys.removeDepartmentMember('u-m1')),
        findsNothing,
      );
    });

    testWidgets('团队长只维护自己负责团队的成员', (tester) async {
      await pumpOrganizationPage(
        tester,
        repository: repositoryForViewer(teamLeaderViewer),
      );
      await tester.tap(find.byKey(OrganizationKeys.teamNode('t1')));
      await tester.pumpAndSettle();
      expect(find.byKey(OrganizationKeys.addMember), findsOneWidget);
      expect(find.byKey(OrganizationKeys.removeMember('u-m1')), findsOneWidget);
      expect(
        find.byKey(OrganizationKeys.maintainDepartmentMembers),
        findsNothing,
      );

      await tester.tap(find.byKey(OrganizationKeys.teamNode('t2')));
      await tester.pumpAndSettle();
      expect(find.byKey(OrganizationKeys.addMember), findsNothing);
    });
  });

  group('部门老总资格', () {
    OrganizationOverview headOverview() {
      final department = OrgDepartment(
        id: 'd1',
        name: '研发部',
        leader: personDeptHead,
        teams: const <OrgTeam>[teamA, teamB],
        members: const <OrgPerson>[
          personDeptHead,
          personLead1,
          personMember1,
          personMember2,
        ],
      );
      return overviewFixture(
        viewer: departmentHeadViewer,
        departments: <OrgDepartment>[department, departmentD2],
      );
    }

    testWidgets('维护本人负责部门的团队负责人与普通成员', (tester) async {
      final fake = FakeOrganizationRepository(overview: headOverview());
      await pumpOrganizationPage(tester, repository: fake);
      expect(find.byKey(OrganizationKeys.addDepartmentMember), findsOneWidget);
      expect(
        find.byKey(OrganizationKeys.removeDepartmentMember('u-m1')),
        findsOneWidget,
        reason: '普通成员也在本人负责部门的维护范围',
      );
      expect(
        find.byKey(OrganizationKeys.removeDepartmentMember('u-lead1')),
        findsOneWidget,
        reason: '团队负责人同样可维护',
      );

      await tester.tap(find.byKey(OrganizationKeys.addDepartmentMember));
      await pumpUntilDialogSubmittable(tester);
      expect(
        find.byKey(OrganizationKeys.formField(OrgFieldIds.member)),
        findsOneWidget,
      );
      await selectPersonOption(
        tester,
        OrganizationKeys.formField(OrgFieldIds.member),
        '队长戊（团队长）',
      );
      await tester.tap(find.byKey(OrganizationKeys.dialogSubmit));
      await pumpUntilDialogClosed(tester);
      await pumpUntilKey(
        tester,
        OrganizationKeys.departmentMemberRow('u-lead2'),
      );
      expect(fake.departmentMemberAdditions.single.userId, 'u-lead2');

      await tester.tap(find.byKey(OrganizationKeys.departmentNode('d2')));
      await tester.pumpAndSettle();
      expect(find.byKey(OrganizationKeys.addDepartmentMember), findsNothing);
    });

    testWidgets('管理员、创始人与未知职位不在部门老总候选，普通员工可以', (tester) async {
      final fake = FakeOrganizationRepository(overview: headOverview());
      await pumpOrganizationPage(tester, repository: fake);
      await tester.tap(find.byKey(OrganizationKeys.addDepartmentMember));
      await pumpUntilDialogSubmittable(tester);

      await openPersonOptions(
        tester,
        OrganizationKeys.formField(OrgFieldIds.member),
      );
      await expectPersonOption(tester, '无部门庚（员工）', findsOneWidget);
      await expectPersonOption(
        tester,
        '安管（管理员）',
        findsNothing,
        reason: '管理员不能被纳入部门',
      );
      await expectPersonOption(tester, '创始（创始人）', findsNothing);
      await expectPersonOption(tester, '职位未知壬', findsNothing);
    });
  });

  group('团队候选与一致性失败', () {
    testWidgets('团队成员候选只来自部门成员，且排除高位人员', (tester) async {
      await pumpOrganizationPage(tester, repository: adminRepository());
      await tester.tap(find.byKey(OrganizationKeys.teamNode('t1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(OrganizationKeys.addMember));
      await pumpUntilDialogSubmittable(tester);

      expect(find.text('无部门庚（员工）'), findsNothing);
      expect(find.text('职位未知壬'), findsNothing);
      expect(find.text('老总甲（部门老总）'), findsNothing, reason: '部门老总不能被纳入团队');
      expect(find.text('安管（管理员）'), findsNothing);
      expect(find.text('创始（创始人）'), findsNothing);
    });

    testWidgets('部门老总可维护本部门团队成员，候选不含部门老总', (tester) async {
      final fake = repositoryForViewer(departmentHeadViewer);
      await pumpOrganizationPage(tester, repository: fake);
      await tester.tap(find.byKey(OrganizationKeys.teamNode('t1')));
      await tester.pumpAndSettle();
      expect(find.byKey(OrganizationKeys.addMember), findsOneWidget);
      await tester.tap(find.byKey(OrganizationKeys.addMember));
      await pumpUntilDialogSubmittable(tester);

      await openPersonOptions(
        tester,
        OrganizationKeys.formField(OrgFieldIds.member),
      );
      await expectPersonOption(tester, '队长戊（团队长）', findsOneWidget);
      await expectPersonOption(tester, '老总甲（部门老总）', findsNothing);

      await confirmPersonOption(tester, '队长戊（团队长）');
      await pumpUntilDialogSubmittable(tester);
      await tester.tap(find.byKey(OrganizationKeys.dialogSubmit));
      await pumpUntilDialogClosed(tester);
      await pumpUntilKey(tester, OrganizationKeys.memberRow('u-lead2'));

      expect(fake.memberAdditions.single.teamId, 't1');
      expect(fake.memberAdditions.single.userId, 'u-lead2');
    });

    testWidgets('团队成员可按身份筛选，未知身份不在候选', (tester) async {
      await pumpOrganizationPage(tester, repository: adminRepository());
      await tester.tap(find.byKey(OrganizationKeys.teamNode('t2')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(OrganizationKeys.addMember));
      await pumpUntilDialogSubmittable(tester);

      await tester.tap(
        find.byKey(OrganizationKeys.identityFilter(OrgFieldIds.member)),
      );
      await pumpUntil(
        tester,
        () => find.text('团队长').hitTestable().evaluate().isNotEmpty,
        describe: '身份筛选菜单打开',
      );
      await tester.tap(find.text('团队长').hitTestable().last);
      await pumpUntilDialogSubmittable(tester);

      await openPersonOptions(
        tester,
        OrganizationKeys.formField(OrgFieldIds.member),
      );
      await expectPersonOption(tester, '队长乙（团队长）', findsOneWidget);
      await expectPersonOption(
        tester,
        '老总甲（部门老总）',
        findsNothing,
        reason: '身份筛选只呈现团队长',
      );
      await expectPersonOption(
        tester,
        '职位未知壬',
        findsNothing,
        reason: '未知身份不作为可添加候选',
      );
    });

    testWidgets('400 破坏团队一致性：保留表单并显示先移除团队关系/更换负责人指引', (tester) async {
      final fake = adminRepository()
        ..mutationError = const AppFailure(
          FailureKind.validation,
          code: 'VALIDATION_FAILED',
          fieldName: 'deptId',
          message: '请求参数校验失败',
        );
      await pumpOrganizationPage(tester, repository: fake);
      await tester.tap(
        find.byKey(OrganizationKeys.removeDepartmentMember('u-lead1')),
      );
      await pumpUntilDialogSubmittable(tester);
      expect(find.textContaining('「A 组」负责人'), findsOneWidget);

      await tester.tap(find.byKey(OrganizationKeys.dialogSubmit));
      await pumpUntilKey(tester, OrganizationKeys.dialogError);
      final dialogError = find.byKey(OrganizationKeys.dialogError);
      expect(
        find.descendant(
          of: dialogError,
          matching: find.textContaining('请先退出这些团队'),
        ),
        findsOneWidget,
        reason: '400 必须给出可操作指引',
      );
      expect(
        find.descendant(
          of: dialogError,
          matching: find.textContaining('请先更换负责人'),
        ),
        findsOneWidget,
      );
      expect(find.byKey(OrganizationKeys.dialog), findsOneWidget);
      expect(fake.departmentMemberRemovals, isEmpty);
      expect(find.textContaining('已将「队长乙（团队长）」'), findsNothing);
    });

    testWidgets('移除仍加入团队的用户：确认时预提示，失败后仍保留', (tester) async {
      final fake = adminRepository()
        ..mutationError = const AppFailure(
          FailureKind.validation,
          message: '请求参数校验失败',
        );
      await pumpOrganizationPage(tester, repository: fake);
      await tester.tap(
        find.byKey(OrganizationKeys.removeDepartmentMember('u-m1')),
      );
      await pumpUntilDialogSubmittable(tester);
      expect(find.textContaining('「A 组」成员'), findsOneWidget);
      await tester.tap(find.byKey(OrganizationKeys.dialogSubmit));
      await pumpUntilKey(tester, OrganizationKeys.dialogError);
      expect(
        find.descendant(
          of: find.byKey(OrganizationKeys.dialogError),
          matching: find.textContaining('请先退出这些团队'),
        ),
        findsOneWidget,
      );
      expect(
        find.byKey(OrganizationKeys.departmentMemberRow('u-m1')),
        findsOneWidget,
      );
    });
  });

  group('跨页上下文', () {
    testWidgets('按团队上下文进入并显示人员定位说明', (tester) async {
      await pumpOrganizationPage(
        tester,
        repository: adminRepository(),
        initialTeamId: 't1',
        focusUserId: 'u-m1',
      );
      expect(find.text('团队 · 归属部门：研发部'), findsOneWidget);
      expect(find.byKey(OrganizationKeys.initialContextNotice), findsOneWidget);
      expect(find.textContaining('成员丙'), findsWidgets);
    });

    testWidgets('按部门上下文进入而非默认首节点', (tester) async {
      await pumpOrganizationPage(
        tester,
        repository: adminRepository(),
        initialDepartmentId: 'd2',
      );
      expect(find.text('市场部'), findsWidgets);
      expect(find.text('部门 · 团队 1 个 · 成员 2 名'), findsOneWidget);
    });

    testWidgets('目标节点不存在时明确说明并回退', (tester) async {
      await pumpOrganizationPage(
        tester,
        repository: adminRepository(),
        initialDepartmentId: 'missing',
      );
      expect(find.textContaining('请求查看的部门已不可用'), findsOneWidget);
      expect(find.byKey(OrganizationKeys.detail), findsOneWidget);
    });

    testWidgets('成员行打开人员详情，返回后刷新组织数据', (tester) async {
      final fake = adminRepository();
      final opened = <String>[];
      await pumpOrganizationPage(
        tester,
        repository: fake,
        onOpenPersonnel: (String userId) async => opened.add(userId),
      );
      await tester.tap(find.byKey(OrganizationKeys.openPersonnel('u-m1')));
      await pumpUntil(tester, () => opened.isNotEmpty, describe: '人员详情入口被调用');
      await pumpUntil(
        tester,
        () => fake.loadCount > 1,
        describe: '返回后重新读取组织关系',
      );
      expect(opened.single, 'u-m1');
      expect(fake.loadCount, greaterThan(1), reason: '返回后刷新组织关系');
    });

    testWidgets('会话标识变化时重建控制器并重新读取', (tester) async {
      final fake = adminRepository();
      await pumpOrganizationPage(
        tester,
        repository: fake,
        sessionKey: 'u-admin',
      );
      expect(fake.loadCount, 1);
      await pumpOrganizationPage(
        tester,
        repository: fake,
        sessionKey: 'u-other',
      );
      expect(fake.loadCount, 2);
    });

    testWidgets('部门老总的部门成员行可维护普通成员，其他部门无入口', (tester) async {
      await pumpOrganizationPage(
        tester,
        repository: repositoryForViewer(departmentHeadViewer),
      );
      expect(
        find.byKey(OrganizationKeys.removeDepartmentMember('u-m1')),
        findsOneWidget,
      );
      expect(
        find.byKey(OrganizationKeys.removeDepartmentMember('u-lead1')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(OrganizationKeys.departmentNode('d2')));
      await tester.pumpAndSettle();
      expect(find.byKey(OrganizationKeys.addDepartmentMember), findsNothing);
      expect(
        find.byKey(OrganizationKeys.removeDepartmentMember('u-other')),
        findsNothing,
      );
    });
  });

  group('候选层级与深链预选', () {
    testWidgets('部门负责人候选仅部门老总', (tester) async {
      await pumpOrganizationPage(tester, repository: adminRepository());
      await tester.tap(find.byKey(OrganizationKeys.createDepartment));
      await pumpUntilDialogSubmittable(tester);
      await openPersonOptions(
        tester,
        OrganizationKeys.formField(OrgFieldIds.leader),
      );
      await expectPersonOption(tester, '老总乙（部门老总）', findsOneWidget);
      await expectPersonOption(tester, '老总甲（部门老总）', findsOneWidget);
      await expectPersonOption(tester, '队长乙（团队长）', findsNothing);
      await expectPersonOption(tester, '成员丙（员工）', findsNothing);
      await expectPersonOption(tester, '安管（管理员）', findsNothing);
      await expectPersonOption(tester, '创始（创始人）', findsNothing);
    });

    testWidgets('团队负责人候选仅团队长', (tester) async {
      await pumpOrganizationPage(tester, repository: adminRepository());
      await tester.tap(find.byKey(OrganizationKeys.createTeam));
      await pumpUntilDialogSubmittable(tester);
      await openPersonOptions(
        tester,
        OrganizationKeys.formField(OrgFieldIds.leader),
      );
      await expectPersonOption(tester, '队长乙（团队长）', findsOneWidget);
      await expectPersonOption(tester, '成员丙（员工）', findsNothing);
      await expectPersonOption(tester, '老总甲（部门老总）', findsNothing);
      await expectPersonOption(tester, '安管（管理员）', findsNothing);
      await expectPersonOption(tester, '创始（创始人）', findsNothing);
    });

    testWidgets('深链预选合法团队成员并可直接提交', (tester) async {
      final fake = adminRepository();
      await pumpOrganizationPage(
        tester,
        repository: fake,
        initialTeamId: 't2',
        focusUserId: 'u-m2',
      );
      await tester.tap(find.byKey(OrganizationKeys.addMember));
      await pumpUntilDialogSubmittable(tester);
      expect(find.text('成员丁（员工）'), findsWidgets);
      await tester.tap(find.byKey(OrganizationKeys.dialogSubmit));
      await pumpUntilDialogClosed(tester);
      await pumpUntilKey(tester, OrganizationKeys.memberRow('u-m2'));
      expect(fake.memberAdditions.single.userId, 'u-m2');
    });

    testWidgets('深链预选合法部门成员并可直接提交', (tester) async {
      final fake = adminRepository();
      await pumpOrganizationPage(
        tester,
        repository: fake,
        initialDepartmentId: 'd1',
        focusUserId: 'u-nodep',
      );
      await tester.tap(find.byKey(OrganizationKeys.addDepartmentMember));
      await pumpUntilDialogSubmittable(tester);
      expect(find.text('无部门庚（员工）'), findsWidgets);
      await tester.tap(find.byKey(OrganizationKeys.dialogSubmit));
      await pumpUntilDialogClosed(tester);
      await pumpUntilKey(
        tester,
        OrganizationKeys.departmentMemberRow('u-nodep'),
      );
      expect(fake.departmentMemberAdditions.single.userId, 'u-nodep');
    });
  });

  group('负责人缺部门恢复入口', () {
    Future<void> openAssignLeaderAndSelectOther(WidgetTester tester) async {
      await tester.tap(find.byKey(OrganizationKeys.teamNode('t1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(OrganizationKeys.assignLeader));
      await pumpUntilDialogSubmittable(tester);
      await selectPersonOption(
        tester,
        OrganizationKeys.formField(OrgFieldIds.leader),
        '队长己（团队长）',
      );
      await tester.tap(find.byKey(OrganizationKeys.dialogSubmit));
      await pumpUntilText(tester, '还未加入「研发部」');
    }

    testWidgets('管理员确认加入部门后可再次提交原任命', (tester) async {
      final fake = adminRepository();
      await pumpOrganizationPage(tester, repository: fake);
      await openAssignLeaderAndSelectOther(tester);

      final join = find.byKey(OrganizationKeys.joinDepartment);
      expect(join, findsOneWidget);
      expect(find.byKey(OrganizationKeys.dialogError), findsOneWidget);
      await tester.ensureVisible(join);
      await tester.tap(join);
      await pumpUntilKey(tester, OrganizationKeys.joinDepartmentDialog);

      expect(find.textContaining('队长己'), findsWidgets);
      expect(find.textContaining('研发部'), findsWidgets);
      expect(find.textContaining('请再次提交原操作'), findsWidgets);
      await tester.tap(find.byKey(OrganizationKeys.joinDepartmentConfirm));
      await pumpUntil(
        tester,
        () => find
            .byKey(OrganizationKeys.joinDepartmentDialog)
            .evaluate()
            .isEmpty,
        describe: '加入部门确认窗口关闭',
      );

      expect(fake.departmentMemberAdditions.single.userId, 'u-lead3');
      expect(fake.departmentMemberAdditions.single.departmentId, 'd1');
      expect(fake.leaderAssignments, isEmpty, reason: '不自动重试原动作');
      expect(find.byKey(OrganizationKeys.dialogRecovery), findsOneWidget);
      expect(find.byKey(OrganizationKeys.dialog), findsOneWidget);

      await tester.tap(find.byKey(OrganizationKeys.dialogSubmit));
      await pumpUntilDialogClosed(tester);
      await pumpUntilKey(tester, OrganizationKeys.actionFeedback);
      expect(fake.leaderAssignments.single.leaderUserId, 'u-lead3');
    });

    testWidgets('部门老总在本部门为合法团队长显示恢复入口', (tester) async {
      final fake = repositoryForViewer(departmentHeadViewer);
      await pumpOrganizationPage(tester, repository: fake);
      await openAssignLeaderAndSelectOther(tester);

      expect(find.byKey(OrganizationKeys.dialogError), findsOneWidget);
      expect(find.byKey(OrganizationKeys.joinDepartment), findsOneWidget);
      expect(fake.leaderAssignments, isEmpty);
      expect(fake.departmentMemberAdditions, isEmpty);
    });

    testWidgets('加入部门失败保留原表单、字段与原错误，不重试原动作', (tester) async {
      final fake = adminRepository();
      await pumpOrganizationPage(tester, repository: fake);
      await openAssignLeaderAndSelectOther(tester);

      fake.mutationError = const AppFailure(
        FailureKind.server,
        message: '加入部门暂时失败',
      );
      await tester.tap(find.byKey(OrganizationKeys.joinDepartment));
      await pumpUntilKey(tester, OrganizationKeys.joinDepartmentDialog);
      await tester.tap(find.byKey(OrganizationKeys.joinDepartmentConfirm));
      await pumpUntilKey(tester, OrganizationKeys.joinDepartmentError);

      expect(
        find.descendant(
          of: find.byKey(OrganizationKeys.joinDepartmentError),
          matching: find.textContaining('加入部门暂时失败'),
        ),
        findsOneWidget,
      );
      expect(find.byKey(OrganizationKeys.joinDepartmentDialog), findsOneWidget);
      expect(find.byKey(OrganizationKeys.dialog), findsOneWidget);
      expect(find.byKey(OrganizationKeys.dialogError), findsOneWidget);
      expect(find.text('队长己（团队长）'), findsWidgets);
      expect(fake.departmentMemberAdditions, isEmpty);
      expect(fake.leaderAssignments, isEmpty);
    });

    testWidgets('表单接住异步异常，保留输入与失败说明', (tester) async {
      late BuildContext hostContext;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: Builder(
              builder: (BuildContext context) {
                hostContext = context;
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );
      showDialog<void>(
        context: hostContext,
        builder: (_) => OrganizationFormDialog(
          title: '异常表单',
          target: '用于验证异步异常不会丢字段',
          fields: const <OrgFormFieldSpec>[
            OrgFormFieldSpec.text(
              id: OrgFieldIds.name,
              label: '名称',
              requiredMessage: '请输入名称',
            ),
          ],
          submitLabel: '提交',
          onSubmit: (_) async => throw StateError('boom'),
        ),
      );
      await pumpUntilKey(tester, OrganizationKeys.dialog);
      await tester.enterText(
        find.byKey(OrganizationKeys.formField(OrgFieldIds.name)),
        '保留的草稿',
      );
      await tester.tap(find.byKey(OrganizationKeys.dialogSubmit));
      await pumpUntilKey(tester, OrganizationKeys.dialogError);

      expect(tester.takeException(), isNull);
      expect(find.byKey(OrganizationKeys.dialogError), findsOneWidget);
      expect(find.text('操作失败，请重试。'), findsOneWidget);
      expect(find.byKey(OrganizationKeys.joinDepartment), findsNothing);
      final field = tester.widget<TextField>(
        find.descendant(
          of: find.byKey(OrganizationKeys.formField(OrgFieldIds.name)),
          matching: find.byType(TextField),
        ),
      );
      expect(field.controller?.text, '保留的草稿');
      expect(find.byKey(OrganizationKeys.dialog), findsOneWidget);
    });
  });
}
