import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/calendar/calendar_metrics.dart';
import 'package:pandora_actions/field/features/calendar/calendar_repository.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_entry.dart';

import 'support/person_calendar_support.dart';

void main() {
  testWidgets('authorizedTargetShowsOverviewNamePhoneEmailAndCompletion', (
    tester,
  ) async {
    final FakePersonOverviewRepository overview = FakePersonOverviewRepository(
      overview: sampleOverview(
        completed: 2,
        executable: 3,
        name: '张三',
        phone: '13900000000',
        email: 'zhangsan@example.com',
      ),
    );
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
      overview: overview,
      onOpenJournal: (_) {},
    );

    expect(overview.calls.single.personId, '77');
    expect(overview.calls.single.month, DateTime.utc(2026, 10));
    expect(
      tester.widget<Text>(find.byKey(const Key('person-detail-name'))).data,
      '张三',
    );
    expect(find.text('13900000000'), findsOneWidget);
    expect(find.text('zhangsan@example.com'), findsOneWidget);
    expect(find.text('67%'), findsOneWidget);
    expect(find.text('33.3%'), findsNothing);
  });

  testWidgets('deeplinkLoadsOverviewNamePhoneEmailWithoutIdCardBirthday', (
    tester,
  ) async {
    await pumpPersonCalendar(
      tester,
      tasks: targetTasks(),
      journals: FakePersonJournalRepository(),
      person: null,
      overview: FakePersonOverviewRepository(
        overview: sampleOverview(name: '深链员工'),
      ),
    );

    expect(
      tester.widget<Text>(find.byKey(const Key('person-detail-name'))).data,
      '深链员工',
    );
    expect(find.text('13800000000'), findsOneWidget);
    expect(find.textContaining('身份证'), findsNothing);
    expect(find.textContaining('生日'), findsNothing);
    expect(find.textContaining('MBTI'), findsNothing);
  });

  testWidgets('identityUsesLookupPositionWithoutFullPersonOrAccount', (
    tester,
  ) async {
    await pumpPersonCalendar(
      tester,
      tasks: targetTasks(),
      journals: FakePersonJournalRepository(),
      person: targetPerson,
      overview: FakePersonOverviewRepository(),
    );
    expect(find.byKey(const Key('person-detail-identity')), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const Key('person-detail-position'))).data,
      '员工',
    );
    expect(find.text('zhangsan'), findsNothing);
    expect(find.textContaining('身份证'), findsNothing);
    expect(find.textContaining('生日'), findsNothing);
    expect(find.textContaining('MBTI'), findsNothing);
  });

  testWidgets('nullProfileFieldsShowDashWithoutWideningAuth', (tester) async {
    await pumpPersonCalendar(
      tester,
      tasks: targetTasks(),
      journals: FakePersonJournalRepository(),
      overview: FakePersonOverviewRepository(
        overview: sampleOverview(name: null, phone: null, email: null),
      ),
    );

    for (final String key in <String>[
      'person-detail-name',
      'person-contact-phone',
      'person-contact-email',
    ]) {
      expect(tester.widget<Text>(find.byKey(ValueKey(key))).data, '—');
    }
    expect(find.text('33%'), findsOneWidget);
  });

  testWidgets('overviewFailureShowsWholePageRetryNotDashOnly', (tester) async {
    await pumpPersonCalendar(
      tester,
      tasks: targetTasks(),
      journals: FakePersonJournalRepository(),
      overview: FakePersonOverviewRepository(
        failure: const CalendarFailure(CalendarFailureKind.unknown, '概览读取失败'),
      ),
    );

    expect(find.text('员工视图读取失败'), findsOneWidget);
    expect(find.textContaining('读取失败'), findsWidgets);
    expect(
      find.byKey(const Key('person-contact-completion-card')),
      findsNothing,
    );
    expect(
      find.byKey(CalendarKeys.monthTaskBar('t-1', targetToday)),
      findsNothing,
    );
  });
}
