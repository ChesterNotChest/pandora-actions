import 'package:flutter/material.dart';

import '../annotations/tag_labels.dart';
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
/// * 任务项保留 D01 必要层级：名称、真实状态、开始/截止日期、创建人/关联者；
///   人员姓名缺失时如实显示缺失，不编造姓名；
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
    this.compact = false,
  });

  /// 目标详情固定卡内三行紧凑列表；默认保留本人原列表尺寸。
  final bool compact;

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
      compact: compact,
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
          // 正常空结果不是失败：不显示可见的「重试 / 重新读取」按钮。
          // 下拉刷新与读屏等价动作仍由外层 FieldPageFrame / PullToRefresh 提供。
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
    required this.compact,
  });

  final List<CalendarTask> tasks;
  final bool hasMore;
  final bool isLoadingMore;
  final CalendarFailure? failure;
  final ValueChanged<String> onOpenTask;
  final VoidCallback onRetry;
  final VoidCallback onLoadMore;
  final bool compact;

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
      padding: widget.compact
          ? const EdgeInsets.fromLTRB(8, 6, 8, 8)
          : const EdgeInsets.fromLTRB(
              AppSpace.fieldPage,
              AppSpace.sm,
              AppSpace.fieldPage,
              AppSpace.lg,
            ),
      itemCount: widget.tasks.length + 1,
      separatorBuilder: (BuildContext context, int index) =>
          SizedBox(height: widget.compact ? 4 : CalendarMetrics.dayCardGap),
      itemBuilder: (BuildContext context, int index) {
        if (index == widget.tasks.length) {
          return PaperListFooter(
            isLoading: widget.isLoadingMore,
            // 只把面向用户的说明交给底部提示，不把诊断细节呈现给用户。
            error: widget.failure?.userMessage,
            hasMore: widget.hasMore,
            onRetry: widget.onRetry,
          );
        }
        return _DayTaskCard(
          task: widget.tasks[index],
          onOpenTask: widget.onOpenTask,
          compact: widget.compact,
        );
      },
    );
  }
}

/// 一条该日任务：名称、状态、起止日期、创建人/关联者 + 详情入口。
///
/// 卡片随内容自然增高，标题最多两行静态省略，不压扁；人员信息缺什么就显示
/// 「未提供」，不用假姓名填充。
class _DayTaskCard extends StatelessWidget {
  const _DayTaskCard({
    required this.task,
    required this.onOpenTask,
    required this.compact,
  });

  final CalendarTask task;
  final ValueChanged<String> onOpenTask;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    final TaskStatus? status = task.status;
    final Color tagFill = colors.tagTint(task.tagColorHex);
    final Color ink = AppColors.readableInk(tagFill, colors.ink);
    final Color mutedInk = AppColors.readableInk(tagFill, colors.inkMuted);
    final Color dangerInk = AppColors.readableInk(tagFill, colors.danger);

    if (compact) {
      String two(int value) => value.toString().padLeft(2, '0');
      // 后端全天任务用次日 00:00 表示“截止到前一天”；界面按自然日区间
      // 显示最后一个已覆盖日，完整起止时刻仍保留在语义标签。
      DateTime displayEnd = task.end;
      if (task.endDay.isAfter(task.startDay) &&
          task.end.hour == 0 &&
          task.end.minute == 0 &&
          task.end.second == 0 &&
          task.end.millisecond == 0 &&
          task.end.microsecond == 0) {
        displayEnd = task.end.subtract(const Duration(microseconds: 1));
      }
      final bool sameDay = AppDate.isSameDay(
        task.startDay,
        AppDate.dateOnly(displayEnd),
      );
      final String timeLabel = sameDay
          ? '${two(task.start.hour)}:${two(task.start.minute)}'
                '–${two(task.end.hour)}:${two(task.end.minute)}'
          : '${task.startDay.month}.${task.startDay.day}'
                '–${displayEnd.month}.${displayEnd.day} · 跨天';
      return PaperCard(
        key: CalendarKeys.dayTaskItem(task.id),
        color: tagFill,
        onTap: () => onOpenTask(task.id),
        padding: EdgeInsets.zero,
        hairline: false,
        clip: true,
        semanticLabel:
            '${task.title}，状态${task.statusLabel}，'
            '开始 ${formatBusinessWallClock(task.start)}，'
            '截止 ${formatBusinessWallClock(task.end)}，打开任务详情',
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              Container(
                width: 3,
                height: 40,
                decoration: BoxDecoration(
                  color: tagFill,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            task.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.body.copyWith(
                              color: ink,
                              fontSize: 11,
                              height: 1.2,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (status != null) ...<Widget>[
                          const SizedBox(width: 4),
                          TaskStatusChip(
                            status: status,
                            dense: true,
                            compact: true,
                          ),
                        ] else ...<Widget>[
                          const SizedBox(width: 4),
                          Text(
                            task.statusLabel,
                            style: text.dense.copyWith(
                              color: dangerInk,
                              fontSize: 10,
                              height: 1,
                            ),
                          ),
                        ],
                        PaperIcon(
                          PaperGlyph.chevronRight,
                          size: 16,
                          color: mutedInk,
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      timeLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.dense.copyWith(
                        fontSize: 10,
                        height: 1,
                        color: mutedInk,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    return PaperCard(
      key: CalendarKeys.dayTaskItem(task.id),
      color: tagFill,
      onTap: () => onOpenTask(task.id),
      padding: EdgeInsets.zero,
      hairline: false,
      clip: true,
      semanticLabel:
          '${task.title}，状态${task.statusLabel}，'
          '开始 ${formatBusinessWallClock(task.start)}，'
          '截止 ${formatBusinessWallClock(task.end)}，打开任务详情',
      child: Stack(
        children: <Widget>[
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            width: 4,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: tagFill,
                borderRadius: const BorderRadius.horizontal(
                  left: Radius.circular(AppRadius.card),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(
                      // 日卡名称最多两行后省略；完整名称仍在语义与详情中。
                      child: Text(
                        task.title,
                        style: text.body.copyWith(
                          color: ink,
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: AppSpace.xs),
                    PaperIcon(
                      PaperGlyph.chevronRight,
                      size: AppIconSize.action,
                      color: mutedInk,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpace.xs),
                if (status != null)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TaskStatusChip(
                      status: status,
                      dense: true,
                      compact: true,
                    ),
                  )
                else
                  // 未知状态不伪装成四状态之一：形状 + 原文同时在场。
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      PaperIcon(
                        PaperGlyph.warning,
                        size: AppDims.denseSize,
                        color: dangerInk,
                      ),
                      const SizedBox(width: AppSpace.xxs),
                      Text(
                        task.statusLabel,
                        style: text.dense.copyWith(color: dangerInk),
                      ),
                    ],
                  ),
                const SizedBox(height: AppSpace.xs),
                TagLabels(tags: task.tags, background: tagFill),
                Text(
                  '开始 ${AppDate.day(task.startDay)}',
                  style: text.dense.copyWith(color: mutedInk),
                ),
                const SizedBox(height: 2),
                Text(
                  '截止 ${AppDate.day(task.endDay)}',
                  style: text.dense.copyWith(color: mutedInk),
                ),
                if ((task.creatorName ?? '').trim().isNotEmpty ||
                    task.assigneeNames.isNotEmpty ||
                    task.peopleLoaded ||
                    task.peopleReadFailed) ...<Widget>[
                  const SizedBox(height: 2),
                  Text(
                    <String>[
                      if ((task.creatorName ?? '').trim().isNotEmpty)
                        '创建人 ${task.creatorLabel}',
                      if (task.assigneeNames.isNotEmpty)
                        '关联者 ${task.assigneeLabel}'
                      else if (task.peopleLoaded && !task.peopleReadFailed)
                        '关联者 暂无',
                      if (task.peopleReadFailed) '人员信息暂不可用',
                    ].join(' · '),
                    style: text.dense.copyWith(color: mutedInk),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
