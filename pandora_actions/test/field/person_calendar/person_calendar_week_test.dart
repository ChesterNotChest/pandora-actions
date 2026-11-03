import 'package:pandora_actions/field/features/calendar/calendar_continuous_month_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/ui/task_status.dart';
import 'package:pandora_actions/field/features/calendar/calendar_metrics.dart';
import 'package:pandora_actions/field/features/calendar/calendar_models.dart';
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
    expect(find.byType(CalendarContinuousMonthView), findsNothing);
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

  testWidgets('personWeek_fourOverlaps_showThirdColumnPlus4_andPopoverAll', (
    tester,
  ) async {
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
      calendarTask(
        'overlap-c',
        '重叠任务 C',
        DateTime.utc(2026, 10, 15, 9),
        end: DateTime.utc(2026, 10, 15, 10),
        status: TaskStatus.ongoing,
        tagColorHex: '#A9B96C',
      ),
      calendarTask(
        'overlap-d',
        '重叠任务 D',
        DateTime.utc(2026, 10, 15, 9),
        end: DateTime.utc(2026, 10, 15, 10),
        status: TaskStatus.closed,
        tagColorHex: '#AF8DBC',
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
    expect(find.text('+4'), findsOneWidget);
    final Rect dayColumn = tester.getRect(
      find.byKey(CalendarKeys.weekDayColumn(targetToday)),
    );
    expect(tester.getRect(overlap).width, closeTo(dayColumn.width / 3 - 1, 2));
    await tester.tap(overlap);
    await tester.pumpAndSettle();
    expect(find.byKey(CalendarKeys.weekOverlapPopover), findsOneWidget);
    for (final String id in <String>[
      'overlap-a',
      'overlap-b',
      'overlap-c',
      'overlap-d',
    ]) {
      expect(
        find.byKey(CalendarKeys.weekOverlapPopoverItem(id)),
        findsOneWidget,
        reason: '紧凑周浮窗同样列全部活动任务：$id',
      );
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('personWeek_threeOverlaps_showThreeColumnsWithoutPlusN', (
    tester,
  ) async {
    final FakeCalendarRepository tasks = FakeCalendarRepository(<CalendarTask>[
      for (final String id in <String>['a', 'b', 'c'])
        calendarTask(
          'three-$id',
          '三列任务 $id',
          DateTime.utc(2026, 10, 15, 9),
          end: DateTime.utc(2026, 10, 15, 10),
          status: TaskStatus.ongoing,
          tagColorHex: '#AABBCC',
        ),
    ]);
    await pumpPersonCalendar(
      tester,
      tasks: tasks,
      journals: FakePersonJournalRepository(),
      onOpenTask: (_) {},
    );
    await switchWeek(tester);
    expect(
      find.byKey(CalendarKeys.weekOverlapBlock(targetToday, 9 * 60)),
      findsNothing,
    );
    for (final String id in <String>['a', 'b', 'c']) {
      expect(
        find.byKey(CalendarKeys.weekSegment('three-$id', targetToday)),
        findsOneWidget,
      );
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('personWeek_longAB_stayContinuousInCompactHeight396', (
    tester,
  ) async {
    final FakeCalendarRepository tasks = FakeCalendarRepository(<CalendarTask>[
      calendarTask(
        'long-a',
        '长任务 A',
        DateTime.utc(2026, 10, 15, 9),
        end: DateTime.utc(2026, 10, 15, 18),
        status: TaskStatus.ongoing,
        tagColorHex: '#AABBCC',
      ),
      calendarTask(
        'long-b',
        '长任务 B',
        DateTime.utc(2026, 10, 15, 10),
        end: DateTime.utc(2026, 10, 15, 18),
        status: TaskStatus.ongoing,
        tagColorHex: '#CCBBAA',
      ),
      calendarTask(
        'long-c',
        '长任务 C',
        DateTime.utc(2026, 10, 15, 10),
        end: DateTime.utc(2026, 10, 15, 18),
        status: TaskStatus.ongoing,
        tagColorHex: '#A9B96C',
      ),
      calendarTask(
        'long-d',
        '局部 D',
        DateTime.utc(2026, 10, 15, 11),
        end: DateTime.utc(2026, 10, 15, 12),
        status: TaskStatus.closed,
        tagColorHex: '#AF8DBC',
      ),
    ]);
    await pumpPersonCalendar(
      tester,
      tasks: tasks,
      journals: FakePersonJournalRepository(),
      onOpenTask: (_) {},
    );
    await switchWeek(tester);
    final Finder a = find.byKey(
      CalendarKeys.weekTaskPiece('long-a', targetToday, 9 * 60),
    );
    final Finder b = find.byKey(
      CalendarKeys.weekTaskPiece('long-b', targetToday, 10 * 60),
    );
    expect(a, findsOneWidget);
    expect(b, findsOneWidget);
    expect(
      find.byKey(CalendarKeys.weekTaskPiece('long-a', targetToday, 11 * 60)),
      findsNothing,
      reason: 'A 在紧凑周中同样合并为一个连续矩形',
    );
    final Rect aRect = tester.getRect(a);
    final Rect bRect = tester.getRect(b);
    expect(aRect.height, closeTo(9 * 36, 2));
    expect(aRect.width, closeTo(bRect.width, 0.5));
    expect(
      tester.getSize(find.byKey(const Key('person-calendar-card'))).height,
      396,
    );
    expect(tester.takeException(), isNull);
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
