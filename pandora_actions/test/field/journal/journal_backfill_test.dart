import 'dart:ui' show SemanticsAction;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_draft.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_draft_store.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_entry.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_failure.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_repository.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_task_ref.dart';
import 'package:pandora_actions/field/features/journal/state/journal_editor_controller.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_history_page.dart';
import 'package:pandora_actions/field/pages/field_journal_page.dart';

import 'support/journal_test_support.dart';

class DateRepository extends FakeJournalRepository
    implements JournalDateRepository {
  final entries = <DateTime, JournalEntry>{};
  DateTime? savedDate;
  List<int>? savedInitialTags;
  bool failSave = false;

  @override
  Future<JournalEntry?> loadJournalForDate(DateTime date) async =>
      entries[date];

  @override
  Future<JournalSaveResult> saveJournalForDate(
    DateTime date,
    JournalDraft draft, {
    List<int>? initialTagIds,
  }) async {
    if (failSave) {
      throw const JournalFailure(JournalFailureKind.unexpected, '保存失败');
    }
    savedDate = date;
    savedInitialTags = initialTagIds;
    final entry = sampleEntry(
      id: entries[date]?.id ?? '99',
      businessDate: date,
      createdAt: entries[date]?.createdAt ?? now(),
      body: draft.body,
      references: draft.references,
    );
    entries[date] = entry;
    return JournalSaveResult(entry: entry);
  }
}

void main() {
  testWidgets('补写语义保存先确认再写入', (tester) async {
    final semantics = tester.ensureSemantics();
    final date = journalTestBusinessDate.subtract(const Duration(days: 1));
    final repository = DateRepository();
    await tester.pumpWidget(
      journalTestHost(
        FieldJournalPage(
          repository: repository,
          clock: TestJournalClock(journalTestInstant),
          businessDate: date,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('journal-body-field')), '补写正文');
    await tester.pump();
    final node = tester.getSemantics(find.bySemanticsLabel('保存日志'));
    node.owner!.performAction(node.id, SemanticsAction.tap);
    await tester.pumpAndSettle();
    expect(find.text('确认补写历史日志？'), findsOneWidget);
    expect(repository.savedDate, isNull);
    await tester.tap(find.text('确认补写'));
    await tester.pumpAndSettle();
    expect(repository.savedDate, date);
    semantics.dispose();
  });
  test('补写昨天前天确认创建一次且保存后仍有编辑窗口', () async {
    for (final age in <int>[1, 2]) {
      final DateTime date = journalTestBusinessDate.subtract(
        Duration(days: age),
      );
      final DateRepository repo = DateRepository();
      final JournalEditorController controller = JournalEditorController(
        repository: repo,
        clock: TestJournalClock(journalTestInstant),
        targetDate: date,
      );
      await controller.load();
      expect(controller.isBackfill, isTrue);
      expect(controller.canBackfill, isTrue);
      expect(controller.canChooseInitialTags, isTrue);
      controller.updateBody('补写正文');
      controller.setReferences(<JournalTaskRef>[sampleTask('7')]);
      expect(controller.canSubmit, isTrue);

      final JournalSubmitOutcome first = await controller.submit();
      expect(first.status, JournalSubmitStatus.confirmationRequired);
      expect(repo.savedDate, isNull);

      final JournalSubmitOutcome saved = await controller.submit(
        backfillConfirmed: true,
      );
      expect(saved.isSaved, isTrue);
      expect(repo.savedDate, date);
      expect(controller.isReadOnly, isFalse);
      expect(controller.canSubmit, isFalse);
      expect(controller.canChooseInitialTags, isFalse);
      final String id = controller.existingEntry!.id;

      final JournalSubmitOutcome again = await controller.submit(
        backfillConfirmed: true,
      );
      expect(again.status, JournalSubmitStatus.ignored);
      expect(controller.existingEntry!.id, id);
      expect(controller.draft.body, '补写正文');
      controller.dispose();

      final JournalEditorController reopened = JournalEditorController(
        repository: repo,
        clock: TestJournalClock(journalTestInstant),
        targetDate: date,
      );
      await reopened.load();
      expect(reopened.isReadOnly, isFalse);
      expect(reopened.draft.body, '补写正文');
      expect(reopened.draft.references.single.taskId, '7');
      expect(reopened.canSubmit, isFalse);
      reopened.dispose();
    }
  });

  test('补写跨日仍在窗口可提交一次，跨出窗口不发写入且保留草稿', () async {
    final DateTime date = journalTestBusinessDate.subtract(
      const Duration(days: 1),
    );
    final TestJournalClock clock = TestJournalClock(journalTestInstant);
    final DateRepository repo = DateRepository()..now = clock.now;
    final JournalEditorController inside = JournalEditorController(
      repository: repo,
      clock: clock,
      targetDate: date,
    );
    await inside.load();
    inside.updateBody('跨日补写');
    // D-1 → D-2：仍在新业务日的补写窗口。
    clock.instant = journalTestInstant.add(const Duration(days: 1));
    expect(inside.canBackfill, isTrue);
    expect(inside.hasDayRolledOver, isFalse);
    expect((await inside.submit(backfillConfirmed: true)).isSaved, isTrue);
    expect(inside.isReadOnly, isFalse);
    expect(repo.savedDate, date);
    inside.dispose();

    final DateRepository laterRepo = DateRepository();
    final TestJournalClock laterClock = TestJournalClock(journalTestInstant);
    final JournalEditorController outside = JournalEditorController(
      repository: laterRepo,
      clock: laterClock,
      targetDate: date,
    );
    await outside.load();
    outside.updateBody('保留输入');
    laterClock.instant = journalTestInstant.add(const Duration(days: 2));
    expect(outside.canBackfill, isFalse);
    expect(outside.hasDayRolledOver, isTrue);
    final JournalSubmitOutcome rejected = await outside.submit(
      backfillConfirmed: true,
    );
    expect(rejected.isSaved, isFalse);
    expect(outside.draft.body, '保留输入');
    expect(laterRepo.savedDate, isNull);
    outside.dispose();
  });

  test('补写草稿按日期隔离，刷新及保存失败保留输入', () async {
    final DateRepository repo = DateRepository();
    final InMemoryJournalDraftStore store = InMemoryJournalDraftStore();
    final DateTime date = journalTestBusinessDate.subtract(
      const Duration(days: 1),
    );
    final JournalEditorController controller = JournalEditorController(
      repository: repo,
      clock: TestJournalClock(journalTestInstant),
      targetDate: date,
      draftStore: store,
    );
    await controller.load();
    controller.updateBody('昨日草稿');
    await controller.refresh();
    expect(controller.draft.body, '昨日草稿');
    repo.failSave = true;
    expect((await controller.submit(backfillConfirmed: true)).isSaved, isFalse);
    expect(controller.draft.body, '昨日草稿');
    controller.dispose();
    final JournalEditorController reopened = JournalEditorController(
      repository: repo,
      clock: TestJournalClock(journalTestInstant),
      targetDate: date,
      draftStore: store,
    );
    await reopened.load();
    expect(reopened.draft.body, '昨日草稿');
    expect(reopened.canBackfill, isTrue);
    reopened.dispose();

    final JournalEditorController today = JournalEditorController(
      repository: repo,
      clock: TestJournalClock(journalTestInstant),
      draftStore: store,
    );
    await today.load();
    expect(today.draft.body, isEmpty);
    today.dispose();
  });

  test('历史已有日志只读，今天页跨日后不静默降级为补写', () async {
    final DateTime history = journalTestBusinessDate.subtract(
      const Duration(days: 1),
    );
    final DateRepository repo = DateRepository();
    repo.entries[history] = sampleEntry(
      id: 'original',
      businessDate: history,
      body: '先成功的原文',
      references: <JournalTaskRef>[sampleTask('original-ref')],
    );
    final JournalEditorController readOnly = JournalEditorController(
      repository: repo,
      clock: TestJournalClock(journalTestInstant),
      targetDate: history,
    );
    await readOnly.load();
    expect(readOnly.isReadOnly, isTrue);
    expect(readOnly.canSubmit, isFalse);
    readOnly.updateBody('不能覆盖');
    expect(
      (await readOnly.submit(backfillConfirmed: true)).status,
      JournalSubmitStatus.ignored,
    );
    expect(repo.entries[history]!.body, '先成功的原文');
    readOnly.dispose();

    final TestJournalClock clock = TestJournalClock(journalTestInstant);
    final JournalEditorController today = JournalEditorController(
      repository: repo,
      clock: clock,
    );
    await today.load();
    // 今天还没有记录：写一篇今天的日志，再编辑它跨日。
    today.updateBody('今天的正文');
    expect((await today.submit()).isSaved, isTrue);
    today.updateBody('跨日后的修改');
    clock.instant = journalTestInstant.add(const Duration(days: 1));
    expect(today.hasDayRolledOver, isFalse);
    expect(today.isReadOnly, isTrue);
    final JournalSubmitOutcome rejected = await today.submit();
    expect(rejected.status, JournalSubmitStatus.ignored);
    expect(today.draft.body, '跨日后的修改');
    today.dispose();
  });

  testWidgets('历史页补写入口打开日期选择器，范围仅三天', (tester) async {
    await tester.pumpWidget(
      journalTestHost(JournalHistoryPage(repository: DateRepository())),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('补写日志'));
    await tester.pumpAndSettle();
    final DatePickerDialog picker = tester.widget<DatePickerDialog>(
      find.byType(DatePickerDialog),
    );
    expect(picker.lastDate.difference(picker.firstDate).inDays, 2);
  });

  testWidgets('补写编辑器显示目标日期与返回入口', (tester) async {
    final DateTime date = journalTestBusinessDate.subtract(
      const Duration(days: 1),
    );
    await tester.pumpWidget(
      journalTestHost(
        FieldJournalPage(
          repository: DateRepository(),
          clock: TestJournalClock(journalTestInstant),
          businessDate: date,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('2026.08.31 周一'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
