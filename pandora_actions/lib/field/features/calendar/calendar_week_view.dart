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
/// * 日期表头用日粒度格式 `YYYY.MM.DD 周X`（拆两行呈现，字符串与 `AppDate.day` 一致）；
/// * 日期范围互不重叠的条**合并在同一行**，确实重叠的条分别占行，
///   绘制顺序按「跨度大在下层、跨度相同按清单稳定顺序」；
/// * 条的高度与字号足以看清单行任务名，横向长度只由覆盖日期决定；
/// * 不新增小时槽、具体时刻定位或全天区，也不新增任务时间字段。
class CalendarWeekView extends StatelessWidget {
  const CalendarWeekView({
    super.key,
    required this.weekStart,
    required this.today,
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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        CalendarStatusStrip(
          phase: phase,
          failure: failure,
          truncated: truncated,
          loadingLabel: '正在读取本周任务…',
          refreshingLabel: '正在刷新本周任务…',
          onRetry: onRetry,
        ),
        _WeekAxis(days: days, today: today, onOpenDay: onOpenDay),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpace.fieldPage,
              vertical: AppSpace.xs,
            ),
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                final double stackUnit = CalendarMetrics.weekStackHeight(
                  context,
                );
                final double needed = layout.rowCount * stackUnit;
                final Widget stack = _WeekBarStack(
                  layout: layout,
                  onOpenTask: onOpenTask,
                );
                if (needed <= 0) return stack;
                // 条目没有超出可用高度时不强制可滑动、也不出现拖动提示；
                // 超出时按住上下拖动即可看到全部任务条。
                return OverflowStack(
                  maxHeight: needed > constraints.maxHeight
                      ? constraints.maxHeight
                      : needed,
                  spacing: 0,
                  semanticLabel: '本周任务条',
                  children: <Widget>[stack],
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

/// 七个自然日的日期轴：`YYYY.MM.DD` / `周X`（同一日粒度格式），点击进入该日。
class _WeekAxis extends StatelessWidget {
  const _WeekAxis({
    required this.days,
    required this.today,
    required this.onOpenDay,
  });

  final List<DateTime> days;
  final DateTime today;
  final ValueChanged<DateTime> onOpenDay;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.fieldPage),
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(color: colors.hairline, width: AppStroke.hair),
          ),
        ),
        child: SizedBox(
          // 固定高度：某天是不是今天都不改变日期轴高度，条区位置保持稳定。
          height: CalendarMetrics.weekAxisHeight(context),
          child: Row(
            children: <Widget>[
              for (final DateTime day in days)
                Expanded(
                  child: Semantics(
                    button: true,
                    label: AppDate.day(day),
                    hint: '进入这一天的日视图',
                    child: GestureDetector(
                      key: CalendarKeys.weekDayHeader(day),
                      behavior: HitTestBehavior.opaque,
                      onTap: () => onOpenDay(day),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: <Widget>[
                          SizedBox(
                            height: CalendarMetrics.weekTodaySlotHeight(
                              context,
                            ),
                            child: AppDate.isSameDay(day, today)
                                ? Center(
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: AppSpace.xs,
                                      ),
                                      decoration: BoxDecoration(
                                        color: colors.butter,
                                        borderRadius: AppRadius.chipBorder,
                                      ),
                                      child: Text('今天', style: text.dense),
                                    ),
                                  )
                                : null,
                          ),
                          Text(
                            AppDate.dayShort(day),
                            textAlign: TextAlign.center,
                            style: text.dense.copyWith(
                              color: colors.inkMuted,
                              height: 1.2,
                            ),
                            maxLines: 1,
                          ),
                          Text(
                            AppDate.weekdayLabel(day.weekday),
                            textAlign: TextAlign.center,
                            style: text.nav.copyWith(height: 1.2),
                            maxLines: 1,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 任务条堆叠：条的长度由覆盖日期决定，行号由合行结果决定。
class _WeekBarStack extends StatelessWidget {
  const _WeekBarStack({required this.layout, required this.onOpenTask});

  final WeekBarLayout layout;
  final ValueChanged<String> onOpenTask;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final double barHeight = CalendarMetrics.weekBarHeight(context);
    final double unit = CalendarMetrics.weekStackHeight(context);

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double columnWidth =
            constraints.maxWidth / CalendarDateMath.daysPerWeek;
        return SizedBox(
          key: CalendarKeys.weekStack,
          height: layout.rowCount * unit,
          child: Stack(
            clipBehavior: Clip.none,
            children: <Widget>[
              // 轻量日历辅助线（标准：普通网格线不加重）。
              for (
                int column = 1;
                column < CalendarDateMath.daysPerWeek;
                column++
              )
                Positioned(
                  left: column * columnWidth,
                  top: 0,
                  bottom: 0,
                  child: Container(
                    width: AppStroke.hair,
                    color: colors.hairline,
                  ),
                ),
              // 已按绘制顺序（跨度大在下层）排列：列表靠后的画在上层。
              for (final WeekBar bar in layout.bars)
                Positioned(
                  left: bar.startColumn * columnWidth,
                  top: bar.row * unit,
                  width: (bar.spanColumns * columnWidth - AppSpace.xxs)
                      .clamp(1.0, double.infinity)
                      .toDouble(),
                  height: barHeight,
                  child: _WeekTaskBar(bar: bar, onOpenTask: onOpenTask),
                ),
            ],
          ),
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
                  style: text.dense.copyWith(color: ink, height: 1.2),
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
