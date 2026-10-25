import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/annotations/annotation_repository.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_read_page.dart';
import 'package:pandora_actions/field/pages/field_journal_page.dart';

import '../calendar/calendar_visual_support.dart';
import '../journal/support/journal_test_support.dart';

const String _outputDir = '.cache/big-brother-field-screenshots';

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

  testWidgets('journal backfill editor confirm readonly png', (tester) async {
    final DateTime backfillDate = journalTestBusinessDate.subtract(
      const Duration(days: 1),
    );
    final FakeJournalRepository repository = FakeJournalRepository();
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
    final Finder saveIcon = find.descendant(
      of: find.byKey(const Key('journal-save-button')),
      matching: find.byType(PaperIconButton),
    );
    expect(tester.widget<PaperIconButton>(saveIcon).onPressed, isNotNull);
    await captureCalendarPngTo(
      tester,
      key,
      _outputDir,
      'journal-backfill-editor-light-390x844.png',
    );

    await tester.ensureVisible(find.byKey(const Key('journal-save-button')));
    await tester.tap(find.byKey(const Key('journal-save-button')));
    await tester.pumpAndSettle();
    await captureCalendarPngTo(
      tester,
      key,
      _outputDir,
      'journal-backfill-confirm-light-390x844.png',
    );

    await tester.tap(find.text('确认补写'));
    await tester.pumpAndSettle();
    await captureCalendarPngTo(
      tester,
      key,
      _outputDir,
      'journal-backfill-readonly-light-390x844.png',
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
}
