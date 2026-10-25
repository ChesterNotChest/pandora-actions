import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/ui/task_status.dart';
import 'package:pandora_actions/field/features/ai/ai_month.dart';
import 'package:pandora_actions/field/features/ai/ai_objective_stats.dart';
import 'package:pandora_actions/field/features/calendar/calendar_metrics.dart';
import 'package:pandora_actions/field/features/person_calendar/person_calendar_overview.dart';

import 'support/person_calendar_support.dart';

AiTaskMonthStats aiStats({required int closed, required int ongoing}) =>
    AiTaskMonthStats(
      month: const AiMonth(2026, 10),
      statusCounts: <TaskStatus, int>{
        TaskStatus.closed: closed,
        TaskStatus.ongoing: ongoing,
        TaskStatus.pendingReview: 9,
        TaskStatus.rejected: 9,
      },
      dueInMonth: closed + ongoing + 18,
    );

void main() {
  void expectCompletionCard(String text) {
    expect(
      find.descendant(
        of: find.byKey(const Key('person-overview-completion')),
        matching: find.text(text),
      ),
      findsOneWidget,
    );
  }

  testWidgets('completionRateUsesSelectedMonthOverviewCounts', (tester) async {
    await pumpPersonCalendar(
      tester,
      tasks: targetTasks(),
      journals: FakePersonJournalRepository(),
      overview: FakePersonOverviewRepository(
        overview: sampleOverview(completed: 1, executable: 3),
      ),
    );
    expectCompletionCard('33%');
    expect(find.text('33.3%'), findsNothing);

    await pumpPersonCalendar(
      tester,
      tasks: targetTasks(),
      journals: FakePersonJournalRepository(),
      overview: FakePersonOverviewRepository(
        overview: sampleOverview(completed: 2, executable: 3),
      ),
    );
    expectCompletionCard('67%');
    expect(find.text('66.7%'), findsNothing);
  });

  testWidgets('zeroDenominatorShowsNoStatableTasksNotZeroPercent', (
    tester,
  ) async {
    await pumpPersonCalendar(
      tester,
      tasks: targetTasks(),
      journals: FakePersonJournalRepository(),
      overview: FakePersonOverviewRepository(
        overview: sampleOverview(completed: 0, executable: 0),
      ),
    );
    expectCompletionCard('暂无可统计任务');
    expect(find.text('0%'), findsNothing);
  });

  testWidgets('monthSwitchRequestsOverviewCountsAndDropsStale', (tester) async {
    final FakePersonOverviewRepository overview = FakePersonOverviewRepository(
      months: <DateTime, PersonCalendarOverview>{
        DateTime.utc(2026, 9): sampleOverview(completed: 2, executable: 3),
        DateTime.utc(2026, 10): sampleOverview(completed: 1, executable: 3),
      },
    );
    await pumpPersonCalendar(
      tester,
      tasks: targetTasks(),
      journals: FakePersonJournalRepository(),
      overview: overview,
    );
    expectCompletionCard('33%');
    await tester.tap(find.byKey(CalendarKeys.previousMonth));
    await tester.pumpAndSettle();
    expect(overview.calls.last.month, DateTime.utc(2026, 9));
    expectCompletionCard('67%');
  });

  testWidgets('doesNotCallCompanyCompletionRateOrComputeFromPaginatedTasks', (
    tester,
  ) async {
    final FakePersonOverviewRepository overview =
        FakePersonOverviewRepository();
    await pumpPersonCalendar(
      tester,
      tasks: targetTasks(),
      journals: FakePersonJournalRepository(),
      overview: overview,
    );
    expect(overview.calls, hasLength(1));
    expect(find.textContaining('公司'), findsNothing);
    expect(find.textContaining('completion-rate'), findsNothing);
  });

  testWidgets('aiAndTargetShow33And67ForSameFixture', (tester) async {
    expect(aiStats(closed: 1, ongoing: 2).completionPercent, 33);
    expect(sampleOverview(completed: 1, executable: 3).completionPercent, 33);
    expect(aiStats(closed: 2, ongoing: 1).completionPercent, 67);
    expect(sampleOverview(completed: 2, executable: 3).completionPercent, 67);
  });

  testWidgets('targetCountsMatchAiFormula', (tester) async {
    final AiTaskMonthStats ai = aiStats(closed: 2, ongoing: 1);
    final PersonCalendarOverview target = sampleOverview(
      completed: 2,
      executable: 3,
    );
    expect(target.completed, 2);
    expect(target.executable, ai.denominator);
    expect(target.completionPercent, ai.completionPercent);

    await pumpPersonCalendar(
      tester,
      tasks: targetTasks(),
      journals: FakePersonJournalRepository(),
      overview: FakePersonOverviewRepository(overview: target),
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('person-overview-completion')),
        matching: find.text('${ai.completionPercent}%'),
      ),
      findsOneWidget,
    );
  });
}
