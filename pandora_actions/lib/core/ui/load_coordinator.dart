import 'dart:async';

import 'package:flutter/foundation.dart';

/// 读取达到共用请求层的有限超时。
class LoadTimeout implements Exception {
  const LoadTimeout(this.timeout);

  final Duration timeout;

  @override
  String toString() => '读取超时（${timeout.inSeconds} 秒）';
}

/// 读取被取消或作废（页面离开、查询条件改变、被下一轮刷新接管）。
class LoadCancelled implements Exception {
  const LoadCancelled([this.reason = '本次读取已作废']);

  final String reason;

  @override
  String toString() => reason;
}

enum LoadReadIntent { normal, conditionalPoll, fullRefresh }

/// A conditional read confirmed that the previously published data is current.
class LoadNoChange {
  const LoadNoChange();
}

/// 传给 [LoadCoordinator] 的真实读取请求。
///
/// [key] 同时是「同一数据源 + 同一查询条件」的指纹：同一 key 的并发读取被合并为
/// 一次有效流程；[localDraft] 是本地未保存编辑，读取结果不得覆盖它。
@immutable
class LoadRequest {
  const LoadRequest({
    required this.key,
    required this.load,
    this.timeout = LoadCoordinator.defaultTimeout,
    this.localDraft,
    this.intent = LoadReadIntent.normal,
    this.silentFailure,
    this.onTimeout,
  });

  final Object key;

  /// 真实读取动作。返回页面自有视图数据，不在这里做序列化。
  final Future<Object?> Function() load;

  final Duration timeout;

  /// 本地草稿（未保存输入、未保存的选择与排序）。刷新前后都保留。
  final Object? localDraft;
  final LoadReadIntent intent;

  /// 后台读取失败时仍让调用方收到失败，同时保留已发布的页面状态。
  final bool Function(Object error)? silentFailure;
  final void Function()? onTimeout;

  LoadRequest copyWith({
    Object? key,
    Future<Object?> Function()? load,
    Duration? timeout,
    Object? localDraft,
    LoadReadIntent? intent,
    bool Function(Object error)? silentFailure,
    void Function()? onTimeout,
  }) {
    return LoadRequest(
      key: key ?? this.key,
      load: load ?? this.load,
      timeout: timeout ?? this.timeout,
      localDraft: localDraft ?? this.localDraft,
      intent: intent ?? this.intent,
      silentFailure: silentFailure ?? this.silentFailure,
      onTimeout: onTimeout ?? this.onTimeout,
    );
  }
}

/// 单次读取的结果。
@immutable
class LoadResult<T> {
  const LoadResult({
    required this.phase,
    this.data,
    this.error,
    this.notModified = false,
  });

  final LoadPhase phase;
  final T? data;
  final Object? error;
  final bool notModified;

  bool get isOk => phase == LoadPhase.ready;

  @override
  String toString() => 'LoadResult($phase, data: $data, error: $error)';
}

/// 读取阶段。
enum LoadPhase {
  /// 尚未读取，也没有内容。
  idle,

  /// 首次读取中（尚无内容）。
  loading,

  /// 已有内容，正在刷新。
  refreshing,

  /// 读取成功，已有内容。
  ready,

  /// 读取失败。
  failed,

  /// 本轮流已作废（迟到响应不写回）。
  stale,
}

class _Entry {
  _Entry(this.key, this.epoch);

  final Object key;
  int epoch;
  LoadPhase phase = LoadPhase.idle;
  Object? data;
  Object? error;

  /// 在途请求（同 key 并发时复用同一个）。
  Future<LoadResult<Object?>>? inFlight;
  LoadReadIntent? inFlightIntent;
  bool cancelled = false;
}

/// 刷新、切回与数据区重试共用的加载协调。
///
/// 契约：
/// - 同一数据源与查询条件**不重复并发请求**：同 key 的在途读取被合并为一次；
/// - 每轮读取有世代号（epoch）：旧世代的响应到达即丢弃，不覆盖新上下文；
/// - 达到 [LoadRequest.timeout] 按失败处理，随后才到的响应不再改写页面；
/// - [cancel] / [cancelAll]（页面离开）让本轮反馈结束并作废，不留常驻加载态；
/// - 本地草稿与读取结果分开保存，刷新**不覆盖**草稿，也**不隐式保存/提交**。
class LoadCoordinator extends ChangeNotifier {
  LoadCoordinator({Duration? defaultTimeout})
    : _defaultTimeout = defaultTimeout ?? defaultTimeoutValue;

  /// 共用请求层的有限超时（默认 10 秒）。
  static const Duration defaultTimeoutValue = Duration(seconds: 10);

  /// 与 [defaultTimeoutValue] 同值，供调用方以 `LoadCoordinator.defaultTimeout` 引用。
  static const Duration defaultTimeout = defaultTimeoutValue;

  /// 本协调实例实际使用的超时。
  final Duration _defaultTimeout;

  /// 供页面读取本实例的默认超时。
  Duration get timeout => _defaultTimeout;

  final Map<Object, _Entry> _entries = <Object, _Entry>{};

  /// 每个 key 一个稳定的 [Listenable]：只在**该 key** 的状态变化时通知。
  final Map<Object, _KeyListenable> _keyNotifiers = <Object, _KeyListenable>{};

  _Entry _entry(Object key) => _entries.putIfAbsent(key, () => _Entry(key, 0));

  /// 为某个 key 注册精确重建的监听（不需要整页重建）。
  ///
  /// 返回的对象在多次调用间保持同一实例，因此可以直接交给 `AnimatedBuilder` /
  /// `ListenableBuilder`，不会因为重建而丢失订阅。
  Listenable listenable(Object key) =>
      _keyNotifiers.putIfAbsent(key, () => _KeyListenable(key));

  void _notifyKey(Object key) {
    _keyNotifiers[key]?.notifyListeners();
    notifyListeners();
  }

  LoadPhase phaseOf(Object key) => _entry(key).phase;

  Object? dataOf(Object key) => _entry(key).data;

  Object? errorOf(Object key) => _entry(key).error;

  int epochOf(Object key) => _entry(key).epoch;

  bool isInFlight(Object key) => _entry(key).inFlight != null;

  /// 该 key 当前是否已被取消（迟到响应不写回，也不应继续后续分页）。
  ///
  /// [cancel] 只作废代次、不中断底层请求；需要停止分页的调用方应在每页
  /// 返回后、发下一页前用本方法自检。
  bool isCancelled(Object key) => _entries[key]?.cancelled ?? false;

  /// 保存当前读取的身份，避免同一 key 重启或重建后旧读取继续执行。
  bool Function() cancellationCheck(Object key) {
    final _Entry entry = _entry(key);
    final int epoch = entry.epoch;
    return () =>
        !identical(_entries[key], entry) ||
        entry.cancelled ||
        entry.epoch != epoch;
  }

  // ---- 本地草稿 ---------------------------------------------------------

  final Map<Object, Object?> _drafts = <Object, Object?>{};

  /// 读取该 key 的本地未保存编辑。
  Object? draftOf(Object key) => _drafts[key];

  /// 记录本地编辑（刷新不覆盖它，也不因刷新被隐式提交）。
  void setDraft(Object key, Object? draft) {
    if (draft == null) {
      _drafts.remove(key);
    } else {
      _drafts[key] = draft;
    }
  }

  /// 取出并清除草稿（保存成功后由页面调用）。
  Object? takeDraft(Object key) => _drafts.remove(key);

  bool hasDraft(Object key) => _drafts.containsKey(key);

  // ---- 读取 -------------------------------------------------------------

  /// 读取：同一 key 已有在途请求时复用同一流程，不叠加并发。
  Future<LoadResult<Object?>> read(LoadRequest request) =>
      _run(request, refresh: false);

  /// 下拉刷新 / 切回 / 重试：**复用同一加载协调**。
  ///
  /// 与 [read] 的差别是：刷新会开启新一轮（世代号 +1），从而作废旧轮的迟到响应；
  /// 若已有同 key 的在途读取尚未完成，则合并到那一次，不叠加请求与刷新指示。
  Future<LoadResult<Object?>> refresh(LoadRequest request) =>
      _run(request, refresh: true);

  Future<LoadResult<Object?>> _run(
    LoadRequest request, {
    required bool refresh,
  }) {
    final _Entry entry = _entry(request.key);

    // 已有在途读取 → 合并（切回与下拉同时发生时只有一次有效读取）。
    final Future<LoadResult<Object?>>? existing = entry.inFlight;
    if (existing != null &&
        !(request.intent == LoadReadIntent.fullRefresh &&
            entry.inFlightIntent == LoadReadIntent.conditionalPoll)) {
      return existing;
    }

    entry.epoch += 1;
    final int epoch = entry.epoch;
    entry.cancelled = false;
    entry.error = null;

    if (refresh && entry.data != null) {
      entry.phase = LoadPhase.refreshing;
    } else if (entry.data == null) {
      entry.phase = LoadPhase.loading;
    }
    final silentPoll =
        request.intent == LoadReadIntent.conditionalPoll && entry.data != null;
    if (!silentPoll) _notifyKey(request.key);

    final Completer<LoadResult<Object?>> completer =
        Completer<LoadResult<Object?>>();
    final Future<LoadResult<Object?>> pending = completer.future;
    entry.inFlight = pending;
    entry.inFlightIntent = request.intent;

    () async {
      final Duration limit = request.timeout > Duration.zero
          ? request.timeout
          : _defaultTimeout;
      Object? error;
      Object? data;
      bool timedOut = false;
      bool invalidatedByTimeout = false;

      try {
        data = await request.load().timeout(limit);
        if (request.localDraft != null) {
          // 本地编辑保留：读取结果与原草稿并存，不互相覆盖。
          _drafts[request.key] = request.localDraft;
        }
      } on TimeoutException {
        timedOut = true;
        error = LoadTimeout(limit);
        if (entry.epoch == epoch && !entry.cancelled) {
          entry.epoch++;
          invalidatedByTimeout = true;
          request.onTimeout?.call();
        }
      } catch (e) {
        error = e;
      }

      final bool superseded =
          entry.cancelled ||
          (entry.epoch != epoch &&
              !(invalidatedByTimeout && entry.epoch == epoch + 1));
      if (superseded) {
        // 迟到响应 / 已离开页面：不写回，也不留下常驻加载态。
        if (identical(entry.inFlight, pending)) entry.inFlight = null;
        completer.complete(
          LoadResult<Object?>(
            phase: LoadPhase.stale,
            data: entry.data,
            error: LoadCancelled(timedOut ? '本轮刷新已超时结束' : '本轮读取已被新上下文取代'),
          ),
        );
        return;
      }

      if (error == null && data is LoadNoChange && entry.data != null) {
        final bool phaseChanged = entry.phase != LoadPhase.ready;
        entry.phase = LoadPhase.ready;
        entry.error = null;
        if (identical(entry.inFlight, pending)) {
          entry.inFlight = null;
          entry.inFlightIntent = null;
        }
        completer.complete(
          LoadResult<Object?>(
            phase: LoadPhase.ready,
            data: entry.data,
            notModified: true,
          ),
        );
        if (phaseChanged) _notifyKey(request.key);
        return;
      }

      if (error == null && data is LoadNoChange) {
        error = StateError('条件读取没有可复用的数据');
      }

      if (error != null &&
          entry.data != null &&
          request.silentFailure?.call(error) == true) {
        entry.phase = LoadPhase.ready;
        entry.error = null;
        if (identical(entry.inFlight, pending)) {
          entry.inFlight = null;
          entry.inFlightIntent = null;
        }
        completer.complete(
          LoadResult<Object?>(
            phase: LoadPhase.failed,
            data: entry.data,
            error: error,
          ),
        );
        return;
      }

      if (error != null) {
        // 失败：保留已有有效内容，明确提示失败，不把旧数据标为已更新。
        entry.phase = LoadPhase.failed;
        entry.error = error;
      } else {
        entry.phase = LoadPhase.ready;
        entry.data = data;
        entry.error = null;
      }
      if (identical(entry.inFlight, pending)) {
        entry.inFlight = null;
        entry.inFlightIntent = null;
      }
      completer.complete(
        LoadResult<Object?>(
          phase: entry.phase,
          data: entry.data,
          error: entry.error,
        ),
      );
      _notifyKey(request.key);
    }();

    return pending;
  }

  /// 页面离开 / 查询条件改变：本轮反馈作废，迟到响应不回写。
  void cancel(Object key) {
    // 该 key 从未读过时不建条目：取消一个不存在的读取应当是无操作。
    final _Entry? entry = _entries[key];
    if (entry == null) return;
    entry.cancelled = true;
    entry.epoch += 1;
    final bool wasBusy =
        entry.phase == LoadPhase.loading ||
        entry.phase == LoadPhase.refreshing ||
        entry.inFlight != null;
    entry.inFlight = null;
    entry.inFlightIntent = null;
    if (wasBusy) {
      entry.phase = entry.data == null ? LoadPhase.idle : LoadPhase.ready;
      _notifyKey(key);
    }
  }

  void cancelAll() {
    for (final Object key in _entries.keys.toList(growable: false)) {
      cancel(key);
    }
  }

  /// 清空某个 key 的全部状态（含草稿），供查询条件真正改变时重建。
  void reset(Object key) {
    final _Entry? entry = _entries.remove(key);
    if (entry == null) return;
    entry.cancelled = true;
    _drafts.remove(key);
    _keyNotifiers.remove(key)?.disposeNotifier();
    notifyListeners();
  }

  @override
  void dispose() {
    _entries.clear();
    _drafts.clear();
    for (final _KeyListenable notifier in _keyNotifiers.values) {
      notifier.disposeNotifier();
    }
    _keyNotifiers.clear();
    super.dispose();
  }
}

/// 单个 key 的监听视图：由 [LoadCoordinator] 在该 key 变化时通知订阅者。
class _KeyListenable extends ChangeNotifier implements Listenable {
  _KeyListenable(this.key);

  /// 该监听视图对应的数据源+查询条件指纹。
  final Object key;

  /// 供协调器释放时收尾。
  void disposeNotifier() => dispose();

  @override
  String toString() => '_KeyListenable($key)';
}
