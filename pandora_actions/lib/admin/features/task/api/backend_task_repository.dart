import '../../../../core/api/generated/openapi.swagger.dart';
import '../../../../core/errors/app_failure.dart';
import '../../../../core/ui/paged_list.dart';
import '../../../../core/ui/task_status.dart';
import '../../api/admin_api_context.dart';
import '../company_top_task_config.dart';
import '../task_failures.dart';
import '../task_models.dart';
import '../task_repository.dart';

/// 管理端任务的真实适配器。
///
/// 后端摘要不带详情与关联人，因此列表逐条读取详情后再映射 [TaskView]；
/// 创建者/关联人姓名与职位由用户目录解析。任务增改、审核、重提与终止均走
/// 生成客户端已有的端点。
///
/// 公司任务配置使用独立配置接口和 revision；任务表单将内容与关联人一次提交。
class BackendAdminTaskRepository implements AdminTaskRepository {
  BackendAdminTaskRepository(this._context);

  final AdminApiContext _context;
  int? _companyRevision;

  @override
  Future<PageResult<TaskView>> listTasks(
    TaskListQuery query, {
    required int offset,
    required int limit,
  }) async {
    try {
      final window = PageWindow.fromOffset(offset, limit);
      final data = await _context.api.invoke(
        (client, authorization) => client.apiTasksGet(
          authorization: authorization,
          status: _statuses(query.status),
          keyword: query.normalizedKeyword,
          page: window.page,
          size: window.size,
        ),
      );
      final page = PageResultTaskSummaryResponse.fromJson(asJsonMap(data));
      final users = await _userMap(refresh: offset == 0);
      return await _mapPage(page, skip: window.skip, users: users);
    } on TaskFailure {
      rethrow;
    } on Object catch (error) {
      throw _mapFailure(error);
    }
  }

  Future<PageResult<TaskView>> _mapPage(
    PageResultTaskSummaryResponse page, {
    required int skip,
    required Map<int, AdminUserRecord> users,
  }) async {
    final last = page.last;
    if (last == null) {
      throw _malformed('任务列表缺少末页标记。');
    }
    final summaries = page.items ?? const <TaskSummaryResponse>[];
    final visible = skip >= summaries.length
        ? const <TaskSummaryResponse>[]
        : summaries.skip(skip).toList(growable: false);
    final details = await Future.wait(<Future<TaskDetailResponse>>[
      for (final summary in visible) _detail(_summaryId(summary)),
    ]);
    return PageResult<TaskView>(
      items: List<TaskView>.unmodifiable(<TaskView>[
        for (final detail in details) _toTaskView(detail, users),
      ]),
      hasMore: !last,
      total: page.total,
    );
  }

  @override
  Future<TaskView> readTask(String taskId) async {
    try {
      final detail = await _detail(_id(taskId, field: 'taskId'));
      final users = await _userMap(refresh: true);
      return _toTaskView(detail, users);
    } on TaskFailure {
      rethrow;
    } on Object catch (error) {
      throw _mapFailure(error);
    }
  }

  @override
  Future<TaskMutationResult> createTask(TaskDraft draft) async {
    var writeSucceeded = false;
    try {
      final data = await _context.api.invoke(
        (client, authorization) => client.apiTasksPost(
          authorization: authorization,
          body: TaskCreateRequest(
            name: draft.trimmedName,
            detail: draft.detail,
            startTime: draft.startAt,
            endTime: draft.endAt,
            assigneeUserIds: <int>[
              for (final id in draft.relatedUserIds)
                _id(id, field: 'relatedUserIds'),
            ],
          ),
        ),
      );
      // invoke 返回即代表服务端已接受写入；之后的解析、目录读取或展示映射
      // 失败只能报告「已保存但刷新失败」，绝不能再说「数据没有变更」。
      writeSucceeded = true;
      final submission = TaskSubmissionResponse.fromJson(asJsonMap(data));
      final task = submission.task;
      if (task == null) {
        throw _malformed('任务创建结果缺少任务详情。');
      }
      final users = await _userMap();
      return TaskMutationResult(
        task: _toTaskView(task, users),
        notice: submission.notice,
      );
    } on TaskFailure catch (failure) {
      if (writeSucceeded) throw _withWriteConfirmed(failure);
      rethrow;
    } on Object catch (error) {
      final failure = _mapFailure(error);
      if (writeSucceeded) throw _withWriteConfirmed(failure);
      throw failure;
    }
  }

  @override
  Future<TaskMutationResult> updateTask(String taskId, TaskDraft draft) async {
    var writeSucceeded = false;
    try {
      final id = _id(taskId, field: 'taskId');
      final current = await _detail(id);
      final submission = await _editContent(
        id,
        draft,
        resubmit: false,
        onWriteSucceeded: () => writeSucceeded = true,
      );
      return await _finishMutation(submission, current: current, draft: draft);
    } on TaskFailure catch (failure) {
      if (writeSucceeded) throw _withWriteConfirmed(failure);
      rethrow;
    } on Object catch (error) {
      final failure = _mapFailure(error);
      if (writeSucceeded) throw _withWriteConfirmed(failure);
      throw failure;
    }
  }

  @override
  Future<TaskMutationResult> resubmitTask(
    String taskId,
    TaskDraft draft,
  ) async {
    var writeSucceeded = false;
    try {
      final id = _id(taskId, field: 'taskId');
      final current = await _detail(id);
      final submission = await _editContent(
        id,
        draft,
        resubmit: true,
        onWriteSucceeded: () => writeSucceeded = true,
      );
      return await _finishMutation(submission, current: current, draft: draft);
    } on TaskFailure catch (failure) {
      if (writeSucceeded) throw _withWriteConfirmed(failure);
      rethrow;
    } on Object catch (error) {
      final failure = _mapFailure(error);
      if (writeSucceeded) throw _withWriteConfirmed(failure);
      throw failure;
    }
  }

  Future<TaskSubmissionResponse> _editContent(
    int taskId,
    TaskDraft draft, {
    required bool resubmit,
    required void Function() onWriteSucceeded,
  }) async {
    final body = TaskEditRequest(
      name: draft.trimmedName,
      detail: draft.detail,
      startTime: draft.startAt,
      endTime: draft.endAt,
      assigneeUserIds: [
        for (final id in draft.relatedUserIds) _id(id, field: 'relatedUserIds'),
      ],
    );
    final data = await _context.api.invoke(
      (client, authorization) => resubmit
          ? client.apiTasksTaskIdResubmitPost(
              authorization: authorization,
              taskId: taskId,
              body: body,
            )
          : client.apiTasksTaskIdPut(
              authorization: authorization,
              taskId: taskId,
              body: body,
            ),
    );
    // 2xx 已返回即确认内容与关联人一起写入；解析失败也必须按「已保存但刷新失败」处理。
    onWriteSucceeded();
    return TaskSubmissionResponse.fromJson(asJsonMap(data));
  }

  Future<TaskMutationResult> _finishMutation(
    TaskSubmissionResponse submission, {
    required TaskDetailResponse current,
    required TaskDraft draft,
  }) async {
    final finalDetail = submission.task ?? (throw _malformed('任务保存结果缺少任务详情。'));
    final users = await _userMap();
    return TaskMutationResult(
      task: _toTaskView(finalDetail, users),
      notice: submission.notice,
    );
  }

  @override
  Future<TaskMutationResult> terminateTask(String taskId) async {
    var writeSucceeded = false;
    try {
      final data = await _context.api.invoke(
        (client, authorization) => client.apiTasksTaskIdTerminatePost(
          authorization: authorization,
          taskId: _id(taskId, field: 'taskId'),
        ),
      );
      writeSucceeded = true;
      final users = await _userMap();
      return TaskMutationResult(
        task: _toTaskView(TaskDetailResponse.fromJson(asJsonMap(data)), users),
      );
    } on TaskFailure catch (failure) {
      if (writeSucceeded) throw _withWriteConfirmed(failure);
      rethrow;
    } on Object catch (error) {
      final failure = _mapFailure(error);
      if (writeSucceeded) throw _withWriteConfirmed(failure);
      throw failure;
    }
  }

  @override
  Future<TaskMutationResult> reviewTask(
    String taskId,
    TaskReviewDecision decision,
  ) async {
    var writeSucceeded = false;
    try {
      final data = await _context.api.invoke(
        (client, authorization) => client.apiTasksTaskIdReviewPost(
          authorization: authorization,
          taskId: _id(taskId, field: 'taskId'),
          body: TaskReviewRequest(
            decision: decision == TaskReviewDecision.accept
                ? TaskReviewRequestDecision.accept
                : TaskReviewRequestDecision.reject,
          ),
        ),
      );
      writeSucceeded = true;
      final users = await _userMap();
      return TaskMutationResult(
        task: _toTaskView(TaskDetailResponse.fromJson(asJsonMap(data)), users),
      );
    } on TaskFailure catch (failure) {
      if (writeSucceeded) throw _withWriteConfirmed(failure);
      rethrow;
    } on Object catch (error) {
      final failure = _mapFailure(error);
      if (writeSucceeded) throw _withWriteConfirmed(failure);
      throw failure;
    }
  }

  @override
  Future<void> deleteTask(String taskId) async {
    try {
      await _context.api.invoke(
        (client, authorization) => client.apiTasksTaskIdDelete(
          authorization: authorization,
          taskId: _id(taskId, field: 'taskId'),
        ),
      );
    } on TaskFailure {
      rethrow;
    } on Object catch (error) {
      throw _mapFailure(error);
    }
  }

  @override
  Future<List<TaskAssignee>> listAssignableMembers() async {
    try {
      final users = await _context.users.loadActive();
      return List<TaskAssignee>.unmodifiable(<TaskAssignee>[
        for (final user in users) _taskPerson(user),
      ]);
    } on TaskFailure {
      rethrow;
    } on Object catch (error) {
      throw _mapFailure(error);
    }
  }

  @override
  Future<PageResult<TaskView>> listCompanyTaskCandidates(
    TaskCandidateQuery query, {
    required int offset,
    required int limit,
  }) async {
    try {
      final window = PageWindow.fromOffset(offset, limit);
      final data = await _context.api.invoke(
        (client, authorization) => client.apiTasksCompanyTopCandidatesGet(
          authorization: authorization,
          keyword: query.keyword,
          page: window.page,
          size: window.size,
        ),
      );
      final page = PageResultTaskSummaryResponse.fromJson(asJsonMap(data));
      if (page.last == null) throw _malformed('公司任务候选缺少末页标记。');
      final users = await _userMap();
      return PageResult<TaskView>(
        items: [
          for (final item in (page.items ?? <TaskSummaryResponse>[]).skip(
            window.skip,
          ))
            _toTaskView(TaskDetailResponse.fromJson(item.toJson()), users),
        ],
        hasMore: !page.last!,
        total: page.total,
      );
    } on Object catch (error) {
      throw _mapFailure(error);
    }
  }

  @override
  Future<CompanyTopTasksView> readCompanyTopTasks() async {
    try {
      final data = await _context.api.invoke(
        (client, authorization) =>
            client.apiTasksCompanyTopGet(authorization: authorization),
      );
      return await _companyView(asJsonMap(data));
    } on Object catch (error) {
      throw _mapFailure(error);
    }
  }

  @override
  Future<CompanyTopTasksView> saveCompanyTopTasks(
    CompanyTopTaskConfig config,
  ) async {
    try {
      if (_companyRevision == null) await readCompanyTopTasks();
      final data = await _context.api.invoke(
        (client, authorization) => client.apiTasksCompanyTopPut(
          authorization: authorization,
          body: TaskHomeWrite.fromJson({
            'revision': _companyRevision,
            'entries': [
              for (final entry in config.entries)
                {
                  'taskId': _id(entry.taskId, field: 'taskId'),
                  'displayed': entry.visible,
                },
            ],
          }),
        ),
      );
      return await _companyView(asJsonMap(data));
    } on Object catch (error) {
      throw _mapFailure(error);
    }
  }

  Future<CompanyTopTasksView> _companyView(Map<String, dynamic> data) async {
    final revision = data['revision'];
    final entries = data['entries'];
    if (revision is! int || entries is! List) throw _malformed('公司任务配置不完整。');
    final users = await _userMap();
    final config = <CompanyTopTaskEntry>[];
    final tasks = <TaskView>[];
    for (final raw in entries) {
      final entry = asJsonMap(raw);
      final task = TaskDetailResponse.fromJson(asJsonMap(entry['task']));
      if (entry['displayed'] is! bool || task.id == null) {
        throw _malformed('公司任务配置缺少标识或显示开关。');
      }
      config.add(
        CompanyTopTaskEntry(
          taskId: '${task.id}',
          visible: entry['displayed'] as bool,
        ),
      );
      tasks.add(_toTaskView(task, users));
    }
    _companyRevision = revision;
    return CompanyTopTasksView(
      config: CompanyTopTaskConfig(entries: config),
      tasks: tasks,
    );
  }

  Future<TaskDetailResponse> _detail(int taskId) async {
    final data = await _context.api.invoke(
      (client, authorization) => client.apiTasksTaskIdGet(
        authorization: authorization,
        taskId: taskId,
      ),
    );
    return TaskDetailResponse.fromJson(asJsonMap(data));
  }

  Future<Map<int, AdminUserRecord>> _userMap({bool refresh = false}) async {
    final users = await _context.users.loadAll(refresh: refresh);
    return <int, AdminUserRecord>{for (final user in users) user.id: user};
  }

  TaskView _toTaskView(
    TaskDetailResponse detail,
    Map<int, AdminUserRecord> users,
  ) {
    final id = detail.id;
    final creatorId = detail.creatorId;
    final createdAt = detail.createdTime;
    final startAt = detail.startTime;
    final endAt = detail.endTime;
    final status = TaskStatus.tryParse(detail.status?.value);
    if (id == null ||
        creatorId == null ||
        createdAt == null ||
        startAt == null ||
        endAt == null ||
        status == null) {
      throw _malformed('任务详情缺少标识、创建者、状态或时间字段。');
    }
    final creator = users[creatorId];
    final creatorPosition = TaskPosition.tryParse(creator?.positionName);
    if (creatorPosition == null) {
      throw _malformed('任务创建者的职位信息不可用。');
    }
    final related = <TaskAssignee>[
      for (final userId in detail.assigneeIds ?? const <int>[])
        _taskPersonByUserId(userId, users),
    ];
    return TaskView(
      id: '$id',
      name: detail.name ?? '',
      detail: detail.detail ?? '',
      creatorId: '$creatorId',
      creatorName: creator?.name ?? '$creatorId',
      creatorPosition: creatorPosition,
      startAt: startAt,
      endAt: endAt,
      completedAt: detail.completedTime,
      createdAt: createdAt,
      status: status,
      relatedUsers: List<TaskAssignee>.unmodifiable(related),
    );
  }

  TaskAssignee _taskPersonByUserId(
    int userId,
    Map<int, AdminUserRecord> users,
  ) {
    final user = users[userId];
    if (user == null) {
      throw _malformed('任务关联人的用户资料不可用。');
    }
    return _taskPerson(user);
  }

  TaskAssignee _taskPerson(AdminUserRecord user) {
    final position = TaskPosition.tryParse(user.positionName);
    if (position == null) {
      throw _malformed('用户 ${user.id} 的职位信息不可用。');
    }
    return TaskPerson(
      userId: '${user.id}',
      name: user.name,
      position: position,
    );
  }

  List<String>? _statuses(TaskStatusFilter filter) {
    final status = filter.status;
    if (status == null) return null;
    final value = switch (status) {
      TaskStatus.pendingReview => 'PENDING_REVIEW',
      TaskStatus.rejected => 'REJECTED',
      TaskStatus.ongoing => 'IN_PROGRESS',
      TaskStatus.closed => 'CLOSED',
    };
    return <String>[value];
  }

  int _summaryId(TaskSummaryResponse summary) {
    final id = summary.id;
    if (id == null) {
      throw _malformed('任务摘要缺少任务标识。');
    }
    return id;
  }

  int _id(String raw, {required String field}) {
    final parsed = int.tryParse(raw.trim());
    if (parsed == null || parsed <= 0) {
      throw TaskFailure(
        TaskFailureCode.validation,
        '标识格式不正确。',
        fieldErrors: <String, String>{field: '标识格式不正确。'},
      );
    }
    return parsed;
  }

  TaskFailure _malformed(String message) =>
      const TaskFailure(TaskFailureCode.unknown, '任务数据暂时无法读取，请稍后重试。');

  TaskFailure _mapFailure(Object error) {
    if (error is TaskFailure) return error;
    if (error is! AppFailure) {
      return TaskFailure(TaskFailureCode.unknown, describeTaskError(error));
    }
    final code = switch (error.kind) {
      FailureKind.backendUnavailable ||
      FailureKind.admissionUnavailable => TaskFailureCode.unavailable,
      FailureKind.network || FailureKind.timeout => TaskFailureCode.network,
      FailureKind.unauthorized => TaskFailureCode.unauthenticated,
      FailureKind.forbidden => TaskFailureCode.forbidden,
      FailureKind.admissionDenied => TaskFailureCode.admissionDenied,
      FailureKind.notFound => TaskFailureCode.notFound,
      FailureKind.validation ||
      FailureKind.malformedResponse => TaskFailureCode.validation,
      FailureKind.conflict => TaskFailureCode.stateConflict,
      FailureKind.rateLimited ||
      FailureKind.server => TaskFailureCode.internalError,
      FailureKind.cancelled => TaskFailureCode.unknown,
      FailureKind.storage ||
      FailureKind.busy ||
      FailureKind.unknown => TaskFailureCode.unknown,
    };
    final field = _fieldOf(error.fieldName);
    return TaskFailure(
      code,
      error.userMessage,
      fieldErrors: field == null
          ? const <String, String>{}
          : <String, String>{field: error.userMessage},
    );
  }

  TaskFailure _withWriteConfirmed(TaskFailure failure) {
    if (failure.partialSaved || failure.writeConfirmed) return failure;
    return TaskFailure(
      failure.code,
      failure.message,
      fieldErrors: failure.fieldErrors,
      writeConfirmed: true,
    );
  }

  String? _fieldOf(String? name) {
    switch (name) {
      case 'name':
        return 'name';
      case 'detail':
        return 'detail';
      case 'startTime':
        return 'startAt';
      case 'endTime':
        return 'endAt';
      case 'assigneeUserIds':
      case 'userIds':
        return 'relatedUsers';
      default:
        return null;
    }
  }
}
