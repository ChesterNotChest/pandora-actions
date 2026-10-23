import 'dart:math' as math;

import 'package:flutter/material.dart';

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

/// 月视图 —— 整月七列网格 + **连续跨天任务条**。
///
/// 契约（`frontend--field-calendar`）：
/// * 默认视图；点击日期、`+n` 提示或任务条都进入该日期所在**周**，不直接进详情；
/// * 每天按既有顺序最多 3 条可见任务；多于 3 条时格内显示 `+n` 计数 ——
///   省略号表达「文字被截断」，`+n` 才说清「还有几条」，两者不能互相顶替；
/// * 跨天任务在同一周内只有一根连续条，跨周才在周边界分段，分段处显示续接
///   chevron；条内只显示任务名称，状态仍在语义与日视图中表达；
/// * 年月标题与翻月动作在真实 [PageHeader] 中承载（[CalendarMonthHeader]），
///   正文直接从星期行开始，不再重复绘制工具栏；
/// * 加载中与失败时仍铺开整月七列网格，状态浮层不改变网格形状。
class CalendarMonthView extends StatelessWidget {
  const CalendarMonthView({
    super.key,
    required this.month,
    required this.today,
    required this.selectedDay,
    required this.grid,
    required this.bands,
    required this.phase,
    required this.failure,
    required this.truncated,
    required this.onOpenWeek,
    required this.onRetry,
  });

  /// 显示月份（当月 1 日）。
  final DateTime month;

  /// 业务今天。
  final DateTime today;

  /// 所选日期（从周/日返回月时保留，用形状标记）。
  final DateTime selectedDay;

  /// 整月网格。
  final CalendarMonthGrid grid;

  /// 连续跨天条布局。
  final MonthBandLayout bands;

  final CalendarPagePhase phase;
  final CalendarFailure? failure;
  final bool truncated;

  /// 点击日期 / `+n` 提示 / 任务条 —— 统一进入对应周。
  final ValueChanged<DateTime> onOpenWeek;

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const _WeekdayHeader(),
        Expanded(
          child: _MonthBody(
            grid: grid,
            bands: bands,
            today: today,
            selectedDay: selectedDay,
            phase: phase,
            failure: failure,
            truncated: truncated,
            onOpenWeek: onOpenWeek,
            onRetry: onRetry,
          ),
        ),
      ],
    );
  }
}

/// 月份页眉内容：年月选择 + 前后月箭头（+ 非本月时的紧凑「回到本月」）。
///
/// 由 `FieldCalendarPage` 作为 `PageHeader.contextWidget` 承载，**不另套
/// PageHeader**、不带分割线。PageHeader 提供标准 60dp 高度与左右安全区；
/// 本控件只在其中排内容，箭头仍使用 48dp 触点。
///
/// 非本月时「回到本月」使用带 tooltip/语义名称的紧凑图标，把宽度留给完整的
/// `YYYY.MM` 年月；当年月加下拉箭头放不下时（如 360 宽、1.3 字号且页眉还有
/// 新建入口），只收起下拉箭头这一装饰，年月本身不缩字号、不省略年份。
class CalendarMonthHeader extends StatelessWidget {
  const CalendarMonthHeader({
    super.key,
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
    final String monthLabel = AppDate.month(month);

    return Padding(
      // PageHeader 外层已有 4dp 边距；这里补到与正文一致的 16dp 左对齐。
      padding: const EdgeInsets.only(left: 12),
      child: Row(
        children: <Widget>[
          Expanded(
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                // 只测定「年月」本身的完整宽度；不缩放字号。窄屏时收起
                // 下拉箭头这一装饰，优先保证年份与月份完整可读。
                final TextPainter measured = TextPainter(
                  text: TextSpan(text: monthLabel, style: text.pageTitle),
                  textDirection: Directionality.of(context),
                  textScaler: MediaQuery.textScalerOf(context),
                  maxLines: 1,
                )..layout();
                final double fullTitleWidth = measured.width;
                measured.dispose();
                final bool showChevron =
                    constraints.maxWidth >=
                    fullTitleWidth + AppSpace.xxs + AppSpace.lg + 0.5;

                return Align(
                  alignment: Alignment.centerLeft,
                  child: Semantics(
                    button: true,
                    label: '选择年月',
                    value: monthLabel,
                    child: GestureDetector(
                      key: CalendarKeys.monthTitle,
                      behavior: HitTestBehavior.opaque,
                      onTap: onPickMonth,
                      child: SizedBox(
                        height: 48,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Flexible(
                              child: CalendarPeriodHeaderText(
                                text: monthLabel,
                                style: text.pageTitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (showChevron) ...<Widget>[
                              const SizedBox(width: AppSpace.xxs),
                              PaperIcon(
                                PaperGlyph.chevronDown,
                                size: AppSpace.lg,
                                color: colors.ink,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          // 仅显示月份不是当前月时出现；当前月不占位、不置灰。
          // 用图标而不是常驻文字，避免在 360 宽、1.3 字号下挤掉年月。
          if (showsBackToCurrentMonth)
            PaperIconButton(
              key: CalendarKeys.backToCurrentMonth,
              glyph: PaperGlyph.calendar,
              semanticLabel: '回到本月',
              tooltip: '显示当前月份',
              onPressed: onBackToCurrentMonth,
            ),
          PaperIconButton(
            key: CalendarKeys.previousMonth,
            glyph: PaperGlyph.chevronLeft,
            semanticLabel: '上一个月',
            tooltip: '显示上一个月',
            onPressed: onPreviousMonth,
          ),
          PaperIconButton(
            key: CalendarKeys.nextMonth,
            glyph: PaperGlyph.chevronRight,
            semanticLabel: '下一个月',
            tooltip: '显示下一个月',
            onPressed: onNextMonth,
          ),
        ],
      ),
    );
  }
}

/// 星期表头 —— 周一起始，使用单字标签与七列严格对齐。
class _WeekdayHeader extends StatelessWidget {
  const _WeekdayHeader();

  static const List<String> _shortLabels = <String>[
    '一',
    '二',
    '三',
    '四',
    '五',
    '六',
    '日',
  ];

  @override
  Widget build(BuildContext context) {
    final AppTextStyles text = AppTheme.text(context);
    final AppColors colors = AppTheme.colors(context);

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: CalendarMetrics.monthPagePadding,
        vertical: AppSpace.xxs,
      ),
      child: Row(
        children: <Widget>[
          for (final String label in _shortLabels)
            Expanded(
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: text.nav.copyWith(color: colors.inkMuted),
                maxLines: 1,
              ),
            ),
        ],
      ),
    );
  }
}

/// 月网格区域：整月固定周行高；只有 6 周月/大字号放不下时才滚动整张网格。
class _MonthBody extends StatelessWidget {
  const _MonthBody({
    required this.grid,
    required this.bands,
    required this.today,
    required this.selectedDay,
    required this.phase,
    required this.failure,
    required this.truncated,
    required this.onOpenWeek,
    required this.onRetry,
  });

  final CalendarMonthGrid grid;
  final MonthBandLayout bands;
  final DateTime today;
  final DateTime selectedDay;
  final CalendarPagePhase phase;
  final CalendarFailure? failure;
  final bool truncated;
  final ValueChanged<DateTime> onOpenWeek;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final EdgeInsets padding = const EdgeInsets.symmetric(
      horizontal: CalendarMetrics.monthPagePadding,
      vertical: AppSpace.xxs,
    );

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double minWeekHeight = CalendarMetrics.monthWeekHeight(context);
        final double available = math.max(
          0,
          constraints.maxHeight - AppSpace.xxs * 2,
        );
        // 五周月优先把正文高度自然分配；只有低于「日号 + 3 lane + +n 提示行」
        // 的最小周高时，才让整张网格滚动。
        final double weekHeight = math.max(
          minWeekHeight,
          available / grid.weekCount,
        );
        final bool overflows = weekHeight * grid.weekCount > available + 0.5;
        final Widget weeks = _MonthWeeks(
          grid: grid,
          bands: bands,
          today: today,
          selectedDay: selectedDay,
          weekHeight: weekHeight,
          onOpenWeek: onOpenWeek,
        );

        return Stack(
          children: <Widget>[
            Positioned.fill(
              child: overflows
                  ? SingleChildScrollView(padding: padding, child: weeks)
                  : Padding(padding: padding, child: weeks),
            ),
            Positioned(
              top: AppSpace.xxs,
              left: CalendarMetrics.monthPagePadding,
              right: CalendarMetrics.monthPagePadding,
              child: CalendarStatusStrip(
                phase: phase,
                failure: failure,
                truncated: truncated,
                loadingLabel: '正在读取本月任务…',
                refreshingLabel: '正在刷新本月任务…',
                onRetry: onRetry,
              ),
            ),
          ],
        );
      },
    );
  }
}

/// 整月七列周行；横向分隔线只在周边界，不画每格竖框。
class _MonthWeeks extends StatelessWidget {
  const _MonthWeeks({
    required this.grid,
    required this.bands,
    required this.today,
    required this.selectedDay,
    required this.weekHeight,
    required this.onOpenWeek,
  });

  final CalendarMonthGrid grid;
  final MonthBandLayout bands;
  final DateTime today;
  final DateTime selectedDay;
  final double weekHeight;
  final ValueChanged<DateTime> onOpenWeek;

  @override
  Widget build(BuildContext context) {
    return Column(
      key: CalendarKeys.monthGrid,
      children: <Widget>[
        for (int week = 0; week < grid.weekCount; week++)
          _MonthWeekRow(
            week: week,
            days: grid.days.sublist(
              week * CalendarDateMath.daysPerWeek,
              (week + 1) * CalendarDateMath.daysPerWeek,
            ),
            bands: bands.weeks.length > week
                ? bands.weeks[week]
                : MonthWeekBands(
                    weekIndex: week,
                    weekStart: grid.days[week * CalendarDateMath.daysPerWeek],
                    segments: const <MonthBandSegment>[],
                    hiddenCounts: const <DateTime, int>{},
                    laneCount: 0,
                  ),
            month: grid.month,
            today: today,
            selectedDay: selectedDay,
            weekHeight: weekHeight,
            onOpenWeek: onOpenWeek,
          ),
      ],
    );
  }
}

class _MonthWeekRow extends StatelessWidget {
  const _MonthWeekRow({
    required this.week,
    required this.days,
    required this.bands,
    required this.month,
    required this.today,
    required this.selectedDay,
    required this.weekHeight,
    required this.onOpenWeek,
  });

  final int week;
  final List<DateTime> days;
  final MonthWeekBands bands;
  final DateTime month;
  final DateTime today;
  final DateTime selectedDay;
  final double weekHeight;
  final ValueChanged<DateTime> onOpenWeek;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final double dateRow = CalendarMetrics.monthDateRowHeight(context);
    final double minLaneHeight = CalendarMetrics.monthLaneHeight(context);
    final double barHeight = CalendarMetrics.monthBarHeight(context);
    final double topPadding = CalendarMetrics.monthWeekTopPadding(context);
    final double hintHeight = CalendarMetrics.monthHintRowHeight(context);
    // 周行自然分配到的额外高度均分给 3 条 lane，日期/+n 提示仍贴周行顶部/底部；
    // 不能低于最小 lane 高。滚动时 weekHeight 就是最小高，布局不变。
    final double computedLaneHeight =
        (weekHeight - topPadding - dateRow - hintHeight) /
        MonthCellSummary.maxRows;
    final double laneHeight = math.max(minLaneHeight, computedLaneHeight);
    final double laneInset = math.max(0, (laneHeight - barHeight) / 2);
    final double inset = CalendarMetrics.monthBarInset(context);

    return SizedBox(
      height: weekHeight,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(color: colors.hairline, width: AppStroke.hair),
          ),
        ),
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final double columnWidth =
                constraints.maxWidth / CalendarDateMath.daysPerWeek;
            return Stack(
              children: <Widget>[
                Row(
                  children: <Widget>[
                    for (final DateTime day in days)
                      Expanded(
                        child: _MonthDayCell(
                          day: day,
                          inMonth: CalendarDateMath.isSameMonth(day, month),
                          isToday: AppDate.isSameDay(day, today),
                          isSelected: AppDate.isSameDay(day, selectedDay),
                          hiddenCount: bands.hiddenCounts[day] ?? 0,
                          onOpenWeek: onOpenWeek,
                        ),
                      ),
                  ],
                ),
                // 连续条画在七列之上：一条任务在一周内只有这一块几何体。
                for (final MonthBandSegment segment in bands.segments)
                  Positioned(
                    left: segment.startColumn * columnWidth + inset,
                    top:
                        topPadding +
                        dateRow +
                        segment.lane * laneHeight +
                        laneInset,
                    width: segment.spanColumns * columnWidth - 2 * inset,
                    height: barHeight,
                    child: _MonthTaskBar(
                      segment: segment,
                      onOpenWeek: onOpenWeek,
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// 一个日期格：日号 + 今日/所选形状 +（有隐藏任务时）`+n` 计数。
class _MonthDayCell extends StatelessWidget {
  const _MonthDayCell({
    required this.day,
    required this.inMonth,
    required this.isToday,
    required this.isSelected,
    required this.hiddenCount,
    required this.onOpenWeek,
  });

  final DateTime day;
  final bool inMonth;
  final bool isToday;
  final bool isSelected;

  /// 未显示的任务条数；0 表示当天任务已全部画出。
  final int hiddenCount;
  final ValueChanged<DateTime> onOpenWeek;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    final double dateRow = CalendarMetrics.monthDateRowHeight(context);
    final double circle = dateRow;

    return Semantics(
      container: true,
      button: true,
      selected: isSelected,
      label: <String>[
        AppDate.day(day),
        if (isToday) '今天',
        if (isSelected) '所选日期',
        if (hiddenCount > 0) '还有 $hiddenCount 个任务未显示',
        '点击进入所在周',
      ].join('，'),
      onTap: () => onOpenWeek(day),
      excludeSemantics: true,
      child: GestureDetector(
        key: CalendarKeys.dayCell(day),
        behavior: HitTestBehavior.opaque,
        onTap: () => onOpenWeek(day),
        child: Column(
          children: <Widget>[
            SizedBox(
              height: CalendarMetrics.monthWeekTopPadding(context) + dateRow,
              child: Center(
                child: Container(
                  width: circle,
                  height: circle,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: isToday ? colors.butter : null,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    '${day.day}',
                    style: text.body.copyWith(
                      color: inMonth ? colors.ink : colors.inkMuted,
                      fontWeight: inMonth || isToday || isSelected
                          ? FontWeight.w600
                          : FontWeight.w400,
                    ),
                    maxLines: 1,
                  ),
                ),
              ),
            ),
            Expanded(
              child: Align(
                alignment: Alignment.bottomCenter,
                child: hiddenCount > 0
                    ? _MonthHiddenHint(
                        day: day,
                        hiddenCount: hiddenCount,
                        onTap: onOpenWeek,
                      )
                    : const SizedBox(height: 0),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 连续跨天任务条：周内一根，标题单行；跨周边界用 chevron 表达续接。
class _MonthTaskBar extends StatelessWidget {
  const _MonthTaskBar({required this.segment, required this.onOpenWeek});

  final MonthBandSegment segment;
  final ValueChanged<DateTime> onOpenWeek;

  @override
  Widget build(BuildContext context) {
    final CalendarTask task = segment.task;
    final AppTextStyles text = AppTheme.text(context);
    final Color fill = CalendarTaskTint.fill(context, task);
    final Color ink = AppTheme.colors(context).ink;

    final String label =
        '${task.title}，状态${task.statusLabel}，'
        '${AppDate.day(segment.firstVisibleDay)} 至 '
        '${AppDate.day(segment.lastVisibleDay)}，'
        '开始 ${formatBusinessWallClock(task.start)}，'
        '截止 ${formatBusinessWallClock(task.end)}';

    return Semantics(
      container: true,
      button: true,
      label: label,
      hint: '进入所在周',
      excludeSemantics: true,
      child: GestureDetector(
        key: CalendarKeys.monthTaskBar(task.id, segment.firstVisibleDay),
        behavior: HitTestBehavior.opaque,
        onTap: () => onOpenWeek(segment.weekStart),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: fill,
            borderRadius: AppRadius.chipBorder,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(
              children: <Widget>[
                if (segment.continuesBefore)
                  PaperIcon(PaperGlyph.chevronLeft, size: 12, color: ink),
                Expanded(
                  // 月条名称静态单行省略：不自动滚动，也不接收横向拖动阅读。
                  child: Text(
                    task.title,
                    style: text.dense.copyWith(color: ink),
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (segment.continuesAfter)
                  PaperIcon(PaperGlyph.chevronRight, size: 12, color: ink),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 计数提示：当天任务多于 3 条时出现，形如 `+2`；点击与日期格一致进入所在周。
///
/// 数字是**未显示的任务条数**，不是标题折行数；行高固定，出现与消失都不改变格高。
class _MonthHiddenHint extends StatelessWidget {
  const _MonthHiddenHint({
    required this.day,
    required this.hiddenCount,
    required this.onTap,
  });

  final DateTime day;
  final int hiddenCount;
  final ValueChanged<DateTime> onTap;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);

    return Semantics(
      button: true,
      label: '还有 $hiddenCount 个任务未显示',
      hint: '进入所在周查看完整任务',
      child: GestureDetector(
        key: CalendarKeys.hiddenHint(day),
        behavior: HitTestBehavior.opaque,
        onTap: () => onTap(day),
        child: SizedBox(
          height: CalendarMetrics.monthHintRowHeight(context),
          child: Center(
            child: Text(
              '+$hiddenCount',
              maxLines: 1,
              style: text.dense.copyWith(color: colors.inkMuted, height: 1),
            ),
          ),
        ),
      ),
    );
  }
}
