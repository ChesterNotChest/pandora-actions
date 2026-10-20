import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/organization/organization_failure.dart';
import 'package:pandora_actions/admin/features/organization/organization_messages.dart';
import 'package:pandora_actions/admin/features/organization/organization_models.dart';
import 'package:pandora_actions/admin/features/organization/widgets/organization_common.dart';
import 'package:pandora_actions/admin/features/organization/widgets/organization_workspace.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import 'organization_test_support.dart';

/// 组织架构页的实际交互：读取状态、主从布局、按资格提供的维护入口、
/// 表单校验与确认流程。全部断言都基于真实控件交互与仓库调用记录。
void main() {
  group('读取状态', () {
    testWidgets('未注入仓库时真实报未连接，不显示任何假数据', (tester) async {
      await pumpOrganizationPage(tester, repository: null);

      expect(find.text('组织架构加载失败'), findsOneWidget);
      // 失败说明是普通说法：说清暂时不可用与下一步。
      expect(find.textContaining('组织数据暂时不可用'), findsWidgets);
      expect(find.textContaining('稍后重试'), findsWidgets);
      // 不向用户暴露内部异常、接口契约或接入方式。
      for (final String leaked in kImplementationTerms) {
        expect(
          find.textContaining(leaked),
          findsNothing,
          reason: '界面不得出现实现细节「$leaked」',
        );
      }
      // 失败就是失败：没有组织树，也没有任何占位组织数据。
      expect(find.byKey(OrganizationKeys.tree), findsNothing);
      expect(find.textContaining('研发部'), findsNothing);
      expect(find.textContaining('尚未任命负责人'), findsNothing);
    });

    testWidgets('读取失败后可由数据区重试恢复', (tester) async {
      final fake = FakeOrganizationRepository(
        overviewError: OrganizationFailures.backendUnavailable,
      );
      await pumpOrganizationPage(tester, repository: fake);
      expect(find.text('组织架构加载失败'), findsOneWidget);

      final region = tester.widget<AsyncRegion>(find.byType(AsyncRegion));
      final VoidCallback? retry = region.onRetry;
      expect(retry, isNotNull, reason: '失败态必须提供数据区重试入口');
      fake.overviewError = null;
      fake.overview = overviewFixture();
      retry!();
      await pumpUntilKey(tester, OrganizationKeys.tree);

      expect(find.text('组织架构加载失败'), findsNothing);
      expect(find.byKey(OrganizationKeys.tree), findsOneWidget);
      expect(find.byKey(OrganizationKeys.departmentNode('d1')), findsOneWidget);
    });

    testWidgets('空结果显示空态：管理员有空态新建入口，团队长没有', (tester) async {
      final adminFake = FakeOrganizationRepository(
        overview: overviewFixture(departments: const <OrgDepartment>[]),
      );
      await pumpOrganizationPage(tester, repository: adminFake);
      expect(find.text('当前没有部门'), findsOneWidget);
      expect(
        find.byKey(OrganizationKeys.emptyCreateDepartment),
        findsOneWidget,
      );

      final leaderFake = repositoryForViewer(
        teamLeaderViewer,
        departments: const <OrgDepartment>[],
      );
      await pumpOrganizationPage(tester, repository: leaderFake);
      expect(find.text('当前没有部门'), findsOneWidget);
      expect(find.byKey(OrganizationKeys.emptyCreateDepartment), findsNothing);
    });

    testWidgets('权限拒绝如实呈现，不当作空结果', (tester) async {
      final fake = FakeOrganizationRepository(
        overviewError: const AppFailure(
          FailureKind.forbidden,
          message: '服务端拒绝：无组织查看权限',
        ),
      );
      await pumpOrganizationPage(tester, repository: fake);
      expect(find.text('没有访问组织架构的权限'), findsOneWidget);
      expect(find.textContaining('服务端拒绝'), findsOneWidget);
      expect(find.text('当前没有部门'), findsNothing);
    });

    testWidgets('已有内容时刷新失败：保留内容并给出失败提示', (tester) async {
      final fake = adminRepository();
      await pumpOrganizationPage(tester, repository: fake);
      expect(find.byKey(OrganizationKeys.teamNode('t1')), findsOneWidget);

      fake.overviewError = const AppFailure(
        FailureKind.server,
        message: '服务端处理失败',
      );
      await tester.tap(find.byKey(OrganizationKeys.refresh));
      await tester.pumpAndSettle();

      expect(find.byKey(OrganizationKeys.refreshFailure), findsOneWidget);
      expect(find.textContaining('刷新组织架构失败'), findsOneWidget);
      expect(find.byKey(OrganizationKeys.teamNode('t1')), findsOneWidget);
    });

    testWidgets('只取到部分组织数据时如实提示', (tester) async {
      final fake = FakeOrganizationRepository(
        overview: overviewFixture(isPartial: true, partialReason: '仅读取到第一页部门'),
      );
      await pumpOrganizationPage(tester, repository: fake);
      expect(find.byKey(OrganizationKeys.partialNotice), findsOneWidget);
      expect(find.textContaining('仅读取到第一页部门'), findsOneWidget);
    });
  });

  group('组织树与主从布局', () {
    testWidgets('部门下展示团队、负责人与成员关系', (tester) async {
      await pumpOrganizationPage(tester, repository: adminRepository());

      expect(find.byKey(OrganizationKeys.departmentNode('d1')), findsOneWidget);
      expect(find.byKey(OrganizationKeys.departmentNode('d2')), findsOneWidget);
      expect(find.byKey(OrganizationKeys.teamNode('t1')), findsOneWidget);
      expect(find.byKey(OrganizationKeys.teamNode('t2')), findsOneWidget);
      expect(find.byKey(OrganizationKeys.teamNode('t3')), findsOneWidget);
      expect(find.textContaining('部门负责人：老总甲（部门老总）'), findsOneWidget);
      expect(
        find.textContaining('负责人：队长乙（团队长） · 成员 2 名'),
        findsWidgets,
        reason: '组织树与所选部门详情都呈现同一真实负责人与成员关系',
      );
    });

    testWidgets('展开团队后给出负责人与成员摘要', (tester) async {
      await pumpOrganizationPage(tester, repository: adminRepository());
      await tester.tap(find.byKey(OrganizationKeys.teamToggle('t1')));
      await tester.pumpAndSettle();

      expect(find.textContaining('团队负责人：队长乙（团队长）'), findsOneWidget);
      expect(find.textContaining('成员 2 名：成员丙、成员丁'), findsOneWidget);
    });

    testWidgets('选中团队后详情显示归属部门且没有改属入口', (tester) async {
      await pumpOrganizationPage(tester, repository: adminRepository());
      await tester.tap(find.byKey(OrganizationKeys.teamNode('t1')));
      await tester.pumpAndSettle();

      expect(find.byKey(OrganizationKeys.detail), findsOneWidget);
      expect(find.text('团队 · 归属部门：研发部'), findsOneWidget);
      expect(find.textContaining('（不可变更）'), findsOneWidget);
      expect(find.textContaining('任何角色都不能改属'), findsNothing);
      expect(find.widgetWithText(PaperButton, '改属部门'), findsNothing);
      expect(find.widgetWithText(PaperButton, '变更部门'), findsNothing);
    });

    testWidgets('宽屏并排：组织树保持固定栏宽，详情在同一行', (tester) async {
      await pumpOrganizationPage(tester, repository: adminRepository());
      expect(tester.takeException(), isNull);
      expect(
        tester.getSize(find.byKey(OrganizationKeys.tree)).width,
        OrganizationWorkspace.treePaneWidth,
      );
      final treeTop = tester.getTopLeft(find.byKey(OrganizationKeys.tree));
      final detailTop = tester.getTopLeft(find.byKey(OrganizationKeys.detail));
      expect(treeTop.dy, detailTop.dy, reason: '宽屏下两栏应并排');
      expect(detailTop.dx, greaterThan(treeTop.dx));
    });

    testWidgets('窄屏改为上下堆叠且不出现溢出', (tester) async {
      await pumpOrganizationPage(
        tester,
        repository: adminRepository(),
        size: const Size(700, 900),
      );
      expect(tester.takeException(), isNull);
      expect(find.byKey(OrganizationKeys.tree), findsOneWidget);
      expect(find.byKey(OrganizationKeys.detail), findsOneWidget);
      final tree = tester.getRect(find.byKey(OrganizationKeys.tree));
      final detail = tester.getRect(find.byKey(OrganizationKeys.detail));
      expect(tree.width, greaterThan(600), reason: '堆叠时树占满可用宽度');
      expect(
        detail.top,
        greaterThanOrEqualTo(tree.bottom),
        reason: '堆叠时详情位于树下方',
      );
    });

    testWidgets('文字放大后改为上下堆叠且不裁切控件', (tester) async {
      await pumpOrganizationPage(
        tester,
        repository: adminRepository(),
        textScale: 1.6,
      );
      expect(tester.takeException(), isNull);
      final tree = tester.getRect(find.byKey(OrganizationKeys.tree));
      final detail = tester.getRect(find.byKey(OrganizationKeys.detail));
      expect(tree.width, greaterThan(800), reason: '文字放大后改用堆叠布局');
      expect(detail.top, greaterThan(tree.top));
      expect(find.byKey(OrganizationKeys.createTeam), findsOneWidget);
    });

    testWidgets('筛选只影响呈现，清除后恢复', (tester) async {
      await pumpOrganizationPage(tester, repository: adminRepository());
      await tester.enterText(find.byKey(OrganizationKeys.filterField), 'B 组');
      await pumpUntilKey(tester, OrganizationKeys.teamNode('t2'));

      expect(find.byKey(OrganizationKeys.teamNode('t2')), findsOneWidget);
      expect(find.byKey(OrganizationKeys.teamNode('t1')), findsNothing);
      expect(find.byKey(OrganizationKeys.departmentNode('d2')), findsNothing);
      expect(find.textContaining('筛选「B 组」'), findsOneWidget);

      await tester.tap(find.byKey(OrganizationKeys.clearFilter));
      await pumpUntilKey(tester, OrganizationKeys.departmentNode('d2'));
      expect(find.byKey(OrganizationKeys.teamNode('t1')), findsOneWidget);
      expect(find.byKey(OrganizationKeys.departmentNode('d2')), findsOneWidget);
    });

    testWidgets('所选节点消失后回落并如实提示', (tester) async {
      final fake = adminRepository();
      await pumpOrganizationPage(tester, repository: fake);
      await tester.tap(find.byKey(OrganizationKeys.teamNode('t1')));
      await tester.pumpAndSettle();
      expect(find.text('团队 · 归属部门：研发部'), findsOneWidget);

      fake.overview = overviewFixture(
        departments: const <OrgDepartment>[departmentD2],
      );
      await tester.tap(find.byKey(OrganizationKeys.refresh));
      await pumpUntilText(tester, '原所选节点已不可用');

      expect(find.byKey(OrganizationKeys.departmentNode('d1')), findsNothing);
      expect(find.textContaining('原所选节点已不可用'), findsWidgets);
      expect(find.byKey(OrganizationKeys.selectionNotice), findsOneWidget);
    });
  });

  group('维护入口按资格提供', () {
    testWidgets('管理员：部门与团队的维护入口齐备', (tester) async {
      await pumpOrganizationPage(tester, repository: adminRepository());
      expect(find.byKey(OrganizationKeys.createDepartment), findsOneWidget);
      expect(find.byKey(OrganizationKeys.createTeam), findsOneWidget);
      expect(find.byKey(OrganizationKeys.editDepartment), findsOneWidget);
      expect(find.byKey(OrganizationKeys.deleteDepartment), findsOneWidget);

      await tester.tap(find.byKey(OrganizationKeys.teamNode('t1')));
      await tester.pumpAndSettle();
      expect(find.byKey(OrganizationKeys.editTeam), findsOneWidget);
      expect(find.byKey(OrganizationKeys.editTeamName), findsNothing);
      expect(find.byKey(OrganizationKeys.assignLeader), findsOneWidget);
      expect(find.byKey(OrganizationKeys.addMember), findsOneWidget);
      expect(find.byKey(OrganizationKeys.removeMember('u-m1')), findsOneWidget);
    });

    testWidgets('创始人与管理员同级保留全局维护能力', (tester) async {
      await pumpOrganizationPage(
        tester,
        repository: repositoryForViewer(founderViewer),
      );
      expect(find.byKey(OrganizationKeys.createDepartment), findsOneWidget);
      expect(find.byKey(OrganizationKeys.editDepartment), findsOneWidget);
      expect(find.byKey(OrganizationKeys.deleteDepartment), findsOneWidget);
      await tester.tap(find.byKey(OrganizationKeys.teamNode('t3')));
      await tester.pumpAndSettle();
      expect(find.byKey(OrganizationKeys.editTeam), findsOneWidget);
      expect(find.byKey(OrganizationKeys.editTeamName), findsNothing);
      expect(find.byKey(OrganizationKeys.assignLeader), findsOneWidget);
      expect(find.byKey(OrganizationKeys.addMember), findsOneWidget);
    });

    testWidgets('部门老总：维护本人部门记录、团队、负责人和成员', (tester) async {
      await pumpOrganizationPage(
        tester,
        repository: repositoryForViewer(departmentHeadViewer),
      );
      expect(find.byKey(OrganizationKeys.createDepartment), findsNothing);
      expect(find.byKey(OrganizationKeys.editDepartment), findsOneWidget);
      expect(find.byKey(OrganizationKeys.deleteDepartment), findsNothing);
      expect(find.byKey(OrganizationKeys.createTeam), findsOneWidget);
      expect(find.byKey(OrganizationKeys.addDepartmentMember), findsOneWidget);
      expect(
        find.byKey(OrganizationKeys.removeDepartmentMember('u-m1')),
        findsOneWidget,
        reason: '普通成员也在本人负责部门的维护范围内',
      );

      await tester.tap(find.byKey(OrganizationKeys.teamNode('t1')));
      await tester.pumpAndSettle();
      expect(find.byKey(OrganizationKeys.editTeam), findsOneWidget);
      expect(find.byKey(OrganizationKeys.editTeamName), findsNothing);
      expect(find.byKey(OrganizationKeys.assignLeader), findsOneWidget);
      expect(find.byKey(OrganizationKeys.addMember), findsOneWidget);
      expect(find.byKey(OrganizationKeys.removeMember('u-m1')), findsOneWidget);
    });

    testWidgets('部门老总：其他部门节点仍可见但没有维护入口', (tester) async {
      await pumpOrganizationPage(
        tester,
        repository: repositoryForViewer(departmentHeadViewer),
      );
      expect(
        find.byKey(OrganizationKeys.departmentNode('d2')),
        findsOneWidget,
        reason: '查看范围大于维护范围：可见节点不因维护范围被隐藏',
      );

      await tester.tap(find.byKey(OrganizationKeys.departmentNode('d2')));
      await tester.pumpAndSettle();
      expect(find.byKey(OrganizationKeys.editDepartment), findsNothing);
      expect(find.byKey(OrganizationKeys.deleteDepartment), findsNothing);

      await tester.tap(find.byKey(OrganizationKeys.teamNode('t3')));
      await tester.pumpAndSettle();
      expect(find.byKey(OrganizationKeys.editTeamName), findsNothing);
      expect(find.byKey(OrganizationKeys.assignLeader), findsNothing);
      expect(find.byKey(OrganizationKeys.addMember), findsNothing);
    });

    testWidgets('团队长：维护本人团队名称与成员，不创建团队/不任命负责人', (tester) async {
      await pumpOrganizationPage(
        tester,
        repository: repositoryForViewer(teamLeaderViewer),
      );
      expect(find.byKey(OrganizationKeys.createTeam), findsNothing);

      await tester.tap(find.byKey(OrganizationKeys.teamNode('t1')));
      await tester.pumpAndSettle();
      expect(find.byKey(OrganizationKeys.editTeamName), findsOneWidget);
      expect(find.byKey(OrganizationKeys.editTeam), findsNothing);
      expect(find.byKey(OrganizationKeys.addMember), findsOneWidget);
      expect(find.byKey(OrganizationKeys.removeMember('u-m1')), findsOneWidget);
      expect(find.byKey(OrganizationKeys.assignLeader), findsNothing);
      expect(find.byKey(OrganizationKeys.deleteTeam), findsNothing);
    });

    testWidgets('团队长：其他团队（含同部门）没有改名或成员维护入口', (tester) async {
      await pumpOrganizationPage(
        tester,
        repository: repositoryForViewer(teamLeaderViewer),
      );
      await tester.tap(find.byKey(OrganizationKeys.teamNode('t2')));
      await tester.pumpAndSettle();
      expect(find.byKey(OrganizationKeys.editTeamName), findsNothing);
      expect(find.byKey(OrganizationKeys.addMember), findsNothing);
      expect(find.byKey(OrganizationKeys.removeMember('u-m1')), findsNothing);
    });

    testWidgets('员工身份没有任何维护入口', (tester) async {
      await pumpOrganizationPage(
        tester,
        repository: repositoryForViewer(employeeViewer),
      );
      expect(find.byKey(OrganizationKeys.createDepartment), findsNothing);
      expect(find.byKey(OrganizationKeys.createTeam), findsNothing);
      expect(find.byKey(OrganizationKeys.editDepartment), findsNothing);
      expect(find.byKey(OrganizationKeys.deleteDepartment), findsNothing);
      expect(find.byKey(OrganizationKeys.editTeamName), findsNothing);
    });
  });

  group('维护表单与确认流程', () {
    testWidgets('打开维护对话框不使底层按钮停留在提交中（无无限进度动画）', (tester) async {
      final fake = adminRepository();
      await pumpOrganizationPage(tester, repository: fake);

      // 打开对话框的动作不得把 showDialog 的 Future 交给 PaperButton：
      // 该 Future 要到对话框关闭才完成，按钮会一直处于提交中并显示不确定进度动画，
      // 界面永不静止（pumpAndSettle 超时），用户也会看到一个假的“正在提交”。
      await tester.tap(find.byKey(OrganizationKeys.createTeam));
      await pumpUntilDialogSubmittable(tester);

      expect(find.byKey(OrganizationKeys.dialog), findsOneWidget);
      expect(
        find.byType(CircularProgressIndicator),
        findsNothing,
        reason: '对话框打开期间任何按钮都不得处于提交中',
      );

      await tester.tap(find.byKey(OrganizationKeys.dialogCancel));
      await pumpUntilDialogClosed(tester);
      expect(find.byKey(OrganizationKeys.dialog), findsNothing);

      // 取消后按钮的提交中状态已结束，可再次打开同一表单。
      await tester.tap(find.byKey(OrganizationKeys.createTeam));
      await pumpUntilDialogSubmittable(tester);
      expect(find.byKey(OrganizationKeys.dialog), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(fake.createdTeams, isEmpty);
    });

    testWidgets('新建团队：必填校验拦住空名称且不调用仓库', (tester) async {
      final fake = adminRepository();
      await pumpOrganizationPage(tester, repository: fake);
      await tester.tap(find.byKey(OrganizationKeys.createTeam));
      await pumpUntilDialogSubmittable(tester);
      expect(find.byKey(OrganizationKeys.dialog), findsOneWidget);
      expect(find.textContaining('在部门「研发部」下新建团队'), findsOneWidget);

      await tester.tap(find.byKey(OrganizationKeys.dialogSubmit));
      await pumpUntilText(tester, OrgValidationMessages.teamNameRequired);
      // 提示文案给示例、错误文案给动作要求，因此这里唯一命中字段级错误。
      expect(find.text(OrgValidationMessages.teamNameRequired), findsOneWidget);
      expect(fake.createdTeams, isEmpty);
      expect(fake.calls.where((call) => call == 'createTeam'), isEmpty);
      expect(find.byKey(OrganizationKeys.dialog), findsOneWidget);
    });

    testWidgets('新建团队成功：调用仓库、重新读取并显示新团队', (tester) async {
      final fake = adminRepository();
      await pumpOrganizationPage(tester, repository: fake);
      await tester.tap(find.byKey(OrganizationKeys.createTeam));
      await pumpUntilDialogSubmittable(tester);

      await tester.enterText(
        find.byKey(OrganizationKeys.formField(OrgFieldIds.name)),
        'D 组',
      );
      await selectPersonOption(
        tester,
        OrganizationKeys.formField(OrgFieldIds.leader),
        '队长戊（团队长）',
      );
      await tester.tap(find.byKey(OrganizationKeys.dialogSubmit));
      await pumpUntilDialogClosed(tester);
      await pumpUntilKey(tester, OrganizationKeys.actionFeedback);

      expect(fake.createdTeams.single.name, 'D 组');
      expect(fake.createdTeams.single.departmentId, 'd1');
      expect(fake.createdTeams.single.leaderUserId, 'u-lead2');
      expect(fake.loadCount, 2, reason: '写入成功后必须重新读取组织树');
      expect(find.byKey(OrganizationKeys.dialog), findsNothing);
      expect(find.byKey(OrganizationKeys.actionFeedback), findsOneWidget);
      expect(find.text('D 组'), findsWidgets);
    });

    testWidgets('无负责人候选时仍可留空创建团队', (tester) async {
      final fake = FakeOrganizationRepository(
        overview: const OrganizationOverview(
          viewer: adminViewer,
          snapshot: OrganizationSnapshot(
            departments: <OrgDepartment>[departmentD1],
            directory: <OrgPerson>[],
          ),
        ),
      );
      await pumpOrganizationPage(tester, repository: fake);
      await tester.tap(find.byKey(OrganizationKeys.createTeam));
      await pumpUntilDialogSubmittable(tester);
      expect(
        find.byKey(OrganizationKeys.formField(OrgFieldIds.leader)),
        findsNothing,
        reason: '没有候选时不显示负责人选择控件，但不阻止留空创建',
      );

      await tester.enterText(
        find.byKey(OrganizationKeys.formField(OrgFieldIds.name)),
        'D 组',
      );
      await tester.tap(find.byKey(OrganizationKeys.dialogSubmit));
      await pumpUntilDialogClosed(tester);
      await pumpUntilKey(tester, OrganizationKeys.actionFeedback);

      expect(fake.createdTeams.single.name, 'D 组');
      expect(fake.createdTeams.single.leaderUserId, '');
      expect(find.text('D 组'), findsWidgets);
    });

    testWidgets('无部门负责人候选时仍可留空创建部门', (tester) async {
      final fake = FakeOrganizationRepository(
        overview: const OrganizationOverview(
          viewer: adminViewer,
          snapshot: OrganizationSnapshot(
            departments: <OrgDepartment>[departmentD1],
            directory: <OrgPerson>[],
          ),
        ),
      );
      await pumpOrganizationPage(tester, repository: fake);
      await tester.tap(find.byKey(OrganizationKeys.createDepartment));
      await pumpUntilDialogSubmittable(tester);
      expect(
        find.byKey(OrganizationKeys.formField(OrgFieldIds.leader)),
        findsNothing,
      );

      await tester.enterText(
        find.byKey(OrganizationKeys.formField(OrgFieldIds.name)),
        '新部门',
      );
      await tester.tap(find.byKey(OrganizationKeys.dialogSubmit));
      await pumpUntilDialogClosed(tester);
      await pumpUntilKey(tester, OrganizationKeys.actionFeedback);

      expect(fake.createdDepartments.single.name, '新部门');
      expect(fake.createdDepartments.single.leaderUserId, '');
    });

    testWidgets('修改团队成功：提交名称与负责人并重新读取', (tester) async {
      final fake = adminRepository();
      await pumpOrganizationPage(tester, repository: fake);
      await tester.tap(find.byKey(OrganizationKeys.teamNode('t1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(OrganizationKeys.editTeam));
      await pumpUntilDialogSubmittable(tester);

      await tester.enterText(
        find.byKey(OrganizationKeys.formField(OrgFieldIds.name)),
        'A 组改名',
      );
      await tester.tap(find.byKey(OrganizationKeys.dialogSubmit));
      await pumpUntilDialogClosed(tester);
      await pumpUntilKey(tester, OrganizationKeys.actionFeedback);

      expect(fake.updatedTeams.single.teamId, 't1');
      expect(fake.updatedTeams.single.name, 'A 组改名');
      expect(fake.updatedTeams.single.leaderUserId, 'u-lead1');
      expect(find.text('A 组改名'), findsWidgets);
    });

    testWidgets('团队长修改本人负责团队名称并保留负责人', (tester) async {
      final fake = repositoryForViewer(teamLeaderViewer);
      await pumpOrganizationPage(tester, repository: fake);
      await tester.tap(find.byKey(OrganizationKeys.teamNode('t1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(OrganizationKeys.editTeamName));
      await pumpUntilDialogSubmittable(tester);
      expect(
        find.byKey(OrganizationKeys.formField(OrgFieldIds.name)),
        findsOneWidget,
      );
      expect(
        find.byKey(OrganizationKeys.formField(OrgFieldIds.leader)),
        findsNothing,
      );

      await tester.enterText(
        find.byKey(OrganizationKeys.formField(OrgFieldIds.name)),
        'A 组改名',
      );
      await tester.tap(find.byKey(OrganizationKeys.dialogSubmit));
      await pumpUntilDialogClosed(tester);
      await pumpUntilKey(tester, OrganizationKeys.actionFeedback);

      expect(fake.updatedTeams.single.teamId, 't1');
      expect(fake.updatedTeams.single.name, 'A 组改名');
      expect(fake.updatedTeams.single.leaderUserId, 'u-lead1');
      expect(find.text('A 组改名'), findsWidgets);
      expect(find.byKey(OrganizationKeys.memberRow('u-m1')), findsOneWidget);
    });

    testWidgets('部门老总修改本人负责部门名称与负责人', (tester) async {
      final fake = repositoryForViewer(departmentHeadViewer);
      await pumpOrganizationPage(tester, repository: fake);
      await tester.tap(find.byKey(OrganizationKeys.editDepartment));
      await pumpUntilDialogSubmittable(tester);
      expect(find.textContaining('修改部门「研发部」'), findsOneWidget);

      await tester.enterText(
        find.byKey(OrganizationKeys.formField(OrgFieldIds.name)),
        '研发部改名',
      );
      await tester.tap(
        find.byKey(OrganizationKeys.formField(OrgFieldIds.leader)),
      );
      await pumpUntil(
        tester,
        () => find.text('老总乙（部门老总）').hitTestable().evaluate().isNotEmpty,
        describe: '修改负责人时合法候选可见',
      );
      expect(find.text('老总甲（部门老总）').hitTestable(), findsOneWidget);
      expect(
        find.text('成员丙（员工）').hitTestable(),
        findsNothing,
        reason: '员工不能担任部门负责人',
      );
      expect(find.text('队长乙（团队长）').hitTestable(), findsNothing);
      expect(
        find.text('安管（管理员）').hitTestable(),
        findsNothing,
        reason: '管理员仍不能被选为部门负责人',
      );
      expect(find.text('创始（创始人）').hitTestable(), findsNothing);
      await tester.tap(find.text('老总乙（部门老总）').hitTestable().last);
      await pumpUntilDialogSubmittable(tester);
      await tester.tap(find.byKey(OrganizationKeys.dialogSubmit));
      await pumpUntilDialogClosed(tester);
      await pumpUntilKey(tester, OrganizationKeys.actionFeedback);

      expect(fake.updatedDepartments.single.departmentId, 'd1');
      expect(fake.updatedDepartments.single.name, '研发部改名');
      expect(fake.updatedDepartments.single.leaderUserId, 'u-head2');
      expect(find.text('研发部改名'), findsWidgets);
    });

    testWidgets('删除团队：确认后逻辑移除团队节点并保留记录', (tester) async {
      final fake = adminRepository();
      await pumpOrganizationPage(tester, repository: fake);
      await tester.tap(find.byKey(OrganizationKeys.teamNode('t1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(OrganizationKeys.deleteTeam));
      await pumpUntilDialogSubmittable(tester);
      expect(find.textContaining('确认删除该团队'), findsOneWidget);
      expect(find.textContaining('成员、用户、任务与日志记录保留'), findsWidgets);

      await tester.tap(find.byKey(OrganizationKeys.dialogSubmit));
      await pumpUntilDialogClosed(tester);
      await pumpUntil(
        tester,
        () => find.byKey(OrganizationKeys.teamNode('t1')).evaluate().isEmpty,
        describe: '已删除团队从组织树移除',
      );

      expect(fake.deletedTeams.single.teamId, 't1');
      expect(find.byKey(OrganizationKeys.teamNode('t1')), findsNothing);
    });

    testWidgets('任命负责人：部门一致性不满足时前端拒绝且不调用仓库', (tester) async {
      final fake = adminRepository();
      await pumpOrganizationPage(tester, repository: fake);
      await tester.tap(find.byKey(OrganizationKeys.teamNode('t1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(OrganizationKeys.assignLeader));
      await pumpUntilDialogSubmittable(tester);
      expect(find.textContaining('团队「A 组」（部门：研发部）'), findsOneWidget);

      await selectPersonOption(
        tester,
        OrganizationKeys.formField(OrgFieldIds.leader),
        '队长己（团队长）',
      );
      await tester.tap(find.byKey(OrganizationKeys.dialogSubmit));
      await pumpUntilText(tester, '还未加入「研发部」');

      expect(find.textContaining('还未加入「研发部」'), findsOneWidget);
      expect(find.textContaining('请先将其加入部门'), findsOneWidget);
      expect(fake.leaderAssignments, isEmpty);
      expect(find.byKey(OrganizationKeys.dialog), findsOneWidget);
    });

    testWidgets('添加成员成功：调用仓库并在重新读取后显示新成员', (tester) async {
      final fake = repositoryForViewer(teamLeaderViewer);
      await pumpOrganizationPage(tester, repository: fake);
      await tester.tap(find.byKey(OrganizationKeys.teamNode('t1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(OrganizationKeys.addMember));
      await pumpUntilDialogSubmittable(tester);
      expect(find.textContaining('团队「A 组」（部门：研发部）'), findsOneWidget);

      await selectPersonOption(
        tester,
        OrganizationKeys.formField(OrgFieldIds.member),
        '队长戊（团队长）',
      );
      await tester.tap(find.byKey(OrganizationKeys.dialogSubmit));
      await pumpUntilDialogClosed(tester);
      await pumpUntilKey(tester, OrganizationKeys.memberRow('u-lead2'));

      expect(fake.memberAdditions.single.teamId, 't1');
      expect(fake.memberAdditions.single.userId, 'u-lead2');
      expect(find.byKey(OrganizationKeys.actionFeedback), findsOneWidget);
      expect(find.byKey(OrganizationKeys.memberRow('u-lead2')), findsOneWidget);
      expect(find.textContaining('成员 3 名'), findsWidgets);
    });

    testWidgets('移除成员：确认对话框写明用户与团队后调用仓库', (tester) async {
      final fake = adminRepository();
      await pumpOrganizationPage(tester, repository: fake);
      await tester.tap(find.byKey(OrganizationKeys.teamNode('t1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(OrganizationKeys.removeMember('u-m1')));
      await pumpUntilDialogSubmittable(tester);

      expect(find.textContaining('人员「成员丙（员工）」／团队「A 组」'), findsOneWidget);
      expect(find.textContaining('不会删除人员或团队'), findsOneWidget);
      await tester.tap(find.byKey(OrganizationKeys.dialogSubmit));
      await pumpUntilDialogClosed(tester);
      await pumpUntil(
        tester,
        () => find.byKey(OrganizationKeys.memberRow('u-m1')).evaluate().isEmpty,
        describe: '被移除成员不再出现在成员列表',
      );

      expect(fake.memberRemovals.single.teamId, 't1');
      expect(fake.memberRemovals.single.userId, 'u-m1');
      expect(find.byKey(OrganizationKeys.memberRow('u-m1')), findsNothing);
    });

    testWidgets('删除部门：显示删除后果并确认后调用仓库', (tester) async {
      final fake = adminRepository();
      await pumpOrganizationPage(tester, repository: fake);
      await tester.tap(find.byKey(OrganizationKeys.deleteDepartment));
      await pumpUntilDialogSubmittable(tester);

      expect(find.textContaining('部门「研发部」'), findsWidgets);
      expect(find.textContaining('删除后，该部门及其下团队将不再显示'), findsWidgets);
      expect(find.textContaining('下属 2 个团队'), findsWidgets);
      expect(find.textContaining('团队不会改属其他部门'), findsWidgets);
      expect(find.textContaining('用户、任务与日志记录保留'), findsWidgets);

      await tester.tap(find.byKey(OrganizationKeys.dialogSubmit));
      await pumpUntilDialogClosed(tester);
      await pumpUntil(
        tester,
        () => find
            .byKey(OrganizationKeys.departmentNode('d1'))
            .evaluate()
            .isEmpty,
        describe: '已删除部门从组织树移除',
      );

      expect(fake.deletedDepartments.single.departmentId, 'd1');
      expect(find.byKey(OrganizationKeys.departmentNode('d1')), findsNothing);
      expect(find.byKey(OrganizationKeys.departmentNode('d2')), findsOneWidget);
    });

    testWidgets('后端拒绝维护时如实显示失败，不显示成功', (tester) async {
      final fake = repositoryForViewer(teamLeaderViewer)
        ..mutationError = const AppFailure(
          FailureKind.forbidden,
          message: '当前职位没有该组织维护操作的权限，服务端已拒绝。',
        );
      await pumpOrganizationPage(tester, repository: fake);
      await tester.tap(find.byKey(OrganizationKeys.teamNode('t1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(OrganizationKeys.addMember));
      await pumpUntilDialogSubmittable(tester);
      await selectPersonOption(
        tester,
        OrganizationKeys.formField(OrgFieldIds.member),
        '队长戊（团队长）',
      );
      await tester.tap(find.byKey(OrganizationKeys.dialogSubmit));
      await pumpUntilKey(tester, OrganizationKeys.dialogError);

      expect(find.byKey(OrganizationKeys.dialogError), findsOneWidget);
      expect(find.textContaining('服务端已拒绝'), findsWidgets);
      expect(find.byKey(OrganizationKeys.dialog), findsOneWidget);
      expect(
        find.textContaining('你没有该操作权限'),
        findsOneWidget,
        reason: '页面横幅必须是失败说明，而不是成功提示',
      );
      expect(find.textContaining('已将「队长戊（团队长）」加入团队'), findsNothing);
      expect(fake.memberAdditions, isEmpty);
    });

    testWidgets('取消对话框不产生任何写入', (tester) async {
      final fake = adminRepository();
      await pumpOrganizationPage(tester, repository: fake);
      await tester.tap(find.byKey(OrganizationKeys.deleteDepartment));
      await pumpUntilDialogSubmittable(tester);
      await tester.tap(find.byKey(OrganizationKeys.dialogCancel));
      await pumpUntilDialogClosed(tester);

      expect(find.byKey(OrganizationKeys.dialog), findsNothing);
      expect(fake.deletedDepartments, isEmpty);
      expect(fake.calls.where((call) => call.startsWith('delete')), isEmpty);
      expect(find.byKey(OrganizationKeys.departmentNode('d1')), findsOneWidget);
    });
  });
}
