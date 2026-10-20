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
  static const String missingActorReason = '暂时无法确认你的登录身份，创建、编辑、审核与终止暂不可用。';

  String? adminEndBlockReason(TaskActor? actor) {
    if (actor == null) return missingActorReason;
    if (!actor.position.hasAdminEndAdmission) {
      return '当前职位（${actor.position.label}）不能使用管理端，请联系管理员。';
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
      return '当前任务不是待审核状态，不能审核。';
    }
    if (!actor.position.isStrictlyHigherThan(task.creatorPosition)) {
      return '审核人的职位需要高于创建者，当前不能审核。';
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
      return '待审核任务不能终止。';
    }
    if (task.status == TaskStatus.rejected) {
      return '已驳回任务不能终止。';
    }
    if (task.status == TaskStatus.closed) {
      return '任务已关闭，不能再终止。';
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
      return '当前任务不是已驳回状态，不能重新提交。';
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

/// 一次保存会走哪条应用层动作。
enum TaskEditIntent {
  /// 一般编辑：保存任意改动，但不触发重新判定。
  ///
  /// 包括待审核任务的内容修改、已通过任务仅修改关联人，以及已驳回任务仅
  /// 修改关联人；这些保存都保持原状态。
  generalEdit,

  /// 已通过任务的关键内容（不含关联人）变更：重新执行提交判定（可能回到
  /// 待审核）。
  reviseAfterPassed,

  /// 已驳回任务修改关键内容并重新提交（显式动作，不与仅改关联人的保存混用）。
  resubmitRejected,
}

/// 保存动作的计划：动作名称与是否会改变状态。
@immutable
class TaskEditPlan {
  const TaskEditPlan({
    required this.intent,
    required this.actionLabel,
    required this.mayChangeStatus,
  });

  final TaskEditIntent intent;

  /// 按钮与确认文案使用的动作名称（不把重审伪装成普通保存）。
  final String actionLabel;

  final bool mayChangeStatus;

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

/// 判定本次保存走哪条动作，或在不能保存时给出原因。
///
/// 关键内容 = 名称、详情、起止时间（`backend--task`）。关联人变化也是有效
/// 编辑，但不属于关键内容：它只更新关系，不触发重判、不改变状态（Q-89）。
/// 一般编辑**不能**改写状态：待审核任务保存后仍是待审核；已通过任务一旦改动
/// 关键内容，必须走「提交变更并重新审核」而不是通用编辑；已驳回任务只有
/// 关键内容变化才重新提交。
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
    return const TaskEditAssessment.blocked('任务已关闭，不能再修改。');
  }

  final bool anyChanged = draft.hasAnyChangesComparedTo(task);
  final bool keyContentChanged = draft.hasKeyContentChangesComparedTo(task);

  switch (task.status) {
    case TaskStatus.pendingReview:
      if (!anyChanged) {
        return const TaskEditAssessment.blocked('没有需要保存的修改。');
      }
      return const TaskEditAssessment.allowed(
        TaskEditPlan(
          intent: TaskEditIntent.generalEdit,
          actionLabel: '保存修改',
          mayChangeStatus: false,
        ),
      );

    case TaskStatus.ongoing:
      if (!anyChanged) {
        return const TaskEditAssessment.blocked('没有需要保存的修改。');
      }
      // 仅关联人变化：保存关系，任务保持进行中，不触发重审。
      if (!keyContentChanged) {
        return const TaskEditAssessment.allowed(
          TaskEditPlan(
            intent: TaskEditIntent.generalEdit,
            actionLabel: '保存修改',
            mayChangeStatus: false,
          ),
        );
      }
      return const TaskEditAssessment.allowed(
        TaskEditPlan(
          intent: TaskEditIntent.reviseAfterPassed,
          actionLabel: '提交变更并重新审核',
          mayChangeStatus: true,
        ),
      );

    case TaskStatus.rejected:
      if (!anyChanged) {
        return const TaskEditAssessment.blocked('已驳回任务需要先修改内容再重新提交。');
      }
      // 仅改关联人不是「修改并重新提交」：保存关系后任务仍是已驳回。
      if (!keyContentChanged) {
        return const TaskEditAssessment.allowed(
          TaskEditPlan(
            intent: TaskEditIntent.generalEdit,
            actionLabel: '保存修改',
            mayChangeStatus: false,
          ),
        );
      }
      return const TaskEditAssessment.allowed(
        TaskEditPlan(
          intent: TaskEditIntent.resubmitRejected,
          actionLabel: '修改并重新提交',
          mayChangeStatus: true,
        ),
      );

    case TaskStatus.closed:
      return const TaskEditAssessment.blocked('已关闭任务不再提交。');
  }
}

/// 新建任务的评估：任一公司成员都可以创建（不因职位高低被排除）。
///
/// 字段校验由提交入口统一执行：校验失败时给出字段错误并**不触达** repository，
/// 因此这里不提前禁用按钮，避免用户看不到提交后的字段定位。
TaskEditAssessment assessTaskCreate({required TaskActor? actor}) {
  if (actor == null) {
    return const TaskEditAssessment.blocked(AdminTaskPolicy.missingActorReason);
  }
  return TaskEditAssessment.allowed(
    TaskEditPlan(
      intent: TaskEditIntent.generalEdit,
      actionLabel: '创建任务',
      mayChangeStatus: false,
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
    return '任务已关闭，不能再修改。';
  }
  return null;
}
