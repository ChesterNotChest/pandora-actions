import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_draft.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_draft_store.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_entry.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_failure.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_repository.dart';
import 'package:pandora_actions/field/features/journal/state/journal_editor_controller.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_history_page.dart';
import 'package:pandora_actions/field/pages/field_journal_page.dart';

import 'support/journal_test_support.dart';

class DateRepository extends FakeJournalRepository
    implements JournalDateRepository {
  final entries = <DateTime, JournalEntry>{};
  DateTime? savedDate;
  bool failSave = false;
  @override
  Future<JournalEntry?> loadJournalForDate(DateTime date) async =>
      entries[date];
  @override
  Future<JournalSaveResult> saveJournalForDate(
    DateTime date,
    JournalDraft draft,
  ) async {
    if (failSave) {
      throw const JournalFailure(JournalFailureKind.unexpected, '保存失败');
    }
    savedDate = date;
    final entry = sampleEntry(
      id: entries[date]?.id ?? '99',
      businessDate: date,
      body: draft.body,
      references: draft.references,
    );
    entries[date] = entry;
    return JournalSaveResult(entry: entry);
  }
}

void main() {
  test('补写昨天及前天，保存明确日期，已有日志复用身份与引用', () async {
    for (final age in [1, 2]) {
      final date = journalTestBusinessDate.subtract(Duration(days: age));
      final repo = DateRepository();
      final controller = JournalEditorController(
        repository: repo,
        clock: TestJournalClock(journalTestInstant),
        targetDate: date,
      );
      await controller.load();
      expect(controller.hasExistingEntry, isFalse);
      expect(controller.openBusinessDate, date);
      controller.updateBody('补写正文');
      controller.setReferences([sampleTask('7')]);
      expect((await controller.submit()).isSaved, isTrue);
      expect(repo.savedDate, date);
      final id = controller.existingEntry!.id;
      controller.dispose();
      final reopened = JournalEditorController(
        repository: repo,
        clock: TestJournalClock(journalTestInstant),
        targetDate: date,
      );
      await reopened.load();
      expect(reopened.draft.body, '补写正文');
      expect(reopened.draft.references.single.taskId, '7');
      reopened.setReferences([]);
      expect(reopened.draft.references.single.taskId, '7');
      reopened.updateBody('修订');
      await reopened.submit();
      expect(reopened.existingEntry!.id, id);
      reopened.dispose();
    }
  });
  test('跨日仍在三天内可补写，越界和未来不发写入且保留草稿', () async {
    final date = journalTestBusinessDate;
    final clock = TestJournalClock(journalTestInstant);
    final repo = DateRepository();
    final controller = JournalEditorController(
      repository: repo,
      clock: clock,
      targetDate: date,
    );
    await controller.load();
    controller.updateBody('跨日补写');
    clock.instant = journalTestInstant.add(const Duration(days: 1));
    expect((await controller.submit()).isSaved, isTrue);
    repo.savedDate = null;
    controller.updateBody('保留输入');
    clock.instant = journalTestInstant.add(const Duration(days: 3));
    expect((await controller.submit()).isSaved, isFalse);
    expect(repo.savedDate, isNull);
    expect(controller.draft.body, '保留输入');
    controller.dispose();
    final future = JournalEditorController(
      repository: repo,
      clock: TestJournalClock(journalTestInstant),
      targetDate: date.add(const Duration(days: 1)),
    );
    await future.load();
    future.updateBody('未来');
    expect((await future.submit()).isSaved, isFalse);
    expect(repo.savedDate, isNull);
    future.dispose();
  });
  test('补写草稿按日期隔离，刷新及保存失败保留输入', () async {
    final repo = DateRepository();
    final store = InMemoryJournalDraftStore();
    final date = journalTestBusinessDate.subtract(const Duration(days: 1));
    final c = JournalEditorController(
      repository: repo,
      clock: TestJournalClock(journalTestInstant),
      targetDate: date,
      draftStore: store,
    );
    await c.load();
    c.updateBody('昨日草稿');
    await c.refresh();
    expect(c.draft.body, '昨日草稿');
    repo.failSave = true;
    expect((await c.submit()).isSaved, isFalse);
    expect(c.draft.body, '昨日草稿');
    c.dispose();
    final reopened = JournalEditorController(
      repository: repo,
      clock: TestJournalClock(journalTestInstant),
      targetDate: date,
      draftStore: store,
    );
    await reopened.load();
    expect(reopened.draft.body, '昨日草稿');
    reopened.dispose();
    final today = JournalEditorController(
      repository: repo,
      clock: TestJournalClock(journalTestInstant),
      draftStore: store,
    );
    await today.load();
    expect(today.draft.body, isEmpty);
    today.dispose();
  });
  for (final reopen in [true, false]) {
    test(reopen ? '次日恢复草稿只恢复正文并固定原引用' : '编辑中跨日保存失败仍固定原引用并同步草稿', () async {
      final date = journalTestBusinessDate;
      final clock = TestJournalClock(journalTestInstant);
      final repo = DateRepository();
      repo.entries[date] = sampleEntry(references: [sampleTask('original')]);
      repo.todayEntry = repo.entries[date];
      final store = InMemoryJournalDraftStore();
      JournalEditorController build({DateTime? target}) =>
          JournalEditorController(
            repository: repo,
            clock: clock,
            targetDate: target,
            draftStore: store,
          );
      var controller = build(target: reopen ? null : date);
      await controller.load();
      controller.updateBody('未保存正文');
      controller.setReferences([sampleTask('unsaved-reference')]);
      expect(
        store.read('anonymous', date)!.references.single.taskId,
        'unsaved-reference',
      );
      clock.instant = journalTestInstant.add(const Duration(days: 1));
      if (reopen) {
        controller.dispose();
        controller = build(target: date);
        await controller.load();
        expect(controller.draft.references.single.taskId, 'original');
      }
      expect(controller.canEditReferences, isFalse);
      if (!reopen) {
        repo.failSave = true;
        expect((await controller.submit()).isSaved, isFalse);
      }
      expect(
        store.read('anonymous', date)!.references.single.taskId,
        'original',
      );
      expect(controller.draft.body, '未保存正文');
      await controller.refresh();
      expect(controller.draft.references.single.taskId, 'original');
      repo.failSave = false;
      expect((await controller.submit()).isSaved, isTrue);
      expect(repo.entries[date]!.id, 'jrn-1');
      expect(repo.entries[date]!.body, '未保存正文');
      expect(repo.entries[date]!.references.single.taskId, 'original');
      expect(store.read('anonymous', date), isNull);
      controller.dispose();
    });
  }
  testWidgets('历史页补写入口打开日期选择器，范围仅三天', (tester) async {
    await tester.pumpWidget(
      journalTestHost(JournalHistoryPage(repository: DateRepository())),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('补写日志'));
    await tester.pumpAndSettle();
    final picker = tester.widget<DatePickerDialog>(
      find.byType(DatePickerDialog),
    );
    expect(picker.lastDate.difference(picker.firstDate).inDays, 2);
  });
  testWidgets('补写编辑器显示目标日期与返回入口', (tester) async {
    final date = journalTestBusinessDate.subtract(const Duration(days: 1));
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
