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

/// 月视图 —— 整月七列网格：月份标题、星期表头、当月全部日期格。
///
/// 契约（`frontend--field-calendar`）：
/// * 默认视图；点击**日期、格内省略号或任务行**都进入该日期所在**周**，不直接进任务详情；
/// * 每格按既有顺序最多 **3 个任务行**，多出的以下方省略号提示（不写 `+n`），格内不纵向滚动；
/// * 年月标题用 `YYYY.MM`，可点击打开**确认式**年月面板；保留前后月箭头与按需出现的「回到本月」；
/// * 首取加载中与取数失败时**仍按整月平铺**，日期格行列位置与有数据时一致，数据到达不重排。
class CalendarMonthView extends StatelessWidget {
  const CalendarMonthView({
    super.key,
    required this.month,
    required this.today,
    required this.grid,
    required this.summaries,
    required this.phase,
    required this.failure,
    required this.truncated,
    required this.onPickMonth,
    required this.onPreviousMonth,
    required this.onNextMonth,
    required this.onBackToCurrentMonth,
    required this.showsBackToCurrentMonth,
    required this.onOpenWeek,
    required this.onRetry,
  });

  /// 显示月份（当月 1 日）。
  final DateTime month;

  /// 业务今天。
  final DateTime today;

  /// 整月网格。
  final CalendarMonthGrid grid;

  /// 每个日期格的摘要（0～3 行 + 未显示条数）。
  final Map<DateTime, MonthCellSummary> summaries;

  final CalendarPagePhase phase;
  final CalendarFailure? failure;
  final bool truncated;

  final VoidCallback onPickMonth;
  final VoidCallback onPreviousMonth;
  final VoidCallback onNextMonth;
  final VoidCallback onBackToCurrentMonth;
  final bool showsBackToCurrentMonth;

  /// 点击日期 / 省略号 / 任务行 —— 统一进入该日期所在周。
  final ValueChanged<DateTime> onOpenWeek;

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _MonthTitleBar(
          month: month,
          showsBackToCurrentMonth: showsBackToCurrentMonth,
          onPickMonth: onPickMonth,
          onPreviousMonth: onPreviousMonth,
          onNextMonth: onNextMonth,
          onBackToCurrentMonth: onBackToCurrentMonth,
        ),
        CalendarStatusStrip(
          phase: phase,
          failure: failure,
          truncated: truncated,
          loadingLabel: '正在读取本月任务…',
          refreshingLabel: '正在刷新本月任务…',
          onRetry: onRetry,
        ),
        const _WeekdayHeader(),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpace.fieldPage,
              vertical: AppSpace.xs,
            ),
            child: _MonthGrid(
              grid: grid,
              today: today,
              summaries: summaries,
              onOpenWeek: onOpenWeek,
            ),
          ),
        ),
      ],
    );
  }
}

/// 年月标题 + 前后月箭头 + 按需出现的「回到本月」。
class _MonthTitleBar extends StatelessWidget {
  const _MonthTitleBar({
    required this.month,
    required this.showsBackToCurrentMonth,
    required this.onPickMonth,
    required this.onPreviousMonth,
    required this.onNextMonth,
    required this.onBackToCurrentMonth,
  });

  final DateTime month;
  final bool showsBackToCurrentMonth;
  final VoidCallback onPickMonth;
  final VoidCallback onPreviousMonth;
  final VoidCallback onNextMonth;
  final VoidCallback onBackToCurrentMonth;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);

    return Padding(
      padding: const EdgeInsets.only(
        left: AppSpace.fieldPage,
        right: AppSpace.fieldPage,
        top: AppSpace.xs,
      ),
      child: Row(
        children: <Widget>[
          PaperIconButton(
            key: CalendarKeys.previousMonth,
            glyph: PaperGlyph.chevronLeft,
            semanticLabel: '上一个月',
            tooltip: '显示上一个月',
            onPressed: onPreviousMonth,
          ),
          Expanded(
            child: Center(
              child: Semantics(
                button: true,
                label: '选择年月',
                value: AppDate.month(month),
                child: GestureDetector(
                  key: CalendarKeys.monthTitle,
                  behavior: HitTestBehavior.opaque,
                  onTap: onPickMonth,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpace.xs,
                      vertical: AppSpace.xxs,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        // 可压缩：窄屏或大字号下不产生 RenderFlex 溢出（月份仍是同一格式）。
                        Flexible(
                          child: Text(
                            AppDate.month(month),
                            style: text.section,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: AppSpace.xxs),
                        PaperIcon(
                          PaperGlyph.chevronDown,
                          size: AppSpace.md,
                          color: colors.inkMuted,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          PaperIconButton(
            key: CalendarKeys.nextMonth,
            glyph: PaperGlyph.chevronRight,
            semanticLabel: '下一个月',
            tooltip: '显示下一个月',
            onPressed: onNextMonth,
          ),
          // 「回到本月」按需出现：显示当前月时**不占控件位置**，也不置灰常挂。
          if (showsBackToCurrentMonth)
            Padding(
              padding: const EdgeInsets.only(left: AppSpace.xxs),
              child: PaperButton(
                key: CalendarKeys.backToCurrentMonth,
                label: '回到本月',
                variant: PaperButtonVariant.secondary,
                height: 36,
                onPressed: onBackToCurrentMonth,
              ),
            ),
        ],
      ),
    );
  }
}

/// 星期表头 —— 周一起始，与列一一对应。
class _WeekdayHeader extends StatelessWidget {
  const _WeekdayHeader();

  @override
  Widget build(BuildContext context) {
    final AppTextStyles text = AppTheme.text(context);
    final AppColors colors = AppTheme.colors(context);

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.fieldPage,
        vertical: AppSpace.xxs,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(color: colors.hairline, width: AppStroke.hair),
          ),
        ),
        child: Row(
          children: <Widget>[
            for (final String label in AppDate.weekdayLabels)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: AppSpace.xxs),
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: text.dense,
                    maxLines: 1,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// 整月七列网格 —— 行列位置只由网格决定，与数据、加载、失败状态无关。
class _MonthGrid extends StatelessWidget {
  const _MonthGrid({
    required this.grid,
    required this.today,
    required this.summaries,
    required this.onOpenWeek,
  });

  final CalendarMonthGrid grid;
  final DateTime today;
  final Map<DateTime, MonthCellSummary> summaries;
  final ValueChanged<DateTime> onOpenWeek;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final double cellHeight = CalendarMetrics.monthCellHeight(context);
    final int weeks = grid.weekCount;

    return DecoratedBox(
      key: CalendarKeys.monthGrid,
      // 网格轮廓画在前景：浅色轻线（普通网格线不加重），不被格内底色盖住。
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: colors.hairline, width: AppStroke.hair),
          left: BorderSide(color: colors.hairline, width: AppStroke.hair),
        ),
        borderRadius: AppRadius.chipBorder,
      ),
      child: ClipRRect(
        borderRadius: AppRadius.chipBorder,
        child: Column(
          children: <Widget>[
            for (int week = 0; week < weeks; week++)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  for (
                    int column = 0;
                    column < CalendarDateMath.daysPerWeek;
                    column++
                  )
                    Expanded(
                      child: SizedBox(
                        height: cellHeight,
                        child: _MonthDayCell(
                          day:
                              grid.days[week * CalendarDateMath.daysPerWeek +
                                  column],
                          inMonth: CalendarDateMath.isSameMonth(
                            grid.days[week * CalendarDateMath.daysPerWeek +
                                column],
                            grid.month,
                          ),
                          isToday: AppDate.isSameDay(
                            grid.days[week * CalendarDateMath.daysPerWeek +
                                column],
                            today,
                          ),
                          summary:
                              summaries[grid.days[week *
                                      CalendarDateMath.daysPerWeek +
                                  column]] ??
                              MonthCellSummary.empty(
                                grid.days[week * CalendarDateMath.daysPerWeek +
                                    column],
                              ),
                          onOpenWeek: onOpenWeek,
                        ),
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/// 一个日期格：日号 + 最多 3 个任务行 + 省略号提示行（固定高度）。
class _MonthDayCell extends StatelessWidget {
  const _MonthDayCell({
    required this.day,
    required this.inMonth,
    required this.isToday,
    required this.summary,
    required this.onOpenWeek,
  });

  final DateTime day;
  final bool inMonth;
  final bool isToday;
  final MonthCellSummary summary;
  final ValueChanged<DateTime> onOpenWeek;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    final List<CalendarTask> rows = summary.rows;
    final double rowHeight = CalendarMetrics.monthTaskRowHeight(context);
    final double hintHeight = CalendarMetrics.monthHintRowHeight(context);

    return Semantics(
      container: true,
      label: <String>[
        AppDate.day(day),
        if (isToday) '今天',
        if (summary.hasHidden) '还有未显示的任务',
        '点击进入所在周',
      ].join('，'),
      child: GestureDetector(
        key: CalendarKeys.dayCell(day),
        behavior: HitTestBehavior.opaque,
        // 日期格本身与格内省略号、任务行一致：进入该日期所在周。
        onTap: () => onOpenWeek(day),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: inMonth ? colors.surface : colors.paper,
            border: Border(
              right: BorderSide(color: colors.hairline, width: AppStroke.hair),
              bottom: BorderSide(color: colors.hairline, width: AppStroke.hair),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(CalendarMetrics.monthCellPadding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                SizedBox(
                  height: CalendarMetrics.dayNumberHeight(context),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      width: CalendarMetrics.dayNumberHeight(context),
                      height: CalendarMetrics.dayNumberHeight(context),
                      alignment: Alignment.center,
                      decoration: isToday
                          ? BoxDecoration(
                              color: colors.butter,
                              shape: BoxShape.circle,
                            )
                          : null,
                      child: Text(
                        '${day.day}',
                        style: text.nav.copyWith(
                          color: inMonth ? colors.ink : colors.inkMuted,
                          fontWeight: isToday
                              ? FontWeight.w700
                              : AppDims.navWeight,
                        ),
                        maxLines: 1,
                      ),
                    ),
                  ),
                ),
                // 三个任务行槽位**固定存在**：任务少于 3 条也不收缩，格子不重排。
                for (
                  int index = 0;
                  index < MonthCellSummary.maxRows;
                  index++
                ) ...<Widget>[
                  SizedBox(
                    height: rowHeight,
                    child: index < rows.length
                        ? _MonthTaskRow(
                            day: day,
                            task: rows[index],
                            onTap: onOpenWeek,
                          )
                        : null,
                  ),
                  const SizedBox(height: CalendarMetrics.monthRowGap),
                ],
                SizedBox(
                  height: hintHeight,
                  child: summary.hasHidden
                      ? _MonthHiddenHint(day: day, onTap: onOpenWeek)
                      : null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 月格中的一条任务行 —— 单行名称，自动滚动 + 按住左右拖动，完整可读；
/// 点击进入该任务所在**日期**的周视图，而不是任务详情。
class _MonthTaskRow extends StatelessWidget {
  const _MonthTaskRow({
    required this.day,
    required this.task,
    required this.onTap,
  });

  final DateTime day;
  final CalendarTask task;
  final ValueChanged<DateTime> onTap;

  @override
  Widget build(BuildContext context) {
    final AppTextStyles text = AppTheme.text(context);
    final Color fill = CalendarTaskTint.fill(context, task);
    final Color border = CalendarTaskTint.border(context, task);
    final Color ink = CalendarTaskTint.ink(context, task);

    return Semantics(
      button: true,
      label: '${task.title}，状态${task.statusLabel}',
      hint: '进入所在周',
      child: GestureDetector(
        key: CalendarKeys.monthTaskRow(task.id, day),
        behavior: HitTestBehavior.opaque,
        onTap: () => onTap(day),
        child: Container(
          decoration: BoxDecoration(
            color: fill,
            borderRadius: AppRadius.chipBorder,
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
                  onTap: () => onTap(day),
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

/// 省略号提示：当天任务多于 3 条时出现，点击与日期格一致进入所在周。
///
/// 明确**不写 `+n`**，也不用计数文字代替可查看的完整任务。
class _MonthHiddenHint extends StatelessWidget {
  const _MonthHiddenHint({required this.day, required this.onTap});

  final DateTime day;
  final ValueChanged<DateTime> onTap;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);

    return Semantics(
      button: true,
      label: '还有未显示的任务',
      hint: '进入所在周查看完整任务',
      child: GestureDetector(
        key: CalendarKeys.hiddenHint(day),
        behavior: HitTestBehavior.opaque,
        onTap: () => onTap(day),
        child: Align(
          alignment: Alignment.centerLeft,
          child: PaperIcon(
            PaperGlyph.more,
            size: AppSpace.md,
            color: colors.inkMuted,
          ),
        ),
      ),
    );
  }
}
