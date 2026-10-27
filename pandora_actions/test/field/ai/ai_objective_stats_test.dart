import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/ui/task_status.dart';
import 'package:pandora_actions/field/features/ai/ai_analysis_models.dart';
import 'package:pandora_actions/field/features/ai/ai_month.dart';
import 'package:pandora_actions/field/features/ai/ai_objective_stats.dart';

import 'ai_test_support.dart';

/// 客观数据口径 —— `frontend--field-ai` Requirement「呈现客观数据」，
/// 任务集合归属来自 `backend--task-user` 的本人有效关联，分子分母与月份
/// 归属来自 `backend--task`「完成率分子仅统计已关闭任务」。
void main() {
  group('东八区自然月归属', () {
    test('UTC 上月最后一天 17:00 属于东八区本月', () {
      // 2026-08-31T17:00Z = 2026-09-01 01:00 +08:00
      final DateTime edge = DateTime.utc(2026, 8, 31, 17);
      expect(AiMonth.of(edge), const AiMonth(2026, 9));
    });

    test('UTC 上月最后一天 15:59 仍属于东八区上月', () {
      // 2026-08-31T15:59Z = 2026-08-31 23:59 +08:00
      final DateTime edge = DateTime.utc(2026, 8, 31, 15, 59);
      expect(AiMonth.of(edge), const AiMonth(2026, 8));
    });

    test('月天数与跨年归属正确', () {
      expect(const AiMonth(2026, 2).dayCount, 28);
      expect(const AiMonth(2024, 2).dayCount, 29);
      expect(const AiMonth(2026, 12).dayCount, 31);
      expect(
        AiMonth.of(DateTime.utc(2026, 12, 31, 17)),
        const AiMonth(2027, 1),
      );
    });
  });

  group('完成率口径', () {
    test('分子只计已关闭，分母为进行中 + 已关闭，待审核与已驳回不计入', () {
      final AiObjectiveData data = computeAiObjectiveData(
        now: kNow,
        tasks: <AiTaskRecord>[
          taskRecord(
            id: '1',
            status: TaskStatus.closed,
            dueAt: instantOn(const AiDay(2026, 9, 3)),
          ),
          taskRecord(
            id: '2',
            status: TaskStatus.ongoing,
            dueAt: instantOn(const AiDay(2026, 9, 20)),
          ),
          taskRecord(
            id: '3',
            status: TaskStatus.pendingReview,
            dueAt: instantOn(const AiDay(2026, 9, 20)),
          ),
          taskRecord(
            id: '4',
            status: TaskStatus.rejected,
            dueAt: instantOn(const AiDay(2026, 9, 20)),
          ),
        ],
        journals: const <AiJournalRecord>[],
      );

      expect(data.task.month, const AiMonth(2026, 9));
      expect(data.task.closed, 1);
      expect(data.task.ongoing, 1);
      expect(data.task.pendingReview, 1);
      expect(data.task.rejected, 1);
      expect(data.task.denominator, 2);
      expect(data.task.completionPercent, 50);
      expect(data.task.dueInMonth, 4);
    });

    test('只有待审核或已驳回时分母为零：没有完成率，也不把未完成算进去', () {
      final AiObjectiveData data = computeAiObjectiveData(
        now: kNow,
        tasks: <AiTaskRecord>[
          taskRecord(
            id: '1',
            status: TaskStatus.pendingReview,
            dueAt: instantOn(const AiDay(2026, 9, 3)),
          ),
          taskRecord(
            id: '2',
            status: TaskStatus.rejected,
            dueAt: instantOn(const AiDay(2026, 9, 4)),
          ),
        ],
        journals: const <AiJournalRecord>[],
      );

      expect(data.task.denominator, 0);
      expect(data.task.hasStatableTasks, isFalse);
      expect(data.task.completionPercent, isNull);
      expect(data.task.completionRatio, isNull);
    });

    test('完全没有任务时同样没有完成率', () {
      final AiObjectiveData data = computeAiObjectiveData(
        now: kNow,
        tasks: const <AiTaskRecord>[],
        journals: const <AiJournalRecord>[],
      );

      expect(data.task.completionPercent, isNull);
      expect(data.task.dueInMonth, 0);
      expect(data.task.hasTasksDueInMonth, isFalse);
      expect(data.hasAnyRecord, isFalse);
    });

    test('按截止日期归属月份：上月创建、本月截止仍计入本月', () {
      final AiObjectiveData data = computeAiObjectiveData(
        now: kNow,
        tasks: <AiTaskRecord>[
          taskRecord(
            id: '1',
            status: TaskStatus.closed,
            startAt: DateTime.utc(2026, 8, 20, 1),
            dueAt: instantOn(const AiDay(2026, 9, 2)),
          ),
        ],
        journals: const <AiJournalRecord>[],
      );

      expect(data.task.denominator, 1);
      expect(data.task.closed, 1);
      expect(data.task.completionPercent, 100);
    });

    test('截止日在上月的任务不计入本月，也不计入分母', () {
      final AiObjectiveData data = computeAiObjectiveData(
        now: kNow,
        tasks: <AiTaskRecord>[
          taskRecord(
            id: '1',
            status: TaskStatus.closed,
            dueAt: instantOn(const AiDay(2026, 8, 31)),
          ),
          taskRecord(
            id: '2',
            status: TaskStatus.ongoing,
            dueAt: instantOn(const AiDay(2026, 9, 30)),
          ),
        ],
        journals: const <AiJournalRecord>[],
      );

      expect(data.task.closed, 0);
      expect(data.task.ongoing, 1);
      expect(data.task.denominator, 1);
      expect(data.task.completionPercent, 0);
      expect(data.task.dueInMonth, 1);
    });

    test('业务墙钟边界上的截止时刻按业务时区归属：9/1 00:00 属于 9 月', () {
      final AiObjectiveData data = computeAiObjectiveData(
        now: kNow,
        tasks: <AiTaskRecord>[
          taskRecord(
            id: 'edge',
            status: TaskStatus.closed,
            dueAt: DateTime.utc(2026, 9, 1),
          ),
        ],
        journals: const <AiJournalRecord>[],
      );

      expect(data.task.denominator, 1);
      expect(data.task.completionPercent, 100);
    });

    test('跨月后切换到新月份，不使用滚动 30 天窗口', () {
      final AiObjectiveData data = computeAiObjectiveData(
        now: DateTime.utc(2026, 10, 1, 2),
        tasks: <AiTaskRecord>[
          taskRecord(
            id: '1',
            status: TaskStatus.closed,
            dueAt: instantOn(const AiDay(2026, 9, 30)),
          ),
        ],
        journals: const <AiJournalRecord>[],
      );

      expect(data.task.month, const AiMonth(2026, 10));
      expect(data.task.denominator, 0);
      expect(data.task.completionPercent, isNull);
    });

    test('到期时间缺失的任务既不进分子也不进分母', () {
      final AiObjectiveData data = computeAiObjectiveData(
        now: kNow,
        tasks: <AiTaskRecord>[taskRecord(id: '1', status: TaskStatus.closed)],
        journals: const <AiJournalRecord>[],
      );

      expect(data.task.denominator, 0);
      expect(data.task.dueInMonth, 0);
    });

    test('百分比四舍五入', () {
      final AiObjectiveData data = computeAiObjectiveData(
        now: kNow,
        tasks: <AiTaskRecord>[
          taskRecord(
            id: '1',
            status: TaskStatus.closed,
            dueAt: instantOn(const AiDay(2026, 9, 2)),
          ),
          taskRecord(
            id: '2',
            status: TaskStatus.ongoing,
            dueAt: instantOn(const AiDay(2026, 9, 3)),
          ),
          taskRecord(
            id: '3',
            status: TaskStatus.ongoing,
            dueAt: instantOn(const AiDay(2026, 9, 4)),
          ),
        ],
        journals: const <AiJournalRecord>[],
      );

      expect(data.task.denominator, 3);
      expect(data.task.completionPercent, 33);
    });

    test('oneThirdRoundsTo33AndTwoThirdsTo67', () {
      AiObjectiveData stats(int closed, int ongoing) => computeAiObjectiveData(
        now: kNow,
        tasks: <AiTaskRecord>[
          for (int i = 0; i < closed; i++)
            taskRecord(
              id: 'closed-$i',
              status: TaskStatus.closed,
              dueAt: instantOn(const AiDay(2026, 9, 2)),
            ),
          for (int i = 0; i < ongoing; i++)
            taskRecord(
              id: 'ongoing-$i',
              status: TaskStatus.ongoing,
              dueAt: instantOn(const AiDay(2026, 9, 3)),
            ),
        ],
        journals: const <AiJournalRecord>[],
      );

      expect(stats(1, 2).task.completionPercent, 33);
      expect(stats(2, 1).task.completionPercent, 67);
    });

    test('最近截止只取所选月份内进行中任务的最早截止时间', () {
      final DateTime earlyAugust = instantOn(const AiDay(2026, 8, 1));
      final DateTime lateSeptember = instantOn(const AiDay(2026, 9, 28));
      final List<AiTaskRecord> tasks = <AiTaskRecord>[
        taskRecord(
          id: 'closed',
          status: TaskStatus.closed,
          dueAt: instantOn(const AiDay(2026, 9, 1)),
        ),
        taskRecord(
          id: 'ongoing-september',
          status: TaskStatus.ongoing,
          dueAt: lateSeptember,
        ),
        taskRecord(
          id: 'ongoing-august',
          status: TaskStatus.ongoing,
          dueAt: earlyAugust,
        ),
      ];

      final AiObjectiveData september = computeAiObjectiveData(
        now: kNow,
        tasks: tasks,
        journals: const <AiJournalRecord>[],
      );
      expect(september.task.nearestOngoingDue, lateSeptember);

      final AiObjectiveData august = computeAiObjectiveData(
        now: kNow,
        tasks: tasks,
        journals: const <AiJournalRecord>[],
        taskMonth: const AiMonth(2026, 8),
      );
      expect(august.task.nearestOngoingDue, earlyAugust);

      final AiObjectiveData july = computeAiObjectiveData(
        now: kNow,
        tasks: tasks,
        journals: const <AiJournalRecord>[],
        taskMonth: const AiMonth(2026, 7),
      );
      expect(july.task.nearestOngoingDue, isNull, reason: '不取其他月份的任务补足');
    });

    test('切换任务统计月份：任务按所选月，日志仍按当前月与真实今天', () {
      final AiObjectiveData data = computeAiObjectiveData(
        now: kNow,
        taskMonth: const AiMonth(2026, 8),
        tasks: <AiTaskRecord>[
          taskRecord(
            id: 'august-closed',
            status: TaskStatus.closed,
            dueAt: instantOn(const AiDay(2026, 8, 5)),
          ),
          taskRecord(
            id: 'september-ongoing',
            status: TaskStatus.ongoing,
            dueAt: instantOn(const AiDay(2026, 9, 20)),
          ),
        ],
        journals: <AiJournalRecord>[
          journalRecord('j1', const AiDay(2026, 9, 9)),
        ],
      );

      expect(data.task.month, const AiMonth(2026, 8));
      expect(data.task.closed, 1);
      expect(data.task.denominator, 1);
      expect(data.task.completionPercent, 100);

      expect(data.journal.month, const AiMonth(2026, 9));
      expect(data.journal.today, kToday);
      expect(data.journal.recordedDaysInMonth, 1);
      expect(data.journal.latestDay, const AiDay(2026, 9, 9));
    });

    test('同一任务重复关联只计一次，不重复放大分子分母', () {
      final AiObjectiveData data = computeAiObjectiveData(
        now: kNow,
        tasks: <AiTaskRecord>[
          taskRecord(
            id: 'duplicated',
            status: TaskStatus.closed,
            dueAt: instantOn(const AiDay(2026, 9, 3)),
          ),
          taskRecord(
            id: 'duplicated',
            status: TaskStatus.closed,
            dueAt: instantOn(const AiDay(2026, 9, 3)),
          ),
        ],
        journals: const <AiJournalRecord>[],
      );

      expect(data.task.dueInMonth, 1);
      expect(data.task.closed, 1);
      expect(data.task.denominator, 1);
      expect(data.task.completionPercent, 100);
    });

    test('空月份不取其他月份的截止任务补足', () {
      final AiObjectiveData data = computeAiObjectiveData(
        now: kNow,
        taskMonth: const AiMonth(2026, 7),
        tasks: <AiTaskRecord>[
          taskRecord(
            id: 'september',
            status: TaskStatus.closed,
            dueAt: instantOn(const AiDay(2026, 9, 3)),
          ),
        ],
        journals: <AiJournalRecord>[
          journalRecord('j1', const AiDay(2026, 9, 9)),
        ],
      );

      expect(data.task.month, const AiMonth(2026, 7));
      expect(data.task.dueInMonth, 0);
      expect(data.task.hasTasksDueInMonth, isFalse);
      expect(data.task.denominator, 0);
      expect(data.task.completionPercent, isNull);
      expect(data.journal.recordedDaysInMonth, 1);
    });
  });

  group('日志记录情况', () {
    test('同一天多条只算一天，本月天数与最近记录日期取真实值', () {
      final AiObjectiveData data = computeAiObjectiveData(
        now: kNow,
        tasks: const <AiTaskRecord>[],
        journals: <AiJournalRecord>[
          journalRecord('a', const AiDay(2026, 9, 2)),
          journalRecord('b', const AiDay(2026, 9, 2)),
          journalRecord('c', const AiDay(2026, 9, 9)),
          journalRecord('d', const AiDay(2026, 8, 30)),
        ],
      );

      expect(data.journal.recordedDaysInMonth, 2);
      expect(data.journal.totalRecordedDays, 3);
      expect(data.journal.latestDay, const AiDay(2026, 9, 9));
      expect(data.journal.daysInMonth, 30);
      expect(data.journal.hasAnyRecord, isTrue);
    });

    test('今天有记录时如实标记，否则不冒充已记录', () {
      final AiObjectiveData recorded = computeAiObjectiveData(
        now: kNow,
        tasks: const <AiTaskRecord>[],
        journals: <AiJournalRecord>[journalRecord('a', kToday)],
      );
      expect(recorded.journal.recordedToday, isTrue);

      final AiObjectiveData missing = computeAiObjectiveData(
        now: kNow,
        tasks: const <AiTaskRecord>[],
        journals: <AiJournalRecord>[
          journalRecord('a', const AiDay(2026, 9, 9)),
        ],
      );
      expect(missing.journal.recordedToday, isFalse);
    });

    test('完全没有日志时不产生任何编造的天数', () {
      final AiObjectiveData data = computeAiObjectiveData(
        now: kNow,
        tasks: const <AiTaskRecord>[],
        journals: const <AiJournalRecord>[],
      );

      expect(data.journal.recordedDaysInMonth, 0);
      expect(data.journal.totalRecordedDays, 0);
      expect(data.journal.latestDay, isNull);
      expect(data.journal.hasRecordInMonth, isFalse);
    });
  });
}
