import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/annotations/annotation_repository.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_entry.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_failure.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_task_ref.dart';
import 'package:pandora_actions/field/features/journal/state/journal_editor_controller.dart';
import 'package:pandora_actions/field/pages/field_journal_page.dart';

import 'support/journal_test_support.dart';

final DateTime backfillDate = journalTestBusinessDate.subtract(
  const Duration(days: 1),
);

Future<void> pumpBackfill(
  WidgetTester tester,
  FakeJournalRepository repository, {
  FakeAnnotationRepository? annotations,
  DateTime? date,
}) async {
  await tester.pumpWidget(
    journalTestHost(
      FieldJournalPage(
        repository: repository,
        clock: TestJournalClock(journalTestInstant),
        businessDate: date ?? backfillDate,
        annotationRepository: annotations,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> selectInitialTags(WidgetTester tester) async {
  await tester.ensureVisible(
    find.byKey(const Key('journal-initial-tags-choose')),
  );
  await tester.tap(find.byKey(const Key('journal-initial-tags-choose')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('journal-initial-tag-choice-1')));
  await tester.tap(find.byKey(const ValueKey('journal-initial-tag-choice-2')));
  await tester.pump();
  await tester.tap(find.byKey(const Key('journal-initial-tags-confirm')));
  await tester.pumpAndSettle();
}

Future<void> tapSave(WidgetTester tester) async {
  await tester.ensureVisible(find.byKey(const Key('journal-save-button')));
  await tester.tap(find.byKey(const Key('journal-save-button')));
  await tester.pumpAndSettle();
}

void main() {
  test('补写日期跨到三天前仍可按创建时刻在窗口内保存', () async {
    final initial = DateTime.utc(2026, 11, 4, 15, 30);
    final clock = TestJournalClock(initial);
    final target = DateTime(2026, 11, 2);
    final repository = FakeJournalRepository(
      entries: [
        JournalEntry(
          id: 'recent',
          businessDate: target,
          body: '原文',
          createdAt: initial,
          isOwn: true,
        ),
      ],
    );
    final controller = JournalEditorController(
      repository: repository,
      clock: clock,
      targetDate: target,
    );
    addTearDown(controller.dispose);
    await controller.load();
    clock.instant = initial.add(const Duration(hours: 1));
    controller.updateBody('跨日后修改');
    final outcome = await controller.submit();
    expect(outcome.status, JournalSubmitStatus.saved);
    expect(repository.storedEntries.single.body, '跨日后修改');
  });

  testWidgets('confirmBackfillSubmitsOnceWithTagsAndKeepsEditWindow', (
    tester,
  ) async {
    final FakeJournalRepository repository = FakeJournalRepository();
    final FakeAnnotationRepository annotations = FakeAnnotationRepository();
    await pumpBackfill(tester, repository, annotations: annotations);

    expect(find.byKey(const Key('journal-initial-tags')), findsOneWidget);
    await selectInitialTags(tester);
    await tester.enterText(
      find.byKey(const Key('journal-body-field')),
      '历史补写正文',
    );
    await tester.pump();

    await tapSave(tester);
    expect(find.text('确认补写历史日志？'), findsOneWidget);
    expect(find.text('将为该日期新建一条日志，保存后 24 小时内仍可编辑。'), findsOneWidget);
    expect(repository.saveCount, 0);
    await tester.tap(find.text('确认补写'));
    await tester.pumpAndSettle();

    expect(repository.saveCount, 1);
    expect(repository.savedInitialTagIds.single, <int>[1, 2]);
    expect(find.text('补写成功，已保存。'), findsOneWidget);
    expect(find.byKey(const Key('journal-readonly-body')), findsNothing);
    expect(find.byKey(const Key('journal-body-field')), findsOneWidget);
    expect(find.byKey(const Key('journal-save-button')), findsOneWidget);
    expect(
      find.byKey(const Key('journal-cancel-changes-button')),
      findsNothing,
    );
    expect(find.byKey(const Key('journal-initial-tags')), findsNothing);
    expect(find.text('选择标签'), findsNothing);
  });

  testWidgets('backfilledEntryStaysEditableWithinWindow', (tester) async {
    tester.view.physicalSize = const Size(900, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // 服务端回传创建时刻，且距当前不足 24 小时：补写成功不等于立刻只读。
    final FakeJournalRepository repository = FakeJournalRepository()
      ..createdAtAfterSave = journalTestInstant;
    await pumpBackfill(
      tester,
      repository,
      annotations: FakeAnnotationRepository(),
    );

    await tester.enterText(
      find.byKey(const Key('journal-body-field')),
      '窗口内可改',
    );
    await tester.pump();
    await tapSave(tester);
    await tester.tap(find.text('确认补写'));
    await tester.pumpAndSettle();

    expect(repository.saveCount, 1);
    expect(find.text('补写成功，已保存。'), findsOneWidget);
    expect(find.byKey(const Key('journal-readonly-body')), findsNothing);
    expect(find.byKey(const Key('journal-body-field')), findsOneWidget);
    expect(find.byKey(const Key('journal-save-button')), findsOneWidget);

    // 再改一次应更新同一条日志，不新建第二条。
    await tester.enterText(
      find.byKey(const Key('journal-body-field')),
      '窗口内再改一次',
    );
    await tester.pump();
    await tapSave(tester);
    await tester.pumpAndSettle();

    expect(repository.saveCount, 2);
    expect(repository.storedEntryCount, 1);
    expect(repository.storedEntries.single.body, '窗口内再改一次');
    expect(find.byKey(const Key('journal-readonly-body')), findsNothing);
  });

  testWidgets('cancelBackfillConfirmationKeepsDraftAndSendsNothing', (
    tester,
  ) async {
    final FakeJournalRepository repository = FakeJournalRepository();
    await pumpBackfill(
      tester,
      repository,
      annotations: FakeAnnotationRepository(),
    );
    await tester.enterText(
      find.byKey(const Key('journal-body-field')),
      '取消也要保留的草稿',
    );
    await tester.pump();
    await tapSave(tester);
    expect(find.text('确认补写历史日志？'), findsOneWidget);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();

    expect(repository.saveCount, 0);
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('journal-body-field')))
          .controller!
          .text,
      '取消也要保留的草稿',
    );
    expect(find.byKey(const Key('journal-readonly-body')), findsNothing);
  });

  testWidgets('reopenBackfilledDateKeepsEditWindowAndTags', (tester) async {
    tester.view.physicalSize = const Size(900, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final FakeJournalRepository repository = FakeJournalRepository();
    final FakeAnnotationRepository annotations = FakeAnnotationRepository();
    await pumpBackfill(tester, repository, annotations: annotations);
    await tester.enterText(find.byKey(const Key('journal-body-field')), '补写一次');
    await tester.pump();
    await tapSave(tester);
    await tester.tap(find.text('确认补写'));
    await tester.pumpAndSettle();
    expect(repository.saveCount, 1);

    // 关闭当前编辑路由后再重建整棵树，模拟真正退出后从入口重新打开。
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    final FakeAnnotationRepository tagCatalog = FakeAnnotationRepository(
      selected: const [TagLabel(2, '运营', '#CCBBAA')],
    );
    await pumpBackfill(tester, repository, annotations: tagCatalog);
    expect(find.byKey(const Key('journal-readonly-body')), findsNothing);
    expect(find.text('补写一次'), findsOneWidget);
    expect(find.textContaining('运营'), findsOneWidget);
    expect(find.text('选择标签'), findsNothing);
    expect(find.byKey(const Key('journal-save-button')), findsOneWidget);
  });

  testWidgets('existingHistoricalEntryHasNoEditOrTagAffordance', (
    tester,
  ) async {
    final FakeJournalRepository repository = FakeJournalRepository(
      entries: <JournalEntry>[
        sampleEntry(
          id: 'history-1',
          businessDate: backfillDate,
          body: '历史已有正文',
          createdAt: journalTestInstant.subtract(const Duration(hours: 24)),
        ),
      ],
    );
    await pumpBackfill(
      tester,
      repository,
      annotations: FakeAnnotationRepository(editable: true),
    );

    expect(find.byKey(const Key('journal-readonly-body')), findsOneWidget);
    expect(find.text('历史已有正文'), findsOneWidget);
    expect(find.byKey(const Key('journal-body-field')), findsNothing);
    expect(find.byKey(const Key('journal-save-button')), findsNothing);
    expect(find.text('选择标签'), findsNothing);
    // 即使旧服务端误报 editable=true，宿主按创建已满 24 小时收紧入口。
    expect(find.text('保存日志'), findsNothing);
  });

  test('conflictReloadsWinnerAndDiscardsBodyReferencesAndTags', () async {
    final FakeJournalRepository repository = FakeJournalRepository();
    final JournalEditorController controller = JournalEditorController(
      repository: repository,
      clock: TestJournalClock(journalTestInstant),
      targetDate: backfillDate,
    );
    await controller.load();
    controller.updateBody('本页正文');
    controller.setReferences(<JournalTaskRef>[sampleTask('unsaved')]);
    controller.setInitialTags(const <TagLabel>[TagLabel(2, '运营', '#CCBBAA')]);
    repository.saveFailure = const JournalFailure(
      JournalFailureKind.dayChanged,
      '该日期已有日志',
    );
    repository.todayEntry = sampleEntry(
      id: 'winner',
      businessDate: backfillDate,
      body: '先成功的原文',
      references: <JournalTaskRef>[sampleTask('winner-ref')],
    );

    final JournalSubmitOutcome outcome = await controller.submit(
      backfillConfirmed: true,
    );
    expect(outcome.status, JournalSubmitStatus.conflict);
    expect(controller.isReadOnly, isTrue);
    expect(controller.draft.body, '先成功的原文');
    expect(controller.draft.references.single.taskId, 'winner-ref');
    expect(controller.initialTags, isEmpty);
    expect(controller.isDirty, isFalse);
    controller.dispose();
  });
}
