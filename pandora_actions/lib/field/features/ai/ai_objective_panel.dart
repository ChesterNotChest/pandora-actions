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
/// 任务卡的月份入口只切换任务统计与完成率；日志卡继续按当前自然月与真实今天呈现。
class AiObjectivePanel extends StatelessWidget {
  const AiObjectivePanel({
    super.key,
    required this.objective,
    required this.onPickMonth,
  });

  final AiObjectiveData objective;

  /// 打开任务统计月份选择控件；只影响任务卡，不触碰报告与日志。
  final VoidCallback onPickMonth;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _TaskCard(stats: objective.task, onPickMonth: onPickMonth),
        const SizedBox(height: AppSpace.sm),
        _JournalCard(stats: objective.journal),
      ],
    );
  }
}

class _TaskCard extends StatelessWidget {
  const _TaskCard({required this.stats, required this.onPickMonth});

  final AiTaskMonthStats stats;
  final VoidCallback onPickMonth;

  @override
  Widget build(BuildContext context) {
    final AppTextStyles styles = AppTheme.text(context);
    final int? percent = stats.completionPercent;

    return CheerfulPanel(
      style: CheerfulPanelStyle.aiTasks,
      child: PaperCard(
        key: AiKeys.objectiveTaskCard,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            CheerfulIllustratedRow(
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: CheerfulMarker(
                      child: Text(AiCopy.taskCardTitle, style: styles.section),
                    ),
                  ),
                  Tooltip(
                    message: AiCopy.monthSwitchHint,
                    child: PaperButton(
                      key: AiKeys.monthSwitch,
                      label: aiMonthLabel(stats.month),
                      icon: PaperGlyph.calendar,
                      semanticHint: AiCopy.monthSwitchHint,
                      variant: PaperButtonVariant.secondary,
                      height: 40,
                      onPressed: onPickMonth,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpace.sm),
            Text(AiCopy.completionRateLabel, style: styles.dense),
            const SizedBox(height: AppSpace.xxs),
            Text(
              // 分母为零时不显示 0%，而显示「暂无可统计任务」。
              percent == null ? AiCopy.noStatableTasks : '$percent%',
              key: AiKeys.completionRateValue,
              style: percent == null ? styles.section : styles.pageTitle,
            ),
            const SizedBox(height: AppSpace.sm),
            Text(AiCopy.monthlyDueTitle, style: styles.nav),
            const SizedBox(height: AppSpace.xs),
            if (stats.hasTasksDueInMonth)
              _StatusGrid(stats: stats)
            else
              Text(AiCopy.monthlyDueEmpty, style: styles.dense),
            const SizedBox(height: AppSpace.sm),
            Text(AiCopy.nearestDueLabel, style: styles.nav),
            const SizedBox(height: AppSpace.xxs),
            Text(
              stats.nearestOngoingDue == null
                  ? AiCopy.noOngoingDue
                  : aiDayLabel(AiDay.fromWall(stats.nearestOngoingDue!)),
              style: styles.body,
            ),
          ],
        ),
      ),
    );
  }
}

/// 本月截止任务的状态计数栅格。
///
/// 窄屏按两列等宽单元排列，末行不足时留空；宽屏显示所有状态单行排列。不再让
/// [Wrap] 依内容宽度自然折行，避免出现 3+1 的孤立行。
class _StatusGrid extends StatelessWidget {
  const _StatusGrid({required this.stats});

  final AiTaskMonthStats stats;

  /// 卡片内可用宽度达到此值时，所有状态改为一行排开。
  static const double _fourColumnMinWidth = 600;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final int columns = constraints.maxWidth >= _fourColumnMinWidth
            ? TaskStatus.values.length
            : 2;
        final int rowCount = (TaskStatus.values.length / columns).ceil();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            for (int row = 0; row < rowCount; row++) ...<Widget>[
              if (row > 0) const SizedBox(height: AppSpace.sm),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  for (int column = 0; column < columns; column++) ...<Widget>[
                    if (column > 0) const SizedBox(width: AppSpace.md),
                    Expanded(
                      child: row * columns + column < TaskStatus.values.length
                          ? _cell(row * columns + column)
                          : const SizedBox.shrink(),
                    ),
                  ],
                ],
              ),
            ],
          ],
        );
      },
    );
  }

  Widget _cell(int index) {
    final TaskStatus status = TaskStatus.values[index];
    return _StatusCount(
      key: AiKeys.statusCell(status),
      status: status,
      count: stats.countOf(status),
    );
  }
}

class _StatusCount extends StatelessWidget {
  const _StatusCount({super.key, required this.status, required this.count});

  final TaskStatus status;
  final int count;

  @override
  Widget build(BuildContext context) {
    final AppTextStyles styles = AppTheme.text(context);
    // 单元格等宽；标签与数字正常同处一行，极大计数在单元内整体换行，
    // 仍保留完整状态名与完整数字，不省略、不缩字号。
    return Wrap(
      spacing: AppSpace.iconText,
      runSpacing: AppSpace.xxs,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        // 状态标签始终带完整状态名称：颜色不单独表意。
        TaskStatusChip(status: status),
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

    return CheerfulPanel(
      style: CheerfulPanelStyle.aiJournal,
      child: PaperCard(
        key: AiKeys.objectiveJournalCard,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            CheerfulIllustratedRow(
              child: CheerfulMarker(
                child: Text(AiCopy.journalCardTitle, style: styles.section),
              ),
            ),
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
      ),
    );
  }
}
