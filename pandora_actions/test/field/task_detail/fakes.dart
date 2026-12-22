// 任务详情测试用的**显式测试替身**。
//
// 它们只存在于 test/ 下：生产代码里没有、也不允许有「测试用回退路径」。
// 替身按 backend--task 的状态机返回新视图，使测试能断言「页面据服务端结果呈现」，
// 而不是断言页面自己猜出来的状态。

import 'dart:async';

import 'package:pandora_actions/core/ui/task_status.dart';
import 'package:pandora_actions/field/features/annotations/annotation_repository.dart';
import 'package:pandora_actions/field/features/customer/customer_models.dart';
import 'package:pandora_actions/field/features/customer/customer_repository.dart';
import 'package:pandora_actions/field/features/task_detail/task_detail_models.dart';
import 'package:pandora_actions/field/features/task_detail/task_detail_repository.dart';
import 'package:pandora_actions/core/people_lookup/people_lookup_repository.dart';

/// 构造一个可读的任务视图，测试按需覆写字段。
TaskDetailView buildView({
  String id = 't1',
  String name = '整理季度任务台账',
  TaskStatus status = TaskStatus.ongoing,
  String detail = '把本季度所有任务的起止时间与关联人核对一遍。',
  DateTime? startAt,
  DateTime? deadline,
  DateTime? completedAt,
  TaskPerson? creator,
  TaskPerson? responsible,
  int departmentId = 10,
  List<TaskPerson>? assignees,
  TaskViewerRole viewerRole = TaskViewerRole.responsible,
  bool allDay = false,
}) {
  return TaskDetailView(
    id: id,
    name: name,
    status: status,
    detail: detail,
    startAt: startAt ?? DateTime(2026, 9, 1),
    deadline: deadline ?? DateTime(2026, 9, 15),
    completedAt: completedAt,
    creator: creator ?? const TaskPerson(id: 'u1', name: '张一'),
    responsible: responsible ?? const TaskPerson(id: 'u1', name: '张一'),
    departmentId: departmentId,
    assignees:
        assignees ??
        const <TaskPerson>[
          TaskPerson(id: 'u2', name: '李二'),
          TaskPerson(id: 'u3', name: '王三'),
        ],
    viewerRole: viewerRole,
    allDay: allDay,
  );
}

/// 任务详情端口替身。
class FakeTaskDetailRepository
    implements TaskDetailRepository, TaskCreationContextRepository {
  FakeTaskDetailRepository({required this.view});

  TaskCreationContext creationContext = const TaskCreationContext(
    chooseDepartment: false,
    departmentId: 10,
    departments: {10: '研发部'},
  );
  int creationContextLoads = 0;
  TaskDetailFailure? creationContextFailure;
  Completer<void>? creationContextGate;

  @override
  Future<TaskCreationContext> loadCreationContext() async {
    creationContextLoads++;
    final gate = creationContextGate;
    if (gate != null) await gate.future;
    final failure = creationContextFailure;
    if (failure != null) throw failure;
    return creationContext;
  }

  TaskDetailView view;

  /// 已发生的调用名（`load` / `accept` / `reject` / `resubmit` / `terminate`）。
  final List<String> calls = <String>[];

  int loadCount = 0;

  /// 读取要抛出的失败（设置后每次读取都失败；测试可随时清除以模拟恢复）。
  TaskDetailFailure? failLoad;

  /// 各写动作要抛出的失败。
  final Map<String, TaskDetailFailure> failAction =
      <String, TaskDetailFailure>{};

  /// 这些动作先写入服务端状态、再抛出对应失败，用于验证部分提交后的基线刷新
  /// 与「只重试剩余阶段」。未列出的动作在写入前抛出。
  final Set<String> partialAfterWrite = <String>{};

  /// 重新提交时服务端给出的新状态：默认需要审核（待审核）；
  /// 设为 [TaskStatus.ongoing] 可模拟创建者当前为管理员或创始人的免审核结果。
  TaskStatus resubmitStatus = TaskStatus.pendingReview;

  /// 仅改关联人保存时服务端给出的新状态；null 表示保持当前状态。
  TaskStatus? assigneeStatus;

  /// 终止时记录的完成时间。
  DateTime completionTime = DateTime(2026, 9, 20);
  TaskStatus terminateStatus = TaskStatus.toBeClosed;

  /// 非空时读取会等待它，用于超时/可见性/过期响应测试。
  Completer<void>? loadGate;

  /// 非空时写动作会等待它，用于「提交中」状态测试。
  Completer<void>? actionGate;

  TaskDetailDraft? lastDraft;

  @override
  Future<TaskDetailView> loadTask(String taskId) async {
    loadCount++;
    calls.add('load');
    final Completer<void>? gate = loadGate;
    if (gate != null) await gate.future;
    final TaskDetailFailure? failure = failLoad;
    if (failure != null) throw failure;
    return view;
  }

  @override
  Future<TaskDetailView> acceptTask(String taskId) async {
    calls.add('accept');
    final Completer<void>? gate = actionGate;
    if (gate != null) await gate.future;
    final TaskDetailFailure? failure = failAction['accept'];
    if (failure != null) throw failure;
    view = view.status == TaskStatus.toBeClosed
        ? view.copyWith(status: TaskStatus.closed, completedAt: completionTime)
        : view.copyWith(status: TaskStatus.ongoing, clearCompletedAt: true);
    return view;
  }

  @override
  Future<TaskDetailView> rejectTask(String taskId) async {
    calls.add('reject');
    final Completer<void>? gate = actionGate;
    if (gate != null) await gate.future;
    final TaskDetailFailure? failure = failAction['reject'];
    if (failure != null) throw failure;
    // 驳回不记录完成时间。
    view = view.copyWith(
      status: view.status == TaskStatus.toBeClosed
          ? TaskStatus.ongoing
          : TaskStatus.rejected,
      clearCompletedAt: true,
    );
    return view;
  }

  @override
  Future<TaskDetailView> resubmitTask(
    String taskId,
    TaskDetailDraft draft,
  ) async {
    calls.add('resubmit');
    lastDraft = draft;
    final Completer<void>? gate = actionGate;
    if (gate != null) await gate.future;
    final TaskDetailFailure? failure = failAction['resubmit'];
    final bool partial =
        failure != null && partialAfterWrite.contains('resubmit');
    if (failure != null && !partial) throw failure;
    view = view.copyWith(
      name: draft.name.trim(),
      detail: draft.detail,
      startAt: draft.startAt,
      deadline: draft.deadline,
      // 内容端点不携带关联人；只有整体成功（适配器已走完第二段）才把
      // 关联人也视为已保存。部分写入时保留旧关联人。
      assignees: partial ? view.assignees : draft.assignees,
      status: resubmitStatus,
      clearCompletedAt: true,
      allDay: draft.allDay,
    );
    if (partial) throw failure;
    return view;
  }

  @override
  Future<TaskDetailView> createTask(TaskDetailDraft draft) async {
    calls.add('create');
    lastDraft = draft;
    final Completer<void>? gate = actionGate;
    if (gate != null) await gate.future;
    final TaskDetailFailure? failure = failAction['create'];
    if (failure != null) throw failure;
    view = view.copyWith(
      name: draft.name.trim(),
      departmentId: draft.departmentId,
      detail: draft.detail,
      startAt: draft.startAt,
      deadline: draft.deadline,
      assignees: draft.assignees,
      allDay: draft.allDay,
    );
    return view;
  }

  @override
  Future<TaskDetailView> editTask(String taskId, TaskDetailDraft draft) async {
    calls.add('edit');
    lastDraft = draft;
    final Completer<void>? gate = actionGate;
    if (gate != null) await gate.future;
    final TaskDetailFailure? failure = failAction['edit'];
    final bool partial = failure != null && partialAfterWrite.contains('edit');
    if (failure != null && !partial) throw failure;
    view = view.copyWith(
      name: draft.name.trim(),
      detail: draft.detail,
      startAt: draft.startAt,
      deadline: draft.deadline,
      assignees: partial ? view.assignees : draft.assignees,
      allDay: draft.allDay,
    );
    if (partial) throw failure;
    return view;
  }

  @override
  Future<TaskDetailView> replaceAssignees(
    String taskId,
    List<TaskPerson> assignees,
  ) async {
    calls.add('assignees');
    final Completer<void>? gate = actionGate;
    if (gate != null) await gate.future;
    final TaskDetailFailure? failure = failAction['assignees'];
    final bool partial =
        failure != null && partialAfterWrite.contains('assignees');
    if (failure != null && !partial) throw failure;
    view = view.copyWith(
      assignees: assignees,
      status: assigneeStatus ?? view.status,
    );
    if (partial) throw failure;
    return view;
  }

  @override
  Future<TaskDetailView> terminateTask(String taskId) async {
    calls.add('terminate');
    final Completer<void>? gate = actionGate;
    if (gate != null) await gate.future;
    final TaskDetailFailure? failure = failAction['terminate'];
    if (failure != null) throw failure;
    view = view.copyWith(
      status: terminateStatus,
      clearCompletedAt: terminateStatus != TaskStatus.closed,
      completedAt: terminateStatus == TaskStatus.closed ? completionTime : null,
    );
    return view;
  }
}

/// 任务创建页测试用的共享标签目录。
const List<TagLabel> fakeTagCatalog = <TagLabel>[
  TagLabel(1, '重要', '#FF0000'),
  TagLabel(2, '设计', '#00AA00'),
];

/// 标签目录替身：只实现读取；创建页不应调用其他标签写入口。
class FakeAnnotationRepository implements AnnotationRepository {
  List<TagLabel> catalog = fakeTagCatalog;
  Object? tagsFailure;

  /// 非空时按页返回显式目录，用于分页/异常页测试；缺省按 [catalog] 单页返回。
  List<AnnotationPage<TagLabel>>? pages;

  /// 实际请求过的页号，用于断言没有静默截断或无限翻页。
  final List<int> requestedPages = <int>[];

  @override
  Future<AnnotationPage<TagLabel>> tags(int page) async {
    requestedPages.add(page);
    final Object? failure = tagsFailure;
    if (failure != null) throw failure;
    final List<AnnotationPage<TagLabel>>? explicit = pages;
    if (explicit != null) {
      if (page < 0 || page >= explicit.length) {
        return const AnnotationPage<TagLabel>(<TagLabel>[], true);
      }
      return explicit[page];
    }
    if (page > 0) return const AnnotationPage<TagLabel>(<TagLabel>[], true);
    return AnnotationPage<TagLabel>(catalog, true);
  }

  @override
  Future<AnnotationPage<TargetComment>> comments(
    AnnotationTarget type,
    int id,
    int page,
  ) => throw UnimplementedError();

  @override
  Future<TargetComment> publish(AnnotationTarget type, int id, String body) =>
      throw UnimplementedError();

  @override
  Future<List<TagLabel>> selected(AnnotationTarget type, int id) =>
      throw UnimplementedError();

  @override
  Future<bool> editable(AnnotationTarget type, int id) =>
      throw UnimplementedError();

  @override
  Future<List<TagLabel>> mark(
    AnnotationTarget type,
    int id,
    int tag,
    bool add,
  ) => throw UnimplementedError();

  @override
  Future<TagLabel> saveTag(int? id, String name, String hex) =>
      throw UnimplementedError();

  @override
  Future<void> deleteTag(int id) => throw UnimplementedError();
}

/// 创建前客户候选替身：支持分页、失败、搜索与并发页闸门。
class FakeCustomerCandidates implements CustomerRepository {
  FakeCustomerCandidates({List<CustomerView>? customers})
    : customers =
          customers ??
          const <CustomerView>[
            CustomerView(id: 4, name: '星河科技', type: CustomerType.enterprise),
            CustomerView(id: 5, name: '林记', type: CustomerType.personal),
          ];

  List<CustomerView> customers;
  bool fail = false;
  bool failNextPage = false;
  Completer<void>? pageGate;
  final List<String> requestedKeywords = <String>[];
  final List<int> requestedPages = <int>[];

  @override
  Future<CustomerPage<CustomerView>> listTaskCreateCandidates({
    required String keyword,
    required int page,
    required int size,
  }) async {
    requestedKeywords.add(keyword);
    requestedPages.add(page);
    if (fail) throw StateError('candidate unavailable');
    if (page == 1 && failNextPage) {
      failNextPage = false;
      throw StateError('candidate page unavailable');
    }
    if (page == 1) await pageGate?.future;
    final filtered = customers
        .where((customer) => customer.name.contains(keyword))
        .toList(growable: false);
    return CustomerPage<CustomerView>(
      items: filtered.skip(page * size).take(size).toList(growable: false),
      page: page,
      size: size,
      total: filtered.length,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// 人员目录替身。
class FakeAssigneeDirectory implements PeopleLookupRepository {
  List<TaskPerson> people = const <TaskPerson>[
    TaskPerson(id: 'u2', name: '李二'),
    TaskPerson(id: 'u4', name: '赵四'),
  ];
  TaskDetailFailure? failure;
  final List<String> queries = <String>[];

  @override
  void invalidate() {}

  @override
  Future<List<PeopleLookupRow>> load(
    PeopleLookupLocation location, {
    required String keyword,
    required PeopleLookupScope scope,
  }) async {
    queries.add(keyword);
    final error = failure;
    if (error != null) throw error;
    final query = keyword.trim();
    return [
      for (final person in people)
        if (scope.allows(person.id) &&
            (query.isEmpty || person.name.contains(query)))
          PeopleLookupRow.person(
            LookupPerson(
              id: person.id,
              name: person.name,
              username: '',
              position: '员工',
            ),
          ),
    ];
  }
}
