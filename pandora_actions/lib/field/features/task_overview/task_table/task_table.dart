import 'package:flutter/material.dart';

import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import '../../annotations/tag_labels.dart';
import '../../task_detail/task_detail_models.dart';
import '../task_overview_repository.dart';
import 'task_table_tokens.dart';

/// 任务列表正文：飞书风格五列数据表。
///
/// 表头与数据行按 [TaskTableColumn.values] 生成，列宽固定；可用宽度不足时整张表
/// 连同表头一起横向滚动，不压缩字段（名称、日期与负责人按列宽换行，进度备注
/// 两行省略）。只负责呈现，取数、筛选与分页仍在页面上，避免表格承担业务状态。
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
    return CheerfulWorkFrame(
      child: SingleChildScrollView(
        key: const ValueKey('task-table-scroll'),
        scrollDirection: Axis.horizontal,
        primary: false,
        child: SizedBox(
          width: TaskTableColumn.totalWidth,
          child: Table(
            key: const ValueKey('task-table'),
            columnWidths: TaskTableColumn.columnWidths,
            defaultVerticalAlignment: TableCellVerticalAlignment.top,
            border: TableBorder(
              borderRadius: CheerfulSkin.enabled(context)
                  ? BorderRadius.circular(12)
                  : BorderRadius.zero,
              top: grid,
              bottom: grid,
              left: grid,
              right: grid,
              horizontalInside: grid,
              verticalInside: grid,
            ),
            children: <TableRow>[
              _header(context, colors),
              for (final OverviewTask task in tasks)
                _row(context, colors, task),
            ],
          ),
        ),
      ),
    );
  }

  TableRow _header(BuildContext context, AppColors colors) => TableRow(
    decoration: BoxDecoration(
      color: TaskTableSkin.headerFill(colors),
      borderRadius: CheerfulSkin.enabled(context)
          ? const BorderRadius.vertical(top: Radius.circular(12))
          : null,
    ),
    children: <Widget>[
      for (final TaskTableColumn column in TaskTableColumn.values)
        _cell(
          key: ValueKey('task-head-${column.name}'),
          minHeight: TaskTableSkin.headerMinHeight,
          child: Text(
            column.label,
            style: AppTheme.text(context).dense
                .copyWith(fontWeight: FontWeight.w600, color: colors.ink),
          ),
        ),
    ],
  );

  TableRow _row(
    BuildContext context,
    AppColors colors,
    OverviewTask task,
  ) => TableRow(
    decoration: BoxDecoration(
      borderRadius: CheerfulSkin.enabled(context) && identical(task, tasks.last)
          ? const BorderRadius.vertical(bottom: Radius.circular(12))
          : null,
      color: TaskTableSkin.rowFill(
        colors,
        task.tags.isEmpty ? null : task.tags.first.hex,
      ),
    ),
    children: <Widget>[
      // 任务名称：标签在名字之前，点击进入完整详情。
      _cell(
        key: ValueKey('task-cell-${task.id}-name'),
        child: InkWell(
          key: ValueKey(task.id),
          onTap: () => onOpen(task),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (onPin != null)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    key: ValueKey('task-pin-${task.id}'),
                    onPressed: pinBusy.contains(task.id)
                        ? null
                        : () => onPin!(task),
                    icon: Icon(
                      task.pinned ? Icons.push_pin : Icons.push_pin_outlined,
                      size: 16,
                    ),
                    label: Text(
                      pinBusy.contains(task.id)
                          ? '保存中'
                          : task.pinned
                          ? '取消置顶'
                          : '置顶',
                    ),
                  ),
                ),
              // 无标签时整段标签区不占位；负责人与详情读取失败仍保留明确提示。
              if (task.tags.isNotEmpty) ...[
                TagLabels(tags: task.tags.take(2).toList(), compact: true),
                if (task.tags.length > 2)
                  _more(context, task.tags.length - 2, '标签'),
                const SizedBox(height: TaskTableSkin.tagGap),
              ],
              Semantics(
                button: true,
                label: '查看任务详情',
                child: Text(
                  task.name,
                  style: AppTheme.text(context).dense
                      .copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              if (task.detailError != null)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpace.xxs),
                  child: Text(
                    '补充信息读取失败：${task.detailError}；可下拉刷新重试。',
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ),
            ],
          ),
        ),
      ),
      // 截止日期：应用统一日粒度格式，不新增斜杠或缺星期写法。
      _cell(
        key: ValueKey('task-cell-${task.id}-due'),
        child: Text(
          AppDate.day(task.deadline),
          style: AppTheme.text(context).dense,
        ),
      ),
      // 完成情况：完整状态文字 + 统一状态胶囊，颜色不单独表意。
      _cell(
        key: ValueKey('task-cell-${task.id}-completion'),
        child: TaskStatusChip(status: task.status, dense: true, compact: true),
      ),
      // 进度备注：任务详情正文，最多两行。
      _cell(
        key: ValueKey('task-cell-${task.id}-progress'),
        child: task.detail == null
            ? _muted(context, '读取未完成')
            : task.progressNote.trim().isEmpty
            ? _muted(context, '未填写')
            : Text(
                task.progressNote,
                style: AppTheme.text(context).dense,
                maxLines: TaskTableSkin.progressLines,
                overflow: TextOverflow.ellipsis,
              ),
      ),
      // 负责人：关联人的有效顺序，最多两个 + 余量。
      _cell(
        key: ValueKey('task-cell-${task.id}-owner'),
        child: task.detail == null
            ? _muted(context, '读取未完成')
            : task.assignees.isEmpty
            ? _muted(context, '未设置')
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  for (final TaskPerson person in task.assignees.take(2))
                    Text(person.name, style: AppTheme.text(context).dense),
                  if (task.assignees.length > 2)
                    _more(context, task.assignees.length - 2, '负责人'),
                ],
              ),
      ),
    ],
  );

  Widget _cell({
    Key? key,
    required Widget child,
    double minHeight = TaskTableSkin.cellMinHeight,
  }) => Padding(
    key: key,
    padding: const EdgeInsets.symmetric(
      horizontal: TaskTableSkin.cellPaddingH,
      vertical: TaskTableSkin.cellPaddingV,
    ),
    child: ConstrainedBox(
      constraints: BoxConstraints(minHeight: minHeight),
      child: child,
    ),
  );

  Widget _muted(BuildContext context, String text) => Text(
    text,
    style: AppTheme.text(context).dense
        .copyWith(color: AppTheme.colors(context).inkMuted),
  );

  Widget _more(BuildContext context, int count, String field) => Padding(
    padding: const EdgeInsets.only(top: AppSpace.xxs),
    child: Semantics(
      label: '另有$count个$field，点击任务名字查看详情',
      child: Text(
        '+$count',
        style: AppTheme.text(context).dense
            .copyWith(color: AppTheme.colors(context).inkMuted),
      ),
    ),
  );
}
