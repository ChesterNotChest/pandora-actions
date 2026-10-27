import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/calendar/calendar_day_view.dart';
import 'package:pandora_actions/field/features/calendar/calendar_metrics.dart';
import 'package:pandora_actions/core/ui/paper_card.dart';
import 'package:pandora_actions/core/ui/paper_feedback.dart';
import 'package:pandora_actions/core/ui/task_status.dart';
import 'package:pandora_actions/field/features/calendar/calendar_models.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_entry.dart';

import '../calendar/calendar_test_support.dart';
import 'support/person_calendar_support.dart';

Future<void> switchDay(WidgetTester tester) async {
  await tester.tap(
    find.byKey(const ValueKey<String>('person-calendar-mode-day')),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('dayViewShowsSavedLogSummaryOrNotRecorded', (tester) async {
    final List<String> opened = <String>[];
    await pumpPersonCalendar(
      tester,
      tasks: targetTasks(),
      journals: FakePersonJournalRepository(
        months: <DateTime, List<JournalSummary>>{
          DateTime.utc(2026, 10): <JournalSummary>[
            targetJournal('j-15', targetToday, preview: '今天已完成日视图日志区。'),
          ],
        },
      ),
      onOpenJournal: opened.add,
    );
    await switchDay(tester);
    expect(find.textContaining('已记录'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('person-calendar-day-journal')),
        matching: find.textContaining('今天已完成日视图日志区'),
      ),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('person-calendar-day-journal-open')));
    await tester.pumpAndSettle();
    expect(opened, <String>['j-15']);

    await pumpPersonCalendar(
      tester,
      tasks: targetTasks(),
      journals: FakePersonJournalRepository(),
      onOpenJournal: opened.add,
    );
    await switchDay(tester);
    expect(find.textContaining('未记录'), findsOneWidget);
    expect(
      find.byKey(const Key('person-calendar-day-journal-open')),
      findsNothing,
    );
  });

  testWidgets('dayViewReusesOriginalDayTaskList', (tester) async {
    await pumpPersonCalendar(
      tester,
      tasks: targetTasks(),
      journals: FakePersonJournalRepository(),
      onOpenTask: (_) {},
    );
    await switchDay(tester);
    expect(find.byType(CalendarDayView), findsOneWidget);
    expect(find.byKey(CalendarKeys.dayList), findsOneWidget);
    expect(find.byKey(CalendarKeys.dayTaskItem('t-1')), findsOneWidget);
    expect(
      tester.getSize(find.byKey(const Key('person-calendar-card'))).height,
      396,
    );
  });

  testWidgets('compactDayShowsTimesAndCrossDayMarkWithChipAfterTitle', (
    tester,
  ) async {
    final DateTime day = DateTime.utc(2026, 10, 25);
    await pumpPersonCalendar(
      tester,
      tasks: FakeCalendarRepository(<CalendarTask>[
        calendarTask(
          'same-day',
          '同日任务',
          DateTime.utc(2026, 10, 25, 9),
          end: DateTime.utc(2026, 10, 25, 10, 30),
          status: TaskStatus.ongoing,
        ),
        calendarTask(
          'cross-day',
          '跨日任务',
          DateTime.utc(2026, 10, 22, 9),
          end: DateTime.utc(2026, 10, 26),
          status: TaskStatus.closed,
        ),
      ]),
      journals: FakePersonJournalRepository(),
      clock: fixedClock(day),
      onOpenTask: (_) {},
    );
    await switchDay(tester);
    expect(find.text('09:00–10:30'), findsOneWidget);
    expect(find.text('10.22–10.25 · 跨天'), findsOneWidget);
    expect(find.byType(TaskStatusChip), findsNWidgets(2));
    expect(
      tester.getTopLeft(find.byType(TaskStatusChip).first).dx,
      greaterThan(tester.getTopLeft(find.text('同日任务')).dx),
      reason: '状态 chip 应位于标题右侧，而不是时间行',
    );
    expect(
      tester
          .widget<PaperCard>(find.byKey(CalendarKeys.dayTaskItem('same-day')))
          .semanticLabel,
      allOf(contains('09:00'), contains('10:30')),
    );
    expect(tester.takeException(), isNull);
  });
}
