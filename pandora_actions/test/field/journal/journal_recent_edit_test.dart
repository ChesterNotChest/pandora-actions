import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_day.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_draft_store.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_entry.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_failure.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_read_page.dart';
import 'package:pandora_actions/field/pages/field_journal_page.dart';

import 'support/journal_test_support.dart';

Future<void> pumpRead(
  WidgetTester tester,
  FakeJournalRepository repository, {
  String journalId = '1',
  TestJournalClock? clock,
}) async {
  await tester.pumpWidget(
    journalTestHost(
      JournalReadPage(
        journalId: journalId,
        repository: repository,
        clock: clock ?? TestJournalClock(journalTestInstant),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUp(InMemoryJournalDraftStore.shared.clearAll);
  test('自然日窗口：只有今天可编辑，昨天/前天只可补写缺失', () {
    final DateTime today = DateTime(2026, 1, 1);
    for (int age = -1; age <= 4; age++) {
      final DateTime date = today.subtract(Duration(days: age));
      expect(JournalBusinessDay.isToday(date, today), age == 0);
      expect(JournalBusinessDay.canBackfill(date, today), age == 1 || age == 2);
      expect(
        JournalBusinessDay.isWithinWriteWindow(date, today),
        age >= 0 && age <= 2,
      );
    }
  });

  for (final scenario in <(DateTime, bool)>[
    (DateTime(2026, 8, 29), true),
    (DateTime(2026, 8, 31), true),
    (DateTime(2026, 9, 2), true),
    (journalTestBusinessDate, false),
  ]) {
    testWidgets('历史/未来/他人日志不提供修改 ${scenario.$1} ${scenario.$2}', (
      tester,
    ) async {
      final FakeJournalRepository repository = FakeJournalRepository(
        entries: <JournalEntry>[
          sampleEntry(
            id: '1',
            businessDate: scenario.$1,
            body: '原文',
            isOwn: scenario.$2,
          ),
        ],
      );
      await pumpRead(tester, repository);
      expect(find.text('修改日志'), findsNothing);
      expect(find.byKey(const Key('journal-read-edit-button')), findsNothing);
    });
  }

  testWidgets('今天编辑从全文进入完整旧编辑器并保存', (tester) async {
    final FakeJournalRepository repository = FakeJournalRepository(
      todayEntry: sampleEntry(
        id: '1',
        businessDate: journalTestBusinessDate,
        body: '今天原文',
        isOwn: true,
      ),
    );
    await pumpRead(tester, repository);
    await tester.tap(find.byKey(const Key('journal-read-edit-button')));
    await tester.pumpAndSettle();

    expect(find.byType(JournalEditorPage), findsOneWidget);
    expect(find.byKey(const Key('journal-body-field')), findsOneWidget);
    await tester.enterText(find.byKey(const Key('journal-body-field')), '今天修改');
    await tester.pump();
    await tester.tap(find.byKey(const Key('journal-save-button')));
    await tester.pumpAndSettle();

    expect(repository.todayEntry!.body, '今天修改');
    expect(repository.savedDrafts.single.body, '今天修改');
    expect(find.text('日志已保存。'), findsOneWidget);
    // 仍是完整编辑页，而不是全文页内联小表单。
    expect(find.byKey(const Key('journal-body-field')), findsOneWidget);
  });

  testWidgets('今天编辑跨零点拒绝保存且保留输入', (tester) async {
    final TestJournalClock clock = TestJournalClock(journalTestInstant);
    final FakeJournalRepository repository = FakeJournalRepository(
      todayEntry: sampleEntry(
        id: '1',
        businessDate: journalTestBusinessDate,
        body: '今天原文',
        isOwn: true,
      ),
    );
    await pumpRead(tester, repository, clock: clock);
    await tester.tap(find.byKey(const Key('journal-read-edit-button')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('journal-body-field')), '保留草稿');
    await tester.pump();
    clock.instant = journalTestInstant.add(const Duration(days: 1));
    await tester.tap(find.byKey(const Key('journal-save-button')));
    await tester.pumpAndSettle();

    expect(repository.saveCount, 0);
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('journal-body-field')))
          .controller!
          .text,
      '保留草稿',
    );
    expect(find.textContaining('已跨过当天零点'), findsOneWidget);
  });

  testWidgets('今天保存失败保留输入，报告失败仍保存并保留引用', (tester) async {
    final FakeJournalRepository repository = FakeJournalRepository(
      todayEntry: sampleEntry(
        id: '1',
        businessDate: journalTestBusinessDate,
        body: '旧工作',
        isOwn: true,
        references: [sampleTask('t1')],
      ),
    );
    await pumpRead(tester, repository);
    await tester.tap(find.byKey(const Key('journal-read-edit-button')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('journal-body-field')), '修改工作');
    await tester.pump();

    repository.saveFailure = const JournalFailure(
      JournalFailureKind.unexpected,
      '保存失败',
    );
    await tester.tap(find.byKey(const Key('journal-save-button')));
    await tester.pumpAndSettle();
    expect(find.textContaining('保存失败'), findsOneWidget);
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('journal-body-field')))
          .controller!
          .text,
      '修改工作',
    );

    repository
      ..saveFailure = null
      ..reportStateAfterSave = JournalReportState.failed
      ..reportMessageAfterSave = '报告失败';
    await tester.tap(find.byKey(const Key('journal-save-button')));
    await tester.pumpAndSettle();
    expect(repository.savedDrafts.last.body, '修改工作');
    expect(repository.savedDrafts.last.references.single.taskId, 't1');
    expect(find.textContaining('报告失败'), findsWidgets);
  });
}
