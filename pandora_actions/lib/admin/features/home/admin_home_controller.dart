import 'dart:async';

import 'package:flutter/foundation.dart';

import 'admin_home_models.dart';
import 'admin_home_repository.dart';
import 'journal_wall.dart';

/// 业务日期时钟（默认取设备当前时刻）。
typedef HomeClock = DateTime Function();

/// 管理端首页指标控制器。
///
/// 规格依据 `frontend--admin-home`：
/// - 五项指标各自读取、各自计数、**单项失败不使整页失败**：失败项按「暂不可用」呈现，
///   其余项照常显示真实数值，绝不用 0 或推测值替代；
/// - 真实零显示 0，与「读取失败」严格区分；
/// - 只在读取时跨来源聚合，不建立统计表、汇总实体或缓存快照；
/// - 刷新保留旧值并作废旧世代响应；单项可重试；读取有超时；`dispose` 后不再通知。
class AdminHomeController extends ChangeNotifier {
  AdminHomeController({
    AdminHomeRepository? repository,
    HomeClock? clock,
    int greenWallWeeks = defaultGreenWallWeeks,
    Duration readTimeout = const Duration(seconds: 10),
  })  : _repository = repository ?? const UnconnectedAdminHomeRepository(),
        _clock = clock ?? DateTime.now,
        _greenWallWeeks = greenWallWeeks < minGreenWallWeeks
            ? minGreenWallWeeks
            : (greenWallWeeks > maxGreenWallWeeks
                ? maxGreenWallWeeks
                : greenWallWeeks),
        _timeout = readTimeout {
    for (final HomeMetricId id in HomeMetricId.countMetrics) {
      _counts[id] = const MetricState<int>.loading();
    }
  }

  /// 默认绿墙窗口：最近 12 周（84 天，含当天）。
  static const int defaultGreenWallWeeks = 12;

  static const int minGreenWallWeeks = 1;
  static const int maxGreenWallWeeks = 26;

  final AdminHomeRepository _repository;
  final HomeClock _clock;
  final int _greenWallWeeks;
  /// 单项读取的超时时间（构造参数名为 `readTimeout`）。
  final Duration _timeout;

  final Map<HomeMetricId, MetricState<int>> _counts =
      <HomeMetricId, MetricState<int>>{};
  MetricState<JournalWallData> _journalWall =
      const MetricState<JournalWallData>.loading();

  /// 在途读取：指标 → 该次读取所属世代（刷新后世代变化，旧读取会被作废）。
  final Map<HomeMetricId, int> _inFlight = <HomeMetricId, int>{};

  bool _isRefreshing = false;
  bool _isVisible = true;
  bool _disposed = false;
  int _epoch = 0;

  MetricState<int> get activeHeadcount =>
      _counts[HomeMetricId.activeHeadcount]!;

  MetricState<int> get departmentCount =>
      _counts[HomeMetricId.departmentCount]!;

  MetricState<int> get teamCount => _counts[HomeMetricId.teamCount]!;

  MetricState<int> get goalCount => _counts[HomeMetricId.goalCount]!;

  MetricState<JournalWallData> get journalWall => _journalWall;

  /// 按标识取状态（供页面统一布局使用）。
  MetricState<Object?> stateOf(HomeMetricId id) => id == HomeMetricId.journalWall
      ? _journalWall
      : _counts[id]!;

  MetricState<int> countState(HomeMetricId id) => _counts[id]!;

  bool get isRefreshing => _isRefreshing;

  bool get isVisible => _isVisible;

  bool get isDisposed => _disposed;

  int get greenWallWeeks => _greenWallWeeks;

  Duration get readTimeout => _timeout;

  bool get isAnyLoading =>
      HomeMetricId.values.any((HomeMetricId id) => stateOf(id).isLoading);

  /// 是否存在暂不可用（失败或无权限）的指标；页面据此说明「单项不影响其余」。
  bool get hasUnavailableMetrics => HomeMetricId.values.any((HomeMetricId id) {
        final MetricState<Object?> state = stateOf(id);
        return state.isFailed || state.isDenied;
      });

  /// 首屏读取：只读取尚未就绪、且当前世代没有在途请求的指标。
  ///
  /// 幂等：已就绪的指标不重复请求，同一世代不叠加并发；页面不可见时不发请求。
  Future<void> load() async {
    if (_disposed || !_isVisible) {
      return;
    }
    await _startMetrics(HomeMetricId.values, force: false);
  }

  /// 显式重新读取五项：保留已就绪的旧值（刷新中只做轻量提示），作废旧世代响应。
  Future<void> refresh() async {
    if (_disposed || !_isVisible) {
      return;
    }
    final int epoch = ++_epoch;
    for (final HomeMetricId id in HomeMetricId.countMetrics) {
      if (!_counts[id]!.isReady) {
        _counts[id] = const MetricState<int>.loading();
      }
    }
    if (!_journalWall.isReady) {
      _journalWall = const MetricState<JournalWallData>.loading();
    }
    _isRefreshing = true;
    _notify();
    await _startMetrics(HomeMetricId.values, force: true);
    if (_disposed || epoch != _epoch) {
      return;
    }
    _isRefreshing = false;
    _notify();
  }

  /// 单项失败重试：只重读该指标，不影响其余指标的现有数值。
  ///
  /// 页面不可见时不发请求，也不丢弃已就绪的真实值。
  Future<void> retry(HomeMetricId id) async {
    if (_disposed) {
      return;
    }
    if (!_isVisible) {
      if (!stateOf(id).isReady) {
        _applyFailure(id, MetricFailure.cancelled(_labelOf(id)));
      }
      return;
    }
    final int epoch = _epoch;
    if (_inFlight[id] == epoch) {
      return;
    }
    _setLoading(id);
    _notify();
    _inFlight[id] = epoch;
    await _readMetric(id, epoch);
  }

  /// 页面可见性接入点（管理端外壳可用）：
  /// - 不可见：作废在途响应，未就绪的指标标记为「已取消」，不留常驻加载态；
  /// - 再次可见：只补读尚未就绪的指标，已就绪的值保留。
  void setVisible(bool visible) {
    if (_disposed || _isVisible == visible) {
      return;
    }
    _isVisible = visible;
    if (!visible) {
      _epoch++;
      _isRefreshing = false;
      for (final HomeMetricId id in HomeMetricId.countMetrics) {
        if (!_counts[id]!.isReady) {
          _counts[id] =
              MetricState<int>.failed(MetricFailure.cancelled(id.label));
        }
      }
      if (!_journalWall.isReady) {
        _journalWall = MetricState<JournalWallData>.failed(
          MetricFailure.cancelled(HomeMetricId.journalWall.label),
        );
      }
      _inFlight.clear();
      _notify();
      return;
    }
    _notify();
    unawaited(load());
  }

  @override
  void dispose() {
    _disposed = true;
    _epoch++;
    _inFlight.clear();
    super.dispose();
  }

  /// 服务端东八区业务日期（只取年月日）。
  ///
  /// 只用于计算读取窗口；写入判据一律由服务端按东八区判定。
  DateTime businessToday() {
    final DateTime shifted =
        _clock().toUtc().add(const Duration(hours: 8));
    return DateTime.utc(shifted.year, shifted.month, shifted.day);
  }

  /// 绿墙请求窗口的起始业务日期（含）。
  DateTime greenWallWindowStart() => businessToday()
      .subtract(Duration(days: _greenWallWeeks * 7 - 1));

  Future<void> _startMetrics(
    List<HomeMetricId> ids, {
    required bool force,
  }) async {
    final int epoch = _epoch;
    final List<Future<void>> jobs = <Future<void>>[];
    for (final HomeMetricId id in ids) {
      if (_disposed || !_isVisible) {
        break;
      }
      if (_inFlight[id] == epoch) {
        continue;
      }
      if (!force && stateOf(id).isReady) {
        continue;
      }
      _inFlight[id] = epoch;
      jobs.add(_readMetric(id, epoch));
    }
    if (jobs.isEmpty) {
      return;
    }
    await Future.wait(jobs);
  }

  Future<void> _readMetric(HomeMetricId id, int epoch) async {
    try {
      if (id == HomeMetricId.journalWall) {
        await _readJournalWall(epoch);
      } else {
        await _readCount(id, epoch);
      }
    } on Object catch (error) {
      // 兜底：未预期的错误只让该指标失败，不抛给调用方、不牵连其余指标。
      _applyFailureIfCurrent(
        id,
        epoch,
        MetricFailure.unexpected(error, label: id.label),
      );
    } finally {
      if (_inFlight[id] == epoch) {
        _inFlight.remove(id);
      }
    }
  }

  Future<void> _readCount(HomeMetricId id, int epoch) async {
    try {
      final int value = await _readCountValue(id).timeout(_timeout);
      if (!_accept(epoch)) {
        return;
      }
      _counts[id] = value < 0
          ? MetricState<int>.failed(MetricFailure.invalidRead(
              '${id.label}的读数为负数（$value），无法确认真实计数',
              cause: value,
            ))
          : MetricState<int>.ready(value);
      _notify();
    } on TimeoutException {
      _applyFailureIfCurrent(
        id,
        epoch,
        MetricFailure.timeout(_timeout, label: id.label),
      );
    } on MetricDenied catch (error) {
      _applyFailureIfCurrent(id, epoch, MetricFailure.denied(error.message));
    } on BackendUnavailable catch (error) {
      _applyFailureIfCurrent(
        id,
        epoch,
        MetricFailure.unavailable('${id.label}：${error.message}'),
      );
    } on Object catch (error) {
      _applyFailureIfCurrent(
        id,
        epoch,
        MetricFailure.unexpected(error, label: id.label),
      );
    }
  }

  Future<void> _readJournalWall(int epoch) async {
    final DateTime end = businessToday();
    final DateTime start =
        end.subtract(Duration(days: _greenWallWeeks * 7 - 1));
    try {
      final JournalWallRead read = await _repository
          .readJournalDailyCounts(from: start, to: end)
          .timeout(_timeout);
      if (!_accept(epoch)) {
        return;
      }
      _journalWall = MetricState<JournalWallData>.ready(
        JournalWallData.fromRead(
          requestedStart: start,
          requestedEnd: end,
          read: read,
        ),
      );
      _notify();
    } on JournalWallReadException catch (error) {
      _applyFailureIfCurrent(
        HomeMetricId.journalWall,
        epoch,
        MetricFailure.invalidRead(error.message, cause: error),
      );
    } on TimeoutException {
      _applyFailureIfCurrent(
        HomeMetricId.journalWall,
        epoch,
        MetricFailure.timeout(_timeout, label: HomeMetricId.journalWall.label),
      );
    } on MetricDenied catch (error) {
      _applyFailureIfCurrent(
        HomeMetricId.journalWall,
        epoch,
        MetricFailure.denied(error.message),
      );
    } on BackendUnavailable catch (error) {
      _applyFailureIfCurrent(
        HomeMetricId.journalWall,
        epoch,
        MetricFailure.unavailable(
          '${HomeMetricId.journalWall.label}：${error.message}',
        ),
      );
    } on Object catch (error) {
      _applyFailureIfCurrent(
        HomeMetricId.journalWall,
        epoch,
        MetricFailure.unexpected(
          error,
          label: HomeMetricId.journalWall.label,
        ),
      );
    }
  }

  Future<int> _readCountValue(HomeMetricId id) {
    switch (id) {
      case HomeMetricId.activeHeadcount:
        return _repository.readActiveHeadcount();
      case HomeMetricId.departmentCount:
        return _repository.readDepartmentCount();
      case HomeMetricId.teamCount:
        return _repository.readTeamCount();
      case HomeMetricId.goalCount:
        return _repository.readGoalCount();
      case HomeMetricId.journalWall:
        throw StateError('绿墙不是计数指标，须走 readJournalDailyCounts');
    }
  }

  String _labelOf(HomeMetricId id) => id.label;
  void _setLoading(HomeMetricId id) {
    if (id == HomeMetricId.journalWall) {
      _journalWall = const MetricState<JournalWallData>.loading();
      return;
    }
    _counts[id] = const MetricState<int>.loading();
  }

  void _applyFailureIfCurrent(
    HomeMetricId id,
    int epoch,
    MetricFailure failure,
  ) {
    if (!_accept(epoch)) {
      return;
    }
    _applyFailure(id, failure);
  }

  void _applyFailure(HomeMetricId id, MetricFailure failure) {
    final bool denied = failure.kind == MetricFailureKind.denied;
    if (id == HomeMetricId.journalWall) {
      _journalWall = denied
          ? MetricState<JournalWallData>.denied(failure)
          : MetricState<JournalWallData>.failed(failure);
    } else {
      _counts[id] = denied
          ? MetricState<int>.denied(failure)
          : MetricState<int>.failed(failure);
    }
    _notify();
  }

  bool _accept(int epoch) =>
      !_disposed && _isVisible && epoch == _epoch;

  void _notify() {
    if (_disposed) {
      return;
    }
    notifyListeners();
  }
}
