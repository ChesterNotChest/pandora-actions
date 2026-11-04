import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/field/features/calendar/calendar_continuous_month_view.dart';
import 'package:pandora_actions/field/features/calendar/calendar_controller.dart';
import 'package:pandora_actions/field/features/calendar/calendar_layout.dart';
import 'package:pandora_actions/field/features/calendar/calendar_metrics.dart';
import 'package:pandora_actions/field/features/calendar/calendar_month_view.dart';

MonthWeekBands _emptyBands(DateTime weekStart) => MonthWeekBands(
  weekIndex: 0,
  weekStart: weekStart,
  segments: const <MonthBandSegment>[],
  hiddenCounts: const <DateTime, int>{},
  laneCount: 3,
);

Future<void> _pumpCalendar(
  WidgetTester tester, {
  bool compact = false,
  CalendarWeekGeometry? geometry,
  Widget? weekdayHeader,
}) async {
  final DateTime month = DateTime.utc(2026, 11);
  tester.view.physicalSize = const Size(390, 500);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.fieldLight(),
      home: Scaffold(
        body: CalendarContinuousMonthView(
          anchorMonth: month,
          visibleMonth: month,
          today: DateTime.utc(2026, 11, 5),
          selectedDay: DateTime.utc(2026, 11, 5),
          weekBands: _emptyBands,
          phase: CalendarPagePhase.ready,
          failure: null,
          truncated: false,
          compact: compact,
          onOpenWeek: (_) {},
          onVisibleMonthChanged: (_) {},
          onVisibleRangeChanged: (_, _) {},
          onRetry: () {},
          weekGeometry: geometry,
          weekdayHeader: weekdayHeader,
        ),
      ),
    ),
  );
  await tester.pump();
}

Finder _rowFor(DateTime firstDay) => find.byWidgetPredicate(
  (Widget widget) =>
      widget is CalendarMonthWeekRow && widget.days.first == firstDay,
);

void main() {
  testWidgets('任务月历默认 3 lane 最小周高 120，人员紧凑周高 88', (WidgetTester tester) async {
    await _pumpCalendar(tester);
    final BuildContext context = tester.element(
      find.byType(CalendarContinuousMonthView),
    );
    expect(CalendarMetrics.monthWeekHeight(context), 120);
    expect(CalendarMetrics.monthWeekHeight(context, laneCount: 2), 96);
    expect(CalendarMetrics.monthDateRowHeight(context), 28);
    expect(CalendarMetrics.compactMonthWeekHeight(context), 88);
    expect(CalendarMetrics.compactMonthDateRowHeight(context), 22);
  });

  testWidgets('未传几何覆盖时任务与人员月历周高和日期圆保持原值', (WidgetTester tester) async {
    await _pumpCalendar(tester);
    final Finder defaultRow = _rowFor(DateTime.utc(2026, 11, 2));
    expect(tester.getSize(defaultRow).height, 120);
    final Finder day = find.descendant(
      of: defaultRow,
      matching: find.text('2'),
    );
    final Finder marker = find
        .ancestor(of: day, matching: find.byType(Container))
        .first;
    expect(tester.getSize(marker), const Size(28, 28));

    await _pumpCalendar(tester, compact: true);
    final Finder compactRow = _rowFor(DateTime.utc(2026, 11, 2));
    expect(tester.getSize(compactRow).height, 88);
    final Finder compactDay = find.descendant(
      of: compactRow,
      matching: find.text('2'),
    );
    final Finder compactMarker = find
        .ancestor(of: compactDay, matching: find.byType(Container))
        .first;
    expect(tester.getSize(compactMarker), const Size(22, 22));
    expect(tester.takeException(), isNull);
  });

  testWidgets('显式几何覆盖只影响传入的每日事项视图', (WidgetTester tester) async {
    await _pumpCalendar(
      tester,
      geometry: const CalendarWeekGeometry(
        weekHeight: 132,
        topPadding: 2,
        dateRowHeight: 36,
        markerDiameter: 32,
        dateFontSize: 16,
        dateBaseline: 26,
      ),
      weekdayHeader: const SizedBox(
        height: 40,
        child: Center(child: Text('自定义星期')),
      ),
    );
    expect(find.text('自定义星期'), findsOneWidget);
    final Finder row = _rowFor(DateTime.utc(2026, 11, 2));
    expect(tester.getSize(row).height, 132);
    expect(tester.getSize(row).height, isNot(120));
    expect(tester.takeException(), isNull);
  });
}
