import 'package:flutter/material.dart';

import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import '../../annotations/tag_labels.dart';
import '../../task_detail/task_detail_models.dart';
import '../task_overview_repository.dart';
import 'task_table_tokens.dart';

/// 任务列表正文：飞书风格五列数据表，置顶操作在表格左侧的独立行首区。
///
/// 五列数据表与置顶操作区同处一条布局行：行高由该行的数据单元格与按钮共同决定，
/// 因此不同高度的任务行仍能逐行对齐。操作区不属于 [TaskTableColumn]，不画网格、
/// 不铺行底色，视觉上是数据表之外的一列动作，而不是第六个业务字段。
///
/// 表头与数据行按 [TaskTableColumn.values] 生成，列宽固定；可用宽度不足时整张表
/// 连同表头和操作区一起横向滚动，不压缩字段。只负责呈现，取数、筛选与分页仍在
/// 页面上，避免表格承担业务状态。
class TaskOverviewTable extends StatelessWidget {
  const TaskOverviewTable({
    super.key,
    required this.tasks,
    required this.onOpen,
    this.onPin,
    this.pinBusy = const {},
  });

  final List<OverviewTask> tasks;
  final ValueChanged<OverviewTask> onOpen;
  final ValueChanged<OverviewTask>? onPin;
  final Set<String> pinBusy;

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.colors(context);
    final BorderSide grid = BorderSide(
      color: TaskTableSkin.grid(colors),
      width: AppStroke.hair,
    );
    final bool hasPinRail = onPin != null;
    return CheerfulWorkFrame(
      child: SingleChildScrollView(
        key: const ValueKey('task-table-scroll'),
        scrollDirection: Axis.horizontal,
        primary: false,
        child: SizedBox(
          key: const ValueKey('task-table'),
          width:
              TaskTableColumn.totalWidth +
              (hasPinRail ? TaskTableSkin.pinRailWidth : 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _header(
                context: context,
                colors: colors,
                grid: grid,
                hasPinRail: hasPinRail,
              ),
              for (final OverviewTask task in tasks)
                _row(
                  context: context,
                  colors: colors,
                  grid: grid,
                  task: task,
                  hasPinRail: hasPinRail,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header({
    required BuildContext context,
    required AppColors colors,
    required BorderSide grid,
    required bool hasPinRail,
  }) {
    final bool rounded = CheerfulSkin.enabled(context);
    final bool headerIsOnlyRow = tasks.isEmpty;
    return _layoutRow(
      hasPinRail: hasPinRail,
      rail: const SizedBox.shrink(),
      data: _dataPanel(
        key: const ValueKey('task-data-head'),
        decoration: BoxDecoration(
          color: TaskTableSkin.headerFill(colors),
          borderRadius: rounded
              ? BorderRadius.vertical(
                  top: const Radius.circular(12),
                  bottom: headerIsOnlyRow
                      ? const Radius.circular(12)
                      : Radius.zero,
                )
              : null,
          border: Border(top: grid, left: grid, right: grid, bottom: grid),
        ),
        children: <Widget>[
          for (final TaskTableColumn column in TaskTableColumn.values)
            SizedBox(
              width: column.width,
              child: _cell(
                key: ValueKey('task-head-${column.name}'),
                grid: grid,
                divider: column != TaskTableColumn.values.last,
                minHeight: TaskTableSkin.headerMinHeight,
                child: Text(
                  column.label,
                  style: AppTheme.text(context).dense
                      .copyWith(fontWeight: FontWeight.w600, color: colors.ink),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _row({
    required BuildContext context,
    required AppColors colors,
    required BorderSide grid,
    required OverviewTask task,
    required bool hasPinRail,
  }) {
    final bool rounded =
        CheerfulSkin.enabled(context) && identical(task, tasks.last);
    final Color rowFill = TaskTableSkin.rowFill(
      colors,
      task.tags.isEmpty ? null : task.tags.first.hex,
    );
    final Color ink = AppColors.readableInk(rowFill, colors.ink);
    final Color mutedInk = AppColors.readableInk(rowFill, colors.inkMuted);
    return _layoutRow(
      hasPinRail: hasPinRail,
      rail: hasPinRail ? _pinRail(colors, task) : const SizedBox(),
      data: _dataPanel(
        key: ValueKey('task-data-${task.id}'),
        decoration: BoxDecoration(
          color: rowFill,
          borderRadius: rounded
              ? const BorderRadius.vertical(bottom: Radius.circular(12))
              : null,
          border: Border(left: grid, right: grid, bottom: grid),
        ),
        children: <Widget>[
          // 任务名称：标签在名字之前，点击进入完整详情。置顶动作已移到行首区。
          SizedBox(
            width: TaskTableColumn.name.width,
            child: _cell(
              key: ValueKey('task-cell-${task.id}-name'),
              grid: grid,
              divider: true,
              child: InkWell(
                key: ValueKey(task.id),
                onTap: () => onOpen(task),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    // 无标签时整段标签区不占位；负责人与详情读取失败仍保留明确提示。
                    if (task.tags.isNotEmpty) ...[
                      TagLabels(
                        tags: task.tags.take(2).toList(),
                        compact: true,
                        background: rowFill,
                      ),
                      if (task.tags.length > 2)
                        _more(context, task.tags.length - 2, '标签', mutedInk),
                      const SizedBox(height: TaskTableSkin.tagGap),
                    ],
                    Semantics(
                      button: true,
                      label: '查看任务详情',
                      child: Text(
                        task.name,
                        style: AppTheme.text(context).dense
                            .copyWith(color: ink, fontWeight: FontWeight.w600),
                      ),
                    ),
                    if (task.detailError != null)
                      Padding(
                        padding: const EdgeInsets.only(top: AppSpace.xxs),
                        child: Text(
                          '补充信息读取失败：${task.detailError}；可下拉刷新重试。',
                          style: AppTheme.text(context).dense
                              .copyWith(color: mutedInk),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          // 截止日期：应用统一日粒度格式，不新增斜杠或缺星期写法。
          SizedBox(
            width: TaskTableColumn.due.width,
            child: _cell(
              key: ValueKey('task-cell-${task.id}-due'),
              grid: grid,
              divider: true,
              child: Text(
                AppDate.day(task.deadline),
                style: AppTheme.text(context).dense.copyWith(color: mutedInk),
              ),
            ),
          ),
          // 完成情况：完整状态文字 + 统一状态胶囊，颜色不单独表意。
          SizedBox(
            width: TaskTableColumn.completion.width,
            child: _cell(
              key: ValueKey('task-cell-${task.id}-completion'),
              grid: grid,
              divider: true,
              child: TaskStatusChip(
                status: task.status,
                dense: true,
                compact: true,
              ),
            ),
          ),
          // 进度备注：任务详情正文，最多两行。
          SizedBox(
            width: TaskTableColumn.progress.width,
            child: _cell(
              key: ValueKey('task-cell-${task.id}-progress'),
              grid: grid,
              divider: true,
              child: task.detail == null
                  ? _muted(context, '读取未完成', mutedInk)
                  : task.progressNote.trim().isEmpty
                  ? _muted(context, '未填写', mutedInk)
                  : Text(
                      task.progressNote,
                      style: AppTheme.text(context).dense.copyWith(color: ink),
                      maxLines: TaskTableSkin.progressLines,
                      overflow: TextOverflow.ellipsis,
                    ),
            ),
          ),
          // 负责人：关联人的有效顺序，最多两个 + 余量。
          SizedBox(
            width: TaskTableColumn.owner.width,
            child: _cell(
              key: ValueKey('task-cell-${task.id}-owner'),
              grid: grid,
              divider: false,
              child: task.detail == null
                  ? _muted(context, '读取未完成', mutedInk)
                  : task.assignees.isEmpty
                  ? _muted(context, '未设置', mutedInk)
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        for (final TaskPerson person in task.assignees.take(2))
                          Text(
                            person.name,
                            style: AppTheme.text(context).dense
                                .copyWith(color: ink),
                          ),
                        if (task.assignees.length > 2)
                          _more(
                            context,
                            task.assignees.length - 2,
                            '负责人',
                            mutedInk,
                          ),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }

  /// 行首操作区：只显示空心/实心 pin 图形，状态由 Tooltip 与语义名称承担。
  Widget _pinRail(AppColors colors, OverviewTask task) {
    final bool busy = pinBusy.contains(task.id);
    final bool pinned = task.pinned;
    final String label = busy
        ? '保存中'
        : pinned
        ? '取消置顶'
        : '置顶';
    final VoidCallback? onPressed = busy ? null : () => onPin!(task);
    return Padding(
      padding: const EdgeInsets.only(right: TaskTableSkin.pinRailGap),
      child: Center(
        child: Tooltip(
          message: label,
          excludeFromSemantics: true,
          child: Semantics(
            label: label,
            button: true,
            enabled: !busy,
            container: true,
            excludeSemantics: true,
            onTap: onPressed,
            child: IconButton(
              key: ValueKey('task-pin-${task.id}'),
              onPressed: onPressed,
              icon: Icon(pinned ? Icons.push_pin : Icons.push_pin_outlined),
              iconSize: 20,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints.tightFor(
                width: TaskTableSkin.pinHitSize,
                height: TaskTableSkin.pinHitSize,
              ),
              style: IconButton.styleFrom(
                foregroundColor: pinned ? colors.ink : colors.inkMuted,
                disabledForegroundColor: colors.inkMuted.withValues(alpha: 0.4),
                backgroundColor: Colors.transparent,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ).copyWith(tapTargetSize: MaterialTapTargetSize.shrinkWrap),
            ),
          ),
        ),
      ),
    );
  }

  /// 把操作区与五列数据面板放进同一条布局行，由内在高度统一两边行高。
  Widget _layoutRow({
    required bool hasPinRail,
    required Widget rail,
    required Widget data,
  }) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (hasPinRail)
          SizedBox(width: TaskTableSkin.pinRailWidth, child: rail),
        data,
      ],
    ),
  );

  Widget _dataPanel({
    Key? key,
    required BoxDecoration decoration,
    required List<Widget> children,
  }) => SizedBox(
    width: TaskTableColumn.totalWidth,
    child: DecoratedBox(
      key: key,
      decoration: decoration,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    ),
  );

  Widget _cell({
    Key? key,
    required BorderSide grid,
    required Widget child,
    bool divider = true,
    double minHeight = TaskTableSkin.cellMinHeight,
  }) => Container(
    key: key,
    decoration: divider ? BoxDecoration(border: Border(right: grid)) : null,
    child: Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: TaskTableSkin.cellPaddingH,
        vertical: TaskTableSkin.cellPaddingV,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: minHeight),
        child: child,
      ),
    ),
  );

  Widget _muted(BuildContext context, String text, Color color) =>
      Text(text, style: AppTheme.text(context).dense.copyWith(color: color));

  Widget _more(BuildContext context, int count, String field, Color color) =>
      Padding(
        padding: const EdgeInsets.only(top: AppSpace.xxs),
        child: Semantics(
          label: '另有$count个$field，点击任务名字查看详情',
          child: Text(
            '+$count',
            style: AppTheme.text(context).dense.copyWith(color: color),
          ),
        ),
      );
}
