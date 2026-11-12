import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/calendar/calendar_layout.dart';
import 'package:pandora_actions/field/features/calendar/calendar_month_view.dart';
import 'package:pandora_actions/field/features/calendar/calendar_metrics.dart';

import 'package:pandora_actions/field/features/calendar/calendar_week_view.dart';
import 'package:pandora_actions/field/features/calendar/calendar_week_time_layout.dart';
import 'package:pandora_actions/field/features/calendar/calendar_controller.dart';

import 'calendar_test_support.dart';

void main() {
  testWidgets('周视图任务拖入全天区域按释放日期定位', (tester) async {
    final monday = DateTime.utc(2026, 9, 14);
    final task = calendarTask(
      'week',
      '任务',
      monday.add(const Duration(hours: 9)),
      end: monday.add(const Duration(hours: 10)),
    );
    DateTime? target;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CalendarTaskMoveScope(
            onMove: (_, day) => target = day,
            child: CalendarWeekView(
              weekStart: monday,
              today: monday,
              selectedDay: monday,
              layout: CalendarWeekTimeLayout.compute(
                weekStart: monday,
                tasks: [
                  task,
                  calendarTask(
                    'full',
                    '全天',
                    monday.add(const Duration(days: 3)),
                    end: monday.add(const Duration(days: 4)),
                  ),
                ],
              ),
              phase: CalendarPagePhase.ready,
              failure: null,
              truncated: false,
              onRetry: () {},
              onOpenDay: (_) {},
              onOpenTask: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final origin = tester.getCenter(find.byKey(CalendarKeys.weekBar('week')));
    final day = monday.add(const Duration(days: 2));
    final destination = tester.getCenter(
      find.byKey(CalendarKeys.weekAllDayColumn(day)),
    );
    final gesture = await tester.startGesture(origin);
    await tester.pump(const Duration(milliseconds: 600));
    await gesture.moveTo(destination);
    await tester.pump();
    await gesture.up();
    await tester.pump();
    expect(target, day);
  });

  testWidgets('拖到被任务条覆盖的日期仍按释放列定位', (tester) async {
    final monday = DateTime.utc(2026, 9, 14);
    final days = List.generate(7, (i) => monday.add(Duration(days: i)));
    final source = calendarTask('a', '源任务', days[0]);
    final other = calendarTask('b', '遮挡任务', days[2]);
    MonthBandSegment segment(task, int col) => MonthBandSegment(
      task: task,
      weekIndex: 0,
      weekStart: monday,
      startColumn: col,
      endColumn: col,
      firstVisibleDay: days[col],
      lastVisibleDay: days[col],
      lane: 0,
      paintIndex: col,
      continuesBefore: false,
      continuesAfter: false,
      order: col,
    );
    DateTime? target;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CalendarTaskMoveScope(
            onMove: (_, day) => target = day,
            child: CalendarMonthWeekRow(
              compact: false,
              week: 0,
              days: days,
              bands: MonthWeekBands(
                weekIndex: 0,
                weekStart: monday,
                segments: [segment(source, 0), segment(other, 2)],
                hiddenCounts: const {},
                laneCount: 1,
              ),
              month: monday,
              today: monday,
              selectedDay: monday,
              weekHeight: 140,
              onOpenWeek: (_) {},
              onSelectDay: null,
              onOpenTask: null,
              onOpenDayTasks: null,
              dayDecorator: null,
              hasJournalDay: null,
              onOpenJournalDay: null,
            ),
          ),
        ),
      ),
    );
    final origin = tester.getCenter(
      find.byKey(CalendarKeys.monthTaskBar('a', days[0])),
    );
    final destination = tester.getCenter(
      find.byKey(CalendarKeys.monthTaskBar('b', days[2])),
    );
    final gesture = await tester.startGesture(origin);
    await tester.pump(const Duration(milliseconds: 600));
    await gesture.moveTo(destination);
    await tester.pump();
    await gesture.up();
    await tester.pump();
    expect(target, days[2]);
  });
}
