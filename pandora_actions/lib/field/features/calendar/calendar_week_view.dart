import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/paper_ui.dart';
import 'calendar_controller.dart';
import 'calendar_date_math.dart';
import 'calendar_layout.dart';
import 'calendar_metrics.dart';
import 'calendar_models.dart';
import 'calendar_repository.dart';
import 'calendar_status_strip.dart';

/// 周视图 —— 周一起始的七个自然日日期轴 + 跨天任务条。
///
/// 契约（`frontend--field-calendar`）：
/// * 点是**日期**进入该日的日视图，点是**任务条**进入任务完整详情；
/// * 周范围使用完整日粒度格式 `YYYY.MM.DD 周X`，七列内按规格的窄屏例外使用
///   分行紧凑标签 `DD` / `周X`（完整日期保留在语义标签与日视图表头）；
/// * 周日期轴仍用标准 dense/nav 行高，不为塞下七列压行高或缩字；
/// * 日期范围互不重叠的条**合并在同一行**，确实重叠的条分别占行，
///   绘制顺序按「跨度大在下层、跨度相同按清单稳定顺序」；
/// * 条的高度与字号足以看清单行任务名，横向长度只由覆盖日期决定；
/// * 任务条超出一屏时可上下拖动查看，不出现常驻滚动条；
/// * 不新增小时槽、具体时刻定位或全天区，也不新增任务时间字段。
class CalendarWeekView extends StatelessWidget {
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

  /// 进入本周时所选的日期（用于形状标记，不只是颜色）。
  final DateTime selectedDay;

  /// 任务条布局（合行 + 绘制顺序）。
  final WeekBarLayout layout;

  final CalendarPagePhase phase;
  final CalendarFailure? failure;
  final bool truncated;
  final VoidCallback onRetry;

  /// 点日期 → 该日的日视图。
  final ValueChanged<DateTime> onOpenDay;

  /// 点任务条 → 任务完整详情。
  final ValueChanged<String> onOpenTask;

  @override
  Widget build(BuildContext context) {
    final List<DateTime> days = CalendarDateMath.weekDays(weekStart);
    final bool ready = phase == CalendarPagePhase.ready;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _WeekRangeHeader(days: days),
        _WeekAxis(
          days: days,
          today: today,
          selectedDay: selectedDay,
          onOpenDay: onOpenDay,
        ),
        Expanded(
          child: Stack(
            children: <Widget>[
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    CalendarMetrics.weekContentPadding,
                    AppSpace.xs,
                    CalendarMetrics.weekContentPadding,
                    AppSpace.xs,
                  ),
                  child: _WeekTimeline(
                    layout: layout,
                    showEmpty: ready,
                    onOpenTask: onOpenTask,
                  ),
                ),
              ),
              Positioned(
                top: AppSpace.xs,
                left: CalendarMetrics.weekContentPadding,
                right: CalendarMetrics.weekContentPadding,
                child: CalendarStatusStrip(
                  phase: phase,
                  failure: failure,
                  truncated: truncated,
                  loadingLabel: '正在读取本周任务…',
                  refreshingLabel: '正在刷新本周任务…',
                  onRetry: onRetry,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// 周范围行：完整 `YYYY.MM.DD 周X`，横向放不下时自然换行，不裁掉年份。
class _WeekRangeHeader extends StatelessWidget {
  const _WeekRangeHeader({required this.days});

  final List<DateTime> days;

  @override
  Widget build(BuildContext context) {
    final AppTextStyles text = AppTheme.text(context);
    final String start = AppDate.day(days.first);
    final String end = AppDate.day(days.last);

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.fieldPage,
        AppSpace.xxs,
        AppSpace.fieldPage,
        AppSpace.xxs,
      ),
      child: Semantics(
        header: true,
        label: '$start 至 $end',
        child: Text(
          '$start – $end',
          key: CalendarKeys.weekRange,
          style: text.section,
          // 这是完整日期，不允许用省略号裁掉任何一天。
          softWrap: true,
        ),
      ),
    );
  }
}

/// 七个自然日的紧凑日期轴：`DD` + `周X`（两行）。
///
/// 完整 `YYYY.MM.DD 周X` 在周范围行与每列语义标签中保留；窄屏七列不重复年月。
/// 今天用柔和黄填充（形状），所选日期用 2px 轮廓（形状），不靠颜色单独表意。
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
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(color: colors.hairline, width: AppStroke.hair),
          ),
        ),
        child: SizedBox(
          // 固定高度：某天是不是今天/所选都不改变日期轴高度，条区位置保持稳定。
          height: CalendarMetrics.weekAxisHeight(context),
          child: Row(
            children: <Widget>[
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

    return Semantics(
      container: true,
      button: true,
      selected: isSelected,
      label: label,
      hint: '进入这一天的日视图',
      // 可视文字是紧凑的 `DD` / 周X：读屏只读完整日期，
      // 不把紧凑文字重复拼进名称。
      excludeSemantics: true,
      child: GestureDetector(
        key: CalendarKeys.weekDayHeader(day),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 2),
          decoration: BoxDecoration(
            color: isToday ? colors.butter : null,
            borderRadius: AppRadius.chipBorder,
          ),
          // 轮廓画在前景：不占子项布局宽度，1.3 倍字号下 `10.15` 不会被边框挤掉末位。
          foregroundDecoration: isSelected
              ? BoxDecoration(
                  borderRadius: AppRadius.chipBorder,
                  border: Border.all(
                    color: colors.ink,
                    width: AppStroke.strong,
                  ),
                )
              : null,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Text(
                '${day.day}',
                textAlign: TextAlign.center,
                style: text.dense.copyWith(
                  color: isToday || isSelected ? colors.ink : colors.inkMuted,
                ),
                maxLines: 1,
              ),
              Text(
                AppDate.weekdayLabel(day.weekday),
                textAlign: TextAlign.center,
                style: text.nav.copyWith(
                  color: isToday || isSelected ? colors.ink : colors.inkMuted,
                ),
                maxLines: 1,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 任务条堆叠区：列的竖线铺满可用高度；条超出时整块区域纵向滚动。
class _WeekTimeline extends StatelessWidget {
  const _WeekTimeline({
    required this.layout,
    required this.showEmpty,
    required this.onOpenTask,
  });

  final WeekBarLayout layout;
  final bool showEmpty;
  final ValueChanged<String> onOpenTask;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final double unit = CalendarMetrics.weekStackHeight(context);

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double contentHeight = layout.rowCount * unit;
        final Widget? stack = layout.rowCount == 0
            ? null
            : OverflowStack(
                maxHeight: constraints.maxHeight,
                spacing: 0,
                semanticLabel: '本周任务条',
                children: <Widget>[
                  SizedBox(
                    height: contentHeight,
                    child: _WeekBarCanvas(
                      layout: layout,
                      onOpenTask: onOpenTask,
                    ),
                  ),
                ],
              );

        return SizedBox(
          key: CalendarKeys.weekStack,
          height: constraints.maxHeight,
          child: Stack(
            children: <Widget>[
              Positioned.fill(
                child: _WeekColumnLines(
                  color: colors.hairline,
                  columns: CalendarDateMath.daysPerWeek,
                ),
              ),
              if (stack != null) Positioned.fill(child: stack),
              if (showEmpty && layout.rowCount == 0)
                Center(
                  child: PaperEmptyState(
                    key: CalendarKeys.weekEmpty,
                    glyph: PaperGlyph.calendar,
                    title: '这一周没有任务',
                    message: '点上方日期，查看这一天的日视图。',
                    compact: true,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// 日期列之间的轻辅助线（普通网格线不加重），只在任务区绘制。
class _WeekColumnLines extends StatelessWidget {
  const _WeekColumnLines({required this.color, required this.columns});

  final Color color;
  final int columns;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _WeekColumnLinesPainter(color: color, columns: columns),
    );
  }
}

class _WeekColumnLinesPainter extends CustomPainter {
  const _WeekColumnLinesPainter({required this.color, required this.columns});

  final Color color;
  final int columns;

  @override
  void paint(Canvas canvas, Size size) {
    if (columns <= 0 || size.width <= 0) return;
    final Paint paint = Paint()
      ..color = color
      ..strokeWidth = AppStroke.hair
      ..style = PaintingStyle.stroke;
    final double columnWidth = size.width / columns;
    for (int column = 1; column < columns; column++) {
      final double x = column * columnWidth;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
  }

  @override
  bool shouldRepaint(_WeekColumnLinesPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.columns != columns;
}

/// 任务条画布：条的长度由覆盖日期决定，行号由合行结果决定。
class _WeekBarCanvas extends StatelessWidget {
  const _WeekBarCanvas({required this.layout, required this.onOpenTask});

  final WeekBarLayout layout;
  final ValueChanged<String> onOpenTask;

  @override
  Widget build(BuildContext context) {
    final double barHeight = CalendarMetrics.weekBarHeight(context);
    final double unit = CalendarMetrics.weekStackHeight(context);

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double columnWidth =
            constraints.maxWidth / CalendarDateMath.daysPerWeek;
        return Stack(
          clipBehavior: Clip.none,
          children: <Widget>[
            // 已按绘制顺序（跨度大在下层）排列：列表靠后的画在上层。
            for (final WeekBar bar in layout.bars)
              Positioned(
                left:
                    bar.startColumn * columnWidth +
                    CalendarMetrics.weekBarInset,
                top: bar.row * unit,
                width:
                    (bar.spanColumns * columnWidth -
                            2 * CalendarMetrics.weekBarInset)
                        .clamp(1.0, double.infinity)
                        .toDouble(),
                height: barHeight,
                child: _WeekTaskBar(bar: bar, onOpenTask: onOpenTask),
              ),
          ],
        );
      },
    );
  }
}

/// 一条任务条：低饱和半透明底色 + 细轮廓 + 条内单行名称。
class _WeekTaskBar extends StatelessWidget {
  const _WeekTaskBar({required this.bar, required this.onOpenTask});

  final WeekBar bar;
  final ValueChanged<String> onOpenTask;

  @override
  Widget build(BuildContext context) {
    final AppTextStyles text = AppTheme.text(context);
    final CalendarTask task = bar.task;
    final Color fill = CalendarTaskTint.fill(context, task);
    final Color border = CalendarTaskTint.border(context, task);
    final Color ink = CalendarTaskTint.ink(context, task);

    return Semantics(
      button: true,
      label:
          '${task.title}，状态${task.statusLabel}，'
          '${AppDate.dayShort(task.startDay)} 至 ${AppDate.dayShort(task.endDay)}',
      hint: '打开任务详情',
      child: GestureDetector(
        key: CalendarKeys.weekBar(task.id),
        behavior: HitTestBehavior.opaque,
        onTap: () => onOpenTask(task.id),
        child: Container(
          decoration: BoxDecoration(
            color: fill,
            borderRadius: AppRadius.chipBorder,
            // 重叠时仍能分辨上下两条：1 像素主文字色边界。
            border: Border.all(color: border, width: AppStroke.hair),
          ),
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxs),
          alignment: Alignment.centerLeft,
          child: Row(
            children: <Widget>[
              if (CalendarTaskTint.isUnknown(task)) ...<Widget>[
                PaperIcon(
                  PaperGlyph.warning,
                  size: AppDims.denseSize,
                  color: ink,
                ),
                const SizedBox(width: AppSpace.xxs),
              ],
              Expanded(
                child: OverflowText(
                  task.calendarLine,
                  style: text.dense.copyWith(color: ink),
                  onTap: () => onOpenTask(task.id),
                  showEdgeHint: true,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
