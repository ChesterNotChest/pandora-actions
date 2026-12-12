import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/task_status.dart';
import 'package:pandora_actions/field/features/calendar/calendar_day_view.dart';
import 'package:pandora_actions/field/features/calendar/calendar_metrics.dart';
import 'package:pandora_actions/field/features/calendar/calendar_models.dart';
import 'package:pandora_actions/field/features/calendar/calendar_repository.dart';
import 'package:pandora_actions/field/features/calendar/calendar_week_view.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_entry.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_failure.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_day_marker.dart';
import 'package:pandora_actions/field/features/person_calendar/field_person_calendar_page.dart';
import 'package:pandora_actions/field/features/person_calendar/person_calendar_overview.dart';
import 'package:pandora_actions/core/people_lookup/people_lookup_repository.dart';

import '../calendar/calendar_test_support.dart';
import 'support/person_calendar_support.dart';

JournalDayMarker markerFor(WidgetTester tester, int day) =>
    tester.widget<JournalDayMarker>(
      find.byKey(ValueKey('person-calendar-day-marker-$day')),
    );

/// Day/week 请求分别挂起，用于验证后到响应不能覆盖当前视图。
class _DeferredPersonCalendarRepository extends FakeCalendarRepository {
  _DeferredPersonCalendarRepository() : super(<CalendarTask>[]);

  bool delay = false;
  final List<Completer<void>> pending = <Completer<void>>[];

  @override
  Future<CalendarTaskPage> readTasks(
    CalendarQuery query, {
    bool conditional = false,
  }) async {
    if (delay) {
      final Completer<void> gate = Completer<void>();
      pending.add(gate);
      await gate.future;
    }
    final int span = query.end.difference(query.start).inDays;
    final CalendarTask task;
    if (span >= 20) {
      task = calendarTask('month-task', '月任务', DateTime.utc(2026, 10, 15, 9));
    } else if (span >= 6) {
      task = calendarTask(
        'week-new',
        '新周任务',
        DateTime.utc(2026, 10, 1, 11),
        status: TaskStatus.ongoing,
      );
    } else {
      task = calendarTask(
        'day-old',
        '旧日任务',
        DateTime.utc(2026, 10, 1, 10),
        status: TaskStatus.ongoing,
      );
    }
    return CalendarTaskPage(tasks: <CalendarTask>[task], hasMore: false);
  }
}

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

    expect(
      find.byKey(const Key('person-contact-completion-card')),
      findsOneWidget,
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('person-detail-name'))).data,
      '张三',
    );
    expect(find.text('13800000000'), findsOneWidget);
    expect(find.text('zhangsan@example.com'), findsOneWidget);
    expect(find.text('33%'), findsOneWidget);
    expect(markerFor(tester, 22).hasJournal, isTrue);
    expectMonthTaskBarPresent(
      tester,
      task: tasks.tasks.single,
      firstVisibleDay: targetToday,
    );
    expect(journals.calls.every((call) => call.creatorId == '77'), isTrue);
    expect(find.byType(CalendarWeekView), findsNothing);
    expect(find.byType(CalendarDayView), findsNothing);
  });

  testWidgets('selfPersonDetailShowsOverviewAndMarkers', (tester) async {
    await pumpPersonCalendar(
      tester,
      personId: targetPerson.id,
      person: targetPerson,
      tasks: targetTasks(),
      journals: FakePersonJournalRepository(
        months: <DateTime, List<JournalSummary>>{
          DateTime.utc(2026, 10): <JournalSummary>[
            targetJournal('j-15', targetToday),
          ],
        },
      ),
      onOpenJournal: (_) {},
    );
    expect(find.byKey(const Key('person-detail-identity')), findsOneWidget);
    expect(
      find.byKey(const Key('person-contact-completion-card')),
      findsOneWidget,
    );
    expect(find.byKey(CalendarKeys.journalDay(targetToday)), findsOneWidget);
  });

  testWidgets('targetContextPersistsAcrossMonthWeekDayAndBack', (tester) async {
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
    expect(
      tester
          .widget<Text>(find.byKey(const Key('person-calendar-period-label')))
          .data,
      '2026.09',
    );
    expect(overview.calls.last.month, DateTime.utc(2026, 9));
    expect(journals.calls.last.month, DateTime.utc(2026, 9));
    expect(
      tasks.queries.any(
        (CalendarQuery query) =>
            !query.start.isAfter(DateTime.utc(2026, 9, 1)) &&
            !query.end.isBefore(DateTime.utc(2026, 9, 30)),
      ),
      isTrue,
      reason: '连续月历会预取相邻月份，最后一笔查询可能不是当前月',
    );
    expect(find.byKey(CalendarKeys.backToCurrentMonth), findsOneWidget);
    expect(find.byType(CalendarWeekView), findsNothing);
    expect(find.byType(CalendarDayView), findsNothing);

    await tester.tap(find.byKey(CalendarKeys.backToCurrentMonth));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<Text>(find.byKey(const Key('person-calendar-period-label')))
          .data,
      '2026.10',
    );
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
    expect(
      find.byKey(const Key('person-contact-completion-card')),
      findsOneWidget,
    );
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

  testWidgets('emptyDayAndWeekKeepTrueEmptyState', (tester) async {
    await pumpPersonCalendar(
      tester,
      tasks: FakeCalendarRepository(),
      journals: FakePersonJournalRepository(),
      overview: FakePersonOverviewRepository(
        overview: sampleOverview(completed: 0, executable: 0),
      ),
      onOpenJournal: (_) {},
    );
    await tester.tap(
      find.byKey(const ValueKey<String>('person-calendar-mode-week')),
    );
    await tester.pumpAndSettle();
    expect(find.byType(CalendarWeekView), findsOneWidget);
    expect(
      find.byKey(const Key('person-contact-completion-card')),
      findsOneWidget,
    );
    expect(
      find.byWidgetPredicate(
        (Widget widget) => widget is JournalDayMarker && widget.hasJournal,
      ),
      findsNothing,
    );

    await tester.tap(
      find.byKey(const ValueKey<String>('person-calendar-mode-day')),
    );
    await tester.pumpAndSettle();
    expect(find.byType(CalendarDayView), findsOneWidget);
    expect(find.byKey(CalendarKeys.dayEmpty), findsOneWidget);
    expect(find.textContaining('未记录'), findsOneWidget);
    expect(
      find.byKey(const Key('person-contact-completion-card')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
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
    expect(
      find.byKey(const Key('person-contact-completion-card')),
      findsNothing,
    );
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
    expect(
      tester.widget<Text>(find.byKey(const Key('person-detail-name'))).data,
      '十月员工',
    );
    await tester.tap(find.byKey(CalendarKeys.previousMonth));
    await tester.pump();
    expect(
      tester
          .widget<Text>(find.byKey(const Key('person-calendar-period-label')))
          .data,
      '2026.09',
    );

    await tester.tap(find.byKey(CalendarKeys.nextMonth));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<Text>(find.byKey(const Key('person-calendar-period-label')))
          .data,
      '2026.10',
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('person-detail-name'))).data,
      '十月员工',
    );

    septemberJournalGate.complete();
    septemberOverviewGate.complete();
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<Text>(find.byKey(const Key('person-calendar-period-label')))
          .data,
      '2026.10',
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('person-detail-name'))).data,
      '十月员工',
    );
    expect(
      find.byKey(CalendarKeys.journalDay(DateTime.utc(2026, 9, 22))),
      findsNothing,
    );
    expect(markerFor(tester, 23).hasJournal, isTrue);
  });

  testWidgets('staleDayWeekResponsesCannotOverwriteCurrentView', (
    tester,
  ) async {
    final _DeferredPersonCalendarRepository tasks =
        _DeferredPersonCalendarRepository();
    final FakePersonJournalRepository journals = FakePersonJournalRepository(
      months: <DateTime, List<JournalSummary>>{
        DateTime.utc(2026, 9): <JournalSummary>[
          targetJournal('j-sep', DateTime.utc(2026, 9, 30), preview: '九月'),
        ],
        DateTime.utc(2026, 10): <JournalSummary>[
          targetJournal('j-oct', DateTime.utc(2026, 10, 1), preview: '十月一日'),
        ],
      },
    );
    final FakePersonOverviewRepository overview = FakePersonOverviewRepository(
      months: <DateTime, PersonCalendarOverview>{
        DateTime.utc(2026, 9): sampleOverview(completed: 1, executable: 2),
        DateTime.utc(2026, 10): sampleOverview(completed: 2, executable: 3),
      },
    );
    await pumpPersonCalendar(
      tester,
      tasks: tasks,
      journals: journals,
      overview: overview,
      onOpenJournal: (_) {},
      onOpenTask: (_) {},
    );
    await revealPersonCalendarDay(
      tester,
      DateTime.utc(2026, 10, 1),
      forward: false,
    );
    await tester.tap(
      find.byKey(CalendarKeys.dayCell(DateTime.utc(2026, 10, 1))),
    );
    await tester.pumpAndSettle();

    tasks.delay = true;
    await tester.tap(
      find.byKey(const ValueKey<String>('person-calendar-mode-day')),
    );
    await tester.pump();
    await tester.tap(
      find.byKey(const ValueKey<String>('person-calendar-mode-week')),
    );
    await tester.pump();
    expect(tasks.pending, hasLength(2));

    // 当前周请求先回；旧 day 请求后回，二者不能交换当前视图。
    tasks.pending[1].complete();
    await tester.pumpAndSettle();
    expect(find.byType(CalendarWeekView), findsOneWidget);
    expect(find.byKey(CalendarKeys.weekBar('week-new')), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const Key('person-contact-month'))).data,
      '2026年9月 · 完成率',
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('person-contact-rate'))).data,
      '50%',
    );
    expect(find.text('2026年10月 · 日志'), findsOneWidget);
    expect(
      find.byKey(CalendarKeys.weekDayJournal(DateTime.utc(2026, 10, 1))),
      findsOneWidget,
    );

    tasks.pending[0].complete();
    await tester.pumpAndSettle();
    expect(find.byType(CalendarWeekView), findsOneWidget);
    expect(find.byKey(CalendarKeys.weekBar('week-new')), findsOneWidget);
    expect(find.byKey(CalendarKeys.weekBar('day-old')), findsNothing);
    expect(
      tester.widget<Text>(find.byKey(const Key('person-contact-month'))).data,
      '2026年9月 · 完成率',
    );
    expect(find.text('2026年10月 · 日志'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('personIdChangeRebuildsTargetOwnedState', (tester) async {
    final DateTime month = DateTime.utc(2026, 10);
    final FakeCalendarRepository oldTasks = FakeCalendarRepository(
      <CalendarTask>[calendarTask('old-task', '旧目标任务', targetToday)],
    );
    final FakeCalendarRepository newTasks = FakeCalendarRepository(
      <CalendarTask>[calendarTask('new-task', '新目标任务', targetToday)],
    );
    final FakePersonJournalRepository oldJournals = FakePersonJournalRepository(
      months: <DateTime, List<JournalSummary>>{
        month: <JournalSummary>[
          targetJournal('old-journal', targetToday, preview: '旧目标日志'),
        ],
      },
    );
    final FakePersonJournalRepository newJournals = FakePersonJournalRepository(
      months: <DateTime, List<JournalSummary>>{
        month: <JournalSummary>[
          targetJournal('new-journal', targetToday, preview: '新目标日志'),
        ],
      },
    );
    final FakePersonOverviewRepository oldOverview =
        FakePersonOverviewRepository(overview: sampleOverview(name: '旧目标'));
    final FakePersonOverviewRepository newOverview =
        FakePersonOverviewRepository(overview: sampleOverview(name: '新目标'));

    String personId = '77';
    late StateSetter hostSetState;
    Widget host() => MaterialApp(
      theme: AppTheme.light(),
      home: MediaQuery(
        data: const MediaQueryData(size: Size(390, 844)),
        child: StatefulBuilder(
          builder: (BuildContext context, StateSetter setState) {
            hostSetState = setState;
            final bool old = personId == '77';
            return FieldPersonCalendarPage(
              personId: personId,
              person: LookupPerson(
                id: personId,
                username: old ? 'old' : 'new',
                name: old ? '旧目标' : '新目标',
                position: '员工',
              ),
              calendarRepository: old ? oldTasks : newTasks,
              journalMonthRepository: old ? oldJournals : newJournals,
              overviewRepository: old ? oldOverview : newOverview,
              clock: fixedClock(targetToday),
              onOpenJournal: (_) {},
              onOpenTask: (_) {},
            );
          },
        ),
      ),
    );

    await tester.pumpWidget(host());
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const Key('person-detail-name'))).data,
      '旧目标',
    );
    expect(
      find.byKey(CalendarKeys.monthTaskBar('old-task', targetToday)),
      findsOneWidget,
    );
    expect(
      find.byKey(
        const ValueKey<String>('person-calendar-journal-row-old-journal'),
      ),
      findsOneWidget,
    );

    hostSetState(() => personId = '88');
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const Key('person-detail-name'))).data,
      '新目标',
    );
    expect(
      find.byKey(CalendarKeys.monthTaskBar('new-task', targetToday)),
      findsOneWidget,
    );
    expect(
      find.byKey(CalendarKeys.monthTaskBar('old-task', targetToday)),
      findsNothing,
    );
    expect(
      find.byKey(
        const ValueKey<String>('person-calendar-journal-row-new-journal'),
      ),
      findsOneWidget,
    );
    expect(
      find.byKey(
        const ValueKey<String>('person-calendar-journal-row-old-journal'),
      ),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });
}
