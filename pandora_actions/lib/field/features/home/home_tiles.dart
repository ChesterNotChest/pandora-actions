/// 主页四格内的条目呈现。
///
/// 全部条目都**只读**：任务项点击进入完整详情页，日志摘要点击进入只读全文，
/// 目标只展示不提供编辑（本次不新增目标详情页）。页面内不就地展开、不弹窗、
/// 不出现编辑控件。
///
/// 单行文本一律用共用 [OverflowText]（自动滚动 + 按住拖动），任务着色一律用
/// [AppColors.taskTint] 与 [TaskStatusChip]：不复制配色、字号、圆角或第二套溢出实现。
library;

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/paper_ui.dart';
import 'home_models.dart';

/// 左上：一条公司目标（管理端配置的进行中目标，按配置顺序）。
class HomeGoalTile extends StatelessWidget {
  const HomeGoalTile({super.key, required this.goal});

  final HomeGoalSummary goal;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.xs,
        vertical: AppSpace.xs,
      ),
      decoration: BoxDecoration(
        color: colors.paper,
        borderRadius: AppRadius.chipBorder,
        border: Border.all(color: colors.hairline, width: AppStroke.hair),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          // 纯装饰的项目符号：目标没有状态色，也不靠颜色表意。
          Container(
            width: AppSpace.xxs + 2,
            height: AppSpace.xxs + 2,
            decoration: BoxDecoration(
              color: colors.inkMuted,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: AppSpace.iconText),
          Expanded(
            child: OverflowText(
              goal.text,
              style: text.dense.copyWith(color: colors.ink),
              // 目标只展示，本次不新增目标详情页：没有点击行为。
              autoScroll: true,
            ),
          ),
        ],
      ),
    );
  }
}

/// 右上与左下：一条任务摘要（名称 + 真实状态；点击进入完整详情）。
///
/// 两格共用同一呈现：右上按管理端配置，左下按系统排序的本人关联任务前十条。
class HomeTaskTile extends StatelessWidget {
  const HomeTaskTile({super.key, required this.task, required this.onOpen});

  final HomeTaskSummary task;

  /// 打开该任务的**完整详情页**（不在主页内展开）。
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);

    return Semantics(
      button: true,
      label: '${task.title}，${TaskColor.accessibleLabel(task.status)}',
      hint: '打开任务完整详情',
      child: Material(
        // 任务行的底色：低饱和半透明状态色，与日历、详情共用同一算法。
        color: colors.taskTint(task.status),
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.chipBorder,
          side: BorderSide(color: colors.hairline, width: AppStroke.hair),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onOpen,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpace.xs,
              vertical: AppSpace.xs,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                OverflowText(
                  task.title,
                  style: text.dense.copyWith(
                    color: colors.taskInk(task.status),
                    fontWeight: FontWeight.w600,
                  ),
                  onTap: onOpen,
                ),
                const SizedBox(height: AppSpace.xxs),
                Row(
                  children: <Widget>[
                    TaskStatusChip(
                      status: task.status,
                      compact: true,
                      dense: true,
                    ),
                    if (task.dueAt != null) ...<Widget>[
                      const SizedBox(width: AppSpace.xxs + 2),
                      Expanded(
                        child: OverflowText(
                          // 日粒度统一格式（含星期），超宽时条内可拖动查看。
                          AppDate.day(task.dueAt!),
                          style: text.dense,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 右下：一条本人日志摘要（业务日期 + 原文单行摘要）。
///
/// 摘要只读；点击进入日志页的只读全文（复用 `frontend--field-journal` 的视图），
/// 主页**不提供编辑**，也不覆盖日志页已有草稿。
class HomeJournalTile extends StatelessWidget {
  const HomeJournalTile({
    super.key,
    required this.journal,
    required this.onOpen,
  });

  final HomeJournalSummary journal;

  /// 打开该条日志的只读全文。
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);

    return Semantics(
      button: true,
      label: '${AppDate.day(journal.businessDate)}的日志摘要',
      hint: '打开日志全文（只读）',
      child: Material(
        color: colors.paper,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.chipBorder,
          side: BorderSide(color: colors.hairline, width: AppStroke.hair),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onOpen,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpace.xs,
              vertical: AppSpace.xs,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    PaperIcon(
                      PaperGlyph.journal,
                      size: AppIconSize.action,
                      color: colors.ink,
                    ),
                    const SizedBox(width: AppSpace.xxs + 2),
                    Expanded(
                      child: OverflowText(
                        AppDate.day(journal.businessDate),
                        style: text.dense.copyWith(color: colors.ink),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpace.xxs),
                OverflowText(journal.text, style: text.dense, onTap: onOpen),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
