import 'dart:async';

import 'package:flutter/material.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import 'admin_task_widgets.dart';
import 'task_failures.dart';
import 'task_list_controller.dart';
import 'task_models.dart';
import 'task_rules.dart';

/// 管理端任务列表区：状态筛选 + 关键字 + 新建 + 分页列表。
///
/// 列表按「先过滤后排序」呈现：筛选条件进入查询指纹，条目按 `backend--task`
/// 的已确认口径排序；行内动作按职位矩阵与状态约束启用，禁用时给出文字原因。
class AdminTaskListPanel extends StatefulWidget {
  const AdminTaskListPanel({
    super.key,
    required this.controller,
    required this.actor,
    required this.viewerId,
    required this.onCreate,
    required this.onEdit,
    required this.onOpenDetail,
    required this.onDelete,
    this.notice,
    this.failureMessage,
    this.isVisible = true,
  });

  final AdminTaskListController controller;
  final TaskActor? actor;

  /// 当前查看者标识：来源判定的两个事实之一。
  final String? viewerId;

  final VoidCallback onCreate;
  final void Function(TaskView task) onEdit;
  final void Function(String taskId) onOpenDetail;
  final void Function(TaskView task) onDelete;

  final String? notice;
  final String? failureMessage;
  final bool isVisible;

  @override
  State<AdminTaskListPanel> createState() => _AdminTaskListPanelState();
}

class _AdminTaskListPanelState extends State<AdminTaskListPanel> {
  late final TextEditingController _keyword;
  static const AdminTaskPolicy _policy = AdminTaskPolicy.instance;

  @override
  void initState() {
    super.initState();
    _keyword = TextEditingController(text: widget.controller.query.keyword);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(widget.controller.loadIfNeeded());
    });
  }

  @override
  void dispose() {
    _keyword.dispose();
    super.dispose();
  }

  String? get _createBlockReason =>
      assessTaskCreate(actor: widget.actor).blockedReason;

  String? _editBlockReason(TaskView task) =>
      taskRowEditBlockReason(widget.actor, task, policy: _policy);

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (BuildContext context, Widget? _) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _toolbar(context),
            if (widget.failureMessage != null) ...<Widget>[
              const SizedBox(height: AppSpace.xs),
              AdminNotice.error(widget.failureMessage!),
            ],
            if (widget.notice != null) ...<Widget>[
              const SizedBox(height: AppSpace.xs),
              AdminNotice.info(widget.notice!),
            ],
            const SizedBox(height: AppSpace.sm),
            Expanded(child: _body(context)),
          ],
        );
      },
    );
  }

  Widget _toolbar(BuildContext context) {
    final AdminTaskListController controller = widget.controller;

    final Widget actions = Wrap(
      spacing: AppSpace.xs,
      runSpacing: AppSpace.xs,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        AdminActionButton(
          label: '新建任务',
          icon: PaperGlyph.plus,
          onPressed: widget.onCreate,
          disabledReason: _createBlockReason,
          semanticHint: '创建一项新任务',
        ),
        AdminActionButton(
          label: '重新读取',
          icon: PaperGlyph.refreshHint,
          onPressed: () {
            unawaited(controller.reload());
          },
          semanticHint: '重新读取当前筛选条件的任务列表',
        ),
      ],
    );

    final Widget filters = Wrap(
      spacing: AppSpace.xs,
      runSpacing: AppSpace.xs,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        for (final TaskStatusFilter filter in TaskStatusFilter.values)
          AdminFilterChip(
            label: filter.label,
            selected: controller.query.status == filter,
            onSelected: () => controller.setStatusFilter(filter),
          ),
      ],
    );

    final Widget keywordField = PaperTextField(
      key: const Key('task-keyword'),
      label: '关键字',
      hintText: '任务名称 / 详情 / 创建者',
      controller: _keyword,
      textInputAction: TextInputAction.search,
      onFieldSubmitted: controller.setKeyword,
      helperText: '回车或点「查询」按关键字过滤',
    );

    final Widget queryButton = AdminActionButton(
      label: '查询',
      icon: PaperGlyph.search,
      onPressed: () => controller.setKeyword(_keyword.text),
    );

    final Widget? clearButton = controller.query.isEmptyQuery
        ? null
        : AdminActionButton(label: '清除筛选', onPressed: controller.clearFilters);

    // 1366、1.0 字号下所有控件可保持一行；1024 或 1.3 字号下按
    // 「动作 / 状态筛选 / 关键字查询」三行分组，避免 Wrap 把查询按钮和
    // 关键字拆到互不相邻的角落。只调整排版，不改变任何动作或筛选语义。
    final double textScale = MediaQuery.textScalerOf(context).scale(1);
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final bool compact = constraints.maxWidth < 960 * textScale;
        if (!compact) {
          return Wrap(
            spacing: AppSpace.xs,
            runSpacing: AppSpace.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              actions,
              filters,
              SizedBox(width: 260, child: keywordField),
              queryButton,
              ?clearButton,
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            actions,
            const SizedBox(height: AppSpace.xs),
            filters,
            const SizedBox(height: AppSpace.xs),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(child: keywordField),
                const SizedBox(width: AppSpace.xs),
                Padding(
                  padding: const EdgeInsets.only(top: AppSpace.md),
                  child: queryButton,
                ),
                if (clearButton != null) ...<Widget>[
                  const SizedBox(width: AppSpace.xs),
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpace.md),
                    child: clearButton,
                  ),
                ],
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _body(BuildContext context) {
    final AdminTaskListController controller = widget.controller;

    if (controller.phase != AsyncPhase.ready) {
      return AsyncRegion(
        phase: controller.phase,
        errorMessage: describeTaskError(controller.error),
        errorTitle: taskErrorTitle(controller.error),
        onRetry: () {
          unawaited(controller.retry());
        },
        emptyTitle: '当前筛选没有任务',
        emptyMessage: '可以调整状态筛选或关键字；管理端也可以直接新建任务。',
        emptyAction: AdminActionButton(
          label: '新建任务',
          icon: PaperGlyph.plus,
          onPressed: widget.onCreate,
          disabledReason: _createBlockReason,
        ),
        minHeight: 240,
        padding: const EdgeInsets.all(AppSpace.lg),
      );
    }

    return PagedListView<TaskView>(
      controller: controller.paged,
      padding: EdgeInsets.zero,
      isVisible: widget.isVisible,
      separatorBuilder: (BuildContext context, int index) =>
          const SizedBox(height: AppSpace.xs),
      footer: PaperListFooter(
        isLoading: controller.isLoadingNext,
        error: controller.error == null
            ? null
            : describeTaskError(controller.error),
        hasMore: controller.hasMore,
        onRetry: () {
          unawaited(controller.retry());
        },
      ),
      itemBuilder: (BuildContext context, TaskView task, int index) {
        final String? editReason = _editBlockReason(task);
        final bool canDelete = _policy.canDeleteTask(widget.actor, task);
        return AdminTaskRow(
          key: ValueKey<String>('task-row-${task.id}'),
          task: task,
          viewerId: widget.viewerId,
          onTap: () => widget.onOpenDetail(task.id),
          trailing: <Widget>[
            AdminActionButton(
              label: '详情',
              height: 36,
              onPressed: () => widget.onOpenDetail(task.id),
              semanticHint: '查看任务完整详情',
            ),
            AdminActionButton(
              label: '编辑',
              height: 36,
              onPressed: () => widget.onEdit(task),
              disabledReason: editReason,
              semanticHint: '修改任务内容',
            ),
            AdminActionButton(
              label: '删除',
              height: 36,
              danger: true,
              // 同步壳：删除会先弹确认对话，按钮不应在等待确认期间进入「提交中」
              // （否则页面一直有帧在动，且用户看到的进度与实际状态不符）。
              onPressed: () {
                widget.onDelete(task);
              },
              disabledReason: canDelete ? null : editReason,
              semanticHint: '逻辑删除该任务',
            ),
          ],
        );
      },
    );
  }
}
