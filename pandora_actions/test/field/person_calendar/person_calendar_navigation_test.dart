import 'package:pandora_actions/field/features/calendar/calendar_continuous_month_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/ui/task_status.dart';
import 'package:pandora_actions/field/features/calendar/calendar_day_view.dart';
import 'package:pandora_actions/field/features/calendar/calendar_metrics.dart';
import 'package:pandora_actions/field/features/calendar/calendar_models.dart';
import 'package:pandora_actions/field/features/calendar/calendar_week_view.dart';

import '../calendar/calendar_test_support.dart';
import 'support/person_calendar_support.dart';

void main() {
  testWidgets('monthTaskBarOpensExistingDetail', (tester) async {
    final List<String> opened = <String>[];
    final FakeCalendarRepository tasks = targetTasks();
    await pumpPersonCalendar(
      tester,
      tasks: tasks,
      journals: FakePersonJournalRepository(),
      onOpenTask: opened.add,
    );
    expectMonthTaskBarPresent(
      tester,
      task: tasks.tasks.single,
      firstVisibleDay: targetToday,
    );
    await tester.tap(find.byKey(CalendarKeys.monthTaskBar('t-1', targetToday)));
    await tester.pumpAndSettle();
    expect(opened, <String>['t-1']);
    expect(find.byType(CalendarWeekView), findsNothing);
    expect(find.byType(CalendarDayView), findsNothing);
  });

  testWidgets('plusNOpensSimpleTaskListNotDayOrWeekView', (tester) async {
    final List<String> opened = <String>[];
    final DateTime manyDay = DateTime.utc(2026, 10, 16);
    final FakeCalendarRepository tasks = FakeCalendarRepository(<CalendarTask>[
      for (int i = 1; i <= 5; i++)
        calendarTask(
          't-many-$i',
          '多任务 $i',
          manyDay,
          status: TaskStatus.ongoing,
        ),
    ]);
    await pumpPersonCalendar(
      tester,
      tasks: tasks,
      journals: FakePersonJournalRepository(),
      onOpenTask: opened.add,
    );

    expectMonthTaskBarPresent(
      tester,
      task: taskWithId(tasks, 't-many-1'),
      firstVisibleDay: manyDay,
    );
    expect(find.byKey(CalendarKeys.hiddenHint(manyDay)), findsOneWidget);
    expect(find.text('+2'), findsOneWidget);
    await tester.tap(find.byKey(CalendarKeys.hiddenHint(manyDay)));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(
          const ValueKey<String>('person-calendar-day-task-t-many-1'),
        ),
        matching: find.text('多任务 1'),
      ),
      findsOneWidget,
    );
    expect(find.byType(CalendarWeekView), findsNothing);
    expect(find.byType(CalendarDayView), findsNothing);

    await tester.tap(
      find.byKey(const ValueKey('person-calendar-day-task-t-many-1')),
    );
    await tester.pumpAndSettle();
    expect(opened, <String>['t-many-1']);
  });

  testWidgets('dateCellDoesNotOpenWeekOrDay', (tester) async {
    await pumpPersonCalendar(
      tester,
      tasks: targetTasks(),
      journals: FakePersonJournalRepository(),
    );
    await tester.tap(find.text('15').last);
    await tester.pumpAndSettle();
    expect(find.byType(CalendarContinuousMonthView), findsOneWidget);
    expect(find.byType(CalendarWeekView), findsNothing);
    expect(find.byType(CalendarDayView), findsNothing);
    expect(find.byKey(CalendarKeys.weekAxis), findsNothing);
    expect(find.byKey(CalendarKeys.dayList), findsNothing);
  });

  testWidgets('targetMonthHasNoWeekOrDayControls', (tester) async {
    await pumpPersonCalendar(
      tester,
      tasks: targetTasks(),
      journals: FakePersonJournalRepository(),
    );
    expect(find.byType(CalendarContinuousMonthView), findsOneWidget);
    expect(find.byType(CalendarWeekView), findsNothing);
    expect(find.byType(CalendarDayView), findsNothing);
    expect(find.byKey(CalendarKeys.weekAxis), findsNothing);
    expect(find.byKey(CalendarKeys.dayList), findsNothing);
    expect(find.text('周一'), findsNothing, reason: '没有周视图日期轴');
  });

  testWidgets('taskDetailUsesOriginalPermissionsOnly', (tester) async {
    final List<String> opened = <String>[];
    final FakeCalendarRepository tasks = FakeCalendarRepository(<CalendarTask>[
      calendarTask('closed-1', '已关闭任务', targetToday, status: TaskStatus.closed),
    ]);
    await pumpPersonCalendar(
      tester,
      tasks: tasks,
      journals: FakePersonJournalRepository(),
      onOpenTask: opened.add,
    );
    expectMonthTaskBarPresent(
      tester,
      task: tasks.tasks.single,
      firstVisibleDay: targetToday,
    );
    await tester.tap(
      find.byKey(CalendarKeys.monthTaskBar('closed-1', targetToday)),
    );
    await tester.pumpAndSettle();
    expect(opened, <String>['closed-1']);
    expect(tester.takeException(), isNull);
  });
}
