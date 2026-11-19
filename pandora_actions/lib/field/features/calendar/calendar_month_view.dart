import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/paper_ui.dart';
import '../holiday/holiday_models.dart';
import '../holiday/ui/calendar_holiday_badge.dart';
import 'calendar_compact_action.dart';
import 'calendar_controller.dart';
import 'calendar_date_math.dart';
import 'calendar_layout.dart';
import 'calendar_metrics.dart';
import 'calendar_models.dart';
import 'calendar_period_transition.dart';
import 'calendar_repository.dart';
import 'calendar_status_strip.dart';

/// 任务拖动释放后由页面接管日期变更申请。
class CalendarTaskMoveScope extends InheritedWidget {
  const CalendarTaskMoveScope({
    super.key,
    required this.onMove,
    required super.child,
  });
  final void Function(CalendarTask task, DateTime day) onMove;
  static CalendarTaskMoveScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CalendarTaskMoveScope>();
  @override
  bool updateShouldNotify(CalendarTaskMoveScope oldWidget) =>
      onMove != oldWidget.onMove;
}

/// 月视图日期格的可选日号装饰。
///
/// 只替换日号圆点本身，不改变日期格点击进入所在周的路径；调用方必须同时
/// 提供 [CalendarMonthView.hasJournalDay] 与 [CalendarMonthView.onOpenJournalDay]
/// 才会把日号变成独立的日志全文动作。
typedef CalendarMonthDayDecorator = Widget Function(
  BuildContext context, {
  required DateTime day,
  required bool inMonth,
  required bool isToday,
  required bool isSelected,
});

/// 某日期应显示的「休／班」；null 表示普通日、普通周末、未知或未读取。
typedef CalendarHolidayMarkLookup = CalendarHolidayMark? Function(DateTime day);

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
    this.onOpenWeek,
    this.onSelectDay,
    this.onOpenTask,
    this.onOpenDayTasks,
    required this.onRetry,
    this.dayDecorator,
    this.holidayMarkFor,
    this.hasJournalDay,
    this.onOpenJournalDay,
    this.focusDay,
    this.compact = false,
  });

  /// 可选日号装饰；仅目标员工视图使用。
  final CalendarMonthDayDecorator? dayDecorator;

  /// 可选公共节假日标记查询；null 时不渲染「休／班」。
  final CalendarHolidayMarkLookup? holidayMarkFor;

  /// 某业务日是否存在**已保存**日志。
  ///
  /// 只有该谓词为 true 且提供了 [onOpenJournalDay] 时，日号才会成为独立动作。
  final bool Function(DateTime day)? hasJournalDay;

  /// 打开目标日志既有全文；null 时不渲染可点击日志日号。
  final ValueChanged<DateTime>? onOpenJournalDay;

  /// 目标页固定视口首次显示时将包含该日的周滚到可见区；null 保持原位置。
  final DateTime? focusDay;

  /// 目标人员详情的紧凑月：11dp 任务字、88dp 周行、3 lane；默认关闭。
  final bool compact;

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

  /// 本人月视图：点击日期 / `+n` / 任务条进入对应周。
  ///
  /// 目标员工月视图不传该回调，因此日期格不再是可点击的周入口。
  final ValueChanged<DateTime>? onOpenWeek;

  /// 目标员工月视图：点击日期格只更新 selectedDay，不切换视图。
  final ValueChanged<DateTime>? onSelectDay;

  /// 目标员工月视图：任务条直接打开既有任务详情。null 时任务条走
  /// [onOpenWeek]（本人原行为）。
  final ValueChanged<String>? onOpenTask;

  /// 目标员工月视图：`+n` 打开该日简单任务列表。null 时 `+n` 走
  /// [onOpenWeek]（本人原行为）。
  final ValueChanged<DateTime>? onOpenDayTasks;

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return CheerfulWorkFrame(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          CalendarWeekdayHeader(compact: compact),
          Expanded(
            child: _MonthBody(
              compact: compact,
              grid: grid,
              bands: bands,
              today: today,
              selectedDay: selectedDay,
              phase: phase,
              failure: failure,
              truncated: truncated,
              onOpenWeek: onOpenWeek,
              onSelectDay: onSelectDay,
              onOpenTask: onOpenTask,
              onOpenDayTasks: onOpenDayTasks,
              onRetry: onRetry,
              dayDecorator: dayDecorator,
              holidayMarkFor: holidayMarkFor,
              hasJournalDay: hasJournalDay,
              onOpenJournalDay: onOpenJournalDay,
              focusDay: focusDay,
            ),
          ),
        ],
      ),
    );
  }
}

/// 月份页眉内容：年月选择 + 可选前后月箭头（+ 非本月时的「回到本月」）。
///
/// 由 `FieldCalendarPage` 作为 `PageHeader.contextWidget` 承载，**不另套
/// PageHeader**、不带分割线。PageHeader 提供标准 60dp 高度与左右安全区；
/// 本控件只在其中排内容，日期动作使用图标 + 底部小字的紧凑触点。
///
/// 非本月时「回到本月」在图标底部显示可见「回到本月」小字，同时保留完整
/// 无障碍名称与 tooltip；前后翻月动作由调用方按需启用，并分别显示
/// 「上个月」「下个月」小字。当年月加下拉箭头放不下时（如 360 宽、1.3 字号
/// 且页眉还有新建入口），只收起下拉箭头这一装饰，年月本身不缩字号、不省略年份。
class CalendarMonthHeader extends StatelessWidget {
  const CalendarMonthHeader({
    super.key,
    required this.month,
    required this.showsBackToCurrentMonth,
    required this.onPickMonth,
    this.onPreviousMonth,
    this.onNextMonth,
    required this.onBackToCurrentMonth,
  });

  final DateTime month;
  final bool showsBackToCurrentMonth;
  final VoidCallback onPickMonth;
  final VoidCallback? onPreviousMonth;
  final VoidCallback? onNextMonth;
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

                final showArt =
                    CheerfulSkin.enabled(context) &&
                    MediaQuery.textScalerOf(context).scale(1) <= 1.3 &&
                    constraints.maxWidth >=
                        fullTitleWidth + AppSpace.xxs + AppSpace.lg + 28;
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
                            if (showArt) ...<Widget>[
                              const SizedBox(width: 8),
                              ExcludeSemantics(
                                child: IgnorePointer(
                                  child: SizedBox(
                                    key: const ValueKey(
                                      'cheerful-calendar-art',
                                    ),
                                    width: 20,
                                    height: 20,
                                    child: Center(
                                      child: Container(
                                        width: 12,
                                        height: 3,
                                        decoration: BoxDecoration(
                                          color: colors.mint,
                                          borderRadius: BorderRadius.circular(
                                            2,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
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
          // 回到本月与前后翻月都使用「图标 + 底部小字」的紧凑日期动作。
          if (showsBackToCurrentMonth)
            CalendarCompactLabeledAction(
              key: CalendarKeys.backToCurrentMonth,
              glyph: PaperGlyph.calendar,
              label: '回到本月',
              semanticLabel: '回到本月',
              tooltip: '显示当前月份',
              width: 48,
              onPressed: onBackToCurrentMonth,
            ),
          if (onPreviousMonth != null)
            CalendarCompactLabeledAction(
              key: CalendarKeys.previousMonth,
              glyph: PaperGlyph.chevronLeft,
              label: '上个月',
              semanticLabel: '上一个月',
              tooltip: '显示上一个月',
              width: 48,
              onPressed: onPreviousMonth,
            ),
          if (onNextMonth != null)
            CalendarCompactLabeledAction(
              key: CalendarKeys.nextMonth,
              glyph: PaperGlyph.chevronRight,
              label: '下个月',
              semanticLabel: '下一个月',
              tooltip: '显示下一个月',
              width: 48,
              onPressed: onNextMonth,
            ),
        ],
      ),
    );
  }
}

/// 星期表头 —— 周一起始，使用单字标签与七列严格对齐。
///
/// 本人主月视图与目标人员紧凑月视图共用同一表头；主月视图的连续滚动正文
/// 由 [CalendarWeekdayHeader] 下方的 sliver 承载，表头本身保持固定。
class CalendarWeekdayHeader extends StatelessWidget {
  const CalendarWeekdayHeader({super.key, required this.compact});

  final bool compact;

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
      padding: EdgeInsets.symmetric(
        horizontal: compact
            ? CalendarMetrics.compactMonthPagePadding
            : CalendarMetrics.monthPagePadding,
        vertical: compact ? 2 : AppSpace.xxs,
      ),
      child: Row(
        children: <Widget>[
          for (final String label in _shortLabels)
            Expanded(
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: text.nav.copyWith(
                  color: colors.inkMuted,
                  fontSize: compact
                      ? CalendarMetrics.compactMonthWeekdayFontSize
                      : null,
                  height: compact ? 1 : null,
                ),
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
    required this.compact,
    required this.grid,
    required this.bands,
    required this.today,
    required this.selectedDay,
    required this.phase,
    required this.failure,
    required this.truncated,
    required this.onOpenWeek,
    required this.onSelectDay,
    required this.onOpenTask,
    required this.onOpenDayTasks,
    required this.onRetry,
    required this.dayDecorator,
    required this.holidayMarkFor,
    required this.hasJournalDay,
    required this.onOpenJournalDay,
    required this.focusDay,
  });

  final bool compact;
  final CalendarMonthGrid grid;
  final MonthBandLayout bands;
  final DateTime today;
  final DateTime selectedDay;
  final CalendarPagePhase phase;
  final CalendarFailure? failure;
  final bool truncated;
  final ValueChanged<DateTime>? onOpenWeek;
  final ValueChanged<DateTime>? onSelectDay;
  final ValueChanged<String>? onOpenTask;
  final ValueChanged<DateTime>? onOpenDayTasks;
  final VoidCallback onRetry;
  final CalendarMonthDayDecorator? dayDecorator;
  final CalendarHolidayMarkLookup? holidayMarkFor;
  final bool Function(DateTime day)? hasJournalDay;
  final ValueChanged<DateTime>? onOpenJournalDay;
  final DateTime? focusDay;

  @override
  Widget build(BuildContext context) {
    final EdgeInsets padding = EdgeInsets.symmetric(
      horizontal: compact
          ? CalendarMetrics.compactMonthPagePadding
          : CalendarMetrics.monthPagePadding,
      vertical: compact ? 1 : AppSpace.xxs,
    );

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double minWeekHeight = compact
            ? CalendarMetrics.compactMonthWeekHeight(context)
            : CalendarMetrics.monthWeekHeight(context);
        final double available = math.max(
          0,
          constraints.maxHeight - (compact ? 2 : AppSpace.xxs * 2),
        );
        // 五周月优先把正文高度自然分配；只有低于「日号 + 3 lane + +n 提示行」
        // 的最小周高时，才让整张网格滚动。
        final double weekHeight = math.max(
          minWeekHeight,
          available / grid.weekCount,
        );
        final bool overflows = weekHeight * grid.weekCount > available + 0.5;
        final int focusIndex = focusDay == null
            ? -1
            : grid.days.indexWhere(
                (DateTime day) => CalendarDateMath.isSameDay(day, focusDay!),
              );
        final int focusWeek = focusIndex < 0 ? -1 : focusIndex ~/ 7;
        final Widget weeks = _MonthWeeks(
          compact: compact,
          grid: grid,
          bands: bands,
          today: today,
          selectedDay: selectedDay,
          weekHeight: weekHeight,
          onOpenWeek: onOpenWeek,
          onSelectDay: onSelectDay,
          onOpenTask: onOpenTask,
          onOpenDayTasks: onOpenDayTasks,
          dayDecorator: dayDecorator,
          holidayMarkFor: holidayMarkFor,
          hasJournalDay: hasJournalDay,
          onOpenJournalDay: onOpenJournalDay,
        );

        return Stack(
          children: <Widget>[
            Positioned.fill(
              child: overflows || focusWeek >= 0
                  ? _MonthScrollBody(
                      focusWeek: focusWeek,
                      weekHeight: weekHeight,
                      padding: padding,
                      child: weeks,
                    )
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

class _MonthScrollBody extends StatefulWidget {
  const _MonthScrollBody({
    required this.focusWeek,
    required this.weekHeight,
    required this.padding,
    required this.child,
  });

  final int focusWeek;
  final double weekHeight;
  final EdgeInsets padding;
  final Widget child;

  @override
  State<_MonthScrollBody> createState() => _MonthScrollBodyState();
}

class _MonthScrollBodyState extends State<_MonthScrollBody> {
  final ScrollController _controller = ScrollController();
  bool _scheduled = false;

  @override
  void initState() {
    super.initState();
    _schedule();
  }

  @override
  void didUpdateWidget(_MonthScrollBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusWeek != widget.focusWeek ||
        oldWidget.weekHeight != widget.weekHeight) {
      _schedule();
    }
  }

  void _schedule() {
    if (_scheduled) return;
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      if (!mounted || !_controller.hasClients || widget.focusWeek < 0) return;
      final int topWeek = math.max(0, widget.focusWeek);
      final double target = topWeek * widget.weekHeight;
      _controller.jumpTo(
        math.min(math.max(target, 0), _controller.position.maxScrollExtent),
      );
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    controller: _controller,
    padding: widget.padding,
    child: widget.child,
  );
}

/// 整月七列周行；横向分隔线只在周边界，不画每格竖框。
class _MonthWeeks extends StatelessWidget {
  const _MonthWeeks({
    required this.compact,
    required this.grid,
    required this.bands,
    required this.today,
    required this.selectedDay,
    required this.weekHeight,
    required this.onOpenWeek,
    required this.onSelectDay,
    required this.onOpenTask,
    required this.onOpenDayTasks,
    required this.dayDecorator,
    required this.holidayMarkFor,
    required this.hasJournalDay,
    required this.onOpenJournalDay,
  });

  final bool compact;
  final CalendarMonthGrid grid;
  final MonthBandLayout bands;
  final DateTime today;
  final DateTime selectedDay;
  final double weekHeight;
  final ValueChanged<DateTime>? onOpenWeek;
  final ValueChanged<DateTime>? onSelectDay;
  final ValueChanged<String>? onOpenTask;
  final ValueChanged<DateTime>? onOpenDayTasks;
  final CalendarMonthDayDecorator? dayDecorator;
  final CalendarHolidayMarkLookup? holidayMarkFor;
  final bool Function(DateTime day)? hasJournalDay;
  final ValueChanged<DateTime>? onOpenJournalDay;

  @override
  Widget build(BuildContext context) {
    return Column(
      key: CalendarKeys.monthGrid,
      children: <Widget>[
        for (int week = 0; week < grid.weekCount; week++)
          CalendarMonthWeekRow(
            compact: compact,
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
            onSelectDay: onSelectDay,
            onOpenTask: onOpenTask,
            onOpenDayTasks: onOpenDayTasks,
            dayDecorator: dayDecorator,
            holidayMarkFor: holidayMarkFor,
            hasJournalDay: hasJournalDay,
            onOpenJournalDay: onOpenJournalDay,
          ),
      ],
    );
  }
}

/// 连续月视图/每日事项周覆盖层构建器。
///
/// 返回的 Widget 会被放在一周日期格与任务条之上，由调用方负责命中测试与
/// 拖放；任务月历与人员月历不传该参数，行为保持不变。
typedef CalendarWeekOverlayBuilder = Widget Function(
  BuildContext context,
  DateTime weekStart,
  double weekHeight,
  bool compact,
);

/// 一周七列日期行 —— 整月视图与连续月视图共用。
///
/// 连续月视图按真实周序列惰性构造本控件；任务条只依赖该周七天与已载入任务，
/// 因此跨月边界与月中使用完全相同的排列、样式和点击规则。调用方可用
/// [rowKey] 提供跨月唯一的行 Key（默认仍是当前月份内的周序号）。
class CalendarMonthWeekRow extends StatelessWidget {
  const CalendarMonthWeekRow({
    super.key,
    required this.compact,
    required this.week,
    required this.days,
    required this.bands,
    required this.month,
    required this.today,
    required this.selectedDay,
    required this.weekHeight,
    required this.onOpenWeek,
    required this.onSelectDay,
    required this.onOpenTask,
    required this.onOpenDayTasks,
    required this.dayDecorator,
    this.holidayMarkFor,
    required this.hasJournalDay,
    required this.onOpenJournalDay,
    this.rowKey,
    this.laneCount = MonthCellSummary.maxRows,
    this.weekGeometry,
    this.overlayBuilder,
  });

  final bool compact;
  final int week;
  final List<DateTime> days;
  final MonthWeekBands bands;
  final DateTime month;
  final DateTime today;
  final DateTime selectedDay;
  final double weekHeight;
  final ValueChanged<DateTime>? onOpenWeek;
  final ValueChanged<DateTime>? onSelectDay;
  final ValueChanged<String>? onOpenTask;
  final ValueChanged<DateTime>? onOpenDayTasks;
  final CalendarMonthDayDecorator? dayDecorator;
  final CalendarHolidayMarkLookup? holidayMarkFor;
  final bool Function(DateTime day)? hasJournalDay;
  final ValueChanged<DateTime>? onOpenJournalDay;
  final int laneCount;
  final CalendarWeekGeometry? weekGeometry;
  final CalendarWeekOverlayBuilder? overlayBuilder;

  /// 连续月视图的跨月唯一行 Key；为空时沿用月份内周序号。
  final Key? rowKey;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final CalendarWeekGeometry? geometry = weekGeometry;
    final double dateRow =
        geometry?.dateRowHeight ??
        (compact
            ? CalendarMetrics.compactMonthDateRowHeight(context)
            : CalendarMetrics.monthDateRowHeight(context));
    final double minLaneHeight = compact
        ? CalendarMetrics.compactMonthLaneHeight(context)
        : CalendarMetrics.monthLaneHeight(context);
    final double barHeight = compact
        ? CalendarMetrics.compactMonthBarHeight(context)
        : CalendarMetrics.monthBarHeight(context);
    final double topPadding =
        geometry?.topPadding ??
        (compact
            ? CalendarMetrics.compactMonthWeekTopPadding(context)
            : CalendarMetrics.monthWeekTopPadding(context));
    final double hintHeight = compact
        ? CalendarMetrics.compactMonthHintRowHeight(context)
        : CalendarMetrics.monthHintRowHeight(context);
    // 周行自然分配到的额外高度均分给 lane，日期/+n 提示仍贴周行顶部/底部；
    // 不能低于最小 lane 高。滚动时 weekHeight 就是最小高，布局不变。
    final double computedLaneHeight =
        (weekHeight - topPadding - dateRow - hintHeight) / laneCount;
    final double laneHeight = math.max(minLaneHeight, computedLaneHeight);
    final double laneInset = math.max(0, (laneHeight - barHeight) / 2);
    final double inset = CalendarMetrics.monthBarInset(context);

    return SizedBox(
      key: rowKey ?? CalendarKeys.monthWeekRow(week),
      height: weekHeight,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(
              color: geometry?.ruleColor ?? colors.hairline,
              width: AppStroke.hair,
            ),
          ),
        ),
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final double columnWidth =
                constraints.maxWidth / CalendarDateMath.daysPerWeek;
            return DragTarget<CalendarTask>(
              onWillAcceptWithDetails: (_) =>
                  CalendarTaskMoveScope.maybeOf(context) != null,
              onAcceptWithDetails: (details) {
                final box = context.findRenderObject() as RenderBox;
                final local = box.globalToLocal(details.offset);
                final column = (local.dx / columnWidth).floor().clamp(
                  0,
                  days.length - 1,
                );
                CalendarTaskMoveScope.maybeOf(context)
                    ?.onMove(details.data, days[column]);
              },
              builder: (context, candidates, rejected) => Stack(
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
                            onSelectDay: onSelectDay,
                            onOpenDayTasks: onOpenDayTasks,
                            dayDecorator: dayDecorator,
                            holidayMarkFor: holidayMarkFor,
                            hasJournalDay: hasJournalDay,
                            onOpenJournalDay: onOpenJournalDay,
                            compact: compact,
                            weekGeometry: geometry,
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
                        onOpenTask: onOpenTask,
                        compact: compact,
                      ),
                    ),
                  if (overlayBuilder != null)
                    Positioned.fill(
                      child: overlayBuilder!(
                        context,
                        days.first,
                        weekHeight,
                        compact,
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
}

/// 一个日期格：日号 + 今日/所选形状 +（有隐藏任务时）`+n` 计数。
///
/// 只有「该日有已保存日志」且存在真实全文回调时，才把日号拆成独立的
/// Semantics/点击动作；日期格其余区域仍进入所在周。没有真实回调时保持原来的
/// 整格单一动作，不产生 no-op 或虚假“查看日志”语义。
class _MonthDayCell extends StatelessWidget {
  const _MonthDayCell({
    required this.day,
    required this.inMonth,
    required this.isToday,
    required this.isSelected,
    required this.hiddenCount,
    required this.onOpenWeek,
    required this.onSelectDay,
    required this.onOpenDayTasks,
    required this.dayDecorator,
    this.holidayMarkFor,
    required this.hasJournalDay,
    required this.onOpenJournalDay,
    required this.compact,
    this.weekGeometry,
  });

  final DateTime day;
  final bool inMonth;
  final bool isToday;
  final bool isSelected;

  /// 未显示的任务条数；0 表示当天任务已全部画出。
  final int hiddenCount;
  final ValueChanged<DateTime>? onOpenWeek;
  final ValueChanged<DateTime>? onSelectDay;
  final ValueChanged<DateTime>? onOpenDayTasks;
  final CalendarMonthDayDecorator? dayDecorator;
  final CalendarHolidayMarkLookup? holidayMarkFor;
  final bool Function(DateTime day)? hasJournalDay;
  final ValueChanged<DateTime>? onOpenJournalDay;
  final bool compact;
  final CalendarWeekGeometry? weekGeometry;

  @override
  Widget build(BuildContext context) {
    final CalendarWeekGeometry? geometry = weekGeometry;
    final double dateRow =
        geometry?.dateRowHeight ??
        (compact
            ? CalendarMetrics.compactMonthDateRowHeight(context)
            : CalendarMetrics.monthDateRowHeight(context));
    final double topPadding =
        geometry?.topPadding ??
        (compact
            ? CalendarMetrics.compactMonthWeekTopPadding(context)
            : CalendarMetrics.monthWeekTopPadding(context));
    final bool canOpenWeek = onOpenWeek != null;
    final bool canSelect = !canOpenWeek && onSelectDay != null;
    final bool cellActionable = canOpenWeek || canSelect;
    final VoidCallback? cellAction = canOpenWeek
        ? () => onOpenWeek!(day)
        : canSelect
        ? () => onSelectDay!(day)
        : null;
    final bool hasJournal = hasJournalDay?.call(day) ?? false;
    final bool hasJournalAction =
        hasJournal && onOpenJournalDay != null && hasJournalDay != null;
    final CalendarHolidayMark? holidayMark = holidayMarkFor?.call(day);
    final Widget marker = _marker(context, dateRow);
    // 目标月历没有日期格点击；marker 的数字不进入整格语义，避免重复朗读。
    final Widget visibleMarker = canOpenWeek
        ? marker
        : ExcludeSemantics(child: marker);

    final String cellLabel = <String>[
      AppDate.day(day),
      if (isToday) '今天',
      if (isSelected) '所选日期',
      if (hasJournal) '已写日志',
      if (holidayMark != null) holidayMark.semanticsLabel,
      if (hiddenCount > 0) '还有 $hiddenCount 个任务未显示',
      if (canOpenWeek) '点击进入所在周',
      if (canSelect) '点击选择这一天',
    ].join('，');

    final Widget content = Column(
      children: <Widget>[
        SizedBox(
          height: topPadding + dateRow,
          child: hasJournalAction
              ? null
              : geometry != null
              ? Align(alignment: Alignment.bottomCenter, child: visibleMarker)
              : Center(child: visibleMarker),
        ),
        Expanded(
          child: Align(
            alignment: Alignment.bottomCenter,
            child: hiddenCount > 0
                ? _MonthHiddenHint(
                    day: day,
                    hiddenCount: hiddenCount,
                    onOpenWeek: onOpenWeek,
                    onOpenDayTasks: onOpenDayTasks,
                    compact: compact,
                  )
                : const SizedBox(height: 0),
          ),
        ),
      ],
    );
    final Widget contentWithHoliday = holidayMark == null
        ? content
        : Stack(
            clipBehavior: Clip.none,
            children: <Widget>[
              content,
              Positioned(
                top: topPadding,
                right: 0,
                child: CalendarHolidayBadge(
                  key: CalendarKeys.holidayBadge(day),
                  mark: holidayMark,
                  compact: compact,
                ),
              ),
            ],
          );

    if (cellActionable) {
      final Widget cell = GestureDetector(
        key: CalendarKeys.dayCell(day),
        behavior: HitTestBehavior.opaque,
        onTap: cellAction,
        child: contentWithHoliday,
      );
      if (!hasJournalAction) {
        return Semantics(
          container: true,
          button: true,
          selected: isSelected,
          label: cellLabel,
          hint: canOpenWeek ? '进入所在周' : '选择这一天',
          onTap: cellAction,
          excludeSemantics: true,
          child: cell,
        );
      }
      return Stack(
        children: <Widget>[
          Positioned.fill(
            child: Semantics(
              container: true,
              button: true,
              selected: isSelected,
              label: cellLabel,
              hint: canOpenWeek ? '进入所在周' : '选择这一天',
              onTap: cellAction,
              excludeSemantics: true,
              child: cell,
            ),
          ),
          _journalMarkerAction(
            context,
            dateRow,
            topPadding,
            marker,
            holidayMark,
          ),
        ],
      );
    }

    if (!hasJournalAction) {
      // 目标月历：日期格只读展示；`+n` 自己保留真实动作。
      return Semantics(
        container: true,
        selected: isSelected,
        label: cellLabel,
        child: contentWithHoliday,
      );
    }

    return Stack(
      children: <Widget>[
        Positioned.fill(
          child: Semantics(
            container: true,
            selected: isSelected,
            label: cellLabel,
            child: contentWithHoliday,
          ),
        ),
        _journalMarkerAction(context, dateRow, topPadding, marker, holidayMark),
      ],
    );
  }

  Widget _journalMarkerAction(
    BuildContext context,
    double dateRow,
    double topPadding,
    Widget marker,
    CalendarHolidayMark? holidayMark,
  ) => Positioned(
    top: topPadding,
    left: 0,
    right: 0,
    child: Center(
      child: SizedBox(
        height: dateRow,
        child: Semantics(
          container: true,
          button: true,
          label:
              '${AppDate.day(day)}'
              '${isToday ? '，今天' : ''}'
              '${holidayMark == null ? '' : '，${holidayMark.semanticsLabel}'}'
              '，已写日志，打开日志全文',
          onTap: () => onOpenJournalDay!(day),
          excludeSemantics: true,
          child: GestureDetector(
            key: CalendarKeys.journalDay(day),
            behavior: HitTestBehavior.opaque,
            onTap: () => onOpenJournalDay!(day),
            child: marker,
          ),
        ),
      ),
    ),
  );

  Widget _marker(BuildContext context, double dateRow) {
    final CalendarMonthDayDecorator? decorator = dayDecorator;
    if (decorator != null) {
      return decorator(
        context,
        day: day,
        inMonth: inMonth,
        isToday: isToday,
        isSelected: isSelected,
      );
    }
    final CalendarWeekGeometry? geometry = weekGeometry;
    if (geometry != null) {
      final bool selected = isToday || isSelected;
      final bool weekend = _isWeekend;
      final Color color = inMonth
          ? (weekend
                ? (geometry.weekendDateColor ??
                      AppTheme.colors(context).inkMuted)
                : geometry.dateColor)
          : (weekend
                ? (geometry.adjacentWeekendDateColor ??
                      geometry.adjacentDateColor.withValues(alpha: 0.7))
                : geometry.adjacentDateColor);
      return SizedBox(
        width: dateRow,
        height: dateRow,
        child: Stack(
          alignment: Alignment.center,
          children: <Widget>[
            if (selected)
              Container(
                width: geometry.markerDiameter,
                height: geometry.markerDiameter,
                decoration: BoxDecoration(
                  color: geometry.selectedFill,
                  shape: BoxShape.circle,
                ),
              ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Baseline(
                baseline: geometry.dateBaseline - geometry.topPadding,
                baselineType: TextBaseline.alphabetic,
                child: SizedBox(
                  width: double.infinity,
                  child: Text(
                    '${day.day}',
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    style: TextStyle(
                      fontFamily: AppTheme.fontFamily,
                      fontSize: geometry.dateFontSize,
                      height: 1,
                      color: color,
                      fontWeight: inMonth || selected
                          ? FontWeight.w600
                          : FontWeight.w400,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    final bool weekend = _isWeekend;
    final Color dateColor = inMonth
        ? (weekend ? colors.inkMuted : colors.ink)
        : (weekend ? colors.inkMuted.withValues(alpha: 0.7) : colors.inkMuted);
    return Container(
      width: dateRow,
      height: dateRow,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: isToday ? colors.butter : null,
        shape: BoxShape.circle,
      ),
      child: Text(
        '${day.day}',
        style: text.body.copyWith(
          color: dateColor,
          fontSize: compact ? CalendarMetrics.compactMonthDateFontSize : null,
          height: compact ? 1 : null,
          fontWeight: inMonth || isToday || isSelected
              ? FontWeight.w600
              : FontWeight.w400,
        ),
        maxLines: 1,
      ),
    );
  }

  bool get _isWeekend =>
      day.weekday == DateTime.saturday || day.weekday == DateTime.sunday;
}

/// 连续跨天任务条：周内一根，标题单行；跨周边界用 chevron 表达续接。
class _MonthTaskBar extends StatelessWidget {
  const _MonthTaskBar({
    required this.segment,
    required this.onOpenWeek,
    required this.onOpenTask,
    required this.compact,
  });

  final MonthBandSegment segment;
  final ValueChanged<DateTime>? onOpenWeek;
  final ValueChanged<String>? onOpenTask;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final CalendarTask task = segment.task;
    final AppTextStyles text = AppTheme.text(context);
    final Color fill = CalendarTaskTint.fill(context, task);
    final Color ink = AppColors.readableInk(fill, AppTheme.colors(context).ink);

    final String label =
        '${task.title}，状态${task.statusLabel}，'
        '${AppDate.day(segment.firstVisibleDay)} 至 '
        '${AppDate.day(segment.lastVisibleDay)}，'
        '开始 ${formatBusinessWallClock(task.start)}，'
        '截止 ${formatBusinessWallClock(task.end)}';
    final ValueChanged<String>? taskAction = onOpenTask;
    final ValueChanged<DateTime>? weekAction = onOpenWeek;
    final VoidCallback? onTap = taskAction != null
        ? () => taskAction(task.id)
        : weekAction != null
        ? () => weekAction(segment.weekStart)
        : null;

    final child = Semantics(
      container: true,
      button: onTap != null,
      label: label,
      hint: onTap == null
          ? null
          : taskAction != null
          ? '打开任务详情'
          : '进入所在周',
      excludeSemantics: true,
      child: GestureDetector(
        key: CalendarKeys.monthTaskBar(task.id, segment.firstVisibleDay),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: fill,
            borderRadius: AppRadius.chipBorder,
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: compact ? 2 : 4),
            child: Row(
              children: <Widget>[
                if (segment.continuesBefore)
                  PaperIcon(
                    PaperGlyph.chevronLeft,
                    size: compact ? 9 : 12,
                    color: ink,
                  ),
                Expanded(
                  // 月条名称静态单行省略：不自动滚动，也不接收横向拖动阅读。
                  child: _MonthTaskLabel(
                    title: task.title,
                    style: text.dense.copyWith(
                      color: ink,
                      fontSize: compact
                          ? CalendarMetrics.compactMonthTaskFontSize
                          : null,
                      height: compact ? 1 : null,
                    ),
                  ),
                ),
                if (segment.continuesAfter)
                  PaperIcon(
                    PaperGlyph.chevronRight,
                    size: compact ? 9 : 12,
                    color: ink,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    if (CalendarTaskMoveScope.maybeOf(context) == null) return child;
    return LongPressDraggable<CalendarTask>(
      data: task,
      dragAnchorStrategy: pointerDragAnchorStrategy,
      feedback: Material(
        color: Colors.transparent,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: fill,
            borderRadius: AppRadius.chipBorder,
          ),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Text(task.title, style: text.dense.copyWith(color: ink)),
          ),
        ),
      ),
      child: child,
    );
  }
}

/// 月条标题的静态单行省略。
///
/// Flutter 原生 ellipsis 在「一列窄条 + 大字号」时可能连省略号都不画；这里
/// 先按真实字体/用户字号测量，保证至少画出 `…`，能放下前缀时画「前缀…」。
/// 完整标题仍由外层 Semantics 提供。
class _MonthTaskLabel extends StatelessWidget {
  const _MonthTaskLabel({required this.title, required this.style});

  final String title;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final TextDirection direction = Directionality.of(context);
        final TextScaler scaler = MediaQuery.textScalerOf(context);
        // 常规字号保留原生单行 ellipsis（既有文本合同）；高倍率/极窄条使用
        // 下方实测前缀省略，避免 Flutter 在本项目字体上画出空白的省略处。
        if (scaler.scale(12) <= 12.6) {
          return Text(
            title,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            style: style,
          );
        }

        TextPainter measure(String value) => TextPainter(
          text: TextSpan(text: value, style: style),
          maxLines: 1,
          textDirection: direction,
          textScaler: scaler,
        )..layout();

        final double maxWidth = constraints.maxWidth - 0.5;
        final TextPainter full = measure(title);
        if (maxWidth <= 0 || full.width <= maxWidth) {
          full.dispose();
          return Text(
            title,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.clip,
            style: style,
          );
        }
        full.dispose();

        final TextPainter ellipsis = measure('…');
        final double ellipsisWidth = ellipsis.width;
        ellipsis.dispose();

        String prefix = '';
        final StringBuffer candidate = StringBuffer();
        for (final int rune in title.runes) {
          candidate.writeCharCode(rune);
          final TextPainter measured = measure(candidate.toString());
          final bool fits = measured.width + ellipsisWidth <= maxWidth;
          measured.dispose();
          if (!fits) break;
          prefix = candidate.toString();
        }

        return Text(
          prefix.isEmpty ? '…' : '$prefix…',
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.clip,
          style: style,
        );
      },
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
    required this.onOpenWeek,
    required this.onOpenDayTasks,
    required this.compact,
  });

  final DateTime day;
  final int hiddenCount;
  final ValueChanged<DateTime>? onOpenWeek;
  final ValueChanged<DateTime>? onOpenDayTasks;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    final ValueChanged<DateTime>? dayTasks = onOpenDayTasks;
    final ValueChanged<DateTime>? week = onOpenWeek;
    final VoidCallback? onTap = dayTasks != null
        ? () => dayTasks(day)
        : week != null
        ? () => week(day)
        : null;

    return Semantics(
      button: onTap != null,
      label: '还有 $hiddenCount 个任务未显示',
      hint: onTap == null
          ? null
          : dayTasks != null
          ? '查看当天任务列表'
          : '进入所在周查看完整任务',
      child: GestureDetector(
        key: CalendarKeys.hiddenHint(day),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          height: compact
              ? CalendarMetrics.compactMonthHintRowHeight(context)
              : CalendarMetrics.monthHintRowHeight(context),
          child: Center(
            child: Text(
              '+$hiddenCount',
              maxLines: 1,
              style: text.dense.copyWith(
                color: colors.inkMuted,
                height: 1,
                fontSize: compact
                    ? CalendarMetrics.compactMonthHintFontSize
                    : null,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
