import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/field/features/calendar/calendar_metrics.dart';
import 'package:pandora_actions/field/features/calendar/calendar_month_view.dart';
import 'package:pandora_actions/field/features/daily_plans/daily_plan_models.dart';
import 'package:pandora_actions/field/features/holiday/holiday_models.dart';
import 'package:pandora_actions/field/features/holiday/holiday_store.dart';

import '../holiday/support.dart';
import 'page_support.dart';
import 'support.dart';

Finder _row(DateTime firstDay) => find.byWidgetPredicate(
  (Widget widget) =>
      widget is CalendarMonthWeekRow && widget.days.first == firstDay,
);

Finder _date(DateTime day) => find.descendant(
  of: _row(DateTime.utc(2026, 11, 2)),
  matching: find.text('${day.day}'),
);

Color? _dateColor(WidgetTester tester, DateTime day) =>
    tester.widget<Text>(_date(day)).style?.color;

void main() {
  testWidgets('首页每日事项日期格显示休/班且不挤掉两条事项与+n', (WidgetTester tester) async {
    final DateTime rest = DateTime.utc(2026, 11, 5);
    final DateTime makeup = DateTime.utc(2026, 11, 7);
    final FakeDailyPlansRepository plans = FakeDailyPlansRepository(
      plans: <DailyPlan>[
        testPlan(1, DateTime.utc(2026, 11, 5, 9), content: '第一条'),
        testPlan(2, DateTime.utc(2026, 11, 5, 10), content: '第二条'),
        testPlan(3, DateTime.utc(2026, 11, 5, 11), content: '第三条'),
      ],
    );
    final store = HolidayCalendarStore(
      repository: FakeHolidayCalendarRepository(
        days: <DateTime, HolidayCalendarDay>{
          rest: holidayDay(rest, HolidayCalendarKind.holidayRest),
          makeup: holidayDay(makeup, HolidayCalendarKind.makeupWork),
        },
      ),
    );
    addTearDown(store.dispose);
    await store.ensureRange(DateTime.utc(2026, 10), DateTime.utc(2026, 12));

    await pumpDailySection(
      tester,
      repository: plans,
      holidayCalendarStore: store,
    );

    expect(find.byKey(DailyPlansKeys.bar(1)), findsOneWidget);
    expect(find.byKey(DailyPlansKeys.bar(2)), findsOneWidget);
    expect(find.byKey(DailyPlansKeys.bar(3)), findsNothing);
    expect(find.text('+1'), findsOneWidget);
    expect(find.byKey(CalendarKeys.holidayBadge(rest)), findsOneWidget);
    expect(find.text('休'), findsOneWidget);
    expect(find.byKey(CalendarKeys.holidayBadge(makeup)), findsOneWidget);
    expect(find.text('班'), findsOneWidget);
    expect(
      find.byKey(CalendarKeys.holidayBadge(DateTime.utc(2026, 11, 8))),
      findsNothing,
    );
    expect(tester.getSize(_row(DateTime.utc(2026, 11, 2))).height, 132);
  });

  testWidgets('补班周六仍使用较淡周末颜色，普通周五保持主文字色', (WidgetTester tester) async {
    final DateTime makeup = DateTime.utc(2026, 11, 7);
    final DateTime friday = DateTime.utc(2026, 11, 6);
    final store = HolidayCalendarStore(
      repository: FakeHolidayCalendarRepository(
        days: <DateTime, HolidayCalendarDay>{
          makeup: holidayDay(makeup, HolidayCalendarKind.makeupWork),
        },
      ),
    );
    addTearDown(store.dispose);
    await store.ensureRange(DateTime.utc(2026, 10), DateTime.utc(2026, 12));

    await pumpDailySection(tester, holidayCalendarStore: store);

    expect(_dateColor(tester, makeup), HomePalette.light.inkMuted);
    expect(_dateColor(tester, friday), HomePalette.light.ink);
    expect(find.byKey(CalendarKeys.holidayBadge(makeup)), findsOneWidget);
  });

  testWidgets('公共日历失败时首页每日事项仍显示，无标记', (WidgetTester tester) async {
    final DateTime rest = DateTime.utc(2026, 11, 5);
    final store = HolidayCalendarStore(
      repository: FakeHolidayCalendarRepository(failure: StateError('offline')),
    );
    addTearDown(store.dispose);

    await pumpDailySection(tester, holidayCalendarStore: store);

    expect(find.byKey(CalendarKeys.holidayBadge(rest)), findsNothing);
    expect(find.byKey(DailyPlansKeys.calendar), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
