import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:pandora_actions/field/features/journal/domain/journal_draft.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_draft_store.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_entry.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_failure.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_task_ref.dart';
import 'package:pandora_actions/field/features/journal/state/journal_editor_controller.dart';

import 'support/journal_test_support.dart';
import '../daily_plans/support.dart';

import 'package:pandora_actions/field/features/daily_plans/daily_plan_models.dart';

void main() {
  JournalEditorController build(
    FakeJournalRepository repository, {
    DateTime? instant,
  }) {
    return JournalEditorController(
      repository: repository,
      clock: TestJournalClock(instant ?? journalTestInstant),
    );
  }

  test('新日志逐条带入当天覆盖的事项，已有日志不受影响', () async {
    final day = testBusinessTime.dateOfInstant(journalTestInstant);
    final start = testBusinessTime.toInstant(
      day.subtract(const Duration(days: 1)),
    );
    final end = testBusinessTime.toInstant(day.add(const Duration(hours: 12)));
    final plans = FakeDailyPlansRepository(
      plans: [
        DailyPlan(id: 1, content: '跨天事项', startInstant: start, endInstant: end),
        DailyPlan(id: 2, content: '当天事项', startInstant: end, endInstant: end),
      ],
    );
    final fresh = JournalEditorController(
      repository: FakeJournalRepository(),
      dailyPlansRepository: plans,
      clock: TestJournalClock(journalTestInstant),
      businessTime: testBusinessTime,
    );
    addTearDown(fresh.dispose);
    await fresh.load();
    expect(fresh.draft.body, '• 跨天事项\n• 当天事项');
    fresh.updateBody('用户编辑');
    await fresh.refresh();
    expect(fresh.draft.body, '用户编辑');
    final existing = JournalEditorController(
      repository: FakeJournalRepository(todayEntry: sampleEntry(body: '原文')),
      dailyPlansRepository: plans,
      clock: TestJournalClock(journalTestInstant),
      businessTime: testBusinessTime,
    );
    addTearDown(existing.dispose);
    await existing.load();
    expect(existing.draft.body, '原文');
  });

  group('进入当天日志与默认动作状态', () {
    test('当天已有日志：单一正文预填，未改动时保存禁用', () async {
      final FakeJournalRepository repository = FakeJournalRepository(
        todayEntry: sampleEntry(id: 'jrn-9', body: '已有正文\n第二段'),
      );
      final JournalEditorController controller = build(repository);
      await controller.load();

      expect(controller.phase, JournalEditorPhase.ready);
      expect(controller.hasExistingEntry, isTrue);
      expect(controller.draft.body, '已有正文\n第二段');
      expect(controller.isDirty, isFalse);
      expect(controller.canSubmit, isFalse);
      expect(controller.submitLabel, '保存修改');
      expect(repository.todayLoadCount, 1);
      controller.dispose();
    });

    test('没有改动时直接 submit 不调用写入', () async {
      final FakeJournalRepository repository = FakeJournalRepository();
      final JournalEditorController controller = build(repository);
      await controller.load();

      final JournalSubmitOutcome outcome = await controller.submit();

      expect(outcome.status, JournalSubmitStatus.ignored);
      expect(repository.saveCount, 0);
      controller.dispose();
    });

    test('正文改回已保存原样后 dirty 与保存能力回到 false', () async {
      final FakeJournalRepository repository = FakeJournalRepository(
        todayEntry: sampleEntry(body: '原文'),
      );
      final JournalEditorController controller = build(repository);
      await controller.load();

      controller.updateBody('改过的正文');
      expect(controller.isDirty, isTrue);
      expect(controller.canSubmit, isTrue);

      controller.updateBody('原文');
      expect(controller.isDirty, isFalse);
      expect(controller.canSubmit, isFalse);
      controller.dispose();
    });

    test('读取失败/无权限进入对应状态且保存停用', () async {
      final FakeJournalRepository failedRepo = FakeJournalRepository(
        todayFailure: const JournalFailure(
          JournalFailureKind.unexpected,
          '存储暂时不可用',
        ),
      );
      final JournalEditorController failed = build(failedRepo);
      await failed.load();
      expect(failed.phase, JournalEditorPhase.failed);
      expect(failed.canSubmit, isFalse);

      final FakeJournalRepository deniedRepo = FakeJournalRepository(
        todayFailure: const JournalFailure(
          JournalFailureKind.permissionDenied,
          '当前账号无权查看该日志',
        ),
      );
      final JournalEditorController denied = build(deniedRepo);
      await denied.load();
      expect(denied.phase, JournalEditorPhase.denied);
      expect(denied.canSubmit, isFalse);
      failed.dispose();
      denied.dispose();
    });
  });

  group('保存单一正文', () {
    test('新正文保存成功：更新 baseline，保存控件重新禁用', () async {
      final FakeJournalRepository repository = FakeJournalRepository();
      final JournalEditorController controller = build(repository);
      await controller.load();

      controller.updateBody('完成日志页\n并补齐测试');
      expect(controller.canSubmit, isTrue);
      final JournalSubmitOutcome outcome = await controller.submit();

      expect(outcome.status, JournalSubmitStatus.saved);
      expect(repository.saveCount, 1);
      expect(repository.todayEntry?.body, '完成日志页\n并补齐测试');
      expect(controller.isDirty, isFalse);
      expect(controller.canSubmit, isFalse);
      expect(controller.submitLabel, '保存修改');

      final JournalSubmitOutcome repeated = await controller.submit();
      expect(repeated.status, JournalSubmitStatus.ignored);
      expect(repository.saveCount, 1);
      controller.dispose();
    });

    test('当天已有日志再次保存更新同一条，不新建第二条', () async {
      final FakeJournalRepository repository = FakeJournalRepository(
        todayEntry: sampleEntry(id: 'jrn-7', body: '旧正文'),
      );
      final JournalEditorController controller = build(repository);
      await controller.load();

      controller.updateBody('新正文');
      await controller.submit();
      controller.updateBody('再改一次');
      await controller.submit();

      expect(repository.saveCount, 2);
      expect(repository.storedEntryCount, 1);
      expect(repository.todayEntry?.id, 'jrn-7');
      expect(repository.todayEntry?.body, '再改一次');
      controller.dispose();
    });

    test('空白正文仍是用户输入：不 trim、不擅自阻断保存', () async {
      final FakeJournalRepository repository = FakeJournalRepository();
      final JournalEditorController controller = build(repository);
      await controller.load();

      controller.updateBody('  正文首尾空格  \n\n');
      await controller.submit();

      expect(repository.savedDrafts.single.body, '  正文首尾空格  \n\n');
      expect(repository.todayEntry?.body, '  正文首尾空格  \n\n');
      controller.dispose();
    });

    test('服务端字段拒绝：正文错误就地反馈并保留 dirty 可重试', () async {
      final FakeJournalRepository repository = FakeJournalRepository(
        saveFailure: const JournalFailure(
          JournalFailureKind.validationFailed,
          '正文不符合要求。',
          fieldMessages: <JournalField, String>{JournalField.body: '请检查正文内容'},
        ),
      );
      final JournalEditorController controller = build(repository);
      await controller.load();
      controller.updateBody('我写的正文');

      final JournalSubmitOutcome outcome = await controller.submit();

      expect(outcome.status, JournalSubmitStatus.validationFailed);
      expect(controller.fieldErrors[JournalField.body], '请检查正文内容');
      expect(controller.draft.body, '我写的正文');
      expect(controller.isDirty, isTrue);
      expect(controller.canSubmit, isTrue);
      expect(repository.storedEntryCount, 0);
      controller.dispose();
    });

    test('保存失败保留 dirty；恢复后再次提交成功', () async {
      final FakeJournalRepository repository = FakeJournalRepository(
        saveFailure: journalBackendUnavailable,
      );
      final JournalEditorController controller = build(repository);
      await controller.load();
      controller.updateBody('待保存正文');

      final JournalSubmitOutcome failed = await controller.submit();
      expect(failed.status, JournalSubmitStatus.unavailable);
      expect(controller.isDirty, isTrue);
      expect(controller.canSubmit, isTrue);
      expect(controller.draft.body, '待保存正文');

      repository.saveFailure = null;
      final JournalSubmitOutcome retried = await controller.submit();
      expect(retried.isSaved, isTrue);
      expect(controller.canSubmit, isFalse);
      controller.dispose();
    });

    test('提交中重复触发只发一次写入，期间保存控件不可用', () async {
      final FakeJournalRepository repository = FakeJournalRepository(
        saveDelay: const Duration(milliseconds: 30),
      );
      final JournalEditorController controller = build(repository);
      await controller.load();
      controller.updateBody('提交中的正文');

      final Future<JournalSubmitOutcome> first = controller.submit();
      expect(controller.isSubmitting, isTrue);
      expect(controller.canSubmit, isFalse);
      final JournalSubmitOutcome second = await controller.submit();
      final JournalSubmitOutcome firstResult = await first;

      expect(second.status, JournalSubmitStatus.ignored);
      expect(firstResult.isSaved, isTrue);
      expect(repository.saveCount, 1);
      expect(controller.isSubmitting, isFalse);
      controller.dispose();
    });

    test('保存等待时继续改正文：旧响应只更新 baseline，不覆盖后输入', () async {
      final FakeJournalRepository repository = FakeJournalRepository(
        saveGate: Completer<void>(),
      );
      final JournalEditorController controller = build(repository);
      await controller.load();
      controller.updateBody('提交时的正文');

      final Future<JournalSubmitOutcome> pending = controller.submit();
      expect(repository.saveCount, 1);
      expect(controller.isSubmitting, isTrue);

      // 输入没有被禁用：等待响应期间继续编辑。
      controller.updateBody('保存期间继续输入的正文');
      expect(controller.canSubmit, isFalse);

      repository.saveGate!.complete();
      final JournalSubmitOutcome outcome = await pending;

      expect(outcome.status, JournalSubmitStatus.saved);
      expect(repository.todayEntry?.body, '提交时的正文');
      expect(controller.draft.body, '保存期间继续输入的正文');
      expect(controller.isDirty, isTrue);
      expect(controller.canSubmit, isTrue);
      expect(controller.statusMessage, contains('仍有未保存修改'));
      expect(controller.reportMessage, isNull);
      controller.dispose();
    });

    test('保存等待时继续改引用：旧响应不覆盖当前引用集合', () async {
      final FakeJournalRepository repository = FakeJournalRepository(
        saveGate: Completer<void>(),
      );
      final JournalEditorController controller = build(repository);
      await controller.load();
      controller.updateBody('提交正文');
      controller.setReferences(<JournalTaskRef>[sampleTask('t1')]);

      final Future<JournalSubmitOutcome> pending = controller.submit();
      controller.setReferences(<JournalTaskRef>[
        sampleTask('t1'),
        sampleTask('t2'),
      ]);

      repository.saveGate!.complete();
      await pending;

      expect(
        repository.todayEntry?.references.map((r) => r.taskId).toList(),
        <String>['t1'],
      );
      expect(
        controller.draft.references.map((r) => r.taskId).toList(),
        <String>['t1', 't2'],
      );
      expect(controller.isDirty, isTrue);
      expect(controller.canSubmit, isTrue);
      controller.dispose();
    });

    test('AI 报告失败但 saved=true 且保存期间有后输入：保留后输入与报告失败', () async {
      final FakeJournalRepository repository = FakeJournalRepository(
        saveGate: Completer<void>(),
        reportStateAfterSave: JournalReportState.failed,
        reportMessageAfterSave: '模型输出不合格',
      );
      final JournalEditorController controller = build(repository);
      await controller.load();
      controller.updateBody('提交的原文');

      final Future<JournalSubmitOutcome> pending = controller.submit();
      controller.updateBody('响应前又改了');
      repository.saveGate!.complete();
      final JournalSubmitOutcome outcome = await pending;

      expect(outcome.status, JournalSubmitStatus.reportFailed);
      expect(outcome.reportFailed, isTrue);
      expect(repository.todayEntry?.body, '提交的原文');
      expect(controller.reportMessage, contains('模型输出不合格'));
      expect(controller.draft.body, '响应前又改了');
      expect(controller.isDirty, isTrue);
      expect(controller.canSubmit, isTrue);
      expect(controller.statusMessage, contains('仍有未保存修改'));
      controller.dispose();
    });

    test('报告失败但 saved=true：原文已保存，不当成 dirty', () async {
      final FakeJournalRepository repository = FakeJournalRepository(
        reportStateAfterSave: JournalReportState.failed,
        reportMessageAfterSave: '模型输出不合格',
      );
      final JournalEditorController controller = build(repository);
      await controller.load();
      controller.updateBody('完成日志页');

      final JournalSubmitOutcome outcome = await controller.submit();

      expect(outcome.status, JournalSubmitStatus.reportFailed);
      expect(outcome.isSaved, isTrue);
      expect(outcome.reportFailed, isTrue);
      expect(controller.reportMessage, contains('模型输出不合格'));
      expect(controller.isDirty, isFalse);
      expect(controller.canSubmit, isFalse);
      expect(repository.storedEntryCount, 1);
      controller.dispose();
    });

    test('报告生成中但 saved=true：原文已保存、正文保留，不当成失败或 dirty', () async {
      final FakeJournalRepository repository = FakeJournalRepository(
        reportStateAfterSave: JournalReportState.generating,
      );
      final JournalEditorController controller = build(repository);
      await controller.load();
      controller.updateBody('完成日志页');

      final JournalSubmitOutcome outcome = await controller.submit();

      expect(outcome.status, JournalSubmitStatus.reportGenerating);
      expect(outcome.isSaved, isTrue);
      expect(outcome.reportGenerating, isTrue);
      expect(outcome.reportFailed, isFalse);
      expect(controller.reportGenerating, isTrue);
      expect(controller.reportMessage, contains('AI 报告正在生成'));
      expect(controller.reportMessage, isNot(contains('失败')));
      expect(controller.isDirty, isFalse);
      expect(controller.canSubmit, isFalse);
      expect(controller.draft.body, '完成日志页');
      expect(repository.storedEntryCount, 1);
      controller.dispose();
    });

    test('报告生成中且保存期间有后输入：保留后输入，不覆盖正文', () async {
      final FakeJournalRepository repository = FakeJournalRepository(
        saveGate: Completer<void>(),
        reportStateAfterSave: JournalReportState.generating,
      );
      final JournalEditorController controller = build(repository);
      await controller.load();
      controller.updateBody('提交的原文');

      final Future<JournalSubmitOutcome> pending = controller.submit();
      controller.updateBody('响应前又改了');
      repository.saveGate!.complete();
      final JournalSubmitOutcome outcome = await pending;

      expect(outcome.status, JournalSubmitStatus.reportGenerating);
      expect(outcome.isSaved, isTrue);
      expect(repository.todayEntry?.body, '提交的原文');
      expect(controller.draft.body, '响应前又改了');
      expect(controller.isDirty, isTrue);
      expect(controller.canSubmit, isTrue);
      expect(controller.reportMessage, contains('AI 报告正在生成'));
      expect(controller.statusMessage, contains('仍有未保存修改'));
      controller.dispose();
    });
  });

  group('引用任务与改写兼容', () {
    test('引用任务变化本身即可保存；去重并保持顺序', () async {
      final FakeJournalRepository repository = FakeJournalRepository();
      final JournalEditorController controller = build(repository);
      await controller.load();

      controller.setReferences(<JournalTaskRef>[
        sampleTask('t1'),
        sampleTask('t2'),
        sampleTask('t1'),
      ]);
      expect(controller.draft.references.length, 2);
      expect(controller.isDirty, isTrue);
      expect(controller.canSubmit, isTrue);

      await controller.submit();
      expect(repository.todayEntry?.references.length, 2);
      expect(controller.canSubmit, isFalse);
      controller.dispose();
    });

    test('移除引用只改草稿集合，不删除任务本身', () async {
      final FakeJournalRepository repository = FakeJournalRepository(
        todayEntry: sampleEntry(
          body: '正文',
          references: <JournalTaskRef>[sampleTask('t1'), sampleTask('t2')],
        ),
      );
      final JournalEditorController controller = build(repository);
      await controller.load();

      controller.removeReference('t1');

      expect(controller.draft.references.single.taskId, 't2');
      expect(controller.isDirty, isTrue);
      expect(repository.saveCount, 0);
      controller.dispose();
    });

    test('保留 beginRewrite 兼容：清空正文、保留引用，不自动保存', () async {
      final FakeJournalRepository repository = FakeJournalRepository(
        todayEntry: sampleEntry(
          body: '旧正文',
          references: <JournalTaskRef>[sampleTask('t1')],
        ),
      );
      final JournalEditorController controller = build(repository);
      await controller.load();

      controller.beginRewrite();

      expect(controller.draft.body, isEmpty);
      expect(controller.draft.references.single.taskId, 't1');
      expect(controller.isDirty, isTrue);
      expect(controller.canSubmit, isTrue);
      expect(repository.saveCount, 0);
      controller.dispose();
    });
  });

  group('取消变更恢复基线', () {
    test('取消变更同时恢复正文与引用到最近读取的基线', () async {
      final InMemoryJournalDraftStore store = InMemoryJournalDraftStore();
      final FakeJournalRepository repository = FakeJournalRepository(
        todayEntry: sampleEntry(
          body: '已保存正文',
          references: <JournalTaskRef>[sampleTask('t1'), sampleTask('t2')],
        ),
      );
      final JournalEditorController controller = JournalEditorController(
        repository: repository,
        clock: TestJournalClock(journalTestInstant),
        draftStore: store,
        draftScopeKey: 'user-1',
      );
      await controller.load();

      controller.updateBody('未保存正文');
      controller.setReferences(<JournalTaskRef>[
        sampleTask('t1'),
        sampleTask('t3'),
      ]);
      expect(controller.isDirty, isTrue);
      expect(controller.canCancelChanges, isTrue);
      expect(
        store.read('user-1', journalTestBusinessDate),
        isNotNull,
        reason: '修改后本机保存点里应有未保存草稿',
      );

      expect(controller.cancelChanges(), isTrue);

      expect(controller.draft.body, '已保存正文');
      expect(
        controller.draft.references.map((r) => r.taskId).toList(),
        <String>['t1', 't2'],
      );
      expect(controller.isDirty, isFalse);
      expect(controller.canSubmit, isFalse);
      expect(controller.canCancelChanges, isFalse);
      expect(store.read('user-1', journalTestBusinessDate), isNull);
      expect(repository.saveCount, 0, reason: '取消变更不得写入服务端');
      controller.dispose();
    });

    test('无改动时取消变更禁用，草稿保持不变', () async {
      final FakeJournalRepository repository = FakeJournalRepository(
        todayEntry: sampleEntry(body: '已保存正文'),
      );
      final JournalEditorController controller = build(repository);
      await controller.load();

      expect(controller.canCancelChanges, isFalse);
      expect(controller.cancelChanges(), isFalse);
      expect(controller.draft.body, '已保存正文');
      expect(controller.statusMessage, isNull);
      controller.dispose();
    });

    test('保存中取消变更禁用，不打断保存，完成后基线前移', () async {
      final FakeJournalRepository repository = FakeJournalRepository(
        saveGate: Completer<void>(),
      );
      final JournalEditorController controller = build(repository);
      await controller.load();
      controller.updateBody('提交中的正文');

      final Future<JournalSubmitOutcome> pending = controller.submit();
      expect(controller.isSubmitting, isTrue);
      expect(controller.canCancelChanges, isFalse);
      expect(controller.cancelChanges(), isFalse);
      expect(controller.draft.body, '提交中的正文');

      repository.saveGate!.complete();
      final JournalSubmitOutcome outcome = await pending;

      expect(outcome.isSaved, isTrue);
      expect(repository.saveCount, 1);
      expect(controller.draft.body, '提交中的正文');
      expect(controller.isDirty, isFalse);
      expect(controller.canCancelChanges, isFalse);
      controller.dispose();
    });

    test('保存等待期间继续编辑：取消变更回到已保存的新基线', () async {
      final FakeJournalRepository repository = FakeJournalRepository(
        saveGate: Completer<void>(),
      );
      final JournalEditorController controller = build(repository);
      await controller.load();
      controller.updateBody('提交中的正文');

      final Future<JournalSubmitOutcome> pending = controller.submit();
      controller.updateBody('保存期间的后输入');
      repository.saveGate!.complete();
      await pending;

      expect(controller.isDirty, isTrue);
      expect(controller.cancelChanges(), isTrue);
      expect(controller.draft.body, '提交中的正文');
      expect(controller.isDirty, isFalse);
      expect(repository.saveCount, 1);
      controller.dispose();
    });

    test('保存成功后以最近保存内容为基线，而不是最初读取内容', () async {
      final FakeJournalRepository repository = FakeJournalRepository(
        todayEntry: sampleEntry(body: '最初正文'),
      );
      final JournalEditorController controller = build(repository);
      await controller.load();

      controller.updateBody('第一次保存');
      await controller.submit();
      controller.updateBody('第二次草稿');
      expect(controller.cancelChanges(), isTrue);

      expect(controller.draft.body, '第一次保存');
      expect(controller.isDirty, isFalse);
      expect(repository.saveCount, 1);
      controller.dispose();
    });

    test('同日刷新后取消变更：回到最近一次读取的基线', () async {
      final FakeJournalRepository repository = FakeJournalRepository(
        todayEntry: sampleEntry(body: '刷新前正文'),
      );
      final JournalEditorController controller = build(repository);
      await controller.load();
      controller.updateBody('未保存草稿');

      repository.todayEntry = sampleEntry(body: '刷新后正文');
      await controller.refresh();
      expect(controller.draft.body, '未保存草稿');
      expect(controller.isDirty, isTrue);

      expect(controller.cancelChanges(), isTrue);
      expect(controller.draft.body, '刷新后正文');
      expect(controller.isDirty, isFalse);
      expect(repository.saveCount, 0);
      controller.dispose();
    });

    test('保存失败后取消变更：撤销失败草稿并清除本机草稿', () async {
      final InMemoryJournalDraftStore store = InMemoryJournalDraftStore();
      final FakeJournalRepository repository = FakeJournalRepository(
        todayEntry: sampleEntry(
          body: '已保存正文',
          references: <JournalTaskRef>[sampleTask('t1'), sampleTask('t2')],
        ),
        saveFailure: journalBackendUnavailable,
      );
      final JournalEditorController controller = JournalEditorController(
        repository: repository,
        clock: TestJournalClock(journalTestInstant),
        draftStore: store,
        draftScopeKey: 'user-1',
      );
      await controller.load();
      controller.updateBody('保存失败的草稿');
      controller.removeReference('t1');

      final JournalSubmitOutcome failed = await controller.submit();
      expect(failed.status, JournalSubmitStatus.unavailable);
      expect(controller.isDirty, isTrue);
      expect(store.read('user-1', journalTestBusinessDate), isNotNull);

      expect(controller.cancelChanges(), isTrue);

      expect(controller.draft.body, '已保存正文');
      expect(
        controller.draft.references.map((r) => r.taskId).toList(),
        <String>['t1', 't2'],
      );
      expect(controller.isDirty, isFalse);
      expect(controller.statusMessage, isNull);
      expect(store.read('user-1', journalTestBusinessDate), isNull);
      controller.dispose();
    });
  });

  group('东八区跨日', () {
    test('跨日后保存控件禁用；直接 submit 被拒绝且不写入', () async {
      final FakeJournalRepository repository = FakeJournalRepository();
      final TestJournalClock clock = TestJournalClock(journalTestInstant);
      final JournalEditorController controller = JournalEditorController(
        repository: repository,
        clock: clock,
      );
      await controller.load();
      controller.updateBody('昨天写的正文');

      clock.instant = journalTestInstant.add(const Duration(hours: 16));

      expect(controller.hasDayRolledOver, isTrue);
      expect(controller.canSubmit, isFalse);
      final JournalSubmitOutcome outcome = await controller.submit();
      expect(outcome.status, JournalSubmitStatus.dayRolledOver);
      expect(repository.saveCount, 0);
      expect(controller.draft.body, '昨天写的正文');
      controller.dispose();
    });

    test('同一业务日内的时刻变化不触发拒绝', () async {
      final FakeJournalRepository repository = FakeJournalRepository();
      final TestJournalClock clock = TestJournalClock(journalTestInstant);
      final JournalEditorController controller = JournalEditorController(
        repository: repository,
        clock: clock,
      );
      await controller.load();
      controller.updateBody('A');

      clock.instant = journalTestInstant.add(const Duration(hours: 11));
      final JournalSubmitOutcome outcome = await controller.submit();
      expect(outcome.isSaved, isTrue);
      expect(repository.saveCount, 1);
      controller.dispose();
    });

    test('服务端按业务日期拒绝同样落到跨日态', () async {
      final FakeJournalRepository repository = FakeJournalRepository(
        saveFailure: const JournalFailure(
          JournalFailureKind.dayChanged,
          '写入时的业务日期已变更，拒绝改写',
        ),
      );
      final JournalEditorController controller = build(repository);
      await controller.load();
      controller.updateBody('正文');

      final JournalSubmitOutcome outcome = await controller.submit();
      expect(outcome.status, JournalSubmitStatus.dayRolledOver);
      expect(controller.phase, JournalEditorPhase.dayRolledOver);
      expect(controller.canSubmit, isFalse);
      controller.dispose();
    });

    test('跨日后载入今天：重新读取并按新业务日清空旧草稿', () async {
      final FakeJournalRepository repository = FakeJournalRepository();
      final TestJournalClock clock = TestJournalClock(journalTestInstant);
      final JournalEditorController controller = JournalEditorController(
        repository: repository,
        clock: clock,
      );
      await controller.load();
      controller.updateBody('昨天写的正文');
      clock.instant = journalTestInstant.add(const Duration(hours: 16));
      await controller.submit();
      expect(controller.phase, JournalEditorPhase.dayRolledOver);

      repository.todayEntry = sampleEntry(
        id: 'jrn-today',
        businessDate: journalNextBusinessDate,
        body: '今天的正文',
      );
      await controller.startNewBusinessDay();

      expect(controller.phase, JournalEditorPhase.ready);
      expect(controller.openBusinessDate, journalNextBusinessDate);
      expect(controller.draft.body, '今天的正文');
      expect(controller.canSubmit, isFalse);
      controller.dispose();
    });

    test('跨日取消变更恢复当前编辑业务日基线，不误清另一业务日草稿', () async {
      final InMemoryJournalDraftStore store = InMemoryJournalDraftStore();
      final TestJournalClock clock = TestJournalClock(journalTestInstant);
      final FakeJournalRepository repository = FakeJournalRepository(
        todayEntry: sampleEntry(body: '昨天已保存的正文'),
      );
      final JournalEditorController controller = JournalEditorController(
        repository: repository,
        clock: clock,
        draftStore: store,
        draftScopeKey: 'user-1',
      );
      await controller.load();
      controller.updateBody('昨天未保存的补充');
      // 模拟另一个页面/时间点留在今天的草稿：撤销昨天内容时不得清掉它。
      store.write(
        'user-1',
        journalNextBusinessDate,
        const JournalDraft(body: '今天的草稿'),
      );

      clock.instant = journalTestInstant.add(const Duration(hours: 16));
      expect(controller.hasDayRolledOver, isFalse);
      expect(controller.canSubmit, isFalse);
      expect(controller.canCancelChanges, isTrue);

      expect(controller.cancelChanges(), isTrue);

      expect(controller.draft.body, '昨天已保存的正文');
      expect(controller.openBusinessDate, journalTestBusinessDate);
      expect(controller.isDirty, isFalse);
      expect(store.read('user-1', journalTestBusinessDate), isNull);
      expect(
        store.read('user-1', journalNextBusinessDate)?.body,
        '今天的草稿',
        reason: '取消变更只清当前编辑业务日，不误清另一业务日草稿',
      );
      expect(repository.saveCount, 0);
      controller.dispose();
    });

    test('跨日后刷新读到今天内容，取消变更仍恢复上一业务日基线', () async {
      final TestJournalClock clock = TestJournalClock(journalTestInstant);
      final FakeJournalRepository repository = FakeJournalRepository(
        todayEntry: sampleEntry(body: '昨天已保存的正文'),
      );
      final JournalEditorController controller = JournalEditorController(
        repository: repository,
        clock: clock,
      );
      await controller.load();
      controller.updateBody('昨天未保存的补充');

      clock.instant = journalTestInstant.add(const Duration(hours: 16));
      repository.todayEntry = sampleEntry(
        id: 'jrn-today',
        businessDate: journalNextBusinessDate,
        body: '今天已保存的正文',
      );
      await controller.refresh();

      // 刷新保留未保存草稿，也保留上一业务日的锚点与基线。
      expect(controller.draft.body, '昨天未保存的补充');
      expect(controller.openBusinessDate, journalTestBusinessDate);
      expect(controller.cancelChanges(), isTrue);
      expect(controller.draft.body, '昨天已保存的正文');
      expect(controller.isDirty, isFalse);
      controller.dispose();
    });

    test('跨日刷新：昨日 dirty 与今日本机草稿并存时不切日覆盖', () async {
      final InMemoryJournalDraftStore store = InMemoryJournalDraftStore();
      final TestJournalClock clock = TestJournalClock(journalTestInstant);
      final FakeJournalRepository repository = FakeJournalRepository(
        todayEntry: sampleEntry(
          id: 'jrn-yesterday',
          body: '昨天已保存的正文',
          references: <JournalTaskRef>[sampleTask('t1')],
        ),
      );
      final JournalEditorController controller = JournalEditorController(
        repository: repository,
        clock: clock,
        draftStore: store,
        draftScopeKey: 'user-1',
      );
      await controller.load();
      controller.updateBody('昨天未保存的草稿');
      controller.setReferences(<JournalTaskRef>[
        sampleTask('t1'),
        sampleTask('t2'),
      ]);
      // 今天另有一份本机草稿：跨日刷新既不能采纳它，也不能清掉它。
      store.write(
        'user-1',
        journalNextBusinessDate,
        const JournalDraft(body: '今天的本机草稿'),
      );

      clock.instant = journalTestInstant.add(const Duration(hours: 16));
      repository.todayEntry = sampleEntry(
        id: 'jrn-today',
        businessDate: journalNextBusinessDate,
        body: '今天服务端正文',
      );
      await controller.refresh();

      expect(controller.draft.body, '昨天未保存的草稿');
      expect(
        controller.draft.references.map((r) => r.taskId).toList(),
        <String>['t1', 't2'],
      );
      expect(controller.openBusinessDate, journalTestBusinessDate);
      expect(controller.existingEntry?.businessDate, journalTestBusinessDate);
      expect(store.read('user-1', journalNextBusinessDate)?.body, '今天的本机草稿');

      // 取消昨日改动只清昨日草稿，恢复昨日基线，今日本机草稿保持。
      expect(controller.cancelChanges(), isTrue);
      expect(controller.draft.body, '昨天已保存的正文');
      expect(
        controller.draft.references.map((r) => r.taskId).toList(),
        <String>['t1'],
      );
      expect(controller.isDirty, isFalse);
      expect(store.read('user-1', journalTestBusinessDate), isNull);
      expect(store.read('user-1', journalNextBusinessDate)?.body, '今天的本机草稿');
      controller.dispose();
    });

    test('显式载入今天才读取今天的本机草稿', () async {
      final InMemoryJournalDraftStore store = InMemoryJournalDraftStore();
      final TestJournalClock clock = TestJournalClock(journalTestInstant);
      final FakeJournalRepository repository = FakeJournalRepository(
        todayEntry: sampleEntry(body: '昨天已保存的正文'),
      );
      final JournalEditorController controller = JournalEditorController(
        repository: repository,
        clock: clock,
        draftStore: store,
        draftScopeKey: 'user-1',
      );
      await controller.load();
      controller.updateBody('昨天未保存的草稿');
      store.write(
        'user-1',
        journalNextBusinessDate,
        const JournalDraft(body: '今天的本机草稿'),
      );

      clock.instant = journalTestInstant.add(const Duration(hours: 16));
      repository.todayEntry = sampleEntry(
        id: 'jrn-today',
        businessDate: journalNextBusinessDate,
        body: '今天服务端正文',
      );
      await controller.refresh();
      expect(controller.openBusinessDate, journalTestBusinessDate);
      expect(controller.draft.body, '昨天未保存的草稿');

      await controller.startNewBusinessDay();

      expect(controller.phase, JournalEditorPhase.ready);
      expect(controller.openBusinessDate, journalNextBusinessDate);
      expect(controller.draft.body, '今天的本机草稿');
      expect(controller.existingEntry?.businessDate, journalNextBusinessDate);
      expect(controller.isDirty, isTrue);
      expect(store.read('user-1', journalNextBusinessDate)?.body, '今天的本机草稿');
      controller.dispose();
    });
  });

  group('刷新、可见性与草稿保护', () {
    test('有未保存正稿时刷新不覆盖输入，也不隐式保存', () async {
      final FakeJournalRepository repository = FakeJournalRepository(
        todayEntry: sampleEntry(body: '服务端正文'),
      );
      final JournalEditorController controller = build(repository);
      await controller.load();
      controller.updateBody('我正在写的正文');

      await controller.refresh();

      expect(controller.draft.body, '我正在写的正文');
      expect(controller.isDirty, isTrue);
      expect(repository.saveCount, 0);
      controller.dispose();
    });

    test('刷新失败保留已展示内容并给出可重试提示', () async {
      final FakeJournalRepository repository = FakeJournalRepository(
        todayEntry: sampleEntry(body: '已有内容'),
      );
      final JournalEditorController controller = build(repository);
      await controller.load();

      repository.todayFailure = const JournalFailure(
        JournalFailureKind.unexpected,
        '网络中断',
      );
      await controller.refresh();

      expect(controller.phase, JournalEditorPhase.ready);
      expect(controller.draft.body, '已有内容');
      expect(controller.statusMessage, contains('刷新失败'));
      expect(controller.canSubmit, isFalse);
      controller.dispose();
    });

    test('离开可见范围作废在途读取，迟到响应不回写', () async {
      final FakeJournalRepository repository = FakeJournalRepository(
        todayEntry: sampleEntry(body: '服务端正文'),
        loadDelay: const Duration(milliseconds: 30),
      );
      final JournalEditorController controller = build(repository);
      final Future<void> pending = controller.load();
      controller.cancelPending('hidden');
      expect(controller.phase, JournalEditorPhase.failed);

      await pending;
      expect(controller.draft.body, isEmpty);
      expect(controller.failureMessage, contains('页面已切走'));
      controller.dispose();
    });

    test('销毁后迟到的保存结果不回写页面', () async {
      final FakeJournalRepository repository = FakeJournalRepository(
        saveDelay: const Duration(milliseconds: 20),
      );
      final JournalEditorController controller = build(repository);
      await controller.load();
      controller.updateBody('A');

      final Future<JournalSubmitOutcome> pending = controller.submit();
      controller.dispose();
      final JournalSubmitOutcome outcome = await pending;

      expect(outcome.status, JournalSubmitStatus.ignored);
      expect(repository.storedEntryCount, 1);
    });
  });

  group('本机草稿保存点', () {
    test('页面重建后恢复未保存草稿，保存成功后清除', () async {
      final InMemoryJournalDraftStore store = InMemoryJournalDraftStore();
      final FakeJournalRepository repository = FakeJournalRepository(
        todayEntry: sampleEntry(id: 'jrn-1', body: '服务端正文'),
      );
      JournalEditorController buildController() => JournalEditorController(
        repository: repository,
        clock: TestJournalClock(journalTestInstant),
        draftStore: store,
        draftScopeKey: 'user-1',
      );

      final JournalEditorController first = buildController();
      await first.load();
      first.updateBody('未保存的正文');
      expect(store.entryCount, 1);
      first.dispose();

      final JournalEditorController second = buildController();
      await second.load();
      expect(second.draft.body, '未保存的正文');
      expect(second.isDirty, isTrue);
      expect(second.statusMessage, contains('已恢复上次未保存的内容'));
      expect(second.statusMessage, isNot(contains('本机')));

      await second.submit();
      expect(store.entryCount, 0);
      expect(second.canSubmit, isFalse);
      second.dispose();
    });

    test('草稿按账号隔离，昨天草稿不会带进今天', () async {
      final InMemoryJournalDraftStore store = InMemoryJournalDraftStore();
      final FakeJournalRepository repository = FakeJournalRepository(
        todayEntry: sampleEntry(body: '服务端正文'),
      );

      final JournalEditorController owner = JournalEditorController(
        repository: repository,
        clock: TestJournalClock(journalTestInstant),
        draftStore: store,
        draftScopeKey: 'user-1',
      );
      await owner.load();
      owner.updateBody('user-1 的草稿');
      owner.dispose();

      final JournalEditorController other = JournalEditorController(
        repository: repository,
        clock: TestJournalClock(journalTestInstant),
        draftStore: store,
        draftScopeKey: 'user-2',
      );
      await other.load();
      expect(other.draft.body, '服务端正文');
      expect(other.isDirty, isFalse);
      other.dispose();

      repository.todayEntry = null;
      final JournalEditorController today = JournalEditorController(
        repository: repository,
        clock: TestJournalClock(
          journalTestInstant.add(const Duration(hours: 16)),
        ),
        draftStore: store,
        draftScopeKey: 'user-1',
      );
      await today.load();
      expect(today.draft.body, isEmpty);
      today.dispose();
    });
  });

  test('saveButtonOnlyForLegalDirtyTodayOrConfirmedBackfill', () async {
    final FakeJournalRepository todayRepo = FakeJournalRepository(
      todayEntry: sampleEntry(id: 'today', body: '原正文'),
    );
    final JournalEditorController today = build(todayRepo);
    await today.load();
    expect(today.canSubmit, isFalse);
    today.updateBody('改过的正文');
    expect(today.canSubmit, isTrue);
    today.updateBody('原正文');
    expect(today.canSubmit, isFalse);
    today.updateBody('保存后的正文');
    expect((await today.submit()).status, JournalSubmitStatus.saved);
    expect(today.canSubmit, isFalse);
    today.dispose();

    final DateTime backfillDate = journalTestBusinessDate.subtract(
      const Duration(days: 1),
    );
    final FakeJournalRepository backfillRepo = FakeJournalRepository();
    final JournalEditorController backfill = JournalEditorController(
      repository: backfillRepo,
      clock: TestJournalClock(journalTestInstant),
      targetDate: backfillDate,
    );
    await backfill.load();
    expect(backfill.isBackfill, isTrue);
    expect(backfill.canSubmit, isFalse);
    backfill.updateBody('补写正文');
    expect(backfill.canSubmit, isTrue);
    final JournalSubmitOutcome unconfirmed = await backfill.submit();
    expect(unconfirmed.status, JournalSubmitStatus.confirmationRequired);
    expect(backfillRepo.saveCount, 0);
    final JournalSubmitOutcome confirmed = await backfill.submit(
      backfillConfirmed: true,
    );
    expect(confirmed.status, JournalSubmitStatus.saved);
    expect(backfill.canSubmit, isFalse);
    expect(backfill.isReadOnly, isFalse);
    backfill.dispose();

    final FakeJournalRepository historyRepo = FakeJournalRepository(
      entries: <JournalEntry>[
        sampleEntry(id: 'history', businessDate: backfillDate, body: '历史已有'),
      ],
    );
    final JournalEditorController history = JournalEditorController(
      repository: historyRepo,
      clock: TestJournalClock(journalTestInstant),
      targetDate: backfillDate,
    );
    await history.load();
    expect(history.isReadOnly, isTrue);
    expect(history.canSubmit, isFalse);
    history.dispose();
  });
}
