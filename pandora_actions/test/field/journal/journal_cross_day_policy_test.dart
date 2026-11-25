import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/journal/state/journal_editor_controller.dart';

import 'support/journal_test_support.dart';

void main() {
  test('今天打开的已有日志跨午夜后仍在24小时窗口内按原id保存', () async {
    final created = DateTime.utc(2026, 9, 1, 15, 55);
    final clock = TestJournalClock(created);
    final entry = sampleEntry(
      id: '71',
      createdAt: created,
      body: '午夜前原文',
      isOwn: true,
    );
    final repository = FakeJournalRepository(todayEntry: entry);
    final controller = JournalEditorController(
      repository: repository,
      clock: clock,
    );
    addTearDown(controller.dispose);
    await controller.load();
    clock.instant = created.add(const Duration(minutes: 10));
    controller.updateBody('午夜后更新同一条');
    expect(controller.openedAsToday, isTrue);
    expect(controller.hasDayRolledOver, isFalse);
    expect(controller.canSubmit, isTrue);
    final outcome = await controller.submit();
    expect(outcome.status, JournalSubmitStatus.saved);
    expect(repository.rewrittenIds, ['71']);
    expect(repository.storedEntryCount, 1);
    expect(repository.storedEntries.single.id, '71');
    expect(repository.storedEntries.single.businessDate, entry.businessDate);
    expect(repository.storedEntries.single.createdAt, created);
    expect(repository.storedEntries.single.body, '午夜后更新同一条');
  });

  test('backfillAcrossMidnightInsideWindowCanSubmitOnce', () async {
    final DateTime date = journalTestBusinessDate.subtract(
      const Duration(days: 1),
    );
    final TestJournalClock clock = TestJournalClock(journalTestInstant);
    final FakeJournalRepository repository = FakeJournalRepository()
      ..now = clock.now;
    final JournalEditorController controller = JournalEditorController(
      repository: repository,
      clock: clock,
      targetDate: date,
    );
    await controller.load();
    controller.updateBody('跨日仍在窗口');
    clock.instant = journalTestInstant.add(const Duration(days: 1));
    expect(controller.canBackfill, isTrue);
    expect(controller.hasDayRolledOver, isFalse);
    final JournalSubmitOutcome outcome = await controller.submit(
      backfillConfirmed: true,
    );
    expect(outcome.isSaved, isTrue);
    expect(controller.isReadOnly, isFalse);
    expect(repository.saveCount, 1);
    controller.dispose();
  });

  test('backfillAcrossMidnightOutsideWindowKeepsDraft', () async {
    final DateTime date = journalTestBusinessDate.subtract(
      const Duration(days: 1),
    );
    final TestJournalClock clock = TestJournalClock(journalTestInstant);
    final FakeJournalRepository repository = FakeJournalRepository();
    final JournalEditorController controller = JournalEditorController(
      repository: repository,
      clock: clock,
      targetDate: date,
    );
    await controller.load();
    controller.updateBody('超出窗口的草稿');
    clock.instant = journalTestInstant.add(const Duration(days: 2));
    expect(controller.canBackfill, isFalse);
    expect(controller.hasDayRolledOver, isTrue);
    final JournalSubmitOutcome outcome = await controller.submit(
      backfillConfirmed: true,
    );
    expect(outcome.status, JournalSubmitStatus.dayRolledOver);
    expect(repository.saveCount, 0);
    expect(controller.draft.body, '超出窗口的草稿');
    controller.dispose();
  });

  test('已有日志满24小时后拒绝写入且保留草稿', () async {
    final TestJournalClock clock = TestJournalClock(journalTestInstant);
    final FakeJournalRepository repository = FakeJournalRepository(
      todayEntry: sampleEntry(
        id: 'today',
        businessDate: journalTestBusinessDate,
        body: '今天原文',
        isOwn: true,
      ),
    );
    final JournalEditorController controller = JournalEditorController(
      repository: repository,
      clock: clock,
    );
    await controller.load();
    controller.updateBody('跨日后的今天修改');
    clock.instant = journalTestInstant.add(const Duration(days: 1));
    expect(controller.hasDayRolledOver, isFalse);
    expect(controller.isReadOnly, isTrue);
    final JournalSubmitOutcome outcome = await controller.submit(
      backfillConfirmed: true,
    );
    expect(outcome.status, JournalSubmitStatus.ignored);
    expect(repository.saveCount, 0);
    expect(controller.draft.body, '跨日后的今天修改');
    controller.dispose();
  });

  test('explicitTodayTargetAcrossMidnightAlsoRejectsBackfill', () async {
    final TestJournalClock clock = TestJournalClock(journalTestInstant);
    final FakeJournalRepository repository = FakeJournalRepository();
    final JournalEditorController controller = JournalEditorController(
      repository: repository,
      clock: clock,
      targetDate: journalTestBusinessDate,
    );
    await controller.load();
    controller.updateBody('今天页跨日');
    clock.instant = journalTestInstant.add(const Duration(days: 1));
    expect(controller.openedAsToday, isTrue);
    final JournalSubmitOutcome outcome = await controller.submit(
      backfillConfirmed: true,
    );
    expect(outcome.status, JournalSubmitStatus.dayRolledOver);
    expect(repository.saveCount, 0);
    controller.dispose();
  });
}
