import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../annotations/tag_labels.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/paper_ui.dart';
import 'calendar_controller.dart';
import 'calendar_date_math.dart';
import 'calendar_metrics.dart';
import 'calendar_models.dart';
import 'calendar_month_view.dart' show CalendarTaskMoveScope;
import 'calendar_period_transition.dart';
import 'calendar_repository.dart';
import 'calendar_status_strip.dart';
import 'calendar_week_time_layout.dart';

Widget _moveSource(BuildContext context, CalendarTask task, Widget child) {
  if (CalendarTaskMoveScope.maybeOf(context) == null) return child;
  return LongPressDraggable<CalendarTask>(
    data: task,
    dragAnchorStrategy: pointerDragAnchorStrategy,
    feedback: Material(
      child: Padding(padding: const EdgeInsets.all(8), child: Text(task.title)),
    ),
    child: child,
  );
}

/// 周视图 —— 固定七列日期轴 + 单一纵向二十四小时时间画布。
///
/// 契约（`frontend--field-calendar`）：
/// * 左侧显示 `00–23` 小时刻度，画布覆盖完整 24 小时，与右侧七个日期列及日期轴对齐；
/// * 任务按业务墙钟分钟定位，跨日按 `00:00` 切段；每个日期最多三列，
///   1/2/3 条全部直显，4 条以上前两列直显、第三列显示区间总数 `+n`；
/// * 同一任务的相邻直显区间合并为一个连续矩形，仅聚合或列位变化时切断；
/// * 日期轴固定，时间画布是正文唯一的纵向滚动；不横向滚动；
/// * 首次进入对齐 `07:00`，若本周裁剪后的可见片段更早，则对齐其顶部整点；
/// * 空 / 加载 / 失败仍铺开七列与 24 小时网格，状态叠加而不替换结构；
/// * 普通块内只显示任务名称，名称静态换行且末行省略；`+n` 块只显示计数与
///   活动任务色标；完整名称/状态/起止在语义、浮窗与详情中；
/// * 点普通任务块进入任务详情，点 `+n` 打开该段锚定浮窗，点日期列进入日视图。
typedef CalendarWeekDayDecorator = Widget Function(
  BuildContext context, {
  required DateTime day,
  required bool isToday,
  required bool isSelected,
});

class CalendarWeekView extends StatefulWidget {
  const CalendarWeekView({
    super.key,
    required this.weekStart,
    required this.today,
    required this.selectedDay,
    required this.layout,
    required this.phase,
    required this.failure,
    required this.truncated,
    required this.onRetry,
    required this.onOpenDay,
    required this.onOpenTask,
    this.onOpenDayTasks,
    this.dayDecorator,
    this.hasJournalDay,
    this.onOpenJournalDay,
    this.initialScrollMinute,
  });

  /// 周一（本周首日）。
  final DateTime weekStart;

  /// 业务今天。
  final DateTime today;

  /// 进入本周时所选的日期（形状标记）。
  final DateTime selectedDay;

  /// 时间网格纯布局（逐日片段、并排、初始滚动）。
  final WeekTimeLayout layout;

  final CalendarPagePhase phase;
  final CalendarFailure? failure;
  final bool truncated;
  final VoidCallback onRetry;

  /// 点日期列 / 日期轴 → 该日的日视图。
  final ValueChanged<DateTime> onOpenDay;

  /// 点任务块 → 任务完整详情。
  final ValueChanged<String> onOpenTask;

  /// 全天带 `+n`：目标页打开该日简单任务列表；null 保持进入日视图。
  final ValueChanged<DateTime>? onOpenDayTasks;

  /// 目标页周日期轴的共享 marker 装饰；null 保持本人 butter 日期轴。
  final CalendarWeekDayDecorator? dayDecorator;

  final bool Function(DateTime day)? hasJournalDay;

  /// 点有日志的日号：目标页优先打开全文；有动作时不再把日号交给日视图。
  final ValueChanged<DateTime>? onOpenJournalDay;

  /// 目标详情固定周窗的初始分钟；null 保持本人 07:00/首个任务定位。
  final int? initialScrollMinute;

  @override
  State<CalendarWeekView> createState() => CalendarWeekViewState();
}

class CalendarWeekViewState extends State<CalendarWeekView> {
  final ScrollController _scroll = ScrollController();

  /// 首次进入时先给缺省 07:00；本周首个就绪布局到达后再按可见片段校正一次。
  bool _defaultPositioned = false;
  bool _initialApplied = false;
  bool _jumpScheduled = false;

  @override
  void initState() {
    super.initState();
    _scheduleInitialPosition();
  }

  @override
  void didUpdateWidget(CalendarWeekView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!AppDate.isSameDay(oldWidget.weekStart, widget.weekStart)) {
      _defaultPositioned = false;
      _initialApplied = false;
    }
    _scheduleInitialPosition();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _scheduleInitialPosition() {
    if (_defaultPositioned && _initialApplied) return;
    if (_jumpScheduled) return;
    _jumpScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _jumpScheduled = false;
      if (!mounted || !_scroll.hasClients) return;

      if (!_defaultPositioned) {
        _defaultPositioned = true;
        _jumpToMinute(
          widget.initialScrollMinute ??
              WeekTimeLayout.defaultInitialScrollMinute,
        );
      }
      // 首个“就绪”布局（含空周）才算初始数据；刷新或分页不再跳回。
      if (!_initialApplied && widget.phase == CalendarPagePhase.ready) {
        _initialApplied = true;
        _jumpToMinute(
          widget.initialScrollMinute ?? widget.layout.initialScrollMinute,
        );
      }
    });
  }

  void _jumpToMinute(int minute) {
    if (!_scroll.hasClients) return;
    final double hourHeight = CalendarMetrics.weekHourHeight(context);
    final double target = minute / 60 * hourHeight;
    final double max = _scroll.position.maxScrollExtent;
    if (max <= 0 && target > 0) {
      // 首帧滚动视图刚建立时内容尺寸可能尚未就绪；下一帧再对齐，避免停在 00:00。
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_scroll.hasClients) return;
        _scroll.jumpTo(
          target.clamp(0.0, _scroll.position.maxScrollExtent).toDouble(),
        );
      });
      return;
    }
    _scroll.jumpTo(target.clamp(0.0, max).toDouble());
  }

  @override
  Widget build(BuildContext context) {
    final List<DateTime> days = CalendarDateMath.weekDays(widget.weekStart);
    final bool showEmpty = widget.phase == CalendarPagePhase.ready;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _WeekAxis(
          days: days,
          today: widget.today,
          selectedDay: widget.selectedDay,
          onOpenDay: widget.onOpenDay,
          dayDecorator: widget.dayDecorator,
          hasJournalDay: widget.hasJournalDay,
          onOpenJournalDay: widget.onOpenJournalDay,
        ),
        if (widget.layout.allDaySegments.isNotEmpty)
          _WeekAllDayBand(
            days: days,
            layout: widget.layout,
            onOpenDay: widget.onOpenDay,
            onOpenTask: widget.onOpenTask,
            onOpenDayTasks: widget.onOpenDayTasks,
          ),
        Expanded(
          child: Stack(
            children: <Widget>[
              Positioned.fill(
                child: _WeekTimeline(
                  days: days,
                  layout: widget.layout,
                  showEmpty: showEmpty,
                  scrollController: _scroll,
                  onOpenTask: widget.onOpenTask,
                  onOpenDay: widget.onOpenDay,
                ),
              ),
              Positioned(
                top: AppSpace.xs,
                left: AppSpace.xs,
                right: AppSpace.xs,
                child: CalendarStatusStrip(
                  phase: widget.phase,
                  failure: widget.failure,
                  truncated: widget.truncated,
                  loadingLabel: '正在读取本周任务…',
                  refreshingLabel: '正在刷新本周任务…',
                  onRetry: widget.onRetry,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// 周范围页眉内容：完整 `YYYY.MM.DD—YYYY.MM.DD`，跨年仍保留四位年份。
///
/// 由 `FieldCalendarPage` 作为真实 `PageHeader.contextWidget` 承载，正文不再
/// 重复周范围日期栏；完整星期保留在读屏语义与日视图表头中。
class CalendarWeekRange extends StatelessWidget {
  const CalendarWeekRange({super.key, required this.weekStart});

  /// 周一（本周首日）。
  final DateTime weekStart;

  @override
  Widget build(BuildContext context) {
    final AppTextStyles text = AppTheme.text(context);
    final List<DateTime> days = CalendarDateMath.weekDays(weekStart);
    final String start = AppDate.dayShort(days.first);
    final String end = AppDate.dayShort(days.last);
    final String semantics =
        '${AppDate.day(days.first)} 至 '
        '${AppDate.day(days.last)}';

    return Padding(
      padding: const EdgeInsets.only(left: AppSpace.xs),
      child: Semantics(
        header: true,
        label: semantics,
        child: CalendarPeriodHeaderText(
          text: '$start—$end',
          textKey: CalendarKeys.weekRange,
          style: text.body.copyWith(fontWeight: FontWeight.w600),
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }
}

/// 固定日期轴：左侧留出与时间标尺等宽的空档，右侧七个等宽日期列。
class _WeekAxis extends StatelessWidget {
  const _WeekAxis({
    required this.days,
    required this.today,
    required this.selectedDay,
    required this.onOpenDay,
    required this.dayDecorator,
    required this.hasJournalDay,
    required this.onOpenJournalDay,
  });

  final List<DateTime> days;
  final DateTime today;
  final DateTime selectedDay;
  final ValueChanged<DateTime> onOpenDay;
  final CalendarWeekDayDecorator? dayDecorator;
  final bool Function(DateTime day)? hasJournalDay;
  final ValueChanged<DateTime>? onOpenJournalDay;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);

    return DecoratedBox(
      key: CalendarKeys.weekAxis,
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: colors.hairline, width: AppStroke.hair),
        ),
      ),
      child: SizedBox(
        height: CalendarMetrics.weekAxisHeight(context),
        child: Row(
          children: <Widget>[
            SizedBox(width: CalendarMetrics.weekGutterWidth(context)),
            for (final DateTime day in days)
              Expanded(
                child: _WeekDayHeader(
                  day: day,
                  isToday: AppDate.isSameDay(day, today),
                  isSelected: AppDate.isSameDay(day, selectedDay),
                  onTap: () => onOpenDay(day),
                  dayDecorator: dayDecorator,
                  hasJournal: hasJournalDay?.call(day) ?? false,
                  onOpenJournalDay: onOpenJournalDay,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// 日期轴下方的固定「全天」区：连续整日任务横跨日期列，不随时间轴滚动。
class _WeekAllDayBand extends StatelessWidget {
  const _WeekAllDayBand({
    required this.days,
    required this.layout,
    required this.onOpenDay,
    required this.onOpenTask,
    required this.onOpenDayTasks,
  });

  final List<DateTime> days;
  final WeekTimeLayout layout;
  final ValueChanged<DateTime> onOpenDay;
  final ValueChanged<String> onOpenTask;
  final ValueChanged<DateTime>? onOpenDayTasks;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    final double gutter = CalendarMetrics.weekGutterWidth(context);
    final double leading = CalendarMetrics.weekHourLabelLeading(context);
    final double labelGap = CalendarMetrics.weekHourLabelGap(context);
    final double inset = CalendarMetrics.weekBarInset(context);
    final double rowHeight = CalendarMetrics.weekAllDayRowHeight(context);
    final double rowGap = CalendarMetrics.weekAllDayRowGap(context);
    final double padding = CalendarMetrics.weekAllDayBandPadding(context);
    final double countHeight = CalendarMetrics.weekAllDayCountHeight(context);
    final double height = CalendarMetrics.weekAllDayBandHeight(context);

    return SizedBox(
      key: CalendarKeys.weekAllDayBand,
      height: height,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(color: colors.hairline, width: AppStroke.hair),
          ),
        ),
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final double dayWidth = (constraints.maxWidth - gutter) / 7;
            // 横条只用一行，计数行在其下方：全天区共两行。
            final double countsTop =
                padding +
                CalendarMetrics.weekAllDayVisibleLaneCount *
                    (rowHeight + rowGap) -
                rowGap;
            return DragTarget<CalendarTask>(
              onWillAcceptWithDetails: (_) =>
                  CalendarTaskMoveScope.maybeOf(context) != null,
              onAcceptWithDetails: (details) {
                final box = context.findRenderObject() as RenderBox;
                final x = box.globalToLocal(details.offset).dx;
                if (x < gutter || x >= gutter + dayWidth * days.length) return;
                CalendarTaskMoveScope.maybeOf(context)?.onMove(
                  details.data,
                  days[((x - gutter) / dayWidth).floor()],
                );
              },
              builder: (context, candidates, rejected) => Stack(
                clipBehavior: Clip.hardEdge,
                children: <Widget>[
                  // 空白处仍可点日期进入日视图；任务横条绘制在它上层。
                  for (int index = 0; index < days.length; index++)
                    Positioned(
                      left: gutter + index * dayWidth,
                      top: 0,
                      width: dayWidth,
                      height: height,
                      child: Semantics(
                        button: true,
                        label: '${AppDate.day(days[index])}，全天区',
                        hint: '进入这一天的日视图',
                        excludeSemantics: true,
                        child: GestureDetector(
                          key: CalendarKeys.weekAllDayColumn(days[index]),
                          behavior: HitTestBehavior.opaque,
                          onTap: () => onOpenDay(days[index]),
                          child: const SizedBox.expand(),
                        ),
                      ),
                    ),
                  Positioned(
                    left: leading,
                    top: padding,
                    width: math.max(0, gutter - leading - labelGap),
                    height: rowHeight,
                    child: IgnorePointer(
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: Text(
                          '全天',
                          maxLines: 1,
                          softWrap: false,
                          style: text.dense.copyWith(color: colors.inkMuted),
                        ),
                      ),
                    ),
                  ),
                  for (final WeekAllDaySegment segment in layout.allDaySegments)
                    if (segment.lane <
                        CalendarMetrics.weekAllDayVisibleLaneCount)
                      Positioned(
                        left: gutter + segment.startDayIndex * dayWidth + inset,
                        top: padding + segment.lane * (rowHeight + rowGap),
                        width: math.max(
                          1,
                          segment.dayCount * dayWidth - 2 * inset,
                        ),
                        height: rowHeight,
                        child: _WeekAllDayBar(
                          segment: segment,
                          onOpenTask: onOpenTask,
                        ),
                      ),
                  // 折叠提示只出现在计数行；连续多天折叠同样多的任务时合并成一个，
                  // 避免跨天任务在每天列下各挂一个看起来重复的 `+N`。
                  for (final (int dayIndex, int hidden) in _allDayCountBadges(
                    layout.allDayHiddenCounts,
                  ))
                    Positioned(
                      left: gutter + dayIndex * dayWidth,
                      top: countsTop,
                      width: dayWidth,
                      height: countHeight,
                      child: Semantics(
                        button: true,
                        label: '还有 $hidden 条全天任务，进入当天日视图',
                        hint: '打开这一天的完整任务列表',
                        excludeSemantics: true,
                        child: GestureDetector(
                          key: CalendarKeys.weekAllDayHiddenCount(
                            days[dayIndex],
                          ),
                          behavior: HitTestBehavior.opaque,
                          onTap: () =>
                              (onOpenDayTasks ?? onOpenDay)(days[dayIndex]),
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: Padding(
                              padding: const EdgeInsets.only(right: 4),
                              child: Text(
                                '+$hidden',
                                maxLines: 1,
                                softWrap: false,
                                style: text.dense.copyWith(
                                  color: colors.ink,
                                  fontSize:
                                      CalendarMetrics.weekOverlapMarkerFontSize,
                                  fontWeight: FontWeight.w600,
                                  height: 1,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  /// 折叠提示的落点：同一段连续日期里隐藏数量相同就只出一个，落在该段末尾
  /// 那天的列上；数量不同仍按天各出一个，避免把不同天数说成同一个数字。
  List<(int, int)> _allDayCountBadges(List<int> hiddenCounts) {
    final List<(int, int)> badges = <(int, int)>[];
    for (int index = 0; index < hiddenCounts.length; index++) {
      final int hidden = hiddenCounts[index];
      if (hidden <= 0) continue;
      int end = index;
      while (end + 1 < hiddenCounts.length && hiddenCounts[end + 1] == hidden) {
        end++;
      }
      badges.add((end, hidden));
      index = end;
    }
    return badges;
  }
}

/// 一条连续整日横条：无边框、无圆角的浅色矩形，只显示任务名称。
class _WeekAllDayBar extends StatelessWidget {
  const _WeekAllDayBar({required this.segment, required this.onOpenTask});

  final WeekAllDaySegment segment;
  final ValueChanged<String> onOpenTask;

  @override
  Widget build(BuildContext context) {
    final CalendarTask task = segment.task;
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    final Color fill = CalendarTaskTint.fill(context, task);
    final String semanticLabel =
        '${task.title}，状态${task.statusLabel}，全天，'
        '开始 ${CalendarWeekTimeLayout.wallClockLabel(task.start)}，'
        '截止 ${CalendarWeekTimeLayout.wallClockLabel(task.end)}'
        '${segment.continuesBefore ? '，从上一周延续' : ''}'
        '${segment.continuesAfter ? '，延续到下一周' : ''}';

    return Semantics(
      container: true,
      button: true,
      label: semanticLabel,
      hint: '打开任务详情',
      onTap: () => onOpenTask(task.id),
      excludeSemantics: true,
      child: _moveSource(
        context,
        task,
        GestureDetector(
          key: CalendarKeys.weekAllDayBar(task.id, segment.startDay),
          behavior: HitTestBehavior.opaque,
          onTap: () => onOpenTask(task.id),
          child: DecoratedBox(
            decoration: BoxDecoration(color: fill),
            child: ClipRect(
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 2,
                    ),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        task.title,
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        style: text.dense.copyWith(
                          color: colors.ink,
                          fontSize: CalendarMetrics.weekAllDayTitleFontSize,
                          height: 1.2,
                        ),
                      ),
                    ),
                  ),
                  if (segment.continuesBefore)
                    Positioned(
                      left: 0,
                      top: 0,
                      bottom: 0,
                      width: 2,
                      child: ColoredBox(color: colors.inkMuted),
                    ),
                  if (segment.continuesAfter)
                    Positioned(
                      right: 0,
                      top: 0,
                      bottom: 0,
                      width: 2,
                      child: ColoredBox(color: colors.inkMuted),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _WeekDayHeader extends StatelessWidget {
  const _WeekDayHeader({
    required this.day,
    required this.isToday,
    required this.isSelected,
    required this.onTap,
    required this.dayDecorator,
    required this.hasJournal,
    required this.onOpenJournalDay,
  });

  final DateTime day;
  final bool isToday;
  final bool isSelected;
  final VoidCallback onTap;
  final CalendarWeekDayDecorator? dayDecorator;
  final bool hasJournal;
  final ValueChanged<DateTime>? onOpenJournalDay;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    final VoidCallback? journalAction = hasJournal && onOpenJournalDay != null
        ? () => onOpenJournalDay!(day)
        : null;

    final String label = <String>[
      AppDate.day(day),
      if (isToday) '今天',
      if (isSelected) '所选日期',
      if (hasJournal) '已写日志',
    ].join('，');

    Widget dayNumber = dayDecorator == null
        ? Text(
            '${day.day}',
            textAlign: TextAlign.center,
            style: text.section.copyWith(
              color: isToday || isSelected ? colors.ink : colors.inkMuted,
              fontWeight: FontWeight.w600,
            ),
            maxLines: 1,
            softWrap: false,
          )
        : dayDecorator!(
            context,
            day: day,
            isToday: isToday,
            isSelected: isSelected,
          );

    if (journalAction != null) {
      dayNumber = Semantics(
        container: true,
        button: true,
        label: '打开 ${AppDate.day(day)} 的日志全文',
        onTap: journalAction,
        excludeSemantics: true,
        child: GestureDetector(
          key: CalendarKeys.weekDayJournal(day),
          behavior: HitTestBehavior.opaque,
          onTap: journalAction,
          child: dayNumber,
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 1, vertical: 2),
      child: Semantics(
        container: true,
        button: true,
        selected: isSelected,
        label: label,
        hint: journalAction == null ? '进入这一天的日视图' : '进入这一天的日视图；日志数字可打开全文',
        onTap: onTap,
        excludeSemantics: journalAction == null,
        child: GestureDetector(
          key: CalendarKeys.weekDayHeader(day),
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            decoration: BoxDecoration(
              color: dayDecorator == null && isToday ? colors.butter : null,
              borderRadius: AppRadius.fieldBorder,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                dayNumber,
                ExcludeSemantics(
                  child: Text(
                    AppDate.weekdayLabel(day.weekday),
                    textAlign: TextAlign.center,
                    style: text.dense.copyWith(
                      color: isToday || isSelected
                          ? colors.ink
                          : colors.inkMuted,
                    ),
                    maxLines: 1,
                    softWrap: false,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 时间画布：左刻度 + 七列网格 + 任务片段；唯一纵向滚动。
class _WeekTimeline extends StatelessWidget {
  const _WeekTimeline({
    required this.days,
    required this.layout,
    required this.showEmpty,
    required this.scrollController,
    required this.onOpenTask,
    required this.onOpenDay,
  });

  final List<DateTime> days;
  final WeekTimeLayout layout;
  final bool showEmpty;
  final ScrollController scrollController;
  final ValueChanged<String> onOpenTask;
  final ValueChanged<DateTime> onOpenDay;

  @override
  Widget build(BuildContext context) {
    final double hourHeight = CalendarMetrics.weekHourHeight(context);
    final double contentHeight = hourHeight * 24;

    return SizedBox(
      key: CalendarKeys.weekStack,
      child: Stack(
        children: <Widget>[
          Positioned.fill(
            child: SingleChildScrollView(
              key: CalendarKeys.weekTimeScroll,
              controller: scrollController,
              physics: const ClampingScrollPhysics(),
              child: SizedBox(
                key: CalendarKeys.weekTimeCanvas,
                height: contentHeight,
                child: _WeekTimeCanvas(
                  days: days,
                  layout: layout,
                  hourHeight: hourHeight,
                  onOpenTask: onOpenTask,
                  onOpenDay: onOpenDay,
                ),
              ),
            ),
          ),
          if (showEmpty && layout.isEmpty)
            Positioned.fill(
              child: IgnorePointer(
                child: Center(
                  child: PaperEmptyState(
                    key: CalendarKeys.weekEmpty,
                    glyph: PaperGlyph.calendar,
                    title: '这一周没有任务',
                    message: '点上方日期，查看这一天的日视图。',
                    compact: true,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _WeekTimeCanvas extends StatelessWidget {
  const _WeekTimeCanvas({
    required this.days,
    required this.layout,
    required this.hourHeight,
    required this.onOpenTask,
    required this.onOpenDay,
  });

  final List<DateTime> days;
  final WeekTimeLayout layout;
  final double hourHeight;
  final ValueChanged<String> onOpenTask;
  final ValueChanged<DateTime> onOpenDay;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final double gutter = CalendarMetrics.weekGutterWidth(context);
    final double inset = CalendarMetrics.weekBarInset(context);
    final double pixelsPerMinute = hourHeight / 60;
    final Set<String> firstSegmentOfTask = <String>{};

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double dayWidth =
            (constraints.maxWidth - gutter) / CalendarDateMath.daysPerWeek;

        Widget positioned(WeekRenderBlock block, Widget child) {
          final double columnWidth = dayWidth / block.columnCount;
          return Positioned(
            left:
                gutter +
                block.dayIndex * dayWidth +
                block.columnIndex * columnWidth +
                inset,
            top: block.visualStartMinute * pixelsPerMinute,
            width: math.max(1, columnWidth - 2 * inset),
            height: math.max(1, block.visualMinutes * pixelsPerMinute),
            child: child,
          );
        }

        final List<WeekTaskBlock> taskBlocks = <WeekTaskBlock>[
          for (final WeekRenderBlock block in layout.blocks)
            if (block is WeekTaskBlock && !block.zeroDuration) block,
        ];
        final List<WeekOverlapBlock> overlapBlocks = layout.overlapBlocks;
        final List<WeekTaskBlock> zeroBlocks = <WeekTaskBlock>[
          for (final WeekRenderBlock block in layout.blocks)
            if (block is WeekTaskBlock && block.zeroDuration) block,
        ];

        return DragTarget<CalendarTask>(
          onWillAcceptWithDetails: (_) =>
              CalendarTaskMoveScope.maybeOf(context) != null,
          onAcceptWithDetails: (details) {
            final box = context.findRenderObject() as RenderBox;
            final x = box.globalToLocal(details.offset).dx;
            if (x < gutter || x >= gutter + dayWidth * days.length) return;
            CalendarTaskMoveScope.maybeOf(context)
                ?.onMove(details.data, days[((x - gutter) / dayWidth).floor()]);
          },
          builder: (context, candidates, rejected) => Stack(
            clipBehavior: Clip.hardEdge,
            children: <Widget>[
              Positioned.fill(
                child: CustomPaint(
                  key: CalendarKeys.weekGrid,
                  painter: _WeekGridPainter(
                    columnLine: colors.hairline.withValues(
                      alpha: colors.hairline.a * 0.55,
                    ),
                    gutter: gutter,
                  ),
                ),
              ),
              // 日期列点击区：任务块在其上层，点任务块不会落到这里。
              for (int index = 0; index < days.length; index++)
                Positioned(
                  left: gutter + index * dayWidth,
                  top: 0,
                  width: dayWidth,
                  height: hourHeight * 24,
                  child: Semantics(
                    button: true,
                    label: AppDate.day(days[index]),
                    hint: '进入这一天的日视图',
                    child: GestureDetector(
                      key: CalendarKeys.weekDayColumn(days[index]),
                      behavior: HitTestBehavior.opaque,
                      onTap: () => onOpenDay(days[index]),
                      child: const SizedBox.expand(),
                    ),
                  ),
                ),
              Positioned(
                left: 0,
                top: 0,
                width: gutter,
                height: hourHeight * 24,
                child: _HourRuler(
                  hourHeight: hourHeight,
                  color: colors.inkMuted,
                ),
              ),
              for (final WeekTaskBlock block in taskBlocks)
                positioned(
                  block,
                  KeyedSubtree(
                    key: CalendarKeys.weekTaskPiece(
                      block.task.id,
                      block.day,
                      block.startMinute.round(),
                    ),
                    child: KeyedSubtree(
                      key: firstSegmentOfTask.add(block.task.id)
                          ? CalendarKeys.weekBar(block.task.id)
                          : null,
                      child: KeyedSubtree(
                        key: block.isFirstPiece
                            ? CalendarKeys.weekSegment(block.task.id, block.day)
                            : null,
                        child: _WeekTaskBlock(
                          block: block,
                          onOpenTask: onOpenTask,
                        ),
                      ),
                    ),
                  ),
                ),
              // 聚合块在普通块之后绘制，短任务的视觉最小矩形不会遮住 +n。
              for (final WeekOverlapBlock block in overlapBlocks)
                positioned(
                  block,
                  _WeekOverlapMarker(
                    key: CalendarKeys.weekOverlapBlock(
                      block.day,
                      block.startMinute.round(),
                    ),
                    block: block,
                    onOpenTask: onOpenTask,
                  ),
                ),
              // 零时长是点事实，不参与冲突；最后绘制以保持可点击/可聚焦。
              for (final WeekTaskBlock block in zeroBlocks)
                positioned(
                  block,
                  KeyedSubtree(
                    key: CalendarKeys.weekTaskPiece(
                      block.task.id,
                      block.day,
                      block.startMinute.round(),
                    ),
                    child: KeyedSubtree(
                      key: firstSegmentOfTask.add(block.task.id)
                          ? CalendarKeys.weekBar(block.task.id)
                          : null,
                      child: KeyedSubtree(
                        key: block.isFirstPiece
                            ? CalendarKeys.weekSegment(block.task.id, block.day)
                            : null,
                        child: _WeekTaskBlock(
                          block: block,
                          onOpenTask: onOpenTask,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// 左侧整点刻度：`00`–`23`，与横向小时线共用同一纵向坐标。
///
/// 可见文字只保留两位小时，为七列让宽；完整 `HH:00` 留在每个刻度的语义中。
class _HourRuler extends StatelessWidget {
  const _HourRuler({required this.hourHeight, required this.color});

  final double hourHeight;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final AppTextStyles text = AppTheme.text(context);
    final double gutter = CalendarMetrics.weekGutterWidth(context);
    final double leading = CalendarMetrics.weekHourLabelLeading(context);
    final double gap = CalendarMetrics.weekHourLabelGap(context);

    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: '小时刻度',
      child: Stack(
        key: CalendarKeys.weekHourRuler,
        children: <Widget>[
          for (int hour = 0; hour < 24; hour++)
            Positioned(
              top: hour * hourHeight,
              left: 0,
              width: gutter,
              height: hourHeight,
              child: Semantics(
                label: '${hour.toString().padLeft(2, '0')}:00',
                excludeSemantics: true,
                child: Padding(
                  padding: EdgeInsets.only(left: leading, right: gap),
                  child: Align(
                    alignment: Alignment.topRight,
                    child: Text(
                      hour.toString().padLeft(2, '0'),
                      maxLines: 1,
                      softWrap: false,
                      style: text.dense.copyWith(color: color),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// 一个全宽任务块：浅色矩形泳道块 + 静态换行名称，无边框、无圆角。
class _WeekTaskBlock extends StatelessWidget {
  const _WeekTaskBlock({required this.block, required this.onOpenTask});

  final WeekTaskBlock block;
  final ValueChanged<String> onOpenTask;

  @override
  Widget build(BuildContext context) {
    final CalendarTask task = block.task;
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    final Color fill = CalendarTaskTint.fill(context, task);
    final String semanticLabel =
        '${task.title}，状态${task.statusLabel}，'
        '开始 ${CalendarWeekTimeLayout.wallClockLabel(task.start)}，'
        '截止 ${CalendarWeekTimeLayout.wallClockLabel(task.end)}'
        '${block.zeroDuration ? '，零时长' : ''}'
        '${block.continuesBefore ? '，从上一周延续' : ''}'
        '${block.continuesAfter ? '，延续到下一周' : ''}';

    return Semantics(
      container: true,
      button: true,
      label: semanticLabel,
      hint: '打开任务详情',
      onTap: () => onOpenTask(task.id),
      excludeSemantics: true,
      child: _moveSource(
        context,
        task,
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => onOpenTask(task.id),
          child: DecoratedBox(
            // 参考图主体是浅色矩形块：只保留状态底色，不描边、不做圆角。
            decoration: BoxDecoration(color: fill),
            child: ClipRect(
              child: LayoutBuilder(
                builder: (BuildContext context, BoxConstraints constraints) {
                  final double width = constraints.maxWidth;
                  final TextStyle nameStyle = text.dense.copyWith(
                    color: colors.ink,
                    fontSize: CalendarMetrics.weekLaneTitleFontSize,
                    height: 1.25,
                  );
                  final double lineHeight =
                      MediaQuery.textScalerOf(context).scale(
                        nameStyle.fontSize ??
                            CalendarMetrics.weekLaneTitleFontSize,
                      ) *
                      (nameStyle.height ?? 1.25);
                  final double verticalPadding = math.min(
                    2,
                    math.max(0, (constraints.maxHeight - lineHeight) / 2),
                  );
                  final int maxLines = lineHeight <= 0
                      ? 0
                      : ((constraints.maxHeight - verticalPadding * 2) /
                                lineHeight)
                            .floor()
                            .clamp(0, 30);

                  // 续接只用 2dp 边缘条，名称在续接侧让 3dp；不再把 10dp
                  // 箭头塞进文本行。其余块只留 1dp 内边距，宽度全给名称。
                  final double leftPadding = block.continuesBefore ? 3.0 : 1.0;
                  final double rightPadding = block.continuesAfter ? 3.0 : 1.0;
                  final double textWidth = (width - leftPadding - rightPadding)
                      .clamp(0.0, double.infinity)
                      .toDouble();
                  final TextDirection direction = Directionality.of(context);
                  final TextScaler scaler = MediaQuery.textScalerOf(context);
                  double measure(String value) {
                    final TextPainter painter = TextPainter(
                      text: TextSpan(text: value, style: nameStyle),
                      textDirection: direction,
                      textScaler: scaler,
                      maxLines: 1,
                    )..layout();
                    final double measured = painter.width;
                    painter.dispose();
                    return measured;
                  }

                  final double glyphWidth = measure('国');
                  final double ellipsisWidth = measure('…');
                  final Widget name;
                  if (maxLines <= 0) {
                    name = const SizedBox.shrink();
                  } else if (textWidth >= glyphWidth) {
                    name = Text(
                      task.title,
                      style: nameStyle,
                      maxLines: maxLines,
                      overflow: TextOverflow.ellipsis,
                      softWrap: true,
                    );
                  } else {
                    // 放不下一个完整汉字时（三列以上极端重叠），不画被裁半个字，
                    // 改用静态省略/小标记；完整名称仍在语义和详情中。
                    name = _NarrowTaskName(
                      key: CalendarKeys.weekNarrowMarker(task.id, block.day),
                      style: nameStyle,
                      showEllipsis: textWidth >= ellipsisWidth,
                      color: colors.inkMuted,
                    );
                  }

                  return Stack(
                    fit: StackFit.expand,
                    children: <Widget>[
                      Padding(
                        padding: EdgeInsets.only(
                          left: leftPadding,
                          right: rightPadding,
                          top: verticalPadding,
                          bottom: verticalPadding,
                        ),
                        child: SizedBox(
                          width: textWidth,
                          child: Align(
                            alignment: Alignment.topLeft,
                            child: name,
                          ),
                        ),
                      ),
                      // 周边界续接贴在块边缘，不进入名称行，也不改变时间几何。
                      if (block.continuesBefore)
                        Positioned(
                          left: 0,
                          top: 0,
                          bottom: 0,
                          width: 2,
                          child: ColoredBox(color: colors.inkMuted),
                        ),
                      if (block.continuesAfter)
                        Positioned(
                          right: 0,
                          top: 0,
                          bottom: 0,
                          width: 2,
                          child: ColoredBox(color: colors.inkMuted),
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 第三列 `+n` 聚合块：中央计数 + 贴底逐任务标签色窄色标。
///
/// 只有 4 条以上活动任务才产生该块；点击打开锚定浮窗，浮窗关闭后焦点回到
/// 本块，滚动位置不重建。
class _WeekOverlapMarker extends StatefulWidget {
  const _WeekOverlapMarker({
    super.key,
    required this.block,
    required this.onOpenTask,
  });

  final WeekOverlapBlock block;
  final ValueChanged<String> onOpenTask;

  @override
  State<_WeekOverlapMarker> createState() => _WeekOverlapMarkerState();
}

class _WeekOverlapMarkerState extends State<_WeekOverlapMarker> {
  final FocusNode _focusNode = FocusNode(debugLabel: 'week-overlap-marker');
  bool _focused = false;

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _open(BuildContext context) async {
    _focusNode.requestFocus();
    final RenderBox? box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final Rect anchor = box.localToGlobal(Offset.zero) & box.size;
    final String? taskId = await showGeneralDialog<String>(
      context: context,
      barrierDismissible: true,
      barrierLabel: '关闭重叠任务列表',
      barrierColor: Colors.black.withValues(alpha: 0.04),
      transitionDuration: const Duration(milliseconds: 160),
      pageBuilder:
          (
            BuildContext dialogContext,
            Animation<double> animation,
            Animation<double> secondaryAnimation,
          ) => FadeTransition(
            opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
            child: _WeekOverlapPopoverHost(block: widget.block, anchor: anchor),
          ),
    );
    if (!mounted) return;
    _focusNode.requestFocus();
    if (taskId != null) widget.onOpenTask(taskId);
  }

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    final WeekOverlapBlock block = widget.block;
    final int startMinute = block.startMinute.round();
    final String label = '重叠任务，${block.timeRangeLabel}，${block.count} 条任务，打开列表';

    return FocusableActionDetector(
      focusNode: _focusNode,
      onShowFocusHighlight: (bool value) {
        if (_focused == value) return;
        setState(() => _focused = value);
      },
      shortcuts: const <ShortcutActivator, Intent>{
        SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
        SingleActivator(LogicalKeyboardKey.numpadEnter): ActivateIntent(),
        SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
      },
      actions: <Type, Action<Intent>>{
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (ActivateIntent intent) {
            _open(context);
            return null;
          },
        ),
      },
      child: Semantics(
        button: true,
        label: label,
        hint: '打开该时间段的任务列表',
        onTap: () => _open(context),
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _open(context),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: colors.inkMuted.withValues(alpha: 0.18),
              border: _focused
                  ? Border.all(color: colors.focus, width: AppStroke.strong)
                  : null,
            ),
            child: Stack(
              fit: StackFit.expand,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(1, 1, 1, 4),
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        block.countLabel,
                        maxLines: 1,
                        softWrap: false,
                        style: text.dense.copyWith(
                          color: colors.ink,
                          fontSize: CalendarMetrics.weekOverlapMarkerFontSize,
                          fontWeight: FontWeight.w600,
                          height: 1,
                        ),
                      ),
                    ),
                  ),
                ),
                // 色标贴底横排，不再占左侧整列宽度；条目再多也不挤掉 +n。
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: CalendarMetrics.weekOverlapTabThickness,
                  child: Row(
                    key: CalendarKeys.weekOverlapTabs(block.day, startMinute),
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      for (final WeekTimeSegment source in block.sources)
                        Expanded(
                          child: ColoredBox(
                            key: CalendarKeys.weekOverlapTab(
                              source.task.id,
                              block.day,
                              startMinute,
                            ),
                            color: CalendarTaskTint.accent(
                              context,
                              source.task,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 浮窗锚定布局：优先上方，空间不足放下方，最后在安全区内夹取。
class _WeekOverlapPopoverLayout extends SingleChildLayoutDelegate {
  const _WeekOverlapPopoverLayout({required this.anchor, required this.safe});

  final Rect anchor;
  final EdgeInsets safe;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final double maxWidth = math.max(
      1,
      math.min(360, constraints.maxWidth - safe.horizontal),
    );
    final double maxHeight = math.max(1, constraints.maxHeight - safe.vertical);
    return BoxConstraints(maxWidth: maxWidth, maxHeight: maxHeight);
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    const double gap = 8;
    double top = anchor.top - childSize.height - gap;
    if (top < safe.top) top = anchor.bottom + gap;
    if (top + childSize.height > size.height - safe.bottom) {
      top = size.height - safe.bottom - childSize.height;
    }
    if (top < safe.top) top = safe.top;

    double left = anchor.center.dx - childSize.width / 2;
    final double minLeft = safe.left;
    final double maxLeft = math.max(
      minLeft,
      size.width - safe.right - childSize.width,
    );
    left = left.clamp(minLeft, maxLeft);
    return Offset(left, top);
  }

  @override
  bool shouldRelayout(_WeekOverlapPopoverLayout oldDelegate) =>
      oldDelegate.anchor != anchor || oldDelegate.safe != safe;
}

class _WeekOverlapPopoverHost extends StatelessWidget {
  const _WeekOverlapPopoverHost({required this.block, required this.anchor});

  final WeekOverlapBlock block;
  final Rect anchor;

  @override
  Widget build(BuildContext context) {
    final MediaQueryData media = MediaQuery.of(context);
    final EdgeInsets safe = EdgeInsets.fromLTRB(
      math.max(12, media.padding.left),
      math.max(12, media.padding.top),
      math.max(12, media.padding.right),
      math.max(12, media.padding.bottom),
    );
    return Material(
      type: MaterialType.transparency,
      child: CustomSingleChildLayout(
        delegate: _WeekOverlapPopoverLayout(anchor: anchor, safe: safe),
        child: _WeekOverlapPopoverCard(
          block: block,
          onClose: () => Navigator.of(context).pop(),
          onSelect: (String taskId) => Navigator.of(context).pop(taskId),
        ),
      ),
    );
  }
}

class _WeekOverlapPopoverCard extends StatelessWidget {
  const _WeekOverlapPopoverCard({
    required this.block,
    required this.onClose,
    required this.onSelect,
  });

  final WeekOverlapBlock block;
  final VoidCallback onClose;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    final List<CalendarTask> tasks = block.tasks;

    return Material(
      key: CalendarKeys.weekOverlapPopover,
      color: colors.surface,
      elevation: 1,
      shadowColor: Colors.black.withValues(alpha: 0.14),
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.field),
        side: BorderSide(color: colors.hairline, width: AppStroke.hair),
      ),
      clipBehavior: Clip.antiAlias,
      child: Semantics(
        scopesRoute: true,
        namesRoute: true,
        explicitChildNodes: true,
        label: '重叠任务列表',
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          '${block.timeRangeLabel} · ${block.count} 条任务',
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.ellipsis,
                          style: text.dense.copyWith(
                            color: colors.ink,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    key: CalendarKeys.weekOverlapPopoverClose,
                    tooltip: '关闭',
                    autofocus: true,
                    onPressed: onClose,
                    icon: Column(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Icon(Icons.close, size: 16, color: colors.ink),
                        const SizedBox(height: 1),
                        MediaQuery.withClampedTextScaling(
                          maxScaleFactor: AppDims.iconLabelCompactMaxScale,
                          child: ExcludeSemantics(
                            child: Text(
                              '关闭',
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: text.iconLabel.copyWith(
                                fontSize: AppDims.iconLabelCompactSize,
                                color: colors.ink,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    constraints: const BoxConstraints.tightFor(
                      width: 48,
                      height: 48,
                    ),
                  ),
                ],
              ),
            ),
            Divider(
              height: 1,
              thickness: AppStroke.hair,
              color: colors.hairline,
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.symmetric(vertical: 4),
                children: <Widget>[
                  for (final CalendarTask task in tasks)
                    _WeekOverlapPopoverItem(
                      task: task,
                      onTap: () => onSelect(task.id),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WeekOverlapPopoverItem extends StatelessWidget {
  const _WeekOverlapPopoverItem({required this.task, required this.onTap});

  final CalendarTask task;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    final Color fill = CalendarTaskTint.fill(context, task);
    final String range = _taskRange(task);
    final List<String> semanticsParts = <String>[
      task.title,
      '开始 ${CalendarWeekTimeLayout.wallClockLabel(task.start)}',
      '截止 ${CalendarWeekTimeLayout.wallClockLabel(task.end)}',
      '状态${task.statusLabel}',
    ];
    final String? tagName = task.tagName?.trim();
    if (tagName != null && tagName.isNotEmpty) {
      semanticsParts.add('标签$tagName');
    }
    final String semantics = semanticsParts.join('，');

    return Semantics(
      button: true,
      label: semantics,
      hint: '打开任务详情',
      onTap: onTap,
      excludeSemantics: true,
      child: Material(
        key: CalendarKeys.weekOverlapPopoverItem(task.id),
        color: fill,
        surfaceTintColor: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          task.title,
                          softWrap: true,
                          style: text.body.copyWith(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            height: 1.3,
                            color: colors.ink,
                          ),
                        ),
                        TagLabels(tags: task.tags),
                        const SizedBox(height: 2),
                        Text(
                          '$range · ${task.statusLabel}',
                          style: text.dense.copyWith(
                            fontSize: 12,
                            color: colors.inkMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(Icons.chevron_right, size: 20, color: colors.inkMuted),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

String _taskRange(CalendarTask task) {
  String clock(DateTime value) =>
      '${value.hour.toString().padLeft(2, '0')}:'
      '${value.minute.toString().padLeft(2, '0')}';
  if (AppDate.isSameDay(task.start, task.end)) {
    return '${clock(task.start)}–${clock(task.end)}';
  }
  return '${AppDate.dayShort(task.start)} ${clock(task.start)}'
      '–${AppDate.dayShort(task.end)} ${clock(task.end)}';
}

/// 极窄重叠列的静态名称替代：能放下省略号就画 `…`，否则画一个小圆点。
///
/// 只承担可见标记，不进入语义；完整标题始终由任务块语义与详情提供。
class _NarrowTaskName extends StatelessWidget {
  const _NarrowTaskName({
    super.key,
    required this.style,
    required this.showEllipsis,
    required this.color,
  });

  final TextStyle style;
  final bool showEllipsis;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: showEllipsis
          ? Text(
              '…',
              style: style,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.clip,
            )
          : Container(
              width: 2,
              height: 2,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
    );
  }
}

/// 日期泳道分隔线；不画逐小时横线，时刻位置由左侧刻度与块本身表达。
class _WeekGridPainter extends CustomPainter {
  const _WeekGridPainter({required this.columnLine, required this.gutter});

  final Color columnLine;
  final double gutter;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    if (size.width <= gutter) return;

    final double dayWidth = (size.width - gutter) / 7;
    final Paint columnPaint = Paint()
      ..color = columnLine
      ..strokeWidth = AppStroke.hair
      ..style = PaintingStyle.stroke;
    // 只画左侧标尺边界与六条日内分隔线；最右边界交给屏幕边缘。
    for (int column = 0; column < 7; column++) {
      final double x = gutter + column * dayWidth;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), columnPaint);
    }
  }

  @override
  bool shouldRepaint(_WeekGridPainter oldDelegate) =>
      oldDelegate.columnLine != columnLine || oldDelegate.gutter != gutter;
}
