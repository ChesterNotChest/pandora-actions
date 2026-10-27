import 'package:flutter/foundation.dart';

import 'audit_models.dart';
import 'audit_repository.dart';
import 'audit_stats_models.dart';

/// 最近 52 周统计的独立读取阶段。
enum AuditStatsPhase { idle, loading, ready, failed, denied }

/// 热力图统计控制器。
///
/// 与列表控制器完全独立：不接收列表筛选/分页参数，不因列表筛选、页码或页大小
/// 重新请求；失败只清理统计自身，不触碰列表结果。命中 403 时由页面统一进入
/// 无权限态。
class AuditStatsController extends ChangeNotifier {
  AuditStatsController({required this.repository});

  final AdminAuditRepository repository;

  AuditStats? _stats;
  AuditStatsPhase _phase = AuditStatsPhase.idle;
  AuditFailure? _failure;
  int _generation = 0;
  bool _disposed = false;

  AuditStats? get stats => _stats;

  AuditStatsPhase get phase => _phase;

  AuditFailure? get failure => _failure;

  bool get isLoading =>
      _phase == AuditStatsPhase.loading || _phase == AuditStatsPhase.idle;

  bool get isReady => _phase == AuditStatsPhase.ready;

  bool get isDenied => _phase == AuditStatsPhase.denied;

  bool get isFailed => _phase == AuditStatsPhase.failed;

  /// 首次加载；只有尚未取得结论时发请求。
  Future<void> load() async {
    if (_disposed || _phase != AuditStatsPhase.idle) return;
    await _load();
  }

  /// 失败重试；无权限态不提供重试。
  Future<void> retry() async {
    if (_disposed || _phase != AuditStatsPhase.failed) return;
    await _load();
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    super.dispose();
  }

  Future<void> _load() async {
    final int generation = ++_generation;
    _stats = null;
    _failure = null;
    _phase = AuditStatsPhase.loading;
    _safeNotify();
    try {
      final AuditStats result = await repository.fetchStats();
      if (_disposed || generation != _generation) return;
      _stats = result;
      _phase = AuditStatsPhase.ready;
    } on AuditFailure catch (failure) {
      if (_disposed || generation != _generation) return;
      _stats = null;
      _failure = failure;
      _phase = failure.kind.isDenied
          ? AuditStatsPhase.denied
          : AuditStatsPhase.failed;
    } on Object {
      if (_disposed || generation != _generation) return;
      _stats = null;
      _failure = const AuditFailure(AuditFailureKind.unknown);
      _phase = AuditStatsPhase.failed;
    }
    _safeNotify();
  }

  void _safeNotify() {
    if (_disposed) return;
    notifyListeners();
  }
}
