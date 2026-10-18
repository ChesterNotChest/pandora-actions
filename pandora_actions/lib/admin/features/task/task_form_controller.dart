import 'package:flutter/foundation.dart';

import 'task_failures.dart';
import 'task_models.dart';
import 'task_repository.dart';
import 'task_rules.dart';

/// 任务表单控制器（新建 / 一般编辑 / 重新提交共用）。
///
/// - 表单模型 [TaskDraft] 没有状态字段：页面从不提交状态，一般编辑无法绕过审核；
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
  }) : _task = task,
       _draft = task == null
           ? TaskDraft.createDefault(now ?? DateTime.now())
           : TaskDraft.fromTask(task) {
    _initialFingerprint = _draft.fingerprint;
  }

  final AdminTaskRepository _repository;
  final TaskActor? _actor;
  final TaskView? _task;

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
  TaskEditAssessment get assessment => _task == null
      ? assessTaskCreate(actor: _actor)
      : assessTaskEdit(task: _task, draft: _draft, actor: _actor);

  TaskEditPlan? get plan => assessment.plan;

  /// 不能保存时的明确原因（禁用按钮同时给出文字，不只变灰）。
  String? get blockedReason => assessment.blockedReason;

  String get actionLabel =>
      assessment.plan?.actionLabel ?? (isCreate ? '创建任务' : '保存修改');

  /// 表单说明：有可执行动作时用动作说明；尚无修改时按任务当前状态给出同一份规则说明，
  /// 让用户**动手之前**就知道这次编辑会不会影响审核状态。
  String? get notice {
    final TaskEditPlan? plan = assessment.plan;
    if (plan != null) return plan.notice;
    final TaskView? original = _task;
    if (original == null) return null;
    return TaskEditNotice.ofStatus(original.status);
  }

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

    final TaskEditAssessment assessment = this.assessment;
    if (!assessment.isAllowed) {
      _failureMessage = assessment.blockedReason;
      _errors = const <TaskFormField, String>{};
      _failureFieldErrors = const <String, String>{};
      notifyListeners();
      return false;
    }

    final TaskDraftValidation validation = _draft.validate(
      knownMembers: validationScope,
    );
    if (!validation.isValid) {
      _errors = validation.errors;
      _failureMessage = '表单未通过校验：${validation.errors.values.join(' ')}';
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
      if (original == null) {
        result = await _repository.createTask(_draft);
      } else if (assessment.plan!.intent == TaskEditIntent.generalEdit) {
        result = await _repository.updateTask(original.id, _draft);
        if (!_disposed &&
            assessment.plan!.mayChangeStatus == false &&
            result.task.status != original.status) {
          // 一般编辑不得改写状态：若返回了状态变化，如实报冲突。
          _failureMessage =
              '保存结果的状态与一般编辑不符（${original.status.label} → ${result.task.status.label}）：'
              '一般编辑不会改变审核状态，本次修改未被接受。';
          return false;
        }
      } else {
        result = await _repository.resubmitTask(original.id, _draft);
      }
      if (_disposed) return false;
      _result = result;
      return true;
    } catch (error) {
      if (_disposed) return false;
      _failureMessage = describeTaskError(error);
      if (error is TaskFailure) {
        _failureFieldErrors = error.fieldErrors;
      }
      return false;
    } finally {
      if (!_disposed) {
        _isSubmitting = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
