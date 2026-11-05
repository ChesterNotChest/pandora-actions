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
  group('东八区业务日', () {
    test('UTC 15:59 仍属当日，UTC 16:00 进入次日', () {
      expect(
        JournalBusinessDay.businessDateOf(DateTime.utc(2026, 9, 1, 15, 59)),
        DateTime.utc(2026, 9, 1),
      );
      expect(
        JournalBusinessDay.businessDateOf(DateTime.utc(2026, 9, 1, 16, 0)),
        DateTime.utc(2026, 9, 2),
      );
    });

    test('同一业务日的任意时刻都算同一天', () {
      expect(
        JournalBusinessDay.isSameDay(
          DateTime.utc(2026, 9, 1, 0, 1),
          DateTime.utc(2026, 9, 1, 23, 59),
        ),
        isTrue,
      );
      expect(
        JournalBusinessDay.isSameDay(
          DateTime.utc(2026, 9, 1, 23, 59),
          DateTime.utc(2026, 9, 2, 0, 1),
        ),
        isFalse,
      );
    });
  });

  group('单一正文草稿', () {
    test('空正文且无引用时草稿为空；空白正文仍是用户输入', () {
      expect(JournalDraft.empty.isEmpty, isTrue);
      expect(JournalDraft.empty.hasText, isFalse);
      const JournalDraft whitespace = JournalDraft(body: '   \n');
      expect(whitespace.isEmpty, isFalse);
      expect(whitespace.hasText, isTrue);
      expect(whitespace.body, '   \n');
    });

    test('只有引用没有正文时，草稿不为空但 hasText 为 false', () {
      final JournalDraft draft = JournalDraft.empty.copyWith(
        references: <JournalTaskRef>[sampleTask('t1')],
      );
      expect(draft.isEmpty, isFalse);
      expect(draft.hasText, isFalse);
    });

    test('copyWith 只改指定部分，正文原样保留（含首尾空格与换行）', () {
      const JournalDraft draft = JournalDraft(body: '  A  \nB  ');
      final JournalDraft next = draft.copyWith(body: 'C');
      expect(next.body, 'C');
      expect(next.references, isEmpty);
      expect(draft.body, '  A  \nB  ');
    });

    test('hasSameContent 逐字比较正文，并比较引用内容/顺序', () {
      const JournalDraft a = JournalDraft(body: 'A\nB');
      expect(a.hasSameContent(const JournalDraft(body: 'A\nB')), isTrue);
      expect(a.hasSameContent(const JournalDraft(body: ' A\nB ')), isFalse);

      final JournalDraft withRefs = a.copyWith(
        references: <JournalTaskRef>[sampleTask('t1'), sampleTask('t2')],
      );
      final JournalDraft reordered = a.copyWith(
        references: <JournalTaskRef>[sampleTask('t2'), sampleTask('t1')],
      );
      expect(withRefs.hasSameContent(reordered), isFalse);
      final JournalDraft renamed = a.copyWith(
        references: <JournalTaskRef>[
          sampleTask('t1', title: '改过的标题'),
          sampleTask('t2'),
        ],
      );
      expect(withRefs.hasSameContent(renamed), isFalse);
    });

    test('entry 转草稿保留唯一正文与引用', () {
      final JournalEntry entry = sampleEntry(
        body: '唯一正文',
        references: <JournalTaskRef>[sampleTask('t1')],
      );
      final JournalDraft draft = entry.toDraft();
      expect(draft.body, '唯一正文');
      expect(draft.references.single.taskId, 't1');
    });
  });

  group('引用任务状态显示与日期', () {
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

    test('开始/结束日期作为次级信息保留', () {
      final JournalTaskRef ref = sampleTask(
        't1',
        startDate: DateTime.utc(2026, 10, 9),
        endDate: DateTime.utc(2026, 10, 14),
      );
      expect(ref.startDate, DateTime.utc(2026, 10, 9));
      expect(ref.endDate, DateTime.utc(2026, 10, 14));
    });
  });

  group('日志编辑窗口', () {
    test('旧创建时刻超过24小时时不可编辑', () {
      final DateTime now = DateTime.utc(2026, 11, 4, 12);
      final JournalEntry entry = JournalEntry(
        id: 'journal-old',
        businessDate: DateTime.utc(2026, 11, 3),
        body: '正文',
        createdAt: now.subtract(const Duration(hours: 24)),
      );
      expect(entry.editableAt(now), isFalse);
      expect(
        entry.editableAt(now.subtract(const Duration(seconds: 1))),
        isTrue,
      );
    });

    test('缺少创建时刻或创建时刻晚于当前瞬时都不可编辑', () {
      final DateTime now = DateTime.utc(2026, 11, 4, 12);
      final JournalEntry noStamp = JournalEntry(
        id: 'journal-no-stamp',
        businessDate: DateTime.utc(2026, 11, 3),
        body: '正文',
      );
      expect(noStamp.editableAt(now), isFalse);
      final JournalEntry future = JournalEntry(
        id: 'journal-future',
        businessDate: DateTime.utc(2026, 11, 4),
        body: '正文',
        createdAt: now.add(const Duration(minutes: 1)),
      );
      expect(future.editableAt(now), isFalse);
    });
  });

  group('未连接默认实现', () {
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
        repository.saveTodayJournal(const JournalDraft(body: 'A')),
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

  group('分页结果与日志视图', () {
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
