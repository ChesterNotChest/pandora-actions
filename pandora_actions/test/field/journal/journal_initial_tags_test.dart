import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/annotations/annotation_repository.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_draft.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_failure.dart';
import 'package:pandora_actions/field/features/journal/state/journal_editor_controller.dart';
import 'package:pandora_actions/field/pages/field_journal_page.dart';

import 'support/journal_test_support.dart';

Future<void> pumpTodayEditor(
  WidgetTester tester,
  FakeJournalRepository repository, {
  FakeAnnotationRepository? annotations,
}) async {
  await tester.pumpWidget(
    journalTestHost(
      FieldJournalPage(
        repository: repository,
        clock: TestJournalClock(journalTestInstant),
        businessDate: journalTestBusinessDate,
        annotationRepository: annotations,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> chooseTags(WidgetTester tester) async {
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

void main() {
  testWidgets('createFormSendsSelectedExistingTagsWithJournal', (tester) async {
    final FakeJournalRepository repository = FakeJournalRepository();
    await pumpTodayEditor(
      tester,
      repository,
      annotations: FakeAnnotationRepository(),
    );
    await chooseTags(tester);
    await tester.enterText(
      find.byKey(const Key('journal-body-field')),
      '今天带初始标签',
    );
    await tester.pump();
    await tester.ensureVisible(find.byKey(const Key('journal-save-button')));
    await tester.tap(find.byKey(const Key('journal-save-button')));
    await tester.pumpAndSettle();

    expect(repository.saveCount, 1);
    expect(repository.savedInitialTagIds.single, <int>[1, 2]);
    expect(repository.savedDrafts.single.body, '今天带初始标签');
    // 初始标签只随创建请求提交，不另开普通标记接口。
    expect(find.text('今天带初始标签'), findsOneWidget);
  });

  test('invalidInitialTagsShowFieldErrorAndNoFalseSuccess', () async {
    final FakeJournalRepository repository = FakeJournalRepository()
      ..saveFailure = const JournalFailure(
        JournalFailureKind.validationFailed,
        '初始标签无效',
        fieldMessages: <JournalField, String>{
          JournalField.initialTags: '标签不存在或已停用',
        },
      );
    final JournalEditorController controller = JournalEditorController(
      repository: repository,
      clock: TestJournalClock(journalTestInstant),
      targetDate: journalTestBusinessDate,
    );
    await controller.load();
    controller.updateBody('正文保留');
    controller.setInitialTags(const <TagLabel>[
      TagLabel(99, '无效标签', '#AABBCC'),
    ]);
    final JournalSubmitOutcome outcome = await controller.submit();
    expect(outcome.status, JournalSubmitStatus.validationFailed);
    expect(controller.fieldErrors[JournalField.initialTags], '标签不存在或已停用');
    expect(controller.draft.body, '正文保留');
    expect(controller.isReadOnly, isFalse);
    expect(repository.saveCount, 1);
    controller.dispose();
  });

  test('editingExistingTodayWithoutInitialTagsPreservesTags', () async {
    final FakeJournalRepository repository = FakeJournalRepository(
      todayEntry: sampleEntry(
        id: 'today-existing',
        businessDate: journalTestBusinessDate,
        body: '原文',
        isOwn: true,
      ),
    );
    final JournalEditorController controller = JournalEditorController(
      repository: repository,
      clock: TestJournalClock(journalTestInstant),
    );
    await controller.load();
    expect(controller.hasExistingEntry, isTrue);
    expect(controller.canChooseInitialTags, isFalse);
    controller.updateBody('更新正文');
    final JournalSubmitOutcome outcome = await controller.submit();
    expect(outcome.isSaved, isTrue);
    expect(repository.savedInitialTagIds.last, isNull);
    expect(repository.savedDrafts.last.body, '更新正文');
    controller.dispose();
  });

  test('existingJournalWithInitialTagsShowsConflict', () async {
    final DateTime date = journalTestBusinessDate.subtract(
      const Duration(days: 1),
    );
    final FakeJournalRepository repository = FakeJournalRepository();
    final JournalEditorController controller = JournalEditorController(
      repository: repository,
      clock: TestJournalClock(journalTestInstant),
      targetDate: date,
    );
    await controller.load();
    controller.updateBody('并发补写正文');
    controller.setInitialTags(const <TagLabel>[TagLabel(1, '研发', '#AABBCC')]);
    repository.saveFailure = const JournalFailure(
      JournalFailureKind.dayChanged,
      '该日期已有日志',
    );
    repository.todayEntry = sampleEntry(
      id: 'winner',
      businessDate: date,
      body: '先成功的原文',
    );
    final JournalSubmitOutcome outcome = await controller.submit(
      backfillConfirmed: true,
    );
    expect(outcome.status, JournalSubmitStatus.conflict);
    expect(controller.isReadOnly, isTrue);
    expect(controller.draft.body, '先成功的原文');
    expect(controller.initialTags, isEmpty);
    expect(controller.statusMessage, contains('先保存'));
    controller.dispose();
  });
}
