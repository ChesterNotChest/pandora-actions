import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import 'task_models.dart';
import 'task_repository.dart';
import 'task_rules.dart';

/// 管理端任务列表控制器。
///
/// - 过滤先于排序：筛选条件进入查询指纹，服务端按 [TaskListQuery.matches] 过滤，
///   页面再以 [TaskOrdering] 的同一口径呈现（不新增状态、不改变集合内容）；
/// - 分页复用共用 [PagedListController]：按视口需要加载、末页由后端显式给出、
///   失败保留已加载内容、查询变化作废旧响应、不可见时不请求；
/// - 刷新保留当前筛选条件，不隐式写入任何数据。
class AdminTaskListController extends ChangeNotifier {
  AdminTaskListController({
    required this._repository,
    this._query = const TaskListQuery(),
    int pageSize = 20,
  }) {
    _paged = PagedListController<TaskView>(
      loader: _load,
      queryKey: _query.fingerprint,
      pageSize: pageSize,
    );
    _paged.addListener(_forward);
  }

  final AdminTaskRepository _repository;

  TaskListQuery _query;

  late final PagedListController<TaskView> _paged;

  int? _total;
  bool _disposed = false;

  TaskListQuery get query => _query;

  /// 供共用的 [PagedListView] 接线（视口判定、末页、失败重试都在该控制器内）。
  PagedListController<TaskView> get paged => _paged;

  /// 已加载条目，按 `backend--task` 的已确认口径排序。
  List<TaskView> get items => TaskOrdering.sorted(_paged.items);

  bool get hasMore => _paged.hasMore;

  bool get isLoadingNext => _paged.isLoadingNext;

  bool get isInitialLoading => _paged.isInitialLoading;

  bool get hasLoadedOnce => _paged.hasLoadedOnce;

  int get loadedPages => _paged.loadedPages;

  bool get isVisible => _paged.isVisible;

  int? get total => _total;

  /// 失败对象（分页失败时保留已加载内容，由底部呈现失败与重试）。
  Object? get error => _paged.error;

  /// 区域阶段：首取失败 → failed；首取中 → loading；成功但为空 → empty。
  AsyncPhase get phase {
    if (_paged.error != null && _paged.items.isEmpty) return AsyncPhase.failed;
    if (_paged.isInitialLoading && _paged.items.isEmpty) {
      return AsyncPhase.loading;
    }
    if (_paged.items.isEmpty && !_paged.hasLoadedOnce) {
      return AsyncPhase.loading;
    }
    if (_paged.isEmpty) return AsyncPhase.empty;
    return AsyncPhase.ready;
  }

  void setStatusFilter(TaskStatusFilter status) =>
      _applyQuery(_query.copyWith(status: status));

  void setKeyword(String keyword) =>
      _applyQuery(_query.copyWith(keyword: keyword));

  void clearFilters() => _applyQuery(const TaskListQuery());

  Future<void> loadIfNeeded() => _paged.loadInitialIfNeeded();

  /// 重新读取当前查询：保留筛选条件，不隐式写入。
  Future<void> reload() => _paged.refresh();

  Future<void> retry() => _paged.retry();

  Future<void> loadMore() => _paged.loadMore();

  void onViewportChanged(double scrolledPixels, double viewportExtent) =>
      _paged.onViewportChanged(scrolledPixels, viewportExtent);

  void setVisible(bool visible) => _paged.setVisible(visible);

  void _applyQuery(TaskListQuery next) {
    if (next == _query) return;
    _query = next;
    _total = null;
    _paged.changeQuery(next.fingerprint);
    notifyListeners();
    // 查询条件改变即按新条件读取首批（同一指纹复用已加载数据，不叠加并发）。
    unawaited(_paged.loadInitialIfNeeded());
  }

  Future<PageResult<TaskView>> _load(int offset, int limit) async {
    final PageResult<TaskView> page = await _repository.listTasks(
      _query,
      offset: offset,
      limit: limit,
    );
    _total = page.total;
    return page;
  }

  void _forward() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _paged.removeListener(_forward);
    _paged.dispose();
    super.dispose();
  }
}
