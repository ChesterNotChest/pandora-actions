import '../../../../core/api/generated/openapi.swagger.dart';
import '../../../../core/errors/app_failure.dart';
import '../../../../core/time/business_time.dart';
import '../../../../core/ui/paged_list.dart';
import '../../../../core/ui/task_status.dart';
import '../../api/admin_api_context.dart';
import '../task_failures.dart';
import '../task_models.dart';
import '../task_repository.dart';

/// 管理端任务的真实适配器。
///
/// 后端摘要不带详情与关联人，因此列表逐条读取详情后再映射 [TaskView]；
/// 创建者/关联人姓名与职位由用户目录解析。任务增改、审核、重提与终止均走
/// 生成客户端已有的端点。
///
/// 已知契约边界：
/// - 关键字与状态由服务端在同一条查询内过滤后再分页；适配器只传参并映射
///   返回页，不读取全量集合到客户端筛选；
/// - 一般编辑与关联人替换是两个端点，不是一次原子提交。
class BackendAdminTaskRepository implements AdminTaskRepository {
  BackendAdminTaskRepository(this._context);

  final AdminApiContext _context;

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
          keyword: query.normalizedKeyword.isEmpty
              ? null
              : query.normalizedKeyword,
          status: _statuses(query.status),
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
            startTime: _context.businessTime.toInstant(draft.startAt),
            endTime: _context.businessTime.toInstant(draft.endAt),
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
      // 关联人只走关联人端点：内容没有变化时不重写内容，既避免无意义写入，
      // 也避免把「只改关联人」误当成可能触发重判的内容变更。
      final bool contentChanged = _contentChanged(current, draft);
      final TaskSubmissionResponse submission = contentChanged
          ? await _editContent(
              id,
              draft,
              resubmit: false,
              onWriteSucceeded: () => writeSucceeded = true,
            )
          : TaskSubmissionResponse(task: current);
      return await _finishMutation(
        submission,
        current: current,
        draft: draft,
        contentSaved: contentChanged,
        onWriteSucceeded: () => writeSucceeded = true,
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
  Future<TaskMutationResult> replaceAssignees(
    String taskId,
    List<String> relatedUserIds,
  ) async {
    var writeSucceeded = false;
    try {
      final id = _id(taskId, field: 'taskId');
      final userIds = <int>[
        for (final userId in relatedUserIds) _id(userId, field: 'relatedUsers'),
      ];
      final dynamic data = await _context.api.invoke(
        (client, authorization) => client.apiTasksTaskIdAssigneesPut(
          authorization: authorization,
          taskId: id,
          body: TaskAssigneesRequest(userIds: userIds),
        ),
      );
      // 关联人端点 2xx 即代表关系已写入；后续解析/目录读取失败必须如实
      // 报「已保存但刷新失败」，不能说数据没有变更，也不能自动重试内容。
      writeSucceeded = true;
      final TaskDetailResponse detail = TaskDetailResponse.fromJson(
        asJsonMap(data),
      );
      final users = await _userMap();
      return TaskMutationResult(task: _toTaskView(detail, users));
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
      return await _finishMutation(
        submission,
        current: current,
        draft: draft,
        contentSaved: true,
        onWriteSucceeded: () => writeSucceeded = true,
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

  Future<TaskSubmissionResponse> _editContent(
    int taskId,
    TaskDraft draft, {
    required bool resubmit,
    required void Function() onWriteSucceeded,
  }) async {
    final body = TaskEditRequest(
      name: draft.trimmedName,
      detail: draft.detail,
      startTime: _context.businessTime.toInstant(draft.startAt),
      endTime: _context.businessTime.toInstant(draft.endAt),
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
    // 2xx 已返回即确认第一阶段写入成功；解析失败也必须按「已保存但刷新失败」
    // 处理，而不是首次写入失败。
    onWriteSucceeded();
    return TaskSubmissionResponse.fromJson(asJsonMap(data));
  }

  Future<TaskMutationResult> _finishMutation(
    TaskSubmissionResponse submission, {
    required TaskDetailResponse current,
    required TaskDraft draft,
    required bool contentSaved,
    required void Function() onWriteSucceeded,
  }) async {
    TaskDetailResponse finalDetail =
        submission.task ?? (throw _malformed('任务保存结果缺少任务详情。'));
    final currentId = current.id;
    if (currentId == null) {
      throw _malformed('任务详情缺少任务标识。');
    }
    final before = <int>{...?current.assigneeIds};
    final after = <int>{
      for (final id in draft.relatedUserIds) _id(id, field: 'relatedUserIds'),
    };
    if (!_sameIds(before, after)) {
      final dynamic data;
      try {
        data = await _context.api.invoke(
          (client, authorization) => client.apiTasksTaskIdAssigneesPut(
            authorization: authorization,
            taskId: currentId,
            body: TaskAssigneesRequest(userIds: after.toList(growable: false)),
          ),
        );
        // 2xx 已确认关联人写入；解析失败也必须按「已保存但刷新失败」处理。
        onWriteSucceeded();
      } on Object catch (error) {
        // 只有内容阶段已经确认写入时才是部分提交；仅改关联人失败时数据没有
        // 变更，不能借用 partialSaved 声称内容已保存。
        final failure = _mapFailure(error);
        throw contentSaved ? _withPartial(failure) : failure;
      }
      // 第二阶段也已成功；以下解析/目录/展示失败由外层标记为 writeConfirmed。
      finalDetail = TaskDetailResponse.fromJson(asJsonMap(data));
    }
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
    final BusinessTime time = _context.businessTime;
    return TaskView(
      id: '$id',
      name: detail.name ?? '',
      detail: detail.detail ?? '',
      creatorId: '$creatorId',
      creatorName: creator?.name ?? '$creatorId',
      creatorPosition: creatorPosition,
      startAt: time.parseInstant(startAt),
      endAt: time.parseInstant(endAt),
      completedAt: detail.completedTime == null
          ? null
          : time.parseInstant(detail.completedTime!),
      createdAt: time.parseInstant(createdAt),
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

  bool _sameIds(Set<int> a, Set<int> b) =>
      a.length == b.length && a.containsAll(b);

  /// 名称、详情或起止时间是否变化。关联人变化不在此判定内：它只走关联人
  /// 端点，不重写内容。
  bool _contentChanged(TaskDetailResponse current, TaskDraft draft) {
    final BusinessTime time = _context.businessTime;
    final DateTime? currentStart = current.startTime == null
        ? null
        : time.parseInstant(current.startTime!);
    final DateTime? currentEnd = current.endTime == null
        ? null
        : time.parseInstant(current.endTime!);
    return (current.name ?? '').trim() != draft.trimmedName ||
        (current.detail ?? '').trim() != draft.detail.trim() ||
        currentStart != draft.startAt ||
        currentEnd != draft.endAt;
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

  TaskFailure _withPartial(TaskFailure failure) {
    if (failure.partialSaved) return failure;
    return TaskFailure(
      failure.code,
      failure.message,
      fieldErrors: failure.fieldErrors,
      partialSaved: true,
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
