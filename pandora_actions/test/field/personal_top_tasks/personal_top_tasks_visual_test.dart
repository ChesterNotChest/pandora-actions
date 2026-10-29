import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/personal_top_tasks/personal_top_tasks_models.dart';

import 'page_test_harness.dart';
import 'personal_top_tasks_visual_support.dart';

/// 真实 Widget 截图证据（不是 golden 比对）：
/// `.cache/ui-audit/implementation-v3/personal-top/`。
///
/// 覆盖：390×844 浅色编辑态、滚到十条长标题末尾的虚线添加入口、
/// 页眉切换 tooltip、360×800 深色 1.3 倍字号。布局断言仍由行为测试守住。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadPersonalTopVisualFonts);

  testWidgets('390×844 浅色：页眉切换、任务行与末尾虚线添加', (tester) async {
    final GlobalKey captureKey = await pumpPersonalTopVisual(
      tester,
      config: const PersonalTopVisualConfig(
        size: Size(390, 844),
        dark: false,
        textScale: 1.0,
      ),
    );
    await enterEditMode(tester);

    expect(find.byType(PageHeader), findsOneWidget);
    expect(find.byTooltip('切换到日志'), findsOneWidget);
    expect(find.text('已选 10/10'), findsOneWidget);
    expect(
      find.byKey(const Key('personal-top-tasks-add')),
      findsNothing,
      reason: '十条长标题首屏还不应直接露出末尾添加入口',
    );

    await capturePersonalTopPng(
      tester,
      captureKey,
      'personal_top_390x844_light_edit.png',
    );

    final Finder add = find.byKey(const Key('personal-top-tasks-add'));
    final ScrollController controller = tester
        .widget<ReorderableListView>(
          find.byKey(const Key('personal-top-tasks-list')),
        )
        .scrollController!;
    for (int i = 0; i < 10 && add.evaluate().isEmpty; i++) {
      controller.jumpTo(controller.position.maxScrollExtent);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.ensureVisible(add);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 32));

    expect(add.hitTestable(), findsOneWidget);
    expect(find.byKey(const Key('personal-top-tasks-save')), findsOneWidget);
    await capturePersonalTopPng(
      tester,
      captureKey,
      'personal_top_390x844_light_scrolled_end_add.png',
    );

    // 页眉动作的说明通过长按可发现；截图展示其真实文案。
    await tester.longPress(find.byTooltip('切换到日志'));
    await tester.pump(const Duration(milliseconds: 300));
    final Finder tooltipWidget = find.byWidgetPredicate(
      (Widget widget) => widget is Tooltip && widget.message == '切换到日志',
    );
    final TooltipState tooltip = tester.state<TooltipState>(tooltipWidget);
    expect(tooltip.mounted, isTrue);
    expect(find.text('切换到日志'), findsWidgets);
    await capturePersonalTopPng(
      tester,
      captureKey,
      'personal_top_390x844_light_header_switch_tooltip.png',
    );
  });

  testWidgets('候选任务行整行标签底色 png', (tester) async {
    final GlobalKey captureKey = await pumpPersonalTopVisual(
      tester,
      config: const PersonalTopVisualConfig(
        size: Size(390, 844),
        dark: false,
        textScale: 1.0,
      ),
    );
    await enterEditMode(tester);
    await openPicker(tester);

    final PaperCard candidate = tester.widget<PaperCard>(
      find.byKey(
        const Key('personal-top-tasks-candidate-item-visual-t1'),
      ),
    );
    expect(candidate.color, AppColors.light.tagTint('#7299C4'));
    await capturePersonalTopPng(
      tester,
      captureKey,
      'personal_top_candidates_390x844_light.png',
    );
  });

  testWidgets('360×800 深色、1.3 倍字号：标题主行与状态次级行', (tester) async {
    final GlobalKey captureKey = await pumpPersonalTopVisual(
      tester,
      config: const PersonalTopVisualConfig(
        size: Size(360, 800),
        dark: true,
        textScale: 1.3,
      ),
    );
    await enterEditMode(tester);

    expect(find.byType(PageHeader), findsOneWidget);
    expect(find.byTooltip('切换到日志'), findsOneWidget);
    final Rect title = tester.getRect(
      find.byKey(const Key('personal-top-tasks-title-visual-t1')),
    );
    final Rect status = tester.getRect(
      find.byKey(const Key('personal-top-tasks-status-visual-t1')),
    );
    final Rect row = tester.getRect(
      find.byKey(const Key('personal-top-tasks-item-visual-t1')),
    );
    expect(title.width, greaterThan(row.width * 0.55));
    expect(status.top, greaterThanOrEqualTo(title.bottom - 0.5));
    expect(tester.takeException(), isNull);

    await capturePersonalTopPng(
      tester,
      captureKey,
      'personal_top_360x800_text130_dark_edit.png',
    );
  });

  testWidgets('截图夹具自检：十条任务均为真实业务长名且无占位序号', (WidgetTester tester) async {
    final List<PersonalTopTaskSummary> tasks = tenVisualTasks();
    expect(tasks, hasLength(10));
    for (final PersonalTopTaskSummary task in tasks) {
      expect(task.title, isNot(contains('任务 t')));
      expect(task.title, isNot(contains('Task0')));
      expect(task.title.length, greaterThan(12));
    }
    expect(AppTheme.light(), isA<ThemeData>());
  });
}
