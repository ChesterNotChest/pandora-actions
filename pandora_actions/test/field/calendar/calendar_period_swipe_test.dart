import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/calendar/calendar_controller.dart';
import 'package:pandora_actions/field/features/calendar/calendar_day_view.dart';
import 'package:pandora_actions/field/features/calendar/calendar_metrics.dart';
import 'package:pandora_actions/field/features/calendar/calendar_models.dart';
import 'package:pandora_actions/field/features/calendar/calendar_week_view.dart';
import 'package:pandora_actions/field/navigation/field_page_actions.dart';
import 'package:pandora_actions/field/pages/field_calendar_page.dart';

import 'calendar_test_support.dart';
import 'calendar_visual_support.dart';

void main() {
  // 年月是否省略取决于真实 NotoSansSC 字宽；默认测试字体更宽，不能代表生产。
  setUpAll(loadNotoSansScForTests);

  const Key swipeKey = Key('calendar-period-swipe');

  for (final width in <double>[360, 390, 420]) {
    testWidgets('$width 宽放大字号：月周日页眉加号均调用同一个新建入口', (tester) async {
      tester.view.physicalSize = Size(width, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      var creates = 0;
      final actions = FieldPageActions(
        openTaskCreate: () => creates++,
        openTaskDetail: (_) {},
        openJournalDetail: (_) {},
        setJournalFace: (_) {},
        goToBranch: (_) {},
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: width == 390 ? AppTheme.dark() : AppTheme.light(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(1.3)),
            child: child!,
          ),
          home: FieldPageActionsScope(
            actions: actions,
            child: FieldCalendarPage(
              repository: FakeCalendarRepository(),
              clock: fixedClock(defaultBusinessToday),
            ),
          ),
        ),
      );
      await tester.pump();
      final create = find.descendant(
        of: find.byType(PageHeader),
        matching: find.byTooltip('新建任务'),
      );
      expect(create, findsOneWidget);
      await tester.tap(create);
      expect(creates, 1);
      await scrollCalendarToAdjacentMonth(tester, forward: true);
      await tester.pump();
      // 翻月动效落位后再操作新月份正文，避免点在半程页面坐标上。
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull, reason: '非本月的回到本月、年月、箭头和加号不能溢出');
      final Finder monthLabel = find.text(
        AppDate.month(DateTime.utc(2026, 10)),
      );
      expect(monthLabel, findsOneWidget);
      expect(
        tester.renderObject<RenderParagraph>(monthLabel).didExceedMaxLines,
        isFalse,
        reason: '非本月页眉在 $width 宽、1.3 字号下必须完整显示年月',
      );
      expect(find.byTooltip('显示当前月份'), findsOneWidget);
      expect(
        tester.getSize(find.byKey(CalendarKeys.backToCurrentMonth)),
        const Size.square(48),
      );
      await tester.tap(
        find.byKey(CalendarKeys.dayCell(DateTime.utc(2026, 10, 15))),
      );
      await tester.pump();
      await tester.tap(create);
      expect(creates, 2);
      await tester.tap(
        find.byKey(CalendarKeys.weekDayHeader(DateTime.utc(2026, 10, 15))),
      );
      await tester.pump();
      await tester.tap(create);
      expect(creates, 3);
      expect(tester.takeException(), isNull);
      await disposeCalendarPage(tester);
    });
  }

  Future<void> swipe(WidgetTester tester, double x) async {
    await tester.drag(find.byKey(swipeKey), Offset(x, 0));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  /// 月视图按纵向手势翻月，周与日视图仍用 [swipe] 的横向拖动。
  Future<void> swipeMonth(WidgetTester tester, double y) async {
    await tester.drag(find.byKey(swipeKey), Offset(0, y));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('上下连续滚动跨月、左右滑动翻周与翻日，保持层级并更新日期查询', (tester) async {
    final repository = FakeCalendarRepository();
    await pumpCalendarPage(tester, repository: repository);
    await swipeMonth(tester, -1400);
    expect(find.text(AppDate.month(DateTime.utc(2026, 10))), findsOneWidget);
    await swipeMonth(tester, 1400);
    expect(find.text(AppDate.month(DateTime.utc(2026, 9))), findsOneWidget);

    await tester.tap(
      find.byKey(CalendarKeys.dayCell(DateTime.utc(2026, 9, 15))),
    );
    await tester.pump();
    await swipe(tester, -160);
    expect(find.byType(CalendarWeekView), findsOneWidget);
    expect(repository.lastQuery.start, DateTime.utc(2026, 9, 21));
    expect(repository.lastQuery.end, DateTime.utc(2026, 9, 27));
    await swipe(tester, 160);
    expect(repository.lastQuery.start, DateTime.utc(2026, 9, 14));

    await tester.tap(
      find.byKey(CalendarKeys.weekDayHeader(DateTime.utc(2026, 9, 20))),
    );
    await tester.pump();
    await swipe(tester, -160);
    expect(find.byType(CalendarDayView), findsOneWidget);
    expect(repository.lastQuery.start, DateTime.utc(2026, 9, 21));
    expect(repository.lastQuery.end, DateTime.utc(2026, 9, 21));
    await tester.tap(find.byTooltip('返回上一页'));
    await tester.pump();
    expect(find.byType(CalendarWeekView), findsOneWidget);
    expect(repository.lastQuery.start, DateTime.utc(2026, 9, 21));
    await tester.tap(find.byTooltip('返回上一页'));
    await tester.pump();
    expect(find.text(AppDate.month(DateTime.utc(2026, 9))), findsOneWidget);
    expect(tester.takeException(), isNull);
    await disposeCalendarPage(tester);
  });

  testWidgets('连续上滑跨年继续滚动，没有可翻阅上限', (tester) async {
    final repository = FakeCalendarRepository();
    await pumpCalendarPage(tester, repository: repository);

    // 2026-09 起连续上滑跨年，可访问范围不设月份上限。
    for (int index = 0; index < 4; index++) {
      await swipeMonth(tester, -1400);
    }

    expect(find.text(AppDate.month(DateTime.utc(2027, 2))), findsOneWidget);
    expect(
      repository.queries.any(
        (CalendarQuery query) => !query.end.isBefore(DateTime.utc(2027, 1, 1)),
      ),
      isTrue,
    );
    expect(tester.takeException(), isNull);
    await disposeCalendarPage(tester);
  });

  testWidgets('短纵向拖动保留落点但不翻月，横向滑动也不翻月', (tester) async {
    final repository = FakeCalendarRepository();
    await pumpCalendarPage(tester, repository: repository);
    final Finder day = find.byKey(
      CalendarKeys.dayCell(DateTime.utc(2026, 9, 15)),
    );
    final double before = tester.getTopLeft(day).dy;
    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(swipeKey)),
    );
    await gesture.moveBy(
      const Offset(0, -25),
      timeStamp: const Duration(milliseconds: 400),
    );
    await gesture.up(timeStamp: const Duration(milliseconds: 800));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text(AppDate.month(DateTime.utc(2026, 9))), findsOneWidget);
    expect(tester.getTopLeft(day).dy, lessThan(before - 3));

    // 月视图不再用左右滑动翻月，也不改变纵向落点。
    final double afterShortDrag = tester.getTopLeft(day).dy;
    await tester.drag(find.byKey(swipeKey), const Offset(-200, 0));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text(AppDate.month(DateTime.utc(2026, 9))), findsOneWidget);
    expect(find.text(AppDate.month(DateTime.utc(2026, 10))), findsNothing);
    expect(tester.getTopLeft(day).dy, closeTo(afterShortDrag, 0.5));
    expect(tester.takeException(), isNull);
    await disposeCalendarPage(tester);
  });

  test('跨年翻周、闰年翻日以及返回上下文', () async {
    final controller = CalendarController(
      repository: FakeCalendarRepository(),
      clock: fixedClock(DateTime.utc(2024, 2, 28)),
    );
    addTearDown(controller.dispose);
    controller.openDay(DateTime.utc(2024, 2, 28));
    controller.showAdjacentPeriod(forward: true);
    expect(controller.selectedDay, DateTime.utc(2024, 2, 29));
    controller.showAdjacentPeriod(forward: true);
    expect(controller.selectedDay, DateTime.utc(2024, 3, 1));
    controller.goBackOneLevel();
    expect(controller.weekStart, DateTime.utc(2024, 2, 26));
    controller.openWeekFor(DateTime.utc(2026, 12, 31));
    controller.showAdjacentPeriod(forward: true);
    expect(controller.weekStart, DateTime.utc(2027, 1, 4));
    expect(controller.selectedDay, DateTime.utc(2027, 1, 7));
    controller.goBackOneLevel();
    expect(controller.visibleMonth, DateTime.utc(2024, 2));
    await controller.ensureLoaded();
  });

  test('快速翻日清除旧日任务与分页，迟到响应不能覆盖当前日期', () async {
    final repository = FakeCalendarRepository([
      calendarTask('old', '旧日任务', DateTime.utc(2026, 9, 15)),
      calendarTask('new', '新日任务', DateTime.utc(2026, 9, 17)),
    ]);
    final controller = CalendarController(
      repository: repository,
      clock: fixedClock(defaultBusinessToday),
    );
    addTearDown(controller.dispose);
    controller.openDay(defaultBusinessToday);
    await controller.ensureLoaded();
    expect(controller.dayTasks.single.id, 'old');
    repository.gate = Completer<void>();
    controller.showAdjacentPeriod(forward: true);
    expect(controller.dayTasks, isEmpty);
    controller.showAdjacentPeriod(forward: true);
    repository.gate!.complete();
    await controller.ensureLoaded();
    expect(controller.selectedDay, DateTime.utc(2026, 9, 17));
    expect(controller.dayTasks.single.id, 'new');
    expect(controller.dayHasMore, isFalse);
  });
}
