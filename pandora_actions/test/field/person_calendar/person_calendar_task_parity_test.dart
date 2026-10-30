import 'package:pandora_actions/field/features/calendar/calendar_continuous_month_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/ui/task_status.dart';
import 'package:pandora_actions/field/features/calendar/calendar_clock.dart';
import 'package:pandora_actions/field/features/calendar/calendar_metrics.dart';
import 'package:pandora_actions/field/features/calendar/calendar_models.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_day_marker.dart';

import '../calendar/calendar_test_support.dart';
import 'support/person_calendar_support.dart';

void main() {
  testWidgets('targetOnlyActiveClosedAssignedAcrossLevels', (tester) async {
    final FakeCalendarRepository tasks = FakeCalendarRepository(<CalendarTask>[
      calendarTask(
        'ongoing-1',
        '进行中的目标任务',
        DateTime.utc(2026, 10, 22),
        status: TaskStatus.ongoing,
        tagColorHex: '#AABBCC',
      ),
      calendarTask(
        'closed-1',
        '已关闭的目标任务',
        DateTime.utc(2026, 10, 23),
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

    expect(find.byType(CalendarContinuousMonthView), findsOneWidget);
    expectMonthTaskBarPresent(
      tester,
      task: taskWithId(tasks, 'ongoing-1'),
      firstVisibleDay: DateTime.utc(2026, 10, 22),
    );
    expectMonthTaskBarPresent(
      tester,
      task: taskWithId(tasks, 'closed-1'),
      firstVisibleDay: DateTime.utc(2026, 10, 23),
    );
  });

  testWidgets('crossDayBandsAndPlusNMatchOwnView', (tester) async {
    final FakeCalendarRepository tasks = FakeCalendarRepository(<CalendarTask>[
      calendarTask(
        'span-1',
        '跨天任务',
        DateTime.utc(2026, 10, 19),
        end: DateTime.utc(2026, 10, 22),
        status: TaskStatus.ongoing,
      ),
      for (int i = 1; i <= 5; i++)
        calendarTask(
          'many-$i',
          '同日任务 $i',
          DateTime.utc(2026, 10, 22),
          status: TaskStatus.ongoing,
        ),
    ]);
    await pumpPersonCalendar(
      tester,
      tasks: tasks,
      journals: FakePersonJournalRepository(),
      onOpenTask: (_) {},
    );

    expectMonthTaskBarPresent(
      tester,
      task: taskWithId(tasks, 'span-1'),
      firstVisibleDay: DateTime.utc(2026, 10, 19),
    );
    expect(
      find.byKey(CalendarKeys.hiddenHint(DateTime.utc(2026, 10, 22))),
      findsOneWidget,
    );
    expect(find.byType(CalendarContinuousMonthView), findsOneWidget);
  });

  testWidgets('businessWallClockDrivesDayWeekMonthAndToday', (tester) async {
    // UTC 2026-10-14 17:00 = 业务时区（默认 +08:00）2026-10-15 01:00。
    final CalendarClock businessClock = CalendarClock(
      now: () => DateTime.utc(2026, 10, 14, 17),
    );
    final FakeCalendarRepository tasks = FakeCalendarRepository(<CalendarTask>[
      calendarTask(
        'business-day',
        '业务日任务',
        DateTime.utc(2026, 10, 15, 9),
        status: TaskStatus.ongoing,
      ),
    ]);
    await pumpPersonCalendar(
      tester,
      tasks: tasks,
      journals: FakePersonJournalRepository(),
      onOpenTask: (_) {},
      clock: businessClock,
    );

    expectMonthTaskBarPresent(
      tester,
      task: taskWithId(tasks, 'business-day'),
      firstVisibleDay: DateTime.utc(2026, 10, 15),
    );
    expect(
      tester
          .widget<JournalDayMarker>(
            find.byKey(const ValueKey('person-calendar-day-marker-15')),
          )
          .isToday,
      isTrue,
    );
    expect(
      tester
          .widget<JournalDayMarker>(
            find.byKey(const ValueKey('person-calendar-day-marker-16')),
          )
          .isToday,
      isFalse,
    );
  });

  testWidgets('narrowScaledSingleColumnTaskBarHasReadableLabel', (
    tester,
  ) async {
    await pumpPersonCalendar(
      tester,
      tasks: targetTasks(),
      journals: FakePersonJournalRepository(),
      onOpenTask: (_) {},
      size: const Size(360, 800),
      scale: 1.3,
    );
    final Finder bar = find.byKey(
      CalendarKeys.monthTaskBar('t-1', targetToday),
    );
    expect(bar, findsOneWidget);
    final Finder label = find.descendant(of: bar, matching: find.byType(Text));
    expect(label, findsOneWidget);
    final String rendered = tester.widget<Text>(label).data!;
    expect(rendered, isNotEmpty);
    expect(rendered, anyOf('目标员工任务', endsWith('…')));
  });
}
