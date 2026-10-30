import 'package:pandora_actions/field/features/calendar/calendar_continuous_month_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/calendar/calendar_day_view.dart';
import 'package:pandora_actions/field/features/calendar/calendar_metrics.dart';
import 'package:pandora_actions/field/features/calendar/calendar_week_view.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_entry.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_failure.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_day_marker.dart';

import '../calendar/calendar_test_support.dart';
import 'support/person_calendar_support.dart';

JournalDayMarker markerFor(WidgetTester tester, int day) =>
    tester.widget<JournalDayMarker>(
      find.byKey(ValueKey('person-calendar-day-marker-$day')),
    );

Finder markerFinder(int day) =>
    find.byKey(ValueKey('person-calendar-day-marker-$day'));

void main() {
  testWidgets('savedLogDayUsesSharedMintFillAndOpensExistingFullText', (
    tester,
  ) async {
    final List<String> opened = <String>[];
    final FakePersonJournalRepository journals = FakePersonJournalRepository(
      months: <DateTime, List<JournalSummary>>{
        DateTime.utc(2026, 10): <JournalSummary>[
          targetJournal('j-22', DateTime.utc(2026, 10, 22)),
        ],
      },
    );
    await pumpPersonCalendar(
      tester,
      tasks: targetTasks(),
      journals: journals,
      onOpenJournal: opened.add,
    );

    expect(journals.calls.every((call) => call.creatorId == '77'), isTrue);
    expect(
      journals.calls.map((call) => call.month),
      contains(DateTime.utc(2026, 10)),
    );
    expect(markerFor(tester, 22).hasJournal, isTrue);
    expect(markerFor(tester, 22).isToday, isFalse);
    expect(
      find.byKey(CalendarKeys.journalDay(DateTime.utc(2026, 10, 22))),
      findsOneWidget,
    );
    await tester.tap(
      find.byKey(CalendarKeys.journalDay(DateTime.utc(2026, 10, 22))),
    );
    await tester.pumpAndSettle();
    expect(opened, <String>['j-22']);
  });

  testWidgets('todayWithoutLogHasBorderNoJournalAction', (tester) async {
    await pumpPersonCalendar(
      tester,
      tasks: targetTasks(),
      journals: FakePersonJournalRepository(),
      onOpenJournal: (_) {},
    );
    final JournalDayMarker marker = markerFor(tester, 15);
    expect(marker.hasJournal, isFalse);
    expect(marker.isToday, isTrue);
    expect(find.byKey(CalendarKeys.journalDay(targetToday)), findsNothing);
    expect(find.byType(CalendarWeekView), findsNothing);
    expect(find.byType(CalendarDayView), findsNothing);
    expect(find.byType(CalendarContinuousMonthView), findsOneWidget);
  });

  testWidgets('todayWithLogHasFillBorderAndTwoRealActions', (tester) async {
    final List<String> opened = <String>[];
    final List<String> openedTasks = <String>[];
    final FakeCalendarRepository tasks = targetTasks();
    await pumpPersonCalendar(
      tester,
      tasks: tasks,
      journals: FakePersonJournalRepository(
        months: <DateTime, List<JournalSummary>>{
          DateTime.utc(2026, 10): <JournalSummary>[
            targetJournal('j-15', targetToday),
          ],
        },
      ),
      onOpenJournal: opened.add,
      onOpenTask: openedTasks.add,
    );
    final JournalDayMarker marker = markerFor(tester, 15);
    expect(marker.hasJournal, isTrue);
    expect(marker.isToday, isTrue);
    expect(find.byKey(CalendarKeys.journalDay(targetToday)), findsOneWidget);
    expectMonthTaskBarPresent(
      tester,
      task: tasks.tasks.single,
      firstVisibleDay: targetToday,
    );
    await tester.tap(find.byKey(CalendarKeys.journalDay(targetToday)));
    await tester.pumpAndSettle();
    expect(opened, <String>['j-15']);

    await tester.tap(find.byKey(CalendarKeys.monthTaskBar('t-1', targetToday)));
    await tester.pumpAndSettle();
    expect(openedTasks, <String>['t-1']);
  });

  testWidgets('selectedMarkerHasNoInnerRingOrClipping', (tester) async {
    await pumpPersonCalendar(
      tester,
      tasks: targetTasks(),
      journals: FakePersonJournalRepository(
        months: <DateTime, List<JournalSummary>>{
          DateTime.utc(2026, 10): <JournalSummary>[
            targetJournal('j-15', targetToday),
          ],
        },
      ),
      onOpenJournal: (_) {},
    );
    // marker 内只有填充/今天描边与数字，没有 inset/内环 Container。
    expect(
      find.descendant(of: markerFinder(15), matching: find.byType(Container)),
      findsNothing,
    );
    expect(
      find.descendant(of: markerFinder(15), matching: find.text('15')),
      findsOneWidget,
    );
  });

  testWidgets('targetUsesSharedJournalDayMarkerWidget', (tester) async {
    await pumpPersonCalendar(
      tester,
      tasks: targetTasks(),
      journals: FakePersonJournalRepository(
        months: <DateTime, List<JournalSummary>>{
          DateTime.utc(2026, 10): <JournalSummary>[
            targetJournal('j-22', DateTime.utc(2026, 10, 22)),
          ],
        },
      ),
      onOpenJournal: (_) {},
    );
    expect(find.byType(JournalDayMarker), findsWidgets);
    expect(markerFor(tester, 22).hasJournal, isTrue);
  });

  testWidgets('missingJournalCallbackLeavesNoFakeButtonOrSemantics', (
    tester,
  ) async {
    final SemanticsHandle semantics = tester.ensureSemantics();
    await pumpPersonCalendar(
      tester,
      tasks: targetTasks(),
      journals: FakePersonJournalRepository(
        months: <DateTime, List<JournalSummary>>{
          DateTime.utc(2026, 10): <JournalSummary>[
            targetJournal('j-22', DateTime.utc(2026, 10, 22)),
          ],
        },
      ),
    );
    // 视觉填充仍来自共享 marker，但没有真实全文动作时不渲染独立按钮。
    expect(markerFor(tester, 22).hasJournal, isTrue);
    expect(
      find.byKey(CalendarKeys.journalDay(DateTime.utc(2026, 10, 22))),
      findsNothing,
    );
    expect(find.bySemanticsLabel(RegExp('打开日志全文')), findsNothing);
    semantics.dispose();
  });

  testWidgets('draftOrFailureDoesNotFillDay', (tester) async {
    await pumpPersonCalendar(
      tester,
      tasks: targetTasks(),
      journals: FakePersonJournalRepository(),
      onOpenJournal: (_) {},
    );
    expect(markerFor(tester, 22).hasJournal, isFalse);

    await pumpPersonCalendar(
      tester,
      tasks: targetTasks(),
      journals: FakePersonJournalRepository(
        failure: const JournalFailure(
          JournalFailureKind.unexpected,
          '日志月历读取失败',
        ),
      ),
      onOpenJournal: (_) {},
    );
    expect(find.byKey(const Key('person-calendar-state')), findsOneWidget);
    expect(find.byType(JournalDayMarker), findsNothing);
    expect(
      find.byKey(CalendarKeys.monthTaskBar('t-1', targetToday)),
      findsNothing,
    );
  });
}
