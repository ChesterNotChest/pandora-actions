import 'package:pandora_actions/admin/features/organization/organization_placement.dart';
import 'package:pandora_actions/admin/features/organization/organization_archive.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/organization/organization_failure.dart';
import 'package:pandora_actions/admin/features/organization/organization_models.dart';
import 'package:pandora_actions/admin/features/organization/widgets/organization_common.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import 'organization_test_support.dart';

/// 组织架构页的实际交互：读取状态、主从布局、按资格提供的维护入口、
/// 表单校验与确认流程。全部断言都基于真实控件交互与仓库调用记录。
void main() {
  testWidgets('负责人槽成员栈用户池拖拽', (tester) async {
    final repository = BoardPlacementRepository();
    await pumpOrganizationPage(tester, repository: repository);

    expect(find.text('用户池'), findsOneWidget);
    expect(find.text('创始人和管理员'), findsOneWidget);
    expect(find.text('部门归档'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('org.drop.departmentLeader.d1')),
      findsOneWidget,
    );
    final search = find.byWidgetPredicate(
      (w) => w is TextField && w.decoration?.labelText == '姓名或账号',
    );
    await tester.enterText(search, '无部门庚');
    await tester.pumpAndSettle();
    final person = find
        .byWidgetPredicate((w) => w is Text && w.data == '无部门庚')
        .hitTestable()
        .first;
    final target = find.byKey(const ValueKey('org.drop.departmentMember.d1'));

    await tester.ensureVisible(person);
    await tester.dragFrom(
      tester.getCenter(person),
      tester.getCenter(target) - tester.getCenter(person),
    );
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsNothing);
    expect(repository.moves.single.$1, personNoDepartment.id);
    expect(repository.moves.single.$2.kind, OrgPlacementKind.departmentMember);
    expect(repository.moves.single.$2.organizationId, 'd1');
    expect(repository.departmentMemberRemovals, isEmpty);
  });

  testWidgets('负责人槽成员栈用户池拖拽 清空槽位和身份筛选', (tester) async {
    final repository = BoardPlacementRepository();
    await pumpOrganizationPage(tester, repository: repository);
    final source = find.text(personDeptHead.name).hitTestable().first;
    final target = find.byKey(const ValueKey('org.drop.pool.pool'));
    await tester.dragFrom(
      tester.getCenter(source),
      tester.getCenter(target) - tester.getCenter(source),
    );
    await tester.pumpAndSettle();
    expect(repository.moves.single.$2.kind, OrgPlacementKind.pool);
    expect(repository.overview!.snapshot.departmentOf('d1')!.leader, isNull);
    expect(find.textContaining('未任命负责人'), findsWidgets);
    expect(find.byType(AlertDialog), findsNothing);
    await tester.tap(find.byType(DropdownButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('团队长').last);
    await tester.pumpAndSettle();
    expect(find.text(personNoDepartment.name), findsNothing);
    expect(find.text(personLeadUnknownDepartments.name), findsOneWidget);
    await tester.tap(find.byType(DropdownButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('全部身份').last);
    await tester.pumpAndSettle();
    expect(find.text(personNoDepartment.name), findsOneWidget);
  });

  testWidgets('归档树只读任务', (tester) async {
    final repository = BoardArchiveRepository();
    await pumpOrganizationPage(tester, repository: repository);
    expect(find.text('部门归档').hitTestable(), findsOneWidget);
    await tester.tap(find.text('部门归档'));
    await tester.pumpAndSettle();
    expect(repository.archiveReads, 1);
    await tester.tap(find.text('旧研发部'));
    await tester.pumpAndSettle();
    expect(find.text('旧团队'), findsOneWidget);
    final task = find.text('历史任务');
    expect(task, findsOneWidget);
    final department = tester
        .element(task)
        .findAncestorWidgetOfExactType<ExpansionTile>()!;
    expect((department.title as Text).data, '旧研发部');
    await tester.tap(task);
    await tester.pumpAndSettle();
    expect(repository.taskReads, 1);
    expect(find.text('历史正文'), findsOneWidget);
    expect(find.text('历史记录'), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('旧研发部'), findsOneWidget);
    expect(find.widgetWithText(PaperButton, '关闭'), findsOneWidget);
    expect(find.text('恢复到此版本'), findsNothing);
    expect(find.text('编辑任务'), findsNothing);
    expect(repository.moves, isEmpty);
    expect(repository.createdTeams, isEmpty);
    expect(repository.memberAdditions, isEmpty);
    expect(repository.loadCount, 1);
    await tester.tap(find.widgetWithText(PaperButton, '关闭').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('关闭部门归档'));
    await tester.pumpAndSettle();
    final founder = BoardArchiveRepository()
      ..overview = overviewFixture(viewer: founderViewer);
    await pumpOrganizationPage(tester, repository: founder);
    expect(find.text('部门归档'), findsNothing);
    expect(founder.archiveReads, 0);
  });

  testWidgets('归档树只读任务 没有有效部门仍保留归档入口和历史失败重试', (tester) async {
    final repository = _ArchiveHistoryRepository()
      ..overview = overviewFixture(departments: const []);
    await pumpOrganizationPage(tester, repository: repository);
    expect(find.text('当前没有部门'), findsOneWidget);
    expect(find.text('部门归档').hitTestable(), findsOneWidget);
    await tester.tap(find.text('部门归档'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('旧研发部'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('历史任务'));
    await tester.pumpAndSettle();
    expect(find.text('历史正文'), findsOneWidget);
    expect(find.text('历史读取失败'), findsOneWidget);
    repository.historyFailure = false;
    await tester.tap(find.text('重试历史'));
    await tester.pumpAndSettle();
    expect(find.text('只读历史'), findsOneWidget);
    expect(repository.historyReads, 2);
    expect(repository.moves, isEmpty);
    expect(repository.loadCount, 1);
  });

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

  testWidgets('顶层只读区', (tester) async {
    final repository = BoardPlacementRepository();
    await pumpOrganizationPage(tester, repository: repository);
    for (final name in ['安管', '创始']) {
      final element = tester.element(find.text(name).first);
      expect(
        element.findAncestorWidgetOfExactType<Draggable<OrgPerson>>(),
        isNull,
      );
    }
    final targets = tester.widgetList<DragTarget<OrgPerson>>(
      find.byType(DragTarget<OrgPerson>),
    );
    for (final target in targets) {
      expect(
        target.onWillAcceptWithDetails!(
          DragTargetDetails(data: personAdmin, offset: Offset.zero),
        ),
        isFalse,
      );
    }
  });

  testWidgets('负责人缺部门历史修复与合法移动', (tester) async {
    final repository = BoardPlacementRepository();
    await pumpOrganizationPage(tester, repository: repository);
    final search = find.byWidgetPredicate(
      (w) => w is TextField && w.decoration?.labelText == '姓名或账号',
    );
    await tester.enterText(search, personNoDepartment.name);
    await tester.pumpAndSettle();
    final source = find
        .byWidgetPredicate(
          (w) => w is Text && w.data == personNoDepartment.name,
        )
        .hitTestable()
        .first;
    final target = find.byKey(const ValueKey('org.drop.departmentLeader.d1'));
    await tester.dragFrom(
      tester.getCenter(source),
      tester.getTopLeft(target) +
          const Offset(20, 20) -
          tester.getCenter(source),
    );
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(repository.moves.single.$2.kind, OrgPlacementKind.departmentLeader);
    expect(repository.departmentMemberAdditions, isEmpty);
    expect(
      repository.overview!.snapshot.departmentOf('d1')!.leader!.id,
      personNoDepartment.id,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('人员详情进入与返回', (tester) async {
    final repository = BoardPlacementRepository();
    final opened = <String>[];
    await pumpOrganizationPage(
      tester,
      repository: repository,
      initialTeamId: 't1',
      focusUserId: 'u-m1',
      onOpenPersonnel: (id) async {
        opened.add(id);
      },
    );
    expect(find.textContaining('从人员详情进入'), findsWidgets);
    await tester.ensureVisible(find.text(personMember1.name).first);
    await tester.tap(find.text(personMember1.name).first);
    await tester.pumpAndSettle();
    expect(opened.single, 'u-m1');
    expect(repository.loadCount, 2, reason: '返回人员详情后刷新组织事实');
  });

  testWidgets('拖拽取消或拒绝时不发布新位置', (tester) async {
    final repository = BoardPlacementRepository();
    await pumpOrganizationPage(tester, repository: repository);
    Future<void> drag() async {
      final source = find.text(personNoDepartment.name).hitTestable().first;
      final target = find.byKey(const ValueKey('org.drop.departmentMember.d1'));
      await tester.dragFrom(
        tester.getCenter(source),
        tester.getCenter(target) - tester.getCenter(source),
      );
      await tester.pumpAndSettle();
    }

    final source = find.text(personNoDepartment.name).hitTestable().first;
    await tester.dragFrom(
      tester.getCenter(source),
      Offset(0, 10 - tester.getCenter(source).dy),
    );
    await tester.pumpAndSettle();
    expect(repository.moves, isEmpty);
    final before = repository.overview;
    repository.mutationError = AppFailure.forbidden(message: '此人员已被调走，请刷新后重试。');
    await drag();
    expect(repository.overview, same(before));
    expect(find.textContaining('此人员已被调走'), findsWidgets);
    expect(repository.loadCount, 1);
  });

  testWidgets('名称修改通过菜单且取消归档不写入', (tester) async {
    final repository = BoardPlacementRepository();
    await pumpOrganizationPage(tester, repository: repository);
    await tester.tap(find.byTooltip('部门操作').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('修改名称').last);
    await tester.pumpAndSettle();
    expect(
      find.byKey(OrganizationKeys.formField(OrgFieldIds.leader)),
      findsNothing,
    );
    await tester.enterText(
      find.byKey(OrganizationKeys.formField(OrgFieldIds.name)),
      '新研发部',
    );
    await tester.tap(find.byKey(OrganizationKeys.dialogSubmit));
    await tester.pumpAndSettle();
    expect(repository.updatedDepartments.single.name, '新研发部');
    expect(repository.updatedDepartments.single.leaderUserId, '');
    expect(
      repository.overview!.snapshot.departmentOf('d1')!.leader,
      personDeptHead,
    );
    await tester.tap(find.byTooltip('部门操作').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('归档部门').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(OrganizationKeys.dialogCancel));
    await tester.pumpAndSettle();
    expect(repository.deletedDepartments, isEmpty);
  });
}

class _ArchiveHistoryRepository extends BoardArchiveRepository
    implements OrganizationArchiveHistoryRepository {
  bool historyFailure = true;
  int historyReads = 0;
  @override
  Future<List<String>> loadArchivedTaskHistory(String id) async {
    historyReads++;
    if (historyFailure) throw AppFailure.forbidden();
    return ['只读历史'];
  }
}
