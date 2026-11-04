import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/calendar/calendar_metrics.dart';
import 'package:pandora_actions/field/features/calendar/calendar_models.dart';
import 'package:pandora_actions/field/features/calendar/calendar_week_view.dart';

import 'calendar_test_support.dart';

void main() {
  testWidgets('默认overlay为空且laneCount为3时任务月历保留+n状态层和点击', (
    WidgetTester tester,
  ) async {
    final DateTime day = DateTime.utc(2026, 9, 15);
    final FakeCalendarRepository repo = FakeCalendarRepository(<CalendarTask>[
      calendarTask('t1', '任务一', DateTime.utc(2026, 9, 15, 1)),
      calendarTask('t2', '任务二', DateTime.utc(2026, 9, 15, 2)),
      calendarTask('t3', '任务三', DateTime.utc(2026, 9, 15, 3)),
      calendarTask('t4', '任务四', DateTime.utc(2026, 9, 15, 4)),
    ]);
    final Completer<void> gate = Completer<void>();
    repo.gate = gate;
    await pumpCalendarPage(tester, repository: repo);
    await tester.pump();
    expect(find.text('正在读取本月任务…'), findsOneWidget);
    gate.complete();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('+1'), findsOneWidget);
    expect(find.byKey(CalendarKeys.statusStrip), findsNothing);
    await tester.tap(find.byKey(CalendarKeys.monthTaskBar('t1', day)));
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.byType(CalendarWeekView), findsOneWidget);
    await disposeCalendarPage(tester);
  });
}
