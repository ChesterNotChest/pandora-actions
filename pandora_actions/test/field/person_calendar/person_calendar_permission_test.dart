import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/ui/task_status.dart';
import 'package:pandora_actions/field/features/calendar/calendar_metrics.dart';
import 'package:pandora_actions/field/features/calendar/calendar_models.dart';
import 'package:pandora_actions/field/features/calendar/calendar_repository.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_entry.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_failure.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_day_marker.dart';

import '../calendar/calendar_test_support.dart';
import 'support/person_calendar_support.dart';

FakeCalendarRepository manyTasks() => FakeCalendarRepository(<CalendarTask>[
  for (int i = 1; i <= 5; i++)
    calendarTask('t-$i', '目标员工任务 $i', targetToday, status: TaskStatus.ongoing),
]);

void main() {
  testWidgets('directoryVisibilityAloneYieldsFullPageDenied', (tester) async {
    final FakePersonJournalRepository journals = FakePersonJournalRepository(
      failure: const JournalFailure(
        JournalFailureKind.permissionDenied,
        '无权查看该员工日志',
      ),
    );
    final FakeCalendarRepository tasks = manyTasks()
      ..failure = const CalendarFailure(
        CalendarFailureKind.denied,
        '无权查看该员工任务',
      );
    final FakePersonOverviewRepository overview = FakePersonOverviewRepository(
      failure: const CalendarFailure(CalendarFailureKind.denied, '无权查看该员工概览'),
    );
    await pumpPersonCalendar(
      tester,
      tasks: tasks,
      journals: journals,
      overview: overview,
    );

    expect(find.text('没有访问权限'), findsOneWidget);
    expect(find.byType(JournalDayMarker), findsNothing);
    expect(
      find.byKey(CalendarKeys.monthTaskBar('t-1', targetToday)),
      findsNothing,
    );
    expect(
      find.byKey(const Key('person-contact-completion-card')),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('profileVisibilityAloneDoesNotAuthorizeOverviewOrTargetData', (
    tester,
  ) async {
    final FakePersonOverviewRepository overview = FakePersonOverviewRepository(
      failure: const CalendarFailure(CalendarFailureKind.denied, '无权查看该员工概览'),
    );
    await pumpPersonCalendar(
      tester,
      tasks: targetTasks(),
      journals: FakePersonJournalRepository(
        months: <DateTime, List<JournalSummary>>{
          DateTime.utc(2026, 10): <JournalSummary>[
            targetJournal('j-22', DateTime.utc(2026, 10, 22)),
          ],
        },
      ),
      overview: overview,
      onOpenJournal: (_) {},
    );

    expect(find.text('没有访问权限'), findsOneWidget);
    expect(
      find.byKey(const Key('person-contact-completion-card')),
      findsNothing,
    );
    expect(find.byType(JournalDayMarker), findsNothing);
    expect(
      find.byKey(CalendarKeys.monthTaskBar('t-1', targetToday)),
      findsNothing,
    );
  });

  testWidgets('log200Task403DiscardsLogMarkers', (tester) async {
    final FakePersonJournalRepository journals = FakePersonJournalRepository(
      months: <DateTime, List<JournalSummary>>{
        DateTime.utc(2026, 10): <JournalSummary>[
          targetJournal('j-1', targetToday, preview: '不应泄漏的日志摘要'),
        ],
      },
    );
    final FakeCalendarRepository tasks = manyTasks()
      ..failure = const CalendarFailure(
        CalendarFailureKind.denied,
        '无权查看该员工任务',
      );
    await pumpPersonCalendar(
      tester,
      tasks: tasks,
      journals: journals,
      overview: FakePersonOverviewRepository(),
      onOpenJournal: (_) {},
    );

    expect(find.text('没有访问权限'), findsOneWidget);
    expect(find.byType(JournalDayMarker), findsNothing);
    expect(find.textContaining('不应泄漏的日志摘要'), findsNothing);
    expect(
      find.byKey(CalendarKeys.monthTaskBar('t-1', targetToday)),
      findsNothing,
    );
    expect(find.text('张三'), findsNothing);
    expect(journals.calls.single.creatorId, '77');
  });

  testWidgets('overview200Task403DiscardsOverviewProfile', (tester) async {
    final FakeCalendarRepository tasks = manyTasks()
      ..failure = const CalendarFailure(
        CalendarFailureKind.denied,
        '无权查看该员工任务',
      );
    await pumpPersonCalendar(
      tester,
      tasks: tasks,
      journals: FakePersonJournalRepository(),
      overview: FakePersonOverviewRepository(
        overview: sampleOverview(
          name: '概览姓名',
          phone: '13911112222',
          email: 'overview@example.com',
        ),
      ),
    );

    expect(find.text('没有访问权限'), findsOneWidget);
    expect(find.text('概览姓名'), findsNothing);
    expect(find.text('13911112222'), findsNothing);
    expect(find.text('overview@example.com'), findsNothing);
    expect(
      find.byKey(const Key('person-contact-completion-card')),
      findsNothing,
    );
  });

  testWidgets('task403ClearsLookupIdentityAndOverview', (tester) async {
    final FakeCalendarRepository tasks = manyTasks()
      ..failure = const CalendarFailure(
        CalendarFailureKind.denied,
        '无权查看该员工任务',
      );
    await pumpPersonCalendar(
      tester,
      tasks: tasks,
      journals: FakePersonJournalRepository(
        months: <DateTime, List<JournalSummary>>{
          DateTime.utc(2026, 10): <JournalSummary>[
            targetJournal('j-15', targetToday),
          ],
        },
      ),
      overview: FakePersonOverviewRepository(
        overview: sampleOverview(name: '概览姓名'),
      ),
      person: targetPerson,
      onOpenJournal: (_) {},
    );
    expect(find.text('没有访问权限'), findsOneWidget);
    expect(find.byKey(const Key('person-detail-identity')), findsNothing);
    expect(find.text('概览姓名'), findsNothing);
    expect(find.text('张三'), findsNothing);
    expect(
      find.byKey(const Key('person-contact-completion-card')),
      findsNothing,
    );
    expect(find.byType(JournalDayMarker), findsNothing);
  });

  testWidgets('task200Log403DiscardsTasksAndPlusN', (tester) async {
    final FakeCalendarRepository tasks = manyTasks();
    await pumpPersonCalendar(
      tester,
      tasks: tasks,
      journals: FakePersonJournalRepository(
        failure: const JournalFailure(
          JournalFailureKind.permissionDenied,
          '无权查看该员工日志',
        ),
      ),
      overview: FakePersonOverviewRepository(),
      onOpenJournal: (_) {},
    );

    expect(find.text('没有访问权限'), findsOneWidget);
    expect(
      find.byKey(CalendarKeys.monthTaskBar('t-1', targetToday)),
      findsNothing,
    );
    expect(find.byKey(CalendarKeys.hiddenHint(targetToday)), findsNothing);
    expect(find.byType(JournalDayMarker), findsNothing);
    expect(
      find.byKey(const Key('person-contact-completion-card')),
      findsNothing,
    );
    expect(tasks.calls, greaterThan(0));
  });

  testWidgets('callbackPayloadAloneCannotAuthorizeTargetData', (tester) async {
    await pumpPersonCalendar(
      tester,
      tasks: manyTasks()
        ..failure = const CalendarFailure(
          CalendarFailureKind.denied,
          '无权查看该员工任务',
        ),
      journals: FakePersonJournalRepository(
        failure: const JournalFailure(
          JournalFailureKind.permissionDenied,
          '无权查看该员工日志',
        ),
      ),
      overview: FakePersonOverviewRepository(
        failure: const CalendarFailure(CalendarFailureKind.denied, '无权查看该员工概览'),
      ),
    );
    expect(find.text('没有访问权限'), findsOneWidget);
    expect(find.byType(JournalDayMarker), findsNothing);
    expect(
      find.byKey(CalendarKeys.monthTaskBar('t-1', targetToday)),
      findsNothing,
    );
    expect(
      find.byKey(const Key('person-contact-completion-card')),
      findsNothing,
    );
  });
}
