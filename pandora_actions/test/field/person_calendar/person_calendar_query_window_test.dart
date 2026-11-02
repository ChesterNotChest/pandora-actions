import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/calendar/calendar_metrics.dart';
import 'package:pandora_actions/field/features/calendar/calendar_models.dart';
import 'package:pandora_actions/field/features/calendar/calendar_week_view.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_entry.dart';

import '../calendar/calendar_test_support.dart';
import 'support/person_calendar_support.dart';

Future<void> switchMode(WidgetTester tester, String mode) async {
  await tester.tap(find.byKey(ValueKey<String>('person-calendar-mode-$mode')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('dayWeekMonthUseCorrectTaskAndLogRanges', (tester) async {
    final FakeCalendarRepository tasks = targetTasks();
    final FakePersonJournalRepository journals = FakePersonJournalRepository(
      months: <DateTime, List<JournalSummary>>{
        DateTime.utc(2026, 9): <JournalSummary>[
          targetJournal('j-sep', DateTime.utc(2026, 9, 29)),
        ],
        DateTime.utc(2026, 10): <JournalSummary>[
          targetJournal('j-oct', targetToday),
        ],
      },
    );
    final FakePersonOverviewRepository overview =
        FakePersonOverviewRepository();
    await pumpPersonCalendar(
      tester,
      tasks: tasks,
      journals: journals,
      overview: overview,
    );

    expect(overview.calls.last.month, DateTime.utc(2026, 10));
    expect(
      journals.calls.map((call) => call.month),
      contains(DateTime.utc(2026, 10)),
    );

    await switchMode(tester, 'week');
    expect(find.byType(CalendarWeekView), findsOneWidget);
    expect(overview.calls.last.month, DateTime.utc(2026, 10));
    final CalendarQuery weekQuery = tasks.queries.last;
    expect(weekQuery.start, DateTime.utc(2026, 10, 12));
    expect(weekQuery.end, DateTime.utc(2026, 10, 18));

    await switchMode(tester, 'day');
    expect(overview.calls.last.month, DateTime.utc(2026, 10));
    final CalendarQuery dayQuery = tasks.queries.last;
    expect(dayQuery.start, DateTime.utc(2026, 10, 15));
    expect(dayQuery.end, DateTime.utc(2026, 10, 15));

    await switchMode(tester, 'week');
    await tester.tap(find.byKey(CalendarKeys.previousMonth));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(CalendarKeys.previousMonth));
    await tester.pumpAndSettle();
    expect(find.byType(CalendarWeekView), findsOneWidget);
    expect(
      journals.calls.map((call) => call.month).toSet(),
      containsAll(<DateTime>[DateTime.utc(2026, 9), DateTime.utc(2026, 10)]),
    );
    expect(overview.calls.last.month, DateTime.utc(2026, 9));
  });
}
