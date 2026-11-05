/// 首页顶部两个公司摘要的读取状态与协调逻辑。
///
/// 两区各自持有状态、世代号和在途读取：
/// * 一格失败不阻止另一格；
/// * 同格同时只发一次读取；
/// * 迟到/超时响应丢弃；
/// * 可见性关闭时作废在途读取，不留常驻加载态；
/// * 刷新失败保留旧内容并标记本次失败。
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:pandora_actions/core/ui/task_status.dart';

import 'home_models.dart';
import 'home_repository.dart';

enum HomeSectionStatus { idle, loading, ready, empty, failed, denied }

@immutable
class HomeSectionState<T> {
  const HomeSectionState({
    required this.id,
    this.status = HomeSectionStatus.idle,
    this.items = const <Never>[],
    this.errorMessage,
    this.failureKind,
    this.errorCode,
    this.errorCause,
    this.isRefreshing = false,
    this.refreshFailed = false,
  });

  final HomeSectionId id;
  final HomeSectionStatus status;
  final List<T> items;
  final String? errorMessage;
  final HomeFailureKind? failureKind;
  final String? errorCode;
  final Object? errorCause;
  final bool isRefreshing;
  final bool refreshFailed;

  bool get hasItems => items.isNotEmpty;

  HomeSectionState<T> copyWith({
    HomeSectionStatus? status,
    List<T>? items,
    String? errorMessage,
    HomeFailureKind? failureKind,
    String? errorCode,
    Object? errorCause,
    bool? isRefreshing,
    bool? refreshFailed,
    bool clearError = false,
  }) => HomeSectionState<T>(
    id: id,
    status: status ?? this.status,
    items: items ?? this.items,
    errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    failureKind: clearError ? null : (failureKind ?? this.failureKind),
    errorCode: clearError ? null : (errorCode ?? this.errorCode),
    errorCause: clearError ? null : (errorCause ?? this.errorCause),
    isRefreshing: isRefreshing ?? this.isRefreshing,
    refreshFailed: refreshFailed ?? this.refreshFailed,
  );

  @override
  String toString() =>
      'HomeSectionState(${id.name}, ${status.name}, ${items.length} 条'
      '${refreshFailed ? ', 本次刷新失败' : ''})';
}

class FieldHomeController extends ChangeNotifier {
  FieldHomeController({
    required this.repository,
    FieldHomeClock? clock,
    this.timeout = const Duration(seconds: 10),
    this.maxItemsPerSection = 10,
  }) : clock = clock ?? FieldHomeClock.configured() {
    _lastVisibleBusinessDay = this.clock.businessToday();
    _goals = _HomeSlot<HomeGoalSummary>(
      id: HomeSectionId.companyGoals,
      fetch: () => repository.loadCompanyGoals(),
      build: (List<HomeGoalSummary> raw) => raw
          .where((HomeGoalSummary goal) => goal.isOngoing)
          .take(maxItemsPerSection)
          .toList(growable: false),
      notify: _notify,
      isVisible: () => _visible,
      isDisposed: () => _disposed,
      timeout: () => timeout,
    );
    _companyTasks = _HomeSlot<HomeTaskSummary>(
      id: HomeSectionId.companyTasks,
      fetch: () => repository.loadCompanyTopTasks(),
      build: _upcomingTasks,
      notify: _notify,
      isVisible: () => _visible,
      isDisposed: () => _disposed,
      timeout: () => timeout,
    );
  }

  final FieldHomeRepository repository;

  /// 业务时钟；公司任务的「今天/未来」和跨天重读使用业务时区。
  final FieldHomeClock clock;
  final Duration timeout;
  final int maxItemsPerSection;

  late final _HomeSlot<HomeGoalSummary> _goals;
  late final _HomeSlot<HomeTaskSummary> _companyTasks;

  bool _visible = true;
  bool _disposed = false;
  bool _refreshing = false;
  late DateTime _lastVisibleBusinessDay;

  HomeSectionState<HomeGoalSummary> get companyGoals => _goals.state;
  HomeSectionState<HomeTaskSummary> get companyTasks => _companyTasks.state;
  bool get isRefreshing => _refreshing;
  bool get isVisible => _visible;
  bool get isDisposed => _disposed;

  HomeSectionState<Object?> stateOf(HomeSectionId id) => switch (id) {
    HomeSectionId.companyGoals => _goals.state,
    HomeSectionId.companyTasks => _companyTasks.state,
  };

  Future<void> loadAllIfNeeded() async {
    if (!_visible || _disposed) return;
    await Future.wait<void>(<Future<void>>[
      _goals.beginRead(),
      _companyTasks.beginRead(),
    ]);
  }

  Future<void> load(HomeSectionId id) => _slotOf(id).beginRead();

  Future<void> retry(HomeSectionId id) {
    if (!_visible || _disposed) return Future<void>.value();
    return _slotOf(id).beginRead(force: true);
  }

  Future<void> refreshAll() async {
    if (!_visible || _disposed) return;
    _refreshing = true;
    _notify();
    try {
      await Future.wait<void>(<Future<void>>[
        _goals.beginRead(force: true),
        _companyTasks.beginRead(force: true),
      ]);
    } finally {
      _refreshing = false;
      if (!_disposed) _notify();
    }
  }

  void setVisible(bool visible) {
    if (_disposed || _visible == visible) return;
    _visible = visible;
    if (!visible) {
      for (final _SlotBase slot in <_SlotBase>[_goals, _companyTasks]) {
        slot.invalidate();
        slot.endBusyOnHide();
      }
      _refreshing = false;
      _notify();
      return;
    }
    final DateTime today = clock.businessToday();
    final bool dayChanged =
        FieldHomeClock.dayIndex(today) !=
        FieldHomeClock.dayIndex(_lastVisibleBusinessDay);
    _lastVisibleBusinessDay = today;
    if (dayChanged) {
      unawaited(retry(HomeSectionId.companyTasks));
    }
    unawaited(loadAllIfNeeded());
  }

  _HomeSlot<Object?> _slotOf(HomeSectionId id) => switch (id) {
    HomeSectionId.companyGoals => _goals,
    HomeSectionId.companyTasks => _companyTasks,
  };

  /// 右上防御性过滤：仅进行中、截止非空且业务日今天或未来，保持服务端顺序。
  List<HomeTaskSummary> _upcomingTasks(List<HomeTaskSummary> raw) {
    final int today = FieldHomeClock.dayIndex(clock.businessToday());
    return raw
        .where((HomeTaskSummary task) {
          if (task.status != TaskStatus.ongoing) return false;
          final DateTime? dueAt = task.dueAt;
          return dueAt != null && FieldHomeClock.dayIndex(dueAt) >= today;
        })
        .take(maxItemsPerSection)
        .toList(growable: false);
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _goals.invalidate();
    _companyTasks.invalidate();
    super.dispose();
  }
}

abstract class _SlotBase {
  void invalidate();
  void endBusyOnHide();
}

class _HomeSlot<T> extends _SlotBase {
  _HomeSlot({
    required this.id,
    required this.fetch,
    required this.build,
    required this.notify,
    required this.isVisible,
    required this.isDisposed,
    required this.timeout,
  }) {
    state = HomeSectionState<T>(id: id);
  }

  final HomeSectionId id;
  final Future<List<T>> Function() fetch;
  final List<T> Function(List<T> raw) build;
  final VoidCallback notify;
  final bool Function() isVisible;
  final bool Function() isDisposed;
  final Duration Function() timeout;

  late HomeSectionState<T> state;
  Future<void>? inFlight;
  int _generation = 0;
  bool _attempted = false;

  void _setState(HomeSectionState<T> next) {
    state = next;
    notify();
  }

  Future<void> beginRead({bool force = false}) {
    if (!isVisible() || isDisposed()) return Future<void>.value();
    if (!force && (_attempted || inFlight != null)) {
      return inFlight ?? Future<void>.value();
    }
    final Future<void>? existing = inFlight;
    if (existing != null) return existing;
    final int token = ++_generation;
    _attempted = true;
    final bool hasOld = state.hasItems;
    _setState(
      state.copyWith(
        status: hasOld ? state.status : HomeSectionStatus.loading,
        isRefreshing: hasOld,
        refreshFailed: false,
        clearError: true,
      ),
    );
    final Future<void> future = _read(token, hasOld: hasOld);
    inFlight = future;
    return future;
  }

  Future<void> _read(int token, {required bool hasOld}) async {
    try {
      final List<T> raw = await fetch().timeout(timeout());
      if (!_current(token)) return;
      final List<T> items = build(raw);
      _setState(
        HomeSectionState<T>(
          id: id,
          status: items.isEmpty
              ? HomeSectionStatus.empty
              : HomeSectionStatus.ready,
          items: List<T>.unmodifiable(items),
          isRefreshing: false,
        ),
      );
    } on FieldHomeFailure catch (failure) {
      if (_current(token)) _fail(failure, hasOld: hasOld);
    } on TimeoutException {
      if (_current(token)) {
        _fail(
          const FieldHomeFailure(
            HomeFailureKind.timeout,
            '读取超时，请重试。',
            code: 'TIMEOUT',
          ),
          hasOld: hasOld,
        );
      }
    } catch (error) {
      if (_current(token)) {
        _fail(FieldHomeFailure.from(error), hasOld: hasOld);
      }
    } finally {
      if (token == _generation) {
        inFlight = null;
        if (!isDisposed()) notify();
      }
    }
  }

  void _fail(FieldHomeFailure failure, {required bool hasOld}) {
    final bool denied = failure.kind == HomeFailureKind.denied;
    if (hasOld && !denied) {
      _setState(
        state.copyWith(
          isRefreshing: false,
          refreshFailed: true,
          errorMessage: failure.userMessage,
          failureKind: failure.kind,
          errorCode: failure.code,
          errorCause: failure.cause ?? failure,
        ),
      );
      return;
    }
    _setState(
      HomeSectionState<T>(
        id: id,
        status: denied ? HomeSectionStatus.denied : HomeSectionStatus.failed,
        errorMessage: failure.userMessage,
        failureKind: failure.kind,
        errorCode: failure.code,
        errorCause: failure.cause ?? failure,
      ),
    );
  }

  bool _current(int token) => !isDisposed() && token == _generation;

  @override
  void invalidate() {
    _generation++;
  }

  @override
  void endBusyOnHide() {
    inFlight = null;
    if (state.status != HomeSectionStatus.ready &&
        state.status != HomeSectionStatus.empty) {
      _attempted = false;
    }
    if (state.isRefreshing ||
        state.status == HomeSectionStatus.loading ||
        state.status == HomeSectionStatus.idle) {
      state = state.copyWith(
        status: state.hasItems
            ? HomeSectionStatus.ready
            : HomeSectionStatus.idle,
        isRefreshing: false,
      );
      notify();
    }
  }
}
