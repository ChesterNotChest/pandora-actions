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
import 'package:pandora_actions/field/features/calendar/calendar_month_view.dart';
import 'package:pandora_actions/field/features/calendar/calendar_period_transition.dart';
import 'package:pandora_actions/field/features/calendar/calendar_week_view.dart';

import 'calendar_test_support.dart';

/// 月/周/日横向翻页动效回归。
///
/// 断言真实控件在动画**中间帧**中的位置，而不是只看最终日期：
/// 旧页与目标页同时存在、方向与手势一致、页眉位置不动、加载/错误态也在滑入。
/// 快速连续翻页、返回层级、离开页面、系统 reduce motion 与纵向/标题手势都在这里。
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
    await tester.pump(const Duration(milliseconds: 400));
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

  /// 月视图按纵向手势翻月；周与日视图仍用 [swipeOnce] 的横向拖动。
  Future<void> swipeMonth(
    WidgetTester tester,
    double dy, {
    Duration elapsed = const Duration(milliseconds: 100),
  }) async {
    await tester.drag(find.byKey(swipeKey), Offset(0, dy));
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

  /// 页面相对正文视口顶部的纵向位置：落位时为 0，不把页眉高度算进断言。
  double pageTop(WidgetTester tester, Finder page) =>
      tester.getRect(page).top - tester.getRect(find.byKey(swipeKey)).top;

  Finder monthPage(DateTime month) =>
      find.byKey(CalendarPeriodKeys.page(CalendarLevel.month, month));
  Finder weekPage(DateTime weekStart) =>
      find.byKey(CalendarPeriodKeys.page(CalendarLevel.week, weekStart));
  Finder dayPage(DateTime day) =>
      find.byKey(CalendarPeriodKeys.page(CalendarLevel.day, day));

  testWidgets('月视图上滑：中间帧旧页向上、下月自下方滑入，页眉固定不动', (WidgetTester tester) async {
    await pumpCalendarPage(tester, repository: FakeCalendarRepository());
    final Rect headerBefore = tester.getRect(find.byType(PageHeader));
    expect(monthPage(september), findsOneWidget);
    expect(monthPage(october), findsNothing);

    await swipeMonth(tester, -170);

    expect(monthPage(september), findsOneWidget);
    expect(monthPage(october), findsOneWidget);
    final double oldTop = pageTop(tester, monthPage(september));
    final double newTop = pageTop(tester, monthPage(october));
    final double height = tester.getSize(find.byKey(swipeKey)).height;
    expect(oldTop, lessThan(0), reason: '旧月应向上滑出');
    expect(
      oldTop + tester.getSize(monthPage(september)).height,
      greaterThan(0),
      reason: '中间帧不应已经瞬切',
    );
    expect(newTop, greaterThan(0), reason: '新月应从下方进入');
    expect(newTop, lessThan(height), reason: '新月应已经在视口内');
    expect(find.byType(CalendarMonthView), findsNWidgets(2));
    expect(tester.getRect(find.byType(PageHeader)), headerBefore);
    // 新月份文字在真实页眉内出现，但页眉容器不随正文纵向位移。
    expect(find.text(AppDate.month(october)), findsOneWidget);
    expect(find.text(AppDate.month(september)), findsOneWidget);

    // 页眉旧值先退场（140ms），正文此时仍在滑行；不能出现旧页落位后
    // header 还停留在旧月份，或旧/新日期长期半透明叠在一起。
    await tester.pump(const Duration(milliseconds: 60));
    expect(find.text(AppDate.month(september)), findsNothing);
    expect(find.text(AppDate.month(october)), findsOneWidget);
    expect(monthPage(september), findsOneWidget);
    expect(monthPage(october), findsOneWidget);
    expect(tester.getRect(find.byType(PageHeader)), headerBefore);

    await tester.pump(const Duration(milliseconds: 400));
    expect(monthPage(september), findsNothing);
    expect(monthPage(october), findsOneWidget);
    expect(find.byType(CalendarMonthView), findsOneWidget);
    expect(pageTop(tester, monthPage(october)), moreOrLessEquals(0));
    expect(find.text(AppDate.month(october)), findsOneWidget);
    expect(tester.getRect(find.byType(PageHeader)), headerBefore);
    expect(tester.takeException(), isNull);
    await disposeCalendarPage(tester);
  });

  testWidgets('月视图下滑：中间帧旧页向下、上月从上方进入', (WidgetTester tester) async {
    await pumpCalendarPage(tester, repository: FakeCalendarRepository());
    final Rect headerBefore = tester.getRect(find.byType(PageHeader));

    await swipeMonth(tester, 170);

    final double oldTop = pageTop(tester, monthPage(september));
    final double previousTop = pageTop(tester, monthPage(august));
    final double height = tester.getSize(find.byKey(swipeKey)).height;
    expect(oldTop, greaterThan(0), reason: '旧月应向下滑出');
    expect(
      previousTop + tester.getSize(monthPage(august)).height,
      lessThan(height),
    );
    expect(previousTop, lessThan(0), reason: '上月应从上方进入');
    expect(find.byType(CalendarMonthView), findsNWidgets(2));
    expect(tester.getRect(find.byType(PageHeader)), headerBefore);

    await tester.pump(const Duration(milliseconds: 400));
    expect(monthPage(august), findsOneWidget);
    expect(monthPage(september), findsNothing);
    expect(find.text(AppDate.month(august)), findsOneWidget);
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
    // 目标日没有任务：空状态本身也在新页落位后出现，而不是旧日任务残留。
    expect(find.text('这一天没有任务'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await disposeCalendarPage(tester);
  });

  testWidgets('快速连续上滑三次仍逐次前进，落位后不残留中间页', (WidgetTester tester) async {
    final FakeCalendarRepository repository = FakeCalendarRepository();
    await pumpCalendarPage(tester, repository: repository);

    for (int index = 0; index < 3; index++) {
      await tester.drag(find.byKey(swipeKey), const Offset(0, -170));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
    }
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.text(AppDate.month(DateTime(2026, 12))), findsOneWidget);
    expect(monthPage(DateTime(2026, 12)), findsOneWidget);
    expect(monthPage(september), findsNothing);
    expect(monthPage(october), findsNothing);
    expect(monthPage(DateTime(2026, 11)), findsNothing);
    expect(find.byType(CalendarMonthView), findsOneWidget);

    final CalendarMonthGrid expected = CalendarDateMath.monthGrid(
      DateTime(2026, 12),
    );
    expect(repository.lastQuery.start, expected.start);
    expect(repository.lastQuery.end, expected.end);
    expect(tester.takeException(), isNull);
    await disposeCalendarPage(tester);
  });

  testWidgets('快速前进后立即后退，落位回当前月且无重复页', (WidgetTester tester) async {
    await pumpCalendarPage(tester, repository: FakeCalendarRepository());

    await tester.drag(find.byKey(swipeKey), const Offset(0, -170));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.drag(find.byKey(swipeKey), const Offset(0, 170));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(monthPage(september), findsOneWidget);
    expect(monthPage(october), findsNothing);
    expect(find.byType(CalendarMonthView), findsOneWidget);
    expect(find.text(AppDate.month(september)), findsOneWidget);
    expect(tester.takeException(), isNull);
    await disposeCalendarPage(tester);
  });

  testWidgets('翻页中途返回上一层级，不残留半程日/周页', (WidgetTester tester) async {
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

  testWidgets('翻页中途卸载页面：动画随控制器一起结束，无异常', (WidgetTester tester) async {
    await pumpCalendarPage(tester, repository: FakeCalendarRepository());
    await swipeMonth(tester, -170);
    expect(find.byType(CalendarMonthView), findsNWidgets(2));

    await disposeCalendarPage(tester);
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);
  });

  testWidgets('系统 reduce motion：不产生滑行中间帧，直接落到目标日期', (
    WidgetTester tester,
  ) async {
    await pumpCalendarPage(
      tester,
      repository: FakeCalendarRepository(),
      disableAnimations: true,
    );

    await tester.drag(find.byKey(swipeKey), const Offset(0, -170));
    await tester.pump();

    expect(monthPage(october), findsOneWidget);
    expect(monthPage(september), findsNothing);
    expect(find.byType(CalendarMonthView), findsOneWidget);
    expect(pageTop(tester, monthPage(october)), moreOrLessEquals(0));
    expect(find.text(AppDate.month(october)), findsOneWidget);
    expect(find.text(AppDate.month(september)), findsNothing);

    // 再推进时间也不会额外出现旧页或半程页。
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(CalendarMonthView), findsOneWidget);
    expect(tester.takeException(), isNull);
    await disposeCalendarPage(tester);
  });

  testWidgets('横向左右滑动不再翻月；页眉与日期上下文保持不变', (WidgetTester tester) async {
    await pumpCalendarPage(tester, repository: FakeCalendarRepository());
    final Rect headerBefore = tester.getRect(find.byType(PageHeader));

    await tester.drag(find.byKey(swipeKey), const Offset(-220, 0));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.drag(find.byKey(swipeKey), const Offset(220, 0));
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text(AppDate.month(september)), findsOneWidget);
    expect(monthPage(october), findsNothing);
    expect(monthPage(august), findsNothing);
    expect(find.byType(CalendarMonthView), findsOneWidget);
    expect(tester.getRect(find.byType(PageHeader)), headerBefore);
    expect(tester.takeException(), isNull);
    await disposeCalendarPage(tester);
  });

  testWidgets('periodSwipe_taskTextReachesThreshold_flips', (
    WidgetTester tester,
  ) async {
    final DateTime day = DateTime(2026, 9, 15);
    const String longTitle = '这是一条非常长的任务名称，用于验证任务条自身横向阅读不会被页面翻页抢走';
    await pumpCalendarPage(
      tester,
      repository: FakeCalendarRepository(<CalendarTask>[
        calendarTask('long-title', longTitle, day),
      ]),
    );
    await tester.pump();

    final Finder bar = find.byKey(CalendarKeys.monthTaskBar('long-title', day));
    expect(bar, findsOneWidget);
    await tester.drag(bar, const Offset(0, -90));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();

    // 从任务名称起手达到阈值：由页面按当前粒度翻页，文字保持静止。
    expect(find.text(AppDate.month(october)), findsOneWidget);
    expect(monthPage(october), findsOneWidget);
    expect(monthPage(september), findsNothing);
    expect(find.byType(CalendarMonthView), findsOneWidget);
    expect(find.byType(OverflowText), findsNothing, reason: '日历文字不得自动滚动');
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

  testWidgets('新月份读取中也能看到页面滑入，数据到达后就地更新', (WidgetTester tester) async {
    final FakeCalendarRepository repository = FakeCalendarRepository(
      <CalendarTask>[calendarTask('oct-task', '十月任务', DateTime(2026, 10, 10))],
    );
    await pumpCalendarPage(tester, repository: repository);
    await tester.pump();

    repository.gate = Completer<void>();
    await swipeMonth(tester, -170);

    expect(monthPage(october), findsOneWidget);
    expect(pageTop(tester, monthPage(october)), greaterThan(0));
    expect(find.text('正在读取本月任务…'), findsOneWidget);
    expect(find.text('十月任务'), findsNothing);

    repository.gate!.complete();
    repository.gate = null;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(monthPage(october), findsOneWidget);
    expect(find.text('正在读取本月任务…'), findsNothing);
    expect(find.text('十月任务'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await disposeCalendarPage(tester);
  });

  testWidgets('新月份读取失败时错误态随页面滑入，并保留重试入口', (WidgetTester tester) async {
    final FakeCalendarRepository repository = FakeCalendarRepository();
    await pumpCalendarPage(tester, repository: repository);
    await tester.pump();

    repository.failure = StateError('boom');
    await swipeMonth(tester, -170);

    expect(monthPage(october), findsOneWidget);
    expect(pageTop(tester, monthPage(october)), greaterThan(0));
    expect(find.text('读取失败，请重试'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 400));
    expect(monthPage(october), findsOneWidget);
    expect(find.text('读取失败，请重试'), findsOneWidget);
    expect(find.text('重新读取'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await disposeCalendarPage(tester);
  });
}
