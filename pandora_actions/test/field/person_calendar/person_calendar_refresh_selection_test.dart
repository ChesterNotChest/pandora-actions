import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/ui/pull_to_refresh.dart';
import 'package:pandora_actions/core/ui/refresh_control.dart';
import 'package:pandora_actions/field/features/calendar/calendar_metrics.dart';
import 'package:pandora_actions/field/features/calendar/calendar_repository.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_entry.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_failure.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_day_marker.dart';

import 'support/person_calendar_support.dart';

void main() {
  for (final String source in <String>['overview', 'journal']) {
    testWidgets('sameMonthSelectionDuringRefreshApplies${source}Denied', (
      tester,
    ) async {
      final DateTime month = DateTime.utc(2026, 10);
      final FakePersonJournalRepository journals = FakePersonJournalRepository(
        months: <DateTime, List<JournalSummary>>{
          month: <JournalSummary>[targetJournal('j-15', targetToday)],
        },
      );
      final FakePersonOverviewRepository overview =
          FakePersonOverviewRepository();
      await pumpPersonCalendar(
        tester,
        tasks: targetTasks(),
        journals: journals,
        overview: overview,
      );
      expect(
        find.byKey(const Key('person-contact-completion-card')),
        findsOneWidget,
      );
      final Completer<void> gate = Completer<void>();
      if (source == 'overview') {
        overview.gates[month] = gate;
        overview.failure = const CalendarFailure(
          CalendarFailureKind.denied,
          '权限已撤销',
        );
      } else {
        journals.gates[month] = gate;
        journals.failure = const JournalFailure(
          JournalFailureKind.permissionDenied,
          '权限已撤销',
        );
      }
      final State<StatefulWidget> state = tester.state(
        find.byType(PullToRefresh),
      );
      final RefreshHost host = state as RefreshHost;
      final Future<void> refresh = host.triggerRefresh();
      await tester.pump();
      await tester.tap(
        find.byKey(CalendarKeys.dayCell(DateTime.utc(2026, 10, 14))),
      );
      await tester.pump();
      gate.complete();
      await refresh;
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('person-contact-completion-card')),
        findsNothing,
      );
      expect(find.byKey(const Key('person-calendar-card')), findsNothing);
      expect(
        find.byKey(const Key('person-calendar-journal-list')),
        findsNothing,
      );
      expect(find.byType(JournalDayMarker), findsNothing);
      expect(find.text('张三'), findsNothing);
      expect(find.text('zhangsan@example.com'), findsNothing);
      expect(find.textContaining('没有查看'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  for (final String mode in <String>['month', 'week']) {
    testWidgets('${mode}SelectionDuringRefreshAcceptsUpdatedOverview', (
      tester,
    ) async {
      final DateTime month = DateTime.utc(2026, 10);
      final DateTime otherDay = DateTime.utc(2026, 10, 14);
      final FakePersonOverviewRepository overview =
          FakePersonOverviewRepository();
      await pumpPersonCalendar(
        tester,
        tasks: targetTasks(),
        journals: FakePersonJournalRepository(
          months: <DateTime, List<JournalSummary>>{
            month: <JournalSummary>[targetJournal('j-14', otherDay)],
          },
        ),
        overview: overview,
        onOpenJournal: (_) {},
      );
      if (mode == 'week') {
        await tester.tap(
          find.byKey(const ValueKey<String>('person-calendar-mode-week')),
        );
        await tester.pumpAndSettle();
      }
      final int callsBefore = overview.calls.length;
      final Completer<void> gate = Completer<void>();
      overview.gates[month] = gate;
      overview.overview = sampleOverview(
        name: '刷新后的姓名',
        completed: 2,
        executable: 3,
      );
      final State<StatefulWidget> state = tester.state(
        find.byType(PullToRefresh),
      );
      final RefreshHost host = state as RefreshHost;
      final Future<void> refresh = host.triggerRefresh();
      await tester.pump();
      await tester.tap(
        find.byKey(
          mode == 'month'
              ? CalendarKeys.dayCell(otherDay)
              : CalendarKeys.weekDayJournal(otherDay),
        ),
      );
      await tester.pump();
      gate.complete();
      await refresh;
      await tester.pumpAndSettle();

      expect(find.text('刷新后的姓名'), findsOneWidget);
      expect(find.text('67%'), findsOneWidget);
      expect(overview.calls.length, callsBefore + 1);
      expect(
        find.byKey(const Key('person-calendar-refresh-error')),
        findsNothing,
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('person-calendar-mode-day')),
      );
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<Text>(find.byKey(const Key('person-calendar-period-label')))
            .data,
        '10.14 周三',
      );
      expect(tester.takeException(), isNull);
    });
  }
}
