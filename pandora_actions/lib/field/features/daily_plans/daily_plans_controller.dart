import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../../core/time/business_time.dart';
import '../calendar/calendar_date_math.dart';
import 'daily_plan_models.dart';
import 'daily_plans_repository.dart';

/// 每日事项区域读取阶段。
enum DailyPlansPhase { idle, loading, refreshing, ready, empty, failed, denied }

/// 私有每日事项的月缓存和写入协调器。
///
/// 服务端按业务月返回完整数组；成功响应整体替换该月快照。网络/解析失败时
/// 保留最近完整快照。同账号刷新不会取消在途 PATCH，GET 只有在发起后没有
/// 更新提交时才允许发布，避免旧数据覆盖已提交日期。
class DailyPlansController extends ChangeNotifier {
  factory DailyPlansController({
    required DailyPlansRepository repository,
    required BusinessTime businessTime,
    String? sessionKey,
    DateTime Function()? now,
  }) => DailyPlansController._(
    repository: repository,
    businessTime: businessTime,
    sessionKey: sessionKey,
    now: now ?? DateTime.now,
  );

  DailyPlansController._({
    required this.repository,
    required this.businessTime,
    required this._sessionKey,
    required this._now,
  }) {
    _today = businessTime.today(_now);
    _visibleMonth = CalendarDateMath.startOfMonth(_today);
    _visibleMonths = <DateTime>{_visibleMonth};
    _activeMonths = <DateTime>{_visibleMonth};
  }

  final DailyPlansRepository repository;
  final BusinessTime businessTime;
  final DateTime Function() _now;

  late DateTime _today;
  late DateTime _visibleMonth;
  String? _sessionKey;

  final Map<DateTime, List<DailyPlan>> _completeByMonth =
      <DateTime, List<DailyPlan>>{};
  final Map<DateTime, DailyPlansFailure> _failures =
      <DateTime, DailyPlansFailure>{};
  final Set<DateTime> _loadingMonths = <DateTime>{};
  final Set<DateTime> _refreshingMonths = <DateTime>{};
  final Set<DateTime> _attemptedMonths = <DateTime>{};
  final Set<DateTime> _dirtyMonths = <DateTime>{};
  final Set<DateTime> _staleMonths = <DateTime>{};
  final Map<DateTime, Future<void>> _inflight = <DateTime, Future<void>>{};

  Set<DateTime> _visibleMonths = <DateTime>{};
  Set<DateTime> _activeMonths = <DateTime>{};

  bool _visible = true;
  bool _disposed = false;
  int _generation = 0;
  int _sessionEpoch = 0;
  int _mutationEpoch = 0;
  int _pendingMutations = 0;
  final Set<int> _writingPlans = <int>{};
  bool _reloadScheduled = false;

  DateTime get today => _today;
  DateTime get visibleMonth => _visibleMonth;

  /// 当前注入时钟的 UTC 瞬时；供页面计算下一个业务午夜，不暴露可变状态。
  DateTime get currentInstant => _now();
  bool get isVisible => _visible;
  bool get isDisposed => _disposed;
  int get pendingMutations => _pendingMutations;

  /// 当前可见范围对应的完整快照集合。
  List<DailyPlan> get currentPlans {
    if (_disposed) return const <DailyPlan>[];
    final Iterable<DateTime> months = _visibleMonths.isEmpty
        ? <DateTime>{_visibleMonth}
        : _visibleMonths;
    final Map<int, DailyPlan> byId = <int, DailyPlan>{};
    for (final DateTime month in months) {
      for (final DailyPlan plan
          in _completeByMonth[month] ?? const <DailyPlan>[]) {
        byId[plan.id] = plan;
      }
    }
    return _sorted(byId.values);
  }

  bool get hasCompleteData =>
      (_visibleMonths.isEmpty ? <DateTime>{_visibleMonth} : _visibleMonths).any(
        _completeByMonth.containsKey,
      );

  bool get hasAnyItems => currentPlans.isNotEmpty;

  /// 当前可见月份中最近一次失败；有旧快照时 UI 显示为本次刷新失败。
  DailyPlansFailure? get failure {
    final Set<DateTime> months = _statusMonths;
    for (final DateTime month in months) {
      final DailyPlansFailure? failed = _failures[month];
      if (failed != null) return failed;
    }
    return null;
  }

  DailyPlansPhase get phase {
    if (!_visible || _disposed) return DailyPlansPhase.idle;
    final Set<DateTime> months = _statusMonths;
    final bool hasComplete = months.any(_completeByMonth.containsKey);
    final bool hasFailure = months.any(_failures.containsKey);
    final bool busy = months.any(
      (DateTime month) =>
          _loadingMonths.contains(month) || _refreshingMonths.contains(month),
    );
    final DailyPlansFailure? failed = failure;
    if (!hasComplete && hasFailure) {
      return failed?.kind == DailyPlansFailureKind.denied
          ? DailyPlansPhase.denied
          : DailyPlansPhase.failed;
    }
    if (!hasComplete && busy) return DailyPlansPhase.loading;
    if (!hasComplete) {
      final bool attempted = months.every(_attemptedMonths.contains);
      if (attempted) return DailyPlansPhase.empty;
      return DailyPlansPhase.loading;
    }
    if (busy) return DailyPlansPhase.refreshing;
    if (!hasAnyItems) return DailyPlansPhase.empty;
    return DailyPlansPhase.ready;
  }

  bool get isRefreshing {
    final Set<DateTime> months = _statusMonths;
    return months.any(
      (DateTime month) =>
          _refreshingMonths.contains(month) || _loadingMonths.contains(month),
    );
  }

  Set<DateTime> get _statusMonths =>
      _visibleMonths.isEmpty ? <DateTime>{_visibleMonth} : _visibleMonths;

  /// 当前可见月份里的全部事项（业务日过滤在渲染时做）。
  List<DailyPlan> plansForWeek(DateTime anyDayInWeek) {
    final List<DateTime> days = CalendarDateMath.weekDays(anyDayInWeek);
    final DateTime first = days.first;
    final DateTime last = days.last;
    final Map<int, DailyPlan> byId = <int, DailyPlan>{};
    for (final MapEntry<DateTime, List<DailyPlan>> entry
        in _completeByMonth.entries) {
      if (!_monthMayOverlap(entry.key, first, last)) continue;
      for (final DailyPlan plan in entry.value) {
        final DateTime day = businessTime.dateOfInstant(plan.startInstant);
        if (businessTime.dateOfInstant(plan.endInstant).isBefore(first) ||
            day.isAfter(last)) {
          continue;
        }
        byId[plan.id] = plan;
      }
    }
    return _sorted(byId.values);
  }

  List<DailyPlan> plansOnDay(DateTime day) {
    final DateTime target = CalendarDateMath.dateOnly(day);
    return List<DailyPlan>.unmodifiable(
      plansForWeek(target)
          .where(
            (DailyPlan plan) =>
                !businessTime
                    .dateOfInstant(plan.startInstant)
                    .isAfter(target) &&
                !businessTime.dateOfInstant(plan.endInstant).isBefore(target),
          )
          .toList(growable: false),
    );
  }

  List<DailyPlan> visiblePlansOnDay(DateTime day) {
    final List<DailyPlan> all = plansOnDay(day);
    return all.length <= 2 ? all : List<DailyPlan>.unmodifiable(all.take(2));
  }

  List<DailyPlan> hiddenPlansOnDay(DateTime day) {
    final List<DailyPlan> all = plansOnDay(day);
    return all.length <= 2
        ? const <DailyPlan>[]
        : List<DailyPlan>.unmodifiable(all.skip(2));
  }

  /// 首屏读取当前月及相邻月；默认不重复读取已有完整/失败/在途月份。
  Future<void> ensureLoaded({bool force = false}) async {
    if (!_visible || _disposed) return;
    final DateTime current = _visibleMonth;
    final Set<DateTime> months = <DateTime>{
      CalendarDateMath.addMonths(current, -1),
      current,
      CalendarDateMath.addMonths(current, 1),
    };
    _activeMonths = months;
    await Future.wait(
      months.map(
        (DateTime month) => force ? _loadMonth(month) : _ensureMonth(month),
      ),
    );
  }

  /// 连续视图报告可见周范围；按月读取并预取前后各一个月。
  void ensureRange(DateTime firstVisibleDay, DateTime lastVisibleDay) {
    if (_disposed || !_visible) return;
    DateTime first = CalendarDateMath.dateOnly(firstVisibleDay);
    DateTime last = CalendarDateMath.dateOnly(lastVisibleDay);
    if (last.isBefore(first)) {
      final DateTime swap = first;
      first = last;
      last = swap;
    }
    final Set<DateTime> visible = _monthsBetween(
      CalendarDateMath.startOfMonth(first),
      CalendarDateMath.startOfMonth(last),
    );
    final Set<DateTime> active = _monthsBetween(
      CalendarDateMath.addMonths(CalendarDateMath.startOfMonth(first), -1),
      CalendarDateMath.addMonths(CalendarDateMath.startOfMonth(last), 1),
    );
    final bool changed =
        !setEquals(visible, _visibleMonths) ||
        !setEquals(active, _activeMonths);
    _visibleMonths = visible;
    _activeMonths = active;
    if (changed) notifyListeners();
    for (final DateTime month in active) {
      unawaited(_ensureMonth(month));
    }
  }

  void setVisibleMonth(DateTime month) {
    final DateTime value = CalendarDateMath.startOfMonth(month);
    if (value == _visibleMonth) return;
    _visibleMonth = value;
    _notify();
  }

  Future<void> refresh() async {
    if (!_visible || _disposed) return;
    final Set<DateTime> months = _activeMonths.isEmpty
        ? <DateTime>{_visibleMonth}
        : Set<DateTime>.of(_activeMonths);
    await Future.wait(months.map((DateTime month) => _loadMonth(month)));
  }

  /// 会话/账号变化：清空缓存并使所有迟到响应失效。
  void updateSession(String? sessionKey) {
    if (_sessionKey == sessionKey) return;
    _sessionKey = sessionKey;
    _generation++;
    _sessionEpoch++;
    _completeByMonth.clear();
    _failures.clear();
    _loadingMonths.clear();
    _refreshingMonths.clear();
    _attemptedMonths.clear();
    _dirtyMonths.clear();
    _staleMonths.clear();
    _inflight.clear();
    _pendingMutations = 0;
    _writingPlans.clear();
    _mutationEpoch++;
    _visibleMonths = <DateTime>{_visibleMonth};
    _activeMonths = <DateTime>{_visibleMonth};
    _notify();
    if (_visible) unawaited(ensureLoaded());
  }

  void setVisible(bool visible) {
    if (_disposed || _visible == visible) return;
    _visible = visible;
    _generation++;
    _loadingMonths.clear();
    _refreshingMonths.clear();
    _inflight.clear();
    _notify();
    if (visible) unawaited(ensureLoaded(force: true));
  }

  Future<DailyPlan> create(DailyPlanDraft draft) async {
    _ensureActive();
    _validateDraft(draft);
    final DateTime startInstant = businessTime.toInstant(draft.midnightWall);
    final int session = _beginMutation();
    try {
      final DailyPlan plan = await repository.create(
        content: draft.normalizedContent,
        startInstant: startInstant,
        endInstant: businessTime.toInstant(draft.endWall ?? draft.midnightWall),
      );
      if (_isStaleMutation(session)) return plan;
      _upsertPlan(plan);
      _notify();
      return plan;
    } catch (error) {
      throw DailyPlansFailure.from(error);
    } finally {
      _endMutation(session);
    }
  }

  Future<DailyPlan> updatePlan({
    required DailyPlan plan,
    required DailyPlanDraft draft,
  }) async {
    _ensureActive();
    _validateDraft(draft);
    _lockPlan(plan.id);
    final DateTime startInstant = businessTime.toInstant(draft.midnightWall);
    final int session = _beginMutation();
    try {
      final DailyPlan updated = await repository.update(
        plan.id,
        content: draft.normalizedContent,
        startInstant: startInstant,
        endInstant: businessTime.toInstant(draft.endWall ?? draft.midnightWall),
      );
      if (_isStaleMutation(session)) return updated;
      _replacePlan(plan, updated);
      _notify();
      return updated;
    } catch (error) {
      throw DailyPlansFailure.from(error);
    } finally {
      _unlockPlan(plan.id, session);
      _endMutation(session);
    }
  }

  Future<void> deletePlan(DailyPlan plan) async {
    _ensureActive();
    _lockPlan(plan.id);
    final int session = _beginMutation();
    try {
      await repository.delete(plan.id);
      if (_isStaleMutation(session)) return;
      _removePlanEverywhere(plan.id);
      _notify();
    } catch (error) {
      throw DailyPlansFailure.from(error);
    } finally {
      _unlockPlan(plan.id, session);
      _endMutation(session);
    }
  }

  /// 拖动改期：乐观应用，仅改年月日，原时分秒毫秒由 [DailyPlanTimes] 保留。
  Future<DailyPlan> move(DailyPlan plan, DateTime targetDate) async {
    _ensureActive();
    if (_writingPlans.contains(plan.id)) {
      throw const DailyPlansFailure(
        DailyPlansFailureKind.conflict,
        '该事项正在保存，请稍后再试。',
      );
    }
    final DateTime movedInstant = DailyPlanTimes.moveToDate(
      businessTime,
      plan.startInstant,
      targetDate,
    );
    if (movedInstant == plan.startInstant) return plan;
    _lockPlan(plan.id);
    final DailyPlan optimistic = plan.copyWith(
      startInstant: movedInstant,
      endInstant: plan.endInstant.add(
        movedInstant.difference(plan.startInstant),
      ),
    );
    final int session = _beginMutation();
    _replacePlan(plan, optimistic);
    _notify();
    try {
      final DailyPlan updated = await repository.update(
        plan.id,
        startInstant: movedInstant,
        endInstant: optimistic.endInstant,
      );
      if (_isStaleMutation(session)) return updated;
      _replacePlan(optimistic, updated);
      _notify();
      return updated;
    } catch (error) {
      if (!_isStaleMutation(session)) {
        _replacePlan(optimistic, plan);
        _notify();
      }
      throw DailyPlansFailure.from(error);
    } finally {
      _unlockPlan(plan.id, session);
      _endMutation(session);
    }
  }

  void syncToday() {
    final DateTime value = businessTime.today(_now);
    if (value == _today) return;
    _today = value;
    _notify();
  }

  Future<void> _loadMonth(DateTime month) {
    if (!_visible || _disposed) return Future<void>.value();
    final DateTime key = CalendarDateMath.startOfMonth(month);
    final Future<void>? existing = _inflight[key];
    if (existing != null) return existing;
    final int token = _generation;
    final int epochAtStart = _mutationEpoch;
    final bool hasSnapshot = _completeByMonth.containsKey(key);
    _attemptedMonths.add(key);
    _failures.remove(key);
    if (hasSnapshot) {
      _refreshingMonths.add(key);
    } else {
      _loadingMonths.add(key);
    }
    _notify();
    final Future<void> future = _readMonth(
      key,
      token: token,
      epochAtStart: epochAtStart,
    );
    _inflight[key] = future;
    return future;
  }

  Future<void> _ensureMonth(DateTime month) {
    if (!_visible || _disposed) return Future<void>.value();
    final DateTime key = CalendarDateMath.startOfMonth(month);
    if (_inflight.containsKey(key) ||
        _completeByMonth.containsKey(key) ||
        _failures.containsKey(key)) {
      return Future<void>.value();
    }
    return _loadMonth(key);
  }

  Future<void> _readMonth(
    DateTime month, {
    required int token,
    required int epochAtStart,
  }) async {
    final ({DateTime start, DateTime end}) range = DailyPlanTimes.monthRange(
      businessTime,
      month,
    );
    try {
      final List<DailyPlan> plans = await repository.readRange(
        start: range.start,
        end: range.end,
      );
      if (_isCancelled(token)) return;
      if (_pendingMutations > 0 || _mutationEpoch != epochAtStart) {
        _staleMonths.add(month);
        return;
      }
      _completeByMonth[month] = _sorted(plans);
      _failures.remove(month);
    } catch (error) {
      if (_isCancelled(token)) return;
      if (_pendingMutations > 0 || _mutationEpoch != epochAtStart) {
        _staleMonths.add(month);
        return;
      }
      _failures[month] = DailyPlansFailure.from(error);
    } finally {
      if (token == _generation) {
        _loadingMonths.remove(month);
        _refreshingMonths.remove(month);
        _inflight.remove(month);
        if (!_isCancelled(token)) notifyListeners();
      }
      _scheduleStaleReload();
    }
  }

  int _beginMutation() {
    _pendingMutations++;
    return _sessionEpoch;
  }

  void _lockPlan(int id) {
    if (!_writingPlans.add(id)) {
      throw const DailyPlansFailure(
        DailyPlansFailureKind.conflict,
        '该事项正在保存，请稍后再试。',
      );
    }
  }

  void _ensureActive() {
    if (_disposed) throw DailyPlansFailure.unavailable;
  }

  void _unlockPlan(int id, int session) {
    if (session == _sessionEpoch) _writingPlans.remove(id);
  }

  void _endMutation(int sessionEpoch) {
    if (sessionEpoch != _sessionEpoch) return;
    _pendingMutations = math.max(0, _pendingMutations - 1);
    _mutationEpoch++;
    _scheduleStaleReload();
  }

  bool _isStaleMutation(int sessionEpoch) =>
      _disposed || sessionEpoch != _sessionEpoch;

  void _scheduleStaleReload() => _scheduleReloads();

  void _scheduleReloads() {
    if (_reloadScheduled ||
        _pendingMutations > 0 ||
        (_staleMonths.isEmpty && _dirtyMonths.isEmpty) ||
        !_visible ||
        _disposed) {
      return;
    }
    _reloadScheduled = true;
    scheduleMicrotask(() {
      _reloadScheduled = false;
      if (_pendingMutations > 0 || !_visible || _disposed) return;
      final Set<DateTime> months = <DateTime>{..._staleMonths, ..._dirtyMonths};
      _staleMonths.clear();
      _dirtyMonths.clear();
      for (final DateTime month in months) {
        unawaited(_loadMonth(month));
      }
    });
  }

  /// 供 UI 在 POST/PATCH/DELETE 成功后重新读取受影响月份。
  void markMonthDirty(DateTime month) {
    _dirtyMonths.add(CalendarDateMath.startOfMonth(month));
    _scheduleReloads();
  }

  void _upsertPlan(DailyPlan plan) {
    final DateTime first = CalendarDateMath.startOfMonth(
      businessTime.dateOfInstant(plan.startInstant),
    );
    final DateTime last = CalendarDateMath.startOfMonth(
      businessTime.dateOfInstant(plan.endInstant),
    );
    for (final entry in _completeByMonth.entries.toList(growable: false)) {
      if (entry.key.isBefore(first) || entry.key.isAfter(last)) continue;
      _completeByMonth[entry.key] = _sorted(<DailyPlan>[
        ...entry.value.where((value) => value.id != plan.id),
        plan,
      ]);
    }
    if (!_completeByMonth.containsKey(first)) {
      _dirtyMonths.add(first);
      _scheduleReloads();
    }
  }

  void _replacePlan(DailyPlan oldPlan, DailyPlan newPlan) {
    _removePlanEverywhere(oldPlan.id);
    _upsertPlan(newPlan);
  }

  void _removePlanEverywhere(int id) {
    for (final MapEntry<DateTime, List<DailyPlan>> entry
        in _completeByMonth.entries.toList(growable: false)) {
      final List<DailyPlan> next = entry.value
          .where((DailyPlan plan) => plan.id != id)
          .toList(growable: false);
      if (next.length != entry.value.length) {
        _completeByMonth[entry.key] = List<DailyPlan>.unmodifiable(next);
      }
    }
  }

  void _validateDraft(DailyPlanDraft draft) {
    if (!draft.hasContent) {
      throw const DailyPlansFailure(
        DailyPlansFailureKind.validation,
        '请填写事项内容。',
      );
    }
    if (draft.normalizedContent.length > 200) {
      throw const DailyPlansFailure(
        DailyPlansFailureKind.validation,
        '事项内容不能超过 200 个字符。',
      );
    }
  }

  bool _isCancelled(int token) => _disposed || token != _generation;

  static List<DailyPlan> _sorted(Iterable<DailyPlan> plans) {
    final List<DailyPlan> list = List<DailyPlan>.of(plans);
    list.sort((DailyPlan a, DailyPlan b) {
      final int byTime = a.startInstant.compareTo(b.startInstant);
      return byTime != 0 ? byTime : a.id.compareTo(b.id);
    });
    return List<DailyPlan>.unmodifiable(list);
  }

  static Set<DateTime> _monthsBetween(DateTime first, DateTime last) {
    DateTime cursor = CalendarDateMath.startOfMonth(first);
    final DateTime end = CalendarDateMath.startOfMonth(last);
    final Set<DateTime> months = <DateTime>{};
    while (!cursor.isAfter(end)) {
      months.add(cursor);
      cursor = CalendarDateMath.addMonths(cursor, 1);
    }
    return months;
  }

  static bool _monthMayOverlap(DateTime month, DateTime first, DateTime last) {
    final DateTime start = CalendarDateMath.startOfMonth(month);
    final DateTime end = CalendarDateMath.lastDayOfMonth(start);
    return !end.isBefore(first) && !start.isAfter(last);
  }

  void _notify() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _sessionEpoch++;
    _generation++;
    super.dispose();
  }
}
