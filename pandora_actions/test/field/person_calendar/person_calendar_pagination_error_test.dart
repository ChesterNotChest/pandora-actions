import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/ui/task_status.dart';
import 'package:pandora_actions/field/features/calendar/calendar_metrics.dart';
import 'package:pandora_actions/field/features/calendar/calendar_models.dart';
import 'package:pandora_actions/field/features/calendar/calendar_repository.dart';

import '../calendar/calendar_test_support.dart';
import 'support/person_calendar_support.dart';

FakeCalendarRepository manyDayTasks() => FakeCalendarRepository(<CalendarTask>[
  for (int i = 1; i <= 45; i++)
    calendarTask('d-$i', '当日任务 $i', targetToday, status: TaskStatus.ongoing),
]);

Future<void> switchDay(WidgetTester tester) async {
  await tester.tap(
    find.byKey(const ValueKey<String>('person-calendar-mode-day')),
  );
  await tester.pumpAndSettle();
}

Future<void> scrollDayList(WidgetTester tester) async {
  await tester.drag(find.byKey(CalendarKeys.dayList), const Offset(0, -6000));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('sameWindowTaskPage500KeepsAuthorizedTasksAndRetry', (
    tester,
  ) async {
    final FakeCalendarRepository tasks = manyDayTasks();
    await pumpPersonCalendar(
      tester,
      tasks: tasks,
      journals: FakePersonJournalRepository(),
      onOpenTask: (_) {},
    );
    await switchDay(tester);
    final int before = tasks.queries.length;
    expect(find.byKey(CalendarKeys.dayTaskItem('d-1')), findsOneWidget);

    tasks.failure = const CalendarFailure(CalendarFailureKind.unknown, '下一页失败');
    await scrollDayList(tester);

    expect(tasks.queries.length, greaterThan(before));
    expect(find.byKey(CalendarKeys.dayList), findsOneWidget);
    await tester.drag(find.byKey(CalendarKeys.dayList), const Offset(0, 6000));
    await tester.pumpAndSettle();
    expect(
      find.byKey(CalendarKeys.dayTaskItem('d-1')),
      findsOneWidget,
      reason: '失败后已授权任务仍在列表中',
    );
    expect(
      find.byKey(const Key('person-contact-completion-card')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('sameWindowPage403ClearsAllData', (tester) async {
    final FakeCalendarRepository tasks = manyDayTasks();
    await pumpPersonCalendar(
      tester,
      tasks: tasks,
      journals: FakePersonJournalRepository(),
      onOpenTask: (_) {},
    );
    await switchDay(tester);
    final int before = tasks.queries.length;
    expect(find.byKey(CalendarKeys.dayTaskItem('d-1')), findsOneWidget);

    tasks.failure = const CalendarFailure(
      CalendarFailureKind.denied,
      '无权查看下一页',
    );
    await scrollDayList(tester);

    expect(tasks.queries.length, greaterThan(before));
    expect(find.text('没有访问权限'), findsOneWidget);
    expect(
      find.byKey(const Key('person-contact-completion-card')),
      findsNothing,
    );
    expect(find.byKey(CalendarKeys.dayList), findsNothing);
  });
}
