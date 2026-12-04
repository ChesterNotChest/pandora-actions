import 'package:pandora_actions/core/api/generated/openapi.swagger.dart' as gen;
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/time/business_time.dart';
import 'package:pandora_actions/core/ui/task_status.dart';
import 'package:pandora_actions/shared/people_lookup/people_lookup_api_repository.dart';
import 'package:pandora_actions/core/people_lookup/people_lookup_repository.dart';

import '../../../api/field_api.dart';
import '../../../api/field_api_mapping.dart';
import '../task_detail_models.dart';
import '../task_detail_repository.dart';

/// 任务详情、创建、编辑、审核、终止与关联人的真实适配器。
///
/// 一般编辑与关联人替换是两个端点：仅关联人变化时由控制器直接走关联人端
/// 点，不调用内容更新，以避免无意义的内容写入；关系写入本身不触发重判或
/// 改变任务状态（Q-89）。
///
/// 端点全部来自现有 controller：
/// * `GET/POST /api/tasks`
/// * `GET/PUT /api/tasks/{id}`
/// * `POST /api/tasks/{id}/review|resubmit|terminate`
/// * `PUT /api/tasks/{id}/assignees`
/// * `GET /api/users/{id}`、`GET /api/users`
///
/// 共享 `BackendApi` 返回普通 JSON；这里用生成 DTO 的 `fromJson` 转换。详情
/// 响应只给用户 id，页面要姓名，因此按用户详情读取一次并缓存。审核按钮资格
/// 只消费服务端 `reviewEligible` 投影；不扫描组织或人员目录，最终仍由服务端
/// `review` 权限判定。
class TaskDetailApiRepository
    implements
        TaskDetailRepository,
        TaskRequestReviewRepository,
        TaskHandoverRepository,
        TaskCreationContextRepository {
  TaskDetailApiRepository(this.api, {BusinessTime? time})
    : time = time ?? BusinessTime.fromEnvironment();

  final FieldApi api;

  /// 统一业务时区编解码。
  final BusinessTime time;

  late final PeopleLookupRepository peopleLookupRepository =
      PeopleLookupApiRepository(
        api.invoke,
        currentUserId: () => api.currentUserId,
        time: time,
      );

  final Map<int, gen.Detail> _userCache = <int, gen.Detail>{};

  @override
  Future<TaskCreationContext> loadCreationContext() async {
    try {
      final id = int.tryParse(api.currentUserId ?? '');
      if (id == null) {
        throw TaskDetailFailure.unavailable;
      }
      // 创建入口每次读取当前人事事实，不沿用任务详情人员缓存。
      final raw = await api.invoke(
        (client, authorization) =>
            client.apiUsersUserIdGet(authorization: authorization, userId: id),
      );
      final user = FieldApiMapping.decode(raw, gen.Detail.fromJson, '创建人员归属');
      if (user.status != 'ENABLED') {
        throw const TaskDetailFailure(
          TaskDetailFailureKind.forbidden,
          message: '当前账号不能创建任务。',
        );
      }
      final top = user.position == '管理员' || user.position == '创始人';
      if (!top) {
        final department = user.department;
        return TaskCreationContext(
          chooseDepartment: false,
          departmentId: department?.deptId,
          departments: department?.deptId == null
              ? const {}
              : {department!.deptId!: department.deptName ?? ''},
        );
      }
      final departments = <int, String>{};
      for (var page = 0; ; page++) {
        final raw = await api.invoke(
          (client, authorization) => client.apiDepartmentsGet(
            authorization: authorization,
            page: page,
            size: 100,
          ),
        );
        final data = FieldApiMapping.mapOf(raw, '可选部门');
        final items = FieldApiMapping.decodeItems(
          data,
          gen.DepartmentSummary.fromJson,
          '可选部门',
        );
        for (final department in items) {
          if (department.deptId == null ||
              (department.deptName?.trim().isEmpty ?? true)) {
            throw AppFailure.malformedResponse(developerDetail: '可选部门字段不完整');
          }
          departments[department.deptId!] = department.deptName!;
        }
        if (FieldApiMapping.lastOf(data['last'], 'departments.last')) {
          break;
        }
        if (items.isEmpty) {
          throw AppFailure.malformedResponse(developerDetail: '可选部门非末页为空');
        }
      }
      return TaskCreationContext(
        chooseDepartment: true,
        departments: departments,
      );
    } catch (error) {
      throw _failure(error);
    }
  }

  @override
  Future<TaskDetailView> loadTask(String taskId) async {
    try {
      final int id = _requireTaskId(taskId);
      final Object? raw = await api.invoke(
        (client, authorization) =>
            client.apiTasksTaskIdGet(authorization: authorization, taskId: id),
      );
      return await _view(
        FieldApiMapping.decode<gen.TaskDetailResponse>(
          raw,
          gen.TaskDetailResponse.fromJson,
          'tasks/{id}',
        ),
      );
    } catch (error) {
      throw _failure(error);
    }
  }

  @override
  Future<void> requestHandover(
    String taskId,
    String targetId,
    String idempotencyKey,
  ) async {
    try {
      await api.invoke(
        (client, authorization) => client.apiTasksTaskIdHandoverRequestsPost(
          authorization: authorization,
          taskId: _requireTaskId(taskId),
          body: gen.HandoverSubmission(
            targetResponsibleUserId: int.parse(targetId),
            idempotencyKey: idempotencyKey,
          ),
        ),
      );
    } catch (error) {
      throw _failure(error);
    }
  }

  @override
  Future<void> reviewHandover(
    String taskId,
    int requestId,
    bool accept, {
    int? notificationId,
  }) async {
    try {
      await api.invoke(
        (client, authorization) =>
            client.apiTasksTaskIdHandoverRequestsRequestIdReviewPost(
              authorization: authorization,
              taskId: _requireTaskId(taskId),
              requestId: requestId,
              body: gen.HandoverReview(
                decision: accept
                    ? gen.HandoverReviewDecision.accept
                    : gen.HandoverReviewDecision.reject,
                requestNotificationId: notificationId,
              ),
            ),
      );
    } catch (error) {
      throw _failure(error);
    }
  }

  @override
  Future<TaskDetailView> createTask(TaskDetailDraft draft) async {
    try {
      final Object? raw = await api.invoke(
        (client, authorization) => client.apiTasksPost(
          authorization: authorization,
          body: gen.TaskCreateRequest(
            departmentId: draft.departmentId,
            name: draft.name.trim(),
            detail: _detailOrNull(draft.detail),
            startTime: time.toInstant(draft.startAt),
            endTime: time.toInstant(draft.deadline),
            assigneeUserIds: _idsOf(draft.assignees),
            allDay: draft.allDay,
            initialTagIds: draft.initialTags
                .map((tag) => tag.id)
                .toList(growable: false),
            customerIds: draft.customerIds,
          ),
        ),
      );
      final gen.TaskSubmissionResponse result =
          FieldApiMapping.decode<gen.TaskSubmissionResponse>(
            raw,
            gen.TaskSubmissionResponse.fromJson,
            'tasks 创建结果',
          );
      final gen.TaskDetailResponse? task = result.task;
      if (task == null) {
        throw AppFailure.malformedResponse(
          developerDetail: 'tasks 创建响应缺少 task。',
        );
      }
      return await _view(task);
    } catch (error) {
      throw _failure(error);
    }
  }

  @override
  Future<TaskDetailView> editTask(String taskId, TaskDetailDraft draft) async {
    final gen.TaskDetailResponse updated;
    var contentWriteSucceeded = false;
    try {
      final int id = _requireTaskId(taskId);
      final Object? raw = await api.invoke(
        (client, authorization) => client.apiTasksTaskIdPut(
          authorization: authorization,
          taskId: id,
          body: gen.TaskEditRequest(
            name: draft.name.trim(),
            detail: _detailOrNull(draft.detail),
            startTime: time.toInstant(draft.startAt),
            endTime: time.toInstant(draft.deadline),
            allDay: draft.allDay,
          ),
        ),
      );
      // invoke 返回即代表内容已由服务端接受；之后的解析失败也必须按
      // 「已保存但无法确认/刷新」处理，不能再说内容没有写入。
      contentWriteSucceeded = true;
      final gen.TaskSubmissionResponse result =
          FieldApiMapping.decode<gen.TaskSubmissionResponse>(
            raw,
            gen.TaskSubmissionResponse.fromJson,
            'tasks/{id} 编辑结果',
          );
      final gen.TaskDetailResponse? task = result.task;
      if (task == null) {
        throw AppFailure.malformedResponse(
          developerDetail: 'tasks/{id} 编辑响应缺少 task。',
        );
      }
      updated = task;
    } catch (error) {
      // 第一步被服务端拒绝：没有任何内容已保存，不能标 partialSaved；
      // 已返回 2xx 而解析失败则必须标明写入已经发生。
      throw _writeFailure(
        error,
        writeSucceeded: contentWriteSucceeded,
        message: '任务内容已保存，但保存结果无法读取；请重新读取确认后再继续。',
      );
    }
    return _afterContentSaved(taskId, updated, draft);
  }

  @override
  Future<TaskDetailView> acceptTask(String taskId) =>
      _review(taskId, gen.TaskReviewRequestDecision.accept);

  @override
  Future<TaskDetailView> rejectTask(String taskId) =>
      _review(taskId, gen.TaskReviewRequestDecision.reject);

  @override
  Future<TaskDetailView> resubmitTask(
    String taskId,
    TaskDetailDraft draft,
  ) async {
    final gen.TaskDetailResponse updated;
    var contentWriteSucceeded = false;
    try {
      final int id = _requireTaskId(taskId);
      final Object? raw = await api.invoke(
        (client, authorization) => client.apiTasksTaskIdResubmitPost(
          authorization: authorization,
          taskId: id,
          body: gen.TaskEditRequest(
            name: draft.name.trim(),
            detail: _detailOrNull(draft.detail),
            startTime: time.toInstant(draft.startAt),
            endTime: time.toInstant(draft.deadline),
            allDay: draft.allDay,
          ),
        ),
      );
      // 重提 2xx 后状态迁移已经发生；后续解析失败同样必须标明写入已发生。
      contentWriteSucceeded = true;
      final gen.TaskSubmissionResponse result =
          FieldApiMapping.decode<gen.TaskSubmissionResponse>(
            raw,
            gen.TaskSubmissionResponse.fromJson,
            'tasks/{id}/resubmit',
          );
      final gen.TaskDetailResponse? task = result.task;
      if (task == null) {
        throw AppFailure.malformedResponse(
          developerDetail: 'tasks/{id}/resubmit 响应缺少 task。',
        );
      }
      updated = task;
    } catch (error) {
      // 重提请求本身被拒绝：任务状态/内容未提交；已返回 2xx 而解析失败则
      // 必须按已写入处理，不能让调用方误以为可以安全重提。
      throw _writeFailure(
        error,
        writeSucceeded: contentWriteSucceeded,
        message: '任务已重新提交，但保存结果无法读取；请重新读取确认后再继续。',
      );
    }
    return _afterContentSaved(taskId, updated, draft);
  }

  /// 内容 PUT/POST 已成功返回后的第二段动作。
  ///
  /// 现有后端没有“内容 + 关联人”的原子请求，且详情补全需要再读用户姓名；
  /// 这两步任一失败时，内容（以及重提时的状态迁移）已经落库，必须保留原始
  /// 失败类别但显式标记 [TaskDetailFailure.partialSaved]。
  Future<TaskDetailView> _afterContentSaved(
    String taskId,
    gen.TaskDetailResponse updated,
    TaskDetailDraft draft,
  ) async {
    bool assigneeStep = true;
    try {
      final List<int> desiredAssigneeIds = _idsOf(draft.assignees);
      assigneeStep = !_sameIds(updated.assigneeIds, desiredAssigneeIds);
      if (assigneeStep) {
        return await replaceAssignees(taskId, draft.assignees);
      }
      return await _view(updated);
    } on TaskDetailFailure catch (failure) {
      // 第二阶段自己已经确认过写入（例如 2xx 后刷新失败）：不要再用
      // 「关联人员更新未完成」覆盖它的真实结果。
      if (failure.partialSaved) rethrow;
      throw _partialFailure(failure, assigneeStep: assigneeStep);
    } catch (error) {
      throw _partialFailure(_failure(error), assigneeStep: assigneeStep);
    }
  }

  TaskDetailFailure _partialFailure(
    TaskDetailFailure failure, {
    required bool assigneeStep,
  }) {
    return TaskDetailFailure(
      failure.kind,
      message: assigneeStep
          ? '任务内容已保存，关联人员更新未完成，请核对后重试。'
          : '任务内容已保存，但详情人员信息刷新未完成，请重新读取确认。',
      fieldErrors: failure.fieldErrors,
      partialSaved: true,
    );
  }

  @override
  Future<TaskDetailView> replaceAssignees(
    String taskId,
    List<TaskPerson> assignees,
  ) async {
    var writeSucceeded = false;
    try {
      final int id = _requireTaskId(taskId);
      final Object? raw = await api.invoke(
        (client, authorization) => client.apiTasksTaskIdAssigneesPut(
          authorization: authorization,
          taskId: id,
          body: gen.TaskAssigneesRequest(userIds: _idsOf(assignees)),
        ),
      );
      // 关联人端点 2xx 后关系已经写入；后续姓名读取/详情刷新失败只能报
      // 「已保存但刷新未完成」，不能报成关联人没有更新。
      writeSucceeded = true;
      return await _view(
        FieldApiMapping.decode<gen.TaskDetailResponse>(
          raw,
          gen.TaskDetailResponse.fromJson,
          'tasks/{id}/assignees',
        ),
      );
    } catch (error) {
      throw _writeFailure(
        error,
        writeSucceeded: writeSucceeded,
        message: '关联人已保存，但任务详情刷新未完成；请重新读取确认。',
      );
    }
  }

  @override
  Future<TaskDetailView> terminateTask(String taskId) async {
    try {
      final int id = _requireTaskId(taskId);
      final Object? raw = await api.invoke(
        (client, authorization) => client.apiTasksTaskIdTerminatePost(
          authorization: authorization,
          taskId: id,
        ),
      );
      return await _view(
        FieldApiMapping.decode<gen.TaskDetailResponse>(
          raw,
          gen.TaskDetailResponse.fromJson,
          'tasks/{id}/terminate',
        ),
      );
    } catch (error) {
      throw _failure(error);
    }
  }

  Future<TaskDetailView> _review(
    String taskId,
    gen.TaskReviewRequestDecision decision, {
    int? requestNotificationId,
  }) async {
    try {
      final int id = _requireTaskId(taskId);
      final Object? raw = await api.invoke(
        (client, authorization) => client.apiTasksTaskIdReviewPost(
          authorization: authorization,
          taskId: id,
          body: gen.TaskReviewRequest(
            decision: decision,
            requestNotificationId: requestNotificationId,
          ),
        ),
      );
      return await _view(
        FieldApiMapping.decode<gen.TaskDetailResponse>(
          raw,
          gen.TaskDetailResponse.fromJson,
          'tasks/{id}/review',
        ),
      );
    } catch (error) {
      throw _failure(error);
    }
  }

  @override
  Future<TaskDetailView> reviewRequest(
    String taskId,
    int requestNotificationId,
    bool accept,
  ) => _review(
    taskId,
    accept
        ? gen.TaskReviewRequestDecision.accept
        : gen.TaskReviewRequestDecision.reject,
    requestNotificationId: requestNotificationId,
  );

  Future<TaskDetailView> _view(gen.TaskDetailResponse raw) async {
    final int? creatorId = raw.creatorId;
    if (creatorId == null) {
      throw AppFailure.malformedResponse(
        developerDetail: '任务 ${raw.id} 缺少 creatorId。',
      );
    }
    final int? responsibleId = raw.responsibleUserId;
    if (responsibleId == null || raw.departmentId == null) {
      throw AppFailure.malformedResponse(
        developerDetail: '任务 ${raw.id} 缺少负责人或所属部门。',
      );
    }
    final DateTime? start = raw.startTime;
    final DateTime? end = raw.endTime;
    if (start == null || end == null) {
      throw AppFailure.malformedResponse(
        developerDetail: '任务 ${raw.id} 缺少起止时间。',
      );
    }
    final int? currentId = int.tryParse(api.currentUserId ?? '');
    // 审核资格只读服务端投影，不再缓存职位或扫描组织目录。
    _userCache.remove(creatorId);
    _userCache.remove(responsibleId);
    final List<int> assigneeIds = raw.assigneeIds ?? const <int>[];
    final List<gen.Detail> people = await Future.wait<gen.Detail>(
      <Future<gen.Detail>>[
        _user(creatorId),
        for (final int assigneeId in assigneeIds) _user(assigneeId),
      ],
    );
    final gen.Detail creator = people.first;
    final responsible = responsibleId == creatorId
        ? creator
        : await _user(responsibleId);
    final bool reviewEligible = raw.reviewEligible ?? false;
    TaskViewerRole role = TaskViewerRole.other;
    if (currentId == responsibleId) {
      role = TaskViewerRole.responsible;
    } else if (currentId != null && reviewEligible) {
      role = TaskViewerRole.strictSuperior;
    }
    final TaskStatus? status = FieldApiMapping.taskStatus(raw.status);
    if (status == null) {
      throw AppFailure.malformedResponse(
        developerDetail:
            '任务 ${raw.id} 的状态 ${raw.status?.value ?? '<null>'} 未知。',
      );
    }
    TaskHandover? handover;
    if (raw.handoverRequest case final pending?) {
      final id = pending.id;
      final targetId = pending.targetResponsibleUserId;
      final eligible = pending.reviewEligible;
      if (id == null || targetId == null || eligible == null) {
        throw AppFailure.malformedResponse(developerDetail: '交接申请字段不完整');
      }
      final target = await _user(targetId);
      handover = TaskHandover(
        id: id,
        target: TaskPerson(
          id: '$targetId',
          name: _displayName(target.realName, target.username),
        ),
        reviewEligible: eligible,
      );
    }
    return TaskDetailView(
      handover: handover,
      tagColorHex: FieldApiMapping.firstTagHex(raw.tags),
      id: FieldApiMapping.idOf(raw.id, 'task.id'),
      name: raw.name ?? '',
      status: status,
      detail: raw.detail ?? '',
      // 详情编辑/重提只提供日期入口，但读取时必须保留业务墙钟的时分，
      // 否则只改日期回写会把原 09:15/18:45 静默截成 00:00。
      // parseInstant 已完成 UTC→业务时区换算，不能再套 dateOnly。
      startAt: time.parseInstant(start, field: 'task.startTime'),
      deadline: time.parseInstant(end, field: 'task.endTime'),
      completedAt: raw.completedTime == null
          ? null
          : time.parseInstant(raw.completedTime!, field: 'task.completedTime'),
      creator: TaskPerson(
        id: '$creatorId',
        name: _displayName(creator.realName, creator.username),
      ),
      responsible: TaskPerson(
        id: '$responsibleId',
        name: _displayName(responsible.realName, responsible.username),
      ),
      departmentId: raw.departmentId,
      assignees: <TaskPerson>[
        for (final gen.Detail user in people.skip(1))
          TaskPerson(
            id: FieldApiMapping.idOf(user.userId, 'user.userId'),
            name: _displayName(user.realName, user.username),
          ),
      ],
      viewerRole: role,
      // 旧服务端不带该字段时按非全天处理，读取路径不因缺字段而失败。
      allDay: raw.allDay ?? false,
    );
  }

  Future<gen.Detail> _user(int id) async {
    final gen.Detail? cached = _userCache[id];
    if (cached != null) return cached;
    final Object? raw = await api.invoke(
      (client, authorization) =>
          client.apiUsersUserIdGet(authorization: authorization, userId: id),
    );
    final gen.Detail detail = FieldApiMapping.decode<gen.Detail>(
      raw,
      gen.Detail.fromJson,
      'users/{userId}',
    );
    _userCache[id] = detail;
    return detail;
  }

  int _requireTaskId(String raw) {
    final int? id = int.tryParse(raw);
    if (id == null || id <= 0) {
      throw const TaskDetailFailure(
        TaskDetailFailureKind.notFound,
        message: '任务不存在，请返回后重试。',
      );
    }
    return id;
  }

  List<int> _idsOf(List<TaskPerson> people) {
    final List<int> ids = <int>[];
    for (final TaskPerson person in people) {
      final int? id = int.tryParse(person.id);
      if (id == null || id <= 0) {
        throw const TaskDetailFailure(
          TaskDetailFailureKind.validation,
          message: '关联人信息无效，请重新选择。',
          fieldErrors: <TaskDraftField, String>{
            TaskDraftField.assignees: '关联人信息无效，请重新选择。',
          },
        );
      }
      ids.add(id);
    }
    return ids;
  }

  bool _sameIds(List<int>? a, List<int> b) {
    final Set<int> left = <int>{...?a};
    final Set<int> right = b.toSet();
    return left.length == right.length && left.containsAll(right);
  }

  String? _detailOrNull(String value) => value.trim().isEmpty ? null : value;

  String _displayName(String? name, String? username) {
    final String? cleanName = FieldApiMapping.cleanText(name);
    if (cleanName != null) return cleanName;
    return FieldApiMapping.cleanText(username) ?? '未提供姓名';
  }

  TaskDetailFailure _writeFailure(
    Object error, {
    required bool writeSucceeded,
    required String message,
  }) {
    final TaskDetailFailure failure = _failure(error);
    if (!writeSucceeded || failure.partialSaved) return failure;
    return TaskDetailFailure(
      failure.kind,
      message: message,
      fieldErrors: failure.fieldErrors,
      partialSaved: true,
    );
  }

  TaskDetailFailure _failure(Object error) {
    if (error is TaskDetailFailure) return error;
    final AppFailure failure = FieldApiMapping.failure(error);
    final TaskDetailFailureKind kind = switch (failure.kind) {
      FailureKind.unauthorized => TaskDetailFailureKind.unauthenticated,
      FailureKind.forbidden => TaskDetailFailureKind.forbidden,
      FailureKind.notFound => TaskDetailFailureKind.notFound,
      FailureKind.conflict => TaskDetailFailureKind.stateConflict,
      FailureKind.validation => TaskDetailFailureKind.validation,
      FailureKind.timeout => TaskDetailFailureKind.timeout,
      FailureKind.server => TaskDetailFailureKind.serverError,
      _ => TaskDetailFailureKind.unknown,
    };
    final Map<TaskDraftField, String> fields = <TaskDraftField, String>{};
    final Map<String, String> messages = failure.fields.isNotEmpty
        ? failure.fields
        : <String, String>{
            if (failure.fieldName != null)
              failure.fieldName!: failure.fieldUserMessage,
          };
    for (final MapEntry<String, String> entry in messages.entries) {
      final TaskDraftField? field = switch (entry.key) {
        'name' => TaskDraftField.name,
        'detail' => TaskDraftField.detail,
        'startTime' => TaskDraftField.startAt,
        'endTime' => TaskDraftField.deadline,
        'assigneeUserIds' || 'userIds' => TaskDraftField.assignees,
        'initialTagIds' => TaskDraftField.initialTags,
        'customerIds' => TaskDraftField.customers,
        'departmentId' => TaskDraftField.department,
        _ => null,
      };
      if (field != null) fields[field] = entry.value;
    }
    return TaskDetailFailure(
      kind,
      message: failure.fieldUserMessage,
      fieldErrors: fields,
    );
  }
}
