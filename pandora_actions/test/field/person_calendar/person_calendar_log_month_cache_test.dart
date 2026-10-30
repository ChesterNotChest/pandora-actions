import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/calendar/calendar_metrics.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_entry.dart';

import 'support/person_calendar_support.dart';

Future<void> switchWeek(WidgetTester tester) async {
  await tester.tap(
    find.byKey(const ValueKey<String>('person-calendar-mode-week')),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('weekSpanningMonthsLoadsBothAndCaches', (tester) async {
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
    await pumpPersonCalendar(tester, tasks: targetTasks(), journals: journals);
    expect(
      journals.calls.map((call) => call.month),
      contains(DateTime.utc(2026, 10)),
    );

    await switchWeek(tester);
    await tester.tap(find.byKey(CalendarKeys.previousMonth));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(CalendarKeys.previousMonth));
    await tester.pumpAndSettle();

    final List<DateTime> loaded = journals.calls
        .map((call) => call.month)
        .toList(growable: false);
    expect(loaded, contains(DateTime.utc(2026, 9)));
    expect(loaded, contains(DateTime.utc(2026, 10)));
    expect(
      loaded.where((DateTime month) => month == DateTime.utc(2026, 9)).length,
      1,
    );

    final int countBeforeReturn = journals.calls.length;
    await tester.tap(find.byKey(CalendarKeys.nextMonth));
    await tester.pumpAndSettle();
    expect(
      journals.calls.length,
      countBeforeReturn,
      reason: '跨月周两个月都命中缓存，切回不重复请求',
    );
  });
}
