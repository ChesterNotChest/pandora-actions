import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/ui/task_status.dart';
import 'package:pandora_actions/field/features/calendar/calendar_metrics.dart';
import 'package:pandora_actions/field/features/calendar/calendar_models.dart';
import 'package:pandora_actions/field/features/calendar/calendar_month_view.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_entry.dart';
import 'package:pandora_actions/field/features/calendar/calendar_week_view.dart';

import '../calendar/calendar_test_support.dart';
import 'support/person_calendar_support.dart';

FakeCalendarRepository weekTasks() => FakeCalendarRepository(<CalendarTask>[
  calendarTask(
    'week-span',
    '跨天交付跟进',
    DateTime.utc(2026, 10, 13),
    end: DateTime.utc(2026, 10, 16),
    status: TaskStatus.ongoing,
    tagColorHex: '#AABBCC',
  ),
  calendarTask(
    'week-day',
    '当日任务',
    DateTime.utc(2026, 10, 15, 9),
    status: TaskStatus.ongoing,
    tagColorHex: '#AABBCC',
  ),
]);

Future<void> switchWeek(WidgetTester tester) async {
  await tester.tap(
    find.byKey(const ValueKey<String>('person-calendar-mode-week')),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('weekReusesOwnSwimlanesAndJournalDayAxis', (tester) async {
    await pumpPersonCalendar(
      tester,
      tasks: weekTasks(),
      journals: FakePersonJournalRepository(
        months: <DateTime, List<JournalSummary>>{
          DateTime.utc(2026, 10): <JournalSummary>[
            targetJournal('j-15', targetToday),
          ],
        },
      ),
      onOpenTask: (_) {},
      onOpenJournal: (_) {},
    );
    await switchWeek(tester);
    expect(find.byType(CalendarWeekView), findsOneWidget);
    expect(find.byType(CalendarMonthView), findsNothing);
    expect(
      find.byKey(CalendarKeys.weekAllDayBand),
      findsOneWidget,
      reason: '复用本人周全天泳道',
    );
    expect(
      find.byKey(CalendarKeys.weekDayJournal(targetToday)),
      findsOneWidget,
    );
    expect(
      tester.getSize(find.byKey(const Key('person-calendar-card'))).height,
      396,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('weekDayNumberOpensJournalFullText', (tester) async {
    final List<String> opened = <String>[];
    await pumpPersonCalendar(
      tester,
      tasks: weekTasks(),
      journals: FakePersonJournalRepository(
        months: <DateTime, List<JournalSummary>>{
          DateTime.utc(2026, 10): <JournalSummary>[
            targetJournal('j-15', targetToday),
          ],
        },
      ),
      onOpenJournal: opened.add,
      onOpenTask: (_) {},
    );
    await switchWeek(tester);
    await tester.tap(find.byKey(CalendarKeys.weekDayJournal(targetToday)));
    await tester.pumpAndSettle();
    expect(opened, <String>['j-15']);
    expect(find.byType(CalendarWeekView), findsOneWidget);
  });

  testWidgets('weekOverlapUsesExistingAlgorithmPlusN', (tester) async {
    final FakeCalendarRepository tasks = FakeCalendarRepository(<CalendarTask>[
      calendarTask(
        'overlap-a',
        '重叠任务 A',
        DateTime.utc(2026, 10, 15, 9),
        end: DateTime.utc(2026, 10, 15, 10),
        status: TaskStatus.ongoing,
        tagColorHex: '#AABBCC',
      ),
      calendarTask(
        'overlap-b',
        '重叠任务 B',
        DateTime.utc(2026, 10, 15, 9),
        end: DateTime.utc(2026, 10, 15, 10),
        status: TaskStatus.closed,
        tagColorHex: '#CCBBAA',
      ),
    ]);
    await pumpPersonCalendar(
      tester,
      tasks: tasks,
      journals: FakePersonJournalRepository(),
      onOpenTask: (_) {},
    );
    await switchWeek(tester);
    final Finder overlap = find.byKey(
      CalendarKeys.weekOverlapBlock(targetToday, 9 * 60),
    );
    expect(overlap, findsOneWidget);
    expect(find.text('+2'), findsOneWidget);
    await tester.tap(overlap);
    await tester.pumpAndSettle();
    expect(find.byKey(CalendarKeys.weekOverlapPopover), findsOneWidget);
    expect(
      find.byKey(CalendarKeys.weekOverlapPopoverItem('overlap-a')),
      findsOneWidget,
    );
  });

  testWidgets('emptyWeekDayNumberEntersDayView', (tester) async {
    await pumpPersonCalendar(
      tester,
      tasks: weekTasks(),
      journals: FakePersonJournalRepository(
        months: <DateTime, List<JournalSummary>>{
          DateTime.utc(2026, 10): <JournalSummary>[
            targetJournal('j-15', targetToday),
          ],
        },
      ),
      onOpenTask: (_) {},
    );
    await switchWeek(tester);
    await tester.tap(
      find.byKey(CalendarKeys.weekDayHeader(DateTime.utc(2026, 10, 16))),
    );
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const Key('person-calendar-day-journal')),
        matching: find.textContaining('2026.10.16'),
      ),
      findsOneWidget,
      reason: '空日号进入 selectedDay 的日视图',
    );
    expect(
      find.byKey(const Key('person-calendar-day-journal')),
      findsOneWidget,
    );
  });
}
