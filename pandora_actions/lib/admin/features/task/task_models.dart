import 'package:flutter/foundation.dart';
import 'package:pandora_actions/core/task/task_text_limits.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

/// 任务来源 —— 相对当前用户的判定，**不是**任务的存储字段。
///
/// 由「创建者是谁」与「当前用户是谁」两个事实派生：他人派发给该用户的为
/// 「公司」，该用户自己创建的为「个人」。同一条任务对不同的人可以是不同来源
/// （上级派发给下级的任务，对下级是公司、对上级本人是个人），因此它不能被
/// 存成任务的一列，也不能由「是在哪一端创建的」决定。
enum TaskSource {
  company('公司'),
  personal('个人');

  const TaskSource(this.label);

  final String label;

  /// 两端一致的来源判定：只看创建者与查看者。
  static TaskSource derive({
    required String creatorId,
    required String viewerId,
  }) => creatorId == viewerId ? TaskSource.personal : TaskSource.company;
}

/// 职位层级 —— `backend--role-permission`：管理员 = 创始人 > 部门老总 > 团队长 > 员工。
enum TaskPosition {
  admin('管理员', 4),
  founder('创始人', 4),
  departmentHead('部门老总', 3),
  teamLead('团队长', 2),
  staff('员工', 1);

  const TaskPosition(this.label, this.rank);

  final String label;

  /// 层级序数。管理员与创始人同级（不互为下级，也不能互相审核）。
  final int rank;

  /// 严格高于 [other] —— 审核资格的唯一依据。
  bool isStrictlyHigherThan(TaskPosition other) => rank > other.rank;

  /// 同级（例如管理员与创始人）。
  bool isSameLevelAs(TaskPosition other) => rank == other.rank;

  /// 自己或下级 —— `hie` 准则的比较。
  bool isSelfOrSubordinateRelation(TaskPosition actor) => rank <= actor.rank;

  bool get isAdminOrFounder => this == admin || this == founder;

  /// 管理端准入：管理员、创始人、部门老总、团队长；员工被服务端拒绝。
  bool get hasAdminEndAdmission => this != staff;

  /// 宽松解析服务端职位名（中文标签或既有英文名）；无法识别返回 null。
  static TaskPosition? tryParse(Object? raw) {
    if (raw is TaskPosition) return raw;
    if (raw == null) return null;
    final text = raw.toString().trim();
    if (text.isEmpty) return null;
    for (final position in TaskPosition.values) {
      if (position.label == text || position.name == text) return position;
    }
    final normalized = text.replaceAll(RegExp(r'[\s_\-]'), '').toLowerCase();
    switch (normalized) {
      case 'admin':
      case 'administrator':
      case '管理员':
        return TaskPosition.admin;
      case 'founder':
      case '创始人':
        return TaskPosition.founder;
      case 'depthead':
      case 'departmenthead':
      case '部门老总':
        return TaskPosition.departmentHead;
      case 'teamlead':
      case 'teamleader':
      case '团队长':
        return TaskPosition.teamLead;
      case 'staff':
      case 'employee':
      case '员工':
        return TaskPosition.staff;
      default:
        return null;
    }
  }
}

/// 任务相关的人（当前操作者或关联人）。
///
/// [TaskActor] / [TaskAssignee] 是同一记录形状的两个别名，避免为「操作者」与
/// 「关联人」各写一份重复值类型。这里不是鉴权 API，也不是用户 DTO。
@immutable
class TaskPerson {
  const TaskPerson({
    required this.userId,
    required this.name,
    required this.position,
  });

  final String userId;
  final String name;
  final TaskPosition position;

  @override
  bool operator ==(Object other) =>
      other is TaskPerson &&
      other.userId == userId &&
      other.name == name &&
      other.position == position;

  @override
  int get hashCode => Object.hash(userId, name, position);

  @override
  String toString() => 'TaskPerson($userId, ${position.name})';
}

/// 当前操作者。
typedef TaskActor = TaskPerson;

/// 与任务关联的人。
typedef TaskAssignee = TaskPerson;

const Object _unset = Object();

/// 任务的关键内容 —— 变更后需要重新判定审核的字段集合。
///
/// `backend--task`：名称、详情或起止时间变更时，已通过任务重新执行一次提交
/// 判定；关联人变化只更新关系，不触发重判，也不改变任务状态（Q-89、
/// `backend--task-user`）。因此关联人**不在**本类型内，另按「任何编辑改动」
/// 比较。
@immutable
class TaskKeyContent {
  const TaskKeyContent({
    required this.name,
    required this.detail,
    required this.startAt,
    required this.endAt,
  });

  final String name;
  final String detail;
  final DateTime startAt;
  final DateTime endAt;

  bool sameAs(TaskKeyContent other) =>
      name == other.name &&
      detail == other.detail &&
      startAt == other.startAt &&
      endAt == other.endAt;
}

/// 任务视图数据。
///
/// 这是页面自己的应用层视图数据，**不是 API DTO**：不含序列化、不映射端点。
/// 真实适配层负责把服务端返回的字段填进本类型。
@immutable
class TaskView {
  const TaskView({
    required this.id,
    required this.name,
    required this.creatorId,
    required this.creatorName,
    required this.creatorPosition,
    required this.startAt,
    required this.endAt,
    required this.createdAt,
    required this.status,
    this.detail = '',
    this.completedAt,
    this.relatedUsers = const <TaskAssignee>[],
    this.logicallyDeleted = false,
  });

  final String id;
  final String name;
  final String detail;
  final String creatorId;
  final String creatorName;
  final TaskPosition creatorPosition;
  final DateTime startAt;
  final DateTime endAt;

  /// 由进行中终止为已关闭的时刻；审核驳回不写完成时间。
  final DateTime? completedAt;
  final DateTime createdAt;
  final TaskStatus status;
  final List<TaskAssignee> relatedUsers;

  /// 逻辑删除标记：删除不移除存储记录。
  final bool logicallyDeleted;

  /// 该任务对 [viewerId] 的来源判定（工单两端一致）。
  TaskSource sourceFor(String viewerId) =>
      TaskSource.derive(creatorId: creatorId, viewerId: viewerId);

  /// 仅名称、详情与起止时间；关联人变化不是关键内容变更。
  TaskKeyContent get keyContent => TaskKeyContent(
    name: name,
    detail: detail,
    startAt: startAt,
    endAt: endAt,
  );

  bool isRelatedTo(String userId) =>
      creatorId == userId ||
      relatedUsers.any((TaskAssignee u) => u.userId == userId);

  bool get isClosed => status == TaskStatus.closed;

  bool get isExecuting => status == TaskStatus.ongoing;

  TaskView copyWith({
    String? id,
    String? name,
    String? detail,
    String? creatorId,
    String? creatorName,
    TaskPosition? creatorPosition,
    DateTime? startAt,
    DateTime? endAt,
    Object? completedAt = _unset,
    DateTime? createdAt,
    TaskStatus? status,
    List<TaskAssignee>? relatedUsers,
    bool? logicallyDeleted,
  }) {
    return TaskView(
      id: id ?? this.id,
      name: name ?? this.name,
      detail: detail ?? this.detail,
      creatorId: creatorId ?? this.creatorId,
      creatorName: creatorName ?? this.creatorName,
      creatorPosition: creatorPosition ?? this.creatorPosition,
      startAt: startAt ?? this.startAt,
      endAt: endAt ?? this.endAt,
      completedAt: identical(completedAt, _unset)
          ? this.completedAt
          : completedAt as DateTime?,
      createdAt: createdAt ?? this.createdAt,
      status: status ?? this.status,
      relatedUsers: relatedUsers ?? this.relatedUsers,
      logicallyDeleted: logicallyDeleted ?? this.logicallyDeleted,
    );
  }

  @override
  String toString() => 'TaskView($id, $name, ${status.name})';
}

/// 任务表单字段 —— 校验失败时用于定位到具体字段。
enum TaskFormField { name, detail, startAt, endAt, relatedUsers }

String taskFormFieldLabel(TaskFormField field) {
  switch (field) {
    case TaskFormField.name:
      return '任务名称';
    case TaskFormField.detail:
      return '任务详情';
    case TaskFormField.startAt:
      return '开始时间';
    case TaskFormField.endAt:
      return '截止时间';
    case TaskFormField.relatedUsers:
      return '关联人';
  }
}

/// 表单校验结果：失败必须给出文字并定位字段，不只表现为边框变色。
@immutable
class TaskDraftValidation {
  const TaskDraftValidation(this.errors);

  static const TaskDraftValidation valid = TaskDraftValidation(
    <TaskFormField, String>{},
  );

  final Map<TaskFormField, String> errors;

  bool get isValid => errors.isEmpty;

  String? errorOf(TaskFormField field) => errors[field];

  /// 首个失败字段（提交时聚焦它）。
  TaskFormField? get firstInvalidField => errors.isEmpty
      ? null
      : TaskFormField.values.firstWhere(errors.containsKey);
}

/// 任务表单模型。
///
/// **没有 status 字段** —— 结构上就无法「用通用编辑绕过审核」：状态只由
/// 服务端的审核动作决定，页面从不提交状态。
@immutable
class TaskDraft {
  const TaskDraft({
    required this.name,
    required this.startAt,
    required this.endAt,
    this.detail = '',
    this.relatedUserIds = const <String>[],
  });

  /// 新建表单的默认值：日期取当天（表单默认值，不是任务数据）。
  factory TaskDraft.createDefault(DateTime today) {
    final DateTime date = AppDate.dateOnly(today);
    return TaskDraft(name: '', startAt: date, endAt: date);
  }

  /// 由既有任务生成编辑初值：保留原始时刻，未改动时不会被判成编辑改动。
  factory TaskDraft.fromTask(TaskView task) => TaskDraft(
    name: task.name,
    detail: task.detail,
    startAt: task.startAt,
    endAt: task.endAt,
    relatedUserIds: task.relatedUsers
        .map((TaskAssignee u) => u.userId)
        .toList(growable: false),
  );

  final String name;
  final String detail;
  final DateTime startAt;
  final DateTime endAt;
  final List<String> relatedUserIds;

  String get trimmedName => name.trim();

  /// 仅名称、详情与起止时间；关联人变化另由 [hasAnyChangesComparedTo] 覆盖。
  TaskKeyContent get keyContent => TaskKeyContent(
    name: trimmedName,
    detail: detail,
    startAt: startAt,
    endAt: endAt,
  );

  /// 名称、详情或起止时间是否变化 —— 只有这些字段触发已通过任务重审。
  bool hasKeyContentChangesComparedTo(TaskView task) =>
      !keyContent.sameAs(task.keyContent);

  /// 本次编辑是否有任何已持久化字段变化（含关联人）。
  ///
  /// 「只改关联人」也是有效保存，但不能被当成「没有需要保存的修改」，也不能
  /// 触发重新提交或改变任务状态（Q-89）。关联人按集合比较，只改顺序不算变化。
  bool hasAnyChangesComparedTo(TaskView task) {
    if (hasKeyContentChangesComparedTo(task)) return true;
    final Set<String> original = task.relatedUsers
        .map((TaskAssignee person) => person.userId)
        .toSet();
    final Set<String> current = relatedUserIds.toSet();
    return original.length != current.length || !original.containsAll(current);
  }

  /// 是否只改了关联人：只替换关系，不重写内容、不触发重审。
  bool hasOnlyAssigneeChangesComparedTo(TaskView task) =>
      !hasKeyContentChangesComparedTo(task) && hasAnyChangesComparedTo(task);

  /// 未保存编辑指纹：刷新时据此判断「本地是否有改动」。
  String get fingerprint => <String>[
    trimmedName,
    detail,
    startAt.toIso8601String(),
    endAt.toIso8601String(),
    (relatedUserIds.toList()..sort()).join(','),
  ].join('|');

  TaskDraft copyWith({
    String? name,
    String? detail,
    DateTime? startAt,
    DateTime? endAt,
    List<String>? relatedUserIds,
  }) {
    return TaskDraft(
      name: name ?? this.name,
      detail: detail ?? this.detail,
      startAt: startAt ?? this.startAt,
      endAt: endAt ?? this.endAt,
      relatedUserIds: relatedUserIds ?? this.relatedUserIds,
    );
  }

  /// 校验：必填、起止时间合法、关联人落在可选范围内（给出范围时）。
  TaskDraftValidation validate({List<TaskAssignee>? knownMembers}) {
    final Map<TaskFormField, String> errors = <TaskFormField, String>{};
    if (trimmedName.isEmpty) {
      errors[TaskFormField.name] = '任务名称不能为空。';
    }
    final String? nameOverflow = TaskTextLimits.nameOverflowError(name);
    if (nameOverflow != null) {
      errors[TaskFormField.name] = nameOverflow;
    }
    final String? detailOverflow = TaskTextLimits.detailOverflowError(detail);
    if (detailOverflow != null) {
      errors[TaskFormField.detail] = detailOverflow;
    }
    if (endAt.isBefore(startAt)) {
      errors[TaskFormField.endAt] = '截止时间不能早于开始时间。';
    }
    if (knownMembers != null && knownMembers.isNotEmpty) {
      final Set<String> allowed = knownMembers
          .map((TaskAssignee u) => u.userId)
          .toSet();
      final Iterable<String> unknown = relatedUserIds.where(
        (String id) => !allowed.contains(id),
      );
      if (unknown.isNotEmpty) {
        errors[TaskFormField.relatedUsers] =
            '以下关联人当前不可选（${unknown.join('、')}），请重新选择。';
      }
    }
    if (errors.isEmpty) return TaskDraftValidation.valid;
    return TaskDraftValidation(errors);
  }

  @override
  String toString() => 'TaskDraft($trimmedName)';
}

/// 任务列表的状态筛选边界。
///
/// 过滤先于排序：排序不参与过滤判定，也不因此把未包含的状态纳入集合。
enum TaskStatusFilter {
  all('全部', null),
  pendingReview('待审核', TaskStatus.pendingReview),
  rejected('已驳回', TaskStatus.rejected),
  ongoing('进行中', TaskStatus.ongoing),
  closed('已关闭', TaskStatus.closed);

  const TaskStatusFilter(this.label, this.status);

  final String label;

  /// `null` 表示不按状态收窄（管理端显式选择的「全部」）。
  final TaskStatus? status;

  bool matches(TaskView task) => status == null || task.status == status;
}

/// 任务列表查询条件（应用层查询定义，不是请求 DTO）。
///
/// [matches] 与后端 `keyword` 过滤同口径：状态为 AND；关键字去除首尾空白后
/// 仅对任务名称、详情做字面且大小写不敏感的 OR 匹配，不含创建者姓名。
/// 真实适配层把同一条件翻译成服务端查询参数，测试替身直接复用它，因此两端
/// 不会出现两套过滤口径。
@immutable
class TaskListQuery {
  const TaskListQuery({this.status = TaskStatusFilter.all, this.keyword = ''});

  final TaskStatusFilter status;
  final String keyword;

  String get normalizedKeyword => keyword.trim();

  bool get isEmptyQuery =>
      status == TaskStatusFilter.all && normalizedKeyword.isEmpty;

  /// 查询指纹：同一指纹 = 同一数据源 + 同一条件（刷新与分页据此复用）。
  String get fingerprint => '${status.name}|$normalizedKeyword';

  bool matches(TaskView task) {
    if (!status.matches(task)) return false;
    final String keyword = normalizedKeyword.toLowerCase();
    if (keyword.isEmpty) return true;
    return task.name.toLowerCase().contains(keyword) ||
        task.detail.toLowerCase().contains(keyword);
  }

  TaskListQuery copyWith({TaskStatusFilter? status, String? keyword}) =>
      TaskListQuery(
        status: status ?? this.status,
        keyword: keyword ?? this.keyword,
      );

  @override
  bool operator ==(Object other) =>
      other is TaskListQuery &&
      other.status == status &&
      other.normalizedKeyword == normalizedKeyword;

  @override
  int get hashCode => Object.hash(status, normalizedKeyword);

  @override
  String toString() => 'TaskListQuery($fingerprint)';
}

/// 审核动作：接受或驳回（待审核任务上的原子状态转换）。
enum TaskReviewDecision {
  accept('接受', TaskStatus.ongoing),
  reject('驳回', TaskStatus.rejected);

  const TaskReviewDecision(this.label, this.outcome);

  final String label;

  /// 该动作的目标状态。
  final TaskStatus outcome;
}

/// 写操作结果：以服务端返回的真实任务为准，[notice] 只作补充说明。
@immutable
class TaskMutationResult {
  const TaskMutationResult({required this.task, this.notice});

  final TaskView task;
  final String? notice;
}
