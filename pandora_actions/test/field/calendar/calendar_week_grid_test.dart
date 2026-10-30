import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/calendar/calendar_date_math.dart';
import 'package:pandora_actions/field/features/calendar/calendar_metrics.dart';
import 'package:pandora_actions/field/features/calendar/calendar_models.dart';
import 'package:pandora_actions/field/features/calendar/calendar_repository.dart';

import 'calendar_test_support.dart';

void main() {
  final DateTime today = defaultBusinessToday; // 2026-09-15 周二
  final DateTime monthStart = CalendarDateMath.startOfMonth(today);

  DateTime dayIn(int day) =>
      DateTime.utc(monthStart.year, monthStart.month, day);
  DateTime at(DateTime day, int hour, [int minute = 0]) =>
      DateTime.utc(day.year, day.month, day.day, hour, minute);

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
  }

  Future<void> openWeek(WidgetTester tester, DateTime day) async {
    final Rect cell = tester.getRect(find.byKey(CalendarKeys.dayCell(day)));
    await tester.tapAt(cell.topLeft + const Offset(8, 8));
    await settle(tester);
  }

  double weekOffset(WidgetTester tester) => tester
      .widget<SingleChildScrollView>(find.byKey(CalendarKeys.weekTimeScroll))
      .controller!
      .offset;

  double hourHeight(WidgetTester tester) => CalendarMetrics.weekHourHeight(
    tester.element(find.byKey(CalendarKeys.weekTimeScroll)),
  );

  bool hasTint(WidgetTester tester, Finder root, Color tint) => tester
      .widgetList<DecoratedBox>(
        find.descendant(of: root, matching: find.byType(DecoratedBox)),
      )
      .any((DecoratedBox box) {
        final Decoration decoration = box.decoration;
        return decoration is BoxDecoration && decoration.color == tint;
      });

  group('周视图结构：七列日期轴与小时刻度', () {
    testWidgets('weekGrid_rendersSevenColumnsAndHourRuler', (
      WidgetTester tester,
    ) async {
      final DateTime day = dayIn(10);
      await pumpCalendarPage(
        tester,
        repository: FakeCalendarRepository(<CalendarTask>[
          calendarTask('a', '上午评审', at(day, 9, 15), end: at(day, 10, 45)),
        ]),
        recorder: RecordingPageActions(),
        size: const Size(390, 844),
      );
      await openWeek(tester, day);

      for (final DateTime value in CalendarDateMath.weekDays(day)) {
        expect(find.byKey(CalendarKeys.weekDayHeader(value)), findsOneWidget);
      }
      // 二十四小时画布：00–23 每个整点刻度都在，网格不横向滚动。
      // 可见文字用紧凑两位小时，完整 HH:00 由刻度语义承载。
      final Finder ruler = find.byKey(CalendarKeys.weekHourRuler);
      for (int hour = 0; hour < 24; hour++) {
        final String compact = hour.toString().padLeft(2, '0');
        expect(
          find.descendant(of: ruler, matching: find.text(compact)),
          findsOneWidget,
          reason: '缺少 $hour 点的紧凑小时刻度',
        );
        expect(
          find.descendant(of: ruler, matching: find.text('$compact:00')),
          findsNothing,
          reason: '小时轴不再绘制五位时刻文字',
        );
      }
      final SemanticsHandle hourSemantics = tester.ensureSemantics();
      expect(find.bySemanticsLabel('00:00'), findsOneWidget);
      expect(find.bySemanticsLabel('23:00'), findsOneWidget);
      hourSemantics.dispose();
      expect(find.byKey(CalendarKeys.weekHourRuler), findsOneWidget);
      expect(find.byKey(CalendarKeys.weekGrid), findsOneWidget);
      expect(find.text('全天'), findsNothing);
      expect(find.byType(OverflowText), findsNothing);

      await disposeCalendarPage(tester);
    });

    testWidgets('weekGrid_sevenColumns_mondayToSunday_headerRange', (
      WidgetTester tester,
    ) async {
      final DateTime day = dayIn(10);
      await pumpCalendarPage(
        tester,
        repository: FakeCalendarRepository(<CalendarTask>[
          calendarTask('a', '任务', at(day, 9), end: at(day, 10)),
        ]),
        recorder: RecordingPageActions(),
        size: const Size(390, 844),
      );
      await openWeek(tester, day);

      final List<DateTime> week = CalendarDateMath.weekDays(day);
      expect(week.first.weekday, DateTime.monday);
      expect(week.last.weekday, DateTime.sunday);
      for (final DateTime value in week) {
        expect(find.byKey(CalendarKeys.weekDayHeader(value)), findsOneWidget);
      }
      expect(
        find.byKey(
          CalendarKeys.weekDayHeader(CalendarDateMath.addDays(week.first, -1)),
        ),
        findsNothing,
      );
      expect(
        find.byKey(
          CalendarKeys.weekDayHeader(CalendarDateMath.addDays(week.last, 1)),
        ),
        findsNothing,
      );
      expect(
        find.text(
          '${AppDate.dayShort(week.first)}—${AppDate.dayShort(week.last)}',
        ),
        findsOneWidget,
      );
      final List<Rect> rects = <Rect>[
        for (final DateTime value in week)
          tester.getRect(find.byKey(CalendarKeys.weekDayHeader(value))),
      ];
      for (int index = 1; index < rects.length; index++) {
        expect(
          rects[index].left,
          greaterThanOrEqualTo(rects[index - 1].right - 0.5),
        );
      }
      final double width = rects.first.width;
      for (final Rect rect in rects) {
        expect(rect.width, closeTo(width, 0.5));
      }

      await disposeCalendarPage(tester);
    });

    testWidgets('weekGrid_crossMonthAndYear_keepsSevenDays', (
      WidgetTester tester,
    ) async {
      final DateTime yearEnd = DateTime.utc(2026, 12, 31);
      await pumpCalendarPage(
        tester,
        repository: FakeCalendarRepository(),
        recorder: RecordingPageActions(),
        businessToday: yearEnd,
        size: const Size(390, 844),
      );
      await openWeek(tester, yearEnd);

      final List<DateTime> week = CalendarDateMath.weekDays(yearEnd);
      expect(week.first, DateTime.utc(2026, 12, 28));
      expect(week.last, DateTime.utc(2027, 1, 3));
      for (final DateTime value in week) {
        expect(find.byKey(CalendarKeys.weekDayHeader(value)), findsOneWidget);
      }
      expect(
        find.text('2026.12.28—2027.01.03'),
        findsOneWidget,
        reason: '跨年周仍保留完整年、月、日',
      );

      await disposeCalendarPage(tester);
    });

    testWidgets('weekGrid_narrowScale_keepsSevenColumnsReadable', (
      WidgetTester tester,
    ) async {
      final DateTime day = dayIn(10);
      await pumpCalendarPage(
        tester,
        repository: FakeCalendarRepository(<CalendarTask>[
          calendarTask('a', '任务', at(day, 9, 15), end: at(day, 10, 45)),
        ]),
        recorder: RecordingPageActions(),
        size: const Size(360, 800),
        textScale: 1.3,
      );
      await openWeek(tester, day);
      expect(tester.takeException(), isNull);

      final List<DateTime> week = CalendarDateMath.weekDays(day);
      final List<Rect> rects = <Rect>[
        for (final DateTime value in week)
          tester.getRect(find.byKey(CalendarKeys.weekDayHeader(value))),
      ];
      for (int index = 1; index < rects.length; index++) {
        expect(
          rects[index].left,
          greaterThanOrEqualTo(rects[index - 1].right - 0.5),
        );
      }
      for (final Rect rect in rects) {
        expect(rect.width, greaterThan(28), reason: '360 宽 1.3 字号仍保持七列可读');
      }
      for (final String weekday in <String>[
        '周一',
        '周二',
        '周三',
        '周四',
        '周五',
        '周六',
        '周日',
      ]) {
        expect(find.text(weekday), findsOneWidget);
      }
      expect(find.byKey(CalendarKeys.weekHourRuler), findsOneWidget);

      await disposeCalendarPage(tester);
    });

    testWidgets('weekGrid_fixedDateAxis_whileTimelineScrolls', (
      WidgetTester tester,
    ) async {
      final DateTime day = dayIn(10);
      await pumpCalendarPage(
        tester,
        repository: FakeCalendarRepository(<CalendarTask>[
          calendarTask('a', '任务', at(day, 9), end: at(day, 10)),
        ]),
        recorder: RecordingPageActions(),
        size: const Size(390, 844),
      );
      await openWeek(tester, day);
      tester
          .widget<SingleChildScrollView>(
            find.byKey(CalendarKeys.weekTimeScroll),
          )
          .controller!
          .jumpTo(0);
      await tester.pump();

      final Rect axisBefore = tester.getRect(find.byKey(CalendarKeys.weekAxis));
      final Rect headerBefore = tester.getRect(
        find.byKey(CalendarKeys.weekDayHeader(day)),
      );
      final double offsetBefore = weekOffset(tester);

      await tester.drag(
        find.byKey(CalendarKeys.weekTimeScroll),
        const Offset(0, -260),
      );
      await settle(tester);

      expect(weekOffset(tester), greaterThan(offsetBefore));
      expect(tester.getRect(find.byKey(CalendarKeys.weekAxis)), axisBefore);
      expect(
        tester.getRect(find.byKey(CalendarKeys.weekDayHeader(day))),
        headerBefore,
        reason: '日期轴在时间画布滚动时保持可见且不动',
      );

      await disposeCalendarPage(tester);
    });

    testWidgets('weekGrid_emptyWeek_keepsGrid', (WidgetTester tester) async {
      final DateTime day = dayIn(10);
      final FakeCalendarRepository repository = FakeCalendarRepository();
      await pumpCalendarPage(
        tester,
        repository: repository,
        recorder: RecordingPageActions(),
        size: const Size(390, 844),
      );

      repository.gate = Completer<void>();
      await openWeek(tester, day);
      // 加载中仍铺开七列与时间标尺。
      expect(find.byKey(CalendarKeys.weekHourRuler), findsOneWidget);
      expect(find.byKey(CalendarKeys.weekGrid), findsOneWidget);
      for (final DateTime value in CalendarDateMath.weekDays(day)) {
        expect(find.byKey(CalendarKeys.weekDayHeader(value)), findsOneWidget);
      }
      expect(find.textContaining('正在读取本周任务'), findsOneWidget);

      repository.gate!.complete();
      repository.gate = null;
      await settle(tester);
      expect(find.byKey(CalendarKeys.weekHourRuler), findsOneWidget);
      expect(find.byKey(CalendarKeys.weekEmpty), findsOneWidget);
      expect(find.text('这一周没有任务'), findsOneWidget);

      await disposeCalendarPage(tester);
    });

    testWidgets('weekGrid_failed_keepsGrid', (WidgetTester tester) async {
      final DateTime day = dayIn(10);
      final FakeCalendarRepository repository = FakeCalendarRepository()
        ..failure = const CalendarUnavailable();
      await pumpCalendarPage(
        tester,
        repository: repository,
        recorder: RecordingPageActions(),
        size: const Size(390, 844),
      );
      await openWeek(tester, day);

      expect(find.byKey(CalendarKeys.weekHourRuler), findsOneWidget);
      expect(find.byKey(CalendarKeys.weekGrid), findsOneWidget);
      expect(find.textContaining('任务暂时读不到'), findsOneWidget);
      expect(find.text('重新读取'), findsOneWidget);
      expect(find.textContaining('OpenAPI'), findsNothing);

      await disposeCalendarPage(tester);
    });

    testWidgets('weekGrid_referenceStructure_noChrome', (
      WidgetTester tester,
    ) async {
      final DateTime day = dayIn(10);
      await pumpCalendarPage(
        tester,
        repository: FakeCalendarRepository(),
        recorder: RecordingPageActions(),
        size: const Size(390, 844),
      );
      await openWeek(tester, day);

      for (final String forbidden in <String>['会员', '广告', '兔子', '促销']) {
        expect(find.textContaining(forbidden), findsNothing);
      }
      expect(find.byType(PageHeader), findsOneWidget);
      expect(find.byKey(CalendarKeys.weekHourRuler), findsOneWidget);

      await disposeCalendarPage(tester);
    });

    testWidgets('weekGrid_withoutFullDay_hasNoAllDayBand', (
      WidgetTester tester,
    ) async {
      final DateTime day = dayIn(10);
      await pumpCalendarPage(
        tester,
        repository: FakeCalendarRepository(),
        recorder: RecordingPageActions(),
        size: const Size(390, 844),
      );
      await openWeek(tester, day);

      expect(find.text('全天'), findsNothing);
      expect(find.byKey(CalendarKeys.weekAllDayBand), findsNothing);
      final Finder ruler = find.byKey(CalendarKeys.weekHourRuler);
      expect(
        find.descendant(of: ruler, matching: find.text('00')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: ruler, matching: find.text('23')),
        findsOneWidget,
      );
      // 无整日片段时时间画布紧接日期轴，不保留空白全天带。
      final Rect canvas = tester.getRect(
        find.byKey(CalendarKeys.weekTimeCanvas),
      );
      final Rect rulerRect = tester.getRect(
        find.byKey(CalendarKeys.weekHourRuler),
      );
      expect(canvas.top, rulerRect.top);

      await disposeCalendarPage(tester);
    });
  });

  group('周视图全天区', () {
    final DateTime monday = DateTime.utc(2026, 9, 7);
    final DateTime tuesday = DateTime.utc(2026, 9, 8);
    final DateTime wednesday = DateTime.utc(2026, 9, 9);
    final DateTime thursday = DateTime.utc(2026, 9, 10);

    CalendarTask crossDayTask() => calendarTask(
      'long',
      '跨天项目',
      DateTime.utc(2026, 9, 7, 15),
      end: DateTime.utc(2026, 9, 10, 11),
      status: TaskStatus.ongoing,
      createdAt: DateTime.utc(2026, 9, 1),
    );

    testWidgets(
      'weekGrid_allDayBand_connectsFullDays_andKeepsBoundaryDaysInLanes',
      (WidgetTester tester) async {
        await pumpCalendarPage(
          tester,
          repository: FakeCalendarRepository(<CalendarTask>[crossDayTask()]),
          recorder: RecordingPageActions(),
          size: const Size(390, 844),
        );
        await openWeek(tester, tuesday);

        final Finder band = find.byKey(CalendarKeys.weekAllDayBand);
        final Finder bar = find.byKey(
          CalendarKeys.weekAllDayBar('long', tuesday),
        );
        expect(band, findsOneWidget);
        expect(find.text('全天'), findsOneWidget);
        expect(bar, findsOneWidget);
        expect(
          find.byKey(CalendarKeys.weekAllDayBar('long', wednesday)),
          findsNothing,
          reason: '连续全天日期合并为一根横条，不按天断裂',
        );
        expect(
          find.byKey(CalendarKeys.weekSegment('long', monday)),
          findsOneWidget,
          reason: '周一 15:00–24:00 不足整日，留下方泳道',
        );
        expect(
          find.byKey(CalendarKeys.weekSegment('long', thursday)),
          findsOneWidget,
          reason: '周四 00:00–11:00 不足整日，留下方泳道',
        );
        expect(
          find.byKey(CalendarKeys.weekSegment('long', tuesday)),
          findsNothing,
          reason: '周二完整覆盖只进顶部全天区',
        );
        expect(
          find.byKey(CalendarKeys.weekSegment('long', wednesday)),
          findsNothing,
          reason: '周三完整覆盖只进顶部全天区',
        );
        final double dayWidth = tester
            .getSize(find.byKey(CalendarKeys.weekDayColumn(tuesday)))
            .width;
        expect(
          tester.getSize(bar).width,
          greaterThan(dayWidth * 1.8),
          reason: '周二与周三应连成跨越两列的同一根横条',
        );

        final DecoratedBox barBox = tester.widget<DecoratedBox>(
          find.descendant(of: bar, matching: find.byType(DecoratedBox)).first,
        );
        final BoxDecoration decoration = barBox.decoration as BoxDecoration;
        expect(decoration.border, isNull);
        expect(decoration.borderRadius, isNull);

        final SemanticsHandle handle = tester.ensureSemantics();
        expect(tester.getSemantics(bar).label, contains('全天'));
        expect(tester.getSemantics(bar).label, contains('跨天项目'));
        handle.dispose();

        await disposeCalendarPage(tester);
      },
    );

    testWidgets('weekGrid_allDayBand_staysFixedWhileTimelineScrolls', (
      WidgetTester tester,
    ) async {
      final DateTime day = DateTime.utc(2026, 9, 8);
      await pumpCalendarPage(
        tester,
        repository: FakeCalendarRepository(<CalendarTask>[
          calendarTask(
            'all',
            '全天发布',
            tuesday,
            end: wednesday,
            status: TaskStatus.ongoing,
          ),
          calendarTask(
            'later',
            '下午复盘',
            DateTime.utc(2026, 9, 9, 9),
            end: DateTime.utc(2026, 9, 9, 10),
            status: TaskStatus.pendingReview,
          ),
        ]),
        recorder: RecordingPageActions(),
        size: const Size(390, 844),
      );
      await openWeek(tester, day);

      final Finder band = find.byKey(CalendarKeys.weekAllDayBand);
      expect(band, findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(CalendarKeys.weekTimeScroll),
          matching: band,
        ),
        findsNothing,
        reason: '顶部全天区不在时间轴滚动容器内',
      );
      final Rect before = tester.getRect(band);

      await tester.drag(
        find.byKey(CalendarKeys.weekTimeScroll),
        const Offset(0, -260),
      );
      await settle(tester);

      expect(tester.getRect(band), before, reason: '纵向滚动时全天区保持固定');
      await disposeCalendarPage(tester);
    });

    testWidgets('weekGrid_allDayBand_singleRowShowsMergedHiddenCount', (
      WidgetTester tester,
    ) async {
      await pumpCalendarPage(
        tester,
        repository: FakeCalendarRepository(<CalendarTask>[
          calendarTask('a', '全天甲', wednesday, end: thursday),
          calendarTask('b', '全天乙', wednesday, end: thursday),
          calendarTask('c', '全天丙', wednesday, end: thursday),
        ]),
        recorder: RecordingPageActions(),
        size: const Size(390, 844),
      );
      await openWeek(tester, wednesday);

      expect(find.byKey(CalendarKeys.weekAllDayBand), findsOneWidget);
      expect(
        tester.getSize(find.byKey(CalendarKeys.weekAllDayBand)).height,
        closeTo(
          CalendarMetrics.weekAllDayBandHeight(
            tester.element(find.byKey(CalendarKeys.weekAllDayBand)),
          ),
          0.5,
        ),
        reason: '全天区固定一行横条加一行计数，不因任务数量再加高',
      );
      expect(
        find.byKey(CalendarKeys.weekAllDayBar('a', wednesday)),
        findsOneWidget,
      );
      expect(
        find.byKey(CalendarKeys.weekAllDayBar('b', wednesday)),
        findsNothing,
        reason: '单行上限下第二条即被折叠',
      );
      expect(
        find.byKey(CalendarKeys.weekAllDayBar('c', wednesday)),
        findsNothing,
        reason: '被折叠的任务不能虚构连条',
      );
      // 三条任务都只覆盖周三：折叠两条，合成一个 +2。
      final Finder overflow = find.byKey(
        CalendarKeys.weekAllDayHiddenCount(wednesday),
      );
      expect(overflow, findsOneWidget);
      expect(
        find.descendant(of: overflow, matching: find.text('+2')),
        findsOneWidget,
      );
      expect(
        find.byKey(CalendarKeys.weekAllDayHiddenCount(thursday)),
        findsNothing,
        reason: '周四没有覆盖任务，不得凭空出现 +N',
      );

      await tester.tap(overflow);
      await settle(tester);
      expect(find.byKey(CalendarKeys.dayList), findsOneWidget);
      expect(
        find.byKey(CalendarKeys.dayTaskItem('b')),
        findsOneWidget,
        reason: '日视图完整列表包含被 +N 隐藏的任务',
      );
      expect(find.byKey(CalendarKeys.dayTaskItem('c')), findsOneWidget);

      await disposeCalendarPage(tester);
    });

    testWidgets('weekGrid_allDayBand_hiddenRunAndCountStayFixedOnScroll', (
      WidgetTester tester,
    ) async {
      final RecordingPageActions recorder = RecordingPageActions();
      await pumpCalendarPage(
        tester,
        repository: FakeCalendarRepository(<CalendarTask>[
          calendarTask('visible-a', '跨三日可见', monday, end: thursday),
          calendarTask(
            'visible-b',
            '第二行可见',
            tuesday,
            end: DateTime.utc(2026, 9, 11),
          ),
          calendarTask(
            'hidden-c',
            '第三行隐藏',
            wednesday,
            end: DateTime.utc(2026, 9, 12),
          ),
          calendarTask(
            'visible-d',
            '四日起可见',
            thursday,
            end: DateTime.utc(2026, 9, 13),
          ),
        ]),
        recorder: recorder,
        size: const Size(390, 844),
      );
      await openWeek(tester, thursday);

      expect(
        find.byKey(CalendarKeys.weekAllDayBar('visible-a', monday)),
        findsOneWidget,
        reason: '连续全天日期保持一整条',
      );
      expect(
        find.byKey(
          CalendarKeys.weekAllDayBar('visible-d', DateTime.utc(2026, 9, 12)),
        ),
        findsOneWidget,
        reason: '轮到这一行后从可见首日重新起条',
      );
      expect(
        find.byKey(CalendarKeys.weekAllDayBar('visible-d', thursday)),
        findsNothing,
        reason: '周四还没轮到 D 时不绘制',
      );
      expect(
        find.byKey(CalendarKeys.weekAllDayBar('hidden-c', wednesday)),
        findsNothing,
        reason: '周三还没轮到 C 时不绘制',
      );
      final Finder recoveredBar = find.byKey(
        CalendarKeys.weekAllDayBar('hidden-c', DateTime.utc(2026, 9, 11)),
      );
      expect(recoveredBar, findsOneWidget, reason: 'B 结束后 C 轮到这一行');
      await tester.tap(recoveredBar);
      await settle(tester);
      expect(recorder.openedTaskIds, <String>['hidden-c']);

      // 周二藏 1 条、周三/周四各藏 2 条（合并成一个）、周五藏 1 条。
      for (final DateTime day in <DateTime>[
        tuesday,
        thursday,
        DateTime.utc(2026, 9, 11),
      ]) {
        expect(
          find.byKey(CalendarKeys.weekAllDayHiddenCount(day)),
          findsOneWidget,
          reason: '各段按实际未显示任务数显示 +N',
        );
      }
      expect(
        find.byKey(CalendarKeys.weekAllDayHiddenCount(wednesday)),
        findsNothing,
        reason: '与周四同数且相邻，合并到该段最后一天',
      );
      expect(
        find.byKey(
          CalendarKeys.weekAllDayHiddenCount(DateTime.utc(2026, 9, 13)),
        ),
        findsNothing,
        reason: '周日只有一条可见，不能再显示 +N',
      );
      expect(
        find.byKey(
          CalendarKeys.weekAllDayHiddenCount(DateTime.utc(2026, 9, 7)),
        ),
        findsNothing,
      );

      final Finder overflow = find.byKey(
        CalendarKeys.weekAllDayHiddenCount(thursday),
      );
      final Rect bandBefore = tester.getRect(
        find.byKey(CalendarKeys.weekAllDayBand),
      );
      final Rect overflowBefore = tester.getRect(overflow);
      await tester.drag(
        find.byKey(CalendarKeys.weekTimeScroll),
        const Offset(0, -260),
      );
      await settle(tester);
      expect(
        tester.getRect(find.byKey(CalendarKeys.weekAllDayBand)),
        bandBefore,
      );
      expect(tester.getRect(overflow), overflowBefore);

      await disposeCalendarPage(tester);
    });

    testWidgets(
      'weekGrid_allDayBand_fillsVacatedRowsAndKeepsRecoveredBarClickable',
      (WidgetTester tester) async {
        final RecordingPageActions recorder = RecordingPageActions();
        await pumpCalendarPage(
          tester,
          repository: FakeCalendarRepository(<CalendarTask>[
            calendarTask('a', '周一短任务', monday, end: tuesday),
            calendarTask('b', '周一周二任务', monday, end: wednesday),
            calendarTask('c', '三天任务', monday, end: thursday),
          ]),
          recorder: recorder,
          size: const Size(390, 844),
        );
        await openWeek(tester, monday);

        expect(
          find.byKey(CalendarKeys.weekAllDayHiddenCount(monday)),
          findsOneWidget,
          reason: '周一三条任务只有一行，折叠两条',
        );
        expect(
          find.descendant(
            of: find.byKey(CalendarKeys.weekAllDayHiddenCount(monday)),
            matching: find.text('+2'),
          ),
          findsOneWidget,
        );
        expect(
          find.byKey(CalendarKeys.weekAllDayHiddenCount(tuesday)),
          findsOneWidget,
          reason: '周二轮到 B，C 仍被折叠',
        );
        expect(
          find.byKey(CalendarKeys.weekAllDayHiddenCount(wednesday)),
          findsNothing,
          reason: '周三只剩 C 一条，不得继续显示 +N',
        );
        expect(
          find.byKey(CalendarKeys.weekAllDayBar('c', monday)),
          findsNothing,
          reason: 'C 周一被折叠，不能画跨过折叠日的横条',
        );
        final Finder recovered = find.byKey(
          CalendarKeys.weekAllDayBar('c', wednesday),
        );
        expect(recovered, findsOneWidget, reason: 'C 轮到周三这一行才显示');
        await tester.tap(recovered);
        await settle(tester);
        expect(recorder.openedTaskIds, <String>['c']);

        final Finder overflow = find.byKey(
          CalendarKeys.weekAllDayHiddenCount(monday),
        );
        final Rect bandBefore = tester.getRect(
          find.byKey(CalendarKeys.weekAllDayBand),
        );
        final Rect overflowBefore = tester.getRect(overflow);
        await tester.drag(
          find.byKey(CalendarKeys.weekTimeScroll),
          const Offset(0, -260),
        );
        await settle(tester);
        expect(
          tester.getRect(find.byKey(CalendarKeys.weekAllDayBand)),
          bandBefore,
        );
        expect(tester.getRect(overflow), overflowBefore);

        await disposeCalendarPage(tester);
      },
    );

    testWidgets('weekGrid_allDayBand_keepsDateTapAndWeekSwipe', (
      WidgetTester tester,
    ) async {
      final FakeCalendarRepository repository = FakeCalendarRepository(
        <CalendarTask>[calendarTask('all', '全天发布', tuesday, end: wednesday)],
      );
      await pumpCalendarPage(
        tester,
        repository: repository,
        recorder: RecordingPageActions(),
        size: const Size(390, 844),
      );
      await openWeek(tester, tuesday);

      final Finder bar = find.byKey(CalendarKeys.weekAllDayBar('all', tuesday));
      final int callsBefore = repository.calls;
      await tester.dragFrom(tester.getCenter(bar), const Offset(-180, 0));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(
        repository.lastQuery.start,
        DateTime.utc(2026, 9, 14),
        reason: '从全天横条起手横滑仍按页面阈值翻到下一周',
      );
      expect(repository.calls, greaterThan(callsBefore));

      await disposeCalendarPage(tester);
    });

    testWidgets('weekGrid_allDayBand_dateColumnOpensDayView', (
      WidgetTester tester,
    ) async {
      await pumpCalendarPage(
        tester,
        repository: FakeCalendarRepository(<CalendarTask>[
          calendarTask('all', '全天发布', tuesday, end: wednesday),
        ]),
        recorder: RecordingPageActions(),
        size: const Size(390, 844),
      );
      await openWeek(tester, tuesday);

      final Finder mondayColumn = find.byKey(
        CalendarKeys.weekAllDayColumn(monday),
      );
      final Rect rect = tester.getRect(mondayColumn);
      await tester.tapAt(rect.topLeft + const Offset(8, 6));
      await settle(tester);
      expect(
        find.byKey(CalendarKeys.dayEmpty),
        findsOneWidget,
        reason: '周一没有任务，日视图呈现空态而不是停留在周视图',
      );

      await disposeCalendarPage(tester);
    });
  });

  group('周视图初始滚动', () {
    testWidgets(
      'weekGrid_adjacentHalfHours_areVisibleAndIndependentlyClickable',
      (tester) async {
        final DateTime day = dayIn(10);
        final RecordingPageActions recorder = RecordingPageActions();
        await pumpCalendarPage(
          tester,
          repository: FakeCalendarRepository([
            calendarTask('adj-a', '相邻甲', at(day, 9), end: at(day, 9, 30)),
            calendarTask('adj-b', '相邻乙', at(day, 9, 30), end: at(day, 10)),
          ]),
          recorder: recorder,
          size: const Size(390, 844),
        );
        await openWeek(tester, day);
        final Finder first = find.byKey(
          CalendarKeys.weekTaskPiece('adj-a', day, 540),
        );
        final Finder second = find.byKey(
          CalendarKeys.weekTaskPiece('adj-b', day, 570),
        );
        expect(
          tester.getRect(first).bottom,
          lessThanOrEqualTo(tester.getRect(second).top),
        );
        expect(find.text('相邻甲'), findsOneWidget);
        expect(find.text('相邻乙'), findsOneWidget);
        await tester.tap(first);
        await tester.pumpAndSettle();
        await tester.tap(second);
        await tester.pumpAndSettle();
        expect(recorder.openedTaskIds, ['adj-a', 'adj-b']);
        expect(tester.takeException(), isNull);
        await disposeCalendarPage(tester);
      },
    );
    testWidgets('weekGrid_initialScroll_defaultsTo0700_whenRangeIsSufficient', (
      tester,
    ) async {
      final DateTime day = dayIn(10);
      await pumpCalendarPage(
        tester,
        repository: FakeCalendarRepository([
          calendarTask('a', '任务', at(day, 9, 15), end: at(day, 10, 45)),
        ]),
        recorder: RecordingPageActions(),
        size: const Size(390, 600),
      );
      await openWeek(tester, day);
      final ScrollPosition position = tester
          .widget<SingleChildScrollView>(
            find.byKey(CalendarKeys.weekTimeScroll),
          )
          .controller!
          .position;
      expect(position.maxScrollExtent, greaterThan(hourHeight(tester) * 7));
      expect(weekOffset(tester), closeTo(hourHeight(tester) * 7, 0.5));
      await disposeCalendarPage(tester);
    });

    testWidgets('weekGrid_initialScroll_clampsWhenRangeIsInsufficient', (
      WidgetTester tester,
    ) async {
      final DateTime day = dayIn(10);
      await pumpCalendarPage(
        tester,
        repository: FakeCalendarRepository(<CalendarTask>[
          calendarTask('a', '任务', at(day, 9, 15), end: at(day, 10, 45)),
        ]),
        recorder: RecordingPageActions(),
        size: const Size(390, 844),
      );
      await openWeek(tester, day);

      final double maximum = tester
          .widget<SingleChildScrollView>(
            find.byKey(CalendarKeys.weekTimeScroll),
          )
          .controller!
          .position
          .maxScrollExtent;
      expect(maximum, lessThan(hourHeight(tester) * 7));
      expect(
        weekOffset(tester),
        closeTo(maximum, 0.5),
        reason: '滚动范围不足时停在最大合法偏移',
      );

      await disposeCalendarPage(tester);
    });

    testWidgets('weekGrid_initialScroll_usesVisibleSegment', (
      WidgetTester tester,
    ) async {
      final DateTime day = dayIn(10);
      await pumpCalendarPage(
        tester,
        repository: FakeCalendarRepository(<CalendarTask>[
          calendarTask('early', '早班', at(day, 5, 30), end: at(day, 6)),
        ]),
        recorder: RecordingPageActions(),
        size: const Size(390, 844),
      );
      await openWeek(tester, day);

      expect(
        weekOffset(tester),
        closeTo(hourHeight(tester) * 5, 0.5),
        reason: '05:30 开始的可见片段应使初始视口对齐 05:00',
      );

      await disposeCalendarPage(tester);
    });

    testWidgets('weekGrid_initialScroll_clipsCrossWeekTask', (
      WidgetTester tester,
    ) async {
      final DateTime monday = DateTime.utc(2026, 9, 14);
      await pumpCalendarPage(
        tester,
        repository: FakeCalendarRepository(<CalendarTask>[
          calendarTask(
            'cross',
            '跨周任务',
            DateTime.utc(2026, 9, 11, 20),
            end: at(monday, 9, 30),
          ),
        ]),
        recorder: RecordingPageActions(),
        size: const Size(390, 844),
      );
      await openWeek(tester, monday);

      expect(
        weekOffset(tester),
        0,
        reason: '按裁剪到本周一 00:00 的片段定位，不使用周外原始 20:00',
      );

      await disposeCalendarPage(tester);
    });
  });

  group('周视图纵向滚动与页面翻周', () {
    testWidgets('weekGrid_verticalScrollDoesNotChangeWeek', (
      WidgetTester tester,
    ) async {
      final DateTime day = dayIn(10);
      final List<DateTime> week = CalendarDateMath.weekDays(day);
      final FakeCalendarRepository repository = FakeCalendarRepository(
        <CalendarTask>[calendarTask('a', '任务', at(day, 9), end: at(day, 10))],
      );
      await pumpCalendarPage(
        tester,
        repository: repository,
        recorder: RecordingPageActions(),
        size: const Size(390, 844),
      );
      await openWeek(tester, day);
      tester
          .widget<SingleChildScrollView>(
            find.byKey(CalendarKeys.weekTimeScroll),
          )
          .controller!
          .jumpTo(0);
      await tester.pump();
      final int callsAfterOpen = repository.calls;
      final double offsetBefore = weekOffset(tester);

      await tester.drag(
        find.byKey(CalendarKeys.weekTimeScroll),
        const Offset(0, -300),
      );
      await settle(tester);

      expect(weekOffset(tester), greaterThan(offsetBefore));
      expect(repository.calls, callsAfterOpen, reason: '纵向滚动不重新读取日期范围');
      for (final DateTime value in week) {
        expect(find.byKey(CalendarKeys.weekDayHeader(value)), findsOneWidget);
      }
      expect(find.text(AppDate.month(monthStart)), findsNothing);

      await disposeCalendarPage(tester);
    });

    testWidgets('weekGrid_scrollsToAllTasksWithoutStackedOverlap', (
      WidgetTester tester,
    ) async {
      final DateTime day = dayIn(10);
      final RecordingPageActions recorder = RecordingPageActions();
      final List<CalendarTask> tasks = <CalendarTask>[
        for (final int hour in <int>[9, 13, 18, 23])
          calendarTask(
            'h$hour',
            '$hour 点任务',
            at(day, hour),
            end: at(day, hour, 30),
            status: TaskStatus.ongoing,
          ),
      ];
      await pumpCalendarPage(
        tester,
        repository: FakeCalendarRepository(tasks),
        recorder: recorder,
        size: const Size(390, 844),
      );
      await openWeek(tester, day);
      tester
          .widget<SingleChildScrollView>(
            find.byKey(CalendarKeys.weekTimeScroll),
          )
          .controller!
          .jumpTo(0);
      await tester.pump();

      final List<Rect> before = <Rect>[
        for (final CalendarTask task in tasks)
          tester.getRect(find.byKey(CalendarKeys.weekSegment(task.id, day))),
      ];
      for (int i = 0; i < before.length; i++) {
        for (int j = i + 1; j < before.length; j++) {
          expect(before[i].overlaps(before[j]), isFalse);
        }
      }

      final Finder late = find.byKey(CalendarKeys.weekSegment('h23', day));
      expect(
        tester.getRect(late).top,
        greaterThan(
          tester.getRect(find.byKey(CalendarKeys.weekTimeScroll)).bottom,
        ),
      );
      for (int index = 0; index < 3; index++) {
        await tester.drag(
          find.byKey(CalendarKeys.weekTimeScroll),
          const Offset(0, -1200),
        );
        await settle(tester);
      }
      final Rect viewport = tester.getRect(
        find.byKey(CalendarKeys.weekTimeScroll),
      );
      final Rect lateRect = tester.getRect(late);
      expect(lateRect.top, greaterThanOrEqualTo(viewport.top - 1));
      expect(lateRect.bottom, lessThanOrEqualTo(viewport.bottom + 1));

      await tester.tap(late);
      await settle(tester);
      expect(recorder.openedTaskIds, contains('h23'));

      await disposeCalendarPage(tester);
    });
  });

  group('任务块文字、语义与着色', () {
    testWidgets('weekGrid_wrapsNameWithinBlockBounds', (
      WidgetTester tester,
    ) async {
      final DateTime day = dayIn(10);
      final String longTitle = List<String>.filled(10, '很长的任务名称').join();
      await pumpCalendarPage(
        tester,
        repository: FakeCalendarRepository(<CalendarTask>[
          calendarTask('long', longTitle, at(day, 10), end: at(day, 12)),
        ]),
        recorder: RecordingPageActions(),
        size: const Size(390, 844),
      );
      await openWeek(tester, day);

      final Finder block = find.byKey(CalendarKeys.weekSegment('long', day));
      final Finder title = find
          .descendant(of: block, matching: find.byType(Text))
          .first;
      final Text widget = tester.widget<Text>(title);
      expect(widget.maxLines, greaterThan(1));
      expect(widget.softWrap, isTrue);
      expect(widget.overflow, TextOverflow.ellipsis);
      expect(
        find.descendant(of: block, matching: find.byType(OverflowText)),
        findsNothing,
      );
      final RenderParagraph paragraph = tester.renderObject<RenderParagraph>(
        title,
      );
      expect(paragraph.didExceedMaxLines, isTrue);

      final Rect blockRect = tester.getRect(block);
      final Rect textRect = tester.getRect(title);
      expect(textRect.left, greaterThanOrEqualTo(blockRect.left - 0.5));
      expect(textRect.right, lessThanOrEqualTo(blockRect.right + 0.5));
      expect(textRect.top, greaterThanOrEqualTo(blockRect.top - 0.5));
      expect(textRect.bottom, lessThanOrEqualTo(blockRect.bottom + 0.5));

      final SemanticsHandle handle = tester.ensureSemantics();
      final SemanticsNode semantics = tester.getSemantics(block);
      expect(semantics.label, contains(longTitle));
      handle.dispose();

      await disposeCalendarPage(tester);
    });

    testWidgets('weekGrid_wrapDoesNotMoveTimeGeometry', (
      WidgetTester tester,
    ) async {
      final DateTime day = dayIn(10);
      final String longTitle = List<String>.filled(10, '很长的任务名称').join();
      await pumpCalendarPage(
        tester,
        repository: FakeCalendarRepository(<CalendarTask>[
          calendarTask('long', longTitle, at(day, 9, 15), end: at(day, 10, 45)),
        ]),
        recorder: RecordingPageActions(),
        size: const Size(390, 844),
      );
      await openWeek(tester, day);

      final Finder block = find.byKey(
        CalendarKeys.weekTaskPiece('long', day, 9 * 60 + 15),
      );
      expect(block, findsOneWidget);
      final Rect longRect = tester.getRect(block);
      final Rect column = tester.getRect(
        find.byKey(CalendarKeys.weekDayColumn(day)),
      );
      final Finder title = find
          .descendant(of: block, matching: find.byType(Text))
          .first;
      final Rect textRect = tester.getRect(title);

      expect(longRect.width, closeTo(column.width - 1, 2));
      expect(column.left, lessThanOrEqualTo(longRect.left + 0.5));
      expect(longRect.right, lessThanOrEqualTo(column.right + 0.5));
      expect(longRect.height, closeTo(hourHeight(tester) * 1.5, 1));
      expect(textRect.left, greaterThanOrEqualTo(longRect.left - 0.5));
      expect(textRect.right, lessThanOrEqualTo(longRect.right + 0.5));
      expect(textRect.top, greaterThanOrEqualTo(longRect.top - 0.5));
      expect(textRect.bottom, lessThanOrEqualTo(longRect.bottom + 0.5));

      await disposeCalendarPage(tester);
    });

    testWidgets('weekBlock_showsNameOnly_statusInSemantics', (
      WidgetTester tester,
    ) async {
      final DateTime day = dayIn(10);
      final RecordingPageActions recorder = RecordingPageActions();
      await pumpCalendarPage(
        tester,
        repository: FakeCalendarRepository(<CalendarTask>[
          calendarTask(
            'a',
            '需求评审',
            at(day, 9, 15),
            end: at(day, 10, 45),
            status: TaskStatus.pendingReview,
          ),
        ]),
        recorder: recorder,
        size: const Size(390, 844),
      );
      await openWeek(tester, day);

      final Finder block = find.byKey(CalendarKeys.weekSegment('a', day));
      expect(
        find.descendant(of: block, matching: find.text('需求评审')),
        findsOneWidget,
      );
      expect(find.textContaining('待审核'), findsNothing);
      final SemanticsHandle handle = tester.ensureSemantics();
      final SemanticsNode semantics = tester.getSemantics(block);
      expect(semantics.label, contains('需求评审'));
      expect(semantics.label, contains('待审核'));
      expect(semantics.label, contains('2026.09.10 09:15'));
      expect(semantics.label, contains('2026.09.10 10:45'));
      handle.dispose();

      await tester.tap(block);
      await settle(tester);
      expect(recorder.openedTaskIds, <String>['a']);

      await disposeCalendarPage(tester);
    });

    testWidgets('weekBlock_usesLowSaturationTint', (WidgetTester tester) async {
      final DateTime day = dayIn(10);
      await pumpCalendarPage(
        tester,
        repository: FakeCalendarRepository(<CalendarTask>[
          calendarTask(
            'a',
            '任务',
            at(day, 9),
            end: at(day, 10),
            status: TaskStatus.ongoing,
          ),
        ]),
        recorder: RecordingPageActions(),
        size: const Size(390, 844),
      );
      await openWeek(tester, day);

      final Finder block = find.byKey(CalendarKeys.weekSegment('a', day));
      final BoxDecoration decoration =
          (tester
                  .widget<DecoratedBox>(
                    find
                        .descendant(
                          of: block,
                          matching: find.byType(DecoratedBox),
                        )
                        .first,
                  )
                  .decoration
              as BoxDecoration);
      expect(decoration.color, AppColors.light.taskTint(TaskStatus.ongoing));
      expect(decoration.color, isNot(AppPalette.skyLight));
      expect(decoration.border, isNull, reason: '泳道块只用浅色矩形填充');
      expect(decoration.borderRadius, isNull, reason: '泳道块不引用通用圆角');

      await disposeCalendarPage(tester);
    });

    testWidgets('taskTint_consistentAcrossCalendarViews', (
      WidgetTester tester,
    ) async {
      final DateTime day = dayIn(10);
      await pumpCalendarPage(
        tester,
        repository: FakeCalendarRepository(<CalendarTask>[
          calendarTask(
            'a',
            '任务',
            at(day, 9, 15),
            end: at(day, 10, 45),
            status: TaskStatus.ongoing,
          ),
        ]),
        recorder: RecordingPageActions(),
        size: const Size(390, 844),
      );
      final Color tint = AppColors.light.taskTint(TaskStatus.ongoing);
      expect(
        hasTint(tester, find.byKey(CalendarKeys.monthTaskBar('a', day)), tint),
        isTrue,
        reason: '月条使用同一低饱和状态色',
      );

      await openWeek(tester, day);
      expect(
        hasTint(tester, find.byKey(CalendarKeys.weekSegment('a', day)), tint),
        isTrue,
        reason: '周块使用同一低饱和状态色',
      );

      await tester.tap(find.byKey(CalendarKeys.weekDayHeader(day)));
      await settle(tester);
      expect(
        hasTint(tester, find.byKey(CalendarKeys.dayTaskItem('a')), tint),
        isTrue,
        reason: '日卡状态条使用同一低饱和状态色',
      );

      await disposeCalendarPage(tester);
    });
  });

  testWidgets('weekGrid_dateColumnOpensDay', (WidgetTester tester) async {
    final DateTime day = dayIn(10);
    await pumpCalendarPage(
      tester,
      repository: FakeCalendarRepository(<CalendarTask>[
        calendarTask('a', '任务', at(day, 9), end: at(day, 10)),
      ]),
      recorder: RecordingPageActions(),
      size: const Size(390, 844),
    );
    await openWeek(tester, day);

    await tester.tap(find.byKey(CalendarKeys.weekDayColumn(day)));
    await settle(tester);
    expect(find.byKey(CalendarKeys.dayList), findsOneWidget);
    expect(find.text(AppDate.day(day)), findsOneWidget);

    await disposeCalendarPage(tester);
  });

  testWidgets('weekGrid_nonTopVerticalDragScrollsWithoutRefresh', (
    WidgetTester tester,
  ) async {
    final DateTime day = dayIn(10);
    final FakeCalendarRepository repository = FakeCalendarRepository(
      <CalendarTask>[
        calendarTask('early', '早班', at(day, 5, 30), end: at(day, 6, 15)),
        calendarTask('later', '白天', at(day, 9, 15), end: at(day, 10, 45)),
      ],
    );
    await pumpCalendarPage(
      tester,
      repository: repository,
      recorder: RecordingPageActions(),
      size: const Size(390, 844),
    );
    await openWeek(tester, day);
    final int callsAfterOpen = repository.calls;

    final SingleChildScrollView scroll = tester.widget<SingleChildScrollView>(
      find.byKey(CalendarKeys.weekTimeScroll),
    );
    final double before = scroll.controller!.offset;
    expect(before, greaterThan(0));

    // 非顶部向下拖动：只回滚时间画布，不能触发刷新。
    await tester.drag(
      find.byKey(CalendarKeys.weekTimeScroll),
      const Offset(0, 160),
    );
    await settle(tester);
    expect(scroll.controller!.offset, lessThan(before));
    expect(repository.calls, callsAfterOpen, reason: '非顶部的纵向拖动只滚动，不触发下拉刷新');

    // 非顶部向上拖动：只继续滚动，不刷新、不翻周。
    final double middle = scroll.controller!.offset;
    await tester.drag(
      find.byKey(CalendarKeys.weekTimeScroll),
      const Offset(0, -120),
    );
    await settle(tester);
    expect(scroll.controller!.offset, greaterThan(middle));
    expect(repository.calls, callsAfterOpen);
    expect(find.byKey(CalendarKeys.weekDayHeader(day)), findsOneWidget);

    await disposeCalendarPage(tester);
  });

  testWidgets('weekGrid_pullToRefreshFromCanvasTop_refreshes', (
    WidgetTester tester,
  ) async {
    final DateTime day = dayIn(10);
    final FakeCalendarRepository repository = FakeCalendarRepository(
      <CalendarTask>[
        calendarTask('a', '任务', at(day, 9, 15), end: at(day, 10, 45)),
      ],
    );
    await pumpCalendarPage(
      tester,
      repository: repository,
      recorder: RecordingPageActions(),
      size: const Size(390, 844),
    );
    await openWeek(tester, day);
    final int callsBefore = repository.calls;

    // 时间画布回到顶部后继续下拉，仍交给现有 PullToRefresh。
    final SingleChildScrollView scroll = tester.widget<SingleChildScrollView>(
      find.byKey(CalendarKeys.weekTimeScroll),
    );
    scroll.controller!.jumpTo(0);
    await tester.pump();
    await tester.drag(
      find.byKey(CalendarKeys.weekTimeScroll),
      const Offset(0, 220),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();

    expect(
      repository.calls,
      greaterThan(callsBefore),
      reason: '画布顶部继续下拉必须触发页面刷新，而不是被内层滚动吞掉',
    );
    expect(find.byKey(CalendarKeys.weekDayHeader(day)), findsOneWidget);

    await disposeCalendarPage(tester);
  });

  testWidgets('weekGrid_initialScroll_doesNotReapplyOnRefresh', (
    WidgetTester tester,
  ) async {
    final DateTime day = dayIn(10);
    final FakeCalendarRepository repository = FakeCalendarRepository(
      <CalendarTask>[
        calendarTask('early', '早班', at(day, 5, 30), end: at(day, 6, 15)),
      ],
    );
    await pumpCalendarPage(
      tester,
      repository: repository,
      recorder: RecordingPageActions(),
      size: const Size(390, 844),
    );
    await openWeek(tester, day);

    final SingleChildScrollView scroll = tester.widget<SingleChildScrollView>(
      find.byKey(CalendarKeys.weekTimeScroll),
    );
    scroll.controller!.jumpTo(scroll.controller!.position.maxScrollExtent / 2);
    await tester.pump();
    final double before = scroll.controller!.offset;

    final RefreshHost host =
        tester.state(find.byType(PullToRefresh)) as RefreshHost;
    await host.triggerRefresh();
    await settle(tester);

    expect(scroll.controller!.offset, closeTo(before, 0.5));
    expect(
      scroll.controller!.offset,
      isNot(closeTo(hourHeight(tester) * 5, 1)),
      reason: '刷新不得把初始滚动位置重新套用一次',
    );

    await disposeCalendarPage(tester);
  });
}
