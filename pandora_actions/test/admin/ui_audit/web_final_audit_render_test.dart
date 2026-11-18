import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/goal_archive/goal_archive_repository.dart';
import 'package:pandora_actions/admin/features/home/widgets/journal_wall_card.dart';
import 'package:pandora_actions/admin/features/organization/widgets/organization_common.dart';
import 'package:pandora_actions/admin/features/organization/widgets/organization_workspace.dart';
import 'package:pandora_actions/admin/pages/admin_goal_archive_page.dart';
import 'package:pandora_actions/admin/pages/admin_goal_page.dart';
import 'package:pandora_actions/admin/pages/admin_home_page.dart';
import 'package:pandora_actions/admin/pages/admin_organization_page.dart';
import 'package:pandora_actions/admin/pages/admin_personnel_page.dart';
import 'package:pandora_actions/admin/shell/admin_routes.dart';
import 'package:pandora_actions/admin/shell/admin_work_area.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import '../goal_archive/goal_archive_test_doubles.dart';
import '../organization/organization_test_support.dart';
import 'web_final_audit_fixtures.dart';
import 'web_ui_audit_support.dart';

/// 管理端 Web 最终渲染审计：真实外壳 + 真实生产页面 + 内嵌中文字体。
///
/// 覆盖 1024×768 / 1366×768、字号 1.0 / 1.3；断言只针对可由渲染证明的
/// 拥挤与断裂：二次边距、工具栏互相拆散、标题被固定动作列压碎、
/// 组织树可视高度不足、标签与值粘连、弹窗动作越出视口。
void main() {
  const List<(Size, double)> combos = <(Size, double)>[
    (Size(1024, 768), 1.0),
    (Size(1024, 768), 1.3),
    (Size(1366, 768), 1.0),
    (Size(1366, 768), 1.3),
  ];

  Future<void> capture(WidgetTester tester, String name) async {
    final String path = await captureAuditPng(
      tester,
      name,
      directory: auditFinalOutputDirectory(),
    );
    auditNote('captured=$path');
  }

  Future<void> expectClean(WidgetTester tester, String reason) async {
    expect(drainLayoutExceptions(tester), isEmpty, reason: reason);
  }

  Rect workRect(WidgetTester tester) =>
      tester.getRect(find.byType(AdminWorkArea));

  double contentLeft(WidgetTester tester) => workRect(tester).left + 48;

  /// 标签列宽减去文字实际绘制宽度：固定列宽内的真实可读留白。
  ///
  /// `getRect` 量的是 `SizedBox` 的紧约束盒子，文字即使贴边也会返回列宽；
  /// 因此用 TextPainter 以同一字号/缩放测量实际字宽。
  double labelInnerGap(WidgetTester tester, Finder labelFinder) {
    final Text label = tester.widget<Text>(labelFinder);
    final BuildContext context = tester.element(labelFinder);
    final TextStyle style = label.style ?? DefaultTextStyle.of(context).style;
    final TextPainter painter = TextPainter(
      text: TextSpan(text: label.data ?? '', style: style),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final double gap = tester.getSize(labelFinder).width - painter.width;
    painter.dispose();
    return gap;
  }

  Future<void> selectLongTeam(WidgetTester tester) async {
    final Finder node = find.byKey(OrganizationKeys.teamNode('t-long'));
    final Finder treeList = find.byKey(OrganizationKeys.treeList);
    for (int attempt = 0; attempt < 6 && node.evaluate().isEmpty; attempt++) {
      await tester.drag(treeList, const Offset(0, -80));
      await tester.pumpAndSettle(const Duration(milliseconds: 50));
    }
    expect(node, findsOneWidget);
    await tester.ensureVisible(node);
    await tester.pumpAndSettle(const Duration(milliseconds: 50));
    await tester.tap(node);
    await tester.pumpAndSettle(const Duration(milliseconds: 50));
  }

  Future<void> openFirstPersonnelDetail(WidgetTester tester) async {
    final Finder cardButton = find.text('查看资料');
    final Finder rowButton = find.text('查看');
    final Finder target = cardButton.evaluate().isNotEmpty
        ? cardButton.first
        : rowButton.first;
    await tester.tap(target);
    await tester.pumpAndSettle(const Duration(milliseconds: 50));
  }

  testWidgets('深色首页 1600×900 渲染预览', (WidgetTester tester) async {
    await pumpAuditPage(
      tester,
      viewport: const Size(1600, 900),
      location: AdminRoutes.home,
      brightness: Brightness.dark,
      page: AdminHomePage(
        repository: auditHomeRepository(),
        clock: () => DateTime.utc(2026, 9, 1, 3),
      ),
    );
    await expectClean(tester, '深色首页不应有布局异常');
    await capture(tester, 'home-1600x900-dark');
  });

  for (final (Size viewport, double scale) in combos) {
    final String vp = viewportToken(viewport);
    final String sc = scaleToken(scale);
    final String suffix = '$vp-$sc';

    testWidgets('首页 $suffix：工作区对齐与绿墙占满', (WidgetTester tester) async {
      await pumpAuditPage(
        tester,
        viewport: viewport,
        location: AdminRoutes.home,
        textScale: scale,
        page: AdminHomePage(
          repository: auditHomeRepository(),
          clock: () => DateTime.utc(2026, 9, 1, 3),
        ),
      );
      await expectClean(tester, '首页 $suffix 不应有布局异常');
      final Rect work = workRect(tester);
      final Rect wall = tester.getRect(find.byType(JournalWallCard));
      auditMeasure('home.$suffix.work', work);
      auditMeasure('home.$suffix.wall', wall);
      expect(wall.left, moreOrLessEquals(contentLeft(tester), epsilon: 0.1));
      expect(wall.width, moreOrLessEquals(work.width - 84, epsilon: 0.1));
      await capture(tester, 'home-$suffix');
    });

    testWidgets('组织页 $suffix：树可视高度与团队动作', (WidgetTester tester) async {
      await pumpAuditPage(
        tester,
        viewport: viewport,
        location: AdminRoutes.organization,
        textScale: scale,
        page: AdminOrganizationPage(
          repository: FakeOrganizationRepository(
            overview: auditOrganizationOverview(),
          ),
        ),
      );
      await expectClean(tester, '组织页 $suffix 不应有布局异常');
      final Rect work = workRect(tester);
      final Rect tree = tester.getRect(find.byKey(OrganizationKeys.tree));
      final Rect treeList = tester.getRect(
        find.byKey(OrganizationKeys.treeList),
      );
      final Rect detail = tester.getRect(find.byKey(OrganizationKeys.detail));
      auditMeasure('org.$suffix.work', work);
      auditMeasure('org.$suffix.tree', tree);
      auditMeasure('org.$suffix.treeList', treeList);
      auditMeasure('org.$suffix.detail', detail);
      final bool sideBySide = tree.top == detail.top;
      if (sideBySide) {
        expect(tree.right, lessThanOrEqualTo(detail.left));
        expect(
          tree.width,
          moreOrLessEquals(
            ((workRect(tester).width - 84) * 0.42).clamp(
              0,
              OrganizationWorkspace.treePaneWidth,
            ),
            epsilon: 0.1,
          ),
        );
      } else {
        expect(tree.bottom, lessThanOrEqualTo(detail.top));
        expect(tree.width, moreOrLessEquals(detail.width, epsilon: 0.1));
        // 1.3 字号下修复前只有 47.8；修复后应至少能看到两行节点。
        expect(
          treeList.height,
          greaterThanOrEqualTo(120),
          reason: '堆叠时组织树必须保留可浏览的列表高度',
        );
      }
      await capture(tester, 'org-department-$suffix');

      await selectLongTeam(tester);
      await expectClean(tester, '组织团队详情 $suffix 不应有布局异常');
      final Rect teamDetail = tester.getRect(
        find.byKey(OrganizationKeys.detail),
      );
      auditMeasure('org.$suffix.team.detail', teamDetail);
      for (final Key key in <Key>[
        OrganizationKeys.editTeam,
        OrganizationKeys.deleteTeam,
        OrganizationKeys.assignLeader,
        OrganizationKeys.addMember,
      ]) {
        final Rect action = tester.getRect(find.byKey(key));
        expect(action.left, greaterThanOrEqualTo(teamDetail.left));
        expect(action.right, lessThanOrEqualTo(teamDetail.right));
        expect(action.bottom, lessThanOrEqualTo(teamDetail.bottom));
      }
      await capture(tester, 'org-team-$suffix');
    });

    testWidgets('目标页 $suffix：等高两栏与紧凑目标池', (WidgetTester tester) async {
      await pumpAuditPage(
        tester,
        viewport: viewport,
        location: AdminRoutes.goals,
        textScale: scale,
        page: AdminGoalPage(repository: auditGoalRepository()),
      );
      await expectClean(tester, '目标页 $suffix 不应有布局异常');
      final Rect config = tester.getRect(
        find.byKey(const ValueKey<String>('goal-config-column')),
      );
      final Rect pool = tester.getRect(
        find.byKey(const ValueKey<String>('goal-pool-column')),
      );
      auditMeasure('goal.$suffix.config', config);
      auditMeasure('goal.$suffix.pool', pool);
      expect(config.top, moreOrLessEquals(pool.top, epsilon: 0.1));
      expect(config.bottom, moreOrLessEquals(pool.bottom, epsilon: 0.1));
      expect(
        config.height,
        moreOrLessEquals(pool.height, epsilon: 0.1),
        reason: '两栏必须等高',
      );
      expect(find.text('目标原文'), findsNothing);
      final Rect status = tester.getRect(find.text('进行中').first);
      expect(status.height, lessThan(scale > 1.2 ? 40 : 32));
      await capture(tester, 'goal-$suffix');
    });

    testWidgets('人员页 $suffix：工具行对齐、标签与值不粘连', (WidgetTester tester) async {
      await pumpAuditPage(
        tester,
        viewport: viewport,
        location: AdminRoutes.personnel,
        textScale: scale,
        page: AdminPersonnelPage(
          repository: auditPersonnelRepository(),
          viewer: auditAdminViewer,
        ),
      );
      await expectClean(tester, '人员页 $suffix 不应有布局异常');
      final Rect work = workRect(tester);
      final Rect search = tester.getRect(
        find.byKey(const Key('personnel-search')),
      );
      auditMeasure('personnel.$suffix.work', work);
      auditMeasure('personnel.$suffix.search', search);
      expect(
        search.left,
        moreOrLessEquals(contentLeft(tester) + 24, epsilon: 0.1),
      );
      expect(search.right, lessThanOrEqualTo(work.right));

      final Finder longLabel = find.text('登录名');
      if (longLabel.evaluate().isNotEmpty) {
        final Finder longValue = find.text('zhuge.yunfan');
        expect(longValue, findsWidgets);
        final double gap = labelInnerGap(tester, longLabel.first);
        auditNote('personnel.$suffix.labelGap=${gap.toStringAsFixed(1)}');
        expect(gap, greaterThanOrEqualTo(8), reason: '1.3 字号下「登录名」标签与值不得贴在一起');
        await capture(tester, 'personnel-$suffix');
      } else {
        // 1366 宽表：长姓名与电话保持列布局并可查看完整原文。
        expect(find.text('姓名'), findsOneWidget);
        expect(find.text('电话号码'), findsOneWidget);
        await capture(tester, 'personnel-$suffix');
      }
    });

    testWidgets('归档页 $suffix：长文本列布局稳定', (WidgetTester tester) async {
      await pumpAuditPage(
        tester,
        viewport: viewport,
        location: AdminRoutes.goalArchive,
        textScale: scale,
        page: AdminGoalArchivePage(
          repository: ScriptedGoalArchiveRepository(<GoalArchiveReadResult>[
            readPage(
              auditArchivedGoals(),
              hasMore: false,
              total: auditArchivedGoals().length,
            ),
          ]),
          onBack: () {},
        ),
      );
      await expectClean(tester, '归档页 $suffix 不应有布局异常');
      expect(find.text('没有更多了'), findsOneWidget);
      await capture(tester, 'archive-$suffix');
    });
  }

  testWidgets('人员详情浮层 1024×768、1.3：标签与操作可读', (WidgetTester tester) async {
    await pumpAuditPage(
      tester,
      viewport: const Size(1024, 768),
      location: AdminRoutes.personnel,
      textScale: 1.3,
      page: AdminPersonnelPage(
        repository: auditPersonnelRepository(),
        viewer: auditAdminViewer,
      ),
    );
    await openFirstPersonnelDetail(tester);
    await expectClean(tester, '人员详情浮层 1.3 不应有布局异常');
    final Finder label = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.text('登录名'),
    );
    final Finder value = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.text('zhuge.yunfan'),
    );
    expect(label, findsOneWidget);
    expect(value, findsOneWidget);
    final double gap = labelInnerGap(tester, label);
    auditNote('personnel.detail.labelGap=${gap.toStringAsFixed(1)}');
    expect(gap, greaterThanOrEqualTo(8));
    for (final String action in <String>['关闭', '编辑资料', '重置密码', '离职']) {
      final Rect rect = tester.getRect(
        find.widgetWithText(PaperButton, action),
      );
      expect(rect.bottom, lessThanOrEqualTo(768));
      expect(rect.right, lessThanOrEqualTo(1024));
    }
    await capture(tester, 'personnel-detail-1024x768-scale-1.3');
  });

  testWidgets('人员表单浮层 1024×768、1.3：动作在视口内', (WidgetTester tester) async {
    await pumpAuditPage(
      tester,
      viewport: const Size(1024, 768),
      location: AdminRoutes.personnel,
      textScale: 1.3,
      page: AdminPersonnelPage(
        repository: auditPersonnelRepository(),
        viewer: auditAdminViewer,
      ),
    );
    await tester.tap(find.text('新建人员'));
    await tester.pumpAndSettle(const Duration(milliseconds: 50));
    await expectClean(tester, '人员表单浮层 1.3 不应有布局异常');
    final Rect cancel = tester.getRect(find.widgetWithText(PaperButton, '取消'));
    final Rect create = tester.getRect(
      find.widgetWithText(PaperButton, '创建人员'),
    );
    auditMeasure('personnel.form.cancel', cancel);
    auditMeasure('personnel.form.create', create);
    expect(cancel.right, lessThan(create.left));
    expect(create.right, lessThanOrEqualTo(1024));
    expect(create.bottom, lessThanOrEqualTo(768));
    await capture(tester, 'personnel-form-1024x768-scale-1.3');
  });

  testWidgets('人员表单：姓名、必填证件号与推导生日截图', (WidgetTester tester) async {
    await pumpAuditPage(
      tester,
      viewport: const Size(1024, 1100),
      location: AdminRoutes.personnel,
      page: AdminPersonnelPage(
        repository: auditPersonnelRepository(),
        viewer: auditAdminViewer,
      ),
    );
    await tester.tap(find.text('新建人员'));
    await tester.pumpAndSettle(const Duration(milliseconds: 50));
    await tester.enterText(
      find.byKey(const Key('personnel-form-username')),
      'li.si',
    );
    await tester.enterText(find.byKey(const Key('personnel-form-name')), '李·四');
    await tester.enterText(
      find.byKey(const Key('personnel-form-idcard')),
      '110101199001011237',
    );
    await tester.enterText(
      find.byKey(const Key('personnel-form-email')),
      'li.si@example.com',
    );
    await tester.enterText(
      find.byKey(const Key('personnel-form-phone')),
      '13800000000',
    );
    await tester.pumpAndSettle(const Duration(milliseconds: 50));

    await expectClean(tester, '人员表单截图前不应有布局异常');
    expect(find.text('1990.01.01'), findsOneWidget);
    expect(find.byType(PaperOptionalDateField), findsNothing);

    final Directory output = Directory(
      '${Directory.current.parent.path}${Platform.pathSeparator}.cache'
      '${Platform.pathSeparator}personnel-fields-review',
    )..createSync(recursive: true);
    final String path = await captureAuditPng(
      tester,
      'personnel-form-derived-birthday',
      directory: output,
    );
    auditNote('captured=$path');
  });

  testWidgets('目标选择浮层 1024×768、1.3：宽度与动作可用', (WidgetTester tester) async {
    await pumpAuditPage(
      tester,
      viewport: const Size(1024, 768),
      location: AdminRoutes.goals,
      textScale: 1.3,
      page: AdminGoalPage(repository: auditGoalRepository()),
    );
    await tester.tap(find.text('选择目标…'));
    await tester.pumpAndSettle(const Duration(milliseconds: 50));
    await expectClean(tester, '目标选择浮层 1.3 不应有布局异常');
    final Rect cancel = tester.getRect(find.widgetWithText(PaperButton, '取消'));
    final Rect confirm = tester.getRect(
      find.widgetWithText(PaperButton, '确认选择'),
    );
    expect(cancel.right, lessThan(confirm.left));
    expect(confirm.right, lessThanOrEqualTo(1024));
    expect(confirm.bottom, lessThanOrEqualTo(768));
    await capture(tester, 'goal-picker-1024x768-scale-1.3');
  });

  testWidgets('组织任命负责人浮层 1024×768、1.3：长目标名不越界', (WidgetTester tester) async {
    await pumpAuditPage(
      tester,
      viewport: const Size(1024, 768),
      location: AdminRoutes.organization,
      textScale: 1.3,
      page: AdminOrganizationPage(
        repository: FakeOrganizationRepository(
          overview: auditOrganizationOverview(),
        ),
      ),
    );
    await selectLongTeam(tester);
    await tester.tap(find.byKey(OrganizationKeys.assignLeader));
    await tester.pumpAndSettle(const Duration(milliseconds: 50));
    await expectClean(tester, '组织任命负责人浮层 1.3 不应有布局异常');
    final Rect targetBlock = tester.getRect(
      find
          .descendant(
            of: find.byKey(OrganizationKeys.dialog),
            matching: find.byType(OrganizationNoticeBlock),
          )
          .first,
    );
    final Rect cancel = tester.getRect(
      find.byKey(OrganizationKeys.dialogCancel),
    );
    final Rect submit = tester.getRect(
      find.byKey(OrganizationKeys.dialogSubmit),
    );
    auditMeasure('org.dialog.assign.target', targetBlock);
    auditMeasure('org.dialog.assign.cancel', cancel);
    auditMeasure('org.dialog.assign.submit', submit);
    // Dialog 根节点是全屏布局盒；用内容块宽度核对 560 上限，并确认动作在视口内。
    expect(targetBlock.width, lessThanOrEqualTo(560));
    expect(targetBlock.width, greaterThan(400));
    expect(cancel.right, lessThan(submit.left));
    expect(submit.right, lessThanOrEqualTo(1024));
    expect(submit.bottom, lessThanOrEqualTo(768));
    expect(find.textContaining('智能供应链与跨境履约平台研发团队'), findsWidgets);
    await capture(tester, 'org-dialog-assign-leader-1024x768-scale-1.3');
  });

  testWidgets('深色 1024×768、1.3：组织页无溢出', (WidgetTester tester) async {
    await pumpAuditPage(
      tester,
      viewport: const Size(1024, 768),
      location: AdminRoutes.organization,
      textScale: 1.3,
      brightness: Brightness.dark,
      page: AdminOrganizationPage(
        repository: FakeOrganizationRepository(
          overview: auditOrganizationOverview(),
        ),
      ),
    );
    await expectClean(tester, '深色组织页不应有布局异常');
    await capture(tester, 'org-department-1024x768-scale-1.3-dark');
  });

  testWidgets('组织页 1366 并排仍为两栏', (WidgetTester tester) async {
    await pumpAuditPage(
      tester,
      viewport: const Size(1366, 768),
      location: AdminRoutes.organization,
      textScale: 1.0,
      page: AdminOrganizationPage(
        repository: FakeOrganizationRepository(
          overview: auditOrganizationOverview(),
        ),
      ),
    );
    final Rect tree = tester.getRect(find.byKey(OrganizationKeys.tree));
    final Rect detail = tester.getRect(find.byKey(OrganizationKeys.detail));
    expect(tree.right, lessThanOrEqualTo(detail.left));
    expect(
      tree.width,
      moreOrLessEquals(
        ((workRect(tester).width - 84) * 0.42).clamp(
          0,
          OrganizationWorkspace.treePaneWidth,
        ),
        epsilon: 0.1,
      ),
    );
  });
}
