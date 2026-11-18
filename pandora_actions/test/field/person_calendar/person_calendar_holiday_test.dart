import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/field/features/calendar/calendar_metrics.dart';
import 'package:pandora_actions/field/features/holiday/holiday_models.dart';
import 'package:pandora_actions/field/features/holiday/holiday_store.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_entry.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_day_marker.dart';

import '../holiday/support.dart';
import 'support/person_calendar_support.dart';

Finder _marker(int day) =>
    find.byKey(ValueKey('person-calendar-day-marker-$day'));

Color? _markerDateColor(WidgetTester tester, int day) => tester
    .widget<Text>(
      find.descendant(of: _marker(day), matching: find.text('$day')),
    )
    .style
    ?.color;

BoxDecoration _markerDecoration(WidgetTester tester, int day) {
  final Finder decoration = find.descendant(
    of: _marker(day),
    matching: find.byType(DecoratedBox),
  );
  return tester.widget<DecoratedBox>(decoration).decoration! as BoxDecoration;
}

void main() {
  testWidgets('人员详情紧凑月历显示休/班，并保留日志填充与今天边框', (WidgetTester tester) async {
    final DateTime rest = DateTime.utc(2026, 10, 8);
    final DateTime makeup = DateTime.utc(2026, 10, 10);
    final DateTime weekend = DateTime.utc(2026, 10, 11);
    final DateTime today = targetToday;
    final store = HolidayCalendarStore(
      repository: FakeHolidayCalendarRepository(
        days: <DateTime, HolidayCalendarDay>{
          rest: holidayDay(rest, HolidayCalendarKind.holidayRest),
          makeup: holidayDay(makeup, HolidayCalendarKind.makeupWork),
          today: holidayDay(today, HolidayCalendarKind.holidayRest),
        },
      ),
    );
    addTearDown(store.dispose);
    await store.ensureRange(DateTime.utc(2026, 10), DateTime.utc(2026, 11));

    await pumpPersonCalendar(
      tester,
      tasks: targetTasks(),
      journals: FakePersonJournalRepository(
        months: <DateTime, List<JournalSummary>>{
          DateTime.utc(2026, 10): <JournalSummary>[
            targetJournal('j-today', today),
          ],
        },
      ),
      holidayCalendarStore: store,
    );

    expect(find.byKey(CalendarKeys.holidayBadge(rest)), findsOneWidget);
    expect(find.byKey(CalendarKeys.holidayBadge(makeup)), findsOneWidget);
    expect(find.byKey(CalendarKeys.holidayBadge(weekend)), findsNothing);
    expect(find.byKey(CalendarKeys.holidayBadge(today)), findsOneWidget);

    final JournalDayMarker marker = tester.widget<JournalDayMarker>(
      find.byKey(ValueKey('person-calendar-day-marker-15')),
    );
    expect(marker.hasJournal, isTrue);
    expect(marker.isToday, isTrue);
    expect(
      find.descendant(
        of: find.byKey(ValueKey('person-calendar-day-marker-15')),
        matching: find.byType(Container),
      ),
      findsNothing,
    );

    final AppColors colors = AppTheme.colors(tester.element(_marker(10)));
    // 与任务/首页/日志月历相同：补班周六和普通周日使用较淡主题周末色，
    // 工作日休息保持主文字色，周末色不被「休/班」状态覆盖。
    expect(_markerDateColor(tester, 10), colors.inkMuted);
    expect(_markerDateColor(tester, 11), colors.inkMuted);
    expect(_markerDateColor(tester, 8), colors.ink);
    final BoxDecoration todayDecoration = _markerDecoration(tester, 15);
    expect(todayDecoration.color, colors.mint);
    expect(todayDecoration.border, isNotNull);
    expect((todayDecoration.border! as Border).top.color, colors.ink);

    expect(tester.takeException(), isNull);
  });

  testWidgets('360x800 1.3 字号下人员紧凑月历徽标不溢出', (WidgetTester tester) async {
    final DateTime rest = DateTime.utc(2026, 10, 8);
    final store = HolidayCalendarStore(
      repository: FakeHolidayCalendarRepository(
        days: <DateTime, HolidayCalendarDay>{
          rest: holidayDay(rest, HolidayCalendarKind.holidayRest),
        },
      ),
    );
    addTearDown(store.dispose);
    await store.ensureRange(DateTime.utc(2026, 10), DateTime.utc(2026, 11));

    await pumpPersonCalendar(
      tester,
      tasks: targetTasks(),
      journals: FakePersonJournalRepository(),
      holidayCalendarStore: store,
      size: const Size(360, 800),
      scale: 1.3,
    );

    expect(find.byKey(CalendarKeys.holidayBadge(rest)), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('公共日历失败时人员月历、任务条与日志入口仍可用', (WidgetTester tester) async {
    final DateTime rest = DateTime.utc(2026, 10, 8);
    final store = HolidayCalendarStore(
      repository: FakeHolidayCalendarRepository(failure: StateError('offline')),
    );
    addTearDown(store.dispose);

    await pumpPersonCalendar(
      tester,
      tasks: targetTasks(),
      journals: FakePersonJournalRepository(
        months: <DateTime, List<JournalSummary>>{
          DateTime.utc(2026, 10): <JournalSummary>[
            targetJournal('j-today', targetToday),
          ],
        },
      ),
      holidayCalendarStore: store,
      onOpenJournal: (_) {},
    );

    expect(find.byKey(CalendarKeys.holidayBadge(rest)), findsNothing);
    expect(
      find.byKey(CalendarKeys.monthTaskBar('t-1', targetToday)),
      findsOneWidget,
    );
    expect(find.byKey(CalendarKeys.journalDay(targetToday)), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
