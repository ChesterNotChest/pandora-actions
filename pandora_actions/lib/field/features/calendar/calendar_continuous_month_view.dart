import 'dart:math' as math;

import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;

import '../../../core/theme/app_theme.dart';
import 'calendar_controller.dart';
import 'calendar_date_math.dart';
import 'calendar_layout.dart';
import 'calendar_metrics.dart';
import 'calendar_month_view.dart';
import 'calendar_period_transition.dart';
import 'calendar_repository.dart';
import 'calendar_status_strip.dart';

/// 替换共享视图状态浮层的可选构建器。
typedef CalendarStatusOverlayBuilder = Widget Function(
  BuildContext context,
  CalendarPagePhase phase,
  CalendarFailure? failure,
  bool truncated,
);

/// 本人主月视图 —— **按真实周序列连续纵向滚动**的月历。
///
/// 结构：
/// * 页眉中的 `YYYY.MM` 仍由外层 `PageHeader` 承载，本控件只负责星期表头与正文；
/// * 正文用 [CustomScrollView.center] 把「当前月首周」放在零滚动位置：
///   center 之前的 sliver 向过去惰性延伸，center 之后的 sliver 向未来延伸，
///   两端都随滚动按周增长，不依赖固定日期区间；
/// * 每一行就是 [CalendarMonthWeekRow]，与整月视图共用日期格、连续任务条和点击
///   规则，因此跨月边界不会出现第二套样式或断条；
/// * 月份标识按当前顶部周的真实日期更新，不把滚动吸附到月初/月末。
class CalendarContinuousMonthView extends StatefulWidget {
  const CalendarContinuousMonthView({
    super.key,
    required this.anchorMonth,
    required this.visibleMonth,
    required this.today,
    required this.selectedDay,
    required this.weekBands,
    required this.phase,
    required this.failure,
    required this.truncated,
    required this.onOpenWeek,
    required this.onVisibleMonthChanged,
    required this.onVisibleRangeChanged,
    required this.onRetry,
    this.compact = false,
    this.initialFocusDay,
    this.onSelectDay,
    this.onOpenTask,
    this.onOpenDayTasks,
    this.dayDecorator,
    this.holidayMarkFor,
    this.hasJournalDay,
    this.onOpenJournalDay,
    this.laneCount = MonthCellSummary.maxRows,
    this.weekGeometry,
    this.weekdayHeader,
    this.weekOverlayBuilder,
    this.statusOverlayBuilder,
    this.suspendUserScroll = false,
    this.keepAliveWeekStart,
  });

  /// 首次挂载时作为零滚动位置的月份；后续页眉月份变化不改变滚动原点。
  final DateTime anchorMonth;

  /// 当前页眉月份，仅用于日期格「本月 / 相邻月」的文字层级。
  final DateTime visibleMonth;

  final DateTime today;
  final DateTime selectedDay;

  /// 某周（任意一天）的连续任务条布局；由控制器按真实日期序列计算。
  final MonthWeekBands Function(DateTime weekStart) weekBands;

  final CalendarPagePhase phase;
  final CalendarFailure? failure;
  final bool truncated;

  final ValueChanged<DateTime>? onOpenWeek;
  final ValueChanged<DateTime> onVisibleMonthChanged;
  final void Function(DateTime firstVisibleDay, DateTime lastVisibleDay)
  onVisibleRangeChanged;
  final VoidCallback onRetry;
  final bool compact;
  final DateTime? initialFocusDay;
  final ValueChanged<DateTime>? onSelectDay;
  final ValueChanged<String>? onOpenTask;
  final ValueChanged<DateTime>? onOpenDayTasks;
  final CalendarMonthDayDecorator? dayDecorator;
  final CalendarHolidayMarkLookup? holidayMarkFor;
  final bool Function(DateTime day)? hasJournalDay;
  final ValueChanged<DateTime>? onOpenJournalDay;

  /// 任务月历默认 3；每日事项传 2，周行只预留两条可见 lane。
  final int laneCount;

  /// 可选几何/样式覆盖；null 时保持共享日历默认周高与日期圆。
  final CalendarWeekGeometry? weekGeometry;

  /// 可选星期表头；null 时保持共享 [CalendarWeekdayHeader]。
  final Widget? weekdayHeader;

  /// 可选周覆盖层：每日事项绘制两条与 `+n`；任务/人员月历为 null。
  final CalendarWeekOverlayBuilder? weekOverlayBuilder;

  /// 可选状态浮层：每日事项可替换任务状态文案；null 保持原状态条。
  final CalendarStatusOverlayBuilder? statusOverlayBuilder;

  /// 拖动进行中暂停用户手势滚动，程序化 [scrollBy] 仍可用。
  final bool suspendUserScroll;

  /// 拖动源所在周；提供时让该周在拖动期间保持挂载，避免源 Draggable 因
  /// 自动滚动离开缓存被卸载而丢失后续 update/end 回调。
  final DateTime? keepAliveWeekStart;

  @override
  State<CalendarContinuousMonthView> createState() =>
      CalendarContinuousMonthViewState();
}

class CalendarContinuousMonthViewState
    extends State<CalendarContinuousMonthView> {
  /// 用于把任意日期换算成连续周序号；1970-01-05 是周一。
  static final DateTime _epochMonday = DateTime.utc(1970, 1, 5);

  /// 初始向两端的周数（约十年）。到边缘前会继续增长，因此不是可访问上限。
  static const int _initialWeekCount = 520;
  static const int _weekGrowth = 52;
  static const int _weekGrowthMargin = 8;

  final GlobalKey _centerKey = GlobalKey();
  final GlobalKey _scrollViewportKey = GlobalKey();
  final ScrollController _scrollController = ScrollController();

  late final int _centerWeekIndex;

  int _backwardCount = _initialWeekCount;
  int _forwardCount = _initialWeekCount;

  double _weekHeight = 0;
  DateTime? _lastVisibleStart;
  DateTime? _lastVisibleEnd;
  DateTime? _lastVisibleMonth;
  DateTime? _pendingMonth;
  DateTime? _pendingFocusDay;
  bool _pendingAnimate = true;

  /// 显式导航（箭头/年月面板/回到本月）正在滑向的目标月份。
  ///
  /// 滑入过程中滚过中间月份时，页眉保持目标月份不变；到达目标或用户接管
  /// 拖动后清除，随后继续由真实滚动位置驱动页眉。
  DateTime? _navigatingMonth;
  bool _initialFocusApplied = false;
  bool _initialSyncScheduled = false;
  bool _growForwardScheduled = false;
  bool _growBackwardScheduled = false;

  @override
  void initState() {
    super.initState();
    _centerWeekIndex = _weekIndexForDate(
      CalendarDateMath.startOfWeek(
        CalendarDateMath.startOfMonth(widget.anchorMonth),
      ),
    );
    _scrollController.addListener(_onScroll);
    _scheduleInitialSync();
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  /// 从当前滚动位置跳到目标月份的首周，供前后月箭头、年月面板与「回到本月」使用。
  void scrollToMonth(
    DateTime month, {
    bool animate = true,
    DateTime? focusDay,
  }) {
    if (!mounted) return;
    final DateTime first = CalendarDateMath.startOfWeek(
      CalendarDateMath.startOfMonth(month),
    );
    final int targetWeek = focusDay == null
        ? _weekIndexForDate(first)
        : math.max(_weekIndexForDate(first), _weekIndexForDate(focusDay) - 1);
    // 明确导航（箭头/年月面板/回到本月）立即把页眉指向目标月份；正文仍按
    // 真实滚动位置连续滑入，不产生整月卡扣。连续手势滚动则继续由滚动位置
    // 驱动月份，不在这里改页眉。
    final DateTime targetMonth = CalendarDateMath.startOfMonth(month);
    _navigatingMonth = targetMonth;
    if (!CalendarDateMath.isSameMonth(targetMonth, widget.visibleMonth)) {
      _lastVisibleMonth = targetMonth;
      widget.onVisibleMonthChanged(targetMonth);
    }
    if (_weekHeight <= 0 || !_scrollController.hasClients) {
      _pendingMonth = month;
      _pendingFocusDay = focusDay;
      _pendingAnimate = animate;
      _scheduleInitialSync();
      return;
    }
    final bool grew = _ensureWeekCounts(targetWeek);
    final double target = (targetWeek - _centerWeekIndex) * _weekHeight;
    if (!grew) {
      _startScrollTo(target, animate: animate);
      return;
    }
    // 新扩展的周要等下一帧完成布局后才进入可滚动范围。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _startScrollTo(target, animate: animate);
    });
  }

  void _startScrollTo(double target, {required bool animate}) {
    if (!mounted || !_scrollController.hasClients) return;
    final ScrollPosition position = _scrollController.position;
    if (!position.hasContentDimensions) return;
    final double clamped = target.clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    final bool reduceMotion =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduceMotion || !animate) {
      _scrollController.jumpTo(clamped);
      return;
    }
    _scrollController.animateTo(
      clamped,
      duration: CalendarPeriodMotion.duration,
      curve: CalendarPeriodMotion.curve,
    );
  }

  /// 拖动边缘自动滚动使用；仍触发原有可见范围回调与跨月加载。
  void scrollBy(double delta) {
    if (!mounted || !_scrollController.hasClients || delta == 0) return;
    final ScrollPosition position = _scrollController.position;
    if (!position.hasContentDimensions) return;
    final double target = (position.pixels + delta).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if ((target - position.pixels).abs() < 0.5) return;
    _scrollController.jumpTo(target);
  }

  /// 把真实全局指尖映射到当前布局下的业务日期。
  ///
  /// 自动滚动后手指可能保持静止，Flutter 不会重新命中 DragTarget；拖放层
  /// 每帧调用本方法，使用最新滚动 offset 与实际列宽重新计算落点，释放时就能
  /// 提交正确日期。返回 null 表示指尖不在月历滚动视口内。
  DateTime? dayAtGlobalOffset(Offset globalOffset) {
    if (!mounted || _weekHeight <= 0 || !_scrollController.hasClients) {
      return null;
    }
    final RenderBox? box =
        _scrollViewportKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return null;
    final Offset local = box.globalToLocal(globalOffset);
    if (local.dx < 0 ||
        local.dx > box.size.width ||
        local.dy < 0 ||
        local.dy > box.size.height) {
      return null;
    }
    final ScrollPosition position = _scrollController.position;
    if (!position.hasContentDimensions) return null;
    final int weekIndex =
        _centerWeekIndex + ((position.pixels + local.dy) / _weekHeight).floor();
    final double horizontalPadding = widget.compact
        ? CalendarMetrics.compactMonthPagePadding
        : CalendarMetrics.monthPagePadding;
    final double gridWidth = box.size.width - horizontalPadding * 2;
    if (gridWidth <= 0) return null;
    final double x = local.dx - horizontalPadding;
    if (x < 0 || x >= gridWidth) return null;
    final int column = (x / (gridWidth / CalendarDateMath.daysPerWeek))
        .floor()
        .clamp(0, CalendarDateMath.daysPerWeek - 1);
    return CalendarDateMath.addDays(_weekStartForIndex(weekIndex), column);
  }

  void _scheduleInitialSync() {
    if (_initialSyncScheduled) return;
    _initialSyncScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initialSyncScheduled = false;
      if (!mounted || !_scrollController.hasClients) return;
      final ScrollPosition position = _scrollController.position;
      if (!position.hasContentDimensions) return;
      if (_weekHeight <= 0) return;
      final DateTime? focus = widget.initialFocusDay;
      if (!_initialFocusApplied && focus != null) {
        _initialFocusApplied = true;
        final int targetWeek = math.max(
          _centerWeekIndex,
          _weekIndexForDate(focus) - 1,
        );
        final double offset = (targetWeek - _centerWeekIndex) * _weekHeight;
        position.jumpTo(
          offset.clamp(position.minScrollExtent, position.maxScrollExtent),
        );
      }
      _syncFromPosition(position);
      final DateTime? pending = _pendingMonth;
      if (pending != null) {
        _pendingMonth = null;
        final DateTime? focusDay = _pendingFocusDay;
        _pendingFocusDay = null;
        scrollToMonth(pending, focusDay: focusDay, animate: _pendingAnimate);
      }
    });
  }

  void _onScroll() {
    if (!mounted || !_scrollController.hasClients) return;
    final ScrollPosition position = _scrollController.position;
    if (!position.hasContentDimensions || _weekHeight <= 0) return;
    _syncFromPosition(position);
  }

  /// 辅助技术滚动动作：按接近一屏的真实距离滚动连续日历。
  ///
  /// 不使用「翻一个月」的语义替代，否则读屏用户会被重新带回按月卡扣；
  /// 滚动经过的日期与手指拖动完全一致，月份页眉由滚动位置更新。
  void _semanticScroll({required bool forward}) {
    if (!_scrollController.hasClients) return;
    final ScrollPosition position = _scrollController.position;
    if (!position.hasContentDimensions) return;
    final double delta = position.viewportDimension * 0.8;
    final double target = (position.pixels + (forward ? delta : -delta)).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    final bool reduceMotion =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduceMotion) {
      _scrollController.jumpTo(target);
      return;
    }
    _scrollController.animateTo(
      target,
      duration: CalendarPeriodMotion.duration,
      curve: CalendarPeriodMotion.curve,
    );
  }

  void _syncFromPosition(ScrollPosition position) {
    final double height = _weekHeight;
    if (height <= 0) return;
    final double pixels = position.pixels;
    final double viewport = position.viewportDimension;
    final int topWeek = _centerWeekIndex + (pixels / height).floor();
    // A partially visible first row means the viewport can intersect one
    // additional row at the bottom. Include it in the data window too.
    final double firstRowOffset = pixels - (pixels / height).floor() * height;
    final int visibleRows = math.max(
      1,
      ((viewport + firstRowOffset) / height).ceil(),
    );
    final int bottomWeek = topWeek + visibleRows - 1;

    final DateTime firstDay = _weekStartForIndex(topWeek);
    final DateTime lastDay = CalendarDateMath.addDays(
      _weekStartForIndex(bottomWeek),
      CalendarDateMath.daysPerWeek - 1,
    );

    final bool rangeChanged =
        _lastVisibleStart != firstDay || _lastVisibleEnd != lastDay;
    if (rangeChanged) {
      _lastVisibleStart = firstDay;
      _lastVisibleEnd = lastDay;
      widget.onVisibleRangeChanged(firstDay, lastDay);
    }

    // 月份随顶部周更新：取该周最后一天所在的自然月。月份首周包含上月月末时
    // （如 2026-08 从 07-27 开始），页眉仍显示目标月份；跨年时也按真实周日
    // 进入次年 1 月。显式箭头/年月选择定位到该周时，页眉与目标月份一致。
    final DateTime month = CalendarDateMath.startOfMonth(
      CalendarDateMath.addDays(firstDay, CalendarDateMath.daysPerWeek - 1),
    );
    final DateTime? navigating = _navigatingMonth;
    if (navigating != null) {
      if (CalendarDateMath.isSameMonth(month, navigating)) {
        _navigatingMonth = null;
      }
    } else if (_lastVisibleMonth == null ||
        !CalendarDateMath.isSameMonth(month, _lastVisibleMonth!)) {
      _lastVisibleMonth = month;
      widget.onVisibleMonthChanged(month);
    }

    _maybeGrow(topWeek, bottomWeek);
  }

  void _maybeGrow(int topWeek, int bottomWeek) {
    if (topWeek - _centerWeekIndex <= -_backwardCount + _weekGrowthMargin) {
      _scheduleGrow(backward: true);
    }
    if (bottomWeek - _centerWeekIndex >= _forwardCount - _weekGrowthMargin) {
      _scheduleGrow(backward: false);
    }
  }

  void _scheduleGrow({required bool backward}) {
    if (backward ? _growBackwardScheduled : _growForwardScheduled) return;
    if (backward) {
      _growBackwardScheduled = true;
    } else {
      _growForwardScheduled = true;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (backward) {
        _growBackwardScheduled = false;
      } else {
        _growForwardScheduled = false;
      }
      setState(() {
        if (backward) {
          _backwardCount += _weekGrowth;
        } else {
          _forwardCount += _weekGrowth;
        }
      });
    });
  }

  bool _ensureWeekCounts(int targetWeek) {
    final int forwardNeeded = targetWeek - _centerWeekIndex + _weekGrowth;
    final int backwardNeeded = _centerWeekIndex - targetWeek + _weekGrowth;
    final int nextForward = math.max(_forwardCount, forwardNeeded);
    final int nextBackward = math.max(_backwardCount, backwardNeeded);
    if (nextForward == _forwardCount && nextBackward == _backwardCount) {
      return false;
    }
    setState(() {
      _forwardCount = nextForward;
      _backwardCount = nextBackward;
    });
    return true;
  }

  static int _weekIndexForDate(DateTime date) {
    final DateTime monday = CalendarDateMath.startOfWeek(date);
    final int days = monday.difference(_epochMonday).inDays;
    return (days / CalendarDateMath.daysPerWeek).floor();
  }

  static DateTime _weekStartForIndex(int index) => CalendarDateMath.addDays(
    _epochMonday,
    index * CalendarDateMath.daysPerWeek,
  );

  Widget _buildWeek(int weekIndex) {
    final DateTime weekStart = _weekStartForIndex(weekIndex);
    final MonthWeekBands bands = widget.weekBands(weekStart);
    final Widget row = Padding(
      padding: EdgeInsets.symmetric(
        horizontal: widget.compact
            ? CalendarMetrics.compactMonthPagePadding
            : CalendarMetrics.monthPagePadding,
      ),
      child: CalendarMonthWeekRow(
        compact: widget.compact,
        week: 0,
        rowKey: ValueKey<String>('calendar-continuous-week-$weekIndex'),
        days: CalendarDateMath.weekDays(weekStart),
        bands: bands,
        month: widget.visibleMonth,
        today: widget.today,
        selectedDay: widget.selectedDay,
        weekHeight: _weekHeight,
        onOpenWeek: widget.onOpenWeek,
        onSelectDay: widget.onSelectDay,
        onOpenTask: widget.onOpenTask,
        onOpenDayTasks: widget.onOpenDayTasks,
        dayDecorator: widget.dayDecorator,
        holidayMarkFor: widget.holidayMarkFor,
        hasJournalDay: widget.hasJournalDay,
        onOpenJournalDay: widget.onOpenJournalDay,
        laneCount: widget.laneCount,
        weekGeometry: widget.weekGeometry,
        overlayBuilder: widget.weekOverlayBuilder,
      ),
    );
    final DateTime? keepAliveWeek = widget.keepAliveWeekStart;
    // 始终保持同一种子树形态：拖动开始时只切换 wantKeepAlive，不能把
    // Padding 换成另一种父组件，否则源 Draggable 会被重建并丢失后续回调。
    return _KeepAliveWeek(
      keepAlive:
          keepAliveWeek != null &&
          CalendarDateMath.isSameDay(weekStart, keepAliveWeek),
      child: row,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        widget.weekdayHeader ?? CalendarWeekdayHeader(compact: widget.compact),
        Expanded(
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              final double minWeekHeight = widget.compact
                  ? CalendarMetrics.compactMonthWeekHeight(
                      context,
                      laneCount: widget.laneCount,
                    )
                  : CalendarMetrics.monthWeekHeight(
                      context,
                      laneCount: widget.laneCount,
                    );
              // 五周月优先铺满正文高度（与原整月视图一致）；不足最小可读高度
              // 时保持最小周高并连续滚动，六周月与放大字号不会把任务行压扁。
              final double nextWeekHeight =
                  widget.weekGeometry?.weekHeight ??
                  (widget.compact
                      ? minWeekHeight
                      : math.max(minWeekHeight, constraints.maxHeight / 5));
              if ((_weekHeight - nextWeekHeight).abs() > 0.5) {
                _weekHeight = nextWeekHeight;
                _scheduleInitialSync();
              }

              return Stack(
                children: <Widget>[
                  Positioned.fill(
                    child: Semantics(
                      container: true,
                      onScrollUp: () => _semanticScroll(forward: true),
                      onScrollDown: () => _semanticScroll(forward: false),
                      child: NotificationListener<ScrollStartNotification>(
                        onNotification: (ScrollStartNotification notification) {
                          // 用户手指重新接管时，页眉立即回到跟随滚动位置。
                          if (notification.dragDetails != null) {
                            _navigatingMonth = null;
                          }
                          return false;
                        },
                        child: SizedBox.expand(
                          key: _scrollViewportKey,
                          child: CustomScrollView(
                            key: CalendarKeys.monthGrid,
                            controller: _scrollController,
                            center: _centerKey,
                            anchor: 0,
                            // 手势被识别后立即把已移动距离计入滚动，和手指保持同一
                            // 位置；短位移拖动也能留下真实落点，不按月/按周吸附。
                            dragStartBehavior: DragStartBehavior.down,
                            scrollCacheExtent: ScrollCacheExtent.pixels(
                              _weekHeight * 4,
                            ),
                            physics: widget.suspendUserScroll
                                ? const NeverScrollableScrollPhysics()
                                : const AlwaysScrollableScrollPhysics(
                                    parent: ClampingScrollPhysics(),
                                  ),
                            slivers: <Widget>[
                              // 零滚动位置之前：index 0 是紧邻当前月首周的上一周，
                              // 越往后越早；到边缘前按 52 周继续扩展。
                              SliverFixedExtentList(
                                itemExtent: _weekHeight,
                                delegate: SliverChildBuilderDelegate(
                                  (BuildContext context, int index) =>
                                      _buildWeek(_centerWeekIndex - 1 - index),
                                  childCount: _backwardCount,
                                ),
                              ),
                              // 零滚动位置：当前月首周，之后按自然周持续延伸。
                              SliverFixedExtentList(
                                key: _centerKey,
                                itemExtent: _weekHeight,
                                delegate: SliverChildBuilderDelegate(
                                  (BuildContext context, int index) =>
                                      _buildWeek(_centerWeekIndex + index),
                                  childCount: _forwardCount,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: AppSpace.xxs,
                    left: CalendarMetrics.monthPagePadding,
                    right: CalendarMetrics.monthPagePadding,
                    child:
                        widget.statusOverlayBuilder?.call(
                          context,
                          widget.phase,
                          widget.failure,
                          widget.truncated,
                        ) ??
                        CalendarStatusStrip(
                          phase: widget.phase,
                          failure: widget.failure,
                          truncated: widget.truncated,
                          loadingLabel: '正在读取本月任务…',
                          refreshingLabel: '正在刷新本月任务…',
                          onRetry: widget.onRetry,
                        ),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

/// 拖动源所在周的保持挂载壳。
///
/// 不能直接嵌套 `KeepAlive`：sliver 的 `AutomaticKeepAlive`/`RepaintBoundary`
/// 会改变父数据链。这里通过 `AutomaticKeepAliveClientMixin` 在拖动期间请求
/// 保留该周，确保源 Draggable 不因自动滚动越过缓存被卸载。
class _KeepAliveWeek extends StatefulWidget {
  const _KeepAliveWeek({required this.keepAlive, required this.child});

  final bool keepAlive;
  final Widget child;

  @override
  State<_KeepAliveWeek> createState() => _KeepAliveWeekState();
}

class _KeepAliveWeekState extends State<_KeepAliveWeek>
    with AutomaticKeepAliveClientMixin<_KeepAliveWeek> {
  @override
  bool get wantKeepAlive => widget.keepAlive;

  @override
  void didUpdateWidget(_KeepAliveWeek oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.keepAlive != widget.keepAlive) {
      updateKeepAlive();
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
