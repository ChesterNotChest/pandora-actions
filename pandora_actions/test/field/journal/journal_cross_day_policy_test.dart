import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/journal/state/journal_editor_controller.dart';

import 'support/journal_test_support.dart';

void main() {
  test('backfillAcrossMidnightInsideWindowCanSubmitOnce', () async {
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
    controller.updateBody('跨日仍在窗口');
    clock.instant = journalTestInstant.add(const Duration(days: 1));
    expect(controller.canBackfill, isTrue);
    expect(controller.hasDayRolledOver, isFalse);
    final JournalSubmitOutcome outcome = await controller.submit(
      backfillConfirmed: true,
    );
    expect(outcome.isSaved, isTrue);
    expect(controller.isReadOnly, isTrue);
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

  test('todayEditorAcrossMidnightDoesNotSilentlyBackfill', () async {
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
    expect(controller.hasDayRolledOver, isTrue);
    final JournalSubmitOutcome outcome = await controller.submit(
      backfillConfirmed: true,
    );
    expect(outcome.status, JournalSubmitStatus.dayRolledOver);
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
