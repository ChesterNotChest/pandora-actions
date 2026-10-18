import 'package:flutter/foundation.dart';

import 'package:pandora_actions/core/ui/paper_ui.dart';

import '../domain/journal_failure.dart';
import '../domain/journal_page.dart';
import '../domain/journal_repository.dart';
import '../domain/journal_task_ref.dart';

/// 任务引用选择列表的呈现阶段。
enum JournalTaskPickerPhase { loading, ready, empty, failed, denied }

/// 引用任务选择查询指纹。
@immutable
class JournalTaskPickerQuery {
  const JournalTaskPickerQuery();

  @override
  bool operator ==(Object other) => other is JournalTaskPickerQuery;

  @override
  int get hashCode => 0;
}

const JournalTaskPickerQuery _pickerQuery = JournalTaskPickerQuery();

/// 任务引用选择控制器：分页候选 + 跨分页保留的勾选。
///
/// 引用是**手动**的（`backend--journal`：不依赖 AI 拆解，也不由 AI 自动建立关联），
/// 候选来自「本人有效关联且可查看」的任务；本类不新增权限规则、不做全公司任务浏览。
class JournalTaskPickerController extends ChangeNotifier {
  JournalTaskPickerController({
    required this.repository,
    Iterable<JournalTaskRef> initiallySelected = const <JournalTaskRef>[],
    this.pageSize = 20,
  }) {
    for (final JournalTaskRef ref in initiallySelected) {
      if (ref.taskId.isEmpty || _selected.containsKey(ref.taskId)) continue;
      _selected[ref.taskId] = ref;
      _order.add(ref.taskId);
    }
    _paged = PagedListController<JournalTaskRef>(
      loader: _loadPage,
      queryKey: _pickerQuery,
      pageSize: pageSize,
    );
    _paged.addListener(_onPagedChanged);
  }

  /// 日志读写端口（与日志页、历史列表共享同一实例）。
  final JournalRepository repository;

  /// 页大小。
  final int pageSize;

  late final PagedListController<JournalTaskRef> _paged;

  /// 勾选顺序（原有勾选在前，新增按本次选择顺序追加）。
  final List<String> _order = <String>[];

  /// taskId → 引用数据。
  final Map<String, JournalTaskRef> _selected = <String, JournalTaskRef>{};

  bool _loadedOnce = false;
  bool _disposed = false;

  List<JournalTaskRef> get items => _paged.items;

  bool get hasMore => _paged.hasMore;

  bool get isLoadingNext => _paged.isLoadingNext;

  bool get isInitialLoading => _paged.isInitialLoading;

  bool get hasLoadedOnce => _loadedOnce;

  bool get isVisible => _paged.isVisible;

  Object? get error => _paged.error;

  String? get failureMessage {
    final Object? failure = _paged.error;
    if (failure == null) return null;
    return journalErrorMessage(failure);
  }

  JournalTaskPickerPhase get phase {
    final Object? failure = _paged.error;
    if (failure != null && _paged.items.isEmpty) {
      if (failure is JournalFailure && failure.isPermissionDenied) {
        return JournalTaskPickerPhase.denied;
      }
      return JournalTaskPickerPhase.failed;
    }
    if (!_loadedOnce && failure == null) return JournalTaskPickerPhase.loading;
    if (_loadedOnce && _paged.items.isEmpty) {
      return JournalTaskPickerPhase.empty;
    }
    return JournalTaskPickerPhase.ready;
  }

  /// 勾选结果（确认后回写编辑草稿；只改草稿，不代表已保存）。
  List<JournalTaskRef> get selection => _order
      .map((String id) => _selected[id])
      .whereType<JournalTaskRef>()
      .toList(growable: false);

  /// 已选条数。
  int get selectedCount => selection.length;

  /// 某任务是否已勾选。
  bool isSelected(String taskId) => _selected.containsKey(taskId);

  void setVisible(bool visible) {
    if (_disposed) return;
    _paged.setVisible(visible);
  }

  Future<void> loadInitialIfNeeded() async {
    if (_disposed) return;
    await _paged.loadInitialIfNeeded();
  }

  void onViewportChanged(double scrolledPixels, double viewportExtent) {
    if (_disposed) return;
    _paged.onViewportChanged(scrolledPixels, viewportExtent);
  }

  Future<void> loadMore() async {
    if (_disposed) return;
    await _paged.loadMore();
  }

  Future<void> retry() async {
    if (_disposed) return;
    await _paged.retry();
  }

  /// 勾选 / 取消勾选。
  void toggle(JournalTaskRef task) {
    if (_selected.containsKey(task.taskId)) {
      unselect(task.taskId);
    } else {
      select(task);
    }
  }

  /// 勾选（跨分页保留）。
  void select(JournalTaskRef task) {
    if (task.taskId.isEmpty) return;
    if (_selected.containsKey(task.taskId)) {
      _selected[task.taskId] = task;
      return;
    }
    _selected[task.taskId] = task;
    _order.add(task.taskId);
    _safeNotify();
  }

  /// 取消勾选。
  void unselect(String taskId) {
    if (!_selected.containsKey(taskId)) return;
    _selected.remove(taskId);
    _order.remove(taskId);
    _safeNotify();
  }

  @override
  void dispose() {
    _disposed = true;
    _paged.removeListener(_onPagedChanged);
    _paged.dispose();
    super.dispose();
  }

  Future<PageResult<JournalTaskRef>> _loadPage(int offset, int limit) async {
    final JournalPage<JournalTaskRef> page = await repository
        .listReferenceableTasks(offset: offset, limit: limit);
    for (final JournalTaskRef ref in page.items) {
      // 已勾选条目保留勾选状态，只更新展示数据（标题/状态可能已变化）。
      if (_selected.containsKey(ref.taskId)) {
        _selected[ref.taskId] = ref;
      }
    }
    _loadedOnce = true;
    return PageResult<JournalTaskRef>(
      items: page.items,
      hasMore: page.hasMore,
      total: page.total,
    );
  }

  void _onPagedChanged() {
    if (_disposed) return;
    notifyListeners();
  }

  void _safeNotify() {
    if (_disposed) return;
    notifyListeners();
  }
}
