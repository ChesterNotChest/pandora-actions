import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/field/features/calendar/calendar_metrics.dart';
import 'package:pandora_actions/field/navigation/field_page_visibility.dart';
import 'package:pandora_actions/field/pages/field_calendar_page.dart';

import 'calendar_test_support.dart';

void main() {
  const Key swipeKey = Key('calendar-period-swipe');

  ScrollableState monthScrollable(WidgetTester tester) =>
      tester.state<ScrollableState>(
        find.descendant(
          of: find.byKey(CalendarKeys.monthGrid),
          matching: find.byType(Scrollable),
        ),
      );

  testWidgets('月视图滚动后页面被覆盖再返回：保持真实落点，不回到月初', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final FieldPageVisibilityController visibility =
        FieldPageVisibilityController(visible: true);
    addTearDown(visibility.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: ValueListenableBuilder<bool>(
          valueListenable: visibility.visible,
          child: FieldCalendarPage(
            repository: FakeCalendarRepository(),
            clock: fixedClock(defaultBusinessToday),
          ),
          builder: (BuildContext context, bool visible, Widget? child) =>
              FieldPageScope(
                controller: visibility,
                isVisible: visible,
                child: child!,
              ),
        ),
      ),
    );
    await tester.pump();

    await tester.drag(find.byKey(swipeKey), const Offset(0, -800));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    final double pixelsBefore = monthScrollable(tester).position.pixels;
    expect(pixelsBefore, greaterThan(500));
    expect(find.text('2026.10'), findsOneWidget);

    visibility.markHidden();
    await tester.pump();
    visibility.markVisible();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(monthScrollable(tester).position.pixels, closeTo(pixelsBefore, 0.5));
    expect(find.text('2026.10'), findsOneWidget);
    expect(find.byKey(CalendarKeys.monthGrid), findsOneWidget);
    expect(tester.takeException(), isNull);
    await disposeCalendarPage(tester);
  });

  testWidgets('减少动画：短拖仍保留中间位置，继续滚动可跨月', (WidgetTester tester) async {
    await pumpCalendarPage(
      tester,
      repository: FakeCalendarRepository(),
      size: const Size(390, 844),
      disableAnimations: true,
    );
    final ScrollableState scrollable = monthScrollable(tester);
    final Finder day = find.byKey(
      CalendarKeys.dayCell(DateTime.utc(2026, 9, 15)),
    );
    final double before = tester.getTopLeft(day).dy;

    final TestGesture gesture = await tester.startGesture(
      tester.getCenter(day),
    );
    await gesture.moveBy(const Offset(0, -30));
    await tester.pump();
    final double afterDrag = tester.getTopLeft(day).dy;
    expect(afterDrag, lessThan(before - 5));
    await gesture.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.getTopLeft(day).dy, closeTo(afterDrag, 0.5));
    expect(scrollable.position.pixels, greaterThan(0));

    await scrollCalendarToAdjacentMonth(tester, forward: true);
    await tester.pump();
    expect(find.text('2026.10'), findsOneWidget);
    expect(scrollable.position.pixels, greaterThan(0));
    expect(tester.takeException(), isNull);
    await disposeCalendarPage(tester);
  });
}
