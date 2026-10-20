import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/task/task_failures.dart';
import 'package:pandora_actions/admin/features/task/task_models.dart';
import 'package:pandora_actions/admin/features/task/task_repository.dart';
import 'package:pandora_actions/admin/features/task/task_rules.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

/// 管理端是桌面工作区：给它一个桌面尺寸的视口。
///
/// 默认的 800×600 会把工作区内容（动作区、表单按钮）挤到视口之外，点击落空后
/// 只会打印 `warnIfMissed` 警告而不报错，测试就会变成假通过。
void useDesktopWorkspace(WidgetTester tester) {
  tester.view.physicalSize = const Size(1280, 1600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

/// 点击前先滚动到可见位置：工作区可在纵向滚动，动作区常在首屏之下。
Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
}

/// 有限帧推进（不做「等到没有帧」的等待）。
///
/// 输入框获得焦点后光标会持续闪烁、进度指示也会持续动帧，`pumpAndSettle`
/// 因此可能永远不结束；这里只推进确定的帧数并断言明确状态。
Future<void> pumpFrames(
  WidgetTester tester, {
  int frames = 6,
  Duration step = const Duration(milliseconds: 120),
}) async {
  for (int i = 0; i < frames; i += 1) {
    await tester.pump(step);
  }
}

/// 测试身份：与 `backend--role-permission` 的五个职位一一对应。
const TaskActor adminActor = TaskActor(
  userId: 'u-admin',
  name: '安管理',
  position: TaskPosition.admin,
);
const TaskActor founderActor = TaskActor(
  userId: 'u-founder',
  name: '方创始',
  position: TaskPosition.founder,
);
const TaskActor headActor = TaskActor(
  userId: 'u-head',
  name: '郝老总',
  position: TaskPosition.departmentHead,
);
const TaskActor leadActor = TaskActor(
  userId: 'u-lead',
  name: '汤队长',
  position: TaskPosition.teamLead,
);
const TaskActor staffActor = TaskActor(
  userId: 'u-staff',
  name: '袁员工',
  position: TaskPosition.staff,
);

TaskAssignee member(String id, String name, TaskPosition position) =>
    TaskAssignee(userId: id, name: name, position: position);

/// 视图数据构造器（测试用，不参与生产路径）。
TaskView sampleTask({
  required String id,
  String? name,
  String detail = '',
  String creatorId = 'u-staff',
  String creatorName = '袁员工',
  TaskPosition creatorPosition = TaskPosition.staff,
  TaskStatus status = TaskStatus.ongoing,
  DateTime? startAt,
  DateTime? endAt,
  DateTime? createdAt,
  DateTime? completedAt,
  List<TaskAssignee> relatedUsers = const <TaskAssignee>[],
  bool logicallyDeleted = false,
}) {
  return TaskView(
    id: id,
    name: name ?? '任务 $id',
    detail: detail,
    creatorId: creatorId,
    creatorName: creatorName,
    creatorPosition: creatorPosition,
    startAt: startAt ?? DateTime(2026, 9, 1),
    endAt: endAt ?? DateTime(2026, 9, 10),
    createdAt: createdAt ?? DateTime(2026, 8, 20),
    completedAt: completedAt,
    status: status,
    relatedUsers: relatedUsers,
    logicallyDeleted: logicallyDeleted,
  );
}

/// 测试替身：内存态的应用层实现。
///
/// 只用于测试（`admin_task_page` 等控件测试与控制器测试）；生产默认是
/// [UnavailableAdminTaskRepository] 的显式失败。它复用页面的过滤/排序定义与
/// 权限规则，因此测试断言的是真实口径而不是另写一套。
class FakeAdminTaskRepository implements AdminTaskRepository {
  FakeAdminTaskRepository({
    List<TaskView>? tasks,
    List<TaskAssignee>? members,
    this.actor,
  }) : tasks = <TaskView>[...?tasks],
       members = <TaskAssignee>[...?members];

  final List<TaskView> tasks;
  final List<TaskAssignee> members;
  final TaskActor? actor;

  /// 按操作名注入失败（`list` / `read` / `create` / `update` / `resubmit` /
  /// `terminate` / `review` / `delete` / `members`）。
  final Map<String, Object> failures = <String, Object>{};

  /// 调用记录，用于断言「不重复请求」「保存后才持久化」等行为。
  final List<String> calls = <String>[];

  /// 列表读取请求过的偏移量（判断是否重复请求同一页）。
  final List<int> listOffsets = <int>[];

  /// 最近一次列表查询条件（用于断言关键字按原查询下发，未被页内改写）。
  TaskListQuery? lastQuery;

  /// 非空时所有操作都等待它完成 —— 用于过期响应/销毁后回包的测试。
  Completer<void>? gate;

  /// 写操作的补充说明。
  String? createNotice;

  /// 重新提交后的状态（服务端按创建者当前职位判定，仅最高层免审核）。
  TaskStatus resubmitOutcome = TaskStatus.pendingReview;

  /// 模拟服务端违约：一般编辑也返回状态变化。
  ///
  /// 用于验证页面**不会**把「用通用编辑绕过审核」当作成功（`backend--task` 明确禁止）。
  bool updateReturnsStatusChange = false;

  /// 违约时一般编辑返回的状态。
  TaskStatus updateStatusOverride = TaskStatus.ongoing;

  /// 测试中的任务时间基准。
  DateTime now = DateTime(2026, 9, 1, 9);

  int _seq = 0;

  Future<Object?> _before(
    String operation, {
    bool deferConfirmedWrite = false,
  }) async {
    calls.add(operation);
    final Completer<void>? pending = gate;
    if (pending != null) await pending.future;
    final Object? failure = failures[operation];
    if (failure != null) {
      // 部分写入/写入已确认的失败发生在服务端接受第一阶段之后：先应用状态，
      // 再抛出，才能让控制器用真实基线继续重试。
      final bool deferred =
          deferConfirmedWrite &&
          failure is TaskFailure &&
          (failure.partialSaved || failure.writeConfirmed);
      if (!deferred) throw failure;
    }
    return failure;
  }

  int _indexOf(String taskId) {
    for (int i = 0; i < tasks.length; i += 1) {
      if (tasks[i].id == taskId) return i;
    }
    throw const TaskFailure(TaskFailureCode.notFound, '任务不存在');
  }

  TaskAssignee _personOf(String userId) {
    for (final TaskAssignee person in members) {
      if (person.userId == userId) return person;
    }
    return TaskAssignee(
      userId: userId,
      name: userId,
      position: TaskPosition.staff,
    );
  }

  List<TaskAssignee> _relatedOf(TaskDraft draft) =>
      draft.relatedUserIds.map(_personOf).toList(growable: false);

  List<TaskView> _sorted(Iterable<TaskView> source) =>
      TaskOrdering.sorted(source);

  PageResult<TaskView> _page(List<TaskView> source, int offset, int limit) {
    if (offset >= source.length) {
      return PageResult<TaskView>(
        items: const <TaskView>[],
        hasMore: false,
        total: source.length,
      );
    }
    final int end = math.min(offset + limit, source.length);
    return PageResult<TaskView>(
      items: source.sublist(offset, end),
      hasMore: end < source.length,
      total: source.length,
    );
  }

  @override
  Future<PageResult<TaskView>> listTasks(
    TaskListQuery query, {
    required int offset,
    required int limit,
  }) async {
    await _before('list');
    lastQuery = query;
    listOffsets.add(offset);
    final List<TaskView> filtered = _sorted(
      tasks.where((TaskView t) => !t.logicallyDeleted && query.matches(t)),
    );
    return _page(filtered, offset, limit);
  }

  @override
  Future<TaskView> readTask(String taskId) async {
    await _before('read');
    final TaskView task = tasks[_indexOf(taskId)];
    if (task.logicallyDeleted) {
      throw const TaskFailure(TaskFailureCode.notFound, '任务不存在');
    }
    return task;
  }

  @override
  Future<TaskMutationResult> createTask(TaskDraft draft) async {
    await _before('create');
    final TaskActor creator =
        actor ??
        const TaskActor(
          userId: 'u-unknown',
          name: '未识别',
          position: TaskPosition.staff,
        );
    // 管理员与创始人没有更高职位：创建后直接进行中；其余职位默认待审核。
    final TaskStatus status = creator.position.isAdminOrFounder
        ? TaskStatus.ongoing
        : TaskStatus.pendingReview;
    _seq += 1;
    final TaskView task = TaskView(
      id: 'new-$_seq',
      name: draft.name.trim(),
      detail: draft.detail,
      creatorId: creator.userId,
      creatorName: creator.name,
      creatorPosition: creator.position,
      startAt: draft.startAt,
      endAt: draft.endAt,
      createdAt: now,
      status: status,
      relatedUsers: _relatedOf(draft),
    );
    tasks.add(task);
    return TaskMutationResult(task: task, notice: createNotice);
  }

  @override
  Future<TaskMutationResult> updateTask(String taskId, TaskDraft draft) async {
    final Object? deferredFailure = await _before(
      'update',
      deferConfirmedWrite: true,
    );
    final int index = _indexOf(taskId);
    final TaskView current = tasks[index];
    // partialSaved 表示内容阶段已保存、关联人阶段失败：基线只应用内容，
    // 保留旧关联人，才能验证「下一步只重试关联人」。writeConfirmed 则表示
    // 两个阶段都已发出，只是刷新失败。
    final bool assigneesFailed =
        deferredFailure is TaskFailure && deferredFailure.partialSaved;
    final TaskView next = current.copyWith(
      name: draft.name.trim(),
      detail: draft.detail,
      startAt: draft.startAt,
      endAt: draft.endAt,
      relatedUsers: assigneesFailed ? current.relatedUsers : _relatedOf(draft),
      status: updateReturnsStatusChange ? updateStatusOverride : current.status,
    );
    tasks[index] = next;
    if (deferredFailure != null) throw deferredFailure;
    return TaskMutationResult(task: next);
  }

  @override
  Future<TaskMutationResult> replaceAssignees(
    String taskId,
    List<String> relatedUserIds,
  ) async {
    await _before('assignees');
    final int index = _indexOf(taskId);
    final TaskView current = tasks[index];
    final TaskView next = current.copyWith(
      relatedUsers: relatedUserIds.map(_personOf).toList(growable: false),
    );
    tasks[index] = next;
    return TaskMutationResult(task: next);
  }

  @override
  Future<TaskMutationResult> resubmitTask(
    String taskId,
    TaskDraft draft,
  ) async {
    final Object? deferredFailure = await _before(
      'resubmit',
      deferConfirmedWrite: true,
    );
    final int index = _indexOf(taskId);
    final TaskView current = tasks[index];
    final bool assigneesFailed =
        deferredFailure is TaskFailure && deferredFailure.partialSaved;
    final TaskView next = current.copyWith(
      name: draft.name.trim(),
      detail: draft.detail,
      startAt: draft.startAt,
      endAt: draft.endAt,
      relatedUsers: assigneesFailed ? current.relatedUsers : _relatedOf(draft),
      status: resubmitOutcome,
    );
    tasks[index] = next;
    if (deferredFailure != null) throw deferredFailure;
    return TaskMutationResult(task: next);
  }

  @override
  Future<TaskMutationResult> terminateTask(String taskId) async {
    await _before('terminate');
    final int index = _indexOf(taskId);
    final TaskView current = tasks[index];
    if (current.status != TaskStatus.ongoing) {
      throw const TaskFailure(TaskFailureCode.stateConflict, '只有进行中的任务可以终止。');
    }
    final TaskActor? operator = actor;
    if (operator == null || current.creatorId != operator.userId) {
      throw const TaskFailure(TaskFailureCode.forbidden, '只有任务创建者可以终止进行中的任务。');
    }
    final TaskView next = current.copyWith(
      status: TaskStatus.closed,
      completedAt: now,
    );
    tasks[index] = next;
    return TaskMutationResult(task: next);
  }

  @override
  Future<TaskMutationResult> reviewTask(
    String taskId,
    TaskReviewDecision decision,
  ) async {
    await _before('review');
    final int index = _indexOf(taskId);
    final TaskView current = tasks[index];
    if (current.status != TaskStatus.pendingReview) {
      throw const TaskFailure(
        TaskFailureCode.stateConflict,
        '任务已离开待审核状态，本次审核未生效。',
      );
    }
    final TaskActor? reviewer = actor;
    if (reviewer == null ||
        !reviewer.position.isStrictlyHigherThan(current.creatorPosition)) {
      throw const TaskFailure(TaskFailureCode.forbidden, '审核需要严格高于创建者的职位。');
    }
    final TaskView next = current.copyWith(status: decision.outcome);
    tasks[index] = next;
    return TaskMutationResult(task: next);
  }

  @override
  Future<void> deleteTask(String taskId) async {
    await _before('delete');
    final int index = _indexOf(taskId);
    tasks[index] = tasks[index].copyWith(logicallyDeleted: true);
  }

  @override
  Future<List<TaskAssignee>> listAssignableMembers() async {
    await _before('members');
    return List<TaskAssignee>.unmodifiable(members);
  }
}
