import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/annotations/annotation_repository.dart';
import 'package:pandora_actions/field/features/calendar/calendar_metrics.dart';
import 'package:pandora_actions/field/features/calendar/calendar_models.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_entry.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_compact_action_button.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_read_page.dart';
import 'package:pandora_actions/field/features/person_calendar/field_person_calendar_page.dart';
import 'package:pandora_actions/field/pages/field_journal_page.dart';

import '../calendar/calendar_test_support.dart';
import '../calendar/calendar_visual_support.dart';
import '../journal/support/journal_test_support.dart';
import 'support/person_calendar_support.dart';

const String _outputDir = '.cache/big-brother-field-screenshots';

/// 浅色/深色共用同一 1+1 夹具：一条跨天条 + 五条同日任务（故有 `+n`）。
FakeCalendarRepository employeeMonthTasks() =>
    FakeCalendarRepository(<CalendarTask>[
      calendarTask(
        'span-1',
        '跨天交付跟进',
        DateTime.utc(2026, 10, 19),
        end: DateTime.utc(2026, 10, 22),
        status: TaskStatus.ongoing,
        tagColorHex: '#AABBCC',
      ),
      calendarTask(
        'single-15',
        '目标员工任务',
        targetToday,
        status: TaskStatus.ongoing,
        tagColorHex: '#AABBCC',
      ),
      for (int i = 1; i <= 5; i++)
        calendarTask(
          'many-$i',
          '同日任务 $i',
          DateTime.utc(2026, 10, 22),
          status: i.isEven ? TaskStatus.closed : TaskStatus.ongoing,
          tagColorHex: i.isEven ? '#CCBBAA' : '#AABBCC',
        ),
    ]);

Future<GlobalKey> pumpCaptured(
  WidgetTester tester,
  Widget child, {
  Size size = const Size(390, 844),
  Brightness brightness = Brightness.light,
  double textScale = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final GlobalKey key = GlobalKey();
  await tester.pumpWidget(
    RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: brightness == Brightness.dark
            ? AppTheme.dark()
            : AppTheme.light(),
        home: MediaQuery(
          data: MediaQueryData(
            size: size,
            devicePixelRatio: 1,
            padding: const EdgeInsets.only(top: 24),
            viewPadding: const EdgeInsets.only(top: 24),
            textScaler: TextScaler.linear(textScale),
          ),
          child: Scaffold(body: child),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 24));
  await tester.pump();
  return key;
}

void main() {
  setUpAll(loadNotoSansScForTests);

  testWidgets('journal home today and old full editor png', (tester) async {
    final FakeJournalRepository repository = FakeJournalRepository(
      todayEntry: sampleEntry(
        id: '101',
        businessDate: journalTestBusinessDate,
        body: '今天的日志正文，包含足够长的内容用于检查真实字体排版。',
        isOwn: true,
      ),
    );
    final GlobalKey calendarKey = await pumpCaptured(
      tester,
      FieldJournalPage(
        repository: repository,
        clock: TestJournalClock(journalTestInstant),
        navigator: RecordingJournalNavigator(),
        annotationRepository: FakeAnnotationRepository(),
      ),
    );
    await tester.pumpAndSettle();
    await captureCalendarPngTo(
      tester,
      calendarKey,
      _outputDir,
      'journal-home-today-light-390x844.png',
    );

    final GlobalKey readKey = await pumpCaptured(
      tester,
      JournalReadPage(
        journalId: '101',
        repository: repository,
        clock: TestJournalClock(journalTestInstant),
        annotationRepository: FakeAnnotationRepository(
          selected: const <TagLabel>[TagLabel(1, '研发', '#AABBCC')],
        ),
      ),
    );
    await tester.pumpAndSettle();
    await captureCalendarPngTo(
      tester,
      readKey,
      _outputDir,
      'journal-read-today-light-390x844.png',
    );

    await tester.tap(find.byKey(const Key('journal-read-edit-button')));
    await tester.pumpAndSettle();
    await captureCalendarPngTo(
      tester,
      readKey,
      _outputDir,
      'journal-today-editor-from-fulltext-light-390x844.png',
    );
  });

  testWidgets('journal backfill editor confirm editable within 24h png', (
    tester,
  ) async {
    final DateTime backfillDate = journalTestBusinessDate.subtract(
      const Duration(days: 1),
    );
    final FakeJournalRepository repository = FakeJournalRepository()
      ..createdAtAfterSave = journalTestInstant;
    final GlobalKey key = await pumpCaptured(
      tester,
      FieldJournalPage(
        repository: repository,
        clock: TestJournalClock(journalTestInstant),
        businessDate: backfillDate,
        annotationRepository: FakeAnnotationRepository(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('journal-body-field')),
      '补写昨天的日志正文。',
    );
    await tester.pump(const Duration(milliseconds: 120));
    final Finder saveButton = find.byKey(const Key('journal-save-button'));
    expect(
      tester.widget<JournalCompactActionButton>(saveButton).onPressed,
      isNotNull,
    );
    await captureCalendarPngTo(
      tester,
      key,
      _outputDir,
      'journal-backfill-editor-light-390x844.png',
    );

    await tester.ensureVisible(find.byKey(const Key('journal-save-button')));
    await tester.tap(find.byKey(const Key('journal-save-button')));
    await tester.pumpAndSettle();
    expect(find.text('确认补写历史日志？'), findsOneWidget);
    await captureCalendarPngTo(
      tester,
      key,
      _outputDir,
      'journal-backfill-confirm-light-390x844.png',
    );

    await tester.tap(find.text('确认补写'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('journal-body-field')), findsOneWidget);
    expect(repository.saveCount, 1);
    expect(
      tester.widget<JournalCompactActionButton>(saveButton).onPressed,
      isNull,
    );
    await captureCalendarPngTo(
      tester,
      key,
      _outputDir,
      'journal-backfill-saved-editable-light-390x844.png',
    );
  });

  testWidgets('journal home dark narrow large text png', (tester) async {
    final GlobalKey key = await pumpCaptured(
      tester,
      FieldJournalPage(
        repository: FakeJournalRepository(
          todayEntry: sampleEntry(
            id: 'today',
            businessDate: journalTestBusinessDate,
            body: '深色窄屏关键图',
            isOwn: true,
          ),
        ),
        clock: TestJournalClock(journalTestInstant),
        navigator: RecordingJournalNavigator(),
        annotationRepository: FakeAnnotationRepository(),
      ),
      size: const Size(360, 800),
      brightness: Brightness.dark,
      textScale: 1.3,
    );
    await tester.pumpAndSettle();
    await captureCalendarPngTo(
      tester,
      key,
      _outputDir,
      'journal-home-today-dark-360x800-1.3.png',
    );
  });

  testWidgets('employee month 1+1 light png', (tester) async {
    final FakePersonJournalRepository journals = FakePersonJournalRepository(
      months: <DateTime, List<JournalSummary>>{
        DateTime.utc(2026, 10): <JournalSummary>[
          targetJournal('j-15', targetToday, preview: '今天已写'),
          targetJournal('j-22', DateTime.utc(2026, 10, 22), preview: '月度回顾'),
        ],
      },
    );
    final FakeCalendarRepository tasks = employeeMonthTasks();
    final GlobalKey key = await pumpCaptured(
      tester,
      FieldPersonCalendarPage(
        personId: '77',
        person: targetPerson,
        calendarRepository: tasks,
        journalMonthRepository: journals,
        overviewRepository: FakePersonOverviewRepository(
          overview: sampleOverview(completed: 1, executable: 3),
        ),
        onOpenJournal: (_) {},
        onOpenTask: (_) {},
        clock: fixedClock(targetToday),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('跨天交付跟进'), findsOneWidget);
    expect(
      find.byKey(CalendarKeys.hiddenHint(DateTime.utc(2026, 10, 22))),
      findsOneWidget,
    );
    expect(find.text('+3'), findsOneWidget);
    await captureCalendarPngTo(
      tester,
      key,
      _outputDir,
      'employee-month-light-390x844.png',
    );
  });

  testWidgets('employee month dark 360 large text png', (tester) async {
    final GlobalKey key = await pumpCaptured(
      tester,
      FieldPersonCalendarPage(
        personId: '77',
        person: targetPerson,
        calendarRepository: employeeMonthTasks(),
        journalMonthRepository: FakePersonJournalRepository(
          months: <DateTime, List<JournalSummary>>{
            DateTime.utc(2026, 10): <JournalSummary>[
              targetJournal('j-15', targetToday, preview: '今天已写'),
              targetJournal(
                'j-22',
                DateTime.utc(2026, 10, 22),
                preview: '月度回顾',
              ),
            ],
          },
        ),
        overviewRepository: FakePersonOverviewRepository(
          overview: sampleOverview(completed: 2, executable: 3),
        ),
        onOpenJournal: (_) {},
        onOpenTask: (_) {},
        clock: fixedClock(targetToday),
      ),
      size: const Size(360, 800),
      brightness: Brightness.dark,
      textScale: 1.3,
    );
    await tester.pumpAndSettle();
    expect(find.text('跨天交付跟进'), findsOneWidget);
    expect(
      find.byKey(CalendarKeys.hiddenHint(DateTime.utc(2026, 10, 22))),
      findsOneWidget,
    );
    expect(find.text('+3'), findsOneWidget);
    final Finder singleBar = find.byKey(
      CalendarKeys.monthTaskBar('single-15', targetToday),
    );
    expect(singleBar, findsOneWidget);
    final Finder singleLabel = find.descendant(
      of: singleBar,
      matching: find.byType(Text),
    );
    expect(singleLabel, findsOneWidget);
    expect(tester.widget<Text>(singleLabel).data, endsWith('…'));

    final Finder narrowBar = find.byKey(
      CalendarKeys.monthTaskBar('many-1', DateTime.utc(2026, 10, 22)),
    );
    expect(narrowBar, findsOneWidget);
    final Finder narrowLabel = find.descendant(
      of: narrowBar,
      matching: find.byType(Text),
    );
    expect(narrowLabel, findsOneWidget);
    expect(tester.widget<Text>(narrowLabel).data, endsWith('…'));
    await captureCalendarPngTo(
      tester,
      key,
      _outputDir,
      'employee-month-dark-360x800-1.3.png',
    );
    await tester.scrollUntilVisible(
      find.byKey(const Key('person-contact-completion-card')),
      300,
      scrollable: find
          .descendant(
            of: find.byKey(
              const PageStorageKey<String>('person-calendar-scroll'),
            ),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
    await captureCalendarPngTo(
      tester,
      key,
      _outputDir,
      'employee-overview-dark-360x800-1.3.png',
    );
  });

  testWidgets('employee month plus n task rows use tag tint png', (
    tester,
  ) async {
    final GlobalKey key = await pumpCaptured(
      tester,
      FieldPersonCalendarPage(
        personId: '77',
        person: targetPerson,
        calendarRepository: employeeMonthTasks(),
        journalMonthRepository: FakePersonJournalRepository(),
        overviewRepository: FakePersonOverviewRepository(
          overview: sampleOverview(completed: 1, executable: 3),
        ),
        onOpenJournal: (_) {},
        onOpenTask: (_) {},
        clock: fixedClock(targetToday),
      ),
    );
    await tester.pumpAndSettle();
    final DateTime manyDay = DateTime.utc(2026, 10, 22);
    await tester.tap(find.byKey(CalendarKeys.hiddenHint(manyDay)));
    await tester.pumpAndSettle();

    final ListTile tagged = tester.widget<ListTile>(
      find.byKey(const ValueKey<String>('person-calendar-day-task-many-1')),
    );
    expect(tagged.tileColor, AppColors.light.tagTint('#AABBCC'));
    await captureCalendarPngTo(
      tester,
      key,
      _outputDir,
      'employee-month-plus-n-light-390x844.png',
    );
  });
}
