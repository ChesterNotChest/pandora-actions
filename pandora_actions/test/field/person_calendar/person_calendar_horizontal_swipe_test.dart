import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/calendar/calendar_day_view.dart';
import 'package:pandora_actions/field/features/calendar/calendar_metrics.dart';
import 'package:pandora_actions/field/features/calendar/calendar_month_view.dart';
import 'package:pandora_actions/field/features/calendar/calendar_week_view.dart';

import '../calendar/calendar_test_support.dart';
import 'support/person_calendar_support.dart';

Finder swipeSurface() => find.byKey(const Key('person-calendar-swipe'));

Finder swipeOffset() => find.byKey(const Key('person-calendar-swipe-offset'));

String periodLabel(WidgetTester tester) => tester
    .widget<Text>(find.byKey(const Key('person-calendar-period-label')))
    .data!;

double swipeDx(WidgetTester tester) =>
    tester.widget<Transform>(swipeOffset()).transform.storage[12];

Future<void> switchMode(WidgetTester tester, String mode) async {
  await tester.tap(find.byKey(ValueKey<String>('person-calendar-mode-$mode')));
  await tester.pumpAndSettle();
}

Future<void> swipe(WidgetTester tester, double dx) async {
  await tester.drag(swipeSurface(), Offset(dx, 0));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('monthSwipeLeftAdvancesMonthAndSwipeRightReturns', (
    tester,
  ) async {
    await pumpPersonCalendar(
      tester,
      tasks: targetTasks(),
      journals: FakePersonJournalRepository(),
    );
    expect(find.byType(CalendarMonthView), findsOneWidget);
    expect(periodLabel(tester), '2026.10');

    await swipe(tester, -120);
    expect(find.byType(CalendarMonthView), findsOneWidget);
    expect(periodLabel(tester), '2026.11');

    await swipe(tester, 120);
    expect(periodLabel(tester), '2026.10');
    expect(tester.takeException(), isNull);
  });

  testWidgets('weekSwipeMovesBySevenDays', (tester) async {
    await pumpPersonCalendar(
      tester,
      tasks: targetTasks(),
      journals: FakePersonJournalRepository(),
    );
    await switchMode(tester, 'week');
    expect(find.byType(CalendarWeekView), findsOneWidget);
    expect(periodLabel(tester), '10.12–10.18');

    await swipe(tester, -120);
    expect(find.byType(CalendarWeekView), findsOneWidget);
    expect(periodLabel(tester), '10.19–10.25');

    await swipe(tester, 120);
    expect(periodLabel(tester), '10.12–10.18');
    expect(tester.takeException(), isNull);
  });

  testWidgets('daySwipeMovesByOneDay', (tester) async {
    await pumpPersonCalendar(
      tester,
      tasks: targetTasks(),
      journals: FakePersonJournalRepository(),
    );
    await switchMode(tester, 'day');
    expect(find.byType(CalendarDayView), findsOneWidget);
    expect(periodLabel(tester), '10.15 周四');

    await swipe(tester, -120);
    expect(find.byType(CalendarDayView), findsOneWidget);
    expect(periodLabel(tester), '10.16 周五');

    await swipe(tester, 120);
    expect(periodLabel(tester), '10.15 周四');
    expect(tester.takeException(), isNull);
  });

  testWidgets('swipeAndButtonsShareSamePeriodLogic', (tester) async {
    await pumpPersonCalendar(
      tester,
      tasks: targetTasks(),
      journals: FakePersonJournalRepository(),
    );
    expect(periodLabel(tester), '2026.10');

    await swipe(tester, -120);
    expect(periodLabel(tester), '2026.11');

    await tester.tap(find.byKey(CalendarKeys.previousMonth));
    await tester.pumpAndSettle();
    expect(periodLabel(tester), '2026.10');

    await tester.tap(find.byKey(CalendarKeys.nextMonth));
    await tester.pumpAndSettle();
    expect(periodLabel(tester), '2026.11');
    expect(tester.takeException(), isNull);
  });

  testWidgets('dragFollowsFingerThenReboundsWithoutAdvancing', (tester) async {
    await pumpPersonCalendar(
      tester,
      tasks: targetTasks(),
      journals: FakePersonJournalRepository(),
    );
    expect(
      MediaQuery.maybeDisableAnimationsOf(tester.element(swipeSurface())),
      isFalse,
    );
    final double restDx = swipeDx(tester);
    final TestGesture gesture = await tester.startGesture(
      tester.getCenter(swipeSurface()),
    );
    // 第一段位移让水平 recognizer 赢得 arena，第二段才进入跟手更新。
    await gesture.moveBy(const Offset(-30, 0));
    await tester.pump();
    await gesture.moveBy(const Offset(-20, 0));
    await tester.pump();

    expect(periodLabel(tester), '2026.10');
    expect(swipeDx(tester), lessThan(restDx - 15));

    await gesture.up();
    await tester.pumpAndSettle();
    expect(periodLabel(tester), '2026.10');
    expect(swipeDx(tester), closeTo(restDx, 0.5));
    expect(tester.takeException(), isNull);
  });

  testWidgets('verticalScrollAndTaskTapDoNotAdvancePeriod', (tester) async {
    final List<String> opened = <String>[];
    final FakeCalendarRepository tasks = targetTasks();
    await pumpPersonCalendar(
      tester,
      tasks: tasks,
      journals: FakePersonJournalRepository(),
      onOpenTask: opened.add,
    );

    await tester.drag(swipeSurface(), const Offset(0, -160));
    await tester.pumpAndSettle();
    expect(periodLabel(tester), '2026.10');

    await switchMode(tester, 'week');
    expect(periodLabel(tester), '10.12–10.18');
    await tester.drag(swipeSurface(), const Offset(0, -160));
    await tester.pumpAndSettle();
    expect(periodLabel(tester), '10.12–10.18');

    await switchMode(tester, 'day');
    expect(periodLabel(tester), '10.15 周四');
    await tester.drag(swipeSurface(), const Offset(0, -160));
    await tester.pumpAndSettle();
    expect(periodLabel(tester), '10.15 周四');

    await switchMode(tester, 'month');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(CalendarKeys.monthTaskBar('t-1', targetToday)));
    await tester.pumpAndSettle();
    expect(opened, <String>['t-1']);
    expect(periodLabel(tester), '2026.10');
    expect(tester.takeException(), isNull);
  });

  testWidgets('reducedMotionStillAdvancesWithoutIntermediateFollowOffset', (
    tester,
  ) async {
    await pumpPersonCalendar(
      tester,
      tasks: targetTasks(),
      journals: FakePersonJournalRepository(),
      disableAnimations: true,
    );
    expect(periodLabel(tester), '2026.10');

    final TestGesture gesture = await tester.startGesture(
      tester.getCenter(swipeSurface()),
    );
    await gesture.moveBy(const Offset(-30, 0));
    await tester.pump();
    expect(swipeDx(tester), 0);
    expect(periodLabel(tester), '2026.10');
    await gesture.up();
    await tester.pumpAndSettle();
    expect(periodLabel(tester), '2026.10');

    await swipe(tester, -120);
    expect(periodLabel(tester), '2026.11');
    expect(tester.takeException(), isNull);
  });
}
