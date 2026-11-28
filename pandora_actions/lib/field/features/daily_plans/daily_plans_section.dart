import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/time/business_time.dart';
import '../../../core/ui/paper_ui.dart';
import '../../../core/ui/cheerful_art.dart';
import '../calendar/calendar_compact_action.dart';
import '../calendar/calendar_controller.dart';
import '../calendar/calendar_date_math.dart';
import '../calendar/calendar_layout.dart';
import '../calendar/calendar_metrics.dart';
import '../calendar/calendar_repository.dart';
import '../calendar/calendar_status_strip.dart';
import '../calendar/calendar_continuous_month_view.dart';
import '../holiday/holiday_store.dart';
import 'daily_plan_editor_sheet.dart';
import 'daily_plan_models.dart';
import 'daily_plan_week_layout.dart';
import 'daily_plans_controller.dart';

/// 首页下方的私有每日事项区。
///
/// 复用连续月视图的周序列与无限滚动；本控件只负责月历覆盖层、两条可见规则、
/// 隐藏事项浮窗、表单入口、状态文案和拖放交互。
class DailyPlansSection extends StatefulWidget {
  const DailyPlansSection({
    super.key,
    required this.controller,
    required this.businessTime,
    this.isVisible = true,
    this.holidayCalendarStore,
  });

  final DailyPlansController controller;
  final BusinessTime businessTime;
  final bool isVisible;
  final HolidayCalendarStore? holidayCalendarStore;

  @override
  State<DailyPlansSection> createState() => DailyPlansSectionState();
}

class DailyPlansSectionState extends State<DailyPlansSection>
    with WidgetsBindingObserver {
  final GlobalKey<CalendarContinuousMonthViewState> _calendarKey =
      GlobalKey<CalendarContinuousMonthViewState>();

  late DateTime _visibleMonth = CalendarDateMath.startOfMonth(
    widget.controller.visibleMonth,
  );

  OverlayEntry? _hiddenEntry;
  DateTime? _hiddenDay;
  List<DailyPlan>? _hiddenInitial;
  LocalHistoryEntry? _hiddenHistoryEntry;
  Timer? _midnightTimer;
  bool _hiddenPanelVisible = true;
  List<DailyPlan>? _hiddenDragSnapshot;

  bool _dragActive = false;
  bool _dragFromPopover = false;
  bool _pointerCanceled = false;
  DateTime? _holidayVisibleFirst;
  DateTime? _holidayVisibleLast;
  DailyPlan? _draggingPlan;
  DateTime? _dragSourceWeek;
  Offset? _lastDragGlobal;
  DateTime? _hoverDay;
  Timer? _edgeTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.controller.addListener(_onPlansChanged);
    _scheduleMidnightSync();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.isVisible) {
        unawaited(widget.controller.ensureLoaded());
      }
    });
  }

  @override
  void didUpdateWidget(DailyPlansSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.controller, widget.controller) ||
        oldWidget.businessTime != widget.businessTime) {
      if (!identical(oldWidget.controller, widget.controller)) {
        oldWidget.controller.removeListener(_onPlansChanged);
        widget.controller.addListener(_onPlansChanged);
      }
      _closeHiddenMenu();
      _stopDrag();
      _visibleMonth = CalendarDateMath.startOfMonth(
        widget.controller.visibleMonth,
      );
      _scheduleMidnightSync();
      _syncTodaySoon();
    }
    if (!oldWidget.isVisible && widget.isVisible) {
      _syncTodaySoon();
      refreshHolidayRange();
    }
    if (oldWidget.isVisible && !widget.isVisible) {
      _closeHiddenMenu();
      _stopDrag();
    }
  }

  void _syncTodaySoon() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      widget.controller.syncToday();
      _scheduleMidnightSync();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || !mounted) return;
    widget.controller.syncToday();
    _scheduleMidnightSync();
    if (widget.isVisible && TickerMode.valuesOf(context).enabled) {
      refreshHolidayRange();
    }
  }

  void _scheduleMidnightSync() {
    _midnightTimer?.cancel();
    final DateTime now = widget.controller.currentInstant;
    final DateTime today = widget.businessTime.dateOfInstant(now);
    final DateTime nextMidnight = widget.businessTime.toInstant(
      DateTime.utc(today.year, today.month, today.day + 1),
    );
    Duration delay = nextMidnight.difference(now);
    if (delay <= Duration.zero) delay = const Duration(milliseconds: 1);
    _midnightTimer = Timer(delay, () {
      if (!mounted) return;
      widget.controller.syncToday();
      _scheduleMidnightSync();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.controller.removeListener(_onPlansChanged);
    _midnightTimer?.cancel();
    _closeHiddenMenu();
    _edgeTimer?.cancel();
    super.dispose();
  }

  DateTime get _defaultCreateDate => widget.controller.today;

  Future<void> _openCreate() async {
    _closeHiddenMenu();
    widget.controller.syncToday();
    _scheduleMidnightSync();
    await showDailyPlanEditor(
      context,
      controller: widget.controller,
      businessTime: widget.businessTime,
      initialDate: _defaultCreateDate,
    );
  }

  Future<void> _openEdit(DailyPlan plan) async {
    _closeHiddenMenu();
    await showDailyPlanEditor(
      context,
      controller: widget.controller,
      businessTime: widget.businessTime,
      plan: plan,
    );
  }

  void _onVisibleRange(DateTime first, DateTime last) {
    widget.controller.ensureRange(first, last);
    _holidayVisibleFirst = first;
    _holidayVisibleLast = last;
    refreshHolidayRange();
  }

  /// 返回首页时按缓存有效期更新当前可见日期的节假日标记。
  void refreshHolidayRange() {
    final HolidayCalendarStore? store = widget.holidayCalendarStore;
    final DateTime? first = _holidayVisibleFirst;
    final DateTime? last = _holidayVisibleLast;
    if (store == null || first == null || last == null) return;
    unawaited(
      store.ensureRange(
        CalendarDateMath.addDays(first, -14),
        CalendarDateMath.addDays(last, 15),
      ),
    );
  }

  void _onVisibleMonth(DateTime month) {
    final DateTime value = CalendarDateMath.startOfMonth(month);
    widget.controller.setVisibleMonth(value);
    if (!CalendarDateMath.isSameMonth(value, _visibleMonth)) {
      setState(() => _visibleMonth = value);
    }
  }

  /// 回到业务当前月，并把日历定位到业务今天；只在非当前月提供。
  void _returnToCurrentMonth() {
    final DateTime today = widget.controller.today;
    final DateTime month = CalendarDateMath.startOfMonth(today);
    widget.controller.setVisibleMonth(month);
    if (!CalendarDateMath.isSameMonth(month, _visibleMonth)) {
      setState(() => _visibleMonth = month);
    }
    _calendarKey.currentState?.scrollToMonth(today, focusDay: today);
  }

  void _closeHiddenMenu() {
    _hiddenDay = null;
    _hiddenInitial = null;
    final LocalHistoryEntry? history = _hiddenHistoryEntry;
    _hiddenHistoryEntry = null;
    if (history != null) history.remove();
    final OverlayEntry? entry = _hiddenEntry;
    _hiddenEntry = null;
    _hiddenPanelVisible = true;
    _hiddenDragSnapshot = null;
    if (entry != null) {
      if (entry.mounted) entry.remove();
      entry.dispose();
    }
  }

  void _onPlansChanged() {
    final DateTime? day = _hiddenDay;
    if (day == null ||
        _dragActive ||
        listEquals(_hiddenInitial, widget.controller.hiddenPlansOnDay(day))) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted &&
          _hiddenDay == day &&
          !_dragActive &&
          !listEquals(
            _hiddenInitial,
            widget.controller.hiddenPlansOnDay(day),
          )) {
        _closeHiddenMenu();
      }
    });
  }

  void _openHiddenMenu(
    BuildContext anchorContext,
    DateTime day,
    List<DailyPlan> hidden,
  ) {
    if (hidden.isEmpty) return;
    _closeHiddenMenu();
    _hiddenDay = day;
    _hiddenInitial = List<DailyPlan>.of(hidden);
    final RenderBox? anchor = anchorContext.findRenderObject() as RenderBox?;
    final RenderBox? overlayBox =
        Overlay.of(context, rootOverlay: true).context.findRenderObject()
            as RenderBox?;
    if (anchor == null || overlayBox == null) return;
    final Rect rect =
        anchor.localToGlobal(Offset.zero, ancestor: overlayBox) & anchor.size;
    final Size screen = overlayBox.size;
    final double scale = _layoutScale(context);
    final double width = math.min(246 * scale, screen.width - 16);
    final double left = (rect.left - width + rect.width).clamp(
      8.0,
      math.max(8.0, screen.width - width - 8),
    );
    final double estimatedHeight = math.min(
      240.0 * scale,
      hidden.length * 49 * scale + 16,
    );
    final double top = rect.bottom + 4 + estimatedHeight <= screen.height - 8
        ? rect.bottom + 4
        : math.max(8.0, rect.top - estimatedHeight - 4);
    _hiddenPanelVisible = true;
    _hiddenEntry = OverlayEntry(
      builder: (BuildContext context) => Positioned(
        left: left,
        top: top,
        width: width,
        child: AnimatedBuilder(
          animation: widget.controller,
          builder: (context, _) => _DailyPlansHiddenMenu(
            key: DailyPlansKeys.hiddenMenu,
            items:
                _hiddenDragSnapshot ?? widget.controller.hiddenPlansOnDay(day),
            visible: _hiddenPanelVisible,
            onClose: _closeHiddenMenu,
            onEdit: (DailyPlan plan) {
              _closeHiddenMenu();
              unawaited(_openEdit(plan));
            },
            onDragStarted: (DailyPlan plan) {
              _hiddenDragSnapshot = widget.controller.hiddenPlansOnDay(day);
              _beginDrag(
                plan,
                fromPopover: true,
                sourceWeek: CalendarDateMath.startOfWeek(
                  widget.businessTime.dateOfInstant(plan.startInstant),
                ),
              );
            },
            onDragUpdate: _updateDrag,
            onDragEnd: _finishDrag,
            onPointerDown: () => _pointerCanceled = false,
            onPointerCancel: () => _pointerCanceled = true,
          ),
        ),
      ),
    );
    Overlay.of(context, rootOverlay: true).insert(_hiddenEntry!);
    final ModalRoute<Object?>? route = ModalRoute.of(context);
    if (route != null) {
      late final LocalHistoryEntry entry;
      entry = LocalHistoryEntry(
        onRemove: () {
          // 系统返回只移除本地历史，不弹出首页路由；手工关闭时先清空
          // 字段再 remove，onRemove 不会重复清理。
          if (identical(_hiddenHistoryEntry, entry)) {
            _hiddenHistoryEntry = null;
            _closeHiddenMenu();
          }
        },
      );
      _hiddenHistoryEntry = entry;
      route.addLocalHistoryEntry(entry);
    }
    setState(() {});
  }

  void _beginDrag(
    DailyPlan plan, {
    required bool fromPopover,
    required DateTime sourceWeek,
  }) {
    _edgeTimer?.cancel();
    _edgeTimer = null;
    setState(() {
      _dragActive = true;
      _dragFromPopover = fromPopover;
      _pointerCanceled = false;
      _draggingPlan = plan;
      _dragSourceWeek = sourceWeek;
      _hoverDay = null;
      _lastDragGlobal = null;
    });
    if (fromPopover) {
      _hiddenPanelVisible = false;
      _hiddenEntry?.markNeedsBuild();
      setState(() {});
    }
  }

  void _updateDrag(DragUpdateDetails details) {
    _lastDragGlobal = details.globalPosition;
    _refreshHoverFromGlobal();
    _ensureEdgeTimer();
  }

  /// 自动滚动后手指可能静止，DragTarget 不会重新命中；每帧按真实指尖和
  /// 最新 scroll offset 重算日期，保证释放时使用当前布局下的实际日期。
  void _refreshHoverFromGlobal() {
    final Offset? position = _lastDragGlobal;
    if (position == null) return;
    final DateTime? day = _calendarKey.currentState?.dayAtGlobalOffset(
      position,
    );
    _setHover(day);
  }

  void _ensureEdgeTimer() {
    if (!_dragActive || _edgeTimer != null) return;
    _edgeTimer = Timer.periodic(const Duration(milliseconds: 16), (_) {
      _tickEdgeScroll();
    });
  }

  void _tickEdgeScroll() {
    if (!mounted || !_dragActive) {
      _edgeTimer?.cancel();
      _edgeTimer = null;
      return;
    }
    final Offset? position = _lastDragGlobal;
    if (position == null) return;
    final RenderBox? box = context.findRenderObject() as RenderBox?;
    if (box == null) return;
    final Rect rect = box.localToGlobal(Offset.zero) & box.size;
    if (position.dx < rect.left || position.dx > rect.right) return;
    const double edge = 48;
    const double step = 10;
    double delta = 0;
    if (position.dy < rect.top + edge && position.dy >= rect.top - 80) {
      delta = -step;
    } else if (position.dy > rect.bottom - edge &&
        position.dy <= rect.bottom + 80) {
      delta = step;
    }
    if (delta != 0) {
      _calendarKey.currentState?.scrollBy(delta);
      _refreshHoverFromGlobal();
    }
  }

  void _finishDrag() {
    final bool fromPopover = _dragFromPopover;
    final bool canceled = _pointerCanceled;
    final DailyPlan? plan = _draggingPlan;
    final DateTime? finalHover = _lastDragGlobal == null
        ? null
        : _calendarKey.currentState?.dayAtGlobalOffset(_lastDragGlobal!);
    _stopDrag();
    if (!canceled && plan != null && finalHover != null) {
      unawaited(_move(plan, finalHover));
    }
    if (fromPopover) {
      _closeHiddenMenu();
    }
  }

  void _stopDrag() {
    _edgeTimer?.cancel();
    _edgeTimer = null;
    if (!mounted) return;
    setState(() {
      _dragActive = false;
      _dragFromPopover = false;
      _pointerCanceled = false;
      _draggingPlan = null;
      _dragSourceWeek = null;
      _lastDragGlobal = null;
      _hoverDay = null;
    });
  }

  void _setHover(DateTime? day) {
    if (_hoverDay == day) return;
    setState(() => _hoverDay = day);
  }

  void _onAccept(DailyPlan plan, DateTime day) {
    // DragTarget 只负责命中反馈；真正落点在 onDragEnd 用最新指尖位置重算，
    // 避免自动滚动后 Flutter 仍沿用旧日期。
    _setHover(day);
  }

  Future<void> _move(DailyPlan plan, DateTime day) async {
    try {
      await widget.controller.move(plan, day);
    } on DailyPlansFailure catch (failure) {
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(SnackBar(content: Text(failure.userMessage)));
    }
  }

  MonthWeekBands _emptyBands(DateTime weekStart) {
    final DateTime start = CalendarDateMath.startOfWeek(weekStart);
    return MonthWeekBands(
      weekIndex: 0,
      weekStart: start,
      segments: const <MonthBandSegment>[],
      hiddenCounts: const <DateTime, int>{},
      laneCount: 0,
    );
  }

  CalendarPagePhase _calendarPhase(DailyPlansPhase phase) => switch (phase) {
    DailyPlansPhase.idle => CalendarPagePhase.idle,
    DailyPlansPhase.loading => CalendarPagePhase.loading,
    DailyPlansPhase.refreshing => CalendarPagePhase.refreshing,
    DailyPlansPhase.ready || DailyPlansPhase.empty => CalendarPagePhase.ready,
    DailyPlansPhase.failed => CalendarPagePhase.failed,
    DailyPlansPhase.denied => CalendarPagePhase.denied,
  };

  Widget _buildStatusOverlay(
    BuildContext context,
    CalendarPagePhase phase,
    CalendarFailure? _,
    bool _,
  ) {
    final DailyPlansFailure? failure = widget.controller.failure;
    if (failure != null && widget.controller.hasCompleteData) {
      return KeyedSubtree(
        key: DailyPlansKeys.status,
        child: _DailyPlansStaleStatus(
          message: '每日事项本次刷新失败：${failure.userMessage}',
          onRetry: () => unawaited(widget.controller.refresh()),
        ),
      );
    }
    final DailyPlansPhase dailyPhase = widget.controller.phase;
    if (dailyPhase == DailyPlansPhase.empty ||
        dailyPhase == DailyPlansPhase.ready ||
        dailyPhase == DailyPlansPhase.idle ||
        dailyPhase == DailyPlansPhase.loading ||
        dailyPhase == DailyPlansPhase.refreshing) {
      return const SizedBox.shrink();
    }
    return KeyedSubtree(
      key: DailyPlansKeys.status,
      child: CalendarStatusStrip(
        phase: _calendarPhase(dailyPhase),

        failedMessage: _dailyPlansFailureMessage(failure),
        deniedMessage: _dailyPlansFailureMessage(failure),
        onRetry: () => unawaited(widget.controller.refresh()),
      ),
    );
  }

  String? _dailyPlansFailureMessage(DailyPlansFailure? failure) {
    final message = failure?.userMessage;
    if (message == null || message.contains('每日事项')) return message;
    return '每日事项：$message';
  }

  Widget _buildWeekOverlay(
    BuildContext context,
    DateTime weekStart,
    double weekHeight,
    bool compact,
  ) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double width = constraints.maxWidth / 7;
        final List<DateTime> days = CalendarDateMath.weekDays(weekStart);
        // 周内连续条由纯布局一次算好；跨周只在周边界分段，跨月不另切段。
        final DailyPlanWeekBands bands = DailyPlanWeekLayout.weekBands(
          weekStart: weekStart,
          plans: widget.controller.plansForWeek(weekStart),
          businessTime: widget.businessTime,
        );
        return Stack(
          children: <Widget>[
            for (int column = 0; column < days.length; column++)
              _dayColumn(
                context,
                column: column,
                width: width,
                weekHeight: weekHeight,
                day: days[column],
                hiddenCount: bands.hiddenCounts[days[column]] ?? 0,
              ),
            for (final DailyPlanSpanSegment segment in bands.segments)
              _spanBar(context, segment, width),
          ],
        );
      },
    );
  }

  /// 单个日期列仍负责拖放命中和 `+n` 浮窗入口；可见横条由周覆盖层统一绘制。
  Widget _dayColumn(
    BuildContext context, {
    required int column,
    required double width,
    required double weekHeight,
    required DateTime day,
    required int hiddenCount,
  }) {
    final List<DailyPlan> hidden = hiddenCount > 0
        ? widget.controller.hiddenPlansOnDay(day)
        : const <DailyPlan>[];
    final bool hovered =
        _hoverDay != null && CalendarDateMath.isSameDay(_hoverDay!, day);
    final AppColors colors = AppTheme.colors(context);
    final HomePalette palette = HomePalette.of(context);
    final double scale = _layoutScale(context);
    // 两条 28 高 lane + 4 gap 后放 +n；只压条厚，不缩周行和日期基线。
    final double pillTop = 38 * scale + 28 * scale * 2 + 4 * scale;
    final double pillHeight = 18 * scale;
    final double pillMaxWidth = (width - 2).clamp(0.0, width);
    final double pillWidth = hiddenCount == 0
        ? 0
        : _hiddenPillWidth(context, hiddenCount, scale, pillMaxWidth);
    return Positioned(
      left: column * width,
      top: 0,
      width: width,
      height: weekHeight,
      child: DragTarget<DailyPlan>(
        key: DailyPlansKeys.dayTarget(day),
        onWillAcceptWithDetails: (DragTargetDetails<DailyPlan> details) =>
            details.data.id > 0,
        onMove: (DragTargetDetails<DailyPlan> _) => _setHover(day),
        onLeave: (_) {
          if (_hoverDay != null &&
              CalendarDateMath.isSameDay(_hoverDay!, day)) {
            _setHover(null);
          }
        },
        onAcceptWithDetails: (DragTargetDetails<DailyPlan> details) =>
            _onAccept(details.data, day),
        builder:
            (
              BuildContext context,
              List<DailyPlan?> candidates,
              List<dynamic> rejected,
            ) {
              return DecoratedBox(
                decoration: BoxDecoration(
                  color: hovered
                      ? colors.butter.withValues(alpha: 0.35)
                      : Colors.transparent,
                ),
                child: Stack(
                  children: <Widget>[
                    if (hiddenCount > 0)
                      Positioned(
                        left: (width - pillWidth) / 2,
                        top: pillTop,
                        width: pillWidth,
                        height: pillHeight,
                        child: Builder(
                          builder: (BuildContext hintContext) => Semantics(
                            button: true,
                            label: '还有 $hiddenCount 条每日事项未显示',
                            hint: '打开隐藏事项列表',
                            child: GestureDetector(
                              key: DailyPlansKeys.hiddenHint(day),
                              behavior: HitTestBehavior.opaque,
                              onTap: hidden.isEmpty
                                  ? null
                                  : () => _openHiddenMenu(
                                      hintContext,
                                      day,
                                      hidden,
                                    ),
                              child: Container(
                                decoration: BoxDecoration(
                                  color: palette.plusPill,
                                  borderRadius: BorderRadius.circular(
                                    9 * scale,
                                  ),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  '+$hiddenCount',
                                  maxLines: 1,
                                  style: TextStyle(
                                    fontFamily: AppTheme.fontFamily,
                                    fontSize: 12,
                                    height: 1,
                                    fontWeight: FontWeight.w600,
                                    color: palette.ink,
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
    );
  }

  /// 画一根周内连续条；同一段只创建一个可点击/可长按拖动的整体。
  Widget _spanBar(
    BuildContext context,
    DailyPlanSpanSegment segment,
    double columnWidth,
  ) {
    final double scale = _layoutScale(context);
    final HomePalette palette = HomePalette.of(context);
    final double barTop = 38 * scale;
    final double barHeight = 28 * scale;
    final double barGap = 4 * scale;
    final double barWidth = (segment.spanColumns * columnWidth - 2).clamp(
      0.0,
      segment.spanColumns * columnWidth,
    );
    return Positioned(
      left: segment.startColumn * columnWidth + 1,
      top: barTop + segment.lane * (barHeight + barGap),
      width: barWidth,
      height: barHeight,
      child: KeyedSubtree(
        key: DailyPlansKeys.barSegment(
          segment.plan.id,
          segment.weekStart,
          segment.startColumn,
        ),
        child: _DailyPlanBar(
          plan: segment.plan,
          palette: palette,
          radius: 9 * scale,
          onTap: () => _openEdit(segment.plan),
          onDragStarted: () => _beginDrag(
            segment.plan,
            fromPopover: false,
            sourceWeek: segment.weekStart,
          ),
          onDragUpdate: _updateDrag,
          onDragEnd: _finishDrag,
        ),
      ),
    );
  }

  double _hiddenPillWidth(
    BuildContext context,
    int hiddenCount,
    double scale,
    double maxWidth,
  ) {
    final TextPainter painter = TextPainter(
      text: TextSpan(
        text: '+$hiddenCount',
        style: const TextStyle(
          fontFamily: AppTheme.fontFamily,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final double width = math.max(28.57 * scale, painter.width + 12 * scale);
    painter.dispose();
    return width.clamp(0.0, maxWidth);
  }

  double _layoutScale(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.3);

  CalendarWeekGeometry _weekGeometry(BuildContext context) {
    final double scale = _layoutScale(context);
    final HomePalette palette = HomePalette.of(context);
    return CalendarWeekGeometry(
      weekHeight: 132 * scale,
      topPadding: 2 * scale,
      dateRowHeight: 36 * scale,
      markerDiameter: 32 * scale,
      dateFontSize: 16,
      dateBaseline: 26 * scale,
      ruleColor: palette.rule,
      dateColor: palette.ink,
      adjacentDateColor: palette.inkFaint,
      weekendDateColor: palette.inkMuted,
      adjacentWeekendDateColor: palette.inkFaint,
      selectedFill: palette.accent,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _pointerCanceled = false,
      onPointerCancel: (_) => _pointerCanceled = true,
      child: AnimatedBuilder(
        animation: Listenable.merge(<Listenable?>[
          widget.controller,
          widget.holidayCalendarStore,
        ]),
        builder: (BuildContext context, Widget? _) {
          final HomePalette palette = HomePalette.of(context);
          final double scale = _layoutScale(context);
          return DecoratedBox(
            key: DailyPlansKeys.calendar,
            decoration: BoxDecoration(
              color: palette.card,
              borderRadius: BorderRadius.circular(25 * scale),
              border: Border.all(
                color: palette.cardBorder,
                width: AppStroke.hair,
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(25 * scale),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _header(context),
                  Expanded(
                    child: NotificationListener<ScrollNotification>(
                      onNotification: (ScrollNotification notification) {
                        if (notification is ScrollStartNotification &&
                            !_dragActive) {
                          _closeHiddenMenu();
                        }
                        return false;
                      },
                      child: CalendarContinuousMonthView(
                        key: _calendarKey,
                        anchorMonth: _visibleMonth,
                        visibleMonth: _visibleMonth,
                        today: widget.controller.today,
                        selectedDay: widget.controller.today,
                        weekBands: _emptyBands,
                        phase: _calendarPhase(widget.controller.phase),
                        failure: null,
                        truncated: false,
                        onOpenWeek: null,
                        onVisibleMonthChanged: _onVisibleMonth,
                        onVisibleRangeChanged: _onVisibleRange,
                        onRetry: () => unawaited(widget.controller.refresh()),
                        laneCount: 2,
                        weekGeometry: _weekGeometry(context),
                        weekdayHeader: _weekdayHeader(context),
                        weekOverlayBuilder: _buildWeekOverlay,
                        statusOverlayBuilder: _buildStatusOverlay,
                        suspendUserScroll: _dragActive,
                        keepAliveWeekStart: _dragSourceWeek,
                        holidayMarkFor: widget.holidayCalendarStore?.markFor,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _weekdayHeader(BuildContext context) {
    final HomePalette palette = HomePalette.of(context);
    final double scale = _layoutScale(context);
    const List<String> labels = <String>['一', '二', '三', '四', '五', '六', '日'];
    return SizedBox(
      height: 40 * scale,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 16 * scale),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            for (final String label in labels)
              Expanded(
                child: Baseline(
                  baseline: 26 * scale,
                  baselineType: TextBaseline.alphabetic,
                  child: SizedBox(
                    width: double.infinity,
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 13,
                        height: 1,
                        fontWeight: FontWeight.w600,
                        color: palette.inkMuted,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _header(BuildContext context) {
    final HomePalette palette = HomePalette.of(context);
    final double scale = _layoutScale(context);
    final bool showBackToCurrentMonth = !CalendarDateMath.isSameMonth(
      _visibleMonth,
      widget.controller.today,
    );
    return SizedBox(
      key: DailyPlansKeys.header,
      height: 112 * scale,
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          return Stack(
            clipBehavior: Clip.none,
            children: <Widget>[
              if (CheerfulSkin.enabled(context) &&
                  constraints.maxWidth >= 320 &&
                  MediaQuery.sizeOf(context).width >= 360 &&
                  MediaQuery.textScalerOf(context).scale(1) <= 1.3)
                Positioned(
                  right: 72 * scale,
                  top: 10 * scale,
                  child: const CheerfulArt(
                    motif: CheerfulMotif.calendar,
                    size: Size(40, 30),
                  ),
                ),

              Positioned(
                left: 16 * scale,
                top: 0,
                right: 16 * scale,
                child: Baseline(
                  baseline: 38 * scale,
                  baselineType: TextBaseline.alphabetic,
                  child: Text(
                    '每日事项',
                    maxLines: 1,
                    style: TextStyle(
                      fontFamily: AppTheme.fontFamily,
                      fontSize: 22,
                      height: 1,
                      fontWeight: FontWeight.w700,
                      color: palette.ink,
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 16 * scale,
                top: 0,
                right: 16 * scale,
                child: Baseline(
                  baseline: 62 * scale,
                  baselineType: TextBaseline.alphabetic,
                  child: Text(
                    '仅自己可见',
                    maxLines: 1,
                    style: TextStyle(
                      fontFamily: AppTheme.fontFamily,
                      fontSize: 12,
                      height: 1,
                      fontWeight: FontWeight.w400,
                      color: palette.inkMuted,
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 16 * scale,
                top: 0,
                right: 16 * scale,
                child: Baseline(
                  baseline: 106 * scale,
                  baselineType: TextBaseline.alphabetic,
                  child: Text(
                    AppDate.month(_visibleMonth),
                    key: DailyPlansKeys.monthLabel,
                    maxLines: 1,
                    style: TextStyle(
                      fontFamily: AppTheme.fontFamily,
                      fontSize: 23,
                      height: 1,
                      fontWeight: FontWeight.w600,
                      color: palette.ink,
                    ),
                  ),
                ),
              ),
              if (showBackToCurrentMonth)
                Positioned(
                  top: 62 * scale,
                  right: 16 * scale,
                  child: CalendarCompactLabeledAction(
                    key: DailyPlansKeys.backToCurrentMonth,
                    glyph: PaperGlyph.calendar,
                    label: '回到本月',
                    semanticLabel: '回到本月',
                    tooltip: '回到本月',
                    width: 64,
                    color: palette.ink,
                    onPressed: _returnToCurrentMonth,
                  ),
                ),
              Positioned(
                right: 4 * scale,
                top: 12 * scale,
                child: _HomePlusButton(
                  key: DailyPlansKeys.addButton,
                  size: 48 * scale,
                  color: palette.ink,
                  onPressed: () => unawaited(_openCreate()),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _HomePlusButton extends StatelessWidget {
  const _HomePlusButton({
    super.key,
    required this.size,
    required this.color,
    required this.onPressed,
  });

  final double size;
  final Color color;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '新建每日事项',
      child: Tooltip(
        message: '新建每日事项',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onPressed,
          child: SizedBox(
            width: size,
            height: size,
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  CustomPaint(
                    size: const Size.square(14),
                    painter: _PlusPainter(color),
                  ),
                  const SizedBox(height: 1),
                  MediaQuery.withClampedTextScaling(
                    maxScaleFactor: AppDims.iconLabelMaxScale,
                    child: ExcludeSemantics(
                      child: Text(
                        '新建',
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: AppTheme.text(context).iconLabel
                            .copyWith(color: color),
                      ),
                    ),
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

class _PlusPainter extends CustomPainter {
  const _PlusPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..color = color
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    final Offset center = size.center(Offset.zero);
    final double half = size.width / 2;
    canvas.drawLine(
      Offset(center.dx - half, center.dy),
      Offset(center.dx + half, center.dy),
      paint,
    );
    canvas.drawLine(
      Offset(center.dx, center.dy - half),
      Offset(center.dx, center.dy + half),
      paint,
    );
  }

  @override
  bool shouldRepaint(_PlusPainter oldDelegate) => oldDelegate.color != color;
}

class _DailyPlanBar extends StatelessWidget {
  const _DailyPlanBar({
    required this.plan,
    required this.palette,
    required this.radius,
    required this.onTap,
    required this.onDragStarted,
    required this.onDragUpdate,
    required this.onDragEnd,
  });

  final DailyPlan plan;
  final HomePalette palette;
  final double radius;
  final VoidCallback onTap;
  final VoidCallback onDragStarted;
  final ValueChanged<DragUpdateDetails> onDragUpdate;
  final VoidCallback onDragEnd;

  @override
  Widget build(BuildContext context) {
    final TextStyle style = TextStyle(
      fontFamily: AppTheme.fontFamily,
      fontSize: 11.5,
      height: 13 / 11.5,
      fontWeight: FontWeight.w400,
      color: palette.ink,
    );
    final Widget child = Material(
      color: palette.itemFill,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radius),
        side: BorderSide(
          color: palette.itemBorder.withValues(
            alpha: HomePalette.itemBorderOpacity,
          ),
          width: .6,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 1),
          child: Center(
            child: Text(
              plan.content,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: style,
            ),
          ),
        ),
      ),
    );
    return Semantics(
      button: true,
      label: '${plan.content}，打开每日事项编辑',
      child: LongPressDraggable<DailyPlan>(
        key: DailyPlansKeys.bar(plan.id),
        data: plan,
        feedback: Material(
          color: Colors.transparent,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 220),
            child: Material(
              color: palette.card,
              elevation: 6,
              borderRadius: BorderRadius.circular(10),
              child: Padding(
                padding: const EdgeInsets.all(AppSpace.xs),
                child: Text(
                  plan.content,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: style.copyWith(fontSize: 12, color: palette.ink),
                ),
              ),
            ),
          ),
        ),
        childWhenDragging: Opacity(opacity: 0.3, child: child),
        onDragStarted: onDragStarted,
        onDragUpdate: onDragUpdate,
        onDragEnd: (_) => onDragEnd(),
        child: child,
      ),
    );
  }
}

class _DailyPlansHiddenMenu extends StatelessWidget {
  const _DailyPlansHiddenMenu({
    super.key,
    required this.items,
    required this.visible,
    required this.onClose,
    required this.onEdit,
    required this.onDragStarted,
    required this.onDragUpdate,
    required this.onDragEnd,
    required this.onPointerDown,
    required this.onPointerCancel,
  });

  final List<DailyPlan> items;
  final bool visible;
  final VoidCallback onClose;
  final ValueChanged<DailyPlan> onEdit;
  final ValueChanged<DailyPlan> onDragStarted;
  final ValueChanged<DragUpdateDetails> onDragUpdate;
  final VoidCallback onDragEnd;
  final VoidCallback onPointerDown;
  final VoidCallback onPointerCancel;

  @override
  Widget build(BuildContext context) {
    final HomePalette palette = HomePalette.of(context);
    final Widget panel = Material(
      color: palette.card,
      elevation: 6,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: palette.cardBorder, width: AppStroke.hair),
      ),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 240),
        child: ListView.separated(
          shrinkWrap: true,
          padding: const EdgeInsets.symmetric(vertical: 4),
          itemCount: items.length,
          separatorBuilder: (_, _) => Divider(
            height: AppStroke.hair,
            color: palette.rule.withValues(alpha: .6),
          ),
          itemBuilder: (BuildContext context, int index) {
            final DailyPlan plan = items[index];
            return LongPressDraggable<DailyPlan>(
              key: DailyPlansKeys.hiddenItem(plan.id),
              data: plan,
              feedback: Material(
                color: Colors.transparent,
                child: Material(
                  color: palette.card,
                  elevation: 6,
                  borderRadius: BorderRadius.circular(10),
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpace.xs),
                    child: Text(
                      plan.content,
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 15,
                        color: palette.ink,
                      ),
                    ),
                  ),
                ),
              ),
              childWhenDragging: Opacity(
                opacity: 0.3,
                child: _row(context, plan, palette),
              ),
              onDragStarted: () => onDragStarted(plan),
              onDragUpdate: onDragUpdate,
              onDragEnd: (_) => onDragEnd(),
              child: _row(context, plan, palette),
            );
          },
        ),
      ),
    );
    return Listener(
      onPointerDown: (_) => onPointerDown(),
      onPointerCancel: (_) => onPointerCancel(),
      child: TapRegion(
        onTapOutside: visible ? (_) => onClose() : null,
        child: IgnorePointer(
          ignoring: !visible,
          child: Opacity(opacity: visible ? 1 : 0, child: panel),
        ),
      ),
    );
  }

  Widget _row(BuildContext context, DailyPlan plan, HomePalette palette) {
    return InkWell(
      onTap: () => onEdit(plan),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Text(
                plan.content,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 15,
                  height: 1.4,
                  color: palette.ink,
                ),
              ),
            ),
            const SizedBox(width: 8),
            PaperIcon(
              PaperGlyph.chevronRight,
              size: 18,
              color: palette.inkMuted,
            ),
          ],
        ),
      ),
    );
  }
}

class _DailyPlansStaleStatus extends StatelessWidget {
  const _DailyPlansStaleStatus({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    return Material(
      color: colors.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.fieldBorder,
        side: BorderSide(color: colors.hairline, width: AppStroke.hair),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpace.sm,
          vertical: AppSpace.xs,
        ),
        child: Row(
          children: <Widget>[
            PaperIcon(
              PaperGlyph.warning,
              size: AppSpace.md,
              color: colors.danger,
            ),
            const SizedBox(width: AppSpace.iconText),
            Expanded(
              child: Text(
                message,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: text.dense,
              ),
            ),
            TextButton(onPressed: onRetry, child: const Text('重试')),
          ],
        ),
      ),
    );
  }
}
