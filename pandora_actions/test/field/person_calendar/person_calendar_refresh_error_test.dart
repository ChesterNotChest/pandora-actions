import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/ui/pull_to_refresh.dart';
import 'package:pandora_actions/core/ui/refresh_control.dart';
import 'package:pandora_actions/field/features/calendar/calendar_metrics.dart';
import 'package:pandora_actions/field/features/calendar/calendar_repository.dart';

import '../calendar/calendar_test_support.dart';
import 'support/person_calendar_support.dart';

void main() {
  testWidgets('sameWindowRefresh500KeepsVerifiedDataNotFakeEmptyOrSuccess', (
    tester,
  ) async {
    final FakeCalendarRepository tasks = targetTasks();
    await pumpPersonCalendar(
      tester,
      tasks: tasks,
      journals: FakePersonJournalRepository(),
    );
    expect(
      find.byKey(CalendarKeys.monthTaskBar('t-1', targetToday)),
      findsOneWidget,
    );

    tasks.failure = const CalendarFailure(CalendarFailureKind.unknown, '刷新失败');
    final State<StatefulWidget> refreshState = tester.state(
      find.byType(PullToRefresh),
    );
    await (refreshState as RefreshHost).triggerRefresh();
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('person-calendar-refresh-error')),
      findsOneWidget,
    );
    expect(
      find.byKey(CalendarKeys.monthTaskBar('t-1', targetToday)),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('person-contact-completion-card')),
      findsOneWidget,
    );
    expect(find.text('员工视图读取失败'), findsNothing);
  });
}
