import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/calendar/calendar_controller.dart';
import 'package:pandora_actions/field/features/calendar/calendar_metrics.dart';
import 'package:pandora_actions/field/features/calendar/calendar_models.dart';
import 'package:pandora_actions/field/features/calendar/calendar_period_transition.dart';
import 'package:pandora_actions/field/features/calendar/calendar_week_view.dart';

import 'calendar_test_support.dart';
import 'calendar_visual_fixtures_v3.dart';
import 'calendar_visual_support.dart';

/// 翻页动效的中间帧/终帧截图，写入
/// `.cache/ui-audit/followup-20261019/calendar/`。
///
/// 这不是 golden 对比测试；照片用于人工复核真实方向、页眉固定与滑入内容。
void main() {
  setUpAll(loadNotoSansScForTests);

  const String outputDir = '.cache/ui-audit/followup-20261019/calendar';
  final DateTime businessToday = visualDate(2026, 10, 18);
  final Size size = const Size(390, 844);

  Future<void> swipe(WidgetTester tester, double dx) async {
    // 从页眉正下方的空白/日期轴区域起手：避免正好按在长任务名的横向滚动条上。
    final double y = tester.getBottomLeft(find.byType(PageHeader)).dy + 4;
    await tester.dragFrom(Offset(size.width / 2, y), Offset(dx, 0));
    await tester.pump();
  }

  Future<void> captureMid(
    WidgetTester tester,
    GlobalKey shotKey,
    String fileName,
  ) async {
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);
    await captureCalendarPngTo(tester, shotKey, outputDir, fileName);
  }

  Future<void> captureEnd(
    WidgetTester tester,
    GlobalKey shotKey,
    String fileName,
  ) async {
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);
    await captureCalendarPngTo(tester, shotKey, outputDir, fileName);
  }

  Future<void> openWeek(WidgetTester tester, DateTime day) async {
    final Finder cell = find.byKey(CalendarKeys.dayCell(day));
    await tester.ensureVisible(cell);
    final Rect rect = tester.getRect(cell);
    await tester.tapAt(Offset(rect.left + 8, rect.top + 8));
    await settleCalendarVisual(tester);
    expect(find.byType(CalendarWeekView), findsOneWidget);
  }

  Future<void> openDay(WidgetTester tester, DateTime day) async {
    await openWeek(tester, day);
    await tester.tap(find.byKey(CalendarKeys.weekDayHeader(day)));
    await settleCalendarVisual(tester);
  }

  List<CalendarTask> monthTasks() => <CalendarTask>[
    ...monthV3Tasks(),
    calendarTask(
      'nov-plan',
      '十一月迭代计划',
      visualDate(2026, 11, 2),
      end: visualDate(2026, 11, 4),
      status: TaskStatus.ongoing,
      createdAt: visualDate(2026, 10, 20),
    ),
    calendarTask(
      'nov-review',
      '版本复盘与验收',
      visualDate(2026, 11, 5),
      end: visualDate(2026, 11, 6),
      status: TaskStatus.pendingReview,
      createdAt: visualDate(2026, 10, 21),
    ),
    calendarTask(
      'nov-long',
      '跨团队发布窗口协调与现场支持排期确认',
      visualDate(2026, 11, 9),
      end: visualDate(2026, 11, 11),
      status: TaskStatus.rejected,
      createdAt: visualDate(2026, 10, 22),
    ),
  ];

  List<CalendarTask> weekTasks() => <CalendarTask>[
    ...weekTimeV3Tasks(),
    calendarTask(
      'next-week-1',
      '发布窗口确认',
      DateTime.utc(2026, 10, 20, 9),
      end: DateTime.utc(2026, 10, 20, 10, 30),
      status: TaskStatus.ongoing,
      createdAt: visualDate(2026, 10, 10),
    ),
    calendarTask(
      'next-week-2',
      '复盘材料整理',
      DateTime.utc(2026, 10, 21, 14),
      end: DateTime.utc(2026, 10, 21, 15),
      status: TaskStatus.pendingReview,
      createdAt: visualDate(2026, 10, 11),
    ),
    calendarTask(
      'next-week-3',
      '客户回访',
      DateTime.utc(2026, 10, 23, 10),
      end: DateTime.utc(2026, 10, 23, 11, 30),
      status: TaskStatus.rejected,
      createdAt: visualDate(2026, 10, 12),
    ),
  ];

  List<CalendarTask> dayTasks() => <CalendarTask>[
    ...dayV3Tasks(),
    calendarTask(
      'next-day-1',
      '发布前回归',
      visualDate(2026, 10, 16),
      status: TaskStatus.ongoing,
      createdAt: visualDate(2026, 10, 10),
      creatorId: '15',
      creatorName: '李维',
      assigneeNames: const <String>['ChesterNotChest'],
    ),
    calendarTask(
      'next-day-2',
      '客户现场支持排期确认',
      visualDate(2026, 10, 16),
      status: TaskStatus.pendingReview,
      createdAt: visualDate(2026, 10, 11),
      creatorId: '16',
      creatorName: '苏文岚',
      assigneeNames: const <String>['ChesterNotChest'],
    ),
    calendarTask(
      'next-day-3',
      '周报模板统一',
      visualDate(2026, 10, 16),
      status: TaskStatus.closed,
      createdAt: visualDate(2026, 10, 12),
      creatorId: '17',
      creatorName: '陈佳',
      assigneeNames: const <String>['ChesterNotChest'],
    ),
  ];

  testWidgets('390×844 月视图连续滚动起点/中间帧/松手落点', (WidgetTester tester) async {
    final GlobalKey shotKey = await pumpCalendarVisual(
      tester,
      config: CalendarVisualConfig(
        size: size,
        dark: false,
        textScale: 1,
        businessToday: businessToday,
      ),
      repository: FakeCalendarRepository(monthTasks()),
    );
    await captureCalendarPngTo(
      tester,
      shotKey,
      outputDir,
      'month-continuous-start-390x844.png',
    );

    final Finder body = find.byKey(const Key('calendar-period-swipe'));
    final TestGesture gesture = await tester.startGesture(
      tester.getCenter(body),
    );
    await gesture.moveBy(const Offset(0, -700));
    await tester.pump();
    expect(tester.takeException(), isNull);
    // 月视图不再有整页纵向轨道；跨月内容在同一正文里连续出现。
    expect(
      find.byKey(
        CalendarPeriodKeys.page(CalendarLevel.month, visualDate(2026, 11, 1)),
      ),
      findsNothing,
    );
    expect(find.text('2026.11'), findsOneWidget);
    await captureCalendarPngTo(
      tester,
      shotKey,
      outputDir,
      'month-continuous-mid-390x844.png',
    );

    await gesture.up();
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);
    await captureCalendarPngTo(
      tester,
      shotKey,
      outputDir,
      'month-continuous-end-390x844.png',
    );
    await disposeCalendarPage(tester);
  });

  testWidgets('390×844 周视图翻页中间帧与终帧', (WidgetTester tester) async {
    final GlobalKey shotKey = await pumpCalendarVisual(
      tester,
      config: CalendarVisualConfig(
        size: size,
        dark: false,
        textScale: 1,
        businessToday: businessToday,
      ),
      repository: FakeCalendarRepository(weekTasks()),
    );
    await openWeek(tester, visualDate(2026, 10, 15));

    await swipe(tester, -170);
    await captureMid(tester, shotKey, 'week-forward-mid-390x844.png');
    await captureEnd(tester, shotKey, 'week-forward-end-390x844.png');
    await disposeCalendarPage(tester);
  });

  testWidgets('390×844 日视图翻页中间帧与终帧', (WidgetTester tester) async {
    final GlobalKey shotKey = await pumpCalendarVisual(
      tester,
      config: CalendarVisualConfig(
        size: size,
        dark: false,
        textScale: 1,
        businessToday: businessToday,
      ),
      repository: FakeCalendarRepository(dayTasks()),
    );
    await openDay(tester, visualDate(2026, 10, 15));

    await swipe(tester, -170);
    await captureMid(tester, shotKey, 'day-forward-mid-390x844.png');
    await captureEnd(tester, shotKey, 'day-forward-end-390x844.png');
    await disposeCalendarPage(tester);
  });
}
