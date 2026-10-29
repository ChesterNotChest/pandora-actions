import 'package:flutter/foundation.dart';
import 'package:pandora_actions/core/ui/task_status.dart';

import 'ai_analysis_models.dart';
import 'completion_percent.dart' as completion;

import 'package:pandora_actions/core/time/business_time.dart';

import 'ai_month.dart';

/// 所选自然月的任务统计 —— 完成率口径完全来自 `backend--task`：
///
/// * 按**东八区自然月**统计，任务以结束（截止）时间归属月份；跨月后切换新月份，
///   不是滚动 30 天窗口；
/// * 只统计当前用户在 `backend--task-user` 中有效关联且可查看的任务；
/// * 分子 = 截止日在该月且已关闭的任务；
/// * 分母 = 截止日在该月且已进入执行阶段的任务，即**进行中 + 待关闭 + 已关闭**；
/// * 待审核与已驳回**同时**排除在分子与分母之外；
/// * 分母为零时没有可统计任务 —— [completionPercent] 为 `null`，页面显示
///   「暂无可统计任务」，绝不显示 `0%`。
@immutable
class AiTaskMonthStats {
  const AiTaskMonthStats({
    required this.month,
    required this.statusCounts,
    required this.dueInMonth,
    this.nearestOngoingDue,
  });

  /// 归属月份（用户所选东八自然月，默认当前月）。
  final AiMonth month;

  /// 所选月份截止的任务按状态计数（不重排业务顺序）。
  final Map<TaskStatus, int> statusCounts;

  /// 所选月份截止的任务总数（含五种状态）。
  final int dueInMonth;

  /// 所选月份内进行中任务中最近的截止时间，供「任务的时间」呈现。
  final DateTime? nearestOngoingDue;

  int countOf(TaskStatus status) => statusCounts[status] ?? 0;

  /// 分子：所选月份截止且已关闭的任务数。
  int get closed => countOf(TaskStatus.closed);

  /// 分母的一部分。
  int get ongoing => countOf(TaskStatus.ongoing);

  /// 不计入分子与分母，仅作为客观事实呈现。
  int get pendingReview => countOf(TaskStatus.pendingReview);

  /// 不计入分子与分母，仅作为客观事实呈现。
  int get rejected => countOf(TaskStatus.rejected);

  /// 分母 = 进行中 + 待关闭 + 已关闭。
  int get denominator => ongoing + countOf(TaskStatus.toBeClosed) + closed;

  /// 是否存在可统计的任务（分母 > 0）。
  bool get hasStatableTasks => denominator > 0;

  /// 完成率百分比；分母为 0 时为 `null`（不显示 `0%`）。
  int? get completionPercent =>
      completion.completionPercent(closed, denominator);

  /// 完成率比值；分母为 0 时为 `null`。
  double? get completionRatio => hasStatableTasks ? closed / denominator : null;

  /// 所选月份是否有任何截止任务（用于区分「该月暂无截止任务」）。
  bool get hasTasksDueInMonth => dueInMonth > 0;
}

/// 日志记录情况 —— 只统计「有没有记、记了几天、最近一条是哪天」，
/// 不读日志原文内容，也不改写原文（报告输入归 `backend--ai-report`）。
///
/// 日志统计始终使用**当前**东八自然月与真实今天，不随任务统计月份切换。
@immutable
class AiJournalStats {
  const AiJournalStats({
    required this.month,
    required this.today,
    required this.recordedDaysInMonth,
    required this.totalRecordedDays,
    this.latestDay,
  });

  /// 归属月份（当前东八自然月，独立于任务统计月份）。
  final AiMonth month;

  /// 今天（东八自然日）。
  final AiDay today;

  /// 本月已记录的东八自然日数（同一天多条只算一天 —— 每人每天一条）。
  final int recordedDaysInMonth;

  /// 读取范围内的记录天数合计。
  final int totalRecordedDays;

  /// 最近一条记录的日期。
  final AiDay? latestDay;

  int get daysInMonth => month.dayCount;

  bool get hasAnyRecord => totalRecordedDays > 0;

  bool get hasRecordInMonth => recordedDaysInMonth > 0;

  bool get recordedToday =>
      latestDay != null && latestDay!.compareTo(today) == 0;
}

/// 客观数据 —— 「任务的时间与状态」与「日志的记录情况」。
///
/// 全部由系统中的任务与日志记录计算得出，页面没有任何录入入口。
/// [task] 按所选任务统计月份归属，[journal] 始终按当前自然月与真实今天归属。
@immutable
class AiObjectiveData {
  const AiObjectiveData({required this.task, required this.journal});

  final AiTaskMonthStats task;
  final AiJournalStats journal;

  /// 是否完全没有任务与日志记录（用于区分「暂无可统计任务」与「已有一条都没有」）。
  bool get hasAnyRecord => journal.totalRecordedDays > 0 || task.dueInMonth > 0;
}

/// 由任务与日志记录计算客观数据。
///
/// [now] 决定日志的「当前自然月」与「今天」（东八区）；[taskMonth] 决定任务
/// 统计归属月份，缺省时使用 [now] 所属自然月。任务集合由调用方保证是本人
/// 有效关联且可查看的任务；本函数仍按任务 id 去重，避免重复关联重复计数。
///
/// 这是客观数据的唯一计算入口，页面不各算一套；统计口径的变化只改这里。
AiObjectiveData computeAiObjectiveData({
  required Iterable<AiTaskRecord> tasks,
  required Iterable<AiJournalRecord> journals,
  required DateTime now,
  AiMonth? taskMonth,
  BusinessTime? businessTime,
}) {
  final BusinessTime time = businessTime ?? BusinessTime.fromEnvironment();
  final AiMonth currentMonth = AiMonth.of(now, offset: time.offset);
  final AiMonth selectedMonth = taskMonth ?? currentMonth;
  final AiDay today = AiDay.of(now, offset: time.offset);

  final Map<TaskStatus, int> counts = <TaskStatus, int>{
    for (final TaskStatus status in TaskStatus.values) status: 0,
  };
  int dueInMonth = 0;
  DateTime? nearestOngoingDue;
  final Set<String> countedTaskIds = <String>{};

  for (final AiTaskRecord task in tasks) {
    // 同一任务对同一用户只应有一条有效关联；服务端已按关系去重，这里再兜底，
    // 避免重复条目把状态计数或完成率分子分母重复放大。
    if (!countedTaskIds.add(task.id)) continue;

    final DateTime? due = task.dueAt;
    // API 适配器已把任务时刻换算为业务墙钟，因此这里按组件归属月份。
    if (due == null || !selectedMonth.containsWall(due)) continue;

    dueInMonth++;
    counts[task.status] = (counts[task.status] ?? 0) + 1;
    if (task.status == TaskStatus.ongoing &&
        (nearestOngoingDue == null || due.isBefore(nearestOngoingDue))) {
      nearestOngoingDue = due;
    }
  }

  final Set<AiDay> recordedDays = <AiDay>{};
  for (final AiJournalRecord journal in journals) {
    recordedDays.add(journal.date);
  }
  int recordedInMonth = 0;
  AiDay? latestDay;
  for (final AiDay day in recordedDays) {
    if (currentMonth.containsDay(day)) recordedInMonth++;
    if (latestDay == null || day.compareTo(latestDay) > 0) latestDay = day;
  }

  return AiObjectiveData(
    task: AiTaskMonthStats(
      month: selectedMonth,
      statusCounts: Map<TaskStatus, int>.unmodifiable(counts),
      dueInMonth: dueInMonth,
      nearestOngoingDue: nearestOngoingDue,
    ),
    journal: AiJournalStats(
      month: currentMonth,
      today: today,
      recordedDaysInMonth: recordedInMonth,
      totalRecordedDays: recordedDays.length,
      latestDay: latestDay,
    ),
  );
}
