import 'package:pandora_actions/field/features/calendar/calendar_continuous_month_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/calendar/calendar_metrics.dart';
import 'package:pandora_actions/field/features/calendar/calendar_week_view.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_day_marker.dart';

import 'support/person_calendar_support.dart';

Finder modeKey(String mode) =>
    find.byKey(ValueKey<String>('person-calendar-mode-$mode'));

String periodLabel(WidgetTester tester) => tester
    .widget<Text>(find.byKey(const Key('person-calendar-period-label')))
    .data!;

void main() {
  testWidgets('selectedDayAnchorDefaultsToBusinessTodayAndClampsMonth', (
    tester,
  ) async {
    await pumpPersonCalendar(
      tester,
      tasks: targetTasks(),
      journals: FakePersonJournalRepository(),
    );
    expect(find.byType(CalendarContinuousMonthView), findsOneWidget);
    expect(periodLabel(tester), '2026.10');
    expect(
      tester
          .widget<JournalDayMarker>(
            find.byKey(const ValueKey('person-calendar-day-marker-15')),
          )
          .isToday,
      isTrue,
    );
    expect(
      find.byKey(CalendarKeys.dayCell(DateTime.utc(2026, 10, 15))),
      findsOneWidget,
    );

    final Finder monthEnd = find.byKey(
      CalendarKeys.dayCell(DateTime.utc(2026, 10, 31)),
    );
    await revealPersonCalendarDay(
      tester,
      DateTime.utc(2026, 10, 31),
      forward: true,
    );
    await tester.tap(monthEnd);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(CalendarKeys.nextMonth));
    await tester.pumpAndSettle();
    expect(periodLabel(tester), '2026.11');
    await tester.tap(modeKey('day'));
    await tester.pumpAndSettle();
    expect(periodLabel(tester), '11.30 周一');
    expect(
      tester
          .widget<Text>(
            find.byKey(const Key('person-calendar-day-journal-status')),
          )
          .data,
      contains('2026.11.30'),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'switchesModeWithoutChangingSelectedDayAndWeekStatsUseMondayMonth',
    (tester) async {
      final FakePersonOverviewRepository overview =
          FakePersonOverviewRepository();
      await pumpPersonCalendar(
        tester,
        tasks: targetTasks(),
        journals: FakePersonJournalRepository(),
        overview: overview,
      );

      await tester.tap(find.byKey(CalendarKeys.previousMonth));
      await tester.pumpAndSettle();
      expect(periodLabel(tester), '2026.09');
      await revealPersonCalendarDay(
        tester,
        DateTime.utc(2026, 9, 30),
        forward: true,
      );
      await tester.tap(
        find.byKey(CalendarKeys.dayCell(DateTime.utc(2026, 9, 30))),
      );
      await tester.pumpAndSettle();
      expect(periodLabel(tester), '2026.09');
      expect(overview.calls.last.month, DateTime.utc(2026, 9));

      await tester.tap(modeKey('week'));
      await tester.pumpAndSettle();
      expect(find.byType(CalendarWeekView), findsOneWidget);
      expect(periodLabel(tester), '09.28–10.04');
      expect(overview.calls.last.month, DateTime.utc(2026, 9));

      await tester.tap(modeKey('day'));
      await tester.pumpAndSettle();
      expect(periodLabel(tester), '09.30 周三', reason: '切换模式不改变 selectedDay');
      expect(overview.calls.last.month, DateTime.utc(2026, 9));

      await tester.tap(find.byKey(CalendarKeys.nextMonth));
      await tester.pumpAndSettle();
      expect(periodLabel(tester), '10.01 周四', reason: '日视图翻日为 +1');
      expect(
        tester
            .widget<Text>(
              find.byKey(const Key('person-calendar-day-journal-status')),
            )
            .data,
        contains('2026.10.01'),
      );
      expect(overview.calls.last.month, DateTime.utc(2026, 10));
    },
  );
}
