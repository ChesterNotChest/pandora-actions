import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/field/features/journal/journal.dart';
import 'package:pandora_actions/field/pages/field_journal_page.dart';

import 'support/journal_test_support.dart';

Future<void> pumpCalendar(
  WidgetTester tester,
  FakeJournalRepository repository, {
  Size size = const Size(390, 844),
  double scale = 1,
  Brightness brightness = Brightness.light,
  DateTime? instant,
  JournalNavigator? navigator,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.of(brightness),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(scale),
          padding: const EdgeInsets.only(top: 24),
        ),
        child: child!,
      ),
      home: Scaffold(
        body: FieldJournalPage(
          repository: repository,
          clock: TestJournalClock(instant ?? DateTime.utc(2026, 10, 25, 4)),
          navigator: navigator,
        ),
        bottomNavigationBar: const SizedBox(height: 64),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Finder recent(int day) => find.byKey(ValueKey('journal-recent-day-$day'));
void main() {
  for (final size in [
    const Size(360, 800),
    const Size(390, 844),
    const Size(430, 932),
  ]) {
    for (final brightness in Brightness.values) {
      for (final failed in [false, true]) {
        testWidgets('calendar fits $size $brightness 1.3 error=$failed', (
          tester,
        ) async {
          final repository = FakeJournalRepository();
          if (failed) {
            repository.historyFailure = const JournalFailure(
              JournalFailureKind.backendUnavailable,
              '读取失败',
            );
          }
          await pumpCalendar(
            tester,
            repository,
            size: size,
            scale: 1.3,
            brightness: brightness,
          );
          expect(tester.takeException(), isNull);
          expect(find.text('日志'), findsOneWidget);
          expect(find.byTooltip('切换到个人十大任务'), findsNothing);
          final history = find.byKey(const Key('journal-history-button'));
          expect(
            tester.getRect(history).bottom,
            lessThan(tester.getRect(recent(0)).top),
          );
          expect(
            tester.getRect(recent(2)).bottom,
            lessThanOrEqualTo(size.height - 64),
          );
          for (var day = 0; day < 3; day++) {
            final texts = tester
                .widgetList<Text>(
                  find.descendant(of: recent(day), matching: find.byType(Text)),
                )
                .toList();
            final preview = texts.last;
            expect(preview.maxLines, inInclusiveRange(1, 2));
            expect(preview.overflow, TextOverflow.ellipsis);
            expect(preview.data, failed ? '读取失败，请重试' : '未提交日志');
          }
        });
      }
    }
  }
  testWidgets('六周月份与返回本月按钮在窄屏放大字号下仍可达', (tester) async {
    await pumpCalendar(
      tester,
      FakeJournalRepository(),
      size: const Size(360, 800),
      scale: 1.3,
      instant: DateTime.utc(2026, 9, 1, 4),
    );
    await tester.tap(find.byTooltip('上个月'));
    await tester.pumpAndSettle();
    expect(find.text('2026年8月'), findsOneWidget);
    expect(find.text('回到本月'), findsOneWidget);
    expect(tester.takeException(), isNull);
    expect(tester.getRect(recent(2)).bottom, lessThanOrEqualTo(736));
    await tester.tap(find.text('回到本月'));
    await tester.pumpAndSettle();
    expect(find.text('2026年9月'), findsOneWidget);
  });
  testWidgets('日期单独一行，正文间隔12且最多两行，窗口外空日期不能补写', (tester) async {
    final repo = FakeJournalRepository(
      entries: [
        sampleEntry(
          id: 'yesterday',
          businessDate: DateTime.utc(2026, 10, 24),
          body: '很长的摘要内容' * 100,
        ),
      ],
    );
    await pumpCalendar(tester, repo, size: const Size(430, 932));
    final texts = find.descendant(of: recent(1), matching: find.byType(Text));
    final content = texts.last;
    expect(tester.widget<Text>(content).maxLines, 2);
    final date = find.descendant(of: recent(1), matching: find.text('10月24日'));
    expect(
      tester.getRect(content).top - tester.getRect(date).bottom,
      greaterThanOrEqualTo(12),
    );
    await tester.tap(find.byKey(const ValueKey('journal-calendar-day-22')));
    await tester.pumpAndSettle();
    expect(find.byType(JournalEditorPage), findsNothing);
    expect(find.text('该日期没有日志，仅可补写今天、昨天和前天。'), findsOneWidget);
  });
  testWidgets(
    'cross-month recent summaries are deduplicated and independent of browsing month',
    (tester) async {
      final repo = FakeJournalRepository(
        entries: [
          sampleEntry(
            id: 'oct31',
            businessDate: DateTime.utc(2026, 10, 31),
            body: '十月末的已提交日志',
          ),
          sampleEntry(
            id: 'oct30',
            businessDate: DateTime.utc(2026, 10, 30),
            body: '前天正文',
          ),
        ],
      );
      final nav = RecordingJournalNavigator();
      await pumpCalendar(
        tester,
        repo,
        instant: DateTime.utc(2026, 11, 1, 4),
        navigator: nav,
      );
      expect(repo.monthReads, [DateTime.utc(2026, 11), DateTime.utc(2026, 10)]);
      expect(find.text('十月末的已提交日志'), findsOneWidget);
      await tester.tap(recent(1));
      await tester.pump();
      expect(nav.calls, contains('read:oct31'));
      await tester.tap(find.byTooltip('上个月'));
      await tester.pumpAndSettle();
      expect(repo.monthReads.skip(2), [
        DateTime.utc(2026, 10),
        DateTime.utc(2026, 11),
      ]);
      expect(find.text('十月末的已提交日志'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('older month response cannot replace current month', (
    tester,
  ) async {
    final repo = FakeJournalRepository();
    final pending = Completer<List<JournalSummary>>();
    await pumpCalendar(tester, repo);
    repo.monthHook = (month) =>
        month.month == 9 ? pending.future : Future.value([]);
    await tester.tap(find.byTooltip('上个月'));
    await tester.pump();
    await tester.tap(find.byTooltip('下个月'));
    await tester.pumpAndSettle();
    pending.complete([
      JournalSummary(
        id: 'stale',
        businessDate: DateTime.utc(2026, 9, 25),
        preview: '过期响应',
      ),
    ]);
    await tester.pumpAndSettle();
    expect(find.text('2026年10月'), findsOneWidget);
    expect(find.text('过期响应'), findsNothing);
    expect(tester.takeException(), isNull);
  });
  testWidgets('creation opens editor and saves existing date with same id', (
    tester,
  ) async {
    final today = DateTime.utc(2026, 10, 25);
    final repo = FakeJournalRepository(
      todayEntry: sampleEntry(id: 'same-id', businessDate: today, body: '原正文'),
    );
    await pumpCalendar(tester, repo);
    await tester.tap(find.byTooltip('创建日志'));
    await tester.pumpAndSettle();
    expect(find.byType(JournalEditorPage), findsOneWidget);
    await tester.enterText(find.byKey(const Key('journal-body-field')), '更新正文');
    await tester.pump();
    await tester.tap(find.byKey(const Key('journal-save-button')));
    await tester.pumpAndSettle();
    expect(repo.todayEntry!.id, 'same-id');
    expect(repo.todayEntry!.body, '更新正文');
    expect(repo.storedEntryCount, 1);
  });
  testWidgets('subordinates and history remain calendar header/body actions', (
    tester,
  ) async {
    final nav = RecordingJournalNavigator();
    await pumpCalendar(tester, FakeJournalRepository(), navigator: nav);
    await tester.tap(find.byTooltip('查看下级日志'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('journal-history-button')));
    await tester.pump();
    expect(nav.calls, containsAll(['subordinates', 'history']));
  });
}
