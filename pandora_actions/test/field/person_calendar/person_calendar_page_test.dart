import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/calendar/calendar_day_view.dart';
import 'package:pandora_actions/field/features/calendar/calendar_metrics.dart';
import 'package:pandora_actions/field/features/calendar/calendar_models.dart';
import 'package:pandora_actions/field/features/calendar/calendar_repository.dart';
import 'package:pandora_actions/field/features/calendar/calendar_week_view.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_entry.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_failure.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_day_marker.dart';
import 'package:pandora_actions/field/features/person_calendar/person_calendar_overview.dart';

import '../calendar/calendar_test_support.dart';
import 'support/person_calendar_support.dart';

JournalDayMarker markerFor(WidgetTester tester, int day) =>
    tester.widget<JournalDayMarker>(
      find.byKey(ValueKey('person-calendar-day-marker-$day')),
    );

void main() {
  testWidgets('authorizedTargetShowsCallbackSummaryMarkersAndTasks', (
    tester,
  ) async {
    final FakePersonJournalRepository journals = FakePersonJournalRepository(
      months: <DateTime, List<JournalSummary>>{
        DateTime.utc(2026, 10): <JournalSummary>[
          targetJournal('j-22', DateTime.utc(2026, 10, 22)),
        ],
      },
    );
    final FakeCalendarRepository tasks = targetTasks();
    await pumpPersonCalendar(
      tester,
      tasks: tasks,
      journals: journals,
      onOpenJournal: (_) {},
    );

    expect(find.byKey(const Key('person-overview-grid')), findsOneWidget);
    expect(find.text('张三'), findsOneWidget);
    expect(find.text('13800000000'), findsOneWidget);
    expect(find.text('zhangsan@example.com'), findsOneWidget);
    expect(find.text('33%'), findsOneWidget);
    expect(markerFor(tester, 22).hasJournal, isTrue);
    expectMonthTaskBarPresent(
      tester,
      task: tasks.tasks.single,
      firstVisibleDay: targetToday,
    );
    expect(journals.calls.single.creatorId, '77');
    expect(find.byType(CalendarWeekView), findsNothing);
    expect(find.byType(CalendarDayView), findsNothing);
  });

  testWidgets('overviewGridShowsFourLabeledValues', (tester) async {
    await pumpPersonCalendar(
      tester,
      tasks: targetTasks(),
      journals: FakePersonJournalRepository(),
    );
    for (final String label in <String>['姓名', '电话', '邮箱', '完成率']) {
      expect(find.text(label), findsOneWidget);
    }
  });

  testWidgets('targetContextPersistsAcrossMonthAndBack', (tester) async {
    final FakePersonJournalRepository journals = FakePersonJournalRepository(
      months: <DateTime, List<JournalSummary>>{
        DateTime.utc(2026, 9): <JournalSummary>[
          targetJournal('j-sep', DateTime.utc(2026, 9, 22)),
        ],
        DateTime.utc(2026, 10): <JournalSummary>[
          targetJournal('j-oct', DateTime.utc(2026, 10, 22)),
        ],
      },
    );
    final FakePersonOverviewRepository overview =
        FakePersonOverviewRepository();
    final FakeCalendarRepository tasks = targetTasks();
    await pumpPersonCalendar(
      tester,
      tasks: tasks,
      journals: journals,
      overview: overview,
      onOpenJournal: (_) {},
    );
    expectMonthTaskBarPresent(
      tester,
      task: tasks.tasks.single,
      firstVisibleDay: targetToday,
    );

    await tester.tap(find.byKey(CalendarKeys.previousMonth));
    await tester.pumpAndSettle();
    expect(find.text('2026.09'), findsOneWidget);
    expect(overview.calls.last.month, DateTime.utc(2026, 9));
    expect(journals.calls.last.month, DateTime.utc(2026, 9));
    final CalendarQuery query = tasks.queries.last;
    expect(query.start.isAfter(DateTime.utc(2026, 9, 1)), isFalse);
    expect(query.end.isBefore(DateTime.utc(2026, 9, 30)), isFalse);
    expect(find.byKey(CalendarKeys.backToCurrentMonth), findsOneWidget);
    expect(find.byType(CalendarWeekView), findsNothing);
    expect(find.byType(CalendarDayView), findsNothing);

    await tester.tap(find.byKey(CalendarKeys.backToCurrentMonth));
    await tester.pumpAndSettle();
    expect(find.text('2026.10'), findsOneWidget);
    expect(overview.calls.last.month, DateTime.utc(2026, 10));
    expect(find.byKey(CalendarKeys.backToCurrentMonth), findsNothing);
    expectMonthTaskBarPresent(
      tester,
      task: tasks.tasks.single,
      firstVisibleDay: targetToday,
    );
  });

  testWidgets('emptyMonthKeepsFullGridWithoutFakeData', (tester) async {
    await pumpPersonCalendar(
      tester,
      tasks: FakeCalendarRepository(),
      journals: FakePersonJournalRepository(),
      overview: FakePersonOverviewRepository(
        overview: sampleOverview(completed: 0, executable: 0),
      ),
      onOpenJournal: (_) {},
    );

    expect(find.byKey(CalendarKeys.monthGrid), findsOneWidget);
    expect(find.byKey(const Key('person-overview-grid')), findsOneWidget);
    expect(find.text('暂无可统计任务'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (Widget widget) => widget is JournalDayMarker && widget.hasJournal,
      ),
      findsNothing,
    );
    expect(
      find.byKey(CalendarKeys.monthTaskBar('t-1', targetToday)),
      findsNothing,
    );
  });

  testWidgets('logOrTaskFailureOrTargetValidationFailureShowsWholePageRetry', (
    tester,
  ) async {
    final FakePersonJournalRepository journals = FakePersonJournalRepository(
      failure: const JournalFailure(JournalFailureKind.unexpected, '日志月历读取失败'),
    );
    final FakeCalendarRepository tasks = targetTasks();
    await pumpPersonCalendar(
      tester,
      tasks: tasks,
      journals: journals,
      onOpenJournal: (_) {},
    );
    expect(find.text('员工视图读取失败'), findsOneWidget);
    expect(find.textContaining('日志月历读取失败'), findsOneWidget);
    expect(
      find.byKey(CalendarKeys.monthTaskBar('t-1', targetToday)),
      findsNothing,
    );

    journals.failure = null;
    await tester.tap(find.text('重新读取'));
    await tester.pumpAndSettle();
    expectMonthTaskBarPresent(
      tester,
      task: tasks.tasks.single,
      firstVisibleDay: targetToday,
    );
    expect(find.text('员工视图读取失败'), findsNothing);

    final FakeCalendarRepository failedTasks = targetTasks()
      ..failure = const CalendarFailure(CalendarFailureKind.unknown, '任务读取失败');
    await pumpPersonCalendar(
      tester,
      tasks: failedTasks,
      journals: FakePersonJournalRepository(),
    );
    expect(find.text('员工视图读取失败'), findsOneWidget);
    expect(
      find.byKey(CalendarKeys.monthTaskBar('t-1', targetToday)),
      findsNothing,
    );
    expect(find.byType(JournalDayMarker), findsNothing);
    expect(find.byKey(const Key('person-overview-grid')), findsNothing);
  });

  testWidgets('staleMonthResponseCannotOverwriteCurrentMonth', (tester) async {
    final Completer<void> septemberJournalGate = Completer<void>();
    final Completer<void> septemberOverviewGate = Completer<void>();
    final FakePersonJournalRepository journals = FakePersonJournalRepository(
      months: <DateTime, List<JournalSummary>>{
        DateTime.utc(2026, 9): <JournalSummary>[
          targetJournal('j-sep', DateTime.utc(2026, 9, 22), preview: '九月'),
        ],
        DateTime.utc(2026, 10): <JournalSummary>[
          targetJournal('j-oct', DateTime.utc(2026, 10, 23), preview: '十月'),
        ],
      },
    )..gates[DateTime.utc(2026, 9)] = septemberJournalGate;
    final FakePersonOverviewRepository overview = FakePersonOverviewRepository(
      months: <DateTime, PersonCalendarOverview>{
        DateTime.utc(2026, 9): sampleOverview(name: '九月员工'),
        DateTime.utc(2026, 10): sampleOverview(name: '十月员工'),
      },
    )..gates[DateTime.utc(2026, 9)] = septemberOverviewGate;

    await pumpPersonCalendar(
      tester,
      tasks: targetTasks(),
      journals: journals,
      overview: overview,
      onOpenJournal: (_) {},
    );
    expect(find.text('十月员工'), findsOneWidget);
    await tester.tap(find.byKey(CalendarKeys.previousMonth));
    await tester.pump();
    expect(find.text('2026.09'), findsOneWidget);

    await tester.tap(find.byKey(CalendarKeys.nextMonth));
    await tester.pumpAndSettle();
    expect(find.text('2026.10'), findsOneWidget);
    expect(find.text('十月员工'), findsOneWidget);

    septemberJournalGate.complete();
    septemberOverviewGate.complete();
    await tester.pumpAndSettle();
    expect(find.text('2026.10'), findsOneWidget);
    expect(find.text('十月员工'), findsOneWidget);
    expect(
      find.byKey(CalendarKeys.journalDay(DateTime.utc(2026, 9, 22))),
      findsNothing,
    );
    expect(markerFor(tester, 23).hasJournal, isTrue);
  });
}
