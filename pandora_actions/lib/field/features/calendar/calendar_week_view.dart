import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/paper_ui.dart';
import 'calendar_controller.dart';
import 'calendar_date_math.dart';
import 'calendar_metrics.dart';
import 'calendar_models.dart';
import 'calendar_period_transition.dart';
import 'calendar_repository.dart';
import 'calendar_status_strip.dart';
import 'calendar_week_time_layout.dart';

/// 周视图 —— 固定七列日期轴 + 单一纵向二十四小时时间画布。
///
/// 契约（`frontend--field-calendar`）：
/// * 左侧 `00:00–24:00` 小时刻度，右侧七个等宽日期列，与上方日期轴逐列对齐；
/// * 任务按业务墙钟分钟定位，跨日按 `00:00` 切段，同日重叠按最终矩形并排；
/// * 日期轴固定，时间画布是正文唯一的纵向滚动；不横向滚动；
/// * 首次进入对齐 `07:00`，若本周裁剪后的可见片段更早，则对齐其顶部整点；
/// * 空 / 加载 / 失败仍铺开七列与 24 小时网格，状态叠加而不替换结构；
/// * 块内只显示任务名称，名称静态换行且末行省略；完整名称/状态/起止在语义中；
/// * 点任务块进入任务详情，点日期列进入该日日视图。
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
        _jumpToMinute(WeekTimeLayout.defaultInitialScrollMinute);
      }
      // 首个“就绪”布局（含空周）才算初始数据；刷新或分页不再跳回。
      if (!_initialApplied && widget.phase == CalendarPagePhase.ready) {
        _initialApplied = true;
        _jumpToMinute(widget.layout.initialScrollMinute);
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
        ),
        Expanded(
          child: Stack(
            children: <Widget>[
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: CalendarMetrics.weekContentPadding,
                  ),
                  child: _WeekTimeline(
                    days: days,
                    layout: widget.layout,
                    selectedDay: widget.selectedDay,
                    showEmpty: showEmpty,
                    scrollController: _scroll,
                    onOpenTask: widget.onOpenTask,
                    onOpenDay: widget.onOpenDay,
                  ),
                ),
              ),
              Positioned(
                top: AppSpace.xs,
                left: CalendarMetrics.weekContentPadding,
                right: CalendarMetrics.weekContentPadding,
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
  });

  final List<DateTime> days;
  final DateTime today;
  final DateTime selectedDay;
  final ValueChanged<DateTime> onOpenDay;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: CalendarMetrics.weekContentPadding,
      ),
      child: DecoratedBox(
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
                  ),
                ),
            ],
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
  });

  final DateTime day;
  final bool isToday;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);

    final String label = <String>[
      AppDate.day(day),
      if (isToday) '今天',
      if (isSelected) '所选日期',
    ].join('，');

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 1, vertical: 2),
      child: Semantics(
        container: true,
        button: true,
        selected: isSelected,
        label: label,
        hint: '进入这一天的日视图',
        excludeSemantics: true,
        child: GestureDetector(
          key: CalendarKeys.weekDayHeader(day),
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            decoration: BoxDecoration(
              color: isToday ? colors.butter : null,
              borderRadius: AppRadius.fieldBorder,
            ),
            foregroundDecoration: isSelected
                ? BoxDecoration(
                    borderRadius: AppRadius.fieldBorder,
                    border: Border.all(
                      color: colors.ink,
                      width: AppStroke.hair,
                    ),
                  )
                : null,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Text(
                  '${day.day}',
                  textAlign: TextAlign.center,
                  style: text.section.copyWith(
                    color: isToday || isSelected ? colors.ink : colors.inkMuted,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  softWrap: false,
                ),
                Text(
                  AppDate.weekdayLabel(day.weekday),
                  textAlign: TextAlign.center,
                  style: text.dense.copyWith(
                    color: isToday || isSelected ? colors.ink : colors.inkMuted,
                  ),
                  maxLines: 1,
                  softWrap: false,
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
    required this.selectedDay,
    required this.showEmpty,
    required this.scrollController,
    required this.onOpenTask,
    required this.onOpenDay,
  });

  final List<DateTime> days;
  final WeekTimeLayout layout;
  final DateTime selectedDay;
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
                  selectedDay: selectedDay,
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
    required this.selectedDay,
    required this.hourHeight,
    required this.onOpenTask,
    required this.onOpenDay,
  });

  final List<DateTime> days;
  final WeekTimeLayout layout;
  final DateTime selectedDay;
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

        return Stack(
          clipBehavior: Clip.hardEdge,
          children: <Widget>[
            Positioned.fill(
              child: CustomPaint(
                key: CalendarKeys.weekGrid,
                painter: _WeekGridPainter(
                  hourLine: colors.hairline,
                  columnLine: colors.hairline,
                  gutter: gutter,
                  hourHeight: hourHeight,
                ),
              ),
            ),
            if (days.any((DateTime day) => AppDate.isSameDay(day, selectedDay)))
              Positioned(
                left:
                    gutter +
                    days.indexWhere(
                          (DateTime day) => AppDate.isSameDay(day, selectedDay),
                        ) *
                        dayWidth,
                top: 0,
                width: dayWidth,
                height: hourHeight * 24,
                child: IgnorePointer(
                  child: ColoredBox(
                    color: colors.butter.withValues(
                      alpha: colors.brightness == Brightness.dark ? 0.10 : 0.16,
                    ),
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
              child: _HourRuler(hourHeight: hourHeight, color: colors.inkMuted),
            ),
            for (final WeekTimeSegment segment in layout.segments)
              Positioned(
                left:
                    gutter +
                    segment.dayIndex * dayWidth +
                    segment.leftFraction * dayWidth +
                    inset,
                top: segment.visualStartMinute * pixelsPerMinute,
                width: math.max(
                  1,
                  segment.widthFraction * dayWidth - 2 * inset,
                ),
                height: math.max(1, segment.visualMinutes * pixelsPerMinute),
                child: KeyedSubtree(
                  key: firstSegmentOfTask.add(segment.task.id)
                      ? CalendarKeys.weekBar(segment.task.id)
                      : null,
                  child: _WeekTaskBlock(
                    segment: segment,
                    onOpenTask: onOpenTask,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// 左侧整点刻度：`00:00`–`23:00`，与横向小时线共用同一纵向坐标。
class _HourRuler extends StatelessWidget {
  const _HourRuler({required this.hourHeight, required this.color});

  final double hourHeight;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final AppTextStyles text = AppTheme.text(context);

    return Semantics(
      container: true,
      label: '小时刻度',
      excludeSemantics: true,
      child: Stack(
        key: CalendarKeys.weekHourRuler,
        children: <Widget>[
          for (int hour = 0; hour < 24; hour++)
            Positioned(
              top: hour * hourHeight,
              left: 0,
              right: CalendarMetrics.weekHourLabelGap(context),
              height: hourHeight,
              child: Align(
                alignment: Alignment.topRight,
                child: Text(
                  '${hour.toString().padLeft(2, '0')}:00',
                  maxLines: 1,
                  softWrap: false,
                  style: text.dense.copyWith(color: color),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// 一个任务片段：低饱和状态色 + 细轮廓 + 静态换行名称。
class _WeekTaskBlock extends StatelessWidget {
  const _WeekTaskBlock({required this.segment, required this.onOpenTask});

  final WeekTimeSegment segment;
  final ValueChanged<String> onOpenTask;

  @override
  Widget build(BuildContext context) {
    final CalendarTask task = segment.task;
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    final Color fill = CalendarTaskTint.fill(context, task);
    final Color border = CalendarTaskTint.border(context, task);
    final String semanticLabel =
        '${task.title}，状态${task.statusLabel}，'
        '开始 ${CalendarWeekTimeLayout.wallClockLabel(task.start)}，'
        '截止 ${CalendarWeekTimeLayout.wallClockLabel(task.end)}'
        '${segment.zeroDuration ? '，零时长' : ''}'
        '${segment.continuesBefore ? '，从上一周延续' : ''}'
        '${segment.continuesAfter ? '，延续到下一周' : ''}';

    return Semantics(
      container: true,
      button: true,
      label: semanticLabel,
      hint: '打开任务详情',
      onTap: () => onOpenTask(task.id),
      excludeSemantics: true,
      child: GestureDetector(
        key: CalendarKeys.weekSegment(task.id, segment.day),
        behavior: HitTestBehavior.opaque,
        onTap: () => onOpenTask(task.id),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: fill,
            borderRadius: AppRadius.chipBorder,
            border: Border.all(color: border, width: AppStroke.hair),
          ),
          child: ClipRRect(
            borderRadius: AppRadius.chipBorder,
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                final double width = constraints.maxWidth;
                final bool showLeading = segment.continuesBefore && width >= 42;
                final bool showTrailing = segment.continuesAfter && width >= 42;
                final TextStyle nameStyle = text.dense.copyWith(
                  color: colors.ink,
                  height: 1.25,
                );
                final double lineHeight =
                    MediaQuery.textScalerOf(context)
                        .scale(nameStyle.fontSize ?? AppDims.denseSize) *
                    (nameStyle.height ?? 1.25);
                final int maxLines = lineHeight <= 0
                    ? 0
                    : ((constraints.maxHeight - 4) / lineHeight).floor().clamp(
                        0,
                        30,
                      );

                // 单列 360/390 + 1.3 字号优先容纳两个汉字：列宽足够时用 1dp
                // 内边距，重叠窄列收紧到 0，给完整汉字让出宽度。
                final double horizontalPadding = width >= 32 ? 1.0 : 0.0;
                final double iconSpace =
                    (showLeading ? 10 : 0) + (showTrailing ? 10 : 0);
                final double textWidth =
                    (width - horizontalPadding * 2 - iconSpace)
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
                  // 放不下一个完整汉字时不画被裁半个字，改用静态省略/小标记；
                  // 完整名称仍在语义和详情中。
                  name = _NarrowTaskName(
                    key: CalendarKeys.weekNarrowMarker(task.id, segment.day),
                    style: nameStyle,
                    showEllipsis: textWidth >= ellipsisWidth,
                    color: colors.inkMuted,
                  );
                }

                return Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: horizontalPadding,
                        vertical: 2,
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          if (showLeading)
                            PaperIcon(
                              PaperGlyph.chevronLeft,
                              size: 10,
                              color: colors.inkMuted,
                            ),
                          Expanded(child: name),
                          if (showTrailing)
                            PaperIcon(
                              PaperGlyph.chevronRight,
                              size: 10,
                              color: colors.inkMuted,
                            ),
                        ],
                      ),
                    ),
                    // 窄列放不下 chevron 时，用边缘细条表达周边界续接；
                    // 它覆盖在块内，不挤压名称宽度，也不改变块的时间几何。
                    if (segment.continuesBefore && !showLeading)
                      Positioned(
                        left: 0,
                        top: 0,
                        bottom: 0,
                        width: 3,
                        child: ColoredBox(color: colors.inkMuted),
                      ),
                    if (segment.continuesAfter && !showTrailing)
                      Positioned(
                        right: 0,
                        top: 0,
                        bottom: 0,
                        width: 3,
                        child: ColoredBox(color: colors.inkMuted),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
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

/// 小时线与日期列线；不绘制整格边框，避免网格过重。
class _WeekGridPainter extends CustomPainter {
  const _WeekGridPainter({
    required this.hourLine,
    required this.columnLine,
    required this.gutter,
    required this.hourHeight,
  });

  final Color hourLine;
  final Color columnLine;
  final double gutter;
  final double hourHeight;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    final Paint hourPaint = Paint()
      ..color = hourLine
      ..strokeWidth = AppStroke.hair
      ..style = PaintingStyle.stroke;
    for (int hour = 0; hour <= 24; hour++) {
      final double y = hour * hourHeight;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), hourPaint);
    }

    if (size.width <= gutter) return;
    final double dayWidth = (size.width - gutter) / 7;
    final Paint columnPaint = Paint()
      ..color = columnLine
      ..strokeWidth = AppStroke.hair
      ..style = PaintingStyle.stroke;
    for (int column = 0; column <= 7; column++) {
      final double x = gutter + column * dayWidth;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), columnPaint);
    }
  }

  @override
  bool shouldRepaint(_WeekGridPainter oldDelegate) =>
      oldDelegate.hourLine != hourLine ||
      oldDelegate.columnLine != columnLine ||
      oldDelegate.gutter != gutter ||
      oldDelegate.hourHeight != hourHeight;
}
