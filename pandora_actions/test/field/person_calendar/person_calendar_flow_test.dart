import 'dart:async';
import 'dart:ui' as ui show SemanticsAction, Tristate;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/runtime/runtime_scope.dart';
import 'package:pandora_actions/field/features/calendar/calendar_metrics.dart';
import 'package:pandora_actions/field/features/calendar/calendar_repository.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_day.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_draft.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_entry.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_repository.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_day_marker.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_read_page.dart';
import 'package:pandora_actions/field/features/person_calendar/field_person_calendar_page.dart';
import 'package:pandora_actions/field/features/person_calendar/person_calendar_launcher.dart';
import 'package:pandora_actions/field/navigation/field_page_dependencies.dart';
import 'package:pandora_actions/field/navigation/session_bound_route.dart';
import 'package:pandora_actions/core/people_lookup/people_lookup_page.dart';
import 'package:pandora_actions/core/people_lookup/people_lookup_repository.dart';

import '../calendar/calendar_test_support.dart';
import '../journal/support/journal_test_support.dart';
import '../navigation/support/field_auth_harness.dart';
import '../people_entry_support.dart';
import 'support/person_calendar_support.dart';

class PersonOnlyDirectory implements PeopleLookupRepository {
  final List<String> queries = <String>[];

  @override
  void invalidate() {}

  @override
  Future<List<PeopleLookupRow>> load(
    PeopleLookupLocation location, {
    required String keyword,
    required PeopleLookupScope scope,
  }) async {
    queries.add(keyword);
    return <PeopleLookupRow>[PeopleLookupRow.person(targetPerson)];
  }
}

class ReadWriteJournalRepository extends FakeJournalRepository
    implements JournalRewriteRepository {
  ReadWriteJournalRepository(this.entry) : super(todayEntry: entry);
  JournalEntry entry;

  @override
  Future<JournalEntry> loadJournal(String id) async => entry;

  @override
  Future<JournalSaveResult> rewriteJournal(
    String id,
    JournalDraft draft,
  ) async {
    entry = JournalEntry(
      id: id,
      businessDate: entry.businessDate,
      body: draft.body,
      references: draft.references,
      isOwn: true,
    );
    return JournalSaveResult(entry: entry);
  }
}

void _expectPeopleBreadcrumb(WidgetTester tester) {
  // 面包屑根（people-path-0）为「人员查找」且可点；当前层（people-path-1）
  // 为「研发部」、选中且不可点。仅按稳定 key 范围断言，不依赖按钮控件类型。
  expect(
    find.descendant(
      of: find.byKey(const ValueKey('people-path-0')),
      matching: find.text('人员查找'),
    ),
    findsOneWidget,
  );
  expect(
    find.descendant(
      of: find.byKey(const ValueKey('people-path-1')),
      matching: find.text('研发部'),
    ),
    findsOneWidget,
  );
  final root = tester
      .getSemantics(find.byKey(const ValueKey('people-path-0')))
      .getSemanticsData();
  expect(root.hasAction(ui.SemanticsAction.tap), isTrue);
  final current = tester
      .getSemantics(find.byKey(const ValueKey('people-path-1')))
      .getSemanticsData();
  expect(current.flagsCollection.isSelected, ui.Tristate.isTrue);
  expect(current.hasAction(ui.SemanticsAction.tap), isFalse);
}

void main() {
  testWidgets('personTapOpensTargetRouteAndBackRestoresLookup', (tester) async {
    final PeopleEntryFixture fixture = await peopleEntryFixture();
    final PersonOnlyDirectory directory = PersonOnlyDirectory();
    await tester.pumpWidget(
      MaterialApp(
        home: FieldPageDependenciesScope(
          dependencies: fixture.dependencies,
          child: Builder(
            builder: (BuildContext context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () => openPeopleLookup(
                    context,
                    repository: directory,
                    sessionController: fixture.session,
                    onPersonTap: (LookupPerson person) => unawaited(
                      openPersonCalendarOverlay(
                        context,
                        personId: person.id,
                        person: person,
                        dependencies: fixture.dependencies,
                      ),
                    ),
                  ),
                  child: const Text('打开人员查找'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('打开人员查找'));
    await tester.pumpAndSettle();
    expect(find.byType(PeopleLookupPage), findsOneWidget);

    await tester.enterText(find.byKey(const Key('people-lookup-search')), '张');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.text('张三'), findsOneWidget);
    await tester.tap(find.text('张三'));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('person-contact-completion-card')),
      findsOneWidget,
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('person-detail-name'))).data,
      '张三',
    );
    expect(find.byType(PeopleLookupPage), findsNothing);

    await tester.tap(find.byTooltip('返回上一页'));
    await tester.pumpAndSettle();
    expect(find.byType(PeopleLookupPage), findsOneWidget);
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('people-lookup-search')))
          .controller!
          .text,
      '张',
    );
    expect(find.text('张三'), findsOneWidget);
  });

  testWidgets('permissionDeniedKeepsLookupStackAndHidesProtectedData', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final PeopleEntryFixture fixture = await peopleEntryFixture();
    fixture.personOverview.failure = const CalendarFailure(
      CalendarFailureKind.denied,
      '无权查看该员工概览',
    );
    await tester.pumpWidget(
      MaterialApp(
        home: FieldPageDependenciesScope(
          dependencies: fixture.dependencies,
          child: Builder(
            builder: (BuildContext context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () => openPeopleLookup(
                    context,
                    repository: fixture.repository,
                    sessionController: fixture.session,
                    onPersonTap: (LookupPerson person) => unawaited(
                      openPersonCalendarOverlay(
                        context,
                        personId: person.id,
                        person: person,
                        dependencies: fixture.dependencies,
                      ),
                    ),
                  ),
                  child: const Text('打开人员查找'),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('打开人员查找'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('研发部'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('张三'));
    await tester.pumpAndSettle();

    expect(find.text('没有访问权限'), findsOneWidget);
    expect(
      find.byKey(const Key('person-contact-completion-card')),
      findsNothing,
    );
    expect(find.byKey(const Key('person-detail-identity')), findsNothing);
    expect(find.byType(JournalDayMarker), findsNothing);
    // 查找页仍在目标页下面，拒绝访问不得把整个栈弹回首页。
    expect(find.byType(PeopleLookupPage, skipOffstage: false), findsOneWidget);

    await tester.tap(find.byTooltip('返回上一页'));
    await tester.pumpAndSettle();
    expect(find.byType(PeopleLookupPage), findsOneWidget);
    _expectPeopleBreadcrumb(tester);
    expect(find.text('张三'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('sessionChangeClosesAndClearsTargetData', (tester) async {
    final runtime = await FieldAuthHarness.signedInRuntime();
    addTearDown(runtime.dispose);
    final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
    final FakeCalendarRepository tasks = targetTasks();
    final FakePersonJournalRepository journals = FakePersonJournalRepository(
      months: <DateTime, List<JournalSummary>>{
        DateTime.utc(2026, 10): <JournalSummary>[
          targetJournal('j-22', DateTime.utc(2026, 10, 22)),
        ],
      },
    );
    await tester.pumpWidget(
      RuntimeScope(
        handle: runtime,
        child: MaterialApp(
          navigatorKey: navigatorKey,
          home: Builder(
            builder: (BuildContext context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () {
                    navigatorKey.currentState!.push<void>(
                      MaterialPageRoute(
                        builder: (_) => FieldPageDependenciesScope(
                          dependencies: FieldPageDependencies.fromRuntime(
                            sessionController: runtime.session,
                          ),
                          child: SessionBoundRoute(
                            controller: runtime.session,
                            child: FieldPersonCalendarPage(
                              personId: '77',
                              person: targetPerson,
                              clock: fixedClock(targetToday),
                              calendarRepository: tasks,
                              journalMonthRepository: journals,
                              overviewRepository:
                                  FakePersonOverviewRepository(),
                              onOpenTask: (_) {},
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                  child: const Text('打开员工视图'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('打开员工视图'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('person-contact-completion-card')),
      findsOneWidget,
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('person-detail-name'))).data,
      '张三',
    );
    expectMonthTaskBarPresent(
      tester,
      task: taskWithId(tasks, 't-1'),
      firstVisibleDay: targetToday,
    );

    await runtime.session.logout();
    await tester.pumpAndSettle();
    expect(runtime.session.state.session, isNull);
    expect(
      find.byKey(const Key('person-contact-completion-card')),
      findsNothing,
    );
    expect(find.text('张三'), findsNothing);
    expect(
      find.byKey(CalendarKeys.monthTaskBar('t-1', targetToday)),
      findsNothing,
    );
    expect(find.text('打开员工视图'), findsOneWidget);
  });

  testWidgets('selfTodayJournalKeepsOriginalEditInFullTextOverviewHasNoEdit', (
    tester,
  ) async {
    final DateTime today = JournalBusinessDay.businessDateOf(DateTime.now());
    final JournalEntry ownToday = JournalEntry(
      id: 'own-today',
      businessDate: today,
      createdAt: DateTime.now().toUtc().subtract(const Duration(hours: 1)),
      body: '本人今天的日志',
      isOwn: true,
    );
    final FakeJournalRepository fullText = ReadWriteJournalRepository(ownToday);
    final FakePersonJournalRepository journals = FakePersonJournalRepository(
      months: <DateTime, List<JournalSummary>>{
        DateTime.utc(2026, 10): <JournalSummary>[
          targetJournal('own-today', targetToday, preview: '本人今天的日志'),
        ],
      },
    );
    await pumpPersonCalendar(
      tester,
      tasks: targetTasks(),
      journals: journals,
      journalFullText: fullText,
      onOpenTask: (_) {},
    );

    // 目标概览本身没有新建/编辑/删除/补写/标签按钮。
    expect(find.text('新建任务'), findsNothing);
    expect(find.text('保存日志'), findsNothing);
    expect(find.text('选择标签'), findsNothing);

    await tester.tap(find.byKey(CalendarKeys.journalDay(targetToday)));
    await tester.pumpAndSettle();
    expect(find.byType(JournalReadPage), findsOneWidget);
    expect(find.text('本人今天的日志'), findsOneWidget);
    expect(find.text('修改日志'), findsOneWidget);
  });
}
