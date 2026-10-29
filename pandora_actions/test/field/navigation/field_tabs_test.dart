import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_icon.dart';
import 'package:pandora_actions/field/navigation/field_branch.dart';
import 'package:pandora_actions/field/navigation/field_routes.dart';
import 'package:pandora_actions/field/navigation/field_tabs.dart';

import 'support/field_navigation_harness.dart';

/// 覆盖 `frontend--field-navigation` 的「员工端底部导航」与
/// 「无导航不可达的顶层页面」两个 Requirement 的静态结构部分。
void main() {
  group('员工端底部导航', () {
    test('恰好五个入口，名称对应主页/视图/日志/AI 分析/我的', () {
      expect(FieldTabRegistry.descriptors.length, 5);
      expect(
        FieldTabRegistry.descriptors.map((d) => d.label).toList(),
        <String>['主页', '视图', '日志', 'AI 分析', '我的'],
      );
    });

    test('五个入口分别对应五个栏，不重不漏', () {
      expect(
        FieldTabRegistry.descriptors.map((d) => d.branch).toSet(),
        FieldBranch.values.toSet(),
      );
      expect(FieldBranch.values.length, 5);
    });

    test('每个入口都有图标、短文字与无障碍名称', () {
      for (final descriptor in FieldTabRegistry.descriptors) {
        expect(
          descriptor.label,
          isNotEmpty,
          reason: '${descriptor.branch} 缺短文字',
        );
        expect(
          descriptor.tooltip,
          isNotEmpty,
          reason: '${descriptor.branch} 缺无障碍名称',
        );
        expect(descriptor.iconSize, 28, reason: '顶层导航图标视觉尺寸基线为 28');
      }
    });

    test('五个入口使用同一系列的手绘轮廓图形，不复用同一个图标', () {
      final glyphs = FieldTabRegistry.descriptors.map((d) => d.glyph).toList();
      expect(glyphs.toSet().length, 5, reason: '五个入口不应复用同一个图形');
      // 顶层导航图形必须来自共用图标系列（PaperGlyph），
      // 不允许页面或导航各自另取一套图标。
      expect(glyphs, <PaperGlyph>[
        PaperGlyph.home,
        PaperGlyph.calendar,
        PaperGlyph.journal,
        PaperGlyph.ai,
        PaperGlyph.person,
      ]);
    });
  });

  group('无导航不可达的顶层页面', () {
    test('栏根清单包含五个栏，每栏都有且只有一个栏根', () {
      final roots = <FieldBranch, String>{
        FieldBranch.home: FieldRoutes.home,
        FieldBranch.calendar: FieldRoutes.calendar,
        FieldBranch.journal: FieldRoutes.journal,
        FieldBranch.ai: FieldRoutes.ai,
        FieldBranch.profile: FieldRoutes.profile,
      };
      expect(roots.values.toSet().length, 5);
      for (final entry in roots.entries) {
        expect(FieldRoutes.shellRoots, contains(entry.value));
        expect(
          FieldRoutes.branchOf(entry.value),
          entry.key,
          reason: '${entry.value} 应归属 ${entry.key}',
        );
      }
    });

    test('个人十大任务属于视图栏，不是独立的顶层入口', () {
      expect(FieldRoutes.branchOf(FieldRoutes.journal), FieldBranch.journal);
      expect(
        FieldRoutes.branchOf(FieldRoutes.calendarPersonalTopTasks),
        FieldBranch.calendar,
      );
      expect(
        FieldRoutes.branchOf(FieldRoutes.legacyJournalPersonalTopTasks),
        FieldBranch.calendar,
        reason: '旧日志深链重定向后应选中视图栏',
      );
      expect(FieldRoutes.topLevel.length, 5);
    });

    test('日志子路由归日志栏，不新增顶部入口', () {
      expect(
        FieldRoutes.branchOf(FieldRoutes.journalHistory),
        FieldBranch.journal,
      );
      expect(
        FieldRoutes.branchOf(FieldRoutes.journalDetailPath('42')),
        FieldBranch.journal,
      );
    });

    test('任务详情不属于任何栏，避免变成第六个入口', () {
      expect(FieldRoutes.branchOf(FieldRoutes.taskDetailPath('42')), isNull);
      expect(FieldRoutes.topLevel, isNot(contains(FieldRoutes.taskDetail)));
    });

    test('路径边界按 / 切分，/journal 不吞掉同前缀的其它路径', () {
      expect(FieldRoutes.branchOf('/journalX'), isNull);
      expect(FieldRoutes.branchOf('/calendar-weird'), isNull);
    });

    test('任务详情路径由 id 拼出，可回溯', () {
      expect(FieldRoutes.taskDetailPath('abc'), '/task/abc');
      expect(FieldRoutes.journalDetailPath('j-1'), '/journal/history/j-1');
    });
  });

  group('外壳装配', () {
    testWidgets('五个入口在界面上都可点，且各自呈现自己的栏', (tester) async {
      final harness = FieldNavigationHarness();
      addTearDown(harness.dispose);
      await harness.pump(tester);

      for (final entry in <String, String>{
        '主页': FieldRoutes.home,
        '视图': FieldRoutes.calendar,
        '日志': FieldRoutes.journal,
        'AI 分析': FieldRoutes.ai,
        '我的': FieldRoutes.profile,
      }.entries) {
        await harness.tapTab(tester, entry.key);
        expect(
          harness.shellState.activeBranch,
          FieldRoutes.branchOf(entry.value),
          reason: '点「${entry.key}」后应停在该栏',
        );
        expect(harness.visiblePage(), entry.value);
        expect(harness.visiblePageCount(), 1);
      }
    });

    testWidgets('遍历全部顶层页面，每个都能由某个入口到达', (tester) async {
      final harness = FieldNavigationHarness();
      addTearDown(harness.dispose);
      await harness.pump(tester);

      final reached = <FieldBranch>{};
      for (final label in <String>['主页', '视图', '日志', 'AI 分析', '我的']) {
        await harness.tapTab(tester, label);
        reached.add(harness.shellState.activeBranch);
      }
      expect(reached, FieldBranch.values.toSet());

      // 每个栏根都能直接深链到达，不依赖「先点一次导航」。
      for (final root in FieldRoutes.topLevel) {
        await harness.go(tester, root);
        expect(harness.shellState.activeBranch, FieldRoutes.branchOf(root));
      }
    });

    testWidgets('底部导航不因日志子路由新增入口', (tester) async {
      final harness = FieldNavigationHarness();
      addTearDown(harness.dispose);
      await harness.pump(tester);
      await harness.go(tester, FieldRoutes.journalHistory);

      expect(harness.shellState.widget.tabs.length, 5);
      expect(harness.shellState.activeBranch, FieldBranch.journal);
    });

    testWidgets('导航外观取自共用主题：纸面底、柔和黄指示底、28 图标', (tester) async {
      final harness = FieldNavigationHarness();
      addTearDown(harness.dispose);
      await harness.pump(tester);

      final context = tester.element(find.byType(NavigationBar));
      final AppColors colors = AppTheme.colors(context);
      final NavigationBarThemeData bar = Theme.of(context).navigationBarTheme;

      expect(bar.backgroundColor, colors.paper);
      expect(bar.indicatorColor, colors.butter);
      expect(
        bar.iconTheme?.resolve(<WidgetState>{WidgetState.selected})?.size,
        AppIconSize.navigation,
      );
      expect(
        bar.iconTheme?.resolve(<WidgetState>{})?.size,
        AppIconSize.navigation,
        reason: '未选中项也用同一档图标尺寸',
      );
      expect(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.byType(PaperIcon),
        ),
        findsAtLeastNWidgets(5),
        reason: '五个入口用同一系列手绘轮廓图标，而不是 Material 图标',
      );
    });
  });
}
