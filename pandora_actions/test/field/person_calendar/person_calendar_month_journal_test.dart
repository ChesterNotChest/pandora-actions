import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/calendar/calendar_metrics.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_entry.dart';

import 'support/person_calendar_support.dart';

Future<void> switchMode(WidgetTester tester, String mode) async {
  await tester.tap(find.byKey(ValueKey<String>('person-calendar-mode-$mode')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('selectedDayMonthListAndMondayStatsKeepSeparateLabels', (
    tester,
  ) async {
    final FakePersonJournalRepository journals = FakePersonJournalRepository(
      months: <DateTime, List<JournalSummary>>{
        DateTime.utc(2026, 9): <JournalSummary>[
          targetJournal('j-sep', DateTime.utc(2026, 9, 30)),
        ],
        DateTime.utc(2026, 10): <JournalSummary>[
          targetJournal('j-oct', DateTime.utc(2026, 10, 1)),
        ],
      },
    );
    await pumpPersonCalendar(tester, tasks: targetTasks(), journals: journals);
    await revealPersonCalendarDay(
      tester,
      DateTime.utc(2026, 10, 1),
      forward: false,
    );
    await tester.tap(
      find.byKey(CalendarKeys.dayCell(DateTime.utc(2026, 10, 1))),
    );
    await tester.pumpAndSettle();
    await switchMode(tester, 'week');

    expect(
      tester.widget<Text>(find.byKey(const Key('person-contact-month'))).data,
      '2026年9月 · 完成率',
      reason: '周统计月按周一 2026-09-28',
    );
    expect(find.text('2026年10月 · 日志'), findsOneWidget);
    expect(find.text('2026年9月 · 日志'), findsNothing);
    expect(
      journals.calls.map((call) => call.month).toSet(),
      containsAll(<DateTime>{DateTime.utc(2026, 9), DateTime.utc(2026, 10)}),
    );
  });

  testWidgets('monthJournalListOpensReadOnlyFullTextAndUsesCachedSummaries', (
    tester,
  ) async {
    final List<String> opened = <String>[];
    final FakePersonJournalRepository journals = FakePersonJournalRepository(
      months: <DateTime, List<JournalSummary>>{
        DateTime.utc(2026, 10): <JournalSummary>[
          targetJournal('j-15', targetToday, preview: '今天已完成。'),
        ],
      },
    );
    await pumpPersonCalendar(
      tester,
      tasks: targetTasks(),
      journals: journals,
      onOpenJournal: opened.add,
    );
    expect(find.text('1 天'), findsOneWidget);
    expect(find.text('今天已完成。'), findsOneWidget);
    final int initialCalls = journals.calls.length;
    await tester.tap(
      find.byKey(const ValueKey<String>('person-calendar-journal-row-j-15')),
    );
    await tester.pumpAndSettle();
    expect(opened, <String>['j-15']);
    expect(journals.calls, hasLength(initialCalls));
    expect(find.text('修改日志'), findsNothing);
  });

  testWidgets('monthJournalListShowsTrueEmptyWithoutNewApi', (tester) async {
    final FakePersonJournalRepository journals = FakePersonJournalRepository(
      months: <DateTime, List<JournalSummary>>{
        DateTime.utc(2026, 10): <JournalSummary>[],
      },
    );
    await pumpPersonCalendar(tester, tasks: targetTasks(), journals: journals);
    expect(find.text('2026年10月 · 日志'), findsOneWidget);
    expect(find.text('0 天'), findsOneWidget);
    expect(find.text('本月暂无已保存日志'), findsOneWidget);
    expect(
      journals.calls.map((call) => call.month),
      contains(DateTime.utc(2026, 10)),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'monthJournalListCountsUniqueSavedBusinessDatesAndDoesNotRequestNewApi',
    (tester) async {
      final FakePersonJournalRepository journals = FakePersonJournalRepository(
        months: <DateTime, List<JournalSummary>>{
          DateTime.utc(2026, 10): <JournalSummary>[
            targetJournal('j-15-a', targetToday, preview: '同一天 A'),
            targetJournal('j-15-b', targetToday, preview: '同一天 B'),
            targetJournal('j-16', DateTime.utc(2026, 10, 16), preview: '次日'),
          ],
        },
      );
      await pumpPersonCalendar(
        tester,
        tasks: targetTasks(),
        journals: journals,
        onOpenJournal: (_) {},
      );
      expect(find.text('2 天'), findsOneWidget);
      expect(find.text('同一天 A'), findsOneWidget);
      expect(find.text('同一天 B'), findsNothing);
      final int initialCalls = journals.calls.length;
      expect(
        journals.calls.map((call) => call.month),
        contains(DateTime.utc(2026, 10)),
      );

      await switchMode(tester, 'week');
      await switchMode(tester, 'day');
      await switchMode(tester, 'month');
      expect(journals.calls, hasLength(initialCalls));
      expect(find.text('2 天'), findsOneWidget);
    },
  );
}
