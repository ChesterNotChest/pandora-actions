import 'package:pandora_actions/field/features/calendar/calendar_month_view.dart';
import 'package:pandora_actions/field/features/calendar/calendar_continuous_month_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/calendar/calendar_metrics.dart';
import 'package:pandora_actions/field/features/calendar/calendar_models.dart';

import '../calendar/calendar_test_support.dart';
import 'support/person_calendar_support.dart';

void main() {
  testWidgets('personDetailFirstWith358x396BoundedCalendarAndInternalScroll', (
    tester,
  ) async {
    await pumpPersonCalendar(
      tester,
      tasks: targetTasks(),
      journals: FakePersonJournalRepository(),
    );
    final Finder card = find.byKey(const Key('person-calendar-card'));
    final Finder contact = find.byKey(
      const Key('person-contact-completion-card'),
    );
    expect(tester.getSize(card).height, 396);
    expect(tester.getSize(card).width, lessThanOrEqualTo(358));
    expect(tester.getTopLeft(contact).dy, lessThan(tester.getTopLeft(card).dy));
    expect(find.byKey(const Key('person-calendar-frame')), findsOneWidget);
    expect(find.byType(CalendarContinuousMonthView), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(CalendarContinuousMonthView),
        matching: find.byType(Scrollable),
      ),
      findsWidgets,
      reason: '固定卡内月份内容必须有内部滚动',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'horizontalContactCompletionCardMatchesApprovedGeometryAt390And360Text130',
    (tester) async {
      await pumpPersonCalendar(
        tester,
        tasks: targetTasks(),
        journals: FakePersonJournalRepository(),
        overview: FakePersonOverviewRepository(
          overview: sampleOverview(completed: 21, executable: 24),
        ),
      );
      final Finder card = find.byKey(
        const Key('person-contact-completion-card'),
      );
      expect(tester.getSize(card).width, 358);
      expect(tester.getSize(card).height, 112);
      expect(find.text('联系方式'), findsOneWidget);
      expect(find.text('zhangsan@example.com'), findsOneWidget);
      expect(find.byKey(const Key('person-contact-title')), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const Key('person-contact-month'))).data,
        '2026年10月 · 完成率',
      );
      expect(
        tester.widget<Text>(find.byKey(const Key('person-contact-rate'))).data,
        '88%',
      );
      expect(
        tester.widget<Text>(find.byKey(const Key('person-contact-count'))).data,
        '21/24',
      );
      expect(
        tester.getSize(find.byKey(const Key('person-contact-progress'))),
        const Size(80, 4),
      );
      expect(find.text('姓名'), findsNothing);
      expect(find.text('张三'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await pumpPersonCalendar(
        tester,
        tasks: targetTasks(),
        journals: FakePersonJournalRepository(),
        overview: FakePersonOverviewRepository(
          overview: sampleOverview(completed: 21, executable: 24),
        ),
        size: const Size(360, 800),
        scale: 1.3,
      );
      final Finder narrow = find.byKey(
        const Key('person-contact-completion-card'),
      );
      expect(tester.getSize(narrow).width, lessThanOrEqualTo(328));
      expect(tester.getSize(narrow).height, greaterThanOrEqualTo(112));
      expect(find.byTooltip('zhangsan@example.com'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('responsiveLayoutAt360x800Text130And390x844KeepsReadable', (
    tester,
  ) async {
    await pumpPersonCalendar(
      tester,
      tasks: targetTasks(),
      journals: FakePersonJournalRepository(),
      size: const Size(360, 800),
      scale: 1.3,
    );
    expect(
      tester.getSize(find.byKey(const Key('person-calendar-card'))).height,
      396,
    );
    expect(
      tester
          .getSize(find.byKey(const Key('person-contact-completion-card')))
          .height,
      greaterThanOrEqualTo(112),
    );
    expect(find.byKey(const Key('person-contact-phone')), findsOneWidget);
    expect(find.byKey(const Key('person-contact-email')), findsOneWidget);
    expect(
      find.byKey(const Key('person-calendar-journal-list')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);

    await pumpPersonCalendar(
      tester,
      tasks: targetTasks(),
      journals: FakePersonJournalRepository(),
      size: const Size(390, 844),
    );
    expect(
      tester.getSize(find.byKey(const Key('person-calendar-card'))).height,
      396,
    );
    expect(find.byKey(CalendarKeys.monthGrid), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('compactMonthCardKeeps3Lanes11TaskSize88RowAndThreeFullWeeks', (
    tester,
  ) async {
    await pumpPersonCalendar(
      tester,
      tasks: targetTasks(),
      journals: FakePersonJournalRepository(),
    );
    final Finder card = find.byKey(const Key('person-calendar-card'));
    expect(tester.getSize(card).height, 396);
    expect(find.byType(CalendarContinuousMonthView), findsOneWidget);
    expect(CalendarMetrics.monthLaneCount, 3);

    final Finder row = find.ancestor(
      of: find.byKey(CalendarKeys.dayCell(targetToday)),
      matching: find.byType(CalendarMonthWeekRow),
    );
    expect(row, findsOneWidget);
    expect(tester.getSize(row).height, 88);

    final Finder text = find.descendant(
      of: find.byKey(CalendarKeys.monthTaskBar('t-1', targetToday)),
      matching: find.byType(Text),
    );
    expect(text, findsOneWidget);
    expect(tester.widget<Text>(text).style!.fontSize, 11);

    final Rect viewport = tester.getRect(
      find.byType(CalendarContinuousMonthView),
    );
    int completeWeeks = 0;
    final Finder rows = find.byType(CalendarMonthWeekRow);
    for (int week = 0; week < rows.evaluate().length; week++) {
      final Rect rect = tester.getRect(rows.at(week));
      if (rect.top >= viewport.top - 0.5 &&
          rect.bottom <= viewport.bottom + 0.5) {
        completeWeeks++;
      }
    }
    expect(completeWeeks, greaterThanOrEqualTo(3));
    expect(tester.takeException(), isNull);
  });

  testWidgets('sixWeekMonthUsesSameBoundedCardAndScroll', (tester) async {
    final DateTime sixWeekDay = DateTime.utc(2026, 8, 20);
    await pumpPersonCalendar(
      tester,
      tasks: FakeCalendarRepository(<CalendarTask>[
        calendarTask('six-week-task', '六周任务', sixWeekDay),
      ]),
      journals: FakePersonJournalRepository(),
    );
    await tester.tap(find.byKey(CalendarKeys.previousMonth));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(CalendarKeys.previousMonth));
    await tester.pumpAndSettle();
    expect(
      tester.getSize(find.byKey(const Key('person-calendar-card'))).height,
      396,
    );
    expect(find.byKey(CalendarKeys.monthGrid), findsOneWidget);
    expect(CalendarMetrics.monthLaneCount, 3);
    await revealPersonCalendarDay(tester, sixWeekDay, forward: true);
    final Finder targetWeek = find.ancestor(
      of: find.byKey(CalendarKeys.dayCell(sixWeekDay)),
      matching: find.byType(CalendarMonthWeekRow),
    );
    expect(tester.getSize(targetWeek).height, 88);
    final Finder taskText = find.descendant(
      of: find.byKey(CalendarKeys.monthTaskBar('six-week-task', sixWeekDay)),
      matching: find.byType(Text),
    );
    expect(taskText, findsOneWidget);
    expect(tester.widget<Text>(taskText).style!.fontSize, 11);
    expect(tester.takeException(), isNull);
  });

  testWidgets('modeSwitchKeepsInfoAndJournalListOutsideCardStable', (
    tester,
  ) async {
    await pumpPersonCalendar(
      tester,
      tasks: targetTasks(),
      journals: FakePersonJournalRepository(),
    );
    final Rect infoBefore = tester.getRect(
      find.byKey(const Key('person-contact-completion-card')),
    );
    final Rect listBefore = tester.getRect(
      find.byKey(const Key('person-calendar-journal-list')),
    );
    for (final String mode in <String>['week', 'day', 'month']) {
      await tester.tap(
        find.byKey(ValueKey<String>('person-calendar-mode-$mode')),
      );
      await tester.pumpAndSettle();
      final Rect info = tester.getRect(
        find.byKey(const Key('person-contact-completion-card')),
      );
      final Rect list = tester.getRect(
        find.byKey(const Key('person-calendar-journal-list')),
      );
      expect(infoBefore, info);
      expect(listBefore, list);
      expect(
        tester.getSize(find.byKey(const Key('person-calendar-card'))).height,
        396,
      );
    }
    expect(tester.takeException(), isNull);
  });
}
