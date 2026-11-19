import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/home/home_expanded_page.dart';
import 'package:pandora_actions/field/features/home/home_models.dart';
import 'package:pandora_actions/field/features/home/home_repository.dart';
import 'package:pandora_actions/field/features/home/home_tiles.dart';
import 'package:pandora_actions/field/pages/field_task_detail_page.dart';

import 'home_test_support.dart';

void main() {
  testWidgets('首页compact任务预览条点击先进入展开页而非详情', (WidgetTester tester) async {
    await pumpHome(tester, viewport: const Size(800, 1200));

    final Finder compactBar = find.byWidgetPredicate(
      (Widget widget) => widget is HomeTaskTile && widget.compactPreview,
    );
    expect(compactBar, findsOneWidget);
    await tester.tapAt(tester.getCenter(compactBar));
    await tester.pump();
    await tester.pumpAndSettle();

    expect(find.byType(HomeExpandedPage), findsOneWidget);
    expect(find.byType(FieldTaskDetailPage), findsNothing);
    expect(find.text('任务看板'), findsOneWidget);
  });

  testWidgets('公司目标摘要展开到板块页并返回', (WidgetTester tester) async {
    await pumpHome(tester, viewport: const Size(800, 1200));

    await tester.tap(find.text('事件纪'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    expect(find.byType(HomeExpandedPage), findsOneWidget);
    expect(find.text('目标 g1'), findsWidgets);

    await tester.tap(find.byTooltip('返回上一页'));
    await tester.pumpAndSettle();
    expect(find.byType(HomeExpandedPage), findsNothing);
  });

  testWidgets('公司重要事项超过首屏容量时摘要显示溢出提示，展开可滚动', (WidgetTester tester) async {
    final TestHomeRepository repo = TestHomeRepository()
      ..companyTasks = <HomeTaskSummary>[
        for (var i = 1; i <= 12; i++)
          testTask('t$i', dueAt: DateTime(2030, 1, 1)),
      ];
    await pumpHome(tester, repository: repo, viewport: const Size(800, 1200));

    expect(find.byKey(const Key('home-overflow-label')), findsOneWidget);
    await tester.tap(find.text('任务看板'));
    await tester.pump();
    await tester.pumpAndSettle();
    expect(find.byType(HomeExpandedPage), findsOneWidget);

    expect(find.text('任务 t10'), findsOneWidget);
    expect(find.text('任务 t12'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('窄屏大字长文本展开页可读且不溢出', (WidgetTester tester) async {
    final String longText = '公司目标与事项的完整长文本，用于检查换行与省略。' * 6;
    final TestHomeRepository repo = TestHomeRepository()
      ..goals = <HomeGoalSummary>[HomeGoalSummary(id: 'g-long', text: longText)]
      ..companyTasks = <HomeTaskSummary>[
        HomeTaskSummary(
          id: 't-long',
          title: longText,
          status: TaskStatus.ongoing,
          dueAt: DateTime(2030, 1, 1),
        ),
      ];
    await pumpHome(
      tester,
      repository: repo,
      viewport: const Size(800, 1200),
      textScale: 1.3,
    );
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('事件纪'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    expect(find.byType(HomeExpandedPage), findsOneWidget);
    expect(find.text(longText), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('两区标题始终固定，不因数据量或状态改变', (WidgetTester tester) async {
    await pumpHome(
      tester,
      repository: failedHomeRepository(),
      viewport: const Size(800, 1200),
    );
    expect(find.text(HomeSectionId.companyGoals.title), findsOneWidget);
    expect(find.text(HomeSectionId.companyTasks.title), findsOneWidget);
  });

  testWidgets('公司任务展开列表留白与任务信息分层', (WidgetTester tester) async {
    final SemanticsHandle semantics = tester.ensureSemantics();
    final DateTime dueAt = DateTime(2030, 10, 24);
    final TestHomeRepository repo = TestHomeRepository()
      ..companyTasks = <HomeTaskSummary>[
        HomeTaskSummary(
          id: 't1',
          title: '任务一',
          status: TaskStatus.ongoing,
          dueAt: dueAt,
        ),
        HomeTaskSummary(
          id: 't2',
          title: '任务二',
          status: TaskStatus.ongoing,
          dueAt: dueAt,
        ),
      ];
    await pumpHome(tester, repository: repo, viewport: const Size(800, 1200));

    await tester.tap(find.text('任务看板'));
    await tester.pump();
    await tester.pumpAndSettle();
    final Finder page = find.byType(HomeExpandedPage);
    expect(page, findsOneWidget);

    final Finder listFinder = find
        .descendant(of: page, matching: find.byType(ListView))
        .first;
    final ListView list = tester.widget<ListView>(listFinder);
    expect(list.padding, const EdgeInsets.all(16));

    final Finder tiles = find.descendant(
      of: page,
      matching: find.byType(HomeTaskTile),
    );
    expect(tiles, findsNWidgets(2));
    for (final HomeTaskTile tile in tester.widgetList<HomeTaskTile>(tiles)) {
      expect(tile.contentPadding, const EdgeInsets.all(16));
    }

    final Rect first = tester.getRect(tiles.at(0));
    final Rect second = tester.getRect(tiles.at(1));
    expect(first.left, greaterThanOrEqualTo(16));
    expect(second.top - first.bottom, closeTo(12, 1));

    final Finder firstTile = tiles.at(0);
    Finder icon(PaperGlyph glyph) => find.descendant(
      of: firstTile,
      matching: find.byWidgetPredicate(
        (Widget widget) => widget is PaperIcon && widget.glyph == glyph,
      ),
    );
    final Finder statusIcon = icon(PaperGlyph.edit);
    final Finder arrow = icon(PaperGlyph.chevronRight);
    final Finder calendar = icon(PaperGlyph.calendar);
    expect(statusIcon, findsOneWidget);
    expect(arrow, findsOneWidget);
    expect(calendar, findsOneWidget);
    expect(icon(PaperGlyph.person), findsNothing, reason: '不伪造关联人');

    final Finder title = find.descendant(
      of: firstTile,
      matching: find.text('任务一'),
    );
    final Finder statusText = find.descendant(
      of: firstTile,
      matching: find.text('进行中'),
    );
    final Finder dueText = find.descendant(
      of: firstTile,
      matching: find.text('截止 ${AppDate.day(dueAt)}'),
    );
    expect(title, findsOneWidget);
    expect(statusText, findsOneWidget);
    expect(dueText, findsOneWidget);

    final Rect statusRect = tester.getRect(statusIcon);
    final Rect titleRect = tester.getRect(title);
    final Rect arrowRect = tester.getRect(arrow);
    final Rect statusTextRect = tester.getRect(statusText);
    final Rect dueTextRect = tester.getRect(dueText);
    expect(statusRect.right, lessThanOrEqualTo(titleRect.left));
    expect(titleRect.right, lessThanOrEqualTo(arrowRect.left));
    expect(statusRect.top, lessThan(titleRect.bottom));
    expect(statusRect.bottom, greaterThan(titleRect.top));
    expect(arrowRect.top, lessThan(titleRect.bottom));
    expect(arrowRect.bottom, greaterThan(titleRect.top));
    expect(
      statusTextRect.top,
      greaterThanOrEqualTo(titleRect.bottom),
      reason: '真实状态在首行名称下方',
    );
    expect(
      dueTextRect.top,
      greaterThanOrEqualTo(titleRect.bottom),
      reason: '真实截止日期在首行名称下方',
    );

    final semanticsNode = tester.getSemantics(firstTile);
    expect(semanticsNode.label, contains('任务一'));
    expect(
      semanticsNode.label,
      contains(TaskColor.accessibleLabel(TaskStatus.ongoing)),
    );
    semantics.dispose();
  });

  testWidgets('公司目标展开按序编号并使用主题表面70%半透明底，超两行默认可展开收起', (
    WidgetTester tester,
  ) async {
    final String longText = '公司目标原文超过两行时需要折叠，展开后完整换行展示，不提供单目标编辑或详情入口。' * 4;
    final TestHomeRepository repo = TestHomeRepository()
      ..goals = <HomeGoalSummary>[
        HomeGoalSummary(id: 'g-long', text: longText),
        HomeGoalSummary(id: 'g-short', text: '短目标'),
      ];
    await pumpHome(tester, repository: repo, viewport: const Size(800, 1200));

    await tester.tap(find.text('事件纪'));
    await tester.pump();
    await tester.pumpAndSettle();
    final Finder page = find.byType(HomeExpandedPage);
    final Finder goalTile = find.descendant(
      of: page,
      matching: find.byType(NumberedGoalTile),
    );
    expect(goalTile, findsNWidgets(2));

    final Finder decorated = find.descendant(
      of: goalTile.first,
      matching: find.byType(DecoratedBox),
    );
    expect(decorated, findsOneWidget);
    final BuildContext goalContext = tester.element(goalTile.first);
    final AppColors colors = AppTheme.colors(goalContext);
    final BoxDecoration decoration =
        tester.widget<DecoratedBox>(decorated).decoration as BoxDecoration;
    expect(
      decoration.color,
      NumberedGoalTile.background(goalContext),
      reason: '事件纪条目使用当前主题内容表面的 70% 半透明底',
    );
    expect(
      decoration.color!.a,
      closeTo(.70, .001),
      reason: '底色 alpha 固定 .70，保留原色系与页面插画',
    );
    expect(decoration.color, colors.surface.withValues(alpha: .70));
    expect(decoration.border, isNotNull);
    expect(decoration.border!.top.color, colors.hairline);
    expect(
      find.descendant(of: page, matching: find.byType(TextField)),
      findsNothing,
    );

    // 序号按配置顺序给出，只用于呈现，不写回原文。
    expect(find.textContaining('1. ', findRichText: true), findsOneWidget);
    expect(find.textContaining('2. ', findRichText: true), findsOneWidget);

    // 长目标默认折叠两行，可展开为完整文字再收起。
    final Finder longTextWidget = find
        .descendant(of: goalTile.first, matching: find.byType(Text))
        .first;
    expect(tester.widget<Text>(longTextWidget).maxLines, 2);
    final Finder expand = find.text('展开全文');
    expect(expand, findsOneWidget);
    await tester.tap(expand);
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(longTextWidget).maxLines, isNull);
    expect(find.text('收起'), findsOneWidget);
    await tester.tap(find.text('收起'));
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(longTextWidget).maxLines, 2);

    // 短目标不超过两行：不出现切换控件。
    expect(
      find.descendant(of: goalTile.last, matching: find.byType(TextButton)),
      findsNothing,
    );
  });

  testWidgets('展开页只保留对应公司板块，不出现个人任务日志或新建', (WidgetTester tester) async {
    await pumpHome(tester, viewport: const Size(800, 1200));
    await tester.tap(find.text('任务看板'));
    await tester.pump();
    await tester.pumpAndSettle();

    expect(find.byType(HomeExpandedPage), findsOneWidget);
    expect(find.text('任务看板'), findsOneWidget);
    expect(find.text('事件纪'), findsNothing);
    expect(find.text('个人十大任务'), findsNothing);
    expect(find.text('今天的日志'), findsNothing);
    expect(find.byTooltip('新建任务'), findsNothing);
    expect(find.byType(TextField), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('展开页单区失败原位重试，另一区仍可读', (WidgetTester tester) async {
    final TestHomeRepository repo = readyHomeRepository()
      ..goalsError = const FieldHomeFailure(
        HomeFailureKind.unknown,
        '目标读取失败，请重试。',
      );
    await pumpHome(tester, repository: repo, viewport: const Size(800, 1200));
    expect(find.text('任务 t1'), findsOneWidget);

    await tester.tap(find.text('事件纪'));
    await tester.pump();
    await tester.pumpAndSettle();
    final Finder page = find.byType(HomeExpandedPage);
    expect(page, findsOneWidget);
    expect(find.textContaining('目标读取失败，请重试。'), findsOneWidget);
    final Finder retry = find.text('重新读取');
    expect(retry, findsOneWidget);

    repo.goalsError = null;
    repo.goals = <HomeGoalSummary>[testGoal('g1')];
    await tester.tap(retry);
    await tester.pump();
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: page, matching: find.byType(NumberedGoalTile)),
      findsOneWidget,
    );

    await tester.tap(find.byTooltip('返回上一页'));
    await tester.pumpAndSettle();
    expect(find.byType(HomeExpandedPage), findsNothing);
    expect(find.text('任务 t1'), findsOneWidget);
  });
}
