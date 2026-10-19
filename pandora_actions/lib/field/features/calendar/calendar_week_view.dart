import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/paper_ui.dart';
import 'calendar_controller.dart';
import 'calendar_date_math.dart';
import 'calendar_layout.dart';
import 'calendar_metrics.dart';
import 'calendar_models.dart';
import 'calendar_period_transition.dart';
import 'calendar_repository.dart';
import 'calendar_status_strip.dart';

/// 周视图 —— 周一起始的七个自然日日期轴 + 跨天任务条。
///
/// 契约（`frontend--field-calendar`）：
/// * 点是**日期**进入该日的日视图，点是**任务条**进入任务完整详情；
/// * 完整周范围由 `FieldCalendarPage` 的实际 `PageHeader` 承载
///   （[CalendarWeekRange]），正文不再单独占一条日期栏；
/// * 七列日期轴用 `D` 日号 + `周X` 两行，完整日期保留在
///   语义标签与日视图标题中；
/// * 日期范围互不重叠的条合并在同一行；确实重叠的条向下分到不同行，
///   绝不互相覆盖，整个任务区可纵向滚动；
/// * 条内只显示任务名称；状态在语义与日视图中表达；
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

  /// 进入本周时所选的日期（形状标记）。
  final DateTime selectedDay;

  /// 任务条布局（first-fit 合行 + 重叠分行 + 稳定绘制序号）。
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
                    selectedDay: selectedDay,
                    showEmpty: ready,
                    onOpenTask: onOpenTask,
                    onOpenDay: onOpenDay,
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

/// 周范围页眉内容：完整 `YYYY.MM.DD—YYYY.MM.DD`，跨年仍保留四位年份。
///
/// 由 `FieldCalendarPage` 作为真实 `PageHeader.contextWidget` 承载，正文不再
/// 重复周范围日期栏；完整星期保留在读屏语义与日视图表头中。紧凑破折号减少
/// 窄屏占用，但不省略年份、月份或日期。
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
      // 页眉外框已有 4；这里补到 12，靠近正文 16 的对齐但不挤压日期。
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
          // 正常 360/390/420 与 1.3 字号下应完整显示；极端缩放仍保留明确
          // 省略号，不用压缩字号或覆盖相邻加号来硬塞。
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }
}

/// 七个自然日的日期轴：日号 + 周X；完整日期在语义标签中。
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

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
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
            // 前景轮廓不占文字宽度，大字号下日号不会被边框挤掉。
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
                ),
                Text(
                  AppDate.weekdayLabel(day.weekday),
                  textAlign: TextAlign.center,
                  style: text.dense.copyWith(
                    color: isToday || isSelected ? colors.ink : colors.inkMuted,
                  ),
                  maxLines: 1,
                ),
              ],
            ),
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
    required this.selectedDay,
    required this.showEmpty,
    required this.onOpenTask,
    required this.onOpenDay,
  });

  final WeekBarLayout layout;
  final DateTime selectedDay;
  final bool showEmpty;
  final ValueChanged<String> onOpenTask;
  final ValueChanged<DateTime> onOpenDay;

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
                      selectedDay: selectedDay,
                      onOpenTask: onOpenTask,
                      onOpenDay: onOpenDay,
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

/// 任务条画布：条的长度由覆盖日期决定，行号由 first-fit 合行/重叠分行决定。
class _WeekBarCanvas extends StatelessWidget {
  const _WeekBarCanvas({
    required this.layout,
    required this.selectedDay,
    required this.onOpenTask,
    required this.onOpenDay,
  });

  final WeekBarLayout layout;
  final DateTime selectedDay;
  final ValueChanged<String> onOpenTask;
  final ValueChanged<DateTime> onOpenDay;

  @override
  Widget build(BuildContext context) {
    final double barHeight = CalendarMetrics.weekBarHeight(context);
    final double unit = CalendarMetrics.weekStackHeight(context);
    final double inset = CalendarMetrics.weekBarInset(context);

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
                left: bar.startColumn * columnWidth + inset,
                top: bar.row * unit,
                width: (bar.spanColumns * columnWidth - 2 * inset)
                    .clamp(1.0, double.infinity)
                    .toDouble(),
                height: barHeight,
                child: _WeekTaskBar(
                  bar: bar,
                  selectedDay: selectedDay,
                  onOpenTask: onOpenTask,
                  onOpenDay: onOpenDay,
                ),
              ),
          ],
        );
      },
    );
  }
}

/// 一条任务条：低饱和半透明底色 + 细轮廓 + 条内单行名称。
class _WeekTaskBar extends StatelessWidget {
  const _WeekTaskBar({
    required this.bar,
    required this.selectedDay,
    required this.onOpenTask,
    required this.onOpenDay,
  });

  final WeekBar bar;
  final DateTime selectedDay;
  final ValueChanged<String> onOpenTask;
  final ValueChanged<DateTime> onOpenDay;

  @override
  Widget build(BuildContext context) {
    final AppTextStyles text = AppTheme.text(context);
    final CalendarTask task = bar.task;
    final Color fill = CalendarTaskTint.fill(context, task);
    final Color border = CalendarTaskTint.border(context, task);
    final Color ink = AppTheme.colors(context).ink;
    final DateTime dayForList = task.covers(selectedDay)
        ? selectedDay
        : task.startDay;

    return Semantics(
      container: true,
      button: true,
      label:
          '${task.title}，状态${task.statusLabel}，'
          '${AppDate.day(task.startDay)} 至 ${AppDate.day(task.endDay)}',
      hint: '打开任务详情；也可点上方日期查看当日完整列表',
      customSemanticsActions: <CustomSemanticsAction, VoidCallback>{
        const CustomSemanticsAction(label: '查看本日全部任务'): () =>
            onOpenDay(dayForList),
      },
      excludeSemantics: true,
      child: GestureDetector(
        key: CalendarKeys.weekBar(task.id),
        behavior: HitTestBehavior.opaque,
        onTap: () => onOpenTask(task.id),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: fill,
            borderRadius: AppRadius.chipBorder,
            border: Border.all(color: border, width: AppStroke.hair),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              children: <Widget>[
                if (bar.continuesBefore)
                  PaperIcon(PaperGlyph.chevronLeft, size: 12, color: ink),
                Expanded(
                  child: OverflowText(
                    task.title,
                    style: text.dense.copyWith(color: ink),
                    onTap: () => onOpenTask(task.id),
                    showEdgeHint: true,
                  ),
                ),
                if (bar.continuesAfter)
                  PaperIcon(PaperGlyph.chevronRight, size: 12, color: ink),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
