import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/ui/task_status.dart';
import 'package:pandora_actions/field/features/calendar/calendar_continuous_month_view.dart';
import 'package:pandora_actions/field/features/daily_plans/daily_plan_models.dart';
import 'package:pandora_actions/field/features/home/home_controller.dart';
import 'package:pandora_actions/field/features/home/home_expanded_page.dart';
import 'package:pandora_actions/field/features/home/home_grid.dart';
import 'package:pandora_actions/field/features/home/home_greeting_header.dart';
import 'package:pandora_actions/field/features/home/home_models.dart';
import 'package:pandora_actions/field/features/home/home_tiles.dart';
import 'package:pandora_actions/field/pages/field_home_page.dart';

import '../daily_plans/support.dart';
import 'home_test_support.dart';

class _MutableHomeClock extends FieldHomeClock {
  _MutableHomeClock(this.current);

  DateTime current;

  @override
  DateTime now() => current;
}

void main() {
  test('公司重要事项只保留进行中且截止今天/未来', () async {
    final TestHomeRepository repo = TestHomeRepository()
      ..goals = <HomeGoalSummary>[testGoal('g1')]
      ..companyTasks = <HomeTaskSummary>[
        testTask('future', dueAt: DateTime.utc(2026, 11, 8)),
        testTask(
          'closed',
          status: TaskStatus.closed,
          dueAt: DateTime.utc(2026, 11, 8),
        ),
        testTask('past', dueAt: DateTime.utc(2026, 11, 4)),
        HomeTaskSummary(id: 'no-due', title: '无截止', status: TaskStatus.ongoing),
      ];
    final FieldHomeController controller = FieldHomeController(
      repository: repo,
      clock: _MutableHomeClock(DateTime.utc(2026, 11, 5, 2)),
    );
    addTearDown(controller.dispose);
    await controller.loadAllIfNeeded();
    expect(
      controller.companyTasks.items.map((HomeTaskSummary task) => task.id),
      <String>['future'],
    );
  });

  test('跨天后重新可见强制重读公司重要事项', () async {
    final TestHomeRepository repo = TestHomeRepository()
      ..companyTasks = <HomeTaskSummary>[
        testTask('future', dueAt: DateTime.utc(2026, 11, 8)),
      ];
    final _MutableHomeClock clock = _MutableHomeClock(
      DateTime.utc(2026, 11, 5, 2),
    );
    final FieldHomeController controller = FieldHomeController(
      repository: repo,
      clock: clock,
    );
    addTearDown(controller.dispose);
    await controller.loadAllIfNeeded();
    expect(repo.companyTaskCalls, 1);
    controller.setVisible(false);
    clock.current = DateTime.utc(2026, 11, 6, 2);
    controller.setVisible(true);
    await pumpEventQueue(times: 5);
    expect(repo.companyTaskCalls, 2);
  });
  testWidgets('smoke home renders top summary and daily calendar', (
    WidgetTester tester,
  ) async {
    final repo = readyHomeRepository();
    await pumpHome(tester, repository: repo, withDownloads: true);
    expect(find.byType(HomeSummaryStrip), findsOneWidget);
    expect(find.text('事件纪'), findsOneWidget);
    expect(find.text('任务看板'), findsOneWidget);
    expect(find.text('每日事项'), findsOneWidget);
    expect(find.byKey(DailyPlansKeys.calendar), findsOneWidget);
    expect(find.text('个人十大任务'), findsNothing);
    expect(find.text('今天的日志'), findsNothing);
    expect(find.byTooltip('新建任务'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('顶部摘要 126 高且每日事项占其余高度', (WidgetTester tester) async {
    await pumpHome(tester, withDownloads: true);
    final Rect top = tester.getRect(find.byType(HomeSummaryStrip));
    final Rect daily = tester.getRect(find.byKey(DailyPlansKeys.calendar));
    expect(top.height, 126);
    expect(top.top, 84);
    expect(daily.top, 226);
    expect(daily.height, 602);
    expect(daily.top, greaterThanOrEqualTo(top.bottom));
    expect(
      find.byKey(HomeSectionCard.keyFor(HomeSectionId.companyGoals)),
      findsOneWidget,
    );
    expect(
      find.byKey(HomeSectionCard.keyFor(HomeSectionId.companyTasks)),
      findsOneWidget,
    );
  });

  for (final Brightness brightness in <Brightness>[
    Brightness.light,
    Brightness.dark,
  ]) {
    testWidgets('${brightness.name}主题滚动每日事项后铃铛固定不遮挡', (
      WidgetTester tester,
    ) async {
      await pumpHome(tester, brightness: brightness, withDownloads: true);
      final Finder bell = find.byKey(FieldHomePage.notificationBellKey);
      expect(bell, findsOneWidget);
      final Rect before = tester.getRect(bell);
      final Rect summary = tester.getRect(find.byType(HomeSummaryStrip));
      final Rect taskPreview = tester.getRect(find.byType(HomeTaskTile));
      expect(before.overlaps(taskPreview), isFalse);
      final Rect header = tester.getRect(find.byType(HomeGreetingHeader));
      expect(header.contains(before.center), isTrue);
      expect(before.bottom, lessThanOrEqualTo(summary.top));
      expect(before.width, greaterThanOrEqualTo(48));
      expect(before.height, greaterThanOrEqualTo(48));

      await tester.drag(
        find.byType(CalendarContinuousMonthView),
        const Offset(0, -420),
      );
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump(const Duration(milliseconds: 250));
      final Rect after = tester.getRect(bell);
      expect(after, before);
      expect(
        tester.getRect(find.byKey(DailyPlansKeys.calendar)).overlaps(after),
        isFalse,
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('显式每日事项仓库和会话参数变化会同步替换控制器', (WidgetTester tester) async {
    final FakeDailyPlansRepository a = FakeDailyPlansRepository(
      plans: <DailyPlan>[
        testPlan(1, DateTime.utc(2026, 11, 5, 9), content: 'A事项'),
      ],
    );
    final FakeDailyPlansRepository b = FakeDailyPlansRepository(
      plans: <DailyPlan>[
        testPlan(2, DateTime.utc(2026, 11, 5, 10), content: 'B事项'),
      ],
    );
    await pumpHome(tester, dailyRepository: a, withDownloads: true);
    expect(find.text('A事项'), findsOneWidget);
    expect(find.text('B事项'), findsNothing);
    await pumpHome(
      tester,
      dailyRepository: b,
      sessionKey: 'user-b',
      withDownloads: true,
    );
    expect(find.text('A事项'), findsNothing);
    expect(find.text('B事项'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('首页点击每日事项打开编辑而不是公司任务详情', (WidgetTester tester) async {
    await pumpHome(tester, withDownloads: true);
    await tester.tap(find.byKey(DailyPlansKeys.bar(1)));
    await tester.pumpAndSettle();
    expect(find.byKey(DailyPlansKeys.editor), findsOneWidget);
    expect(find.byType(HomeExpandedPage), findsNothing);
    expect(find.text('上午整理计划'), findsWidgets);
    expect(find.text('任务看板'), findsOneWidget);
  });

  testWidgets('首页点击每日事项加号打开新建', (WidgetTester tester) async {
    await pumpHome(tester, withDownloads: true);
    await tester.tap(find.byKey(DailyPlansKeys.addButton));
    await tester.pumpAndSettle();
    expect(find.byKey(DailyPlansKeys.editor), findsOneWidget);
    expect(find.byKey(DailyPlansKeys.editorContent), findsOneWidget);
    expect(find.byType(HomeExpandedPage), findsNothing);
  });

  testWidgets('长公司任务展开列表保留完整原文', (WidgetTester tester) async {
    final String longText = '公司重要事项的完整长文本，用于检查展开页可读性与换行。' * 6;
    final TestHomeRepository repo = TestHomeRepository()
      ..companyTasks = <HomeTaskSummary>[
        HomeTaskSummary(
          id: 't-long',
          title: longText,
          status: TaskStatus.ongoing,
          dueAt: DateTime.utc(2030, 1, 1),
        ),
      ];
    await pumpHome(
      tester,
      repository: repo,
      viewport: const Size(800, 1200),
      textScale: 1.3,
    );
    await tester.tap(
      find.byKey(HomeSectionCard.keyFor(HomeSectionId.companyTasks)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.byType(HomeExpandedPage), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(HomeExpandedPage),
        matching: find.text(longText),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('顶部公司摘要先进入展开列表而不是直接详情', (WidgetTester tester) async {
    await pumpHome(tester, withDownloads: true);
    await tester.tap(
      find.byKey(HomeSectionCard.keyFor(HomeSectionId.companyTasks)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.byType(HomeExpandedPage), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(HomeExpandedPage),
        matching: find.text('任务看板'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byType(HomeExpandedPage),
        matching: find.text('任务 t1'),
      ),
      findsOneWidget,
    );
    await tester.tap(find.byTooltip('返回上一页'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.byType(HomeSummaryStrip), findsOneWidget);
  });
}
