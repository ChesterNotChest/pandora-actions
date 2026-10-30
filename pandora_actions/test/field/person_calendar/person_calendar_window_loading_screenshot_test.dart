import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/task_status.dart';
import 'package:pandora_actions/field/features/calendar/calendar_metrics.dart';
import 'package:pandora_actions/field/features/calendar/calendar_models.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_entry.dart';
import 'package:pandora_actions/field/features/person_calendar/field_person_calendar_page.dart';
import 'package:pandora_actions/field/features/person_calendar/person_calendar_overview.dart';
import 'package:pandora_actions/shared/people_lookup/people_lookup_repository.dart';

import '../calendar/calendar_test_support.dart';
import '../calendar/calendar_visual_support.dart';
import 'support/person_calendar_support.dart';

const String _outputDir = '.cache/person-calendar-window-switching';
const LookupPerson _person = LookupPerson(
  id: '77',
  name: '林知远',
  username: 'zhiyuan.lin',
  position: '员工',
);

Future<GlobalKey> pumpForCapture(
  WidgetTester tester, {
  required FakePersonJournalRepository journals,
  required FakePersonOverviewRepository overview,
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final GlobalKey key = GlobalKey();
  await tester.pumpWidget(
    RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(390, 844),
            devicePixelRatio: 1,
            padding: EdgeInsets.only(top: 24),
            viewPadding: EdgeInsets.only(top: 24),
          ),
          child: Scaffold(
            body: FieldPersonCalendarPage(
              personId: '77',
              person: _person,
              calendarRepository: FakeCalendarRepository(<CalendarTask>[
                calendarTask(
                  'oct-plan',
                  '十月迭代收尾',
                  DateTime.utc(2026, 10, 15, 9),
                  status: TaskStatus.ongoing,
                  tagColorHex: '#7299C4',
                ),
              ]),
              journalMonthRepository: journals,
              overviewRepository: overview,
              onOpenJournal: (_) {},
              onOpenTask: (_) {},
              clock: fixedClock(DateTime.utc(2026, 10, 15)),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 24));
  await tester.pumpAndSettle();
  return key;
}

void main() {
  setUpAll(loadNotoSansScForTests);

  testWidgets('person detail window loading 390 png', (tester) async {
    final FakePersonJournalRepository journals = FakePersonJournalRepository(
      months: <DateTime, List<JournalSummary>>{
        DateTime.utc(2026, 9): <JournalSummary>[
          targetJournal('j-sep', DateTime.utc(2026, 9, 22), preview: '九月日志'),
        ],
        DateTime.utc(2026, 10): <JournalSummary>[
          targetJournal('j-oct', DateTime.utc(2026, 10, 15), preview: '十月日志'),
        ],
      },
    );
    final FakePersonOverviewRepository overview = FakePersonOverviewRepository(
      months: <DateTime, PersonCalendarOverview>{
        DateTime.utc(2026, 9): sampleOverview(
          name: '林知远',
          phone: '13800002026',
          email: 'zhiyuan.lin@pandora.example',
          completed: 8,
          executable: 12,
        ),
        DateTime.utc(2026, 10): sampleOverview(
          name: '林知远',
          phone: '13800002026',
          email: 'zhiyuan.lin@pandora.example',
          completed: 21,
          executable: 24,
        ),
      },
    );
    final GlobalKey key = await pumpForCapture(
      tester,
      journals: journals,
      overview: overview,
    );

    final Completer<void> journalGate = Completer<void>();
    final Completer<void> overviewGate = Completer<void>();
    journals.gates[DateTime.utc(2026, 9)] = journalGate;
    overview.gates[DateTime.utc(2026, 9)] = overviewGate;

    await tester.tap(find.byKey(CalendarKeys.previousMonth));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));

    expect(
      find.byKey(const Key('person-contact-completion-card')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('person-calendar-card')), findsOneWidget);
    expect(
      find.byKey(const Key('person-contact-completion-loading')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('person-calendar-journal-loading')),
      findsOneWidget,
    );
    expect(find.text('员工视图读取失败'), findsNothing);
    expect(find.text('没有访问权限'), findsNothing);
    expect(tester.takeException(), isNull);

    await captureCalendarPngTo(
      tester,
      key,
      _outputDir,
      'person-detail-window-loading-390x844.png',
    );

    journalGate.complete();
    overviewGate.complete();
    await tester.pumpAndSettle();
    expect(find.text('九月日志'), findsOneWidget);
  });
}
