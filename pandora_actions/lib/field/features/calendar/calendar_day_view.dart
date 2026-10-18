import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/paper_ui.dart';
import 'calendar_controller.dart';
import 'calendar_metrics.dart';
import 'calendar_models.dart';
import 'calendar_repository.dart';

/// 日视图 —— 只呈现**所选日期**的任务，并延续分页到覆盖该日完整任务。
///
/// 契约（`frontend--field-calendar`）：
/// * 按任务日期归属筛选：不混入其它日期的任务，也不把日志作为内容；
/// * 多于一屏时按 design-language 的分页合同继续加载，直到该日全部任务可达，
///   不以首屏或一句计数代替；末页由后端 `hasMore == false` 显式给出；
/// * 没有任务时呈现空状态，不用其它日期任务或占位条目填充；
/// * 点击任务项进入该任务完整详情页。
class CalendarDayView extends StatelessWidget {
  const CalendarDayView({
    super.key,
    required this.tasks,
    required this.hasMore,
    required this.isLoadingMore,
    required this.failure,
    required this.phase,
    required this.isEmpty,
    required this.onOpenTask,
    required this.onRetry,
    required this.onLoadMore,
  });

  /// 已加载的该日任务（按 `backend--task` 口径排序）。
  final List<CalendarTask> tasks;

  final bool hasMore;
  final bool isLoadingMore;

  /// 首页失败或下一页失败；下一页失败时已加载内容保留。
  final CalendarFailure? failure;

  final CalendarPagePhase phase;

  /// 该日确实没有任务（空状态，而不是失败或加载中）。
  final bool isEmpty;

  final ValueChanged<String> onOpenTask;
  final VoidCallback onRetry;
  final VoidCallback onLoadMore;

  @override
  Widget build(BuildContext context) {
    if (tasks.isEmpty) {
      // 没有已加载内容时，按真实状态呈现：读取中 / 失败 / 权限不足 / 这一日为空。
      return _stateRegion();
    }
    return _DayTaskList(
      tasks: tasks,
      hasMore: hasMore,
      isLoadingMore: isLoadingMore,
      failure: failure,
      onOpenTask: onOpenTask,
      onRetry: onRetry,
      onLoadMore: onLoadMore,
    );
  }

  Widget _stateRegion() {
    switch (phase) {
      case CalendarPagePhase.denied:
        return AsyncRegion(
          phase: AsyncPhase.denied,
          deniedMessage: failure?.userMessage ?? '没有访问权限，无法查看这一天',
        );
      case CalendarPagePhase.failed:
        return AsyncRegion(
          phase: AsyncPhase.failed,
          errorTitle: '这一天的任务读取失败',
          // 面向用户的说明只讲现象与下一步，不讲实现细节（诊断原因在 failure.message）。
          errorMessage: failure?.userMessage ?? '任务暂时读不到，请稍后重试',
          onRetry: onRetry,
        );
      case CalendarPagePhase.idle:
      case CalendarPagePhase.loading:
        return const AsyncRegion(
          phase: AsyncPhase.loading,
          loadingLabel: '正在读取这一天的任务',
        );
      case CalendarPagePhase.refreshing:
      case CalendarPagePhase.ready:
        if (isEmpty) {
          // 空状态只说明「这一天没有任务」与下一步，不再用占位条目或
          // 看起来像读取失败的「重新读取」按钮填充整屏。
          // 下拉刷新与读屏的等价刷新动作由外层 FieldPageFrame / PullToRefresh 提供。
          return const Padding(
            padding: EdgeInsets.all(AppSpace.lg),
            child: Center(
              child: PaperEmptyState(
                key: CalendarKeys.dayEmpty,
                glyph: PaperGlyph.calendar,
                title: '这一天没有任务',
                message: '下拉可刷新；其他日期请回到周视图查看。',
              ),
            ),
          );
        }
        return const AsyncRegion(
          phase: AsyncPhase.loading,
          loadingLabel: '正在读取这一天的任务',
        );
    }
  }
}

/// 该日任务列表：按视口可见需求加载下一页（末页由后端显式给出）。
class _DayTaskList extends StatefulWidget {
  const _DayTaskList({
    required this.tasks,
    required this.hasMore,
    required this.isLoadingMore,
    required this.failure,
    required this.onOpenTask,
    required this.onRetry,
    required this.onLoadMore,
  });

  final List<CalendarTask> tasks;
  final bool hasMore;
  final bool isLoadingMore;
  final CalendarFailure? failure;
  final ValueChanged<String> onOpenTask;
  final VoidCallback onRetry;
  final VoidCallback onLoadMore;

  @override
  State<_DayTaskList> createState() => _DayTaskListState();
}

class _DayTaskListState extends State<_DayTaskList> {
  /// 距已加载末尾多少像素内才请求下一页（与 design-language 的分页合同同档）。
  static const double _prefetchDistance = 400;

  final ScrollController _controller = ScrollController();

  /// 上一次已请求过的条目数：同一批数据只自动请求一次，避免空页造成的循环。
  int _requestedAtLength = -1;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_maybeLoadMore);
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeLoadMore());
  }

  @override
  void didUpdateWidget(_DayTaskList oldWidget) {
    super.didUpdateWidget(oldWidget);
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeLoadMore());
  }

  @override
  void dispose() {
    _controller.removeListener(_maybeLoadMore);
    _controller.dispose();
    super.dispose();
  }

  void _maybeLoadMore() {
    if (!mounted) return;
    if (!widget.hasMore || widget.isLoadingMore || widget.failure != null) {
      return;
    }
    if (!_controller.hasClients) return;
    if (_requestedAtLength == widget.tasks.length) return;
    final ScrollPosition position = _controller.position;
    // 只有已加载数据不足以覆盖可见范围（或已滚到末尾附近）才请求下一页。
    if (position.maxScrollExtent - position.pixels <= _prefetchDistance) {
      _requestedAtLength = widget.tasks.length;
      widget.onLoadMore();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      key: CalendarKeys.dayList,
      controller: _controller,
      padding: const EdgeInsets.fromLTRB(
        AppSpace.fieldPage,
        AppSpace.xs,
        AppSpace.fieldPage,
        AppSpace.lg,
      ),
      itemCount: widget.tasks.length + 1,
      separatorBuilder: (BuildContext context, int index) =>
          const SizedBox(height: CalendarMetrics.dayCardGap),
      itemBuilder: (BuildContext context, int index) {
        if (index == widget.tasks.length) {
          return PaperListFooter(
            isLoading: widget.isLoadingMore,
            // 只把面向用户的说明交给底部提示，不把诊断细节（接口/契约等）呈现给用户。
            error: widget.failure?.userMessage,
            hasMore: widget.hasMore,
            onRetry: widget.onRetry,
          );
        }
        return _DayTaskCard(
          task: widget.tasks[index],
          onOpenTask: widget.onOpenTask,
        );
      },
    );
  }
}

/// 一条该日任务：状态标签 + 单行名称（超出自动滚动/可拖动）+ 跨天起止（既有字段）。
class _DayTaskCard extends StatelessWidget {
  const _DayTaskCard({required this.task, required this.onOpenTask});

  final CalendarTask task;
  final ValueChanged<String> onOpenTask;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    final TaskStatus? status = task.status;

    return PaperCard(
      key: CalendarKeys.dayTaskItem(task.id),
      onTap: () => onOpenTask(task.id),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.sm,
        vertical: AppSpace.xs,
      ),
      semanticLabel: '${task.title}，状态${task.statusLabel}，打开任务详情',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: OverflowText(
                  task.title,
                  style: text.body,
                  onTap: () => onOpenTask(task.id),
                ),
              ),
              const SizedBox(width: AppSpace.xs),
              if (status != null)
                TaskStatusChip(status: status, dense: true)
              else
                // 未知状态不伪装成四状态之一：形状 + 原文同时在场。
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    PaperIcon(
                      PaperGlyph.warning,
                      size: AppDims.denseSize,
                      color: colors.danger,
                    ),
                    const SizedBox(width: AppSpace.xxs),
                    Text(
                      task.statusLabel,
                      style: text.dense.copyWith(color: colors.danger),
                    ),
                  ],
                ),
            ],
          ),
          if (task.spanDays > 1) ...<Widget>[
            const SizedBox(height: AppSpace.xxs),
            Text(
              '跨天任务：${AppDate.dayShort(task.startDay)} 至 '
              '${AppDate.dayShort(task.endDay)}',
              style: text.dense,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ],
      ),
    );
  }
}
