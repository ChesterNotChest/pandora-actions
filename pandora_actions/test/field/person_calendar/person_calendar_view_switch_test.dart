import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/calendar/calendar_day_view.dart';
import 'package:pandora_actions/field/features/calendar/calendar_continuous_month_view.dart';
import 'package:pandora_actions/field/features/calendar/calendar_week_view.dart';

import 'support/person_calendar_support.dart';

Finder modeKey(String mode) =>
    find.byKey(ValueKey<String>('person-calendar-mode-$mode'));

Future<void> switchMode(WidgetTester tester, String mode) async {
  await tester.tap(modeKey(mode));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('switchesDayWeekMonthAndKeepsTargetAnchorAndGrid', (
    tester,
  ) async {
    await pumpPersonCalendar(
      tester,
      tasks: targetTasks(),
      journals: FakePersonJournalRepository(),
      onOpenTask: (_) {},
    );
    final Finder card = find.byKey(const Key('person-calendar-card'));
    expect(find.byType(CalendarContinuousMonthView), findsOneWidget);
    expect(tester.getSize(card).height, 396);

    await switchMode(tester, 'week');
    expect(find.byType(CalendarWeekView), findsOneWidget);
    expect(find.byType(CalendarContinuousMonthView), findsNothing);
    expect(find.byType(CalendarDayView), findsNothing);
    expect(tester.getSize(card).height, 396);

    await switchMode(tester, 'day');
    expect(find.byType(CalendarDayView), findsOneWidget);
    expect(find.byType(CalendarWeekView), findsNothing);
    expect(
      find.byKey(const Key('person-calendar-day-journal')),
      findsOneWidget,
    );

    await switchMode(tester, 'month');
    expect(find.byType(CalendarContinuousMonthView), findsOneWidget);
    expect(
      tester
          .widget<Text>(find.byKey(const Key('person-calendar-period-label')))
          .data,
      '2026.10',
    );
    expect(
      find.byKey(const Key('person-contact-completion-card')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
