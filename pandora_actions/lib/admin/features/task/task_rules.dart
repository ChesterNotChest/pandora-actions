import 'package:flutter/foundation.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import 'task_models.dart';

/// 任务查询的排序口径 —— `backend--task`「任务查询先过滤后排序」的唯一比较键。
///
/// 依次比较：① 进行中先于已关闭；② 结束时间（截止时间）近者先；
/// ③ 创建时间新者先；④ 任务 id 稳定兜底。
///
/// 调用方**先**按场景过滤（[TaskListQuery.matches]）再排序：排序不参与过滤判定，
/// 也不会把未包含的状态纳入集合。这里不使用优先级 —— 任务优先级与紧急程度的
/// 概念和字段已废除，本类也不为排序新增任何业务列。
class TaskOrdering {
  const TaskOrdering._();

  /// ④ id 兜底使同一输入两次查询得到同一顺序（不产生新的业务优先级）。
  static int compare(TaskView a, TaskView b) {
    final int byClosed = _closedRank(a).compareTo(_closedRank(b));
    if (byClosed != 0) return byClosed;

    final int byEnd = a.endAt.compareTo(b.endAt);
    if (byEnd != 0) return byEnd;

    final int byCreated = b.createdAt.compareTo(a.createdAt);
    if (byCreated != 0) return byCreated;

    return a.id.compareTo(b.id);
  }

  static List<TaskView> sorted(Iterable<TaskView> tasks) {
    final List<TaskView> list = tasks.toList()..sort(compare);
    return List<TaskView>.unmodifiable(list);
  }

  /// 已关闭排在最后；未进入执行的状态（待审核/已驳回）只在调用场景显式
  /// 包含它们时才会出现，它们不因排序被纳入集合。
  static int _closedRank(TaskView task) => task.isClosed ? 1 : 0;
}

/// 权限与状态约束 —— `backend--role-permission` 矩阵 + `backend--task` 状态机。
///
/// 页面用本类决定**呈现与禁用**，服务端始终是授权权威：任何被拒绝的请求都会
/// 以 `FORBIDDEN` / `STATE_CONFLICT` 返回并由页面如实显示，客户端判定不替代它。
class AdminTaskPolicy {
  const AdminTaskPolicy();

  static const AdminTaskPolicy instance = AdminTaskPolicy();

  // ── 管理端准入 ────────────────────────────────────────────────────────────

  bool canEnterAdminEnd(TaskActor? actor) =>
      actor != null && actor.position.hasAdminEndAdmission;

  /// 未取得身份时的统一说明。
  ///
  /// 面向用户：只说明当前只能查看、写入动作暂不可用，不提会话/鉴权等实现细节。
  static const String missingActorReason =
      '尚未取得当前登录身份：读取照常，创建、编辑、审核、终止与公司十大任务配置暂时停用。';

  String? adminEndBlockReason(TaskActor? actor) {
    if (actor == null) return missingActorReason;
    if (!actor.position.hasAdminEndAdmission) {
      return '当前职位（${actor.position.label}）没有管理端准入资格：管理端只允许管理员、创始人、部门老总与团队长。';
    }
    return null;
  }

  // ── 公司十大任务配置 ──────────────────────────────────────────────────────

  /// 公司十大任务配置属于独立管理能力：只允许管理员与创始人修改。
  /// 部门老总与团队长即使能登录管理端，也**不得**修改。
  bool canConfigureCompanyTopTasks(TaskActor? actor) =>
      actor != null && actor.position.isAdminOrFounder;

  String? companyTopTasksBlockReason(TaskActor? actor) {
    if (actor == null) return missingActorReason;
    if (!actor.position.isAdminOrFounder) {
      return '公司十大任务配置只允许管理员与创始人修改，当前职位（${actor.position.label}）只能查看。';
    }
    return null;
  }

  // ── 任务读取 ──────────────────────────────────────────────────────────────

  /// 矩阵「任务 看」：管理员完全放行；其余职位为自己或下级相关。
  bool canViewTask(TaskActor? actor, TaskView task) {
    if (actor == null) return false;
    if (actor.position == TaskPosition.admin) return true;
    return _isSelfOrSubordinateRelation(actor, task);
  }

  // ── 任务增改（含逻辑删除） ────────────────────────────────────────────────

  /// 矩阵「任务 增改」：管理员/创始人完全放行；部门老总自己或下级；
  /// 团队长与员工仅创建者（`crt`）。`edit` 覆盖新增与修改，删除为逻辑删除。
  bool canEditTask(TaskActor? actor, TaskView task) {
    if (actor == null) return false;
    if (task.logicallyDeleted) return false;
    switch (actor.position) {
      case TaskPosition.admin:
      case TaskPosition.founder:
        return true;
      case TaskPosition.departmentHead:
        return _isSelfOrSubordinateRelation(actor, task);
      case TaskPosition.teamLead:
      case TaskPosition.staff:
        return task.creatorId == actor.userId;
    }
  }

  String? editBlockReason(TaskActor? actor, TaskView task) {
    if (actor == null) return missingActorReason;
    if (task.logicallyDeleted) return '任务已删除，不能再修改。';
    if (canEditTask(actor, task)) return null;
    switch (actor.position) {
      case TaskPosition.teamLead:
      case TaskPosition.staff:
        return '${actor.position.label}只能修改自己创建的任务。';
      case TaskPosition.departmentHead:
        return '部门老总只能修改自己或下级相关的任务。';
      case TaskPosition.admin:
      case TaskPosition.founder:
        return null;
    }
  }

  /// 逻辑删除与编辑同权限（`edit` 已覆盖删除）。
  bool canDeleteTask(TaskActor? actor, TaskView task) =>
      canEditTask(actor, task);

  // ── 状态约束动作 ──────────────────────────────────────────────────────────

  /// 审核资格独立核验：待审核 + **严格高于**创建者职位。
  /// 本人、同级、下级以及「成为关联人」都不授予资格。
  bool canReviewTask(TaskActor? actor, TaskView task) {
    if (actor == null) return false;
    if (task.status != TaskStatus.pendingReview) return false;
    return actor.position.isStrictlyHigherThan(task.creatorPosition);
  }

  String? reviewBlockReason(TaskActor? actor, TaskView task) {
    if (actor == null) return missingActorReason;
    if (task.status != TaskStatus.pendingReview) {
      return '只有待审核任务可以审核，当前状态为${task.status.label}。';
    }
    if (!actor.position.isStrictlyHigherThan(task.creatorPosition)) {
      if (actor.position.isSameLevelAs(task.creatorPosition)) {
        return '审核需要严格高于创建者的职位：${actor.position.label}与创建者（${task.creatorPosition.label}）同级，不能审核。';
      }
      return '审核需要严格高于创建者的职位：当前职位（${actor.position.label}）不高于创建者（${task.creatorPosition.label}）。';
    }
    return null;
  }

  /// 创建者终止进行中的任务（沿用既有标记完成动作）。
  bool canTerminateTask(TaskActor? actor, TaskView task) {
    if (actor == null) return false;
    if (task.status != TaskStatus.ongoing) return false;
    return task.creatorId == actor.userId;
  }

  String? terminateBlockReason(TaskActor? actor, TaskView task) {
    if (actor == null) return missingActorReason;
    if (task.status == TaskStatus.pendingReview) {
      return '待审核任务不能直接标记完成，须由有资格的上级接受或驳回。';
    }
    if (task.status == TaskStatus.rejected) {
      return '已驳回任务不能被终止为已关闭：驳回是审核动作，不等于任务完成。';
    }
    if (task.status == TaskStatus.closed) {
      return '任务已关闭。已关闭任务不再提交，也不再终止。';
    }
    if (task.creatorId != actor.userId) {
      return '只有任务创建者可以终止进行中的任务。';
    }
    return null;
  }

  /// 已驳回任务的创建者修改并重新提交。
  bool canResubmitTask(TaskActor? actor, TaskView task) {
    if (actor == null) return false;
    if (task.status != TaskStatus.rejected) return false;
    return task.creatorId == actor.userId;
  }

  String? resubmitBlockReason(TaskActor? actor, TaskView task) {
    if (actor == null) return missingActorReason;
    if (task.status != TaskStatus.rejected) {
      return '只有已驳回任务需要「修改并重新提交」，当前状态为${task.status.label}。';
    }
    if (task.creatorId != actor.userId) {
      return '只有任务创建者可以修改并重新提交已驳回任务。';
    }
    return null;
  }

  bool _isSelfOrSubordinateRelation(TaskActor actor, TaskView task) =>
      _relation(actor, task.creatorId, task.creatorPosition) ||
      task.relatedUsers.any(
        (TaskAssignee u) => _relation(actor, u.userId, u.position),
      );

  bool _relation(TaskActor actor, String userId, TaskPosition position) {
    if (userId == actor.userId) return true; // 自己
    return actor.position.isStrictlyHigherThan(position); // 严格下级
  }
}

/// 表单与保存动作的说明文案**唯一来源**（同一句不在两处各写一遍）。
///
/// [TaskEditPlan.notice] 与表单在「暂无可执行动作」时的固定说明都取自这里，
/// 因此规则解释不会随是否已修改而消失，也不会出现两份措辞。
class TaskEditNotice {
  const TaskEditNotice._();

  static const String pendingReviewGeneralEdit =
      '待审核任务的一般编辑只修改内容，不会改变审核状态，也不能代替上级审核。';

  static const String ongoingKeyContentChange =
      '名称、详情、关联人或起止时间发生变更：按提交时创建者的当前职位与审核起始层重新判定，'
      '可能需要上级重新审核（届时任务回到待审核）。';

  static const String rejectedResubmit =
      '重新提交保留同一任务标识与关联，并按提交时的职位和审核起始层进入待审核或进行中。';

  static const String closedNoResubmit = '已关闭任务不再提交：可查看详情，或另行创建新任务。';

  /// 按任务当前状态给出稳定说明：先讲清规则，再让用户决定是否修改。
  static String? ofStatus(TaskStatus status) {
    switch (status) {
      case TaskStatus.pendingReview:
        return pendingReviewGeneralEdit;
      case TaskStatus.ongoing:
        return ongoingKeyContentChange;
      case TaskStatus.rejected:
        return rejectedResubmit;
      case TaskStatus.closed:
        return closedNoResubmit;
    }
  }
}

/// 一次保存会走哪条应用层动作。
enum TaskEditIntent {
  /// 一般编辑：内容变化不触发重新判定（待审核任务只改内容，不改状态）。
  generalEdit,

  /// 已通过任务的关键内容变更：重新执行提交判定（可能回到待审核）。
  reviseAfterPassed,

  /// 已驳回任务修改并重新提交。
  resubmitRejected,
}

/// 保存动作的计划：动作名称、是否会改变状态、以及给用户的明确说明。
@immutable
class TaskEditPlan {
  const TaskEditPlan({
    required this.intent,
    required this.actionLabel,
    required this.mayChangeStatus,
    this.notice,
  });

  final TaskEditIntent intent;

  /// 按钮与确认文案使用的动作名称（不把重审伪装成普通保存）。
  final String actionLabel;

  final bool mayChangeStatus;
  final String? notice;

  /// 该类动作是否必须经用户确认（状态可能变化时确认）。
  bool get requiresConfirmation => mayChangeStatus;

  @override
  String toString() => 'TaskEditPlan(${intent.name})';
}

/// 保存评估结果：要么给出计划，要么给出不能保存的明确原因。
@immutable
class TaskEditAssessment {
  const TaskEditAssessment.allowed(TaskEditPlan this.plan)
    : blockedReason = null;

  const TaskEditAssessment.blocked(String this.blockedReason) : plan = null;

  final TaskEditPlan? plan;
  final String? blockedReason;

  bool get isAllowed => plan != null;

  @override
  String toString() => isAllowed
      ? 'TaskEditAssessment(${plan!.intent.name})'
      : 'TaskEditAssessment(blocked: $blockedReason)';
}

/// 新建任务的说明：管理员与创始人没有更高职位，创建后直接进行中；
/// 其余职位默认需要上级审核。实际状态以保存结果为准。
String taskCreateExpectationNote(TaskActor? actor) {
  if (actor == null) {
    return '尚未取得登录身份，无法给出审核预期。';
  }
  if (actor.position.isAdminOrFounder) {
    return '${actor.position.label}没有更高职位，创建后直接进入进行中（以实际保存结果为准）。';
  }
  return '默认需要上级审核：创建后进入待审核，由严格高于创建者职位的上级接受或驳回（以实际保存结果为准）。';
}

/// 判定本次保存走哪条动作，或在不能保存时给出原因。
///
/// 关键内容 = 名称、详情、关联人、起止时间（`backend--task`）。一般编辑
/// **不能**改写状态：待审核任务保存后仍是待审核；已通过任务一旦改动关键内容，
/// 必须走「提交变更并重新判定审核」而不是通用编辑。
TaskEditAssessment assessTaskEdit({
  required TaskView task,
  required TaskDraft draft,
  required TaskActor? actor,
  AdminTaskPolicy policy = AdminTaskPolicy.instance,
}) {
  final String? block = policy.editBlockReason(actor, task);
  if (block != null) return TaskEditAssessment.blocked(block);

  final TaskDraftValidation validation = draft.validate();
  if (!validation.isValid) {
    return TaskEditAssessment.blocked(
      '请先修正：${validation.errors.values.join(' ')}',
    );
  }

  if (task.status == TaskStatus.closed) {
    return const TaskEditAssessment.blocked(
      '已关闭任务不再提交：已关闭表示完成，不重新进入审核，也不能改回进行中。',
    );
  }

  final bool keyContentChanged = !draft.keyContent.sameAs(task.keyContent);

  switch (task.status) {
    case TaskStatus.pendingReview:
      if (!keyContentChanged) {
        return const TaskEditAssessment.blocked('没有需要保存的修改。');
      }
      return const TaskEditAssessment.allowed(
        TaskEditPlan(
          intent: TaskEditIntent.generalEdit,
          actionLabel: '保存修改',
          mayChangeStatus: false,
          notice: TaskEditNotice.pendingReviewGeneralEdit,
        ),
      );

    case TaskStatus.ongoing:
      if (!keyContentChanged) {
        return const TaskEditAssessment.blocked('没有需要保存的修改。');
      }
      return const TaskEditAssessment.allowed(
        TaskEditPlan(
          intent: TaskEditIntent.reviseAfterPassed,
          actionLabel: '提交变更并重新判定审核',
          mayChangeStatus: true,
          notice: TaskEditNotice.ongoingKeyContentChange,
        ),
      );

    case TaskStatus.rejected:
      if (!keyContentChanged) {
        return const TaskEditAssessment.blocked('已驳回任务需要先修改内容再重新提交。');
      }
      return const TaskEditAssessment.allowed(
        TaskEditPlan(
          intent: TaskEditIntent.resubmitRejected,
          actionLabel: '修改并重新提交',
          mayChangeStatus: true,
          notice: TaskEditNotice.rejectedResubmit,
        ),
      );

    case TaskStatus.closed:
      return const TaskEditAssessment.blocked('已关闭任务不再提交。');
  }
}

/// 新建任务的评估：任一公司成员都可以创建（不因职位高低被排除）。
TaskEditAssessment assessTaskCreate({required TaskActor? actor}) {
  if (actor == null) {
    return const TaskEditAssessment.blocked(AdminTaskPolicy.missingActorReason);
  }
  return TaskEditAssessment.allowed(
    TaskEditPlan(
      intent: TaskEditIntent.generalEdit,
      actionLabel: '创建任务',
      mayChangeStatus: false,
      notice: taskCreateExpectationNote(actor),
    ),
  );
}

/// 列表行「编辑」是否可用；不可用时给出可发现的文字原因。
///
/// 已关闭任务不再提交（`backend--task`），因此不提供通用编辑入口 —— 否则
/// 就会变成「用通用编辑绕过已关闭不再提交」的通道。
String? taskRowEditBlockReason(
  TaskActor? actor,
  TaskView task, {
  AdminTaskPolicy policy = AdminTaskPolicy.instance,
}) {
  if (task.logicallyDeleted) return '任务已删除，不能再修改。';
  final String? base = policy.editBlockReason(actor, task);
  if (base != null) return base;
  if (task.status == TaskStatus.closed) {
    return '已关闭任务不再提交：已关闭表示完成，不重新进入审核。';
  }
  return null;
}
