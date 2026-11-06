import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/calendar/calendar_metrics.dart';
import 'package:pandora_actions/field/features/calendar/calendar_models.dart';
import 'package:pandora_actions/field/features/holiday/holiday_models.dart';
import 'package:pandora_actions/field/features/holiday/holiday_store.dart';

import '../holiday/support.dart';
import 'calendar_test_support.dart';

void main() {
  testWidgets('员工端任务月视图显示休/班，任务条仍在', (WidgetTester tester) async {
    final DateTime rest = DateTime.utc(2026, 9, 15);
    final DateTime makeup = DateTime.utc(2026, 9, 19);
    final DateTime weekend = DateTime.utc(2026, 9, 20);
    final FakeCalendarRepository tasks = FakeCalendarRepository(<CalendarTask>[
      calendarTask('t1', '任务一', DateTime.utc(2026, 9, 15, 1)),
    ]);
    final store = HolidayCalendarStore(
      repository: FakeHolidayCalendarRepository(
        days: <DateTime, HolidayCalendarDay>{
          rest: holidayDay(rest, HolidayCalendarKind.holidayRest),
          makeup: holidayDay(makeup, HolidayCalendarKind.makeupWork),
        },
      ),
    );
    addTearDown(store.dispose);
    await store.ensureRange(DateTime.utc(2026, 9), DateTime.utc(2026, 10));

    await pumpCalendarPage(
      tester,
      repository: tasks,
      holidayCalendarStore: store,
    );

    expect(find.byKey(CalendarKeys.holidayBadge(rest)), findsOneWidget);
    expect(find.byKey(CalendarKeys.holidayBadge(makeup)), findsOneWidget);
    expect(find.byKey(CalendarKeys.holidayBadge(weekend)), findsNothing);
    expect(find.byKey(CalendarKeys.monthTaskBar('t1', rest)), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('公共日历失败时员工端月视图仍显示任务且无标记', (WidgetTester tester) async {
    final DateTime rest = DateTime.utc(2026, 9, 15);
    final FakeCalendarRepository tasks = FakeCalendarRepository(<CalendarTask>[
      calendarTask('t1', '任务一', DateTime.utc(2026, 9, 15, 1)),
    ]);
    final store = HolidayCalendarStore(
      repository: FakeHolidayCalendarRepository(failure: StateError('offline')),
    );
    addTearDown(store.dispose);

    await pumpCalendarPage(
      tester,
      repository: tasks,
      holidayCalendarStore: store,
    );

    expect(find.byKey(CalendarKeys.holidayBadge(rest)), findsNothing);
    expect(find.byKey(CalendarKeys.monthTaskBar('t1', rest)), findsOneWidget);
    expect(find.text('任务一'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('跨月连续滚动后新月份日期按实际日期显示标记', (WidgetTester tester) async {
    final DateTime octoberRest = DateTime.utc(2026, 10, 1);
    final store = HolidayCalendarStore(
      repository: FakeHolidayCalendarRepository(
        days: <DateTime, HolidayCalendarDay>{
          octoberRest: holidayDay(octoberRest, HolidayCalendarKind.holidayRest),
        },
      ),
    );
    addTearDown(store.dispose);

    await pumpCalendarPage(
      tester,
      repository: FakeCalendarRepository(),
      holidayCalendarStore: store,
    );
    await tester.drag(
      find.byKey(CalendarKeys.monthGrid),
      const Offset(0, -250),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(CalendarKeys.holidayBadge(octoberRest)), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
