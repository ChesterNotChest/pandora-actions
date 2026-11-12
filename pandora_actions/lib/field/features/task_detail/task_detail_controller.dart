import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:pandora_actions/core/ui/task_status.dart';

import 'task_detail_models.dart';
import 'task_detail_repository.dart';

/// 详情页的读取阶段。
///
/// [failed] / [denied] / [notFound] 是三种**不同**的真实结果：失败可以重试、
/// 无权限明确说无权限、不存在明确说不存在。它们都不退化成「空任务」。
enum TaskDetailPhase { idle, loading, ready, failed, denied, notFound }

/// 任务详情页的可测控制器：加载、刷新、可见性、审核、重提与终止。
///
/// 关键约束（对应 `frontend--field-task-detail`、`backend--task`、
/// `frontend--design-language`）：
///
/// * 动作矩阵只来自 [TaskDetailView.availableActions]：待审核仅严格上级可审核、
///   已驳回仅创建者可重提、进行中仅创建者可终止、已完成不再编辑或重提，
///   创建者仅保留逻辑删除；
/// * 一般保存不改写状态；已驳回任务仅改关联人时保存关系，不重新提交；
///   内容、关联人与标签变化后的重判与重提后的状态都由服务端判定；
/// * 读取失败、无权限、不存在分别呈现，绝不返回空任务；
/// * 刷新保留未保存草稿，有旧内容时失败只提示、不丢内容；
/// * 超时按失败处理，作废响应不回写，页面不可见不留常驻加载态；
/// * 写动作超时如实报「结果未确认」，不假装成功。
class TaskDetailController extends ChangeNotifier {
  TaskDetailController({
    required this.taskId,
    TaskDetailRepository? repository,
    this.timeout = defaultTimeout,
  }) : _repository = repository ?? const UnavailableTaskDetailRepository();

  /// 读取超时（与共用请求层同样的量级）。
  static const Duration defaultTimeout = Duration(seconds: 10);

  /// 任务标识（`/task/:id` 的路径参数）。
  final String taskId;

  /// 单次读取/提交的超时；到点按失败处理，不留下常驻加载态。
  final Duration timeout;

  final TaskDetailRepository _repository;

  TaskDetailPhase _phase = TaskDetailPhase.idle;
  TaskDetailView? _view;
  TaskDetailFailure? _readFailure;
  TaskDetailFailure? _actionFailure;
  TaskDetailDraft? _draft;
  Map<TaskDraftField, String> _draftErrors = const <TaskDraftField, String>{};
  bool _isRefreshing = false;
  bool _isSubmitting = false;
  bool _visible = true;
  bool _disposed = false;

  /// 页面被路由/应用遮挡期间收到的刷新请求。
  ///
  /// 遮挡时不能偷发请求；但标签增删等变更已经发生，恢复可见后必须补一次
  /// 读取，让服务端返回的状态与首标签颜色真正落到页面。只保留一个标记，
  /// 多次遮挡期变更合并为一次刷新。
  bool _refreshPending = false;

  /// 上一次写入已返回 2xx、但读取真实基线失败；在下一次写之前必须先刷新，
  /// 否则会拿旧基线重复提交内容或重新提交。
  bool _needsBaselineRefresh = false;

  /// 代数：每次读取/刷新/可见性变化递增；旧代数的响应一律丢弃。
  int _generation = 0;
  Future<void>? _inFlight;

  // ------------------------------------------------------------------ 读取状态

  TaskDetailPhase get phase => _phase;

  TaskDetailView? get view => _view;

  /// 读取失败。已有内容时表示「旧内容 + 失败提示」，不把旧数据标为已更新。
  TaskDetailFailure? get readFailure => _readFailure;

  /// 写动作失败：不改变已有内容，也不改变任务状态。
  TaskDetailFailure? get actionFailure => _actionFailure;

  bool get isRefreshing => _isRefreshing;

  bool get isSubmitting => _isSubmitting;

  bool get isReady => _phase == TaskDetailPhase.ready && _view != null;

  // ------------------------------------------------------------------ 编辑草稿

  bool get isEditing => _draft != null;

  TaskDetailDraft? get draft => _draft;

  Map<TaskDraftField, String> get draftErrors =>
      Map<TaskDraftField, String>.unmodifiable(_draftErrors);

  /// 是否有尚未提交的本地修改（返回来源时按此提示，读取结果不得覆盖它）。
  bool get hasUnsavedDraft {
    final TaskDetailDraft? draft = _draft;
    if (draft == null) return false;
    final TaskDetailView? view = _view;
    if (view == null) return true;
    return draft != TaskDetailDraft.fromView(view);
  }

  /// 草稿是否只修改了关联人（相对当前已加载任务）。
  bool get hasOnlyAssigneeChanges {
    final TaskDetailDraft? draft = _draft;
    final TaskDetailView? view = _view;
    if (draft == null || view == null) return false;
    return draft.hasOnlyAssigneeChangesComparedTo(view);
  }

  /// 草稿是否修改了关键内容（名称、详情或起止时间）。
  bool get hasKeyContentChanges {
    final TaskDetailDraft? draft = _draft;
    final TaskDetailView? view = _view;
    if (draft == null || view == null) return false;
    return draft.hasKeyContentChangesComparedTo(view);
  }

  /// 本次提交是否会执行「重新提交」。
  ///
  /// 已驳回任务只有关键内容变化才重提；仅改关联人只保存关系，不算重提。
  bool get willResubmitOnSubmit =>
      _view?.status == TaskStatus.rejected && !hasOnlyAssigneeChanges;

  // ------------------------------------------------------------------ 动作矩阵

  Set<TaskDetailAction> get availableActions =>
      _view?.availableActions ?? const <TaskDetailAction>{};

  bool canPerform(TaskDetailAction action) => availableActions.contains(action);

  // ------------------------------------------------------------------ 读取

  /// 首取：已经就绪时复用已加载内容，不重复请求；在途请求合并为同一次。
  Future<void> ensureLoaded() {
    if (_disposed || !_visible) return Future<void>.value();
    final Future<void>? inFlight = _inFlight;
    if (inFlight != null) return inFlight;
    if (_phase == TaskDetailPhase.ready) return Future<void>.value();
    return _load(isRefresh: false);
  }

  /// 下拉刷新 / 数据区重试：与首取复用同一加载协调，不叠加并发请求。
  ///
  /// 被路由或应用遮挡时只登记一次待刷新，不发请求；恢复可见后由
  /// [setVisible] 消化，避免标签变更后的自动刷新被可见性保护静默吞掉。
  Future<void> refresh() {
    if (_disposed) return Future<void>.value();
    if (!_visible) {
      _refreshPending = true;
      return Future<void>.value();
    }
    final Future<void>? inFlight = _inFlight;
    if (inFlight != null) {
      // 当前读取可能早于本次变更完成；保留一次尾随刷新。
      if (_view != null) _refreshPending = true;
      return inFlight;
    }
    return _load(isRefresh: _view != null);
  }

  /// 失败重试（语义与 [refresh] 相同，名字表达调用来源）。
  Future<void> retry() => refresh();

  Future<void> _load({required bool isRefresh}) async {
    if (_disposed) return;
    if (_inFlight != null) return;

    if (taskId.trim().isEmpty) {
      _view = null;
      _phase = TaskDetailPhase.notFound;
      _readFailure = const TaskDetailFailure(
        TaskDetailFailureKind.notFound,
        message: '无法确定要查看的任务，请返回后重试。',
      );
      _safeNotify();
      return;
    }

    final int generation = ++_generation;
    if (isRefresh && _view != null) {
      _isRefreshing = true;
    } else {
      _phase = TaskDetailPhase.loading;
    }
    _readFailure = null;
    _safeNotify();

    final Completer<void> completer = Completer<void>();
    _inFlight = completer.future;

    try {
      final TaskDetailView loaded = await _repository
          .loadTask(taskId)
          .timeout(timeout);
      if (_disposed || generation != _generation) return; // 过期响应：不回写
      _view = loaded;
      _readFailure = null;
      _phase = TaskDetailPhase.ready;
      // 本地未保存草稿不因读取结果被覆盖（刷新保留未保存编辑）。
    } on TimeoutException {
      if (_disposed || generation != _generation) return;
      _applyReadFailure(TaskDetailFailure.timeout);
    } on TaskDetailFailure catch (failure) {
      if (_disposed || generation != _generation) return;
      _applyReadFailure(failure);
    } catch (_) {
      if (_disposed || generation != _generation) return;
      _applyReadFailure(
        TaskDetailFailure(TaskDetailFailureKind.unknown, message: '加载失败，请重试。'),
      );
    } finally {
      if (generation == _generation) {
        _isRefreshing = false;
        _inFlight = null;
        if (_refreshPending && _visible && !_disposed) {
          _refreshPending = false;
          // 当前读取可能早于变更完成；读出后再补一次最新视图。
          unawaited(_load(isRefresh: _view != null));
        }
      }
      if (!completer.isCompleted) completer.complete();
      _safeNotify();
    }
  }

  void _applyReadFailure(TaskDetailFailure failure) {
    _readFailure = failure;
    if (failure.isDenied) {
      if (_repository is NotificationBoundTaskRepository) _view = null;
      // 权限已失效：不再展示旧内容，如实呈现无权限。
      _phase = TaskDetailPhase.denied;
      return;
    }
    if (failure.isNotFound) {
      _view = null;
      _phase = TaskDetailPhase.notFound;
      return;
    }
    if (_view == null) {
      _phase = TaskDetailPhase.failed;
      return;
    }
    // 有旧内容：保留它，只提示失败（不把旧数据标为已更新）。
    _phase = TaskDetailPhase.ready;
  }

  // ------------------------------------------------------------------ 写动作

  /// 审核接受。返回是否成功；失败文字见 [actionFailure]。
  Future<bool> accept() => _perform(
    TaskDetailAction.accept,
    () => _repository.acceptTask(taskId),
    notAllowedMessage: '只有严格高于创建者职位的上级可以审核该任务。',
  );

  /// 审核驳回。
  Future<bool> reject() => _perform(
    TaskDetailAction.reject,
    () => _repository.rejectTask(taskId),
    notAllowedMessage: '只有严格高于创建者职位的上级可以审核该任务。',
  );

  /// 申请验收：进行中任务由创建者执行，上级审核后才完成。
  Future<bool> terminate() => _perform(
    TaskDetailAction.terminate,
    () => _repository.terminateTask(taskId),
    notAllowedMessage: '只有任务创建者可以申请验收进行中的任务。',
  );

  /// 逻辑删除：从任务读取中移除，记录仍在服务端保留。
  Future<bool> delete() async {
    if (_disposed) return false;
    if (!canPerform(TaskDetailAction.delete)) {
      _actionFailure = const TaskDetailFailure(
        TaskDetailFailureKind.forbidden,
        message: '只有任务创建者可以删除该任务。',
      );
      _safeNotify();
      return false;
    }
    if (_isSubmitting) return false;
    _isSubmitting = true;
    _actionFailure = null;
    _safeNotify();
    try {
      await _repository.deleteTask(taskId).timeout(timeout);
      if (_disposed) return false;
      _view = null;
      _draft = null;
      _phase = TaskDetailPhase.notFound;
      return true;
    } on TimeoutException {
      if (!_disposed) {
        _actionFailure = const TaskDetailFailure(
          TaskDetailFailureKind.timeout,
          message: '删除超时，结果尚未确认。请重新读取任务后再操作。',
        );
      }
      return false;
    } on TaskDetailFailure catch (failure) {
      if (!_disposed) _applyActionFailure(failure);
      return false;
    } catch (_) {
      if (!_disposed) {
        _actionFailure = const TaskDetailFailure(
          TaskDetailFailureKind.unknown,
          message: '删除失败，请重试。',
        );
      }
      return false;
    } finally {
      if (!_disposed) {
        _isSubmitting = false;
        _safeNotify();
      }
    }
  }

  /// 提交编辑。
  ///
  /// 已驳回任务只有在关键内容（名称、详情、起止时间）变化时才走「修改并
  /// 重新提交」；其余可编辑状态走一般保存。仅关联人变化只替换关联人，
  /// 不会把已驳回任务隐式重新提交；是否回到待审核由服务端按编辑判定。
  /// 本地校验不过或服务端拒绝时保留草稿与字段错误。
  Future<bool> submitEdit() async {
    if (_disposed) return false;
    final TaskDetailDraft? draft = _draft;
    if (draft == null) {
      _actionFailure = const TaskDetailFailure(
        TaskDetailFailureKind.stateConflict,
        message: '当前没有可提交的修改。',
      );
      _safeNotify();
      return false;
    }
    // 上一次写入已确认但基线刷新失败：先取回真实状态；取不到就不写入，
    // 避免用旧基线重复提交内容或重新提交。
    if (_needsBaselineRefresh) {
      final bool refreshed = await _refreshBaselineBeforeRetry();
      if (!refreshed) return false;
    }
    final TaskDetailView? view = _view;
    final bool assigneeOnly =
        view != null && draft.hasOnlyAssigneeChangesComparedTo(view);
    final bool canResubmit = canPerform(TaskDetailAction.editAndResubmit);
    final bool canGeneral = canPerform(TaskDetailAction.edit);
    // 已驳回任务的入口是重提，但仅改关联人按一般编辑保存。
    final bool general = canGeneral || (canResubmit && assigneeOnly);
    final bool resubmit = canResubmit && !assigneeOnly;
    if (!general && !resubmit) {
      _actionFailure = const TaskDetailFailure(
        TaskDetailFailureKind.stateConflict,
        message: '当前任务状态或身份不允许编辑。',
      );
      _safeNotify();
      return false;
    }
    final Map<TaskDraftField, String> errors = draft.validate();
    if (errors.isNotEmpty) {
      // 本地校验不通过：不发请求，也不产生任何「已提交」的假象。
      _draftErrors = errors;
      _safeNotify();
      return false;
    }
    final TaskDetailDraft submitted = draft;
    final TaskDetailAction action = resubmit
        ? TaskDetailAction.editAndResubmit
        : TaskDetailAction.edit;
    final bool ok = await _perform(
      action,
      () {
        if (assigneeOnly) {
          // 关系写入独立于任务内容：状态由服务端按编辑重新判定。
          return _repository.replaceAssignees(taskId, submitted.assignees);
        }
        return resubmit
            ? _repository.resubmitTask(taskId, submitted)
            : _repository.editTask(taskId, submitted);
      },
      notAllowedMessage: resubmit
          ? '只有已驳回任务的创建者可以修改并重新提交。'
          : '只有任务创建者可以编辑尚未完成的任务。',
      permitted: general || resubmit,
    );
    if (ok) {
      _draft = null;
      _draftErrors = const <TaskDraftField, String>{};
      _safeNotify();
    }
    return ok;
  }

  /// 兼容既有调用名：语义等同于 [submitEdit]。
  Future<bool> submitResubmission() => submitEdit();

  Future<bool> _perform(
    TaskDetailAction action,
    Future<TaskDetailView> Function() run, {
    required String notAllowedMessage,
    bool? permitted,
  }) async {
    if (_disposed) return false;
    if (!(permitted ?? canPerform(action))) {
      _actionFailure = TaskDetailFailure(
        TaskDetailFailureKind.stateConflict,
        message: notAllowedMessage,
      );
      _safeNotify();
      return false;
    }
    if (_isSubmitting) return false; // 同一动作不重复提交

    final int generation = _generation;
    _isSubmitting = true;
    _actionFailure = null;
    _safeNotify();

    try {
      final TaskDetailView updated = await run().timeout(timeout);
      if (_disposed || generation != _generation) return false; // 已作废：不显示成功
      _view = updated;
      _readFailure = null;
      _phase = TaskDetailPhase.ready;
      return true;
    } on TimeoutException {
      if (!_disposed && generation == _generation) {
        // 写请求超时：结果未知，既不能报成功也不能报失败。
        _actionFailure = const TaskDetailFailure(
          TaskDetailFailureKind.timeout,
          message: '提交超时，结果尚未确认。请下拉刷新确认任务状态后再操作。',
        );
      }
      return false;
    } on TaskDetailFailure catch (failure) {
      if (!_disposed && generation == _generation) {
        if (failure.partialSaved &&
            await _recoverAfterPartialSave(generation)) {
          // 真实状态已核实：所有目标改动都已在服务端，按成功收尾，
          // 不把一次成功的写入永久显示成失败。
          return true;
        }
        if ((failure.kind == TaskDetailFailureKind.stateConflict ||
                failure.isDenied) &&
            _repository is NotificationBoundTaskRepository) {
          try {
            final fresh = await _repository.loadTask(taskId);
            if (!_disposed && generation == _generation) {
              _view = fresh;
              _phase = TaskDetailPhase.ready;
            }
          } on TaskDetailFailure catch (readFailure) {
            if (!_disposed && generation == _generation) {
              _applyReadFailure(readFailure);
            }
          } catch (_) {
            if (failure.isDenied) _applyReadFailure(failure);
          }
        }
        if (!_disposed && generation == _generation) {
          _applyActionFailure(failure);
        }
      }
      return false;
    } catch (_) {
      if (!_disposed && generation == _generation) {
        _actionFailure = const TaskDetailFailure(
          TaskDetailFailureKind.unknown,
          message: '操作失败，请重试。',
        );
      }
      return false;
    } finally {
      if (!_disposed && generation == _generation) {
        _isSubmitting = false;
        _safeNotify();
      }
    }
  }

  /// 写请求已确认后取回真实基线。
  ///
  /// 读取成功时比较草稿与真实任务：
  /// - 无差异：目标状态已经全部落库，可按成功收尾；
  /// - 有差异（通常只剩关联人）：更新基线并保留草稿，下一次提交只走剩余
  ///   阶段，不会重复内容写入或重新提交。
  /// 读取失败时标记待刷新，并阻止下一次写，直到能重新读取。
  Future<bool> _recoverAfterPartialSave(int generation) async {
    final TaskDetailDraft? draft = _draft;
    if (draft == null) return false;
    try {
      final TaskDetailView refreshed = await _repository
          .loadTask(taskId)
          .timeout(timeout);
      if (_disposed || generation != _generation) return false;
      _view = refreshed;
      _readFailure = null;
      _phase = TaskDetailPhase.ready;
      _needsBaselineRefresh = false;
      if (!draft.hasAnyChangesComparedTo(refreshed)) {
        _draft = null;
        _draftErrors = const <TaskDraftField, String>{};
        _actionFailure = null;
        return true;
      }
      return false;
    } on Object {
      if (!_disposed && generation == _generation) {
        _needsBaselineRefresh = true;
      }
      return false;
    }
  }

  /// 下一次写之前先取回真实基线；失败就不允许再次写入。
  Future<bool> _refreshBaselineBeforeRetry() async {
    try {
      final TaskDetailView refreshed = await _repository
          .loadTask(taskId)
          .timeout(timeout);
      if (_disposed) return false;
      _view = refreshed;
      _readFailure = null;
      _phase = TaskDetailPhase.ready;
      _needsBaselineRefresh = false;
      return true;
    } on Object {
      if (!_disposed) {
        _needsBaselineRefresh = true;
        _actionFailure = const TaskDetailFailure(
          TaskDetailFailureKind.stateConflict,
          message: '此前的修改已保存，但任务状态刷新失败；请下拉刷新后再试，避免重复提交。',
        );
        _safeNotify();
      }
      return false;
    }
  }

  void _applyActionFailure(TaskDetailFailure failure) {
    _actionFailure = failure;
    if (failure.fieldErrors.isNotEmpty) {
      _draftErrors = failure.fieldErrors;
    }
    if (failure.isNotFound) {
      _view = null;
      _phase = TaskDetailPhase.notFound;
      return;
    }
    if (failure.isDenied) {
      // 动作被拒：保留可读内容，只提示无权限（不把内容说成不存在）。
      return;
    }
    // 状态冲突等：不改写本地状态，提示刷新后重试。
  }

  // ------------------------------------------------------------------ 编辑草稿

  /// 进入编辑。仅创建者、且任务尚未完成时生效；已驳回走重提入口，其他走
  /// 一般编辑。提交时再按草稿是否改了关键内容决定重提或只保存关联人。
  void beginEdit() {
    if (_disposed) return;
    final TaskDetailView? view = _view;
    if (view == null) return;
    if (!view.availableActions.contains(TaskDetailAction.editAndResubmit) &&
        !view.availableActions.contains(TaskDetailAction.edit)) {
      return;
    }
    _draft = TaskDetailDraft.fromView(view);
    _draftErrors = const <TaskDraftField, String>{};
    _actionFailure = null;
    _safeNotify();
  }

  /// 按目标起始日预填日期变更，保留原时间与跨度；仍须由用户提交。
  bool beginMoveToDay(DateTime targetDay) {
    beginEdit();
    final draft = _draft;
    if (draft == null) return false;
    final start = draft.startAt;
    final oldDay = DateTime.utc(start.year, start.month, start.day);
    final newDay = DateTime.utc(targetDay.year, targetDay.month, targetDay.day);
    final days = newDay.difference(oldDay).inDays;
    if (days == 0) return true;
    final delta = Duration(days: days);
    updateDraft(startAt: start.add(delta), deadline: draft.deadline.add(delta));
    return true;
  }

  void updateDraft({
    String? name,
    String? detail,
    DateTime? startAt,
    DateTime? deadline,
    List<TaskPerson>? assignees,
  }) {
    final TaskDetailDraft? draft = _draft;
    if (_disposed || draft == null) return;
    _draft = draft.copyWith(
      name: name,
      detail: detail,
      startAt: startAt,
      deadline: deadline,
      assignees: assignees,
    );
    // 修改过的字段清除其旧错误文字：错误在下一次提交时重新校验。
    final Map<TaskDraftField, String> errors = Map<TaskDraftField, String>.of(
      _draftErrors,
    );
    if (name != null) errors.remove(TaskDraftField.name);
    if (detail != null) errors.remove(TaskDraftField.detail);
    if (startAt != null) errors.remove(TaskDraftField.startAt);
    if (deadline != null) errors.remove(TaskDraftField.deadline);
    if (assignees != null) errors.remove(TaskDraftField.assignees);
    _draftErrors = errors;
    _safeNotify();
  }

  void addAssignee(TaskPerson person) {
    final TaskDetailDraft? draft = _draft;
    if (_disposed || draft == null) return;
    if (draft.assignees.any((TaskPerson item) => item.id == person.id)) return;
    updateDraft(
      assignees: List<TaskPerson>.unmodifiable(<TaskPerson>[
        ...draft.assignees,
        person,
      ]),
    );
  }

  void removeAssignee(String personId) {
    final TaskDetailDraft? draft = _draft;
    if (_disposed || draft == null) return;
    if (!draft.assignees.any((TaskPerson item) => item.id == personId)) return;
    updateDraft(
      assignees: List<TaskPerson>.unmodifiable(
        draft.assignees
            .where((TaskPerson item) => item.id != personId)
            .toList(growable: false),
      ),
    );
  }

  /// 放弃草稿，回到只读呈现（来源页的未保存选择不受影响）。
  void cancelEdit() {
    if (_disposed || _draft == null) return;
    _draft = null;
    _draftErrors = const <TaskDraftField, String>{};
    _safeNotify();
  }

  void clearActionFailure() {
    if (_disposed || _actionFailure == null) return;
    _actionFailure = null;
    _safeNotify();
  }

  // ------------------------------------------------------------------ 生命周期

  /// 页面可见性：不可见时作废在途响应、结束加载态、不再发请求。
  ///
  /// 遮挡期间收到的刷新请求会保留为一次待刷新；恢复可见时先从服务端取回
  /// 最新视图，再交给页面的 `ensureLoaded` 复用这次读取。
  void setVisible(bool visible) {
    if (_disposed || _visible == visible) return;
    _visible = visible;
    if (!visible && _view != null && _inFlight != null) {
      // 在途读取的结果会被作废；它的发起原因如果是页面内变更，必须补读。
      _refreshPending = true;
    }
    _generation++; // 作废上一轮：迟到的响应不回写
    _inFlight = null;
    _isRefreshing = false;
    _isSubmitting = false;
    if (!visible && _view == null && _phase == TaskDetailPhase.loading) {
      _phase = TaskDetailPhase.idle; // 不留常驻加载态
    }
    final bool consumePendingRefresh = visible && _refreshPending;
    if (consumePendingRefresh) _refreshPending = false;
    _safeNotify();
    if (consumePendingRefresh) {
      unawaited(_load(isRefresh: _view != null));
    }
  }

  bool get isVisible => _visible;

  /// 页面离开/销毁：作废在途请求，不把迟到结果写回。
  void cancelInFlight() {
    if (_disposed) return;
    _generation++;
    _inFlight = null;
    _isRefreshing = false;
    _isSubmitting = false;
    _refreshPending = false;
    if (_view == null && _phase == TaskDetailPhase.loading) {
      _phase = TaskDetailPhase.idle;
    }
    _safeNotify();
  }

  void _safeNotify() {
    if (_disposed) return;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    _inFlight = null;
    _refreshPending = false;
    super.dispose();
  }
}
