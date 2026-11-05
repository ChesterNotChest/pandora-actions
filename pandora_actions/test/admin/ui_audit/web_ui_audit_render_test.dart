import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/goal/widgets/goal_column_frame.dart';
import 'package:pandora_actions/admin/features/home/widgets/journal_wall_card.dart';
import 'package:pandora_actions/admin/features/home/widgets/metric_card.dart';
import 'package:pandora_actions/admin/features/organization/widgets/organization_common.dart';
import 'package:pandora_actions/admin/features/organization/widgets/organization_workspace.dart';
import 'package:pandora_actions/admin/pages/admin_goal_page.dart';
import 'package:pandora_actions/admin/pages/admin_home_page.dart';
import 'package:pandora_actions/admin/pages/admin_organization_page.dart';
import 'package:pandora_actions/admin/shell/admin_nav_rail.dart';
import 'package:pandora_actions/admin/shell/admin_routes.dart';
import 'package:pandora_actions/admin/shell/admin_work_area.dart';

import '../organization/organization_test_support.dart';
import 'web_ui_audit_support.dart';

/// 生产 Widget 的响应式渲染审计。
///
/// 这不是像素基线测试：它用真实外壳 + 真实页面 + 测试夹具，在窄桌面与常规
/// 桌面、正常字号与 1.3 字号下渲染并保存 PNG；断言只覆盖可由渲染证明的
/// 拥挤/溢出（布局异常、控件互相覆盖、固定栏宽造成不可用）。
void main() {
  for (final Size viewport in auditViewports) {
    for (final double scale in auditTextScales) {
      final String viewportName = viewportToken(viewport);
      final String scaleName = scaleToken(scale);

      testWidgets('首页 $viewportName $scaleName：保存生产渲染并记录指标卡几何', (
        WidgetTester tester,
      ) async {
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
        final List<String> errors = drainLayoutExceptions(tester);
        expect(errors, isEmpty, reason: '首页 $viewportName $scaleName 不应有布局异常');
        final Rect rail = tester.getRect(find.byType(AdminNavRail));
        final Rect work = tester.getRect(find.byType(AdminWorkArea));
        auditMeasure('home.rail', rail);
        auditMeasure('home.work', work);
        expect(rail.right, lessThanOrEqualTo(work.left));
        expect(
          rail.top,
          moreOrLessEquals(work.top, epsilon: 0.01),
          reason: '侧栏与工作区同高',
        );
        final Finder cards = find.byType(MetricCard);
        expect(cards, findsNWidgets(4));
        final Map<double, List<double>> heightsByTop = <double, List<double>>{};
        for (int index = 0; index < 4; index++) {
          final Rect rect = tester.getRect(cards.at(index));
          heightsByTop
              .putIfAbsent(
                double.parse(rect.top.toStringAsFixed(1)),
                () => <double>[],
              )
              .add(rect.height);
          auditMeasure('home.metric[$index]', rect);
          expect(work.contains(rect.topLeft), isTrue);
        }
        for (final List<double> heights in heightsByTop.values) {
          final double maxHeight = heights.reduce(
            (double a, double b) => a > b ? a : b,
          );
          final double minHeight = heights.reduce(
            (double a, double b) => a < b ? a : b,
          );
          expect(
            maxHeight - minHeight,
            lessThanOrEqualTo(0.1),
            reason: '同一行指标卡高度应一致',
          );
        }
        final Finder wall = find.byType(JournalWallCard);
        expect(wall, findsOneWidget);
        final Rect wallRect = tester.getRect(wall);
        auditMeasure('home.wall', wallRect);
        expect(
          wallRect.width,
          moreOrLessEquals(work.width - 84, epsilon: 0.1),
          reason: '绿墙卡应占满工作区内宽（工作区左右各 24 边距）',
        );
        expect(
          wallRect.left,
          moreOrLessEquals(work.left + 48, epsilon: 0.1),
          reason: '首页内容与工作区 24 边距对齐，不再叠加页内 padding',
        );
        // 月份标签按月份周跨度铺开：不得再被压进 20 宽的单列截成「202…」。
        expect(find.text('6月'), findsOneWidget);
        expect(find.text('7月'), findsOneWidget);
        expect(find.text('8月'), findsOneWidget);
        expect(find.textContaining('2026年'), findsNothing);
        final File? file = await _capture(
          tester,
          'home-$viewportName-$scaleName',
        );
        auditNote('home captured=${file?.path}');
      });

      testWidgets('组织页 $viewportName $scaleName：部门详情生产渲染与主从几何', (
        WidgetTester tester,
      ) async {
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
        final List<String> errors = drainLayoutExceptions(tester);
        expect(errors, isEmpty, reason: '组织页 $viewportName $scaleName 不应有布局异常');
        final Rect rail = tester.getRect(find.byType(AdminNavRail));
        final Rect work = tester.getRect(find.byType(AdminWorkArea));
        auditMeasure('org.rail', rail);
        auditMeasure('org.work', work);
        final Rect scopeBar = tester.getRect(
          find.byKey(OrganizationKeys.scopeBar),
        );
        auditMeasure('org.scopeBar', scopeBar);
        final Rect tree = tester.getRect(find.byKey(OrganizationKeys.tree));
        final Rect detail = tester.getRect(find.byKey(OrganizationKeys.detail));
        auditMeasure('org.tree', tree);
        auditMeasure('org.detail', detail);
        expect(rail.right, lessThanOrEqualTo(work.left));
        expect(work.contains(scopeBar.topLeft), isTrue);
        expect(work.contains(detail.topLeft), isTrue);
        expect(detail.right, moreOrLessEquals(work.right - 36, epsilon: 0.1));
        final bool sideBySide = tree.top == detail.top;
        if (sideBySide) {
          // 宽屏：组织树 + 一个连贯详情，仅两栏。
          expect(tree.right, lessThanOrEqualTo(detail.left));
          expect(
            tree.width,
            moreOrLessEquals(
              ((work.width - 84) * 0.42).clamp(
                0,
                OrganizationWorkspace.treePaneWidth,
              ),
              epsilon: 0.1,
            ),
          );
        } else {
          // 窄屏：上下堆叠，详情占满可用宽度，不出现第三个窄栏。
          expect(tree.bottom, lessThanOrEqualTo(detail.top));
          expect(tree.width, moreOrLessEquals(detail.width, epsilon: 0.1));
        }
        auditNote('org layout=${sideBySide ? 'side-by-side' : 'stacked'}');
        await _capture(tester, 'org-department-$viewportName-$scaleName');

        // 选中有维护动作的团队，验证底部动作区与长中文详情。
        // 窄屏堆叠时组织树视口只够首行，团队节点尚未构建；滚动组织树后再点。
        await _selectLongTeam(tester);
        final List<String> teamErrors = drainLayoutExceptions(tester);
        expect(
          teamErrors,
          isEmpty,
          reason: '组织团队详情 $viewportName $scaleName 不应有布局异常',
        );
        final Rect teamDetail = tester.getRect(
          find.byKey(OrganizationKeys.detail),
        );
        auditMeasure('org.team.detail', teamDetail);
        for (final Key key in <Key>[
          OrganizationKeys.editTeam,
          OrganizationKeys.deleteTeam,
          OrganizationKeys.assignLeader,
          OrganizationKeys.addMember,
        ]) {
          final Rect action = tester.getRect(find.byKey(key));
          auditMeasure('org.team.action.${key.toString()}', action);
          expect(
            action.left,
            greaterThanOrEqualTo(teamDetail.left),
            reason: '团队动作不得越出详情左侧',
          );
          expect(
            action.right,
            lessThanOrEqualTo(teamDetail.right),
            reason: '团队动作不得被详情右缘裁切',
          );
          expect(
            action.bottom,
            lessThanOrEqualTo(teamDetail.bottom),
            reason: '团队动作必须在详情底部以内可点击',
          );
        }
        await _capture(tester, 'org-team-$viewportName-$scaleName');
      });

      testWidgets('目标页 $viewportName $scaleName：等高两栏生产渲染与表格几何', (
        WidgetTester tester,
      ) async {
        await pumpAuditPage(
          tester,
          viewport: viewport,
          location: AdminRoutes.goals,
          textScale: scale,
          page: AdminGoalPage(repository: auditGoalRepository()),
        );
        final List<String> errors = drainLayoutExceptions(tester);
        expect(errors, isEmpty, reason: '目标页 $viewportName $scaleName 不应有布局异常');
        final Rect rail = tester.getRect(find.byType(AdminNavRail));
        final Rect work = tester.getRect(find.byType(AdminWorkArea));
        auditMeasure('goal.rail', rail);
        auditMeasure('goal.work', work);
        expect(rail.right, lessThanOrEqualTo(work.left));
        final Rect config = tester.getRect(
          find.byKey(const ValueKey<String>('goal-config-column')),
        );
        final Rect pool = tester.getRect(
          find.byKey(const ValueKey<String>('goal-pool-column')),
        );
        auditMeasure('goal.config', config);
        auditMeasure('goal.pool', pool);
        expect(config.top, moreOrLessEquals(pool.top, epsilon: 0.1));
        expect(config.bottom, moreOrLessEquals(pool.bottom, epsilon: 0.1));
        expect(
          config.height,
          moreOrLessEquals(pool.height, epsilon: 0.1),
          reason: '两栏必须等高，不随各自条目数收缩',
        );
        expect(config.width, greaterThan(300));
        expect(pool.width, greaterThan(300));
        final Rect frame = tester.getRect(find.byType(GoalColumnFrame).last);
        auditMeasure('goal.pool.frame', frame);
        // 1024/1366 的池列内容宽分别约 322/493，均低于五列表格下限：
        // 应切换为紧凑行，不再显示会被裁切的表头。
        expect(
          find.text('目标原文'),
          findsNothing,
          reason: '窄列不再渲染五列表头（表头列宽不足会截断「最近编辑时间」）',
        );
        final Rect row = tester.getRect(
          find.byKey(const ValueKey<String>('goal-pool-row-g-long-1')),
        );
        auditMeasure('goal.pool.row[0]', row);
        expect(row.left, greaterThanOrEqualTo(frame.left));
        expect(row.right, lessThanOrEqualTo(frame.right));
        // 状态名只显示一行完整文字，不应被压成竖排「进 / 行 / 中」。
        final Finder status = find.text('进行中');
        expect(status, findsWidgets);
        final double statusTextHeight = tester.getSize(status.first).height;
        expect(
          statusTextHeight,
          lessThan(scale > 1.2 ? 40 : 32),
          reason: '状态名应单行显示，实际高度 $statusTextHeight',
        );
        final Finder editedAt = find.byKey(
          const ValueKey<String>('goal-pool-editedAt-g-long-1'),
        );
        expect(editedAt, findsOneWidget);
        expect(
          find.descendant(
            of: editedAt,
            matching: find.text('最近编辑：2026.09.01 周二'),
          ),
          findsOneWidget,
          reason: '紧凑行仍要显示完整的最近编辑时间',
        );
        final Finder archive = find.byKey(
          const ValueKey<String>('goal-pool-archive-g-long-1'),
        );
        expect(archive, findsOneWidget);
        final Rect archiveRect = tester.getRect(archive);
        expect(archiveRect.left, greaterThanOrEqualTo(row.left));
        expect(archiveRect.right, lessThanOrEqualTo(row.right));
        expect(archiveRect.bottom, lessThanOrEqualTo(row.bottom));
        await _capture(tester, 'goal-$viewportName-$scaleName');
      });
    }
  }

  testWidgets('组织页 1024×768 1.3：新建团队表单对话框', (WidgetTester tester) async {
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
    final List<String> initialErrors = drainLayoutExceptions(tester);
    expect(initialErrors, isEmpty, reason: '组织详情在 1024×768、字号 1.3 不应溢出');
    final Finder createTeam = find.byKey(OrganizationKeys.createTeam);
    expect(createTeam, findsOneWidget);
    await tester.tap(createTeam);
    await tester.pumpAndSettle(const Duration(milliseconds: 50));
    final List<String> errors = drainLayoutExceptions(tester);
    expect(errors, isEmpty, reason: '新建团队表单在 1024×768、字号 1.3 不应溢出');
    final Rect dialog = tester.getRect(find.byKey(OrganizationKeys.dialog));
    final Rect cancel = tester.getRect(
      find.byKey(OrganizationKeys.dialogCancel),
    );
    final Rect submit = tester.getRect(
      find.byKey(OrganizationKeys.dialogSubmit),
    );
    auditMeasure('org.dialog', dialog);
    auditMeasure('org.dialog.cancel', cancel);
    auditMeasure('org.dialog.submit', submit);
    expect(dialog.left, greaterThanOrEqualTo(0));
    expect(dialog.right, lessThanOrEqualTo(1024));
    expect(cancel.right, lessThan(submit.left), reason: '取消与提交按钮不重叠');
    expect(submit.right, lessThanOrEqualTo(dialog.right));
    expect(
      find.textContaining('全球智能物流与供应链数字化研发中心'),
      findsWidgets,
      reason: '表单必须写明当前操作目标的长中文部门名',
    );
    await _capture(tester, 'org-dialog-create-team-1024x768-scale-1.3');
  });
}

/// 滚动组织树并选中长名称团队（窄屏堆叠时树视口较小）。
Future<void> _selectLongTeam(WidgetTester tester) async {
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

Future<File?> _capture(WidgetTester tester, String name) async {
  try {
    final String path = await captureAuditPng(tester, name);
    return File(path);
  } catch (error) {
    auditNote('capture $name failed: $error');
    return null;
  }
}
