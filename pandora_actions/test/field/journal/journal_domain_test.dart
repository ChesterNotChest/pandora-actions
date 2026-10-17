import 'package:flutter_test/flutter_test.dart';

import 'package:pandora_actions/core/ui/task_status.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_day.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_draft.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_entry.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_failure.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_page.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_repository.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_task_ref.dart';

import 'support/journal_test_support.dart';

void main() {
  group('东八区业务日（backend--journal：客户端本地日期不作为写入判据）', () {
    test('UTC 15:59 仍属当日，UTC 16:00 进入次日', () {
      expect(
        JournalBusinessDay.businessDateOf(DateTime.utc(2026, 9, 1, 15, 59)),
        DateTime(2026, 9, 1),
      );
      expect(
        JournalBusinessDay.businessDateOf(DateTime.utc(2026, 9, 1, 16, 0)),
        DateTime(2026, 9, 2),
      );
    });

    test('同一业务日的任意时刻都算同一天', () {
      expect(
        JournalBusinessDay.isSameDay(
          DateTime(2026, 9, 1, 0, 1),
          DateTime(2026, 9, 1, 23, 59),
        ),
        isTrue,
      );
      expect(
        JournalBusinessDay.isSameDay(
          DateTime(2026, 9, 1, 23, 59),
          DateTime(2026, 9, 2, 0, 1),
        ),
        isFalse,
      );
    });

    test('固定时钟返回注入时刻', () {
      final FixedJournalClock clock = FixedJournalClock(journalTestInstant);
      expect(clock.now(), journalTestInstant);
      expect(
        JournalBusinessDay.businessDateOf(clock.now()),
        journalTestBusinessDate,
      );
    });
  });

  group('草稿内容口径（Q-81：不擅自要求每段非空，原文不 trim）', () {
    test('两段为空且无引用时草稿是空的（只用于草稿保存点，不是保存阻断条件）', () {
      expect(JournalDraft.empty.isEmpty, isTrue);
      expect(JournalDraft.empty.hasText, isFalse);
    });

    test('只有空白字符仍是用户输入：不算空、也不被 trim', () {
      const JournalDraft draft = JournalDraft(
        workedText: '   ',
        planText: '\n',
      );
      expect(draft.isEmpty, isFalse);
      expect(draft.hasText, isTrue);
      expect(draft.workedText, '   ');
      expect(draft.planText, '\n');
    });

    test('只写当天工作即为有正文（不要求后续计划也填写）', () {
      const JournalDraft draft = JournalDraft(workedText: '完成了接口联调');
      expect(draft.hasText, isTrue);
      expect(draft.isEmpty, isFalse);
    });

    test('只写后续计划即为有正文（不要求当天工作也填写）', () {
      const JournalDraft draft = JournalDraft(planText: '明天补测试');
      expect(draft.hasText, isTrue);
      expect(draft.isEmpty, isFalse);
    });

    test('两段都空但引用了任务时草稿不为空', () {
      final JournalDraft draft = JournalDraft.empty.copyWith(
        references: <JournalTaskRef>[sampleTask('t1')],
      );
      expect(draft.isEmpty, isFalse);
      expect(draft.hasText, isFalse);
    });

    test('copyWith 只改指定部分，原文原样保留（含首尾空格）', () {
      const JournalDraft draft = JournalDraft(
        workedText: '  A  ',
        planText: 'B',
        references: <JournalTaskRef>[],
      );
      final JournalDraft next = draft.copyWith(workedText: 'C');
      expect(next.workedText, 'C');
      expect(next.planText, 'B');
      expect(next.references, isEmpty);

      final JournalDraft untouched = draft.copyWith(planText: ' B ');
      expect(untouched.workedText, '  A  ');
      expect(untouched.planText, ' B ');
    });

    test('hasSameContent 逐字比较：多一个空格也算未保存修改', () {
      const JournalDraft a = JournalDraft(workedText: 'A', planText: 'B');
      const JournalDraft spaced = JournalDraft(
        workedText: ' A ',
        planText: 'B',
      );
      const JournalDraft duplicate = JournalDraft(
        workedText: 'A',
        planText: 'B',
      );
      expect(a.hasSameContent(spaced), isFalse);
      expect(a.hasSameContent(duplicate), isTrue);

      final JournalDraft withRefs = a.copyWith(
        references: <JournalTaskRef>[sampleTask('t1'), sampleTask('t2')],
      );
      final JournalDraft reordered = a.copyWith(
        references: <JournalTaskRef>[sampleTask('t2'), sampleTask('t1')],
      );
      expect(withRefs.hasSameContent(reordered), isFalse);
    });
  });

  group('引用任务状态显示', () {
    test('可识别状态使用统一状态名', () {
      final JournalTaskRef ref = sampleTask('t1', status: TaskStatus.ongoing);
      expect(ref.statusLabel, '进行中');
    });

    test('未知状态保留原文，不猜成四状态之一', () {
      final JournalTaskRef ref = sampleTask('t1', unknownStatusLabel: '已暂停');
      expect(ref.status, isNull);
      expect(ref.statusLabel, '已暂停');
    });

    test('完全没有状态信息时如实说明', () {
      expect(sampleTask('t1').statusLabel, '状态未提供');
    });
  });

  group('未连接默认实现（无真实数据源）', () {
    test('每个方法都显式失败，不返回空结果或假成功', () async {
      const UnavailableJournalRepository repository =
          UnavailableJournalRepository();
      await expectLater(
        repository.loadTodayJournal(),
        throwsA(isA<JournalFailure>()),
      );
      await expectLater(
        repository.loadJournal('jrn-1'),
        throwsA(isA<JournalFailure>()),
      );
      await expectLater(
        repository.listJournalHistory(offset: 0, limit: 20),
        throwsA(isA<JournalFailure>()),
      );
      await expectLater(
        repository.saveTodayJournal(
          const JournalDraft(workedText: 'A', planText: 'B'),
        ),
        throwsA(isA<JournalFailure>()),
      );
      await expectLater(
        repository.listReferenceableTasks(offset: 0, limit: 20),
        throwsA(isA<JournalFailure>()),
      );
    });

    test('失败类别可定位技术原因，用户文案不伪装成权限或空结果', () async {
      const UnavailableJournalRepository repository =
          UnavailableJournalRepository();
      try {
        await repository.loadTodayJournal();
        fail('未连接时必须失败');
      } on JournalFailure catch (failure) {
        expect(failure.kind, JournalFailureKind.backendUnavailable);
        expect(failure.message, contains('暂时无法读取'));
        expect(failure.isPermissionDenied, isFalse);
        expect(failure.isRetryable, isTrue);
      }
    });

    test('用户可见文案不讲契约、适配器、端点等实现细节', () {
      for (final String term in <String>[
        '契约',
        '适配器',
        '接口',
        '端点',
        'OpenAPI',
        '服务端',
        'DTO',
      ]) {
        expect(
          journalBackendUnavailable.message,
          isNot(contains(term)),
          reason: '默认失败文案不应出现实现细节「$term」',
        );
      }
    });

    test('未识别错误也给出可呈现的产品文字，不暴露异常类型', () {
      expect(journalErrorMessage(StateError('boom')), isNotEmpty);
      expect(
        journalErrorMessage(StateError('boom')),
        isNot(contains('StateError')),
      );
      expect(journalErrorMessage(null), isEmpty);
    });
  });

  group('分页结果', () {
    test('空页是成功的空结果而不是失败', () {
      final JournalPage<String> page = JournalPage<String>.empty();
      expect(page.items, isEmpty);
      expect(page.hasMore, isFalse);
    });

    test('末页由 hasMore 显式给出', () {
      final JournalPage<JournalSummary> page = JournalPage<JournalSummary>(
        items: <JournalSummary>[sampleSummary('a', journalTestBusinessDate)],
        hasMore: false,
        total: 1,
      );
      expect(page.hasMore, isFalse);
      expect(page.total, 1);
    });
  });

  group('日志视图模型', () {
    test('entry 转草稿保留两部分与引用', () {
      final JournalEntry entry = sampleEntry(
        references: <JournalTaskRef>[sampleTask('t1')],
      );
      final JournalDraft draft = entry.toDraft();
      expect(draft.workedText, entry.workedText);
      expect(draft.planText, entry.planText);
      expect(draft.references.single.taskId, 't1');
    });

    test('报告失败的日志仍带原文，并可判定业务日期', () {
      final JournalEntry entry = sampleEntry(
        reportState: JournalReportState.failed,
        reportMessage: '模型不可用',
      );
      expect(entry.hasReportFailure, isTrue);
      expect(entry.reportMessage, '模型不可用');
      expect(entry.isSameBusinessDate(journalTestBusinessDate), isTrue);
      expect(entry.isSameBusinessDate(journalNextBusinessDate), isFalse);
    });
  });
}
