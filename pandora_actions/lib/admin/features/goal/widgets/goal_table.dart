import 'package:flutter/material.dart';
import 'package:pandora_actions/admin/shell/admin_long_text.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';

import '../goal_models.dart';

/// 目标表格的列宽权重（目标池与归档页共用同一套列）。
///
/// `actions` 取 5：三个行内动作（加入配置 / 编辑 / 归档）在 1360 宽视口下
/// 仍需 ~145 逻辑像素，4 会被挤到横向溢出；动作区内部另有 Wrap 兜底，
/// 更窄的窗口换行而不裁切。
class GoalTableColumns {
  const GoalTableColumns._();

  static const int text = 5;
  static const int creator = 3;
  static const int editedAt = 3;
  static const int status = 2;
  static const int actions = 5;
}

/// 表头：目标原文 / 创建者 / 最近编辑时间 / 状态（+ 操作）。
///
/// 只呈现已确认字段：不出现期限、紧急度，也不出现任务的待审核、已驳回等状态。
class GoalTableHeaderRow extends StatelessWidget {
  const GoalTableHeaderRow({super.key, this.showActions = true});

  final bool showActions;

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.colors(context);
    final text = AppTheme.text(context);
    final style = text.nav.copyWith(color: colors.inkMuted);

    Widget cell(String label, int flex) => Expanded(
      flex: flex,
      child: Padding(
        padding: const EdgeInsets.only(right: AppSpace.sm),
        child: Text(label, style: style, maxLines: 1),
      ),
    );

    return Container(
      padding: const EdgeInsets.only(bottom: AppSpace.xxs),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: colors.ink, width: AppStroke.hair),
        ),
      ),
      child: Row(
        children: <Widget>[
          cell('目标原文', GoalTableColumns.text),
          cell('创建者', GoalTableColumns.creator),
          cell('最近编辑时间', GoalTableColumns.editedAt),
          cell('状态', GoalTableColumns.status),
          if (showActions) cell('操作', GoalTableColumns.actions),
        ],
      ),
    );
  }
}

/// 目标状态标签：只显示「进行中」「已归档」两态文字，不借用任务状态配色。
class GoalStatusLabel extends StatelessWidget {
  const GoalStatusLabel({super.key, required this.status});

  final GoalStatus status;

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.colors(context);
    final text = AppTheme.text(context);
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpace.xs,
          vertical: 2,
        ),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.chip),
          border: Border.all(color: colors.hairline, width: AppStroke.hair),
        ),
        child: Text(status.label, style: text.dense),
      ),
    );
  }
}

/// 一行目标：原文、创建者、最近编辑时间、状态，以及可选的操作区。
class GoalTableRow extends StatelessWidget {
  const GoalTableRow({
    super.key,
    required this.goal,
    required this.keyPrefix,
    this.actions,
    this.leading,
  });

  final AdminGoal goal;

  /// 供测试与集成断言使用的键前缀（如 `goal-pool`）。
  final String keyPrefix;

  /// 行内业务动作；归档页不传（只读，不提供任何写入口）。
  final Widget? actions;

  /// 行首附加区（如展示配置的序号）。
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.colors(context);
    final text = AppTheme.text(context);

    Widget cell(Widget child, int flex) => Expanded(
      flex: flex,
      child: Padding(
        padding: const EdgeInsets.only(right: AppSpace.sm),
        child: child,
      ),
    );

    return Container(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: colors.hairline, width: AppStroke.hair),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          ?leading,
          cell(
            AdminOverflowText(
              key: ValueKey<String>('$keyPrefix-text-${goal.id}'),
              text: goal.text,
              style: text.dense,
              semanticsLabel: '目标原文：${goal.text}',
            ),
            GoalTableColumns.text,
          ),
          cell(
            AdminOverflowText(
              key: ValueKey<String>('$keyPrefix-creator-${goal.id}'),
              text: goal.creatorName,
              style: text.dense,
              semanticsLabel: '创建者：${goal.creatorName}',
            ),
            GoalTableColumns.creator,
          ),
          cell(
            Text(
              AppDate.day(goal.lastEditedAt),
              style: text.dense,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            GoalTableColumns.editedAt,
          ),
          cell(GoalStatusLabel(status: goal.status), GoalTableColumns.status),
          if (actions != null)
            Expanded(
              flex: GoalTableColumns.actions,
              child: Align(alignment: Alignment.centerRight, child: actions),
            ),
        ],
      ),
    );
  }
}
