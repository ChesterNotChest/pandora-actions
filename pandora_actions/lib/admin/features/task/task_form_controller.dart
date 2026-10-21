import 'package:flutter/foundation.dart';
import 'package:pandora_actions/core/time/business_time.dart';

import 'task_failures.dart';
import 'task_models.dart';
import 'task_repository.dart';
import 'task_rules.dart';

/// 任务表单控制器（新建 / 一般编辑 / 重新提交共用）。
///
/// - 表单模型 [TaskDraft] 没有状态字段：页面从不提交状态，一般编辑无法绕过审核；
/// - 关联人变化是有效编辑但不是关键内容：不触发重审，也不会被当作「没有修改」；
/// - 提交前做字段校验并给出文字与字段定位，校验不通过时**不触达** repository；
/// - 同一动作不重复提交（提交中忽略新的触发）；
/// - 一般编辑返回的状态若与提交前不同，按冲突如实报错（不以编辑权限绕过审核）；
/// - 未保存草稿独立于列表刷新存在，读取结果不覆盖它。
class AdminTaskFormController extends ChangeNotifier {
  AdminTaskFormController({
    required this._repository,
    required this._actor,
    TaskView? task,
    DateTime? now,
    BusinessTime? businessTime,
  }) : _task = task,
       _draft = task == null
           ? TaskDraft.createDefault(
               (businessTime ?? BusinessTime.fromEnvironment()).dateOfInstant(
                 now ?? DateTime.now(),
               ),
             )
           : TaskDraft.fromTask(task) {
    _initialFingerprint = _draft.fingerprint;
  }

  final AdminTaskRepository _repository;
  final TaskActor? _actor;

  /// 当前任务基线。第一阶段写入成功后会被刷新到服务端已保存的状态，使保留
  /// 下来的关联人草稿只重试关联人，而不会再次提交内容。
  TaskView? _task;

  TaskDraft _draft;
  late final String _initialFingerprint;

  List<TaskAssignee> _members = const <TaskAssignee>[];
  bool _membersLoading = false;
  String? _membersError;
  String _memberKeyword = '';

  Map<TaskFormField, String> _errors = const <TaskFormField, String>{};
  Map<String, String> _failureFieldErrors = const <String, String>{};
  bool _isSubmitting = false;
  bool _disposed = false;
  bool _needsBaselineRefresh = false;
  String? _failureMessage;
  TaskMutationResult? _result;

  bool get isCreate => _task == null;

  TaskView? get task => _task;

  TaskDraft get draft => _draft;

  /// 是否有未保存修改（表单开关或页面切换都不丢）。
  bool get isDirty => _draft.fingerprint != _initialFingerprint;

  bool get isSubmitting => _isSubmitting;

  Map<TaskFormField, String> get errors => _errors;

  String? get errorOfName => _errors[TaskFormField.name];

  String? get errorOfEndAt => _errors[TaskFormField.endAt];

  String? get errorOfRelatedUsers => _errors[TaskFormField.relatedUsers];

  String? get failureMessage => _failureMessage;

  Map<String, String> get failureFieldErrors => _failureFieldErrors;

  TaskMutationResult? get result => _result;

  bool get succeeded => _result != null;

  /// 本次保存会走的动作（新建、一般编辑、变更重审、驳回重提）。
  TaskEditAssessment get assessment {
    final TaskView? task = _task;
    return task == null
        ? assessTaskCreate(actor: _actor)
        : assessTaskEdit(task: task, draft: _draft, actor: _actor);
  }

  TaskEditPlan? get plan => assessment.plan;

  /// 不能保存时的明确原因（禁用按钮同时给出文字，不只变灰）。
  String? get blockedReason => assessment.blockedReason;

  String get actionLabel =>
      assessment.plan?.actionLabel ?? (isCreate ? '创建任务' : '保存修改');

  /// 关键内容变更会重新判定审核：这类保存需要用户先确认。
  bool get requiresConfirmation =>
      assessment.plan?.requiresConfirmation ?? false;

  List<TaskAssignee> get members => List<TaskAssignee>.unmodifiable(_members);

  bool get membersLoading => _membersLoading;

  String? get membersError => _membersError;

  String get memberKeyword => _memberKeyword;

  /// 可选关联人（按姓名过滤；未加载成功时为空，但不清空已选）。
  List<TaskAssignee> get visibleMembers {
    final String keyword = _memberKeyword.trim();
    if (keyword.isEmpty) return members;
    return _members
        .where(
          (TaskAssignee u) =>
              u.name.contains(keyword) || u.userId.contains(keyword),
        )
        .toList(growable: false);
  }

  bool isRelated(String userId) => _draft.relatedUserIds.contains(userId);

  List<TaskAssignee> get relatedPeople => _draft.relatedUserIds
      .map((String id) => _personOf(id))
      .whereType<TaskAssignee>()
      .toList(growable: false);

  TaskAssignee? _personOf(String userId) {
    for (final TaskAssignee person in _members) {
      if (person.userId == userId) return person;
    }
    final TaskView? original = _task;
    if (original != null) {
      for (final TaskAssignee person in original.relatedUsers) {
        if (person.userId == userId) return person;
      }
    }
    return null;
  }

  /// 校验范围：可选成员 + 任务原有相关人（原有关系不会因候选列表变化被判非法）。
  List<TaskAssignee> get validationScope {
    final List<TaskAssignee> scope = <TaskAssignee>[..._members];
    final TaskView? original = _task;
    if (original != null) {
      for (final TaskAssignee person in original.relatedUsers) {
        if (!scope.any((TaskAssignee u) => u.userId == person.userId)) {
          scope.add(person);
        }
      }
    }
    return scope;
  }

  void setName(String value) {
    _draft = _draft.copyWith(name: value);
    _clearError(TaskFormField.name);
  }

  void setDetail(String value) {
    _draft = _draft.copyWith(detail: value);
    _clearError(TaskFormField.detail);
  }

  void setStartAt(DateTime value) {
    _draft = _draft.copyWith(startAt: value);
    _clearError(TaskFormField.startAt);
    _clearError(TaskFormField.endAt);
  }

  void setEndAt(DateTime value) {
    _draft = _draft.copyWith(endAt: value);
    _clearError(TaskFormField.endAt);
  }

  /// 切换关联人（多对多、互不重复）。
  void toggleRelatedUser(String userId) {
    final List<String> next = _draft.relatedUserIds.toList();
    if (next.contains(userId)) {
      next.remove(userId);
    } else {
      next.add(userId);
    }
    _draft = _draft.copyWith(relatedUserIds: next);
    _clearError(TaskFormField.relatedUsers);
  }

  void setRelatedUsers(Iterable<String> userIds) {
    final List<String> next = <String>[];
    for (final String id in userIds) {
      if (!next.contains(id)) next.add(id);
    }
    _draft = _draft.copyWith(relatedUserIds: next);
    _clearError(TaskFormField.relatedUsers);
  }

  void setMemberKeyword(String value) {
    if (_memberKeyword == value) return;
    _memberKeyword = value;
    notifyListeners();
  }

  /// 读取可关联成员。失败只影响关联人选择，不清空已选、不影响其它字段。
  Future<void> loadMembers() async {
    if (_disposed || _membersLoading) return;
    _membersLoading = true;
    _membersError = null;
    notifyListeners();
    try {
      final List<TaskAssignee> members = await _repository
          .listAssignableMembers();
      if (_disposed) return;
      _members = List<TaskAssignee>.unmodifiable(members);
    } catch (error) {
      if (_disposed) return;
      _membersError = describeTaskError(error);
    } finally {
      if (!_disposed) {
        _membersLoading = false;
        notifyListeners();
      }
    }
  }

  void _clearError(TaskFormField field) {
    if (!_errors.containsKey(field)) {
      notifyListeners();
      return;
    }
    final Map<TaskFormField, String> next = Map<TaskFormField, String>.of(
      _errors,
    )..remove(field);
    _errors = next;
    notifyListeners();
  }

  /// 提交（新建 / 保存修改 / 提交变更重审 / 修改并重新提交）。
  ///
  /// 返回 `true` 表示服务端接受了本次写入（状态以返回的任务为准）。
  Future<bool> submit() async {
    if (_disposed || _isSubmitting) return false; // 同一动作不重复提交

    // 上一次写请求已确认但刷新失败：先取回真实基线，取不到就不再次写入，
    // 避免重复提交内容或重新提交。
    if (_needsBaselineRefresh) {
      final bool refreshed = await _refreshSavedBaseline();
      if (!refreshed) {
        _failureMessage = '此前的内容已保存，但任务状态刷新失败；请重新读取任务后再试，避免重复提交内容。';
        _failureFieldErrors = const <String, String>{};
        notifyListeners();
        return false;
      }
    }

    // 先做字段校验：即使评估阶段会因校验失败而阻止提交，也要把具体字段
    // 错误交给表单，而不是只显示一条汇总原因。
    final TaskDraftValidation validation = _draft.validate(
      knownMembers: validationScope,
    );
    if (!validation.isValid) {
      _errors = validation.errors;
      _failureMessage = '请先修正以下内容：${validation.errors.values.join(' ')}';
      _failureFieldErrors = const <String, String>{};
      notifyListeners();
      return false;
    }

    final TaskEditAssessment assessment = this.assessment;
    if (!assessment.isAllowed) {
      _failureMessage = assessment.blockedReason;
      _errors = const <TaskFormField, String>{};
      _failureFieldErrors = const <String, String>{};
      notifyListeners();
      return false;
    }

    _isSubmitting = true;
    _failureMessage = null;
    _errors = const <TaskFormField, String>{};
    _failureFieldErrors = const <String, String>{};
    notifyListeners();

    try {
      final TaskMutationResult result;
      final TaskView? original = _task;
      final bool assigneeOnly =
          original != null && _draft.hasOnlyAssigneeChangesComparedTo(original);
      if (original == null) {
        result = await _repository.createTask(_draft);
      } else if (assessment.plan!.intent == TaskEditIntent.generalEdit &&
          assigneeOnly) {
        // 仅关联人变化：只走关联人端点，内容 PUT/重提一次都不发。
        result = await _repository.replaceAssignees(
          original.id,
          _draft.relatedUserIds,
        );
      } else if (assessment.plan!.intent == TaskEditIntent.generalEdit ||
          assessment.plan!.intent == TaskEditIntent.reviseAfterPassed) {
        // 已通过任务的关键内容变更由内容编辑端点承载：服务端在同一事务内
        // 重新执行提交判定；/resubmit 只接受已驳回任务，不能拿来替代。
        result = await _repository.updateTask(original.id, _draft);
      } else {
        result = await _repository.resubmitTask(original.id, _draft);
      }
      if (!_disposed &&
          original != null &&
          assessment.plan!.mayChangeStatus == false &&
          result.task.status != original.status) {
        // 一般编辑不得改写状态：若返回了状态变化，如实报冲突。
        _failureMessage =
            '本次修改未被接受：任务状态已在别处变化'
            '（${original.status.label} → ${result.task.status.label}），请重新读取后再编辑。';
        return false;
      }
      if (_disposed) return false;
      _result = result;
      return true;
    } catch (error) {
      if (_disposed) return false;
      final TaskFailure? failure = error is TaskFailure ? error : null;
      if (failure != null && (failure.partialSaved || failure.writeConfirmed)) {
        // 写入已确认：先取回真实基线。若草稿的所有改动都已在服务端，说明
        // 只是展示/刷新阶段失败，可以如实按成功收尾；否则保留未提交的
        // 关联人草稿，让下一次提交只走剩余阶段。
        final bool fullySaved = await _recoverAfterConfirmedWrite();
        if (fullySaved) return true;
      }
      _failureMessage = describeTaskError(error);
      if (failure != null) {
        _failureFieldErrors = failure.fieldErrors;
      }
      return false;
    } finally {
      if (!_disposed) {
        _isSubmitting = false;
        notifyListeners();
      }
    }
  }

  /// 取回已保存任务作为新基线。失败时保留草稿并标记为「写入已发生、状态未核实」，
  /// 下一次提交会再次尝试刷新而不是直接写。
  Future<bool> _refreshSavedBaseline() async {
    final TaskView? current = _task;
    if (current == null) return false;
    try {
      final TaskView refreshed = await _repository.readTask(current.id);
      if (_disposed) return false;
      _task = refreshed;
      _needsBaselineRefresh = false;
      return true;
    } on Object {
      if (!_disposed) _needsBaselineRefresh = true;
      return false;
    }
  }

  /// 写请求已经返回 2xx 后的收尾。
  ///
  /// 刷新成功时据真实任务判断草稿是否还有未保存改动：
  /// - 没有：整次目标状态已经落库，按成功收尾（不是假报成功，而是写入已核实）；
  /// - 有（通常只剩关联人）：把基线换成已保存状态，保留草稿；下一次提交
  ///   只有关联人差异，仓储只会调用关联人端点。
  /// 刷新失败时保留原始失败文字并阻止下一次写入，直到基线能重新读取。
  Future<bool> _recoverAfterConfirmedWrite() async {
    final TaskView? current = _task;
    if (current == null) return false;
    try {
      final TaskView refreshed = await _repository.readTask(current.id);
      if (_disposed) return false;
      _task = refreshed;
      _needsBaselineRefresh = false;
      if (!_draft.hasAnyChangesComparedTo(refreshed)) {
        _result = TaskMutationResult(task: refreshed);
        _failureMessage = null;
        _failureFieldErrors = const <String, String>{};
        return true;
      }
    } on Object {
      if (!_disposed) _needsBaselineRefresh = true;
    }
    return false;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
