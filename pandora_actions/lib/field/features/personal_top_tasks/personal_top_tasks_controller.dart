import 'package:flutter/foundation.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/personal_top_tasks/personal_top_tasks_models.dart';
import 'package:pandora_actions/field/features/personal_top_tasks/personal_top_tasks_repository.dart';
import 'package:pandora_actions/field/features/personal_top_tasks/personal_top_tasks_selection_rules.dart';

/// 名单读取的对外阶段（页面映射到 `AsyncRegion` 的 [AsyncPhase]）。
enum PersonalTopTasksPhase {
  /// 首次读取进行中（尚无内容）。
  loading,

  /// 有内容可展示（含空名单）。
  ready,

  /// 读取失败且当前没有可展示的内容。
  failed,

  /// 没有访问权限。
  denied,
}

/// 个人十大任务面的状态机。
///
/// 它同时管三件容易互相踩踏的事，因此集中在一处、逐条可测：
///
/// 1. **服务端基线**（[saved]）与**本地草稿**（[draft]）分离：确认选择、拖动与移出
///    只改草稿；只有 [save] 才写服务端。刷新不得用读取结果覆盖未保存草稿。
/// 2. **读取协调**：走公共 `LoadCoordinator`，同一数据源不叠加并发请求，迟到的旧世代
///    响应不回写，读取超时按失败处理，页面不可见时作废在途请求。
/// 3. **写动作如实呈现**：保存失败保留本地顺序并给出明确文字，绝不宣称已保存。
class PersonalTopTasksController extends ChangeNotifier {
  /// 公开构造：命名参数注入端口与可选的共用加载协调。
  ///
  /// 内部委托给私有**定位**构造，字段全部用 initializing formals 赋值 ——
  /// 私有字段不能作为命名参数（`this._x` 只允许定位参数），
  /// 因此不写「命名参数 + 字段赋值」（会触发 `prefer_initializing_formals`）。
  factory PersonalTopTasksController({
    required PersonalTopTasksRepository repository,
    LoadCoordinator? coordinator,
  }) {
    return PersonalTopTasksController._(
      repository,
      coordinator ?? LoadCoordinator(),
    );
  }

  PersonalTopTasksController._(this._repository, this._coordinator);

  static const String _savedKey = 'field.personal-top-tasks.saved';

  final PersonalTopTasksRepository _repository;
  final LoadCoordinator _coordinator;

  List<PersonalTopTaskSummary> _saved = const <PersonalTopTaskSummary>[];
  List<PersonalTopTaskSummary> _draft = const <PersonalTopTaskSummary>[];
  PersonalTopTasksPhase _phase = PersonalTopTasksPhase.loading;
  String? _loadErrorMessage;
  String? _refreshErrorMessage;
  String? _actionErrorMessage;
  String _announcement = '';
  bool _isRefreshing = false;
  bool _isSaving = false;
  bool _isEditing = false;
  bool _isDragArmed = false;
  bool _isPickerOpen = false;
  bool _isVisible = true;
  bool _hasAttemptedOnce = false;
  bool _isDisposed = false;
  int _epoch = 0;

  /// 服务端已保存的名单与顺序（读取结果，写动作成功后同步更新）。
  List<PersonalTopTaskSummary> get saved => _saved;

  /// 当前编辑中的名单与顺序（本地草稿；未保存修改不会被刷新覆盖）。
  List<PersonalTopTaskSummary> get draft => _draft;

  int get draftCount => _draft.length;

  /// 是否存在未保存修改。按任务序列比较：拖回原位即回到「未修改」。
  bool get isDirty => !PersonalTopTasksSelectionRules.sameOrder(_draft, _saved);

  bool get isEditing => _isEditing;

  /// 编辑区是否已完成布局、可以接受拖动。
  ///
  /// 规格要求「进入编辑模式先完成区域切换，之后才接受拖动」，故进入编辑后先为
  /// `false`，由编辑列表首帧后的 [markEditLayoutSettled] 置为 `true`。
  bool get isDragArmed => _isDragArmed;

  bool get isPickerOpen => _isPickerOpen;

  bool get isRefreshing => _isRefreshing;

  bool get isSaving => _isSaving;

  bool get isVisible => _isVisible;

  /// 是否已经尝试过读取（成功或失败都算）：避免切回页面时反复自动重发。
  bool get hasAttemptedOnce => _hasAttemptedOnce;

  bool get hasContent => _draft.isNotEmpty || _saved.isNotEmpty;

  bool get isEmpty => _draft.isEmpty;

  bool get canSave => isDirty && !_isSaving;

  PersonalTopTasksPhase get phase => _phase;

  /// 数据区整屏失败 / 无权限时的文字（失败必须同时有文字，不只变色）。
  String? get loadErrorMessage => _loadErrorMessage;

  /// 已有内容时刷新失败的文字：内容保留，失败以可重试的横幅呈现。
  String? get refreshErrorMessage => _refreshErrorMessage;

  /// 保存 / 确认选择等写动作失败的明确文字；此时本地顺序保持不变。
  String? get actionErrorMessage => _actionErrorMessage;

  /// 无障碍实时区文字（拖动、移出、确认、保存结果都经它播报）。
  String get announcement => _announcement;

  bool get isDenied => _phase == PersonalTopTasksPhase.denied;

  /// 首次进入可见范围时读取一次；成功后不重复自动请求（切回复用）。
  Future<void> loadInitialIfNeeded() async {
    if (_hasAttemptedOnce || !_isVisible || _isDisposed) {
      return;
    }
    await _read(refresh: false);
  }

  /// 下拉刷新 / 数据区重试：重读当前上下文，保留未保存草稿。
  Future<void> refresh() => _read(refresh: true);

  /// 失败后的显式重试：尚无内容时回到整屏加载，已有内容时按刷新处理。
  Future<void> retryLoad() => _read(refresh: hasContent);

  Future<void> _read({required bool refresh}) async {
    if (!_isVisible || _isDisposed) {
      return;
    }
    final int epoch = _epoch;
    if (hasContent) {
      _isRefreshing = true;
    } else {
      _phase = PersonalTopTasksPhase.loading;
    }
    _loadErrorMessage = null;
    _refreshErrorMessage = null;
    _notify();

    final LoadResult<Object?> result;
    try {
      final LoadRequest request = LoadRequest(
        key: _savedKey,
        load: () => _repository.readMyTopTasks(),
        // 未保存的本地编辑：读取结果不得覆盖它。
        localDraft: _draft.isEmpty ? null : _draft,
      );
      result = refresh
          ? await _coordinator.refresh(request)
          : await _coordinator.read(request);
    } catch (error) {
      if (_isDisposed || epoch != _epoch || !_isVisible) {
        return;
      }
      _isRefreshing = false;
      _hasAttemptedOnce = true;
      _applyFailure(error);
      _notify();
      return;
    }

    // 迟到 / 被作废 / 已不可见的响应：不写回页面，也不留常驻加载态。
    if (_isDisposed || epoch != _epoch || !_isVisible) {
      return;
    }
    _isRefreshing = false;
    _hasAttemptedOnce = true;

    switch (result.phase) {
      case LoadPhase.ready:
        _applySnapshot(result.data);
        _phase = PersonalTopTasksPhase.ready;
        _loadErrorMessage = null;
        _refreshErrorMessage = null;
      case LoadPhase.failed:
        _applyFailure(result.error);
      default:
        // idle / loading / refreshing / stale：由协调器推进，或被作废的世代，不改写状态。
        break;
    }
    _notify();
  }

  void _applySnapshot(Object? data) {
    final PersonalTopTasksSnapshot snapshot = data is PersonalTopTasksSnapshot
        ? data
        : PersonalTopTasksSnapshot.empty;
    final bool draftIsDirty = isDirty;
    _saved = List<PersonalTopTaskSummary>.unmodifiable(snapshot.entries);
    _draft = PersonalTopTasksSelectionRules.reconcile(
      draft: _draft,
      fresh: _saved,
      draftIsDirty: draftIsDirty,
    );
  }

  void _applyFailure(Object? error) {
    final String message = _failureText(error);
    final bool denied = error is PersonalTopTasksFailure && error.isDenied;
    if (hasContent && !denied) {
      // 已有内容与本地编辑保留：失败以横幅呈现，不把旧数据标成已更新。
      _phase = PersonalTopTasksPhase.ready;
      _refreshErrorMessage = message;
      return;
    }
    _phase = denied
        ? PersonalTopTasksPhase.denied
        : PersonalTopTasksPhase.failed;
    _loadErrorMessage = message;
  }

  String _failureText(Object? error) {
    if (error is PersonalTopTasksFailure) {
      return error.message;
    }
    if (error is LoadTimeout) {
      final int seconds = error.timeout.inSeconds;
      final String limit = seconds >= 1
          ? '$seconds 秒'
          : '${error.timeout.inMilliseconds} 毫秒';
      return '读取超时（$limit）：请下拉刷新或点击重试。';
    }
    return '读取失败：$error';
  }

  /// 进入编辑模式：主区先切换为已选名单编辑区，再接受拖动。
  void enterEdit() {
    if (_isEditing) {
      return;
    }
    _isEditing = true;
    _isDragArmed = false;
    _actionErrorMessage = null;
    _announcement =
        '已进入编辑模式：主区为已选名单，'
        '按住每行左侧三横线把手可调整顺序，右侧圆形叉号只取消本人展示。';
    _notify();
  }

  /// 编辑区的首帧布局已完成：从此接受拖动。
  void markEditLayoutSettled() {
    if (!_isEditing || _isDragArmed) {
      return;
    }
    _isDragArmed = true;
    _notify();
  }

  /// 退出编辑模式。
  ///
  /// 按 `frontend--design-language` 的本地编辑保留合同：未保存的顺序**保留**在草稿里，
  /// 并继续以「未保存」如实提示，不当作已保存、也不被读取结果覆盖。
  void exitEdit() {
    if (!_isEditing && !_isPickerOpen) {
      return;
    }
    _isEditing = false;
    _isDragArmed = false;
    _isPickerOpen = false;
    _announcement = isDirty ? '已退出编辑：仍有未保存的顺序，保存后才会生效。' : '已退出编辑。';
    _notify();
  }

  void openPicker() {
    if (_isPickerOpen) {
      return;
    }
    _isPickerOpen = true;
    _actionErrorMessage = null;
    _notify();
  }

  void closePicker() {
    if (!_isPickerOpen) {
      return;
    }
    _isPickerOpen = false;
    _notify();
  }

  /// 落点取序：`ReorderableListView.onReorderItem` 语义 —— [newIndex] 已按
  /// 「先移除原位置再插入」调整，这里不再做 `-1`。
  bool applyReorder(int oldIndex, int newIndex) =>
      _move(from: oldIndex, to: newIndex);

  /// 键盘与辅助技术的等价重排：把第 [index] 项上移/下移 [delta] 位。
  bool moveBy(int index, int delta) => _move(from: index, to: index + delta);

  bool _move({required int from, required int to}) {
    if (from < 0 || from >= _draft.length) {
      return false;
    }
    int target = to;
    if (target < 0) {
      target = 0;
    }
    if (target > _draft.length - 1) {
      target = _draft.length - 1;
    }
    if (target == from) {
      return false;
    }
    final List<PersonalTopTaskSummary> items = List<PersonalTopTaskSummary>.of(
      _draft,
    );
    final PersonalTopTaskSummary moved = items.removeAt(from);
    items.insert(target, moved);
    _draft = List<PersonalTopTaskSummary>.unmodifiable(items);
    _announcement =
        '「${moved.title}」已移动到第 ${target + 1} 项，'
        '共 ${items.length} 项；保存后生效。';
    _notify();
    return true;
  }

  /// 圆形叉号：只把该条从本人名单移出（改草稿）。
  ///
  /// 不删除任务，也不删除任务与本人的业务关联；任务与本人的关联是否保留由服务端
  /// 事实决定，取消展示不是取消关联。
  bool removeAt(int index) {
    if (index < 0 || index >= _draft.length) {
      return false;
    }
    final PersonalTopTaskSummary removed = _draft[index];
    final List<PersonalTopTaskSummary> items = List<PersonalTopTaskSummary>.of(
      _draft,
    )..removeAt(index);
    _draft = List<PersonalTopTaskSummary>.unmodifiable(items);
    _actionErrorMessage = null;
    _announcement =
        '「${removed.title}」已从个人十大任务移出'
        '（只取消本人展示，任务与关联保留）；保存后生效。';
    _notify();
    return true;
  }

  /// 选择列表确认：只更新草稿，不写服务端、不宣称已保存。
  bool applySelection(List<PersonalTopTaskSummary> selected) {
    final String? invalid = PersonalTopTasksSelectionRules.validate(<String>[
      for (final PersonalTopTaskSummary item in selected) item.taskId,
    ]);
    if (invalid != null) {
      _actionErrorMessage = invalid;
      _announcement = '选择未生效：$invalid';
      _notify();
      return false;
    }
    _draft = List<PersonalTopTaskSummary>.unmodifiable(selected);
    _actionErrorMessage = null;
    _announcement = '名单草稿已更新为 ${selected.length} 项，尚未保存。';
    _notify();
    return true;
  }

  /// 原子保存：成功才更新基线，失败保留本地顺序并给出明确文字。
  Future<bool> save() async {
    if (_isSaving) {
      // 同一次提交动作不重复发送。
      return false;
    }
    final List<String> orderedIds = <String>[
      for (final PersonalTopTaskSummary item in _draft) item.taskId,
    ];
    final String? invalid = PersonalTopTasksSelectionRules.validate(orderedIds);
    if (invalid != null) {
      _actionErrorMessage = invalid;
      _announcement = '保存未执行：$invalid';
      _notify();
      return false;
    }

    _isSaving = true;
    _actionErrorMessage = null;
    _notify();
    try {
      final List<String> ids = List<String>.unmodifiable(orderedIds);
      final PersonalTopTasksSnapshot persisted = await _repository
          .saveMyTopTasks(ids);
      if (_isDisposed) {
        return false;
      }
      _saved = List<PersonalTopTaskSummary>.unmodifiable(persisted.entries);
      // 展示服务端真实持久化结果，而不是本地假定。
      _draft = _saved;
      _actionErrorMessage = null;
      _announcement = '名单已保存：共 ${_saved.length} 项。';
      return true;
    } on PersonalTopTasksFailure catch (failure) {
      if (_isDisposed) {
        return false;
      }
      _actionErrorMessage = failure.message;
      _announcement = '保存失败：本地顺序仍未保存。';
      return false;
    } catch (error) {
      if (_isDisposed) {
        return false;
      }
      _actionErrorMessage = '保存失败：$error';
      _announcement = '保存失败：本地顺序仍未保存。';
      return false;
    } finally {
      if (!_isDisposed) {
        _isSaving = false;
        _notify();
      }
    }
  }

  /// 页面可见性（由外壳的 `FieldPageVisibilityScope` 驱动）。
  ///
  /// 不可见时：作废在途读取的世代、取消协调器里本轮请求、结束刷新反馈，
  /// 使「离开页面」不留下常驻加载态，迟到响应也不回写。
  void setVisible(bool visible) {
    if (_isVisible == visible) {
      return;
    }
    _isVisible = visible;
    if (!visible) {
      _epoch++;
      _coordinator.cancel(_savedKey);
      _isRefreshing = false;
    }
    _notify();
  }

  /// 供控件层写无障碍实时区文字（拖动把手聚焦、键盘重排等）。
  void announce(String message) {
    final String trimmed = message.trim();
    if (trimmed.isEmpty || trimmed == _announcement) {
      return;
    }
    _announcement = trimmed;
    _notify();
  }

  void _notify() {
    if (_isDisposed) {
      return;
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    // 只作废本轮读取，**不** dispose 协调器：在途读取的收尾会通知协调器，
    // dispose 之后触发框架断言；本轮结果已由 [_isDisposed] 丢弃。
    _coordinator.cancel(_savedKey);
    super.dispose();
  }
}
