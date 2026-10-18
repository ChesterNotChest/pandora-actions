import 'dart:async';

import 'package:flutter/foundation.dart';

import 'goal_archive_models.dart';
import 'goal_archive_repository.dart';

/// 归档目标页的读取阶段。
///
/// [failed] 与 [denied] 分开：权限/准入拒绝必须可识别，不与普通读取失败混同；
/// [empty] 只在**成功**且确无已归档目标时出现，失败绝不冒充空
/// （本页规格：查询失败 SHALL 可识别地反馈失败，SHALL NOT 显示过期或虚构的归档数据，
/// 因此查询与刷新失败都会清空列表，而不是保留上一次结果）。
enum GoalArchivePhase { idle, loading, ready, empty, failed, denied }

/// 归档目标页的状态机（应用层，可测试，无 UI 依赖）。
///
/// 负责：只取已归档、分页与末页判据、去重、刷新重建、过期响应作废、
/// 可见性、失败分类（权限 / 准入 / 未连接 / 网络 / 服务端），以及
/// 「失败不展示上一次归档结果」的本页约束。
class GoalArchiveController extends ChangeNotifier {
  GoalArchiveController({
    required this.repository,
    this.pageSize = 20,
    this.prefetchDistance = 400,
  }) : assert(pageSize > 0, 'pageSize 必须为正数'),
       assert(prefetchDistance >= 0, 'prefetchDistance 不得为负');

  final GoalArchiveRepository repository;

  /// 每页条数（分页大小）。
  final int pageSize;

  /// 距已加载末尾多少像素内才请求下一页（视口驱动加载）。
  final double prefetchDistance;

  final List<GoalSummary> _items = <GoalSummary>[];
  final Set<String> _seenGoalIds = <String>{};

  GoalArchivePhase _phase = GoalArchivePhase.idle;
  bool _hasMore = false;
  bool _isLoadingMore = false;
  bool _isRefreshing = false;
  int _loadedPages = 0;
  int? _total;
  int _nextOffset = 0;
  bool _isVisible = true;
  bool _inFlightFirstPage = false;
  bool _refreshMergedWithInitial = false;
  bool _stalledAtEnd = false;
  GoalArchiveFailure? _failure;
  GoalArchiveFailure? _loadMoreFailure;
  int _generation = 0;
  bool _disposed = false;

  // ---------------------------------------------------------------- 只读状态

  GoalArchivePhase get phase => _phase;

  /// 已加载的已归档目标（按服务端顺序呈现，不在本地重排）。
  List<GoalSummary> get items => List<GoalSummary>.unmodifiable(_items);

  bool get hasMore => _hasMore;

  bool get isLoadingMore => _isLoadingMore;

  bool get isRefreshing => _isRefreshing;

  int get loadedPages => _loadedPages;

  int? get total => _total;

  bool get isVisible => _isVisible;

  bool get isEmpty => _phase == GoalArchivePhase.empty;

  /// 整页读取失败（初次查询或刷新）；此时列表为空、不保留上一次结果。
  GoalArchiveFailure? get failure => _failure;

  /// 追加页失败（保留已加载内容，不显示为已到末尾）。
  ///
  /// 只有**同一轮已成功读取**的首批内容会保留：失败的是后续分页，不是当前结果，
  /// 因此不构成「显示过期归档数据」；页脚给出失败与重试，且不谎报末页。
  GoalArchiveFailure? get loadMoreFailure => _loadMoreFailure;

  /// 已加载条数。
  int get loadedCount => _items.length;

  // ------------------------------------------------------------------ 动作

  /// 首屏读取：仅一次；已加载或正在读取时复用，不重复请求。
  Future<void> loadInitial() async {
    if (_disposed || !_isVisible) return;
    if (_phase != GoalArchivePhase.idle || _items.isNotEmpty) return;
    if (_inFlightFirstPage || _isRefreshing) return;
    await _readFirstPage(isRefresh: false);
  }

  /// 显式刷新：首批重建、作废旧轮次的后续页，不混合新旧分页。
  ///
  /// 同一查询已有在途首批读取时合并为同一次读取，不叠加并发请求。
  Future<void> refresh() async {
    if (_disposed || !_isVisible) return;
    if (_isRefreshing) return;
    if (_inFlightFirstPage) {
      _refreshMergedWithInitial = true;
      return;
    }
    await _readFirstPage(isRefresh: true);
  }

  /// 读取下一页：`hasMore == false`、无进展、追加失败未重试时都不发请求。
  Future<void> loadMore() async {
    if (_disposed || !_isVisible) return;
    if (_isLoadingMore || _inFlightFirstPage || _isRefreshing) return;
    if (!_hasMore || _stalledAtEnd) return;
    if (_loadMoreFailure != null) return;
    if (_phase != GoalArchivePhase.ready && _phase != GoalArchivePhase.empty) {
      return;
    }

    _isLoadingMore = true;
    _safeNotify();

    final generation = _generation;
    final outcome = await _read(
      GoalArchiveQuery(offset: _nextOffset, limit: pageSize),
    );
    if (_disposed || generation != _generation) return; // 过期响应：不回写

    _isLoadingMore = false;
    switch (outcome) {
      case _ReadSuccess(:final result):
        _applyNextPage(result);
      case _ReadFailure(:final failure):
        _loadMoreFailure = failure;
    }
    _safeNotify();
  }

  /// 失败重试：整页失败/权限拒绝 → 重建首批；追加失败 → 续取下一页。
  ///
  /// 本页的查询与刷新失败都不保留上一次结果（见 [GoalArchivePhase] 与规格
  /// 「查询失败 SHALL NOT 显示过期或虚构的归档数据」），因此失败态下的重试就是重新查询。
  Future<void> retry() async {
    if (_disposed || !_isVisible) return;
    if (_loadMoreFailure != null &&
        _items.isNotEmpty &&
        _phase == GoalArchivePhase.ready) {
      _loadMoreFailure = null;
      _safeNotify();
      await loadMore();
      return;
    }
    _resetForRebuild();
    await _readFirstPage(isRefresh: false);
  }

  /// 页面可见性：不可见时不请求、不呈现加载态，并作废在途结果。
  void setVisible(bool visible) {
    if (_disposed || _isVisible == visible) return;
    _isVisible = visible;
    if (!visible) {
      _generation++; // 在途结果一律作废，不留常驻加载态
      _inFlightFirstPage = false;
      _isLoadingMore = false;
      _isRefreshing = false;
      _refreshMergedWithInitial = false;
      if (_phase == GoalArchivePhase.loading) _phase = GoalArchivePhase.idle;
      _safeNotify();
      return;
    }
    if (_phase == GoalArchivePhase.idle) {
      unawaited(loadInitial());
    } else {
      _safeNotify(); // 切回续上：复用已加载数据，不从第一页重来
    }
  }

  /// 视口需求驱动：只有可见范围接近已加载末尾时才请求下一页。
  void onViewportChanged({
    required double scrollOffset,
    required double viewportExtent,
    required double loadedExtent,
  }) {
    if (_disposed || !_isVisible) return;
    if (_phase != GoalArchivePhase.ready) return;
    if (!_hasMore || _stalledAtEnd) return;
    if (_isLoadingMore || _loadMoreFailure != null) return;
    if (_inFlightFirstPage || _isRefreshing) return;
    final remaining = loadedExtent - (scrollOffset + viewportExtent);
    if (remaining > prefetchDistance) return;
    unawaited(loadMore());
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    super.dispose();
  }

  // ---------------------------------------------------------------- 内部实现

  Future<void> _readFirstPage({required bool isRefresh}) async {
    if (_disposed || !_isVisible) return;

    if (isRefresh) {
      if (_isRefreshing) return;
      _generation++; // 作废旧轮次（含其后续页）
      _inFlightFirstPage = false;
      _isLoadingMore = false;
      _isRefreshing = true;
    } else {
      if (_inFlightFirstPage) return;
      _inFlightFirstPage = true;
      _phase = GoalArchivePhase.loading;
    }
    _loadMoreFailure = null;
    _stalledAtEnd = false;
    final generation = _generation;
    _safeNotify();

    final outcome = await _read(GoalArchiveQuery(offset: 0, limit: pageSize));
    if (_disposed || generation != _generation) return; // 过期响应：不回写、不 notify

    final merged = _refreshMergedWithInitial;
    _refreshMergedWithInitial = false;
    if (isRefresh) {
      _isRefreshing = false;
    } else {
      _inFlightFirstPage = false;
      if (merged) _isRefreshing = false;
    }

    switch (outcome) {
      case _ReadSuccess(:final result):
        _applyFirstPage(result);
      case _ReadFailure(:final failure):
        // 初次查询与刷新失败同样处理：不保留上一次结果（见 [_applyFirstPageFailure]）。
        _applyFirstPageFailure(failure);
    }
    _safeNotify();
  }

  Future<_ReadOutcome> _read(GoalArchiveQuery query) async {
    try {
      final result = await repository.readArchivedGoals(query);
      return switch (result) {
        GoalArchiveReadSuccess success => _ReadSuccess(success),
        GoalArchiveReadFailure(:final kind, :final message) => _ReadFailure(
          GoalArchiveFailure(kind, message: message),
        ),
      };
    } on GoalArchiveException catch (error) {
      return _ReadFailure(
        GoalArchiveFailure(error.kind, message: error.message),
      );
    } catch (_) {
      // 不把内部异常文本暴露到界面。
      return const _ReadFailure(
        GoalArchiveFailure(GoalArchiveFailureKind.unknown),
      );
    }
  }

  void _applyFirstPage(GoalArchiveReadSuccess result) {
    final archived = <GoalSummary>[];
    final seen = <String>{};
    for (final goal in result.items) {
      if (!goal.isArchived) continue; // 进行中目标绝不进入本页
      if (!seen.add(goal.goalId)) continue; // 同一目标只出现一次
      archived.add(goal);
    }

    _items
      ..clear()
      ..addAll(archived);
    _seenGoalIds
      ..clear()
      ..addAll(seen);
    _nextOffset = result.items.length;
    _loadedPages = 1;
    _hasMore = result.hasMore;
    _total = result.total;
    _failure = null;
    _loadMoreFailure = null;
    _stalledAtEnd = false;
    _phase = archived.isEmpty ? GoalArchivePhase.empty : GoalArchivePhase.ready;
  }

  void _applyFirstPageFailure(GoalArchiveFailure failure) {
    // 本页规格更具体：查询失败 SHALL 可识别地反馈失败，SHALL NOT 显示过期或虚构的归档数据。
    // 因此初次查询与刷新失败都不保留上一次结果，也不以空态冒充失败 ——
    // 清空列表与旧计数，进入 failed/denied，由失败态给出恢复读取入口。
    _resetForRebuild();
    _failure = failure;
    _phase = failure.kind.isDenied
        ? GoalArchivePhase.denied
        : GoalArchivePhase.failed;
  }

  void _applyNextPage(GoalArchiveReadSuccess result) {
    for (final goal in result.items) {
      if (!goal.isArchived) continue;
      if (!_seenGoalIds.add(goal.goalId)) continue;
      _items.add(goal);
    }
    _nextOffset += result.items.length;
    _loadedPages += 1;
    _hasMore = result.hasMore;
    _loadMoreFailure = null;
    if (result.total != null) _total = result.total;
    if (result.items.isEmpty && result.hasMore) {
      // 服务端既说还有更多又返回空页：停止自动续取以免无进展的重复请求；
      // 不把 hasMore 改写成 false（那会以条数猜末页）。
      _stalledAtEnd = true;
    }
    if (_phase == GoalArchivePhase.empty && _items.isNotEmpty) {
      _phase = GoalArchivePhase.ready;
    }
  }

  void _resetForRebuild() {
    _items.clear();
    _seenGoalIds.clear();
    _nextOffset = 0;
    _loadedPages = 0;
    _hasMore = false;
    _total = null;
    _failure = null;
    _loadMoreFailure = null;
    _stalledAtEnd = false;
    _phase = GoalArchivePhase.idle;
  }

  void _safeNotify() {
    if (_disposed) return;
    notifyListeners();
  }
}

sealed class _ReadOutcome {
  const _ReadOutcome();
}

final class _ReadSuccess extends _ReadOutcome {
  const _ReadSuccess(this.result);
  final GoalArchiveReadSuccess result;
}

final class _ReadFailure extends _ReadOutcome {
  const _ReadFailure(this.failure);
  final GoalArchiveFailure failure;
}
