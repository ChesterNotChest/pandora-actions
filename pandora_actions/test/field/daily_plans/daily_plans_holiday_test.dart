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
  testWidgets('返回每日事项时重读已过期节假日标记', (tester) async {
    final DateTime day = DateTime.utc(2026, 11, 5);
    DateTime now = DateTime.utc(2026, 11, 1);
    final repository = FakeHolidayCalendarRepository();
    final store = HolidayCalendarStore(
      repository: repository,
      clock: () => now,
    );
    final visibility = ValueNotifier<bool>(true);
    addTearDown(store.dispose);
    addTearDown(visibility.dispose);
    await pumpDailySection(
      tester,
      holidayCalendarStore: store,
      visibility: visibility,
    );
    expect(find.byKey(CalendarKeys.holidayBadge(day)), findsNothing);
    final int before = repository.reads.length;
    repository.days[day] = holidayDay(day, HolidayCalendarKind.holidayRest);
    now = now.add(const Duration(hours: 2));
    visibility.value = false;
    await tester.pump();
    visibility.value = true;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(repository.reads.length, greaterThan(before));
    expect(find.byKey(CalendarKeys.holidayBadge(day)), findsOneWidget);
  });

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
    // 周末色由星期决定：工作日休息仍是主文字色，普通周日也较淡。
    expect(_dateColor(tester, rest), HomePalette.light.ink);
    expect(
      _dateColor(tester, DateTime.utc(2026, 11, 8)),
      HomePalette.light.inkMuted,
    );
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

    final DateTime sunday = DateTime.utc(2026, 11, 8);
    expect(_dateColor(tester, makeup), HomePalette.light.inkMuted);
    expect(_dateColor(tester, sunday), HomePalette.light.inkMuted);
    expect(_dateColor(tester, friday), HomePalette.light.ink);
    expect(find.byKey(CalendarKeys.holidayBadge(makeup)), findsOneWidget);
  });

  testWidgets('公共日历失败时首页每日事项仍显示，无标记', (WidgetTester tester) async {
    final DateTime rest = DateTime.utc(2026, 11, 5);
    final FakeDailyPlansRepository plans = FakeDailyPlansRepository(
      plans: <DailyPlan>[
        testPlan(1, DateTime.utc(2026, 11, 5, 9), content: '第一条'),
        testPlan(2, DateTime.utc(2026, 11, 5, 10), content: '第二条'),
        testPlan(3, DateTime.utc(2026, 11, 5, 11), content: '第三条'),
      ],
    );
    final store = HolidayCalendarStore(
      repository: FakeHolidayCalendarRepository(failure: StateError('offline')),
    );
    addTearDown(store.dispose);

    await pumpDailySection(
      tester,
      repository: plans,
      holidayCalendarStore: store,
    );

    expect(find.byKey(CalendarKeys.holidayBadge(rest)), findsNothing);
    expect(find.byKey(DailyPlansKeys.calendar), findsOneWidget);
    expect(find.byKey(DailyPlansKeys.bar(1)), findsOneWidget);
    expect(find.byKey(DailyPlansKeys.bar(2)), findsOneWidget);
    expect(find.byKey(DailyPlansKeys.bar(3)), findsNothing);
    expect(find.text('+1'), findsOneWidget);
    expect(find.text('第一条'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
