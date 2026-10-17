import 'package:flutter/material.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/personal_top_tasks/personal_top_tasks_models.dart';
import 'package:pandora_actions/field/features/personal_top_tasks/widgets/personal_top_tasks_drag_handle.dart';

/// 名单中的一行：紧凑的「任务标题 + 状态」。
///
/// 复用既有紧凑列表呈现：信息卡片 [PaperCard]、状态标签 [TaskStatusChip]、
/// 放不下的单行标题用 [OverflowText]（自动滚动 + 按住左右拖动 + 点按进详情，
/// 由公共控件按滑动阈值区分点击与拖动，不截断）。编辑模式只在两侧增加本规格
/// 已定义的控件：左侧三横线把手、右侧圆形 X；只读名单不渲染这两个控件。
class PersonalTopTaskRow extends StatelessWidget {
  const PersonalTopTaskRow({
    super.key,
    required this.task,
    required this.onOpenDetail,
    this.editing = false,
    this.dragIndex = 0,
    this.dragEnabled = false,
    this.onRemove,
    this.onMoveUp,
    this.onMoveDown,
  });

  final PersonalTopTaskSummary task;

  /// 点击标题进入该任务的既有完整详情页。
  final VoidCallback onOpenDetail;

  /// 是否处于编辑模式（决定是否显示把手与叉号）。
  final bool editing;

  final int dragIndex;

  /// 布局是否已完成、可以开始拖动（见 `PersonalTopTasksController.isDragArmed`）。
  final bool dragEnabled;

  /// 圆形 X：只把该条从本人名单移出（不删除任务与业务关联）。
  final VoidCallback? onRemove;

  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;

  @override
  Widget build(BuildContext context) {
    final AppTextStyles text = AppTheme.text(context);
    final List<Widget> children = <Widget>[
      if (editing) ...<Widget>[
        PersonalTopTasksDragHandle(
          taskId: task.taskId,
          title: task.title,
          index: dragIndex,
          enabled: dragEnabled,
          onMoveUp: onMoveUp,
          onMoveDown: onMoveDown,
        ),
        const SizedBox(width: AppSpace.xxs),
      ],
      Expanded(
        child: MergeSemantics(
          child: Row(
            children: <Widget>[
              Expanded(
                child: OverflowText(
                  task.title,
                  key: Key('personal-top-tasks-title-${task.taskId}'),
                  style: text.body,
                  onTap: onOpenDetail,
                  semanticsLabel: '${task.title}；进入完整详情',
                ),
              ),
              const SizedBox(width: AppSpace.xs),
              PersonalTopTaskStatusLabel(task: task),
            ],
          ),
        ),
      ),
      if (editing) ...<Widget>[
        const SizedBox(width: AppSpace.xxs),
        PaperIconButton(
          key: Key('personal-top-tasks-remove-${task.taskId}'),
          // `remove` 是「圆形 X」：图标控件，不套用文字按钮的胶囊外形。
          glyph: PaperGlyph.remove,
          semanticLabel: '从个人十大任务移出：${task.title}',
          tooltip: '从个人十大任务移出（只取消本人展示，不删除任务与关联）',
          onPressed: onRemove,
        ),
      ],
    ];
    return PaperCard(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.sm,
        vertical: AppSpace.xxs,
      ),
      child: Row(children: children),
    );
  }
}

/// 状态：识别到四状态用统一状态标签；未识别时按原文显示，并明确写出「未识别」。
///
/// 名单行与候选行共用它，保证同一条任务在两处的状态表达一致。
class PersonalTopTaskStatusLabel extends StatelessWidget {
  const PersonalTopTaskStatusLabel({super.key, required this.task});

  final PersonalTopTaskSummary task;

  @override
  Widget build(BuildContext context) {
    final TaskStatus? status = task.status;
    if (status != null) {
      return TaskStatusChip(status: status, compact: true);
    }
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    return Semantics(
      label: task.statusSemanticLabel,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.paper,
          borderRadius: AppRadius.chipBorder,
          border: Border.all(color: colors.hairline, width: AppStroke.hair),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpace.xs,
            vertical: AppSpace.xxs,
          ),
          child: Text(task.displayStatusLabel, style: text.dense),
        ),
      ),
    );
  }
}
