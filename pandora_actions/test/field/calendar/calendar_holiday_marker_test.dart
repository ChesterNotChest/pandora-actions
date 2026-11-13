import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/field/features/calendar/calendar_continuous_month_view.dart';
import 'package:pandora_actions/field/features/calendar/calendar_controller.dart';
import 'package:pandora_actions/field/features/calendar/calendar_layout.dart';
import 'package:pandora_actions/field/features/calendar/calendar_metrics.dart';
import 'package:pandora_actions/field/features/calendar/calendar_month_view.dart';
import 'package:pandora_actions/field/features/holiday/holiday_models.dart';

const Color _weekendColor = Color(0xFFFF0000);
const Color _adjacentWeekendColor = Color(0xFFFF9900);

MonthWeekBands _emptyBands(DateTime weekStart) => MonthWeekBands(
  weekIndex: 0,
  weekStart: weekStart,
  segments: const <MonthBandSegment>[],
  hiddenCounts: const <DateTime, int>{},
  laneCount: 3,
);

Future<void> _pump(
  WidgetTester tester, {
  required CalendarHolidayMark? Function(DateTime day) holidayMarkFor,
  double textScale = 1,
  Size size = const Size(500, 900),
  bool defaultWeekendColors = false,
  Brightness brightness = Brightness.light,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final DateTime month = DateTime.utc(2026, 10);
  await tester.pumpWidget(
    MaterialApp(
      theme: brightness == Brightness.dark
          ? AppTheme.dark()
          : AppTheme.fieldLight(),
      home: MediaQuery(
        data: MediaQueryData(
          size: size,
          textScaler: TextScaler.linear(textScale),
        ),
        child: Scaffold(
          body: CalendarContinuousMonthView(
            anchorMonth: month,
            visibleMonth: month,
            today: DateTime.utc(2026, 10, 15),
            selectedDay: DateTime.utc(2026, 10, 15),
            weekBands: _emptyBands,
            phase: CalendarPagePhase.ready,
            failure: null,
            truncated: false,
            onOpenWeek: (_) {},
            onVisibleMonthChanged: (_) {},
            onVisibleRangeChanged: (_, _) {},
            onRetry: () {},
            holidayMarkFor: holidayMarkFor,
            weekGeometry: CalendarWeekGeometry(
              weekHeight: 132,
              topPadding: 2,
              dateRowHeight: 36,
              markerDiameter: 32,
              dateFontSize: 16,
              dateBaseline: 26,
              dateColor: Color(0xFF000000),
              adjacentDateColor: Color(0xFF888888),
              weekendDateColor: defaultWeekendColors ? null : _weekendColor,
              adjacentWeekendDateColor: defaultWeekendColors
                  ? null
                  : _adjacentWeekendColor,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

Finder _cell(DateTime day) => find.byKey(CalendarKeys.dayCell(day));

Color? _dateColor(WidgetTester tester, DateTime day) {
  final Finder text = find.descendant(
    of: _cell(day),
    matching: find.text('${day.day}'),
  );
  return tester.widget<Text>(text).style?.color;
}

CalendarHolidayMark? _visualHolidayMark(DateTime day) {
  if (day == DateTime.utc(2026, 10, 1)) return CalendarHolidayMark.rest;
  if (day == DateTime.utc(2026, 10, 10)) return CalendarHolidayMark.work;
  return null;
}

void _expectBadgeVisuals(WidgetTester tester) {
  final DateTime rest = DateTime.utc(2026, 10, 1);
  final DateTime work = DateTime.utc(2026, 10, 10);
  final BuildContext context = tester.element(
    find.byType(CalendarContinuousMonthView),
  );
  final AppColors colors = AppTheme.colors(context);

  final Finder restBadge = find.byKey(CalendarKeys.holidayBadge(rest));
  final Text restText = tester.widget<Text>(
    find.descendant(of: restBadge, matching: find.text('休')),
  );
  expect(restText.style?.color, colors.danger);
  expect(
    find.descendant(of: restBadge, matching: find.byType(Container)),
    findsNothing,
  );
  expect(
    find.descendant(of: restBadge, matching: find.byType(DecoratedBox)),
    findsNothing,
  );

  final Finder workBadge = find.byKey(CalendarKeys.holidayBadge(work));
  final Text workText = tester.widget<Text>(
    find.descendant(of: workBadge, matching: find.text('班')),
  );
  expect(workText.style?.color, Colors.white);
  final Finder circle = find.descendant(
    of: workBadge,
    matching: find.byType(Container),
  );
  expect(circle, findsOneWidget);
  final BoxDecoration decoration =
      tester.widget<Container>(circle).decoration! as BoxDecoration;
  expect(decoration.color, colors.danger);
  expect(decoration.shape, BoxShape.circle);
  expect(decoration.border, isNull);
  expect(tester.takeException(), isNull);
}

void main() {
  testWidgets('自定义几何未指定周末色时仍与工作日区分', (WidgetTester tester) async {
    await _pump(
      tester,
      holidayMarkFor: (_) => null,
      defaultWeekendColors: true,
    );
    expect(
      _dateColor(tester, DateTime.utc(2026, 10, 10)),
      isNot(_dateColor(tester, DateTime.utc(2026, 10, 12))),
    );
  });

  testWidgets('仅公告休息/补班显示休/班，普通周末与未知不显示', (WidgetTester tester) async {
    final DateTime rest = DateTime.utc(2026, 10, 1);
    final DateTime work = DateTime.utc(2026, 10, 10);
    final DateTime weekend = DateTime.utc(2026, 10, 11);
    final DateTime regular = DateTime.utc(2026, 10, 12);
    final DateTime unknown = DateTime.utc(2026, 10, 13);
    await _pump(
      tester,
      holidayMarkFor: (DateTime day) {
        if (day == rest) return CalendarHolidayMark.rest;
        if (day == work) return CalendarHolidayMark.work;
        return null;
      },
    );

    expect(find.byKey(CalendarKeys.holidayBadge(rest)), findsOneWidget);
    expect(find.text('休'), findsOneWidget);
    expect(find.byKey(CalendarKeys.holidayBadge(work)), findsOneWidget);
    expect(find.text('班'), findsOneWidget);
    for (final DateTime day in <DateTime>[weekend, regular, unknown]) {
      expect(find.byKey(CalendarKeys.holidayBadge(day)), findsNothing);
    }
  });

  testWidgets('浅色主题徽标：休为纯红字，班为实心红圆白字', (WidgetTester tester) async {
    await _pump(tester, holidayMarkFor: _visualHolidayMark);
    _expectBadgeVisuals(tester);
  });

  testWidgets('深色主题徽标：班仍为固定白字，休仍为红字', (WidgetTester tester) async {
    await _pump(
      tester,
      brightness: Brightness.dark,
      holidayMarkFor: _visualHolidayMark,
    );
    final BuildContext context = tester.element(
      find.byType(CalendarContinuousMonthView),
    );
    // 深色主题的 onError 本身是深色；固定白字必须与它不同，才能证明这轮修复
    // 不是碰巧依赖主题的 onError 值。
    expect(Theme.of(context).colorScheme.onError, isNot(Colors.white));
    _expectBadgeVisuals(tester);
  });

  testWidgets('周末颜色只由星期决定，补班不休覆盖；工作日休息保持工作日颜色', (WidgetTester tester) async {
    final DateTime weekdayHoliday = DateTime.utc(2026, 10, 1);
    final DateTime saturdayMakeup = DateTime.utc(2026, 10, 10);
    final DateTime sundayWeekend = DateTime.utc(2026, 10, 11);
    final DateTime monday = DateTime.utc(2026, 10, 12);
    await _pump(
      tester,
      holidayMarkFor: (DateTime day) {
        if (day == weekdayHoliday) return CalendarHolidayMark.rest;
        if (day == saturdayMakeup) return CalendarHolidayMark.work;
        return null;
      },
    );

    expect(_dateColor(tester, weekdayHoliday), const Color(0xFF000000));
    expect(_dateColor(tester, saturdayMakeup), _weekendColor);
    expect(_dateColor(tester, sundayWeekend), _weekendColor);
    expect(_dateColor(tester, monday), const Color(0xFF000000));
  });

  testWidgets('徽标提供稳定 Key 且不改变周行高度', (WidgetTester tester) async {
    final DateTime rest = DateTime.utc(2026, 10, 1);
    await _pump(
      tester,
      holidayMarkFor: (DateTime day) =>
          day == rest ? CalendarHolidayMark.rest : null,
    );

    final Finder row = find.byWidgetPredicate(
      (Widget widget) =>
          widget is CalendarMonthWeekRow &&
          widget.days.first == DateTime.utc(2026, 9, 28),
    );
    expect(tester.getSize(row).height, 132);
    expect(find.byKey(CalendarKeys.holidayBadge(rest)), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('徽标进入日期格语义，不作为独立按钮重复朗读', (WidgetTester tester) async {
    final SemanticsHandle semantics = tester.ensureSemantics();
    final DateTime rest = DateTime.utc(2026, 10, 1);
    await _pump(
      tester,
      holidayMarkFor: (DateTime day) =>
          day == rest ? CalendarHolidayMark.rest : null,
    );

    expect(find.bySemanticsLabel(RegExp('休息日')), findsWidgets);
    expect(find.bySemanticsLabel(RegExp(r'^休$')), findsNothing);
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });

  testWidgets('360x800 1.3 字号下徽标不溢出，周末颜色仍可读', (WidgetTester tester) async {
    final DateTime holiday = DateTime.utc(2026, 10, 1);
    final DateTime makeup = DateTime.utc(2026, 10, 10);
    await _pump(
      tester,
      size: const Size(360, 800),
      textScale: 1.3,
      holidayMarkFor: (DateTime day) {
        if (day == holiday) return CalendarHolidayMark.rest;
        if (day == makeup) return CalendarHolidayMark.work;
        return null;
      },
    );
    for (final DateTime day in <DateTime>[holiday, makeup]) {
      final Finder badge = find.byKey(CalendarKeys.holidayBadge(day));
      expect(badge, findsOneWidget);
      final Rect badgeRect = tester.getRect(badge);
      final Rect cellRect = tester.getRect(
        find.byKey(CalendarKeys.dayCell(day)),
      );
      const double epsilon = 0.01;
      expect(badgeRect.left, greaterThanOrEqualTo(cellRect.left - epsilon));
      expect(badgeRect.top, greaterThanOrEqualTo(cellRect.top - epsilon));
      expect(badgeRect.right, lessThanOrEqualTo(cellRect.right + epsilon));
      expect(badgeRect.bottom, lessThanOrEqualTo(cellRect.bottom + epsilon));
    }
    expect(tester.takeException(), isNull);
  });
}
