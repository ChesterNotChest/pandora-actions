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

  group('进入当天日志（每人每天一条）', () {
    test('当天已有日志时进入该条，草稿预填、按钮为保存修改', () async {
      final FakeJournalRepository repository = FakeJournalRepository(
        todayEntry: sampleEntry(id: 'jrn-9', worked: '已有原文', plan: '已有计划'),
      );
      final JournalEditorController controller = build(repository);
      await controller.load();

      expect(controller.phase, JournalEditorPhase.ready);
      expect(controller.hasExistingEntry, isTrue);
      expect(controller.existingEntry?.id, 'jrn-9');
      expect(controller.draft.workedText, '已有原文');
      expect(controller.draft.planText, '已有计划');
      expect(controller.submitLabel, '保存修改');
      expect(controller.isDirty, isFalse);
      expect(repository.todayLoadCount, 1);
    });

    test('当天没有日志时是新建：空草稿、按钮为保存日志、不伪造内容', () async {
      final FakeJournalRepository repository = FakeJournalRepository();
      final JournalEditorController controller = build(repository);
      await controller.load();

      expect(controller.phase, JournalEditorPhase.ready);
      expect(controller.hasExistingEntry, isFalse);
      expect(controller.draft.isEmpty, isTrue);
      expect(controller.submitLabel, '保存日志');
      expect(controller.isDirty, isFalse);
    });

    test('读取失败时进入失败态并给出文字，重试后成功', () async {
      final FakeJournalRepository repository = FakeJournalRepository(
        todayFailure: const JournalFailure(
          JournalFailureKind.unexpected,
          '存储暂时不可用',
        ),
      );
      final JournalEditorController controller = build(repository);
      await controller.load();

      expect(controller.phase, JournalEditorPhase.failed);
      expect(controller.failureMessage, '存储暂时不可用');
      expect(controller.canSubmit, isFalse);

      repository.todayFailure = null;
      await controller.load();
      expect(controller.phase, JournalEditorPhase.ready);
      expect(controller.failureMessage, isNull);
    });

    test('无查看权限时进入权限态而不是普通失败', () async {
      final FakeJournalRepository repository = FakeJournalRepository(
        todayFailure: const JournalFailure(
          JournalFailureKind.permissionDenied,
          '当前账号无权查看该日志',
        ),
      );
      final JournalEditorController controller = build(repository);
      await controller.load();
      expect(controller.phase, JournalEditorPhase.denied);
    });

    test('已加载时不重复读取（同一查询复用）', () async {
      final FakeJournalRepository repository = FakeJournalRepository();
      final JournalEditorController controller = build(repository);
      await controller.load();
      await controller.load();
      expect(repository.todayLoadCount, 1);
    });
  });

  group('保存当天日志', () {
    test('新建保存成功：只写一次，草稿转为已保存状态', () async {
      final FakeJournalRepository repository = FakeJournalRepository();
      final JournalEditorController controller = build(repository);
      await controller.load();

      controller.updateWorkedText('完成日志页');
      controller.updatePlanText('明天联调');
      expect(controller.isDirty, isTrue);

      final JournalSubmitOutcome outcome = await controller.submit();

      expect(outcome.status, JournalSubmitStatus.saved);
      expect(outcome.isSaved, isTrue);
      expect(repository.saveCount, 1);
      expect(repository.storedEntryCount, 1);
      expect(controller.isDirty, isFalse);
      expect(controller.hasExistingEntry, isTrue);
      expect(controller.submitLabel, '保存修改');
      expect(controller.statusMessage, '日志已保存。');
    });

    test('当天已有日志时保存是更新同一条，不产生第二条', () async {
      final FakeJournalRepository repository = FakeJournalRepository(
        todayEntry: sampleEntry(id: 'jrn-7', worked: '旧原文', plan: '旧计划'),
      );
      final JournalEditorController controller = build(repository);
      await controller.load();

      controller.updateWorkedText('新原文');
      controller.updatePlanText('新计划');
      await controller.submit();
      controller.updateWorkedText('再改一次');
      await controller.submit();

      expect(repository.saveCount, 2);
      expect(repository.storedEntryCount, 1);
      expect(repository.todayEntry?.id, 'jrn-7');
      expect(controller.existingEntry?.id, 'jrn-7');
      expect(repository.todayEntry?.workedText, '再改一次');
    });

    test('只写一部分即可保存（主 SPEC 未规定两段必填）', () async {
      final FakeJournalRepository repository = FakeJournalRepository();
      final JournalEditorController controller = build(repository);
      await controller.load();

      // 只填「当天工作」，后续计划留空。
      controller.updateWorkedText('完成日志页');
      final JournalSubmitOutcome workedOnly = await controller.submit();
      expect(workedOnly.isSaved, isTrue);
      expect(repository.storedEntryCount, 1);
      expect(repository.todayEntry?.planText, isEmpty);

      // 只填「后续计划」，当天工作留空。
      controller.beginRewrite();
      controller.updatePlanText('明天补测试');
      final JournalSubmitOutcome planOnly = await controller.submit();
      expect(planOnly.isSaved, isTrue);
      expect(repository.todayEntry?.planText, '明天补测试');
      expect(repository.todayEntry?.workedText, isEmpty);
      expect(repository.storedEntryCount, 1);
    });

    test('原文按输入原样提交：不 trim、不改写', () async {
      final FakeJournalRepository repository = FakeJournalRepository();
      final JournalEditorController controller = build(repository);
      await controller.load();

      controller.updateWorkedText('  当天工作  ');
      controller.updatePlanText('\n计划\t');
      await controller.submit();

      expect(repository.savedDrafts.single.workedText, '  当天工作  ');
      expect(repository.savedDrafts.single.planText, '\n计划\t');
      expect(repository.todayEntry?.workedText, '  当天工作  ');
      expect(repository.todayEntry?.planText, '\n计划\t');
      expect(controller.draft.workedText, '  当天工作  ');
    });

    test('两段都空也交给服务端判定：前端不擅自阻断', () async {
      final FakeJournalRepository repository = FakeJournalRepository();
      final JournalEditorController controller = build(repository);
      await controller.load();

      final JournalSubmitOutcome outcome = await controller.submit();

      // 前端没有「日志内容为空」这类自定阻断；真实服务端拒绝时按下一条用例如实反馈。
      expect(repository.saveCount, 1);
      expect(outcome.isSaved, isTrue);
      expect(controller.statusMessage, '日志已保存。');
    });

    test('服务端字段拒绝：如实反馈字段文字并保留草稿', () async {
      final FakeJournalRepository repository = FakeJournalRepository(
        saveFailure: const JournalFailure(
          JournalFailureKind.validationFailed,
          '原文不符合要求。',
          fieldMessages: <JournalField, String>{
            JournalField.worked: '请检查当天工作内容',
          },
        ),
      );
      final JournalEditorController controller = build(repository);
      await controller.load();
      controller.updateWorkedText('我写的内容');
      controller.updatePlanText('我的计划');

      final JournalSubmitOutcome outcome = await controller.submit();

      expect(outcome.status, JournalSubmitStatus.validationFailed);
      expect(controller.statusMessage, '原文不符合要求。');
      expect(controller.fieldErrors[JournalField.worked], '请检查当天工作内容');
      expect(controller.draft.workedText, '我写的内容');
      expect(controller.isDirty, isTrue);
      expect(repository.storedEntryCount, 0);
    });

    test('提交中重复点击只发一次写入', () async {
      final FakeJournalRepository repository = FakeJournalRepository(
        saveDelay: const Duration(milliseconds: 30),
      );
      final JournalEditorController controller = build(repository);
      await controller.load();
      controller.updateWorkedText('完成日志页');
      controller.updatePlanText('明天补测试');

      final Future<JournalSubmitOutcome> first = controller.submit();
      final JournalSubmitOutcome second = await controller.submit();
      final JournalSubmitOutcome firstResult = await first;

      expect(second.status, JournalSubmitStatus.ignored);
      expect(firstResult.isSaved, isTrue);
      expect(repository.saveCount, 1);
      expect(controller.isSubmitting, isFalse);
    });

    test('保存失败（数据源未连接）时保留草稿并如实报未连接', () async {
      final FakeJournalRepository repository = FakeJournalRepository(
        saveFailure: journalBackendUnavailable,
      );
      final JournalEditorController controller = build(repository);
      await controller.load();
      controller.updateWorkedText('完成日志页');
      controller.updatePlanText('明天补测试');

      final JournalSubmitOutcome outcome = await controller.submit();

      expect(outcome.status, JournalSubmitStatus.unavailable);
      expect(controller.statusMessage, contains('暂时无法读取'));
      expect(controller.isDirty, isTrue);
      expect(controller.draft.workedText, '完成日志页');
      expect(repository.storedEntryCount, 0);
    });

    test('保存被权限拒绝时保留草稿并给出原因', () async {
      final FakeJournalRepository repository = FakeJournalRepository(
        saveFailure: const JournalFailure(
          JournalFailureKind.permissionDenied,
          '当前账号无权写入该日志',
        ),
      );
      final JournalEditorController controller = build(repository);
      await controller.load();
      controller.updateWorkedText('A');
      controller.updatePlanText('B');

      final JournalSubmitOutcome outcome = await controller.submit();
      expect(outcome.status, JournalSubmitStatus.permissionDenied);
      expect(controller.draft.workedText, 'A');
    });
  });

  group('东八区跨日拒绝（backend--journal：按写入时的业务日期拒绝）', () {
    test('本页打开的业务日已不是当前业务日时拒绝保存且不调用写入', () async {
      final FakeJournalRepository repository = FakeJournalRepository();
      final TestJournalClock clock = TestJournalClock(journalTestInstant);
      final JournalEditorController controller = JournalEditorController(
        repository: repository,
        clock: clock,
      );
      await controller.load();
      controller.updateWorkedText('昨天写的');
      controller.updatePlanText('昨天的计划');

      // 跨过东八区日界（+16 小时 = 次日 01:00 东八区）。
      clock.instant = journalTestInstant.add(const Duration(hours: 16));

      final JournalSubmitOutcome outcome = await controller.submit();

      expect(outcome.status, JournalSubmitStatus.dayRolledOver);
      expect(repository.saveCount, 0);
      expect(controller.phase, JournalEditorPhase.dayRolledOver);
      expect(controller.hasDayRolledOver, isTrue);
      expect(controller.statusMessage, contains('已跨过当天零点'));
      expect(controller.draft.workedText, '昨天写的');
    });

    test('同一业务日内的时刻变化不触发拒绝', () async {
      final FakeJournalRepository repository = FakeJournalRepository();
      final TestJournalClock clock = TestJournalClock(journalTestInstant);
      final JournalEditorController controller = JournalEditorController(
        repository: repository,
        clock: clock,
      );
      await controller.load();
      controller.updateWorkedText('A');
      controller.updatePlanText('B');

      // 同日 20:00（东八区），仍未跨日。
      clock.instant = journalTestInstant.add(const Duration(hours: 11));

      final JournalSubmitOutcome outcome = await controller.submit();
      expect(outcome.isSaved, isTrue);
      expect(repository.saveCount, 1);
    });

    test('服务端按业务日期拒绝（STATE_CONFLICT）同样落到跨日态', () async {
      final FakeJournalRepository repository = FakeJournalRepository(
        saveFailure: const JournalFailure(
          JournalFailureKind.dayChanged,
          '写 入时的业务日期已变更，拒绝改写',
        ),
      );
      final JournalEditorController controller = build(repository);
      await controller.load();
      controller.updateWorkedText('A');
      controller.updatePlanText('B');

      final JournalSubmitOutcome outcome = await controller.submit();
      expect(outcome.status, JournalSubmitStatus.dayRolledOver);
      expect(controller.phase, JournalEditorPhase.dayRolledOver);
    });

    test('跨日后可确认载入今天：按新业务日重新读取并清空旧草稿', () async {
      final FakeJournalRepository repository = FakeJournalRepository();
      final TestJournalClock clock = TestJournalClock(journalTestInstant);
      final JournalEditorController controller = JournalEditorController(
        repository: repository,
        clock: clock,
      );
      await controller.load();
      controller.updateWorkedText('昨天写的');
      controller.updatePlanText('昨天的计划');
      clock.instant = journalTestInstant.add(const Duration(hours: 16));
      await controller.submit();
      expect(controller.phase, JournalEditorPhase.dayRolledOver);

      repository.todayEntry = sampleEntry(
        id: 'jrn-today',
        businessDate: journalNextBusinessDate,
        worked: '今天的工作',
        plan: '今天的计划',
      );
      await controller.startNewBusinessDay();

      expect(controller.phase, JournalEditorPhase.ready);
      expect(controller.openBusinessDate, journalNextBusinessDate);
      expect(controller.draft.workedText, '今天的工作');
      expect(controller.hasDayRolledOver, isFalse);
      expect(repository.todayLoadCount, 2);
    });
  });

  group('原文保存与报告生成分离（报告失败不回滚）', () {
    test('报告失败时保存仍成功，两个结果分别反馈', () async {
      final FakeJournalRepository repository = FakeJournalRepository(
        reportStateAfterSave: JournalReportState.failed,
        reportMessageAfterSave: '模型输出不合格',
      );
      final JournalEditorController controller = build(repository);
      await controller.load();
      controller.updateWorkedText('完成日志页');
      controller.updatePlanText('明天补测试');

      final JournalSubmitOutcome outcome = await controller.submit();

      expect(outcome.status, JournalSubmitStatus.reportFailed);
      expect(outcome.isSaved, isTrue);
      expect(outcome.reportFailed, isTrue);
      expect(controller.statusMessage, contains('日志已保存'));
      expect(controller.reportMessage, contains('模型输出不合格'));
      expect(repository.storedEntryCount, 1);
      expect(controller.isDirty, isFalse);
    });

    test('重新读取当天日志时报告失败仍如实呈现，原文可读', () async {
      final FakeJournalRepository repository = FakeJournalRepository(
        todayEntry: sampleEntry(
          reportState: JournalReportState.failed,
          reportMessage: '上游超时',
        ),
      );
      final JournalEditorController controller = build(repository);
      await controller.load();

      expect(controller.reportMessage, contains('上游超时'));
      expect(controller.draft.workedText, isNotEmpty);
      expect(controller.phase, JournalEditorPhase.ready);
    });

    test('报告成功时清空旧的报告失败提示', () async {
      final FakeJournalRepository repository = FakeJournalRepository(
        todayEntry: sampleEntry(
          reportState: JournalReportState.failed,
          reportMessage: '上游超时',
        ),
        reportStateAfterSave: JournalReportState.ready,
      );
      final JournalEditorController controller = build(repository);
      await controller.load();
      expect(controller.reportMessage, isNotNull);

      controller.updateWorkedText('改写');
      await controller.submit();
      expect(controller.reportMessage, isNull);
    });
  });

  group('刷新与草稿保护（frontend--design-language 刷新合同）', () {
    test('有未保存草稿时刷新不覆盖输入，也不隐式保存', () async {
      final FakeJournalRepository repository = FakeJournalRepository(
        todayEntry: sampleEntry(worked: '服务端原文', plan: '服务端计划'),
      );
      final JournalEditorController controller = build(repository);
      await controller.load();

      controller.updateWorkedText('我正在写的内容');
      controller.updatePlanText('我的计划');
      await controller.refresh();

      expect(controller.draft.workedText, '我正在写的内容');
      expect(controller.draft.planText, '我的计划');
      expect(repository.saveCount, 0);
      expect(controller.phase, JournalEditorPhase.ready);
    });

    test('刷新时服务端新建了当天日志：采纳其身份，仍不覆盖本地草稿', () async {
      final FakeJournalRepository repository = FakeJournalRepository();
      final JournalEditorController controller = build(repository);
      await controller.load();
      controller.updateWorkedText('本地草稿');
      controller.updatePlanText('本地计划');

      repository.todayEntry = sampleEntry(id: 'jrn-server', worked: '别的设备写的');
      await controller.refresh();

      expect(controller.existingEntry?.id, 'jrn-server');
      expect(controller.draft.workedText, '本地草稿');
    });

    test('刷新失败时保留已展示内容并明确提示失败', () async {
      final FakeJournalRepository repository = FakeJournalRepository(
        todayEntry: sampleEntry(worked: '已有内容'),
      );
      final JournalEditorController controller = build(repository);
      await controller.load();

      repository.todayFailure = const JournalFailure(
        JournalFailureKind.unexpected,
        '网络中断',
      );
      await controller.refresh();

      expect(controller.phase, JournalEditorPhase.ready);
      expect(controller.draft.workedText, '已有内容');
      expect(controller.statusMessage, contains('刷新失败'));
      expect(controller.statusMessage, contains('网络中断'));
    });

    test('无内容时刷新失败进入失败态并可重试', () async {
      final FakeJournalRepository repository = FakeJournalRepository(
        todayFailure: journalBackendUnavailable,
      );
      final JournalEditorController controller = build(repository);
      await controller.load();
      expect(controller.phase, JournalEditorPhase.failed);

      repository.todayFailure = null;
      await controller.refresh();
      expect(controller.phase, JournalEditorPhase.ready);
    });
  });

  group('整篇重写与引用任务', () {
    test('整篇重写清空两个部分、保留引用、不自动保存', () async {
      final FakeJournalRepository repository = FakeJournalRepository(
        todayEntry: sampleEntry(
          worked: '旧原文',
          plan: '旧计划',
          references: <JournalTaskRef>[sampleTask('t1'), sampleTask('t2')],
        ),
      );
      final JournalEditorController controller = build(repository);
      await controller.load();

      controller.beginRewrite();

      expect(controller.draft.workedText, isEmpty);
      expect(controller.draft.planText, isEmpty);
      expect(controller.draft.references.length, 2);
      expect(controller.isDirty, isTrue);
      expect(repository.saveCount, 0);
      expect(controller.statusMessage, contains('覆盖当天同一条'));

      controller.updateWorkedText('重写后的原文');
      controller.updatePlanText('重写后的计划');
      await controller.submit();

      expect(repository.storedEntryCount, 1);
      expect(repository.todayEntry?.references.length, 2);
    });

    test('整篇重写在今天还没有日志时不可用', () async {
      final FakeJournalRepository repository = FakeJournalRepository();
      final JournalEditorController controller = build(repository);
      await controller.load();
      expect(controller.canRewrite, isFalse);
    });

    test('引用任务去重并保持顺序，保存时随原文一起提交', () async {
      final FakeJournalRepository repository = FakeJournalRepository();
      final JournalEditorController controller = build(repository);
      await controller.load();

      controller.setReferences(<JournalTaskRef>[
        sampleTask('t1'),
        sampleTask('t2'),
        sampleTask('t1'),
      ]);
      controller.updateWorkedText('A');
      controller.updatePlanText('B');
      await controller.submit();

      expect(controller.draft.references.length, 2);
      expect(repository.savedDrafts.single.references.length, 2);
      expect(repository.todayEntry?.references.first.taskId, 't1');
    });

    test('移除引用只影响当天日志的引用集合', () async {
      final FakeJournalRepository repository = FakeJournalRepository();
      final JournalEditorController controller = build(repository);
      await controller.load();
      controller.setReferences(<JournalTaskRef>[
        sampleTask('t1'),
        sampleTask('t2'),
      ]);

      controller.removeReference('t1');

      expect(controller.draft.references.single.taskId, 't2');
      expect(controller.isDirty, isTrue);
    });
  });

  group('本机草稿保存点（页面重建后仍保留未保存内容）', () {
    test('控制器重建后按业务日恢复未保存草稿，保存成功后清除', () async {
      final InMemoryJournalDraftStore store = InMemoryJournalDraftStore();
      final FakeJournalRepository repository = FakeJournalRepository(
        todayEntry: sampleEntry(id: 'jrn-1', worked: '服务端原文', plan: '服务端计划'),
      );
      JournalEditorController buildController() => JournalEditorController(
        repository: repository,
        clock: TestJournalClock(journalTestInstant),
        draftStore: store,
        draftScopeKey: 'user-1',
      );

      final JournalEditorController first = buildController();
      await first.load();
      first.updateWorkedText('未保存的工作');
      expect(store.entryCount, 1);
      first.dispose();

      final JournalEditorController second = buildController();
      await second.load();

      expect(second.draft.workedText, '未保存的工作');
      expect(second.draft.planText, '服务端计划');
      expect(second.isDirty, isTrue);
      expect(second.statusMessage, contains('已恢复本机未保存的草稿'));
      expect(repository.saveCount, 0);

      second.updatePlanText('未保存的计划');
      await second.submit();

      expect(store.entryCount, 0);
      expect(repository.storedEntryCount, 1);
      expect(second.isDirty, isFalse);
    });

    test('草稿按账号隔离：另一个账号读不到', () async {
      final InMemoryJournalDraftStore store = InMemoryJournalDraftStore();
      final FakeJournalRepository repository = FakeJournalRepository(
        todayEntry: sampleEntry(worked: '服务端原文', plan: '服务端计划'),
      );

      final JournalEditorController owner = JournalEditorController(
        repository: repository,
        clock: TestJournalClock(journalTestInstant),
        draftStore: store,
        draftScopeKey: 'user-1',
      );
      await owner.load();
      owner.updateWorkedText('user-1 的草稿');
      owner.dispose();

      final JournalEditorController other = JournalEditorController(
        repository: repository,
        clock: TestJournalClock(journalTestInstant),
        draftStore: store,
        draftScopeKey: 'user-2',
      );
      await other.load();

      expect(other.draft.workedText, '服务端原文');
      expect(other.isDirty, isFalse);
    });

    test('昨天的未保存草稿不会带进今天', () async {
      final InMemoryJournalDraftStore store = InMemoryJournalDraftStore();
      final FakeJournalRepository repository = FakeJournalRepository();

      final JournalEditorController yesterday = JournalEditorController(
        repository: repository,
        clock: TestJournalClock(journalTestInstant),
        draftStore: store,
        draftScopeKey: 'user-1',
      );
      await yesterday.load();
      yesterday.updateWorkedText('昨天的草稿');
      yesterday.dispose();
      expect(store.entryCount, 1);

      // 跨过东八区日界后重新进入。
      final JournalEditorController today = JournalEditorController(
        repository: repository,
        clock: TestJournalClock(
          journalTestInstant.add(const Duration(hours: 16)),
        ),
        draftStore: store,
        draftScopeKey: 'user-1',
      );
      await today.load();

      expect(today.draft.workedText, isEmpty);
      expect(today.openBusinessDate, journalNextBusinessDate);
    });

    test('不注入保存点时草稿只活在当前实例里', () async {
      final FakeJournalRepository repository = FakeJournalRepository();
      final JournalEditorController first = build(repository);
      await first.load();
      first.updateWorkedText('只在实例里');
      first.dispose();

      final JournalEditorController second = build(repository);
      await second.load();
      expect(second.draft.workedText, isEmpty);
    });
  });

  group('取消与过期响应', () {
    test('离开可见范围时作废在途读取，迟到响应不回写', () async {
      final FakeJournalRepository repository = FakeJournalRepository(
        todayEntry: sampleEntry(worked: '服务端原文'),
        loadDelay: const Duration(milliseconds: 30),
      );
      final JournalEditorController controller = build(repository);

      final Future<void> pending = controller.load();
      controller.cancelPending('hidden');
      expect(controller.phase, JournalEditorPhase.failed);
      expect(controller.failureMessage, contains('页面已切走'));

      await pending;
      expect(controller.draft.workedText, isEmpty);
      expect(controller.failureMessage, contains('页面已切走'));
    });

    test('作废后可重新读取（不留常驻加载态）', () async {
      final FakeJournalRepository repository = FakeJournalRepository(
        todayEntry: sampleEntry(worked: '服务端原文'),
        loadDelay: const Duration(milliseconds: 20),
      );
      final JournalEditorController controller = build(repository);
      final Future<void> pending = controller.load();
      controller.cancelPending('hidden');
      await pending;

      repository.loadDelay = Duration.zero;
      await controller.load();
      expect(controller.phase, JournalEditorPhase.ready);
      expect(controller.draft.workedText, '服务端原文');
    });

    test('销毁后迟到的保存结果不抛异常也不回写', () async {
      final FakeJournalRepository repository = FakeJournalRepository(
        saveDelay: const Duration(milliseconds: 20),
      );
      final JournalEditorController controller = build(repository);
      await controller.load();
      controller.updateWorkedText('A');
      controller.updatePlanText('B');

      final Future<JournalSubmitOutcome> pending = controller.submit();
      controller.dispose();
      final JournalSubmitOutcome outcome = await pending;

      expect(outcome.status, JournalSubmitStatus.ignored);
      expect(repository.storedEntryCount, 1);
    });
  });
}
