import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/calendar/calendar_metrics.dart';
import 'package:pandora_actions/field/features/calendar/calendar_models.dart';
import 'package:pandora_actions/field/features/calendar/calendar_repository.dart';
import 'package:pandora_actions/field/features/calendar/calendar_week_view.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_entry.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_day_marker.dart';
import 'package:pandora_actions/field/features/person_calendar/person_calendar_overview.dart';

import '../calendar/calendar_test_support.dart';
import 'support/person_calendar_support.dart';

String periodLabel(WidgetTester tester) => tester
    .widget<Text>(find.byKey(const Key('person-calendar-period-label')))
    .data!;

Finder pageScroll() =>
    find.byKey(const PageStorageKey<String>('person-calendar-scroll'));

ScrollableState outerScrollable(WidgetTester tester) =>
    tester.state<ScrollableState>(
      find
          .descendant(of: pageScroll(), matching: find.byType(Scrollable))
          .first,
    );

FakePersonOverviewRepository twoMonthOverview() => FakePersonOverviewRepository(
  months: <DateTime, PersonCalendarOverview>{
    DateTime.utc(2026, 9): sampleOverview(
      name: '九月员工',
      phone: '13900000909',
      email: 'sep@example.com',
      completed: 2,
      executable: 4,
    ),
    DateTime.utc(2026, 10): sampleOverview(
      name: '十月员工',
      phone: '13800000000',
      email: 'oct@example.com',
      completed: 1,
      executable: 3,
    ),
  },
);

FakePersonJournalRepository twoMonthJournals() => FakePersonJournalRepository(
  months: <DateTime, List<JournalSummary>>{
    DateTime.utc(2026, 9): <JournalSummary>[
      targetJournal('j-sep', DateTime.utc(2026, 9, 22), preview: '九月日志'),
    ],
    DateTime.utc(2026, 10): <JournalSummary>[
      targetJournal('j-oct', DateTime.utc(2026, 10, 22), preview: '十月日志'),
    ],
  },
);

Future<void> tapPreviousMonthAndPump(WidgetTester tester) async {
  await tester.tap(find.byKey(CalendarKeys.previousMonth));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 40));
}

Future<void> completeWindow(
  WidgetTester tester,
  Completer<void> journalGate,
  Completer<void> overviewGate,
) async {
  journalGate.complete();
  overviewGate.complete();
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('switchMonthWhileLoading_keepsAuthorizedCardAndPageRect', (
    tester,
  ) async {
    final FakePersonJournalRepository journals = twoMonthJournals();
    final FakePersonOverviewRepository overview = twoMonthOverview();
    await pumpPersonCalendar(
      tester,
      tasks: targetTasks(),
      journals: journals,
      overview: overview,
      onOpenJournal: (_) {},
      size: const Size(390, 640),
    );
    await tester.drag(
      find.byKey(const Key('person-contact-completion-card')),
      const Offset(0, -40),
    );
    await tester.pumpAndSettle();

    final Rect contactBefore = tester.getRect(
      find.byKey(const Key('person-contact-completion-card')),
    );
    final Rect cardBefore = tester.getRect(
      find.byKey(const Key('person-calendar-card')),
    );
    final double scrollBefore = outerScrollable(tester).position.pixels;
    expect(scrollBefore, greaterThan(0));

    final Completer<void> journalGate = Completer<void>();
    final Completer<void> overviewGate = Completer<void>();
    journals.gates[DateTime.utc(2026, 9)] = journalGate;
    overview.gates[DateTime.utc(2026, 9)] = overviewGate;
    await tapPreviousMonthAndPump(tester);

    expect(periodLabel(tester), '2026.09');
    expect(
      tester.getRect(find.byKey(const Key('person-contact-completion-card'))),
      contactBefore,
    );
    expect(
      tester.getRect(find.byKey(const Key('person-calendar-card'))),
      cardBefore,
    );
    expect(outerScrollable(tester).position.pixels, scrollBefore);
    expect(
      find.byKey(const Key('person-contact-completion-loading')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('person-calendar-journal-loading')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('person-detail-identity')), findsOneWidget);
    expect(find.text('员工视图读取失败'), findsNothing);
    expect(find.text('没有访问权限'), findsNothing);

    await completeWindow(tester, journalGate, overviewGate);
    expect(periodLabel(tester), '2026.09');
    expect(
      tester.widget<Text>(find.byKey(const Key('person-detail-name'))).data,
      '九月员工',
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('person-contact-rate'))).data,
      '50%',
    );
    expect(find.text('九月日志'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('switchMonthWhileLoading_hidesOldMonthData', (tester) async {
    final FakePersonJournalRepository journals = twoMonthJournals();
    final FakePersonOverviewRepository overview = twoMonthOverview();
    await pumpPersonCalendar(
      tester,
      tasks: targetTasks(),
      journals: journals,
      overview: overview,
      onOpenJournal: (_) {},
    );
    expect(find.text('33%'), findsOneWidget);

    final Completer<void> journalGate = Completer<void>();
    final Completer<void> overviewGate = Completer<void>();
    journals.gates[DateTime.utc(2026, 9)] = journalGate;
    overview.gates[DateTime.utc(2026, 9)] = overviewGate;
    await tapPreviousMonthAndPump(tester);

    expect(find.text('33%'), findsNothing);
    expect(
      find.byKey(CalendarKeys.monthTaskBar('t-1', targetToday)),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey<String>('person-calendar-journal-row-j-oct')),
      findsNothing,
    );
    expect(find.text('十月日志'), findsNothing);
    expect(find.text('2026年9月 · 日志'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (Widget widget) => widget is JournalDayMarker && widget.hasJournal,
      ),
      findsNothing,
    );

    await completeWindow(tester, journalGate, overviewGate);
    expect(find.text('九月日志'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'switchMonthWhileLoading_waitsForAllSourcesThenShowsCurrentWindow',
    (tester) async {
      final DateTime sepDay = DateTime.utc(2026, 9, 20);
      final FakeCalendarRepository tasks = FakeCalendarRepository(
        <CalendarTask>[
          calendarTask('oct-task', '十月任务', targetToday),
          calendarTask('sep-task', '九月任务', sepDay),
        ],
      );
      final FakePersonJournalRepository journals = twoMonthJournals();
      final FakePersonOverviewRepository overview = twoMonthOverview();
      await pumpPersonCalendar(
        tester,
        tasks: tasks,
        journals: journals,
        overview: overview,
        onOpenJournal: (_) {},
      );

      final Completer<void> journalGate = Completer<void>();
      final Completer<void> overviewGate = Completer<void>();
      journals.gates[DateTime.utc(2026, 9)] = journalGate;
      overview.gates[DateTime.utc(2026, 9)] = overviewGate;
      await tapPreviousMonthAndPump(tester);
      // 任务请求可以已经返回，但三源未齐备前仍不能渲染九月任务。
      expect(
        find.byKey(CalendarKeys.monthTaskBar('sep-task', sepDay)),
        findsNothing,
      );
      expect(
        find.byKey(const Key('person-contact-completion-loading')),
        findsOneWidget,
      );

      journalGate.complete();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));
      expect(
        find.byKey(CalendarKeys.monthTaskBar('sep-task', sepDay)),
        findsNothing,
        reason: '日志完成但概览未完成时仍保持局部加载',
      );

      overviewGate.complete();
      await tester.pumpAndSettle();
      expect(
        find.byKey(CalendarKeys.monthTaskBar('sep-task', sepDay)),
        findsOneWidget,
      );
      expect(find.text('50%'), findsOneWidget);
      expect(find.text('九月日志'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('sameMonthModeSwitch_keepsCardRectAndCompletionMonth', (
    tester,
  ) async {
    final FakePersonJournalRepository journals = twoMonthJournals();
    final FakePersonOverviewRepository overview = twoMonthOverview();
    await pumpPersonCalendar(
      tester,
      tasks: targetTasks(),
      journals: journals,
      overview: overview,
    );
    final Rect cardBefore = tester.getRect(
      find.byKey(const Key('person-calendar-card')),
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('person-contact-rate'))).data,
      '33%',
    );

    final Completer<void> overviewGate = Completer<void>();
    overview.gates[DateTime.utc(2026, 10)] = overviewGate;
    await tester.tap(
      find.byKey(const ValueKey<String>('person-calendar-mode-week')),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));

    expect(find.byType(CalendarWeekView), findsOneWidget);
    expect(
      tester.getRect(find.byKey(const Key('person-calendar-card'))),
      cardBefore,
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('person-contact-month'))).data,
      '2026年10月 · 完成率',
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('person-contact-rate'))).data,
      '33%',
      reason: '同月切换仍显示该月已授权完成率，不闪回旧月或空态',
    );

    overviewGate.complete();
    await tester.pumpAndSettle();
    expect(find.byType(CalendarWeekView), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('windowLoading_keepsAuthorizedContactWithoutFullPageState', (
    tester,
  ) async {
    final FakePersonJournalRepository journals = twoMonthJournals();
    final FakePersonOverviewRepository overview = twoMonthOverview();
    await pumpPersonCalendar(
      tester,
      tasks: targetTasks(),
      journals: journals,
      overview: overview,
      onOpenJournal: (_) {},
    );

    final Completer<void> journalGate = Completer<void>();
    final Completer<void> overviewGate = Completer<void>();
    journals.gates[DateTime.utc(2026, 9)] = journalGate;
    overview.gates[DateTime.utc(2026, 9)] = overviewGate;
    await tapPreviousMonthAndPump(tester);

    expect(
      tester.widget<Text>(find.byKey(const Key('person-contact-phone'))).data,
      '13800000000',
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('person-contact-email'))).data,
      'oct@example.com',
    );
    expect(find.byKey(const Key('person-detail-identity')), findsOneWidget);
    expect(find.byKey(const Key('person-calendar-card')), findsOneWidget);
    expect(find.text('员工视图读取失败'), findsNothing);
    expect(find.text('没有访问权限'), findsNothing);
    expect(find.byKey(const Key('person-calendar-frame')), findsOneWidget);

    await completeWindow(tester, journalGate, overviewGate);
    expect(
      tester.widget<Text>(find.byKey(const Key('person-contact-phone'))).data,
      '13900000909',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('windowSwitchFailure_clearsOldAuthorizedPage', (tester) async {
    final FakePersonJournalRepository journals = twoMonthJournals();
    final FakePersonOverviewRepository overview = twoMonthOverview();
    await pumpPersonCalendar(
      tester,
      tasks: targetTasks(),
      journals: journals,
      overview: overview,
      onOpenJournal: (_) {},
    );
    overview.failure = const CalendarFailure(
      CalendarFailureKind.unknown,
      '九月概览读取失败',
    );

    await tester.tap(find.byKey(CalendarKeys.previousMonth));
    await tester.pumpAndSettle();

    expect(find.text('员工视图读取失败'), findsOneWidget);
    expect(find.byKey(const Key('person-detail-identity')), findsNothing);
    expect(
      find.byKey(const Key('person-contact-completion-card')),
      findsNothing,
    );
    expect(find.byKey(const Key('person-calendar-card')), findsNothing);
    expect(find.byKey(const Key('person-calendar-journal-list')), findsNothing);
    expect(find.text('十月员工'), findsNothing);
    expect(find.text('13800000000'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('windowSwitch403_clearsPreviousAuthorizedData', (tester) async {
    final FakePersonJournalRepository journals = twoMonthJournals();
    final FakePersonOverviewRepository overview = twoMonthOverview();
    await pumpPersonCalendar(
      tester,
      tasks: targetTasks(),
      journals: journals,
      overview: overview,
      onOpenJournal: (_) {},
    );
    overview.failure = const CalendarFailure(
      CalendarFailureKind.denied,
      '权限已撤销',
    );

    await tester.tap(find.byKey(CalendarKeys.previousMonth));
    await tester.pumpAndSettle();

    expect(find.text('没有访问权限'), findsOneWidget);
    expect(find.byKey(const Key('person-detail-identity')), findsNothing);
    expect(
      find.byKey(const Key('person-contact-completion-card')),
      findsNothing,
    );
    expect(find.byKey(const Key('person-calendar-card')), findsNothing);
    expect(find.byType(JournalDayMarker), findsNothing);
    expect(find.text('十月员工'), findsNothing);
    expect(find.text('13900000909'), findsNothing);
    expect(find.text('sep@example.com'), findsNothing);
    expect(
      find.byKey(CalendarKeys.monthTaskBar('t-1', targetToday)),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'staleWindowResponseAfterSwitchBack_cannotOverwriteCurrentWindow',
    (tester) async {
      final FakePersonJournalRepository journals = twoMonthJournals();
      final FakePersonOverviewRepository overview = twoMonthOverview();
      await pumpPersonCalendar(
        tester,
        tasks: targetTasks(),
        journals: journals,
        overview: overview,
        onOpenJournal: (_) {},
      );

      final Completer<void> journalGate = Completer<void>();
      final Completer<void> overviewGate = Completer<void>();
      journals.gates[DateTime.utc(2026, 9)] = journalGate;
      overview.gates[DateTime.utc(2026, 9)] = overviewGate;

      await tapPreviousMonthAndPump(tester);
      expect(periodLabel(tester), '2026.09');
      await tester.tap(find.byKey(CalendarKeys.nextMonth));
      await tester.pumpAndSettle();
      expect(periodLabel(tester), '2026.10');
      expect(
        tester.widget<Text>(find.byKey(const Key('person-detail-name'))).data,
        '十月员工',
      );
      expect(find.text('33%'), findsOneWidget);

      journalGate.complete();
      overviewGate.complete();
      await tester.pumpAndSettle();

      expect(periodLabel(tester), '2026.10');
      expect(
        tester.widget<Text>(find.byKey(const Key('person-detail-name'))).data,
        '十月员工',
      );
      expect(find.text('33%'), findsOneWidget);
      expect(find.text('九月员工'), findsNothing);
      expect(find.text('九月日志'), findsNothing);
      expect(
        find.byKey(const ValueKey<String>('person-calendar-journal-row-j-sep')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey<String>('person-calendar-journal-row-j-oct')),
        findsOneWidget,
        reason: '旧 9 月响应完成后，当前 10 月日志行不能被清空',
      );
      expect(find.text('十月日志'), findsOneWidget);
      expect(
        find.byKey(CalendarKeys.monthTaskBar('t-1', targetToday)),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );
}
