import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/load_coordinator.dart';
import 'calendar_clock.dart';
import 'calendar_date_math.dart';
import 'calendar_layout.dart';
import 'calendar_models.dart';
import 'calendar_repository.dart';

/// 视图层级。三者是**同一页面的子视图**，不新增路由、不新增底部入口，也没有年视图。
enum CalendarLevel {
  /// 月视图（默认）。
  month,

  /// 周视图（周一起始，七个自然日日期轴）。
  week,

  /// 日视图（按日期筛选）。
  day,
}

/// 页面读取阶段。
///
/// 权限失败（[denied]）与读取失败（[failed]）分开，避免把「没有访问权限」
/// 呈现成「读取失败」，也避免把失败呈现成空日历。
enum CalendarPagePhase { idle, loading, refreshing, ready, failed, denied }

/// 视图页控制器 —— 层级导航、加载协调、月/周范围内读取与日视图分页。
///
/// 设计要点（与 `frontend--design-language`、`frontend--field-navigation` 一致）：
///
/// * **只读**：控制器没有任何写动作，刷新只重新读取，不改变任务的日期归属与顺序；
/// * 同一数据源与查询条件不叠加并发：月/周范围读取交给共用 [LoadCoordinator]
///   （同 key 的在途读取被合并，刷新开启新世代，迟到响应不回写）；
/// * 逐级返回与进入路径一致：日 → 周 → 月；[visibleMonth] 只在月视图导航里改变，
///   从跨月的一周返回时回到**最初进入的月份**；
/// * 刷新保留上下文：所选日期、层级、显示月份都不因刷新而改变；
/// * [setVisible] 为 `false` 时作废在途读取并结束「进行中」，不留常驻加载态；
/// * 「今天 / 当前月」按东八区业务时钟判定（[CalendarClock]），测试可固定。
class CalendarController extends ChangeNotifier {
  CalendarController({
    FieldCalendarRepository? repository,
    CalendarClock? clock,
    LoadCoordinator? coordinator,
    this.dayPageSize = 20,
    this.rangePageSize = 200,
    this.maxRangePages = 10,
  }) : _repository = repository ?? const UnavailableCalendarRepository(),
       _clock = clock ?? CalendarClock(),
       _coordinator = coordinator ?? LoadCoordinator() {
    _today = _clock.businessToday();
    _visibleMonth = CalendarDateMath.startOfMonth(_today);
    _weekStart = CalendarDateMath.startOfWeek(_today);
    _selectedDay = _today;
    _coordinator.addListener(_onCoordinatorChanged);
  }

  final FieldCalendarRepository _repository;
  final CalendarClock _clock;
  final LoadCoordinator _coordinator;

  /// 日视图每页条数（分页按视口可见需求推进）。
  final int dayPageSize;

  /// 月/周范围读取的每页条数。
  final int rangePageSize;

  /// 月/周范围最多取多少页；超过即如实标记「未全部载入」，不假装完整。
  final int maxRangePages;

  late DateTime _today;
  late DateTime _visibleMonth;
  late DateTime _weekStart;
  late DateTime _selectedDay;

  CalendarLevel _level = CalendarLevel.month;
  bool _visible = true;
  bool _disposed = false;
  bool _pollingStopped = false;
  bool get pollingStopped => _pollingStopped;
  int _fullRefreshRevision = 0;
  int get fullRefreshRevision => _fullRefreshRevision;

  /// 已经发起过读取的月/周范围 key（首屏仅一次、切回复用；被作废后允许重取）。
  Object? _rangeLoadedKey;

  // ---- 连续月视图的数据窗口 ---------------------------------------------
  //
  // 月视图不再按月整页读取后丢弃，而是围绕可见周序列缓存前后月份：
  // 可见范围与相邻月份提前读取，滚远后回收；每个月份使用独立的加载 key，
  // 迟到响应只写入自己的月份，不会覆盖当前可见日期的任务。
  static const int continuousMonthBuffer = 2;
  static const int continuousPrefetchConcurrency = 3;

  final Set<DateTime> _continuousAttemptedMonths = <DateTime>{};
  final Set<DateTime> _continuousQueuedMonths = <DateTime>{};
  final List<DateTime> _continuousLoadQueue = <DateTime>[];
  Set<DateTime> _visibleContinuousMonths = <DateTime>{};
  Set<DateTime> _activeContinuousMonths = <DateTime>{};
  int _continuousInFlight = 0;
  int _nextRangeRequestOrder = 0;
  final Set<Object> _rangeNeedsPublication = <Object>{};
  DateTime? _continuousVisibleStart;
  DateTime? _continuousVisibleEnd;

  // ---- 日视图分页状态 ---------------------------------------------------

  final List<CalendarTask> _dayTasks = <CalendarTask>[];
  Object? _dayLoadedKey;
  bool _dayAttempted = false;
  bool _dayLoading = false;
  bool _dayLoadingMore = false;
  bool _dayHasMore = false;
  CalendarFailure? _dayFailure;
  int _dayEpoch = 0;
  Future<void>? _dayInFlight;
  Object? _dayInFlightKey;

  // ---- 上下文 -----------------------------------------------------------

  /// 当前层级。
  CalendarLevel get level => _level;

  /// 业务日期（东八区，去时间）。
  DateTime get today => _today;

  /// 月视图显示月份（当月 1 日）。
  DateTime get visibleMonth => _visibleMonth;

  /// 当前周周一。
  DateTime get weekStart => _weekStart;

  /// 当前周周日。
  DateTime get weekEnd =>
      CalendarDateMath.addDays(_weekStart, CalendarDateMath.daysPerWeek - 1);

  /// 当前选中日期（日视图的筛选日期）。
  DateTime get selectedDay => _selectedDay;

  /// 整月七列网格（周一为首列），加载/失败/有数据三态共用同一份。
  CalendarMonthGrid get monthGrid => CalendarDateMath.monthGrid(_visibleMonth);

  /// 「回到本月」是否按需出现：仅当显示月份不是当前月。
  ///
  /// 是当前月时**不占控件位置**，也不以置灰或占位方式常挂（规格明确要求）。
  bool get showsBackToCurrentMonth =>
      !CalendarDateMath.isSameMonth(_visibleMonth, _today);

  /// 正在显示的月份就是当前月。
  bool get isCurrentMonth => !showsBackToCurrentMonth;

  /// 当前层级是否在可见范围（外壳切栏时为 false）。
  bool get isVisible => _visible;

  FieldCalendarRepository get repository => _repository;

  // ---- 月 / 周范围读取 --------------------------------------------------

  /// 月/周范围读取的查询指纹：同一数据源 + 同一查询条件 = 同一 key。
  Object get rangeKey {
    if (_level == CalendarLevel.week) {
      return 'calendar:week:${AppDate.dayShort(_weekStart)}';
    }
    return _monthLoadKey(_visibleMonth);
  }

  /// 当前层级的读取范围（月视图取**网格范围**，因此网格里相邻月份的日期格也真实有数据）。
  CalendarQuery get rangeQuery {
    if (_level == CalendarLevel.week) {
      return CalendarQuery(
        start: _weekStart,
        end: weekEnd,
        limit: rangePageSize,
      );
    }
    return _monthLoadQuery(_visibleMonth);
  }

  CalendarRangeData get rangeData {
    if (_level != CalendarLevel.month) {
      return (_coordinator.dataOf(rangeKey) as CalendarRangeData?) ??
          CalendarRangeData.empty;
    }
    return _monthData(_visibleMonth);
  }

  /// 当前月/周范围内已载入的任务（已按 `backend--task` 口径排序）。
  List<CalendarTask> get rangeTasks => rangeData.tasks;

  /// 达到取数上限仍未到末页 —— 界面如实说明「未全部载入」。
  bool get rangeTruncated {
    if (_level != CalendarLevel.month) return rangeData.truncated;
    for (final DateTime month in _visibleMonthSet) {
      if (_monthData(month).truncated) return true;
    }
    return false;
  }

  /// 月格摘要（按日期取）。
  Map<DateTime, MonthCellSummary> get monthSummaries =>
      CalendarTaskLayout.monthSummaries(monthGrid, rangeTasks);

  /// 月视图连续跨天条布局：每天前 3 可见任务合并为连续 segment。
  MonthBandLayout get monthBands =>
      CalendarTaskLayout.monthBandLayout(grid: monthGrid, tasks: rangeTasks);

  /// 连续月视图的已载入任务并集（按任务 id 去重）。
  ///
  /// 同一跨月任务会同时出现在相邻月份的读取结果里；合并时按加载世代取更新的
  /// 一份，避免较早月份的迟到响应把较新的任务内容覆盖回旧值。排序仍完全复用
  /// `backend--task` 的既有口径。
  List<CalendarTask> get continuousTasks {
    final Map<String, CalendarTask> byId = <String, CalendarTask>{};
    final Map<String, int> epochById = <String, int>{};
    final Set<DateTime> months = _activeContinuousMonths.isNotEmpty
        ? _activeContinuousMonths
        : _visibleMonthSet;
    for (final DateTime month in months) {
      final Object key = _monthLoadKey(month);
      final Object? data = _coordinator.dataOf(key);
      if (data is! CalendarRangeData) continue;
      final int epoch = data.requestOrder;
      for (final CalendarTask task in data.tasks) {
        final int? previousEpoch = epochById[task.id];
        if (previousEpoch != null && previousEpoch > epoch) continue;
        byId[task.id] = task;
        epochById[task.id] = epoch;
      }
    }
    return CalendarTaskLayout.sortTasks(byId.values);
  }

  /// 连续月视图某一周的连续跨天条布局。
  ///
  /// 只按真实周序列计算，不读取「当前显示月份」边界；跨月周与月中的周使用
  /// 同一算法、同一任务顺序，因此任务条不会在月份边界断开或改变样式。
  MonthWeekBands continuousWeekBands(DateTime weekStart) {
    final DateTime start = CalendarDateMath.startOfWeek(weekStart);
    final List<DateTime> days = CalendarDateMath.weekDays(start);
    final List<CalendarTask> tasks = CalendarTaskLayout.tasksInRange(
      continuousTasks,
      days.first,
      days.last,
    );
    final CalendarMonthGrid grid = CalendarMonthGrid(
      month: CalendarDateMath.startOfMonth(start),
      days: days,
    );
    return CalendarTaskLayout.monthBandLayout(
      grid: grid,
      tasks: tasks,
    ).weeks.single;
  }

  /// 当前层级的读取阶段。
  CalendarPagePhase get phase {
    if (_level == CalendarLevel.day) return dayPhase;
    return _rangePhase;
  }

  CalendarPagePhase get _rangePhase {
    // 不可见时不呈现加载态（外壳把未选中栏留在树里，但仍不显示进行中）。
    if (!_visible) return CalendarPagePhase.idle;
    if (_level == CalendarLevel.month) return _continuousPhase;
    switch (_coordinator.phaseOf(rangeKey)) {
      case LoadPhase.idle:
        return _rangeLoadedKey == rangeKey
            ? CalendarPagePhase.ready
            : CalendarPagePhase.loading;
      case LoadPhase.loading:
        return CalendarPagePhase.loading;
      case LoadPhase.refreshing:
        return CalendarPagePhase.refreshing;
      case LoadPhase.ready:
        return CalendarPagePhase.ready;
      case LoadPhase.failed:
        return failure?.kind == CalendarFailureKind.denied
            ? CalendarPagePhase.denied
            : CalendarPagePhase.failed;
      case LoadPhase.stale:
        return CalendarPagePhase.ready;
    }
  }

  /// 连续月视图的可见月份读取阶段：失败优先，其次进行中；只要有已载入内容
  /// 就不把整个日历盖成加载态。
  CalendarPagePhase get _continuousPhase {
    bool loading = false;
    bool refreshing = false;
    bool ready = false;
    for (final DateTime month in _visibleMonthSet) {
      final Object key = _monthLoadKey(month);
      final LoadPhase loadPhase = _coordinator.phaseOf(key);
      final bool hasData = _coordinator.dataOf(key) is CalendarRangeData;
      switch (loadPhase) {
        case LoadPhase.failed:
          return failure?.kind == CalendarFailureKind.denied
              ? CalendarPagePhase.denied
              : CalendarPagePhase.failed;
        case LoadPhase.loading:
          loading = true;
        case LoadPhase.refreshing:
          refreshing = true;
          ready = true;
        case LoadPhase.ready:
          ready = true;
        case LoadPhase.stale:
          if (hasData) {
            ready = true;
          } else {
            loading = true;
          }
        case LoadPhase.idle:
          if (hasData) {
            ready = true;
          } else {
            loading = true;
          }
      }
    }
    if (loading) {
      return ready ? CalendarPagePhase.refreshing : CalendarPagePhase.loading;
    }
    if (refreshing) return CalendarPagePhase.refreshing;
    if (ready) return CalendarPagePhase.ready;
    return CalendarPagePhase.loading;
  }

  /// 刷新进行中的轻量提示（有旧内容时不遮挡旧内容）。
  bool get isRefreshing {
    if (_level == CalendarLevel.month) {
      for (final DateTime month in _visibleMonthSet) {
        if (_coordinator.phaseOf(_monthLoadKey(month)) ==
            LoadPhase.refreshing) {
          return true;
        }
      }
      return false;
    }
    return _coordinator.phaseOf(rangeKey) == LoadPhase.refreshing;
  }

  /// 当前层级的失败（含权限不足）；未失败时为 null。
  CalendarFailure? get failure {
    if (_level == CalendarLevel.month) return _continuousFailure;
    final Object? error = _coordinator.errorOf(rangeKey);
    return error == null ? null : CalendarFailure.from(error);
  }

  CalendarFailure? get _continuousFailure {
    final List<DateTime> months = _visibleMonthSet.toList(growable: false)
      ..sort((DateTime a, DateTime b) {
        // 当前显示月份优先，便于状态说明对准用户正在看的范围。
        final int aRank = a == _visibleMonth ? 0 : 1;
        final int bRank = b == _visibleMonth ? 0 : 1;
        return aRank.compareTo(bRank);
      });
    for (final DateTime month in months) {
      final Object key = _monthLoadKey(month);
      if (_coordinator.phaseOf(key) != LoadPhase.failed) continue;
      final Object? error = _coordinator.errorOf(key);
      if (error != null) return CalendarFailure.from(error);
    }
    return null;
  }

  Set<DateTime> get _visibleMonthSet {
    if (_visibleContinuousMonths.isNotEmpty) {
      return _visibleContinuousMonths;
    }
    return <DateTime>{CalendarDateMath.startOfMonth(_visibleMonth)};
  }

  // ---- 日视图分页 -------------------------------------------------------

  Object get dayKey => 'calendar:day:${AppDate.dayShort(_selectedDay)}';

  /// 该日已载入的任务（按 `backend--task` 口径排序）。
  List<CalendarTask> get dayTasks => List<CalendarTask>.unmodifiable(_dayTasks);

  bool get dayHasMore => _dayHasMore;

  bool get isLoadingMoreDay => _dayLoadingMore;

  /// 该日列表的失败（首页失败或下一页失败）；下一页失败时已加载内容保留。
  CalendarFailure? get dayFailure => _dayFailure;

  bool get dayIsEmpty =>
      _dayAttempted && !_dayLoading && _dayFailure == null && _dayTasks.isEmpty;

  CalendarPagePhase get dayPhase {
    if (!_visible && _dayTasks.isEmpty) return CalendarPagePhase.idle;
    if (_dayFailure != null && _dayTasks.isEmpty) {
      return _dayFailure!.kind == CalendarFailureKind.denied
          ? CalendarPagePhase.denied
          : CalendarPagePhase.failed;
    }
    if (_dayTasks.isEmpty) {
      return _dayLoading || !_dayAttempted
          ? CalendarPagePhase.loading
          : CalendarPagePhase.ready;
    }
    return _dayLoading ? CalendarPagePhase.refreshing : CalendarPagePhase.ready;
  }

  // ---- 层级导航 ---------------------------------------------------------

  /// 目标人员详情：把同一 selectedDay 直接落到指定视图，不经过层级栈。
  ///
  /// 月/周/日切换只换视图，不改变 selectedDay；正常本人页面沿用原有
  /// [openMonth]/[openWeekFor]/[openDay] 路径。
  void showTargetWindow({
    required CalendarLevel level,
    required DateTime selectedDay,
  }) {
    if (_disposed) return;
    final DateTime value = CalendarDateMath.dateOnly(selectedDay);
    _selectedDay = value;
    _visibleMonth = CalendarDateMath.startOfMonth(value);
    _weekStart = CalendarDateMath.startOfWeek(value);
    _level = level;
    _notify();
    unawaited(ensureLoaded());
  }

  /// 目标详情选择某日但不切换视图；日视图会同时读取该日。
  void selectDay(DateTime day) {
    if (_disposed) return;
    final DateTime value = CalendarDateMath.dateOnly(day);
    if (CalendarDateMath.isSameDay(value, _selectedDay)) return;
    _selectedDay = value;
    _notify();
    if (_level == CalendarLevel.day) {
      unawaited(ensureLoaded());
    }
  }

  /// 回到月视图（不改变显示月份，也不改变所选日期）。
  void openMonth() {
    if (_level == CalendarLevel.month) return;
    _level = CalendarLevel.month;
    _notify();
    unawaited(refresh());
  }

  /// 月视图点日期 / `+n` 提示 / 任务行 → 进入该日期所在**周**（不直接进任务详情）。
  void openWeekFor(DateTime day) {
    final DateTime value = CalendarDateMath.dateOnly(day);
    _weekStart = CalendarDateMath.startOfWeek(value);
    // 记住是从哪一天进入的：周视图据此给所选日期画轮廓（形状标记，不只靠颜色）；
    // 从日返回周时也仍能标出同一日期。
    _selectedDay = value;
    _level = CalendarLevel.week;
    _cancelContinuousLoads();
    _notify();
    unawaited(ensureLoaded());
  }

  /// 周视图点日期 → 进入该日**日视图**。
  void openDay(DateTime day) {
    final DateTime value = CalendarDateMath.dateOnly(day);
    _selectedDay = value;
    _level = CalendarLevel.day;
    _notify();
    unawaited(ensureLoaded());
  }

  /// 逐级返回：日 → 周 → 月。返回是否处理了本次返回（月视图返回 false，交给系统返回）。
  bool goBackOneLevel() {
    switch (_level) {
      case CalendarLevel.day:
        _dayEpoch += 1; // 作废在途的日读取
        _dayLoading = false;
        _dayLoadingMore = false;
        _level = CalendarLevel.week;
        _notify();
        unawaited(ensureLoaded());
        return true;
      case CalendarLevel.week:
        _level = CalendarLevel.month;
        _notify();
        unawaited(refresh());
        return true;
      case CalendarLevel.month:
        return false;
    }
  }

  // ---- 月份导航 ---------------------------------------------------------

  /// 按当前粒度翻到相邻日期范围，保留视图层级及最初进入的月份。
  void showAdjacentPeriod({required bool forward}) {
    if (_disposed || !_visible) return;
    final int step = forward ? 1 : -1;
    switch (_level) {
      case CalendarLevel.month:
        showMonth(CalendarDateMath.addMonths(_visibleMonth, step));
        return;
      case CalendarLevel.week:
        _weekStart = CalendarDateMath.addDays(_weekStart, step * 7);
        _selectedDay = CalendarDateMath.addDays(_selectedDay, step * 7);
      case CalendarLevel.day:
        _selectedDay = CalendarDateMath.addDays(_selectedDay, step);
        // 日视图跨周后，返回该日所在周；继续返回仍回到进入前的月份。
        _weekStart = CalendarDateMath.startOfWeek(_selectedDay);
    }
    _notify();
    unawaited(ensureLoaded());
  }

  /// 显示某个月（`YYYY.MM` 面板确认后也走这里）。
  void showMonth(DateTime month) {
    final DateTime value = CalendarDateMath.startOfMonth(month);
    if (CalendarDateMath.isSameMonth(value, _visibleMonth)) return;
    _visibleMonth = value;
    _notify();
    unawaited(ensureLoaded());
  }

  /// 连续月视图滚动时同步页眉月份。
  ///
  /// 与 [showMonth] 不同，本方法不主动读取单个月份：连续视图会在可见周范围
  /// 回调里按前后缓冲读取，避免每跨一个月就单独发起一次「当前月」请求。
  void setVisibleMonth(DateTime month) {
    if (_disposed) return;
    final DateTime value = CalendarDateMath.startOfMonth(month);
    if (CalendarDateMath.isSameMonth(value, _visibleMonth)) return;
    _visibleMonth = value;
    _notify();
  }

  /// 前一个月。
  void showPreviousMonth() =>
      showMonth(CalendarDateMath.addMonths(_visibleMonth, -1));

  /// 后一个月。
  void showNextMonth() =>
      showMonth(CalendarDateMath.addMonths(_visibleMonth, 1));

  /// 「回到本月」—— 统一叫法，不叫「回到今天」。
  void backToCurrentMonth() => showMonth(_today);

  /// 年月选择面板**确认后**才调用；未确认而关闭面板不得改变显示月份。
  void applyMonthSelection(int year, int month) =>
      showMonth(DateTime(year, month));

  // ---- 读取 -------------------------------------------------------------

  /// 首屏读取：仅在从未读取过该查询时发起；已读取过则复用，不重复请求。
  Future<void> ensureLoaded() async {
    if (_disposed || !_visible) return;
    if (_level == CalendarLevel.day) {
      await _ensureDayLoaded();
      return;
    }
    await _ensureRangeLoaded();
  }

  /// 下拉刷新 / 数据区重试：复用同一加载协调，重新读取当前上下文。
  ///
  /// 保留层级、所选日期、显示月份；同一查询的在途读取会被合并，不叠加请求。
  /// 月视图刷新可见月份及其前后缓冲，已载入的旧内容在刷新期间继续可见。
  Future<void> refresh() async {
    if (_disposed || !_visible) return;
    if (_level == CalendarLevel.day) {
      await _loadDayFirstPage();
      return;
    }
    if (_level == CalendarLevel.month) {
      await _refreshContinuousMonths();
      return;
    }
    final Object key = rangeKey;
    _rangeLoadedKey = key;
    await _coordinator.refresh(_rangeRequest(key, rangeQuery));
  }

  /// Only the timer uses conditional reads. Explicit refresh remains a full GET.
  Future<bool> poll() async {
    if (_disposed ||
        !_visible ||
        _level != CalendarLevel.month ||
        _pollingStopped) {
      return false;
    }
    return _refreshContinuousMonths(conditional: true);
  }

  Future<bool> _refreshContinuousMonths({bool conditional = false}) async {
    final Set<DateTime> months = _activeContinuousMonths.isNotEmpty
        ? _activeContinuousMonths
        : _visibleMonthSet;
    if (months.isEmpty) return true;
    _rangeLoadedKey = rangeKey;
    _continuousAttemptedMonths.addAll(months);
    _continuousLoadQueue.removeWhere(months.contains);
    for (final DateTime month in months) {
      _continuousQueuedMonths.remove(month);
    }
    final results = await Future.wait(<Future<LoadResult<Object?>>>[
      for (final DateTime month in months)
        (conditional ? _coordinator.read : _coordinator.refresh)(
          LoadRequest(
            key: _monthLoadKey(month),
            onTimeout: () => _rangeNeedsPublication.add(_monthLoadKey(month)),
            intent: conditional
                ? LoadReadIntent.conditionalPoll
                : LoadReadIntent.fullRefresh,
            silentFailure: conditional
                ? (error) =>
                      error is LoadTimeout ||
                      (error is CalendarFailure &&
                          (error.kind == CalendarFailureKind.network ||
                              error.kind == CalendarFailureKind.timeout))
                : null,
            load: () => _readRange(
              _monthLoadQuery(month),
              key: _monthLoadKey(month),
              conditional: conditional,
            ),
          ),
        ),
    ]);
    final denied = results.any(
      (result) =>
          result.error is CalendarFailure &&
          (result.error as CalendarFailure).kind == CalendarFailureKind.denied,
    );
    if (denied && !_pollingStopped) {
      _pollingStopped = true;
      _notify();
    } else if (!conditional && results.every((r) => r.isOk)) {
      _pollingStopped = false;
      _fullRefreshRevision++;
      _notify();
    }
    return results.every((r) => r.isOk);
  }

  /// 数据区重试（失败恢复）：与下拉刷新复用同一协调，不叠加请求。
  Future<void> retry() => refresh();

  /// 日视图数据区重试：首批失败重读首批；下一页失败只重试下一页（已加载内容保留）。
  Future<void> retryDay() async {
    if (_disposed || !_visible) return;
    if (_dayTasks.isEmpty) {
      await _loadDayFirstPage();
      return;
    }
    if (_dayFailure != null) {
      await _loadMoreDay();
      return;
    }
    await _loadDayFirstPage();
  }

  /// 连续月视图报告当前可见日期范围（含首尾）。
  ///
  /// 以真实可见周为准提前读取可见月份与前后缓冲，滚动远离后回收更早的月份。
  /// 只更新数据窗口，不改变所选日期、层级或滚动位置；同一查询不会重复并发。
  void ensureContinuousRange(
    DateTime firstVisibleDay,
    DateTime lastVisibleDay,
  ) {
    if (_disposed) return;
    DateTime from = CalendarDateMath.dateOnly(firstVisibleDay);
    DateTime to = CalendarDateMath.dateOnly(lastVisibleDay);
    if (to.isBefore(from)) {
      final DateTime swap = from;
      from = to;
      to = swap;
    }
    final bool rangeChanged =
        _continuousVisibleStart != from || _continuousVisibleEnd != to;
    if (rangeChanged) {
      _continuousVisibleStart = from;
      _continuousVisibleEnd = to;
    }

    final Set<DateTime> visibleMonths = _monthsBetween(from, to);
    final bool monthsChanged = !setEquals(
      visibleMonths,
      _visibleContinuousMonths,
    );
    if (monthsChanged) {
      _visibleContinuousMonths = visibleMonths;
      _notify();
    }

    if (!_visible) return;
    final Set<DateTime> loadMonths = _monthsBetween(
      CalendarDateMath.addMonths(from, -continuousMonthBuffer),
      CalendarDateMath.addMonths(to, continuousMonthBuffer),
    );
    final bool activeChanged = !setEquals(loadMonths, _activeContinuousMonths);
    _activeContinuousMonths = loadMonths;
    _scheduleContinuousMonths(loadMonths);
    if (activeChanged) _evictContinuousMonths();
  }

  /// 重新读取「业务今天」，供跨零点后回到页面时校正「回到本月」。
  void syncToday() {
    final DateTime value = _clock.businessToday();
    if (CalendarDateMath.isSameDay(value, _today)) return;
    _today = value;
    _notify();
  }

  /// 页面可见性：不可见时不读取，并作废在途读取、结束「进行中」。
  void setVisible(bool visible) {
    if (_disposed || _visible == visible) return;
    _visible = visible;
    if (!visible) {
      _coordinator.cancel(rangeKey);
      // 取消范围要覆盖「正在刷新的可见月份」而不只是预取窗口：
      // 轮询刷新可能在 active 为空时直接读取可见月份。
      for (final DateTime month in <DateTime>{
        ..._activeContinuousMonths,
        ..._visibleMonthSet,
      }) {
        _coordinator.cancel(_monthLoadKey(month));
      }
      _continuousLoadQueue.clear();
      _continuousQueuedMonths.clear();
      _continuousAttemptedMonths.clear();
      if (_dayLoading || _dayLoadingMore) {
        _dayEpoch += 1;
        _dayLoadedKey = null;
        _dayAttempted = false;
      }
      _dayLoading = false;
      _dayLoadingMore = false;
      _notify();
      return;
    }
    syncToday();
    _notify();
    unawaited(ensureLoaded());
    if (_level == CalendarLevel.month) unawaited(refresh());
    if (_level == CalendarLevel.month &&
        _continuousVisibleStart != null &&
        _continuousVisibleEnd != null) {
      ensureContinuousRange(_continuousVisibleStart!, _continuousVisibleEnd!);
    }
  }

  /// 日视图滚到已加载末尾附近时加载下一页。
  ///
  /// 由视图按「视口可见需求」判定后调用（与 design-language 的分页合同一致：
  /// 只有已加载数据不足以覆盖可见范围时才请求下一页）；页面不可见时不请求。
  Future<void> loadMoreDay() async {
    if (_disposed || !_visible) return;
    await _loadMoreDay();
  }

  // ---- 内部实现 ---------------------------------------------------------

  Object _monthLoadKey(DateTime month) {
    final CalendarMonthGrid grid = CalendarDateMath.monthGrid(
      CalendarDateMath.startOfMonth(month),
    );
    return 'calendar:month:'
        '${AppDate.dayShort(grid.start)}..${AppDate.dayShort(grid.end)}';
  }

  CalendarQuery _monthLoadQuery(DateTime month) {
    final CalendarMonthGrid grid = CalendarDateMath.monthGrid(
      CalendarDateMath.startOfMonth(month),
    );
    return CalendarQuery(
      start: grid.start,
      end: grid.end,
      limit: rangePageSize,
    );
  }

  CalendarRangeData _monthData(DateTime month) =>
      (_coordinator.dataOf(_monthLoadKey(month)) as CalendarRangeData?) ??
      CalendarRangeData.empty;

  Set<DateTime> _monthsBetween(DateTime from, DateTime to) {
    DateTime current = CalendarDateMath.startOfMonth(from);
    final DateTime end = CalendarDateMath.startOfMonth(to);
    final Set<DateTime> months = <DateTime>{};
    while (!current.isAfter(end)) {
      months.add(current);
      current = CalendarDateMath.addMonths(current, 1);
    }
    return months;
  }

  void _scheduleContinuousMonths(Set<DateTime> months) {
    for (final DateTime month in months) {
      final Object key = _monthLoadKey(month);
      if (_coordinator.dataOf(key) is CalendarRangeData ||
          _coordinator.isInFlight(key) ||
          _coordinator.phaseOf(key) == LoadPhase.failed) {
        _continuousAttemptedMonths.add(month);
        continue;
      }
      if (_continuousAttemptedMonths.contains(month)) continue;
      _continuousAttemptedMonths.add(month);
      if (_continuousQueuedMonths.add(month)) {
        _continuousLoadQueue.add(month);
      }
    }
    _pumpContinuousQueue();
  }

  /// 离开月视图时停止月窗口预取：旧月份响应不得在周/日视图里继续回写，
  /// 否则会与当前周/日查询竞争页面状态。
  void _cancelContinuousLoads() {
    _continuousLoadQueue.clear();
    _continuousQueuedMonths.clear();
    for (final DateTime month in <DateTime>{
      ..._activeContinuousMonths,
      ..._visibleMonthSet,
    }) {
      final Object key = _monthLoadKey(month);
      _coordinator.cancel(key);
      if (_coordinator.dataOf(key) == null) {
        _continuousAttemptedMonths.remove(month);
      }
    }
  }

  void _pumpContinuousQueue() {
    if (_disposed || !_visible) {
      _continuousLoadQueue.clear();
      _continuousQueuedMonths.clear();
      return;
    }
    while (_continuousInFlight < continuousPrefetchConcurrency &&
        _continuousLoadQueue.isNotEmpty) {
      final DateTime month = _continuousLoadQueue.removeAt(0);
      _continuousQueuedMonths.remove(month);
      if (!_continuousAttemptedMonths.contains(month)) continue;
      final Object key = _monthLoadKey(month);
      if (_coordinator.dataOf(key) is CalendarRangeData ||
          _coordinator.isInFlight(key) ||
          _coordinator.phaseOf(key) == LoadPhase.failed) {
        continue;
      }
      _continuousInFlight += 1;
      final LoadRequest request = LoadRequest(
        key: key,
        onTimeout: () => _rangeNeedsPublication.add(key),
        load: () => _readRange(_monthLoadQuery(month), key: key),
      );
      unawaited(
        _coordinator.read(request).whenComplete(() {
          if (_continuousInFlight > 0) _continuousInFlight -= 1;
          if (!_disposed) _pumpContinuousQueue();
        }),
      );
    }
  }

  /// 回收远离可见窗口的月份，避免长时间翻阅导致缓存无限增长。
  void _evictContinuousMonths() {
    if (_activeContinuousMonths.isEmpty) return;
    final List<DateTime> active = _activeContinuousMonths.toList(
      growable: false,
    )..sort();
    final Set<DateTime> keep = _monthsBetween(
      CalendarDateMath.addMonths(active.first, -continuousMonthBuffer),
      CalendarDateMath.addMonths(active.last, continuousMonthBuffer),
    );
    for (final DateTime month in _continuousAttemptedMonths.toList()) {
      if (keep.contains(month)) continue;
      _continuousAttemptedMonths.remove(month);
      _continuousQueuedMonths.remove(month);
      _continuousLoadQueue.remove(month);
      _coordinator.reset(_monthLoadKey(month));
      _rangeNeedsPublication.remove(_monthLoadKey(month));
    }
  }

  Future<void> _ensureRangeLoaded() async {
    final Object key = rangeKey;
    // 已读取过、未被作废且没有在途读取 → 复用，不重复请求。
    if (_rangeLoadedKey == key &&
        _coordinator.phaseOf(key) != LoadPhase.idle &&
        !_coordinator.isInFlight(key)) {
      return;
    }
    _rangeLoadedKey = key;
    // 在途时协调器把同一 key 的读取合并为同一次流程，这里 await 的是同一次。
    await _coordinator.read(_rangeRequest(key, rangeQuery));
  }

  LoadRequest _rangeRequest(Object key, CalendarQuery query) => LoadRequest(
    key: key,
    onTimeout: () => _rangeNeedsPublication.add(key),
    load: () => _readRange(query, key: key),
  );

  /// 分页取到末页后合并：月/周需要**完整**范围才能算月格条数与周条跨度。
  ///
  /// [key] 非空时，每页返回后、发下一页前检查该轮是否已被取消：
  /// [LoadCoordinator.cancel] 只作废代次，不会中断底层请求；若不在这里自检，
  /// 页面退到后台或被遮挡后仍会继续发后续分页请求。
  Future<Object> _readRange(
    CalendarQuery query, {
    required Object key,
    bool conditional = false,
  }) async {
    try {
      return await _readRangePages(query, key: key, conditional: conditional);
    } catch (_) {
      // A completed page may already have replaced its HTTP cache even when a
      // later page failed. The next complete range must publish cached pages.
      _rangeNeedsPublication.add(key);
      rethrow;
    }
  }

  Future<Object> _readRangePages(
    CalendarQuery query, {
    required Object key,
    required bool conditional,
  }) async {
    final int requestOrder = ++_nextRangeRequestOrder;
    final bool Function() isCancelled = _coordinator.cancellationCheck(key);
    final List<CalendarTask> collected = <CalendarTask>[];
    CalendarQuery current = query;
    bool allNotModified = conditional;
    for (int page = 0; page < maxRangePages; page++) {
      if (isCancelled()) {
        throw const LoadCancelled('本轮范围读取已随页面不可见取消');
      }
      final CalendarTaskPage result = await _repository.readTasks(
        current,
        conditional: conditional,
      );
      allNotModified = allNotModified && result.notModified;
      collected.addAll(result.tasks);
      if (isCancelled()) {
        throw const LoadCancelled('本轮范围读取已随页面不可见取消');
      }
      if (!result.hasMore) {
        if (allNotModified && !_rangeNeedsPublication.contains(key)) {
          return const LoadNoChange();
        }
        _rangeNeedsPublication.remove(key);
        return CalendarRangeData(
          tasks: CalendarTaskLayout.sortTasks(collected),
          requestOrder: requestOrder,
        );
      }
      current = current.nextPage();
    }
    // 仍未到末页：如实标记未全部载入，不假装完整。
    if (allNotModified && !_rangeNeedsPublication.contains(key)) {
      return const LoadNoChange();
    }
    _rangeNeedsPublication.remove(key);
    return CalendarRangeData(
      tasks: CalendarTaskLayout.sortTasks(collected),
      truncated: true,
      requestOrder: requestOrder,
    );
  }

  Future<void> _ensureDayLoaded() async {
    final Object key = dayKey;
    final Future<void>? pending = _dayInFlight;
    if (pending != null && _dayInFlightKey == key) return pending;
    if (_dayLoadedKey == key && _dayAttempted) return;
    await _loadDayFirstPage();
  }

  /// 读取该日首批。同一查询已在读取时复用同一流程，不叠加并发。
  Future<void> _loadDayFirstPage() {
    final Object key = dayKey;
    final Future<void>? pending = _dayInFlight;
    if (pending != null && _dayInFlightKey == key) return pending;
    late final Future<void> run;
    run = _runDayFirstPage().whenComplete(() {
      if (identical(_dayInFlight, run)) {
        _dayInFlight = null;
        _dayInFlightKey = null;
      }
    });
    _dayInFlight = run;
    _dayInFlightKey = key;
    return run;
  }

  Future<void> _runDayFirstPage() async {
    final Object key = dayKey;
    final int epoch = _dayEpoch + 1;
    _dayEpoch = epoch;
    if (_dayLoadedKey != key) {
      // 翻日不能在新日期下沿用前一天的任务或分页游标。
      _dayTasks.clear();
      _dayHasMore = false;
      _dayAttempted = false;
    }
    _dayLoadedKey = key;
    _dayLoading = true;
    _dayLoadingMore = false;
    _dayFailure = null;
    _notify();

    try {
      final CalendarTaskPage result = await _repository.readTasks(
        CalendarQuery(
          start: _selectedDay,
          end: _selectedDay,
          limit: dayPageSize,
        ),
      );
      if (_disposed || epoch != _dayEpoch) return;
      _dayTasks
        ..clear()
        ..addAll(CalendarTaskLayout.sortTasks(result.tasks));
      _dayHasMore = result.hasMore;
      _dayAttempted = true;
      _dayLoading = false;
      _notify();
    } catch (error) {
      if (_disposed || epoch != _dayEpoch) return;
      _dayAttempted = true;
      _dayLoading = false;
      // 失败保留已加载内容（不置空），失败不会被空内容顶替。
      _dayFailure = CalendarFailure.from(error);
      _notify();
    }
  }

  Future<void> _loadMoreDay() async {
    if (_dayLoading || _dayLoadingMore || !_dayHasMore) return;
    final int epoch = _dayEpoch;
    _dayLoadingMore = true;
    _dayFailure = null;
    _notify();
    try {
      final CalendarTaskPage result = await _repository.readTasks(
        CalendarQuery(
          start: _selectedDay,
          end: _selectedDay,
          offset: _dayTasks.length,
          limit: dayPageSize,
        ),
      );
      if (_disposed || epoch != _dayEpoch) return;
      final List<CalendarTask> merged = CalendarTaskLayout.sortTasks(
        <CalendarTask>[..._dayTasks, ...result.tasks],
      );
      _dayTasks
        ..clear()
        ..addAll(merged);
      _dayHasMore = result.hasMore;
      _dayLoadingMore = false;
      _notify();
    } catch (error) {
      if (_disposed || epoch != _dayEpoch) return;
      _dayLoadingMore = false;
      // 下一页失败：已加载内容保持，不显示为已到末尾。
      _dayFailure = CalendarFailure.from(error);
      _notify();
    }
  }

  void _onCoordinatorChanged() => _notify();

  void _notify() {
    if (_disposed) return;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _coordinator.removeListener(_onCoordinatorChanged);
    // 作废在途读取并结束反馈。自建的加载协调器**只作废不销毁**：作废之后
    // 迟到的回调仍会触发协调器自身的通知，销毁它会让那些回调变成
    // 「已销毁对象被使用」；协调器不持有页面资源，由 GC 回收即可。
    _coordinator.cancelAll();
    super.dispose();
  }
}
