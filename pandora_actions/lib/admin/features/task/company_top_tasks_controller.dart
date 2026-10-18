import 'package:flutter/foundation.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import 'company_top_task_config.dart';
import 'task_failures.dart';
import 'task_models.dart';
import 'task_repository.dart';
import 'task_rules.dart';

/// 公司十大任务配置控制器。
///
/// 规则（`frontend--admin-task` + `backend--role-permission`）：
/// - 只有管理员与创始人可以修改；部门老总与团队长即使能登录管理端也只能查看；
/// - 从**全公司范围**手动选择最多十条互不重复的任务，候选分页读取；
/// - 顺序由拖动把手指定；每条有独立显示开关，关闭**不移出**名单；
/// - 已关闭任务只要显示开关开启就保留（由任务自身如实展示状态）；
/// - 已删除/无权查看的任务从主页展示中消失，后续条目整体前移、不留空位、不自动补位；
/// - 保存失败保留本地修改并明确提示未保存，不伪装成功；
/// - 读取结果不覆盖未保存的本地修改。
class CompanyTopTasksController extends ChangeNotifier {
  CompanyTopTasksController({
    required this._repository,
    required this._actor,
    int pageSize = 20,
    this._policy = AdminTaskPolicy.instance,
  }) {
    _candidates = PagedListController<TaskView>(
      loader: _loadCandidates,
      queryKey: candidateQuery.fingerprint,
      pageSize: pageSize,
    );
    _candidates.addListener(_forward);
  }

  final AdminTaskRepository _repository;
  final TaskActor? _actor;
  final AdminTaskPolicy _policy;

  late final PagedListController<TaskView> _candidates;

  final Map<String, TaskView> _known = <String, TaskView>{};

  CompanyTopTasksView? _saved;
  CompanyTopTaskConfig? _draft;
  Set<String> _selection = <String>{};
  String _candidateKeyword = '';
  AsyncPhase _phase = AsyncPhase.loading;
  Object? _errorObject;
  String? _errorMessage;
  String? _message;
  bool _isSaving = false;
  bool _disposed = false;

  // ── 权限 ────────────────────────────────────────────────────────────────

  bool get readOnly => _policy.companyTopTasksBlockReason(_actor) != null;

  String? get readOnlyReason => _policy.companyTopTasksBlockReason(_actor);

  bool get canEdit => !readOnly;

  // ── 读取状态 ────────────────────────────────────────────────────────────

  AsyncPhase get phase => _phase;

  /// 读取失败的对象（用于区分「后端未接入」「无权限」等标题）。
  Object? get errorObject => _errorObject;

  String? get errorMessage => _errorMessage;

  /// 最近一次操作的说明（上限拒绝、保存失败、已保留本地修改等）。
  String? get message => _message;

  bool get isSaving => _isSaving;

  CompanyTopTasksView? get saved => _saved;

  /// 当前编辑中的配置（未保存修改也在此）。
  CompanyTopTaskConfig get draft =>
      _draft ?? _saved?.config ?? const CompanyTopTaskConfig();

  bool get isDirty {
    final CompanyTopTaskConfig baseline =
        _saved?.config ?? const CompanyTopTaskConfig();
    return draft != baseline;
  }

  /// 主页展示内容：按配置顺序、跳过关闭显示与不可用条目、整体前移、不自动补位。
  CompanyTopTasksView get view {
    final List<TaskView> tasks = <TaskView>[];
    void addAll(Iterable<TaskView> source) {
      for (final TaskView task in source) {
        if (!tasks.any((TaskView t) => t.id == task.id)) tasks.add(task);
      }
    }

    final CompanyTopTasksView? savedView = _saved;
    if (savedView != null) addAll(savedView.tasks);
    addAll(_known.values);
    return CompanyTopTasksView(config: draft, tasks: tasks);
  }

  List<TaskView> get displayedTasks => view.displayedTasks;

  List<String> get unavailableTaskIds => view.unavailableTaskIds;

  List<CompanyTopTaskEntry> get entries => draft.entries;

  CompanyTopTaskEntry? entryOf(String taskId) => draft.entryOf(taskId);

  /// 供共用的 [PagedListView] 接线（候选分页）。
  PagedListController<TaskView> get candidatesController => _candidates;

  TaskView? taskOf(String taskId) => view.taskOf(taskId);

  int get selectedCount => _selection.length;

  bool get isFull => draft.isFull;

  void clearMessage() {
    if (_message == null) return;
    _message = null;
    notifyListeners();
  }

  // ── 候选（全公司范围，分页） ─────────────────────────────────────────────

  TaskCandidateQuery get candidateQuery =>
      TaskCandidateQuery(keyword: _candidateKeyword);

  List<TaskView> get candidates => _candidates.items;

  bool get candidatesLoading =>
      _candidates.isInitialLoading || _candidates.isLoadingNext;

  bool get candidatesHasMore => _candidates.hasMore;

  bool get candidatesInitialLoading => _candidates.isInitialLoading;

  Object? get candidatesError => _candidates.error;

  bool isCandidateSelected(String taskId) => _selection.contains(taskId);

  void setCandidateKeyword(String keyword) {
    final TaskCandidateQuery next = TaskCandidateQuery(keyword: keyword);
    if (next == candidateQuery) return;
    _candidateKeyword = keyword;
    _candidates.changeQuery(next.fingerprint);
    notifyListeners();
  }

  Future<void> loadCandidates() => _candidates.loadInitialIfNeeded();

  Future<void> loadMoreCandidates() => _candidates.loadMore();

  Future<void> retryCandidates() => _candidates.retry();

  void onCandidatesViewportChanged(
    double scrolledPixels,
    double viewportExtent,
  ) => _candidates.onViewportChanged(scrolledPixels, viewportExtent);

  Future<PageResult<TaskView>> _loadCandidates(int offset, int limit) async {
    final PageResult<TaskView> page = await _repository
        .listCompanyTaskCandidates(
          candidateQuery,
          offset: offset,
          limit: limit,
        );
    for (final TaskView task in page.items) {
      _known[task.id] = task;
    }
    return page;
  }

  // ── 配置读取与编辑 ───────────────────────────────────────────────────────

  /// 读取配置。已有未保存修改时保留本地草稿（读取结果不覆盖编辑）。
  Future<void> load() async {
    if (_disposed) return;
    if (_saved == null) _phase = AsyncPhase.loading;
    _errorObject = null;
    _errorMessage = null;
    notifyListeners();
    try {
      final CompanyTopTasksView view = await _repository.readCompanyTopTasks();
      if (_disposed) return;
      _saved = view;
      _phase = AsyncPhase.ready;
      if (isDirty) {
        _message = '本地有未保存的修改，已保留，未被读取结果覆盖。';
      } else {
        _draft = view.config;
        _selection = view.config.taskIds.toSet();
      }
      for (final TaskView task in view.tasks) {
        _known[task.id] = task;
      }
    } catch (error) {
      if (_disposed) return;
      _errorObject = error;
      _errorMessage = describeTaskError(error);
      _phase = _saved == null ? AsyncPhase.failed : AsyncPhase.ready;
      notifyListeners();
    }
  }

  Future<void> reload() => load();

  /// 勾选/取消一个候选任务。
  ///
  /// 超过十条时不接受该次勾选并给出文字：名单保持原有十条，不自动替换任何条目。
  bool toggleCandidate(String taskId) {
    if (readOnly) {
      _message = readOnlyReason;
      notifyListeners();
      return false;
    }
    if (_selection.contains(taskId)) {
      _selection = <String>{..._selection}..remove(taskId);
      _message = null;
      notifyListeners();
      return false;
    }
    if (_selection.length >= CompanyTopTaskConfig.maxEntries) {
      final TaskView? task = taskOf(taskId);
      _message =
          '公司十大任务最多十条，未加入：${task?.name ?? taskId}（${describeTopTaskConfigError(TopTaskConfigError.limitReached)}）';
      notifyListeners();
      return false;
    }
    _selection = <String>{..._selection, taskId};
    _message = null;
    notifyListeners();
    return true;
  }

  /// 确认勾选结果：原已入选条目保持相对顺序，新增条目按本次选择顺序追加。
  ///
  /// 确认只更新本地草稿；持久化仍由 [save] 完成，不伪装成已保存。
  bool applySelection() {
    if (readOnly) {
      _message = readOnlyReason;
      notifyListeners();
      return false;
    }
    final CompanyTopTaskConfig? next = draft.replaceSelection(_selection);
    if (next == null) {
      _message = describeTopTaskConfigError(TopTaskConfigError.limitReached);
      notifyListeners();
      return false;
    }
    _draft = next;
    _selection = next.taskIds.toSet();
    _message =
        '选择已更新到本地草稿（${next.length}/${CompanyTopTaskConfig.maxEntries}），保存后才生效。';
    notifyListeners();
    return true;
  }

  /// 放弃本次勾选：回到名单当前的标识集合（不动顺序与显示开关）。
  void resetSelection() {
    _selection = draft.taskIds.toSet();
    _message = null;
    notifyListeners();
  }

  /// 本次勾选与名单当前条目是否有差异。
  bool get selectionDiffers {
    final Set<String> current = draft.taskIds.toSet();
    if (_selection.length != current.length) return true;
    return !_selection.containsAll(current);
  }

  /// 用圆形叉号从名单移出：后续条目整体前移，不留空位、不自动补位。
  bool removeEntry(String taskId) {
    if (readOnly) {
      _message = readOnlyReason;
      notifyListeners();
      return false;
    }
    if (!draft.contains(taskId)) return false;
    _draft = draft.remove(taskId);
    _selection = <String>{..._selection}..remove(taskId);
    _message =
        '已从本地草稿移出（${draft.length}/${CompanyTopTaskConfig.maxEntries}），保存后才生效。';
    notifyListeners();
    return true;
  }

  /// 逐条显示开关。关闭不移出名单，仅首页不展示。
  bool toggleEntryVisibility(String taskId) {
    if (readOnly) {
      _message = readOnlyReason;
      notifyListeners();
      return false;
    }
    final CompanyTopTaskEntry? entry = draft.entryOf(taskId);
    if (entry == null) return false;
    _draft = draft.setVisible(taskId, !entry.visible);
    notifyListeners();
    return true;
  }

  /// 拖动把手重排（索引语义与 `ReorderableListView.onReorderItem` 一致）。
  bool moveEntry(int oldIndex, int newIndex) {
    if (readOnly) {
      _message = readOnlyReason;
      notifyListeners();
      return false;
    }
    final CompanyTopTaskConfig next = draft.move(oldIndex, newIndex);
    if (next == draft) return false;
    _draft = next;
    notifyListeners();
    return true;
  }

  /// 放弃本地修改，回到最近一次读取/保存的配置。
  void discardChanges() {
    final CompanyTopTasksView? saved = _saved;
    if (saved == null) return;
    _draft = saved.config;
    _selection = saved.config.taskIds.toSet();
    _message = null;
    notifyListeners();
  }

  /// 持久化。失败保留本地修改并明确提示未保存。
  Future<bool> save() async {
    if (_disposed || _isSaving) return false;
    if (readOnly) {
      _message = readOnlyReason;
      notifyListeners();
      return false;
    }
    if (!isDirty) {
      _message = '没有需要保存的修改。';
      notifyListeners();
      return false;
    }
    _isSaving = true;
    _message = null;
    notifyListeners();
    try {
      final CompanyTopTasksView saved = await _repository.saveCompanyTopTasks(
        draft,
      );
      if (_disposed) return false;
      _saved = saved;
      _draft = saved.config;
      _selection = saved.config.taskIds.toSet();
      _phase = AsyncPhase.ready;
      _errorMessage = null;
      _message =
          '已保存公司十大任务配置（${saved.config.length}/${CompanyTopTaskConfig.maxEntries} 条，主页展示 ${saved.displayedTasks.length} 条）。';
      for (final TaskView task in saved.tasks) {
        _known[task.id] = task;
      }
      return true;
    } catch (error) {
      if (_disposed) return false;
      _message = '保存失败，本地修改保留未保存：${describeTaskError(error)}';
      return false;
    } finally {
      if (!_disposed) {
        _isSaving = false;
        notifyListeners();
      }
    }
  }

  void _forward() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _candidates.removeListener(_forward);
    _candidates.dispose();
    super.dispose();
  }
}
