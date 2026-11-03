import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/time/business_time.dart';
import '../../../core/ui/paper_ui.dart';
import '../calendar/calendar_controller.dart';
import '../calendar/calendar_date_math.dart';
import '../calendar/calendar_layout.dart';
import '../calendar/calendar_metrics.dart';
import '../calendar/calendar_repository.dart';
import '../calendar/calendar_status_strip.dart';
import '../calendar/calendar_continuous_month_view.dart';
import 'daily_plan_editor_sheet.dart';
import 'daily_plan_models.dart';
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
  });

  final DailyPlansController controller;
  final BusinessTime businessTime;
  final bool isVisible;

  @override
  State<DailyPlansSection> createState() => _DailyPlansSectionState();
}

class _DailyPlansSectionState extends State<DailyPlansSection>
    with WidgetsBindingObserver {
  final GlobalKey<CalendarContinuousMonthViewState> _calendarKey =
      GlobalKey<CalendarContinuousMonthViewState>();

  late DateTime _visibleMonth = CalendarDateMath.startOfMonth(
    widget.controller.visibleMonth,
  );

  OverlayEntry? _hiddenEntry;
  LocalHistoryEntry? _hiddenHistoryEntry;
  Timer? _midnightTimer;
  bool _hiddenPanelVisible = true;

  bool _dragActive = false;
  bool _dragFromPopover = false;
  bool _pointerCanceled = false;
  DailyPlan? _draggingPlan;
  DateTime? _dragSourceWeek;
  Offset? _lastDragGlobal;
  DateTime? _hoverDay;
  Timer? _edgeTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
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
  }

  void _onVisibleMonth(DateTime month) {
    final DateTime value = CalendarDateMath.startOfMonth(month);
    widget.controller.setVisibleMonth(value);
    if (!CalendarDateMath.isSameMonth(value, _visibleMonth)) {
      setState(() => _visibleMonth = value);
    }
  }

  void _closeHiddenMenu() {
    final LocalHistoryEntry? history = _hiddenHistoryEntry;
    _hiddenHistoryEntry = null;
    if (history != null) history.remove();
    final OverlayEntry? entry = _hiddenEntry;
    _hiddenEntry = null;
    _hiddenPanelVisible = true;
    if (entry != null) {
      if (entry.mounted) entry.remove();
      entry.dispose();
    }
  }

  void _openHiddenMenu(
    BuildContext anchorContext,
    DateTime day,
    List<DailyPlan> hidden,
  ) {
    if (hidden.isEmpty) return;
    _closeHiddenMenu();
    final RenderBox? anchor = anchorContext.findRenderObject() as RenderBox?;
    final RenderBox? overlayBox =
        Overlay.of(context, rootOverlay: true).context.findRenderObject()
            as RenderBox?;
    if (anchor == null || overlayBox == null) return;
    final Rect rect =
        anchor.localToGlobal(Offset.zero, ancestor: overlayBox) & anchor.size;
    final Size screen = overlayBox.size;
    final double width = math.min(280, screen.width - 16);
    final double left = (rect.left - width + rect.width).clamp(
      8.0,
      math.max(8.0, screen.width - width - 8),
    );
    final double estimatedHeight = math.min(240.0, hidden.length * 48 + 16);
    final double top = rect.bottom + 4 + estimatedHeight <= screen.height - 8
        ? rect.bottom + 4
        : math.max(8.0, rect.top - estimatedHeight - 4);
    _hiddenPanelVisible = true;
    _hiddenEntry = OverlayEntry(
      builder: (BuildContext context) => Positioned(
        left: left,
        top: top,
        width: width,
        child: _DailyPlansHiddenMenu(
          key: DailyPlansKeys.hiddenMenu,
          items: hidden,
          visible: _hiddenPanelVisible,
          onClose: _closeHiddenMenu,
          onEdit: (DailyPlan plan) {
            _closeHiddenMenu();
            unawaited(_openEdit(plan));
          },
          onDragStarted: (DailyPlan plan) => _beginDrag(
            plan,
            fromPopover: true,
            sourceWeek: CalendarDateMath.startOfWeek(
              widget.businessTime.dateOfInstant(plan.startInstant),
            ),
          ),
          onDragUpdate: _updateDrag,
          onDragEnd: _finishDrag,
          onPointerDown: () => _pointerCanceled = false,
          onPointerCancel: () => _pointerCanceled = true,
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
          message: '本次刷新失败：${failure.userMessage}',
          onRetry: () => unawaited(widget.controller.refresh()),
        ),
      );
    }
    final DailyPlansPhase dailyPhase = widget.controller.phase;
    if (dailyPhase == DailyPlansPhase.empty) {
      return const KeyedSubtree(
        key: DailyPlansKeys.status,
        child: _DailyPlansEmptyHint(),
      );
    }
    if (dailyPhase == DailyPlansPhase.ready ||
        dailyPhase == DailyPlansPhase.idle) {
      return const SizedBox.shrink();
    }
    return KeyedSubtree(
      key: DailyPlansKeys.status,
      child: CalendarStatusStrip(
        phase: _calendarPhase(dailyPhase),
        loadingLabel: '正在读取本月每日事项…',
        refreshingLabel: '正在刷新本月每日事项…',
        failedMessage: failure?.userMessage,
        deniedMessage: failure?.userMessage,
        onRetry: () => unawaited(widget.controller.refresh()),
      ),
    );
  }

  Widget _buildWeekOverlay(
    BuildContext context,
    DateTime weekStart,
    double weekHeight,
    bool compact,
  ) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double topPadding = compact
            ? CalendarMetrics.compactMonthWeekTopPadding(context)
            : CalendarMetrics.monthWeekTopPadding(context);
        final double dateRow = compact
            ? CalendarMetrics.compactMonthDateRowHeight(context)
            : CalendarMetrics.monthDateRowHeight(context);
        final double hintHeight = compact
            ? CalendarMetrics.compactMonthHintRowHeight(context)
            : CalendarMetrics.monthHintRowHeight(context);
        final double bodyHeight =
            weekHeight - topPadding - dateRow - hintHeight;
        final double laneHeight = bodyHeight / 2;
        final double width = constraints.maxWidth / 7;
        return Stack(
          children: <Widget>[
            for (int column = 0; column < 7; column++)
              _dayColumn(
                context,
                column: column,
                width: width,
                top: topPadding + dateRow,
                height: bodyHeight + hintHeight,
                laneHeight: laneHeight,
                hintHeight: hintHeight,
                day: CalendarDateMath.addDays(weekStart, column),
              ),
          ],
        );
      },
    );
  }

  Widget _dayColumn(
    BuildContext context, {
    required int column,
    required double width,
    required double top,
    required double height,
    required double laneHeight,
    required double hintHeight,
    required DateTime day,
  }) {
    final List<DailyPlan> visible = widget.controller.visiblePlansOnDay(day);
    final List<DailyPlan> hidden = widget.controller.hiddenPlansOnDay(day);
    final bool hovered =
        _hoverDay != null && CalendarDateMath.isSameDay(_hoverDay!, day);
    final AppColors colors = AppTheme.colors(context);
    return Positioned(
      left: column * width,
      top: top,
      width: width,
      height: height,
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
              return Container(
                color: hovered
                    ? colors.butter.withValues(alpha: 0.35)
                    : Colors.transparent,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    SizedBox(
                      height: laneHeight,
                      child: visible.isNotEmpty
                          ? _DailyPlanBar(
                              plan: visible.first,
                              onTap: () => _openEdit(visible.first),
                              onDragStarted: () => _beginDrag(
                                visible.first,
                                fromPopover: false,
                                sourceWeek: CalendarDateMath.startOfWeek(day),
                              ),
                              onDragUpdate: _updateDrag,
                              onDragEnd: _finishDrag,
                            )
                          : const SizedBox.shrink(),
                    ),
                    SizedBox(
                      height: laneHeight,
                      child: visible.length > 1
                          ? _DailyPlanBar(
                              plan: visible[1],
                              onTap: () => _openEdit(visible[1]),
                              onDragStarted: () => _beginDrag(
                                visible[1],
                                fromPopover: false,
                                sourceWeek: CalendarDateMath.startOfWeek(day),
                              ),
                              onDragUpdate: _updateDrag,
                              onDragEnd: _finishDrag,
                            )
                          : const SizedBox.shrink(),
                    ),
                    SizedBox(
                      height: hintHeight,
                      child: hidden.isEmpty
                          ? const SizedBox.shrink()
                          : Builder(
                              builder: (BuildContext hintContext) => Semantics(
                                button: true,
                                label: '还有 ${hidden.length} 条每日事项未显示',
                                hint: '打开隐藏事项列表',
                                child: GestureDetector(
                                  key: DailyPlansKeys.hiddenHint(day),
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () =>
                                      _openHiddenMenu(hintContext, day, hidden),
                                  child: Center(
                                    child: Text(
                                      '+${hidden.length}',
                                      maxLines: 1,
                                      style: AppTheme.text(context).dense
                                          .copyWith(
                                            color: colors.inkMuted,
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
    );
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _pointerCanceled = false,
      onPointerCancel: (_) => _pointerCanceled = true,
      child: AnimatedBuilder(
        animation: widget.controller,
        builder: (BuildContext context, Widget? _) {
          return Column(
            key: DailyPlansKeys.calendar,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _header(context),
              const SizedBox(height: AppSpace.xxs),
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
                    weekOverlayBuilder: _buildWeekOverlay,
                    statusOverlayBuilder: _buildStatusOverlay,
                    suspendUserScroll: _dragActive,
                    keepAliveWeekStart: _dragSourceWeek,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _header(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    return Row(
      key: DailyPlansKeys.header,
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                '每日事项',
                style: text.body.copyWith(fontWeight: FontWeight.w600),
              ),
              Text('仅自己可见', style: text.dense.copyWith(color: colors.inkMuted)),
            ],
          ),
        ),
        Text(
          AppDate.month(_visibleMonth),
          key: DailyPlansKeys.monthLabel,
          style: text.dense.copyWith(color: colors.inkMuted),
        ),
        const SizedBox(width: AppSpace.xs),
        PaperIconButton(
          key: DailyPlansKeys.addButton,
          glyph: PaperGlyph.plus,
          semanticLabel: '新建每日事项',
          tooltip: '新建每日事项',
          onPressed: () => unawaited(_openCreate()),
        ),
      ],
    );
  }
}

class _DailyPlanBar extends StatelessWidget {
  const _DailyPlanBar({
    required this.plan,
    required this.onTap,
    required this.onDragStarted,
    required this.onDragUpdate,
    required this.onDragEnd,
  });

  final DailyPlan plan;
  final VoidCallback onTap;
  final VoidCallback onDragStarted;
  final ValueChanged<DragUpdateDetails> onDragUpdate;
  final VoidCallback onDragEnd;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final AppColors colors = AppTheme.colors(context);
        final AppTextStyles text = AppTheme.text(context);
        // 360×800、1.3 字号时 lane 约 31.2；保持 text.dense 原字号，
        // 只收紧行高和 padding，让自然 ellipsis 有足够高度和宽度。
        final bool tightLane = constraints.maxHeight < 34;
        final TextStyle style = text.dense.copyWith(
          color: colors.ink,
          height: tightLane ? 1.2 : null,
        );
        final Widget child = Material(
          color: colors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: AppRadius.chipBorder,
            side: BorderSide(color: colors.hairline, width: AppStroke.hair),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: tightLane ? 1 : AppSpace.xxs,
                vertical: tightLane ? 0 : 1,
              ),
              child: Text(
                plan.content,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: style,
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
                  color: colors.surface,
                  elevation: 6,
                  borderRadius: AppRadius.chipBorder,
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpace.xs),
                    child: Text(
                      plan.content,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.dense,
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
      },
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
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    final Widget panel = Material(
      color: colors.surface,
      elevation: 6,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.cardBorder,
        side: BorderSide(color: colors.hairline, width: AppStroke.hair),
      ),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 240),
        child: ListView.separated(
          shrinkWrap: true,
          padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs),
          itemCount: items.length,
          separatorBuilder: (_, _) =>
              Divider(height: AppStroke.hair, color: colors.hairline),
          itemBuilder: (BuildContext context, int index) {
            final DailyPlan plan = items[index];
            return LongPressDraggable<DailyPlan>(
              key: DailyPlansKeys.hiddenItem(plan.id),
              data: plan,
              feedback: Material(
                color: Colors.transparent,
                child: Material(
                  color: colors.surface,
                  elevation: 6,
                  borderRadius: AppRadius.chipBorder,
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpace.xs),
                    child: Text(plan.content, style: text.dense),
                  ),
                ),
              ),
              childWhenDragging: Opacity(
                opacity: 0.3,
                child: _row(context, plan, colors, text),
              ),
              onDragStarted: () => onDragStarted(plan),
              onDragUpdate: onDragUpdate,
              onDragEnd: (_) => onDragEnd(),
              child: _row(context, plan, colors, text),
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

  Widget _row(
    BuildContext context,
    DailyPlan plan,
    AppColors colors,
    AppTextStyles text,
  ) {
    return InkWell(
      onTap: () => onEdit(plan),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpace.sm,
          vertical: AppSpace.xs,
        ),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Text(
                plan.content,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: text.dense.copyWith(color: colors.ink),
              ),
            ),
            const PaperIcon(PaperGlyph.chevronRight, size: AppIconSize.action),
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

class _DailyPlansEmptyHint extends StatelessWidget {
  const _DailyPlansEmptyHint();

  @override
  Widget build(BuildContext context) {
    final AppTextStyles text = AppTheme.text(context);
    return Text(
      '本月还没有每日事项，点击 + 新建',
      style: text.dense,
      textAlign: TextAlign.center,
    );
  }
}
