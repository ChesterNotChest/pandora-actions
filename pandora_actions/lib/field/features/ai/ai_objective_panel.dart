import 'package:flutter/material.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import 'ai_copy.dart';
import 'ai_format.dart';
import 'ai_keys.dart';
import 'ai_month.dart';
import 'ai_objective_stats.dart';

/// 客观数据区 —— 任务的时间与状态、以及日志的记录情况。
///
/// 只呈现读取结果与由它计算出的口径数字，页面没有任何录入、生成或写操作入口。
class AiObjectivePanel extends StatelessWidget {
  const AiObjectivePanel({super.key, required this.objective});

  final AiObjectiveData objective;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _TaskCard(stats: objective.task),
        const SizedBox(height: AppSpace.sm),
        _JournalCard(stats: objective.journal),
      ],
    );
  }
}

class _TaskCard extends StatelessWidget {
  const _TaskCard({required this.stats});

  final AiTaskMonthStats stats;

  @override
  Widget build(BuildContext context) {
    final AppTextStyles styles = AppTheme.text(context);
    final int? percent = stats.completionPercent;

    return PaperCard(
      key: AiKeys.objectiveTaskCard,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(AiCopy.taskCardTitle, style: styles.section),
          const SizedBox(height: AppSpace.sm),
          Text(AiCopy.completionRateLabel, style: styles.dense),
          const SizedBox(height: AppSpace.xxs),
          Text(
            // 分母为零时不显示 0%，而显示「暂无可统计任务」。
            percent == null ? AiCopy.noStatableTasks : '$percent%',
            key: AiKeys.completionRateValue,
            style: percent == null ? styles.section : styles.pageTitle,
          ),
          const SizedBox(height: AppSpace.xxs),
          Text(
            AiCopy.completionRateCaption(aiMonthLabel(stats.month)),
            style: styles.dense,
          ),
          const SizedBox(height: AppSpace.sm),
          Text(AiCopy.monthlyDueTitle, style: styles.nav),
          const SizedBox(height: AppSpace.xs),
          if (stats.hasTasksDueInMonth)
            Wrap(
              spacing: AppSpace.md,
              runSpacing: AppSpace.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                for (final TaskStatus status in TaskStatus.values)
                  _StatusCount(status: status, count: stats.countOf(status)),
              ],
            )
          else
            Text(AiCopy.monthlyDueEmpty, style: styles.dense),
          const SizedBox(height: AppSpace.sm),
          Text(AiCopy.nearestDueLabel, style: styles.nav),
          const SizedBox(height: AppSpace.xxs),
          Text(
            stats.nearestOngoingDue == null
                ? AiCopy.noOngoingDue
                : aiDayLabel(AiDay.of(stats.nearestOngoingDue!)),
            style: styles.body,
          ),
          const SizedBox(height: AppSpace.sm),
          Text(AiCopy.objectiveSourceCaption, style: styles.dense),
        ],
      ),
    );
  }
}

class _StatusCount extends StatelessWidget {
  const _StatusCount({required this.status, required this.count});

  final TaskStatus status;
  final int count;

  @override
  Widget build(BuildContext context) {
    final AppTextStyles styles = AppTheme.text(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        // 状态标签始终带完整状态名称：颜色不单独表意。
        TaskStatusChip(status: status),
        const SizedBox(width: AppSpace.iconText),
        Text('$count', key: AiKeys.statusCount(status), style: styles.body),
      ],
    );
  }
}

class _JournalCard extends StatelessWidget {
  const _JournalCard({required this.stats});

  final AiJournalStats stats;

  @override
  Widget build(BuildContext context) {
    final AppTextStyles styles = AppTheme.text(context);
    final AiDay? latest = stats.latestDay;

    return PaperCard(
      key: AiKeys.objectiveJournalCard,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(AiCopy.journalCardTitle, style: styles.section),
          const SizedBox(height: AppSpace.sm),
          Text(AiCopy.journalRecordedInMonthLabel, style: styles.dense),
          const SizedBox(height: AppSpace.xxs),
          Text(
            stats.hasRecordInMonth
                ? AiCopy.journalRecordedInMonth(stats.recordedDaysInMonth)
                : AiCopy.journalNoneInMonth,
            style: styles.section,
          ),
          const SizedBox(height: AppSpace.sm),
          Text(AiCopy.journalLatestLabel, style: styles.nav),
          const SizedBox(height: AppSpace.xxs),
          Text(
            latest == null ? AiCopy.journalNoneAtAll : aiDayLabel(latest),
            style: styles.body,
          ),
          const SizedBox(height: AppSpace.xs),
          Text(
            stats.recordedToday
                ? AiCopy.journalTodayRecorded
                : AiCopy.journalTodayMissing,
            style: styles.dense,
          ),
        ],
      ),
    );
  }
}
