import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/calendar/calendar_controller.dart';
import 'package:pandora_actions/field/features/calendar/calendar_date_math.dart';
import 'package:pandora_actions/field/features/calendar/calendar_day_view.dart';
import 'package:pandora_actions/field/features/calendar/calendar_metrics.dart';
import 'package:pandora_actions/field/features/calendar/calendar_models.dart';
import 'package:pandora_actions/field/features/calendar/calendar_period_transition.dart';
import 'package:pandora_actions/field/features/calendar/calendar_repository.dart';
import 'package:pandora_actions/field/features/calendar/calendar_week_view.dart';

import 'calendar_test_support.dart';

/// 月视图连续滚动回归 + 周/日视图横向翻页动效回归。
///
/// 月视图断言真实滚动位置、跨月页眉与无整页轨道；周/日仍断言动画中间帧。
void main() {
  const Key swipeKey = Key('calendar-period-swipe');
  final DateTime today = defaultBusinessToday; // 2026-09-15 周二
  final DateTime september = DateTime(2026, 9);
  final DateTime october = DateTime(2026, 10);
  final DateTime august = DateTime(2026, 8);
  final DateTime todayWeekStart = CalendarDateMath.startOfWeek(today);
  final DateTime nextWeekStart = CalendarDateMath.addDays(todayWeekStart, 7);

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump();
  }

  Future<void> swipeOnce(
    WidgetTester tester,
    double dx, {
    Duration elapsed = const Duration(milliseconds: 100),
  }) async {
    await tester.drag(find.byKey(swipeKey), Offset(dx, 0));
    await tester.pump();
    if (elapsed > Duration.zero) await tester.pump(elapsed);
  }

  Future<void> openWeek(WidgetTester tester, DateTime day) async {
    await tester.tap(find.byKey(CalendarKeys.dayCell(day)));
    await settle(tester);
    expect(find.byType(CalendarWeekView), findsOneWidget);
  }

  Future<void> openDay(WidgetTester tester, DateTime day) async {
    await openWeek(tester, day);
    await tester.tap(find.byKey(CalendarKeys.weekDayHeader(day)));
    await settle(tester);
    expect(find.byType(CalendarDayView), findsOneWidget);
  }

  Finder weekPage(DateTime weekStart) =>
      find.byKey(CalendarPeriodKeys.page(CalendarLevel.week, weekStart));
  Finder dayPage(DateTime day) =>
      find.byKey(CalendarPeriodKeys.page(CalendarLevel.day, day));

  testWidgets('月视图向上连续滚动跨月：正文移动、页眉固定、无整页轨道', (WidgetTester tester) async {
    await pumpCalendarPage(tester, repository: FakeCalendarRepository());
    final Rect headerBefore = tester.getRect(find.byType(PageHeader));
    expect(find.text(AppDate.month(september)), findsOneWidget);

    await tester.drag(find.byKey(swipeKey), const Offset(0, -1400));
    await settle(tester);

    expect(find.text(AppDate.month(october)), findsOneWidget);
    expect(
      find.byKey(CalendarKeys.dayCell(DateTime.utc(2026, 10, 15))),
      findsOneWidget,
    );
    expect(
      find.byKey(CalendarPeriodKeys.page(CalendarLevel.month, october)),
      findsNothing,
      reason: '月视图不得再建立整页翻月轨道',
    );
    expect(tester.getRect(find.byType(PageHeader)), headerBefore);
    expect(tester.takeException(), isNull);
    await disposeCalendarPage(tester);
  });

  testWidgets('月视图向下连续滚动回到上个月', (WidgetTester tester) async {
    await pumpCalendarPage(tester, repository: FakeCalendarRepository());
    await tester.drag(find.byKey(swipeKey), const Offset(0, 1200));
    await settle(tester);

    expect(find.text(AppDate.month(august)), findsOneWidget);
    expect(
      find.byKey(CalendarPeriodKeys.page(CalendarLevel.month, august)),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
    await disposeCalendarPage(tester);
  });

  testWidgets('长距离滚动与中途反向：连续经过多个日期，不按月吸附', (WidgetTester tester) async {
    await pumpCalendarPage(
      tester,
      repository: FakeCalendarRepository(),
      size: const Size(390, 844),
    );
    await tester.drag(find.byKey(swipeKey), const Offset(0, -600));
    await settle(tester);
    expect(find.text(AppDate.month(october)), findsOneWidget);

    await tester.drag(find.byKey(swipeKey), const Offset(0, -600));
    await settle(tester);
    expect(find.text(AppDate.month(DateTime(2026, 11))), findsOneWidget);

    await tester.drag(find.byKey(swipeKey), const Offset(0, 300));
    await settle(tester);
    expect(find.text(AppDate.month(october)), findsOneWidget);
    expect(tester.takeException(), isNull);
    await disposeCalendarPage(tester);
  });

  testWidgets('系统 reduce motion：月历仍可自由滚动，箭头直接落位', (WidgetTester tester) async {
    await pumpCalendarPage(
      tester,
      repository: FakeCalendarRepository(),
      disableAnimations: true,
    );
    final Finder scrollable = find.descendant(
      of: find.byKey(CalendarKeys.monthGrid),
      matching: find.byType(Scrollable),
    );
    final ScrollableState state = tester.state<ScrollableState>(scrollable);
    expect(state.position.pixels, 0);

    await tester.tap(find.byKey(CalendarKeys.nextMonth));
    await tester.pump();
    expect(find.text(AppDate.month(october)), findsOneWidget);
    expect(state.position.pixels, greaterThan(0));

    final double before = state.position.pixels;
    await tester.drag(find.byKey(swipeKey), const Offset(0, -120));
    await tester.pump();
    expect(state.position.pixels, greaterThan(before));
    expect(
      find.byKey(CalendarPeriodKeys.page(CalendarLevel.month, october)),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
    await disposeCalendarPage(tester);
  });

  testWidgets('月视图横向左右滑动不改变月份，也不移动正文', (WidgetTester tester) async {
    await pumpCalendarPage(tester, repository: FakeCalendarRepository());
    final Rect headerBefore = tester.getRect(find.byType(PageHeader));
    final Rect cellBefore = tester.getRect(
      find.byKey(CalendarKeys.dayCell(DateTime.utc(2026, 9, 15))),
    );

    await tester.drag(find.byKey(swipeKey), const Offset(-220, 0));
    await settle(tester);
    await tester.drag(find.byKey(swipeKey), const Offset(220, 0));
    await settle(tester);

    expect(find.text(AppDate.month(september)), findsOneWidget);
    expect(find.text(AppDate.month(october)), findsNothing);
    expect(tester.getRect(find.byType(PageHeader)), headerBefore);
    expect(
      tester.getRect(
        find.byKey(CalendarKeys.dayCell(DateTime.utc(2026, 9, 15))),
      ),
      cellBefore,
    );
    expect(tester.takeException(), isNull);
    await disposeCalendarPage(tester);
  });

  testWidgets('任务条上纵向拖动由连续月历消费，不打开任务详情', (WidgetTester tester) async {
    final RecordingPageActions recorder = RecordingPageActions();
    final DateTime day = DateTime.utc(2026, 9, 15);
    await pumpCalendarPage(
      tester,
      repository: FakeCalendarRepository(<CalendarTask>[
        calendarTask('long-title', '这是一条用于手势验证的长任务名称', day),
      ]),
      recorder: recorder,
      size: const Size(390, 844),
    );
    final Finder bar = find.byKey(CalendarKeys.monthTaskBar('long-title', day));
    expect(bar, findsOneWidget);

    await tester.drag(bar, const Offset(0, -800));
    await settle(tester);

    expect(find.text(AppDate.month(october)), findsOneWidget);
    expect(recorder.openedTaskIds, isEmpty);
    expect(find.byType(OverflowText), findsNothing, reason: '日历文字不得自动滚动');
    expect(tester.takeException(), isNull);
    await disposeCalendarPage(tester);
  });

  testWidgets('跨入尚未加载的月份：连续滚动不被拦截，加载态真实可见', (WidgetTester tester) async {
    final FakeCalendarRepository repository = FakeCalendarRepository(
      <CalendarTask>[calendarTask('oct', '十月任务', DateTime.utc(2026, 10, 10))],
    );
    final Completer<void> gate = Completer<void>();
    repository.gate = gate;
    await pumpCalendarPage(
      tester,
      repository: repository,
      size: const Size(390, 844),
    );
    expect(find.text('正在读取本月任务…'), findsOneWidget);

    await tester.drag(find.byKey(swipeKey), const Offset(0, -700));
    await settle(tester);

    expect(find.text(AppDate.month(october)), findsOneWidget);
    expect(find.text('正在读取本月任务…'), findsOneWidget);
    expect(find.text('十月任务'), findsNothing);

    repository.gate = null;
    gate.complete();
    await settle(tester);

    expect(find.text('正在读取本月任务…'), findsNothing);
    expect(find.text('十月任务'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await disposeCalendarPage(tester);
  });

  testWidgets('跨入读取失败的月份：失败态可见且重试后恢复', (WidgetTester tester) async {
    final FakeCalendarRepository repository = FakeCalendarRepository(
      <CalendarTask>[calendarTask('oct', '十月任务', DateTime.utc(2026, 10, 10))],
    )..failure = const CalendarUnavailable();
    await pumpCalendarPage(
      tester,
      repository: repository,
      size: const Size(390, 844),
    );

    await tester.drag(find.byKey(swipeKey), const Offset(0, -700));
    await settle(tester);

    expect(find.textContaining('任务暂时读不到'), findsOneWidget);
    expect(find.text('重新读取'), findsOneWidget);

    repository.failure = null;
    await tester.tap(find.text('重新读取'));
    await settle(tester);

    expect(find.text('十月任务'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await disposeCalendarPage(tester);
  });

  testWidgets('周视图翻页保持周视图，两个七日轴滑入滑出', (WidgetTester tester) async {
    await pumpCalendarPage(
      tester,
      repository: FakeCalendarRepository(<CalendarTask>[
        calendarTask('week-task', '周任务', today),
      ]),
    );
    await openWeek(tester, today);

    await swipeOnce(tester, -170);
    expect(find.byType(CalendarWeekView), findsNWidgets(2));
    expect(find.byType(CalendarDayView), findsNothing);
    final Rect oldRect = tester.getRect(weekPage(todayWeekStart));
    final Rect newRect = tester.getRect(weekPage(nextWeekStart));
    expect(oldRect.left, lessThan(0));
    expect(newRect.left, greaterThan(0));
    expect(find.byType(PageHeader), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(CalendarWeekView), findsOneWidget);
    expect(weekPage(nextWeekStart), findsOneWidget);
    expect(find.byType(CalendarDayView), findsNothing);
    expect(
      find.text(
        '${AppDate.dayShort(nextWeekStart)}—'
        '${AppDate.dayShort(CalendarDateMath.addDays(nextWeekStart, 6))}',
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    await disposeCalendarPage(tester);
  });

  testWidgets('日视图翻页保持日视图，空日也随页面一起滑入', (WidgetTester tester) async {
    await pumpCalendarPage(tester, repository: FakeCalendarRepository());
    await openDay(tester, today);

    await swipeOnce(tester, -170);
    expect(find.byType(CalendarDayView), findsNWidgets(2));
    expect(find.byType(CalendarWeekView), findsNothing);
    final DateTime nextDay = CalendarDateMath.addDays(today, 1);
    final Rect oldRect = tester.getRect(dayPage(today));
    final Rect newRect = tester.getRect(dayPage(nextDay));
    expect(oldRect.left, lessThan(0));
    expect(newRect.left, greaterThan(0));

    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(CalendarDayView), findsOneWidget);
    expect(dayPage(nextDay), findsOneWidget);
    expect(find.byType(CalendarWeekView), findsNothing);
    expect(find.text(AppDate.day(nextDay)), findsOneWidget);
    expect(find.text('这一天没有任务'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await disposeCalendarPage(tester);
  });

  testWidgets('翻页中途返回上一层级，不残留半程日页', (WidgetTester tester) async {
    await pumpCalendarPage(tester, repository: FakeCalendarRepository());
    await openDay(tester, today);

    await swipeOnce(tester, -170);
    expect(find.byType(CalendarDayView), findsNWidgets(2));
    await tester.tap(find.byTooltip('返回上一页'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(CalendarWeekView), findsOneWidget);
    expect(find.byType(CalendarDayView), findsNothing);
    expect(dayPage(CalendarDateMath.addDays(today, 1)), findsNothing);
    expect(tester.takeException(), isNull);
    await disposeCalendarPage(tester);
  });

  testWidgets('翻日读取中：新页不沿用旧日任务，迟到响应只落到新日期', (WidgetTester tester) async {
    final FakeCalendarRepository repository = FakeCalendarRepository(
      <CalendarTask>[
        calendarTask('old-day', '旧日任务', today),
        calendarTask('new-day', '新日任务', CalendarDateMath.addDays(today, 1)),
      ],
    );
    await pumpCalendarPage(tester, repository: repository);
    await openDay(tester, today);
    expect(find.text('旧日任务'), findsOneWidget);

    repository.gate = Completer<void>();
    await swipeOnce(tester, -170);

    final DateTime nextDay = CalendarDateMath.addDays(today, 1);
    expect(dayPage(today), findsOneWidget);
    expect(dayPage(nextDay), findsOneWidget);
    expect(
      find.descendant(of: dayPage(nextDay), matching: find.text('旧日任务')),
      findsNothing,
      reason: '目标日读取中不能沿用旧日任务或分页',
    );
    expect(find.text('正在读取这一天的任务'), findsOneWidget);

    repository.gate!.complete();
    repository.gate = null;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(dayPage(nextDay), findsOneWidget);
    expect(dayPage(today), findsNothing);
    expect(find.text('新日任务'), findsOneWidget);
    expect(find.text('旧日任务'), findsNothing);
    expect(find.text('正在读取这一天的任务'), findsNothing);
    expect(tester.takeException(), isNull);
    await disposeCalendarPage(tester);
  });
}
