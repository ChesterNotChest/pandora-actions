import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/calendar/calendar_metrics.dart';
import 'package:pandora_actions/field/features/calendar/calendar_models.dart';

import '../calendar/calendar_test_support.dart';
import 'support/person_calendar_support.dart';

void main() {
  testWidgets('默认参数人员月历保留+n状态层和点击', (WidgetTester tester) async {
    final List<String> opened = <String>[];
    final DateTime day = targetToday;
    final FakeCalendarRepository tasks = FakeCalendarRepository(<CalendarTask>[
      calendarTask('p1', '人员任务一', day),
      calendarTask('p2', '人员任务二', day.add(const Duration(hours: 1))),
      calendarTask('p3', '人员任务三', day.add(const Duration(hours: 2))),
      calendarTask('p4', '人员任务四', day.add(const Duration(hours: 3))),
    ]);
    await pumpPersonCalendar(
      tester,
      tasks: tasks,
      journals: FakePersonJournalRepository(),
      overview: FakePersonOverviewRepository(),
      onOpenTask: opened.add,
    );
    expect(find.text('+1'), findsOneWidget);
    await tester.tap(find.byKey(CalendarKeys.monthTaskBar('p1', day)));
    await tester.pump();
    expect(opened, <String>['p1']);
    expect(tester.takeException(), isNull);
  });
}
