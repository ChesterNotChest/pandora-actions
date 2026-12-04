import 'package:flutter/foundation.dart';

import 'package:pandora_actions/core/task/task_text_limits.dart';
import 'package:pandora_actions/core/ui/task_status.dart';

import '../annotations/annotation_repository.dart';

// 任务详情页的**应用层视图模型**。
//
// 这里不是 API DTO，也不参与序列化：由生产入口注入的真实适配器
// 负责把服务端返回翻译成这些视图数据。页面只消费本文件的类型，不猜端点、
// 不手写请求体，也不因为适配器缺失而返回一份「看起来正常」的假任务。

/// 关联人（任务—用户关系的一端）。
///
/// 只承载展示需要的 id 与姓名：任务详情不呈现职称、电话号码等本页范围外的字段，
/// 也不把「关联人」与任务负责人混为一谈（见 `backend--task-user`）。
@immutable
class TaskPerson {
  const TaskPerson({required this.id, required this.name});

  final String id;
  final String name;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TaskPerson && other.id == id && other.name == name;

  @override
  int get hashCode => Object.hash(id, name);

  @override
  String toString() => 'TaskPerson($id, $name)';
}

/// 查看者相对当前任务负责人与审核资格的事实。
///
/// 严格上级的判定由服务端职位层级给出（`backend--role-permission`）；页面据此
/// 决定是否提供审核动作，但**服务端始终是授权的最终判定方**：即使页面给出了
/// 动作，服务端仍可能返回 `FORBIDDEN`/`STATE_CONFLICT`，页面如实呈现该失败。
enum TaskViewerRole {
  /// 查看者就是当前任务负责人。
  responsible,

  /// 服务端 `reviewEligible` 投影为 true；只用于审核动作入口，不是授权。
  strictSuperior,

  /// 其他（含同级、下级、无关人员）。
  other,
}

/// 详情页可执行的任务动作。
///
/// 一般编辑保存内容与关联人，不直接改写状态。已通过任务在内容、关联人或标签
/// 变化后是否回到待审核仍由服务端判定。关闭后的任务不提供编辑。
enum TaskDetailAction {
  /// 一般编辑：待审核与进行中的负责人；已驳回任务仅改关联人时复用同一
  /// 保存语义（入口仍是 [editAndResubmit]）。
  edit,

  /// 审核接受：待审核 → 进行中（严格上级）。
  accept,

  /// 审核驳回：待审核 → 已驳回（严格上级）。
  reject,

  /// 修改并重新提交（已驳回负责人的入口）。
  ///
  /// 只有关键内容（名称、详情、起止时间）变化才重新提交；仅关联人变化按
  /// 一般编辑保存，不会隐式重新提交。
  editAndResubmit,

  /// 终止（既有标记完成动作）：进行中 → 待验收（负责人申请）。
  terminate,
}

/// 详情页读取到的任务事实。
@immutable
class TaskDetailView {
  const TaskDetailView({
    required this.id,
    required this.name,
    required this.status,
    required this.detail,
    required this.startAt,
    required this.deadline,
    required this.creator,
    required this.assignees,
    required this.viewerRole,
    this.responsible,
    this.departmentId,
    this.completedAt,
    this.tagColorHex,
    this.allDay = false,
    this.handover,
  });

  final String id;
  final TaskHandover? handover;
  final String? tagColorHex;
  final String name;

  /// 是否全天任务。为 true 时起止时刻已由服务端按业务日归整覆盖整天，
  /// 详情时间区只显示日期；完成时间仍是真实时刻，不受影响。
  final bool allDay;

  /// 真实五状态之一 —— 进度区域直接显示它，不换算百分比。
  final TaskStatus status;

  /// 详情原文。空表示确实没有填写，页面显示「未填写」，不编造内容。
  final String detail;

  final DateTime startAt;

  /// 结束时间（截止时间）。
  final DateTime deadline;

  /// 完成时间：只有验收审批通过后才记录；驳回不记录完成时间。
  final DateTime? completedAt;

  final TaskPerson creator;

  /// 当前负责人；与历史创建人、普通关联人分别展示。
  final TaskPerson? responsible;
  final int? departmentId;

  /// 关联人（多对多，按数据源给定顺序呈现，页面不重排）。
  final List<TaskPerson> assignees;

  final TaskViewerRole viewerRole;

  bool get isResponsible => viewerRole == TaskViewerRole.responsible;

  bool get isStrictSuperior => viewerRole == TaskViewerRole.strictSuperior;

  bool get hasDetail => detail.trim().isNotEmpty;

  bool get hasAssignees => assignees.isNotEmpty;

  /// 当前状态 + 关系事实下可执行的动作集合。
  ///
  /// 这是**唯一**的动作矩阵，页面与测试都从这里取，避免按钮与状态判断各写一套：
  ///
  /// * 审核只作用于待审核，且只有严格上级有资格；
  /// * 修改并重新提交只属于已驳回任务的负责人；
  /// * 终止只属于进行中任务的负责人；
  /// * 任务没有独立删除入口：逻辑删除等同经验收进入已完成，待审核、已驳回、
  ///   待验收、进行中与已完成都不提供删除动作。
  /// * 已完成任务不再编辑、重提、审核、终止或删除。
  Set<TaskDetailAction> get availableActions {
    switch (status) {
      case TaskStatus.toBeClosed:
        return isStrictSuperior
            ? const <TaskDetailAction>{
                TaskDetailAction.accept,
                TaskDetailAction.reject,
              }
            : const <TaskDetailAction>{};
      case TaskStatus.pendingReview:
        if (isStrictSuperior) {
          return const <TaskDetailAction>{
            TaskDetailAction.accept,
            TaskDetailAction.reject,
          };
        }
        return isResponsible
            ? const <TaskDetailAction>{TaskDetailAction.edit}
            : const <TaskDetailAction>{};
      case TaskStatus.rejected:
        return isResponsible
            ? const <TaskDetailAction>{TaskDetailAction.editAndResubmit}
            : const <TaskDetailAction>{};
      case TaskStatus.ongoing:
        return isResponsible
            ? const <TaskDetailAction>{
                TaskDetailAction.edit,
                TaskDetailAction.terminate,
              }
            : const <TaskDetailAction>{};
      case TaskStatus.closed:
        return const <TaskDetailAction>{};
    }
  }

  TaskDetailView copyWith({
    String? id,
    String? name,
    TaskStatus? status,
    String? detail,
    DateTime? startAt,
    DateTime? deadline,
    DateTime? completedAt,
    bool clearCompletedAt = false,
    TaskPerson? creator,
    TaskPerson? responsible,
    int? departmentId,
    List<TaskPerson>? assignees,
    TaskViewerRole? viewerRole,
    bool? allDay,
    TaskHandover? handover,
    bool clearHandover = false,
  }) {
    return TaskDetailView(
      id: id ?? this.id,
      name: name ?? this.name,
      status: status ?? this.status,
      detail: detail ?? this.detail,
      startAt: startAt ?? this.startAt,
      deadline: deadline ?? this.deadline,
      completedAt: clearCompletedAt ? null : (completedAt ?? this.completedAt),
      creator: creator ?? this.creator,
      responsible: responsible ?? this.responsible,
      departmentId: departmentId ?? this.departmentId,
      assignees: assignees ?? this.assignees,
      viewerRole: viewerRole ?? this.viewerRole,
      tagColorHex: tagColorHex,
      allDay: allDay ?? this.allDay,
      handover: clearHandover ? null : (handover ?? this.handover),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TaskDetailView &&
          other.id == id &&
          other.name == name &&
          other.status == status &&
          other.detail == detail &&
          other.startAt == startAt &&
          other.deadline == deadline &&
          other.completedAt == completedAt &&
          other.creator == creator &&
          other.responsible == responsible &&
          other.departmentId == departmentId &&
          listEquals(other.assignees, assignees) &&
          other.viewerRole == viewerRole &&
          other.handover == handover &&
          other.tagColorHex == tagColorHex &&
          other.allDay == allDay;

  @override
  int get hashCode => Object.hash(
    id,
    name,
    status,
    detail,
    startAt,
    deadline,
    completedAt,
    creator,
    responsible,
    departmentId,
    Object.hashAll(assignees),
    viewerRole,
    handover,
    tagColorHex,
    allDay,
  );

  @override
  String toString() => 'TaskDetailView($id, $name, ${status.name})';
}

/// 当前有效的待审交接；资格由服务端按当前组织事实计算。
@immutable
class TaskHandover {
  const TaskHandover({
    required this.id,
    required this.target,
    required this.reviewEligible,
  });
  final int id;
  final TaskPerson target;
  final bool reviewEligible;

  @override
  bool operator ==(Object other) =>
      other is TaskHandover &&
      other.id == id &&
      other.target == target &&
      other.reviewEligible == reviewEligible;
  @override
  int get hashCode => Object.hash(id, target, reviewEligible);
}

/// 编辑草稿里可校验的字段。
enum TaskDraftField {
  name,
  detail,
  startAt,
  deadline,
  assignees,
  initialTags,
  department,
  customers,
}

/// 任务编辑草稿（一般编辑与已驳回重提共用）。
///
/// 刻意**没有状态字段**：一般编辑不能改写状态，重新提交是否再次进入待审核
/// 由服务端按提交时负责人的当前职位判定，客户端不能自行指定。仅关联人
/// 变化不重新提交，也不改变任务原状态。
@immutable
class TaskDetailDraft {
  const TaskDetailDraft({
    required this.name,
    required this.detail,
    required this.startAt,
    required this.deadline,
    required this.assignees,
    this.departmentId,
    this.allDay = false,
    this.initialTags = const <TagLabel>[],
    this.customerIds = const <int>[],
  });

  factory TaskDetailDraft.fromView(TaskDetailView view) => TaskDetailDraft(
    name: view.name,
    detail: view.detail,
    startAt: view.startAt,
    deadline: view.deadline,
    assignees: List<TaskPerson>.unmodifiable(view.assignees),
    allDay: view.allDay,
  );

  /// 仅创建时使用；编辑与重提请求不提交所属部门。
  final int? departmentId;
  final String name;
  final String detail;
  final DateTime startAt;
  final DateTime deadline;
  final List<TaskPerson> assignees;

  /// 是否全天任务。编辑与重提始终带回原值，避免旧入口静默摘掉标记。
  final bool allDay;

  /// 仅创建请求使用的初始标签；编辑与重提不读取也不发送。
  final List<TagLabel> initialTags;

  /// 仅创建请求使用的客户标识；编辑与重提不读取也不发送。
  final List<int> customerIds;

  /// 名称、详情或起止时间是否变化 —— 只有这些字段触发已通过任务重审。
  bool hasKeyContentChangesComparedTo(TaskDetailView view) =>
      name.trim() != view.name.trim() ||
      detail.trim() != view.detail.trim() ||
      startAt != view.startAt ||
      deadline != view.deadline ||
      allDay != view.allDay;

  /// 关联人是否变化（按人员集合比较，选择顺序不构成变化）。
  bool hasAssigneeChangesComparedTo(TaskDetailView view) {
    final Set<String> before = view.assignees
        .map((TaskPerson person) => person.id)
        .toSet();
    final Set<String> after = assignees
        .map((TaskPerson person) => person.id)
        .toSet();
    return before.length != after.length || !before.containsAll(after);
  }

  /// 是否有任何可保存字段变化（含关联人）。
  bool hasAnyChangesComparedTo(TaskDetailView view) =>
      hasKeyContentChangesComparedTo(view) ||
      hasAssigneeChangesComparedTo(view);

  /// 是否只改了关联人：走关联人端点保存；是否改变状态由服务端判定。
  bool hasOnlyAssigneeChangesComparedTo(TaskDetailView view) =>
      !hasKeyContentChangesComparedTo(view) &&
      hasAssigneeChangesComparedTo(view);

  TaskDetailDraft copyWith({
    String? name,
    int? departmentId,
    String? detail,
    DateTime? startAt,
    DateTime? deadline,
    List<TaskPerson>? assignees,
    bool? allDay,
    List<TagLabel>? initialTags,
    List<int>? customerIds,
  }) {
    return TaskDetailDraft(
      name: name ?? this.name,
      departmentId: departmentId ?? this.departmentId,
      detail: detail ?? this.detail,
      startAt: startAt ?? this.startAt,
      deadline: deadline ?? this.deadline,
      assignees: assignees ?? this.assignees,
      allDay: allDay ?? this.allDay,
      initialTags: initialTags ?? this.initialTags,
      customerIds: customerIds ?? this.customerIds,
    );
  }

  /// 提交前的校验。返回字段 → 明确错误文字；空表示可提交。
  ///
  /// 只校验已确认的业务约束：必填字段缺失、起止时间非法
  /// （`backend--task` 的 `VALIDATION_FAILED`）。
  ///
  /// [requireAssignees] 仅创建任务时为 true：创建必须至少有一个关联人，
  /// 与服务端创建接口的边界校验同一口径；编辑/重提沿用默认 false，不新增必填。
  Map<TaskDraftField, String> validate({bool requireAssignees = false}) {
    final Map<TaskDraftField, String> errors = <TaskDraftField, String>{};
    if (name.trim().isEmpty) {
      errors[TaskDraftField.name] = '请填写任务名称';
    }
    if (requireAssignees && assignees.isEmpty) {
      errors[TaskDraftField.assignees] = '请至少选择一个关联人';
    }
    final String? nameOverflow = TaskTextLimits.nameOverflowError(name);
    if (nameOverflow != null) {
      errors[TaskDraftField.name] = nameOverflow;
    }
    final String? detailOverflow = TaskTextLimits.detailOverflowError(detail);
    if (detailOverflow != null) {
      errors[TaskDraftField.detail] = detailOverflow;
    }
    // 全天任务只表达「哪几天」：同一天内的时分先后不构成逆序，按日历日比较。
    if (allDay
        ? _dateOnly(deadline).isBefore(_dateOnly(startAt))
        : deadline.isBefore(startAt)) {
      errors[TaskDraftField.deadline] = allDay
          ? '截止日期不能早于开始日期'
          : '截止时间不能早于开始时间';
    }
    return errors;
  }

  static DateTime _dateOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  /// 解析日期文本（兼容既有调用；任务表单现已由 `PaperDateField` 选择日期）。
  ///
  /// 界面展示统一用 `YYYY.MM.DD 周X`（`frontend--design-language`）；保留对
  /// `YYYY.MM.DD` 与 `YYYY-MM-DD` 的严格解析，供兼容入口使用。
  static DateTime? parseDate(String text) {
    final String value = text.trim();
    final RegExpMatch? match = RegExp(
      r'^(\d{4})[.\-/](\d{1,2})[.\-/](\d{1,2})$',
    ).firstMatch(value);
    if (match == null) return null;
    final int? year = int.tryParse(match.group(1)!);
    final int? month = int.tryParse(match.group(2)!);
    final int? day = int.tryParse(match.group(3)!);
    if (year == null || month == null || day == null) return null;
    if (month < 1 || month > 12 || day < 1 || day > 31) return null;
    final DateTime parsed = DateTime.utc(year, month, day);
    // 拒绝 2026.02.31 这类「格式对但日期不存在」的输入。
    if (parsed.year != year || parsed.month != month || parsed.day != day) {
      return null;
    }
    return parsed;
  }

  /// 统一的兼容日期写法（日粒度；新表单展示由 `AppDate.day` 负责）。
  static String formatDate(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}.'
      '${date.month.toString().padLeft(2, '0')}.'
      '${date.day.toString().padLeft(2, '0')}';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TaskDetailDraft &&
          other.name == name &&
          other.departmentId == departmentId &&
          other.detail == detail &&
          other.startAt == startAt &&
          other.deadline == deadline &&
          listEquals(other.assignees, assignees) &&
          other.allDay == allDay &&
          listEquals(other.initialTags, initialTags) &&
          listEquals(other.customerIds, customerIds);

  @override
  int get hashCode => Object.hash(
    name,
    detail,
    startAt,
    deadline,
    Object.hashAll(assignees),
    allDay,
    Object.hashAll(initialTags),
    Object.hashAll(customerIds),
    departmentId,
  );
}

/// 详情页的来源入口。
///
/// 来源决定「返回」的落点：首页四格回首页、日历周/日回日历、个人十大任务面回
/// 该面；**不一律回首页或跳到当前日期**。来源页自身的选择与草稿由来源页保留，
/// 本页只负责回到正确的页面。
enum TaskDetailSource {
  home,
  calendar,
  personalTopTasks,

  /// 没有来源信息（例如直接深链打开）。此时才允许退回首页。
  unknown,
}

/// 失败种类 —— 后端稳定错误码到页面呈现的映射。
enum TaskDetailFailureKind {
  /// 未连接真实适配器 / 服务不可达。
  backendUnavailable,

  /// 未认证或凭据失效。
  unauthenticated,

  /// 已认证但无权限。
  forbidden,

  /// 对象不存在（与无权限区分，且不暴露内部细节）。
  notFound,

  /// 状态或唯一性冲突（并发审核、非法状态转换等）。
  stateConflict,

  /// 参数校验失败（可带字段错误）。
  validation,

  /// 读取或提交超时。
  timeout,

  /// 服务端内部失败。
  serverError,

  /// 未预期失败。
  unknown,
}

/// 详情页的失败值：类型 + 面向用户的文字（+ 可选字段错误）。
@immutable
class TaskDetailFailure implements Exception {
  const TaskDetailFailure(
    this.kind, {
    this.message = '',
    this.fieldErrors = const <TaskDraftField, String>{},
    this.partialSaved = false,
  });

  /// 未连接真实业务契约时的默认失败 —— 页面据此显式报告不可用。
  static const TaskDetailFailure unavailable = TaskDetailFailure(
    TaskDetailFailureKind.backendUnavailable,
  );

  static const TaskDetailFailure timeout = TaskDetailFailure(
    TaskDetailFailureKind.timeout,
  );

  static const TaskDetailFailure notFound = TaskDetailFailure(
    TaskDetailFailureKind.notFound,
  );

  static const TaskDetailFailure forbidden = TaskDetailFailure(
    TaskDetailFailureKind.forbidden,
  );

  static const TaskDetailFailure unauthenticated = TaskDetailFailure(
    TaskDetailFailureKind.unauthenticated,
  );

  final TaskDetailFailureKind kind;

  /// 面向用户的补充文字；为空时用 [userMessage] 的默认文案。
  final String message;

  /// 字段级错误（校验失败时来自服务端；提交失败后展示在对应字段下）。
  final Map<TaskDraftField, String> fieldErrors;

  /// 失败是否发生在服务端已保存任务内容之后（如关联人替换或详情补全失败）。
  ///
  /// 为 true 时页面不得说“任务未修改”，而应提示核对后刷新。
  final bool partialSaved;

  /// 可直接呈现给用户的文字：普通用户能看懂，不含接口/生成器/测试替身等内部细节。
  String get userMessage => message.isNotEmpty ? message : messageOf(kind);

  bool get isDenied =>
      kind == TaskDetailFailureKind.forbidden ||
      kind == TaskDetailFailureKind.unauthenticated;

  bool get isNotFound => kind == TaskDetailFailureKind.notFound;

  /// 是否值得提供「重新读取」入口。
  bool get canRetry =>
      kind != TaskDetailFailureKind.forbidden &&
      kind != TaskDetailFailureKind.unauthenticated &&
      kind != TaskDetailFailureKind.notFound &&
      kind != TaskDetailFailureKind.validation;

  /// 后端稳定错误码（`standard--backend-server-foundation`）→ 失败种类。
  static TaskDetailFailureKind kindOfCode(String? code) {
    switch (code?.trim().toUpperCase()) {
      case 'VALIDATION_FAILED':
        return TaskDetailFailureKind.validation;
      case 'UNAUTHENTICATED':
        return TaskDetailFailureKind.unauthenticated;
      case 'FORBIDDEN':
        return TaskDetailFailureKind.forbidden;
      case 'NOT_FOUND':
        return TaskDetailFailureKind.notFound;
      case 'STATE_CONFLICT':
        return TaskDetailFailureKind.stateConflict;
      case 'INTERNAL_ERROR':
        return TaskDetailFailureKind.serverError;
      default:
        return TaskDetailFailureKind.unknown;
    }
  }

  /// 真实适配器用：把服务端 code 与安全 message 翻成页面失败值。
  factory TaskDetailFailure.fromCode(
    String? code, {
    String? message,
    Map<TaskDraftField, String> fieldErrors = const <TaskDraftField, String>{},
  }) {
    return TaskDetailFailure(
      kindOfCode(code),
      message: message ?? '',
      fieldErrors: fieldErrors,
    );
  }

  static String messageOf(TaskDetailFailureKind kind) {
    switch (kind) {
      case TaskDetailFailureKind.backendUnavailable:
        return '当前服务暂不可用，请稍后再试。';
      case TaskDetailFailureKind.unauthenticated:
        return '登录状态已失效，请重新登录后再试。';
      case TaskDetailFailureKind.forbidden:
        return '当前账号没有查看或执行该操作的权限。';
      case TaskDetailFailureKind.notFound:
        return '该任务不存在，或已被删除。';
      case TaskDetailFailureKind.stateConflict:
        return '任务状态已经变化，请刷新后重试。';
      case TaskDetailFailureKind.validation:
        return '填写的内容不符合要求，请检查后重试。';
      case TaskDetailFailureKind.timeout:
        return '读取超时，请检查网络后重试。';
      case TaskDetailFailureKind.serverError:
        return '服务处理失败，请稍后重试。';
      case TaskDetailFailureKind.unknown:
        return '加载失败，请重试。';
    }
  }

  @override
  String toString() => 'TaskDetailFailure(${kind.name}, $userMessage)';
}
