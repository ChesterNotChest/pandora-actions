import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:pandora_actions/field/features/journal/domain/journal_draft.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_draft_store.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_entry.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_failure.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_task_ref.dart';
import 'package:pandora_actions/field/features/journal/state/journal_editor_controller.dart';

import 'support/journal_test_support.dart';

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
}
