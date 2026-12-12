import 'dart:async';

import 'package:flutter/material.dart';
import 'package:pandora_actions/core/people_lookup/people_lookup_page.dart';
import 'package:pandora_actions/core/people_lookup/people_lookup_repository.dart';

import '../navigation/field_page_dependencies.dart';
import 'field_task_detail_page.dart';

import 'package:go_router/go_router.dart';

import '../navigation/field_routes.dart';

import '../../core/theme/app_theme.dart';
import '../../core/time/business_time.dart';
import '../../core/ui/paper_ui.dart';
import '../features/calendar/calendar_clock.dart';
import '../features/calendar/calendar_continuous_month_view.dart';
import '../features/calendar/calendar_controller.dart';
import '../features/calendar/calendar_date_math.dart';
import '../features/calendar/calendar_day_view.dart';
import '../features/calendar/calendar_metrics.dart';
import '../features/calendar/calendar_month_picker.dart';
import '../features/calendar/calendar_month_view.dart';
import '../features/calendar/calendar_models.dart';
import '../features/calendar/calendar_period_transition.dart';
import '../features/calendar/calendar_repository.dart';
import '../features/calendar/calendar_week_time_layout.dart';
import '../features/calendar/calendar_week_view.dart';
import '../features/holiday/holiday_store.dart';
import '../features/person_calendar/person_calendar_launcher.dart';
import '../navigation/field_page_actions.dart';
import '../navigation/field_page_visibility.dart';

/// 员工端**视图页**（底部入口「视图」，路由 `/calendar`）。
///
/// 页面本身提供月、周、日三种粒度的**子视图**（不是三条路由、也不是新的底部入口，
/// 也没有年视图）：默认进入月视图；月点日期/`+n` 提示/任务行 → 该日期所在周；
/// 周点日期 → 该日日视图、点任务项 → 任务完整详情；日点任务项 → 任务完整详情。
/// 返回逐级且与进入路径一致（日 → 周 → 月，跨月周返回最初进入的月份）。
///
/// 数据边界：本页只声明它需要读到什么（`FieldCalendarRepository`）。
/// 生产入口已接入真实适配器；独立控件未注入时，因此默认实现 [UnavailableCalendarRepository] 对任何读取
/// 都**真实失败**并给出失败说明与重试入口 —— 不用空结果、模拟数据或假成功替代。
/// 测试可注入明确的测试替身；生产没有回退路径。
///
/// 视觉与交互全部引用 `frontend--design-language` 的公共实现（`core/ui/paper_ui.dart`
/// 与 `core/theme/app_theme.dart`）：页眉不放刷新、刷新走下拉手势、任务名称用共用
/// 溢出文本在条内自动滚动与手动拖动、任务着色沿用低饱和半透明约定。
///
/// 横向翻页：正文按整页轨道横移（[CalendarPeriodSlideDeck]），页眉固定在
/// `Scaffold.appBar` 中，只有日期文字在页眉内部淡换。月/周/日各自保留当前层级，
/// 左滑进入后一个月/周/日，右滑回到前一个；方向、页眉与正文在同一帧内一致。
class FieldCalendarPage extends StatefulWidget {
  const FieldCalendarPage({
    super.key,
    this.repository,
    this.clock,
    this.businessTime,
    this.holidayCalendarStore,
  });

  /// 视图数据读取端口；未注入时使用未连接的真实失败实现。
  final FieldCalendarRepository? repository;

  /// 业务时钟；测试可注入固定「今天」，默认取真实时间与构建配置。
  final CalendarClock? clock;

  /// 业务时区；省略时读取构建配置 `PANDORA_TIME_ZONE`。
  final BusinessTime? businessTime;

  /// 公共节假日缓存；省略时读取页面依赖，未连接则不显示标记。
  final HolidayCalendarStore? holidayCalendarStore;

  @override
  State<FieldCalendarPage> createState() => FieldCalendarPageState();
}

class FieldCalendarPageState extends State<FieldCalendarPage>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  late final CalendarController _controller;
  HolidayCalendarStore? _holidayStore;
  DateTime? _holidayVisibleFirst;
  DateTime? _holidayVisibleLast;
  bool _holidayPageVisible = false;

  /// 整页轨道动画。位置用 [CalendarPeriodMotion.duration] 从上一页滑到目标页。
  late final AnimationController _deckAnimation;

  /// 横拖未达到翻页阈值时的回弹动画（只作用于手指位移，不改变日期）。
  late final AnimationController _dragReturnAnimation;

  late final Listenable _deckListenable;

  /// 连续月视图的滚动入口：前后月箭头、年月面板与「回到本月」都定位到真实周。
  final GlobalKey<CalendarContinuousMonthViewState> _continuousMonthKey =
      GlobalKey<CalendarContinuousMonthViewState>();

  /// 当前仍在轨道上保留的页面。翻页落位后只保留目标页。
  final Map<int, _CalendarPeriodFrame> _frames = <int, _CalendarPeriodFrame>{};

  /// 外壳可见性（`frontend--field-navigation`）：不可见时不读取、不呈现加载态。
  bool _scopeVisible = true;

  /// 路由/应用可见性（页面被详情等路由遮挡、应用退到后台时为 false）。
  ///
  /// `null` 表示尚未收到 [FieldPageFrame] 的首次回调：此时用
  /// [_frameVisibleNow] 同步读取真实前后台与 `TickerMode`，避免在后台首帧
  /// 先发起一次无效读取，等到帧末通知才作废。
  bool? _frameVisible;

  /// 首帧依赖解析时同步取得的前台与路由遮挡状态（仅 [_frameVisible] 为空时使用）。
  bool _foregroundAtBuild = true;
  bool _tickerEnabledAtBuild = true;

  bool _deckInitialized = false;
  bool _dragging = false;
  bool _reduceMotion = false;

  /// 月视图定时刷新：页面可见且处于月层级时每 15 秒静默重读一次。
  static const Duration _monthRefreshInterval = Duration(seconds: 15);
  Timer? _monthRefreshTimer;
  bool _monthRefreshing = false;
  int _monthPollFailures = 0;
  int _fullRefreshRevision = 0;

  CalendarLevel? _deckLevel;
  String? _activeSignature;
  DateTime? _activeAnchor;
  int _activeSlot = 0;

  /// 轨道位置：`slot` 的页面中心与视口中心的距离为
  /// `(slot - position) * viewportWidth`。
  double _positionFrom = 0;
  double _positionTo = 0;

  /// 横滑提交后、下一帧建立新页面前的冻结位置。
  ///
  /// 手势抬起时先冻结在当时的视觉位置，避免读取/重建期间旧动画继续前进，
  /// 之后从该位置顺畅接到新页。
  double? _pendingMotionStart;

  double _viewportWidth = 0;
  double _viewportHeight = 0;
  double _horizontalTravel = 0;
  double _dragPixels = 0;
  double _dragReturnFrom = 0;

  /// 月视图以整页上下滑动翻月；周与日视图仍是左右滑动。
  ///
  /// 方向由视图类型决定，而不是由手势位移决定：同一个正文面不会同时接受
  /// 两个方向的翻页手势，避免横向与纵向争夺同一次拖动。
  bool get _monthPaging => _controller.level == CalendarLevel.month;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller = CalendarController(
      repository: widget.repository,
      clock:
          widget.clock ??
          CalendarClock(
            time: widget.businessTime ?? BusinessTime.fromEnvironment(),
          ),
    );
    _controller.addListener(_onControllerChanged);
    _deckAnimation = AnimationController(
      vsync: this,
      duration: CalendarPeriodMotion.duration,
    )..addStatusListener(_onDeckStatus);
    _dragReturnAnimation = AnimationController(
      vsync: this,
      duration: CalendarPeriodMotion.dragReturnDuration,
    )..addStatusListener(_onDragReturnStatus);
    _deckListenable = Listenable.merge(<Listenable>[
      _deckAnimation,
      _dragReturnAnimation,
    ]);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _scopeVisible = FieldPageVisibilityScope.isPageVisible(context);
    final HolidayCalendarStore? store =
        widget.holidayCalendarStore ??
        FieldPageDependencies.of(context).holidayCalendarStore;
    if (!identical(store, _holidayStore)) {
      _holidayStore?.removeListener(_onHolidayChanged);
      _holidayStore = store;
      _holidayStore?.addListener(_onHolidayChanged);
    }
    final AppLifecycleState? lifecycle = WidgetsBinding.instance.lifecycleState;
    _foregroundAtBuild =
        lifecycle == null || lifecycle == AppLifecycleState.resumed;
    _tickerEnabledAtBuild = TickerMode.valuesOf(context).enabled;
    _syncVisibility();
  }

  /// 框架尚未回调时的真实可见性：应用在前台且当前路由未被遮挡。
  bool get _frameVisibleNow =>
      _foregroundAtBuild && (_frameVisible ?? _tickerEnabledAtBuild);

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _holidayStore?.removeListener(_onHolidayChanged);
    _monthRefreshTimer?.cancel();
    _monthRefreshTimer = null;
    _controller.removeListener(_onControllerChanged);
    _controller.dispose();
    _deckAnimation
      ..removeStatusListener(_onDeckStatus)
      ..dispose();
    _dragReturnAnimation
      ..removeStatusListener(_onDragReturnStatus)
      ..dispose();
    super.dispose();
  }

  void _onControllerChanged() {
    if (_fullRefreshRevision != _controller.fullRefreshRevision) {
      _fullRefreshRevision = _controller.fullRefreshRevision;
      _monthPollFailures = 0;
      _monthRefreshTimer?.cancel();
      _monthRefreshTimer = null;
    }
    // 层级切换（月/周/日）时同步定时器：只有月视图需要定期刷新。
    _syncMonthRefreshTimer();
    if (mounted) setState(() {});
  }

  void _onHolidayChanged() {
    if (mounted) setState(() {});
  }

  void _ensureHolidayRange(DateTime first, DateTime last) {
    _holidayVisibleFirst = first;
    _holidayVisibleLast = last;
    final HolidayCalendarStore? store = _holidayStore;
    if (store == null) return;
    final DateTime from = CalendarDateMath.addDays(first, -14);
    final DateTime toExclusive = CalendarDateMath.addDays(last, 15);
    unawaited(store.ensureRange(from, toExclusive));
  }

  void _syncVisibility() {
    final bool effective = _scopeVisible && _frameVisibleNow;
    final bool becameVisible = effective && !_holidayPageVisible;
    _holidayPageVisible = effective;
    if (!effective && _deckInitialized) {
      // 切到底部其它栏目或被详情覆盖时收束到目标页；快速返回也不出现半程页。
      _deckAnimation.stop();
      _dragReturnAnimation.stop();
      _dragging = false;
      _horizontalTravel = 0;
      _dragPixels = 0;
      _dragReturnFrom = 0;
      _pendingMotionStart = null;
      _positionFrom = _activeSlot.toDouble();
      _positionTo = _activeSlot.toDouble();
      _pruneFrames();
    }
    _controller.setVisible(effective);
    if (effective) unawaited(_controller.ensureLoaded());
    if (becameVisible &&
        _holidayVisibleFirst != null &&
        _holidayVisibleLast != null) {
      _ensureHolidayRange(_holidayVisibleFirst!, _holidayVisibleLast!);
    }
    _syncMonthRefreshTimer();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foregroundAtBuild = state == AppLifecycleState.resumed;
    _syncVisibility();
    if (state != AppLifecycleState.resumed) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scopeVisible || !TickerMode.valuesOf(context).enabled) {
        return;
      }
      if (_controller.level == CalendarLevel.month) {
        unawaited(_controller.refresh());
      }
      if (_holidayVisibleFirst != null && _holidayVisibleLast != null) {
        _ensureHolidayRange(_holidayVisibleFirst!, _holidayVisibleLast!);
      }
    });
  }

  /// 月视图的 15 秒定期刷新开关。
  ///
  /// 只在「页面可见 + 月层级」时计时：不可见、被详情遮挡、应用退到后台
  /// （由 [FieldPageFrame] 回调为不可见）或切到周/日视图都立即停止，
  /// 避免后台请求与无意义的流量。刷新沿用 [CalendarController.refresh]，
  /// 保留旧内容与滚动位置，不打断用户操作。
  void _syncMonthRefreshTimer() {
    final bool shouldRefresh =
        _scopeVisible &&
        _frameVisibleNow &&
        _controller.level == CalendarLevel.month &&
        !_controller.pollingStopped;
    if (!shouldRefresh) {
      _monthRefreshTimer?.cancel();
      _monthRefreshTimer = null;
      _monthPollFailures = 0;
      return;
    }
    if (_monthRefreshing) return;
    final seconds = _monthPollFailures == 0
        ? _monthRefreshInterval.inSeconds
        : (15 * (1 << _monthPollFailures.clamp(1, 3)));
    _monthRefreshTimer ??= Timer(Duration(seconds: seconds), () {
      _monthRefreshTimer = null;
      unawaited(_refreshVisibleMonth());
    });
  }

  Future<void> _refreshVisibleMonth() async {
    if (!mounted || _monthRefreshing) return;
    if (!_scopeVisible || !_frameVisibleNow) return;
    if (_controller.level != CalendarLevel.month) return;
    _monthRefreshing = true;
    final refreshRevision = _controller.fullRefreshRevision;
    try {
      final success = await _controller.poll();
      if (refreshRevision == _controller.fullRefreshRevision) {
        _monthPollFailures = success ? 0 : (_monthPollFailures + 1).clamp(1, 3);
      }
    } catch (_) {
      // 定时刷新失败保留现有内容；页面自己的读取反馈负责展示失败与重试。
    } finally {
      _monthRefreshing = false;
      if (mounted) _syncMonthRefreshTimer();
    }
  }

  // ---- 整页轨道 ---------------------------------------------------------

  double get _position {
    if (_positionFrom == _positionTo) return _positionTo;
    final double t = CalendarPeriodMotion.curve.transform(_deckAnimation.value);
    return _positionFrom + (_positionTo - _positionFrom) * t;
  }

  double get _visualDragOffset {
    if (_dragging) return _dragPixels;
    if (!_dragReturnAnimation.isAnimating) return 0;
    return _dragReturnFrom *
        (1 - CalendarPeriodMotion.curve.transform(_dragReturnAnimation.value));
  }

  /// 跟手位移换算成轨道位置：月视图按正文高度、周与日视图按正文宽度。
  double get _pagingExtent {
    final double extent = _monthPaging ? _viewportHeight : _viewportWidth;
    return extent > 0 ? extent : 1;
  }

  double get _visualPosition => _position - _visualDragOffset / _pagingExtent;

  bool get _motionBusy =>
      _dragging ||
      _deckAnimation.isAnimating ||
      _dragReturnAnimation.isAnimating;

  DateTime _periodAnchor(CalendarController controller) {
    switch (controller.level) {
      case CalendarLevel.month:
        return DateTime(
          controller.visibleMonth.year,
          controller.visibleMonth.month,
        );
      case CalendarLevel.week:
        return controller.weekStart;
      case CalendarLevel.day:
        return controller.selectedDay;
    }
  }

  String _periodSignature(CalendarController controller) =>
      '${controller.level.name}:'
      '${AppDate.dayShort(_periodAnchor(controller))}';

  int _calendarDaysBetween(DateTime from, DateTime to) => DateTime.utc(
    to.year,
    to.month,
    to.day,
  ).difference(DateTime.utc(from.year, from.month, from.day)).inDays;

  int _directionTo(CalendarLevel level, DateTime from, DateTime to) {
    switch (level) {
      case CalendarLevel.month:
        final int fromIndex = from.year * 12 + from.month;
        final int toIndex = to.year * 12 + to.month;
        if (toIndex == fromIndex) return 0;
        return toIndex > fromIndex ? 1 : -1;
      case CalendarLevel.week:
      case CalendarLevel.day:
        final int days = _calendarDaysBetween(from, to);
        if (days == 0) return 0;
        return days > 0 ? 1 : -1;
    }
  }

  _CalendarPeriodFrame? _frameForSignature(String signature) {
    for (final _CalendarPeriodFrame frame in _frames.values) {
      if (frame.signature == signature) return frame;
    }
    return null;
  }

  /// 在 build 前对齐轨道：首次建立、切换层级、横向翻页、或同页数据刷新。
  ///
  /// 页面内容用**上一帧的控件配置**冻结为整页，因此新日期读到一半时，
  /// 滑出中的旧页不会突然换成新 header 或新任务；新页自身可继续从加载走到就绪。
  void _syncDeck(Widget liveContent) {
    final CalendarController controller = _controller;
    final CalendarLevel level = controller.level;
    final DateTime anchor = _periodAnchor(controller);
    final String signature = _periodSignature(controller);
    final bool reduceMotion =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    if (reduceMotion != _reduceMotion) {
      _reduceMotion = reduceMotion;
      if (reduceMotion) {
        // 系统关闭动画：立即落到当前目标，不保留半程位置、跟手位移或残留旧页。
        _positionFrom = _positionTo;
        _deckAnimation.stop();
        _dragReturnAnimation.stop();
        _dragging = false;
        _dragPixels = 0;
        _dragReturnFrom = 0;
        _pendingMotionStart = null;
        _pruneFrames();
      }
    }

    if (!_deckInitialized) {
      _deckInitialized = true;
      _deckLevel = level;
      _activeSlot = 0;
      _activeSignature = signature;
      _activeAnchor = anchor;
      _positionFrom = 0;
      _positionTo = 0;
      _frames
        ..clear()
        ..[0] = _CalendarPeriodFrame(
          slot: 0,
          level: level,
          anchor: anchor,
          content: liveContent,
        );
      return;
    }

    if (level != _deckLevel) {
      _resetDeck(
        level: level,
        anchor: anchor,
        signature: signature,
        content: liveContent,
      );
      return;
    }

    if (signature == _activeSignature) {
      final _CalendarPeriodFrame? current = _frames[_activeSlot];
      if (current != null) current.content = liveContent;
      return;
    }

    final _CalendarPeriodFrame? existing = _frameForSignature(signature);
    if (existing != null) {
      // 快速来回翻时复用仍在轨道上的页，避免同一日期重复 Key 或凭空多滑一页。
      existing.content = liveContent;
      _activeSlot = existing.slot;
      _activeSignature = signature;
      _activeAnchor = anchor;
      final double start = _pendingMotionStart ?? _position;
      _pendingMotionStart = null;
      _startMotion(from: start, to: _activeSlot.toDouble());
      return;
    }

    final int direction = _directionTo(level, _activeAnchor ?? anchor, anchor);
    final int targetSlot = _activeSlot + (direction < 0 ? -1 : 1);
    if (direction == 0 || _frames.containsKey(targetSlot)) {
      // 非相邻跳转/轨道冲突：重置为单页，避免复用错误日期的内容。
      _resetDeck(
        level: level,
        anchor: anchor,
        signature: signature,
        content: liveContent,
      );
      return;
    }

    final double start = _pendingMotionStart ?? _position;
    _pendingMotionStart = null;
    _activeSlot = targetSlot;
    _activeSignature = signature;
    _activeAnchor = anchor;
    _frames[targetSlot] = _CalendarPeriodFrame(
      slot: targetSlot,
      level: level,
      anchor: anchor,
      content: liveContent,
    );
    _startMotion(from: start, to: targetSlot.toDouble());
  }

  void _startMotion({required double from, required double to}) {
    _positionFrom = from;
    _positionTo = to;
    _dragReturnAnimation.stop();
    _dragReturnFrom = 0;
    if (_reduceMotion) {
      _deckAnimation.stop();
      _positionFrom = to;
      _positionTo = to;
      _pruneFrames();
      return;
    }
    _deckAnimation.forward(from: 0);
  }

  void _resetDeck({
    required CalendarLevel level,
    required DateTime anchor,
    required String signature,
    required Widget content,
  }) {
    _deckAnimation.stop();
    _dragReturnAnimation.stop();
    _pendingMotionStart = null;
    _dragging = false;
    _dragPixels = 0;
    _dragReturnFrom = 0;
    _frames.clear();
    _deckLevel = level;
    _activeSlot = 0;
    _activeSignature = signature;
    _activeAnchor = anchor;
    _positionFrom = 0;
    _positionTo = 0;
    _frames[0] = _CalendarPeriodFrame(
      slot: 0,
      level: level,
      anchor: anchor,
      content: content,
    );
  }

  void _pruneFrames() {
    if (_dragging || _deckAnimation.isAnimating) return;
    // 翻页落位后只保留目标页：旧页已滑出，不应继续留在树里被 finder/读屏命中。
    // 继续向前/向后翻时再按需建立新的一页，数据仍由控制器缓存复用。
    _frames.removeWhere(
      (int slot, _CalendarPeriodFrame frame) => slot != _activeSlot,
    );
  }

  void _onDeckStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed || !mounted) return;
    setState(_pruneFrames);
  }

  void _onDragReturnStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed || !mounted) return;
    setState(() => _dragReturnFrom = 0);
  }

  // ---- 横滑手势 ---------------------------------------------------------

  void _startHorizontalDrag(DragStartDetails details) {
    if (!(_scopeVisible && _frameVisibleNow)) return;
    _horizontalTravel = 0;
    _dragReturnAnimation.stop();
    _dragReturnFrom = 0;
    setState(() {
      _dragging = true;
      _dragPixels = 0;
    });
  }

  void _updateHorizontalDrag(DragUpdateDetails details) {
    if (!(_scopeVisible && _frameVisibleNow) || !_dragging) return;
    final double delta = details.primaryDelta ?? 0;
    _horizontalTravel += delta;
    if (_reduceMotion) return;
    final double width = _viewportWidth > 0 ? _viewportWidth : 1;
    final double limit = width * CalendarPeriodMotion.maxDragFraction;
    final double next = _horizontalTravel.clamp(-limit, limit);
    if (next == _dragPixels) return;
    setState(() => _dragPixels = next);
  }

  void _finishHorizontalDrag(DragEndDetails details) {
    final double travel = _horizontalTravel;
    _horizontalTravel = 0;
    _finishPagingDrag(
      travel: travel,
      velocity: details.primaryVelocity ?? 0,
      extent: _viewportWidth,
    );
  }

  /// 横向翻页收束：阈值、跟手冻结与落位逻辑只有一份。
  void _finishPagingDrag({
    required double travel,
    required double velocity,
    required double extent,
  }) {
    if (!mounted) return;
    if (!(_scopeVisible && _frameVisibleNow)) {
      _dragging = false;
      _settleDragBack();
      return;
    }

    // 短促滑动或足够距离的拖动才翻页，轻触与反向手势不改变日期。
    final bool commit =
        travel.abs() >= CalendarPeriodMotion.swipeCommitDistance ||
        (travel.abs() >= CalendarPeriodMotion.swipeInertiaDistance &&
            velocity.abs() >= CalendarPeriodMotion.swipeCommitVelocity);
    _dragging = false;
    if (!commit) {
      _settleDragBack();
      return;
    }

    final String before = _periodSignature(_controller);
    if (!_reduceMotion) {
      // 直接由位置与手指位移算出抬起帧，不再依赖 _dragging 的瞬时值。
      final double viewport = extent > 0 ? extent : 1;
      final double releaseVisual = _position - _dragPixels / viewport;
      _pendingMotionStart = releaseVisual;
      // 先冻结在抬起时的视觉位置；新页在下一帧从同一位置接入。
      _positionFrom = releaseVisual;
      _positionTo = releaseVisual;
      _deckAnimation.stop();
      _dragPixels = 0;
    } else {
      _pendingMotionStart = null;
      _dragPixels = 0;
    }
    _dragReturnAnimation.stop();
    _dragReturnFrom = 0;
    setState(() {});
    _controller.showAdjacentPeriod(forward: travel < 0);

    if (_periodSignature(_controller) == before) {
      // 不可见/已销毁等原因没有真正翻页：回到当前页，不留冻结中间态。
      _pendingMotionStart = null;
      _startMotion(from: _position, to: _activeSlot.toDouble());
    }
  }

  void _cancelHorizontalDrag() {
    _horizontalTravel = 0;
    if (!_dragging) return;
    _dragging = false;
    _settleDragBack();
  }

  void _settleDragBack() {
    final double from = _reduceMotion ? 0 : _dragPixels;
    _dragPixels = 0;
    if (from.abs() < 0.5) {
      _dragReturnAnimation.stop();
      _dragReturnFrom = 0;
      if (mounted) setState(() {});
      return;
    }
    _dragReturnFrom = from;
    _dragReturnAnimation.forward(from: 0);
    if (mounted) setState(() {});
  }

  // ---- 业务动作 ---------------------------------------------------------

  /// 打开任务完整详情。
  ///
  /// 走外壳提供的导航动作（`FieldPageActions.openTaskDetail`），因此详情页的
  /// 实际构造（`TaskDetailPage({required String taskId})`）与 `/task/:id` 路由
  /// 都由 navigation owner 决定，本页不构造详情页、不写路径字面量、不直接跳转。
  /// 脱离外壳时**如实提示**入口不可用，不静默失败、也不假装已打开。
  void _openTaskDetail(String taskId) {
    final FieldPageActions? actions = FieldPageActions.maybeOf(context);
    if (actions == null) {
      ScaffoldMessenger.maybeOf(
        context,
      )?.showSnackBar(const SnackBar(content: Text('任务详情入口未接入导航，暂时无法打开任务详情')));
      return;
    }
    actions.openTaskDetail(taskId);
  }

  Future<void> _moveTask(CalendarTask task, DateTime day) async {
    if (CalendarDateMath.isSameDay(task.startDay, day)) return;
    final dependencies = FieldPageDependencies.of(context);
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (routeContext) => FieldTaskDetailPage(
          onBack: () => Navigator.of(routeContext).pop(),
          taskId: task.id,
          repository: dependencies.taskDetailRepository,
          assigneeDirectory: dependencies.assigneeDirectory,
          initialMoveDay: day,
        ),
      ),
    );
    if (mounted) await _controller.refresh();
  }

  /// 年月面板：**确认后**才生效；取消、点遮罩或返回都不改变显示月份。
  Future<void> _pickMonth() async {
    final CalendarController controller = _controller;
    final DateTime? selected = await CalendarMonthPickerDialog.show(
      context,
      initialMonth: controller.visibleMonth,
      today: controller.today,
    );
    if (!mounted || selected == null) return;
    _scrollToMonth(selected);
  }

  /// 把连续月视图定位到目标月份首周。
  ///
  /// 视图尚未完成首帧布局时由视图自身排队；若当前不在月视图（不应发生），
  /// 退回控制器的月份跳转，保证业务动作不会静默丢失。
  void _scrollToMonth(DateTime month, {bool animate = true}) {
    final CalendarContinuousMonthViewState? view =
        _continuousMonthKey.currentState;
    if (view != null) {
      view.scrollToMonth(month, animate: animate);
      return;
    }
    _controller.showMonth(month);
  }

  /// 页眉上下文：月级年月选择/翻月、周级完整起止日期都放在真实 PageHeader；
  /// 日级以所选日期为上下文。正文不再另占一条日期栏。
  PageHeader _header(CalendarController controller) {
    final FieldPageActions? pageActions = FieldPageActions.maybeOf(context);
    final dependencies = FieldPageDependencies.of(context);
    final HeaderAction people = HeaderAction(
      glyph: PaperGlyph.person,
      semanticLabel: '人员查找',
      label: '人员',
      tooltip: '人员查找',
      onPressed: () => unawaited(
        openPeopleLookup(
          context,
          repository:
              dependencies.dataSources?.peopleLookupRepository ??
              const UnavailablePeopleLookupRepository(),
          sessionController: dependencies.sessionController,
          onPersonTap: (LookupPerson person) => unawaited(
            openPersonCalendarOverlay(
              context,
              personId: person.id,
              person: person,
              dependencies: dependencies,
            ),
          ),
        ),
      ),
    );
    final VoidCallback? createTask = pageActions?.openTaskCreate;
    final VoidCallback? personalTopTasks =
        pageActions?.openJournalPersonalTopTasks;
    // 「个人十大任务」的入口在视图页眉：切到日志栏并显示对应面，不换路由，
    // 因此同一宿主里的两面草稿与位置都保留。
    final HeaderAction? personalTop = personalTopTasks == null
        ? null
        : HeaderAction(
            glyph: PaperGlyph.tasks,
            semanticLabel: '个人十大任务',
            label: '十大',
            tooltip: '个人十大任务',
            onPressed: personalTopTasks,
          );
    final HeaderAction overview = HeaderAction(
      glyph: PaperGlyph.list,
      semanticLabel: '授权任务总表',
      label: '总表',
      tooltip: '授权任务总表',
      onPressed: () => context.push(FieldRoutes.taskOverview),
    );
    final HeaderAction? create = createTask == null
        ? null
        : HeaderAction(
            glyph: PaperGlyph.plus,
            semanticLabel: '新建任务',
            label: '新建',
            tooltip: '新建任务',
            onPressed: createTask,
          );
    final List<HeaderAction> actions = <HeaderAction>[
      people,
      ?personalTop,
      overview,
      ?create,
    ];
    Widget actionRow(List<HeaderAction> items) => SizedBox(
      height: 48,
      child: Row(
        children: [
          const SizedBox(width: 12),
          for (final (CalendarLevel level, String label)
              in <(CalendarLevel, String)>[
                (CalendarLevel.month, '月'),
                (CalendarLevel.week, '周'),
                (CalendarLevel.day, '日'),
              ])
            Semantics(
              button: true,
              selected: controller.level == level,
              label: '$label视图',
              child: InkWell(
                key: ValueKey<String>('calendar-mode-${level.name}'),
                onTap: () {
                  if (controller.level == level) return;
                  final DateTime anchor =
                      controller.level == CalendarLevel.month &&
                          !CalendarDateMath.isSameMonth(
                            controller.selectedDay,
                            controller.visibleMonth,
                          )
                      ? controller.visibleMonth
                      : controller.selectedDay;
                  switch (level) {
                    case CalendarLevel.month:
                      controller.showMonth(anchor);
                      controller.openMonth();
                    case CalendarLevel.week:
                      controller.openWeekFor(anchor);
                    case CalendarLevel.day:
                      controller.openDay(anchor);
                  }
                },
                child: Container(
                  width: 36,
                  height: 36,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: controller.level == level
                        ? AppTheme.colors(context).butter
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(label),
                ),
              ),
            ),
          const Spacer(),
          for (final action in items)
            PaperIconButton(
              glyph: action.glyph,
              semanticLabel: action.semanticLabel,
              label: action.label,
              tooltip: action.tooltip,
              onPressed: action.onPressed,
              enabled: action.enabled,
            ),
        ],
      ),
    );
    if (controller.level == CalendarLevel.month) {
      final bool stackActions = MediaQuery.sizeOf(context).width < 520;
      return PageHeader(
        contextWidget: CalendarMonthHeader(
          month: controller.visibleMonth,
          showsBackToCurrentMonth: controller.showsBackToCurrentMonth,
          onPickMonth: () => unawaited(_pickMonth()),
          onBackToCurrentMonth: () => _scrollToMonth(controller.today),
        ),
        automaticallyImplyLeading: false,
        showActionLabels: true,
        actions: stackActions ? const [] : actions,
        bottomHeight: 48,
        bottom: actionRow(stackActions ? actions : const []),
      );
    }
    if (controller.level == CalendarLevel.week) {
      // 窄屏周范围与新建入口保持同排；总表与「个人十大任务」入口单独占
      // 页眉动作行，避免额外 48px 触点把完整起止日期挤成省略号。
      final bool stackOverview = MediaQuery.sizeOf(context).width < 520;
      return PageHeader(
        contextWidget: CalendarWeekRange(weekStart: controller.weekStart),
        showBack: true,
        onBack: () => controller.goBackOneLevel(),
        showActionLabels: true,
        actions: stackOverview ? <HeaderAction>[?create] : actions,
        bottomHeight: 48,
        bottom: actionRow(
          stackOverview
              ? <HeaderAction>[people, ?personalTop, overview]
              : const [],
        ),
      );
    }
    final bool stackDayActions = MediaQuery.sizeOf(context).width < 520;
    return PageHeader(
      contextWidget: Padding(
        // 与 PageHeader 的文字上下文保持同一左对齐与右侧留白。
        padding: const EdgeInsets.only(left: AppSpace.xxs, right: AppSpace.xs),
        child: Align(
          alignment: Alignment.centerLeft,
          child: Semantics(
            header: true,
            child: CalendarPeriodHeaderText(
              text: AppDate.day(controller.selectedDay),
              style: AppTheme.text(context).body
                  .copyWith(fontWeight: FontWeight.w600),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ),
      showBack: true,
      onBack: () => controller.goBackOneLevel(),
      showActionLabels: true,
      actions: stackDayActions ? <HeaderAction>[?create] : actions,
      bottomHeight: 48,
      bottom: actionRow(
        stackDayActions
            ? <HeaderAction>[people, ?personalTop, overview]
            : const [],
      ),
    );
  }

  /// 月视图已改为正文自己的连续滚动，不再使用整页轨道。
  ///
  /// 离开月视图时丢弃轨道页与动画，避免从周/日返回后复用旧月份页面；
  /// 下次进入周/日时从当前日期重新建立单页轨道。
  void _discardDeckForContinuousMonth() {
    if (!_deckInitialized && _frames.isEmpty) return;
    _deckAnimation.stop();
    _dragReturnAnimation.stop();
    _deckInitialized = false;
    _deckLevel = null;
    _activeSignature = null;
    _activeAnchor = null;
    _activeSlot = 0;
    _frames.clear();
    _positionFrom = 0;
    _positionTo = 0;
    _pendingMotionStart = null;
    _dragging = false;
    _dragPixels = 0;
    _dragReturnFrom = 0;
  }

  @override
  Widget build(BuildContext context) {
    final CalendarController controller = _controller;
    final bool continuousMonth = controller.level == CalendarLevel.month;
    // 本帧的实时页面：新日期在读取过程中会继续从加载态更新为就绪态。
    final Widget liveContent = _body(controller);

    final Widget content;
    if (continuousMonth) {
      _discardDeckForContinuousMonth();
      content = liveContent;
    } else {
      _syncDeck(liveContent);
      final List<CalendarPeriodFrameView> pages = <CalendarPeriodFrameView>[
        for (final _CalendarPeriodFrame frame in _frames.values) frame.view,
      ];
      content = _periodDeck(pages);
    }

    final Widget gestureSurface = GestureDetector(
      key: const Key('calendar-period-swipe'),
      behavior: HitTestBehavior.opaque,
      onHorizontalDragStart: continuousMonth ? null : _startHorizontalDrag,
      onHorizontalDragUpdate: continuousMonth ? null : _updateHorizontalDrag,
      onHorizontalDragEnd: continuousMonth ? null : _finishHorizontalDrag,
      onHorizontalDragCancel: continuousMonth ? null : _cancelHorizontalDrag,
      // 月视图不在这里注册纵向拖动：连续月历自己的滚动视图是唯一的纵向
      // 手势所有者，外层不再与内层抢手势。
      child: ColoredBox(
        // 整个正文面都是可接收手势的页面区域：空状态条、任务条下方留白这类
        // 「当前没有子控件」的地方也能起点下拉刷新（触点不必落在网格或卡片上）。
        // 颜色取当前主题纸面角色，与页面框架底色一致，不产生视觉变化。
        color: AppTheme.colors(context).isFieldLight
            ? Colors.transparent
            : AppTheme.colors(context).paper,
        child: content,
      ),
    );

    return PopScope<Object?>(
      // 只有在本页可见且不在月视图时才接管系统返回；被遮挡时不抢外壳的返回。
      canPop: !controller.isVisible || controller.level == CalendarLevel.month,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (didPop) return;
        // 逐级返回：日 → 周 → 月，不直接从日跳回月。
        controller.goBackOneLevel();
      },
      child: FieldPageFrame(
        artMotif: CheerfulMotif.calendar,
        header: _header(controller),
        isVisible: _scopeVisible,
        onRefresh: controller.refresh,
        onVisibilityChanged: (bool visible) {
          if (visible == _frameVisible) return;
          _frameVisible = visible;
          _syncVisibility();
        },
        child: continuousMonth
            ? gestureSurface
            : Semantics(
                // 周与日视图用左右翻页；月视图的上下滚动语义由真实滚动视图提供。
                onScrollLeft: () =>
                    controller.showAdjacentPeriod(forward: true),
                onScrollRight: () =>
                    controller.showAdjacentPeriod(forward: false),
                child: gestureSurface,
              ),
      ),
    );
  }

  Widget _periodDeck(List<CalendarPeriodFrameView> pages) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        _viewportWidth = constraints.maxWidth;
        _viewportHeight = constraints.maxHeight;
        return AnimatedBuilder(
          animation: _deckListenable,
          builder: (BuildContext context, Widget? child) {
            return CalendarPeriodSlideDeck(
              position: _visualPosition,
              activeSlot: _activeSlot,
              busy: _motionBusy,
              axis: Axis.horizontal,
              pages: pages,
            );
          },
        );
      },
    );
  }

  Widget _body(CalendarController controller) {
    switch (controller.level) {
      case CalendarLevel.month:
        return CalendarTaskMoveScope(
          onMove: (task, day) => unawaited(_moveTask(task, day)),
          child: CalendarContinuousMonthView(
            key: _continuousMonthKey,
            anchorMonth: controller.visibleMonth,
            visibleMonth: controller.visibleMonth,
            today: controller.today,
            selectedDay: controller.selectedDay,
            weekBands: controller.continuousWeekBands,
            phase: controller.phase,
            failure: controller.failure,
            truncated: controller.rangeTruncated,
            onOpenWeek: controller.openWeekFor,
            onVisibleMonthChanged: controller.setVisibleMonth,
            onVisibleRangeChanged: (DateTime first, DateTime last) {
              controller.ensureContinuousRange(first, last);
              _ensureHolidayRange(first, last);
            },
            onRetry: () => unawaited(controller.retry()),
            holidayMarkFor: _holidayStore?.markFor,
          ),
        );

      case CalendarLevel.week:
        return CalendarTaskMoveScope(
          onMove: (task, day) => unawaited(_moveTask(task, day)),
          child: CalendarWeekView(
            weekStart: controller.weekStart,
            today: controller.today,
            selectedDay: controller.selectedDay,
            layout: CalendarWeekTimeLayout.compute(
              weekStart: controller.weekStart,
              tasks: controller.rangeTasks,
              minVisibleMinutes: CalendarMetrics.weekMinBlockMinutes(context),
            ),
            phase: controller.phase,
            failure: controller.failure,
            truncated: controller.rangeTruncated,
            onRetry: () => unawaited(controller.retry()),
            onOpenDay: controller.openDay,
            onOpenTask: _openTaskDetail,
          ),
        );

      case CalendarLevel.day:
        return CalendarDayView(
          tasks: controller.dayTasks,
          hasMore: controller.dayHasMore,
          isLoadingMore: controller.isLoadingMoreDay,
          failure: controller.dayFailure,
          phase: controller.dayPhase,
          isEmpty: controller.dayIsEmpty,
          onOpenTask: _openTaskDetail,
          onRetry: () => unawaited(controller.retryDay()),
          onLoadMore: () => unawaited(controller.loadMoreDay()),
        );
    }
  }
}

/// 轨道上的一页（冻结的控件配置 + 稳定的日期身份）。
class _CalendarPeriodFrame {
  _CalendarPeriodFrame({
    required this.slot,
    required this.level,
    required this.anchor,
    required this.content,
  });

  final int slot;
  final CalendarLevel level;
  final DateTime anchor;

  /// 同页数据刷新时更新；滑出后不再更新，因此旧页不会与新 header 错配。
  Widget content;

  String get signature => '${level.name}:${AppDate.dayShort(anchor)}';

  CalendarPeriodFrameView get view => CalendarPeriodFrameView(
    slot: slot,
    level: level,
    anchor: anchor,
    child: content,
  );
}
