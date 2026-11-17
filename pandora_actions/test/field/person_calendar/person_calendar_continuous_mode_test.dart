import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/calendar/calendar_metrics.dart';
import 'package:pandora_actions/field/features/calendar/calendar_day_view.dart';
import 'package:pandora_actions/field/features/calendar/calendar_week_view.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_entry.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_failure.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_day_marker.dart';

import '../calendar/calendar_test_support.dart';
import 'support/person_calendar_support.dart';

void main() {
  testWidgets('主视图页眉切换月周日，移除月翻页箭头', (tester) async {
    await pumpCalendarPage(tester, repository: FakeCalendarRepository());
    await tester.pumpAndSettle();
    expect(find.byKey(CalendarKeys.previousMonth), findsNothing);
    expect(find.byKey(CalendarKeys.nextMonth), findsNothing);
    await tester.tap(find.byKey(const Key('calendar-mode-week')));
    await tester.pumpAndSettle();
    expect(find.byType(CalendarWeekView), findsOneWidget);
    await tester.tap(find.byKey(const Key('calendar-mode-day')));
    await tester.pumpAndSettle();
    expect(find.byType(CalendarDayView), findsOneWidget);
    await tester.tap(find.byKey(const Key('calendar-mode-month')));
    await tester.pumpAndSettle();
    expect(find.byKey(CalendarKeys.monthGrid), findsOneWidget);
  });

  testWidgets('员工日历双向连续跨月，页面外壳稳定且按目标人员取日志', (tester) async {
    final journals = FakePersonJournalRepository();
    final overview = FakePersonOverviewRepository();
    await pumpPersonCalendar(
      tester,
      tasks: targetTasks(),
      journals: journals,
      overview: overview,
    );
    await tester.pumpAndSettle();
    expect(find.text('上下滑动查看整月'), findsNothing);
    final card = find.byKey(const Key('person-calendar-card'));
    final rect = tester.getRect(card);
    final scroll = tester.state<ScrollableState>(
      find
          .descendant(
            of: find.byKey(CalendarKeys.monthGrid),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    final double initial = scroll.position.pixels;
    await tester.drag(
      find.byKey(CalendarKeys.monthGrid),
      const Offset(0, -600),
    );
    await tester.pumpAndSettle();
    final double forward = scroll.position.pixels;
    expect(forward, greaterThan(initial + 250));
    expect(tester.getRect(card), rect);
    expect(journals.calls.every((c) => c.creatorId == '77'), isTrue);
    expect(
      journals.calls.any((c) => c.month.isAfter(DateTime.utc(2026, 10))),
      isTrue,
    );
    await tester.drag(find.byKey(CalendarKeys.monthGrid), const Offset(0, 600));
    await tester.pumpAndSettle();
    expect(scroll.position.pixels, lessThan(forward - 250));
    expect(tester.getRect(card), rect);
    expect(tester.takeException(), isNull);
  });

  testWidgets('大字号员工日历跨年连续滚动，短拖不吸附', (tester) async {
    final journals = FakePersonJournalRepository();
    await pumpPersonCalendar(
      tester,
      tasks: targetTasks(),
      journals: journals,
      clock: fixedClock(DateTime.utc(2026, 12, 20)),
      size: const Size(360, 800),
      scale: 1.3,
    );
    final Finder grid = find.byKey(CalendarKeys.monthGrid);
    final ScrollableState scrollable = tester.state<ScrollableState>(
      find.descendant(of: grid, matching: find.byType(Scrollable)).first,
    );
    final double before = scrollable.position.pixels;
    final TestGesture gesture = await tester.startGesture(
      tester.getCenter(grid),
    );
    await gesture.moveBy(const Offset(0, -25));
    await tester.pump();
    final double dragged = scrollable.position.pixels;
    await gesture.up();
    await tester.pumpAndSettle();
    expect(dragged, greaterThan(before));
    expect(scrollable.position.pixels, closeTo(dragged, 1));
    for (int i = 0; i < 5; i++) {
      await tester.drag(grid, const Offset(0, -400));
      await tester.pumpAndSettle();
    }
    expect(journals.calls.any((call) => call.month.year == 2027), isTrue);
    for (int i = 0; i < 7; i++) {
      await tester.drag(grid, const Offset(0, 400));
      await tester.pumpAndSettle();
    }
    expect(scrollable.position.pixels, lessThan(before));
    expect(tester.takeException(), isNull);
  });

  testWidgets('连续滚动时日志读取被拒绝清空旧授权内容', (tester) async {
    final FakePersonJournalRepository journals = FakePersonJournalRepository(
      months: <DateTime, List<JournalSummary>>{
        DateTime.utc(2026, 10): <JournalSummary>[
          targetJournal('j-15', targetToday),
        ],
      },
    );
    await pumpPersonCalendar(
      tester,
      tasks: targetTasks(),
      journals: journals,
      onOpenJournal: (_) {},
    );

    expect(find.text('张三'), findsOneWidget);
    expect(
      find.byKey(CalendarKeys.monthTaskBar('t-1', targetToday)),
      findsOneWidget,
    );
    expect(find.byType(JournalDayMarker), findsWidgets);

    // 10 月已授权并完成渲染；继续向下滚动时 11 月日志读取被拒绝。
    journals.failure = const JournalFailure(
      JournalFailureKind.permissionDenied,
      '无权查看该员工日志',
    );
    final Finder grid = find.byKey(CalendarKeys.monthGrid);
    for (int i = 0; i < 8 && find.text('没有访问权限').evaluate().isEmpty; i++) {
      await tester.drag(grid, const Offset(0, -600));
      await tester.pumpAndSettle();
    }

    expect(find.text('没有访问权限'), findsOneWidget);
    expect(find.byKey(const Key('person-detail-identity')), findsNothing);
    expect(
      find.byKey(const Key('person-contact-completion-card')),
      findsNothing,
    );
    expect(find.byKey(const Key('person-calendar-card')), findsNothing);
    expect(find.byType(JournalDayMarker), findsNothing);
    expect(find.text('张三'), findsNothing);
    expect(find.text('13800000000'), findsNothing);
    expect(find.text('zhangsan@example.com'), findsNothing);
    expect(
      find.byKey(CalendarKeys.monthTaskBar('t-1', targetToday)),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });
}
