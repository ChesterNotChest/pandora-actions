import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/calendar/calendar_metrics.dart';
import 'package:pandora_actions/field/features/holiday/holiday_models.dart';
import 'package:pandora_actions/field/features/holiday/holiday_store.dart';

import '../holiday/support.dart';
import 'calendar_test_support.dart';

void main() {
  testWidgets('恢复月视图时重读过期节假日标记', (tester) async {
    final DateTime day = defaultBusinessToday;
    DateTime now = DateTime.utc(2026, 9, 1);
    final repository = FakeHolidayCalendarRepository();
    final tasks = FakeCalendarRepository();
    final store = HolidayCalendarStore(
      repository: repository,
      clock: () => now,
    );
    addTearDown(store.dispose);
    addTearDown(
      () => tester.binding.handleAppLifecycleStateChanged(
        AppLifecycleState.resumed,
      ),
    );
    await pumpCalendarPage(
      tester,
      repository: tasks,
      holidayCalendarStore: store,
    );
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(CalendarKeys.holidayBadge(day)), findsNothing);
    final int before = repository.reads.length;
    repository.days[day] = holidayDay(day, HolidayCalendarKind.holidayRest);
    tasks.tasks = [calendarTask('1', '恢复后更新的任务', day)];
    now = now.add(const Duration(hours: 2));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(repository.reads.length, greaterThan(before));
    expect(find.byKey(CalendarKeys.holidayBadge(day)), findsOneWidget);
    expect(find.textContaining('恢复后更新的任务'), findsWidgets);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
