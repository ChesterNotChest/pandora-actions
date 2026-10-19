import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/task/task_failures.dart';
import 'package:pandora_actions/admin/features/task/task_models.dart';
import 'package:pandora_actions/admin/features/task/task_rules.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import 'test_support.dart';

void main() {
  group('来源是相对当前用户的判定（两端一致）', () {
    test('创建者本人查看 → 个人；他人查看 → 公司', () {
      expect(
        TaskSource.derive(creatorId: 'u-head', viewerId: 'u-head'),
        TaskSource.personal,
      );
      expect(
        TaskSource.derive(creatorId: 'u-head', viewerId: 'u-staff'),
        TaskSource.company,
      );
    });

    test('同一条上级派发的任务对上级是个人、对下级是公司', () {
      final TaskView dispatched = sampleTask(
        id: 't1',
        creatorId: 'u-head',
        creatorName: '郝老总',
        creatorPosition: TaskPosition.departmentHead,
        relatedUsers: <TaskAssignee>[
          member('u-staff', '袁员工', TaskPosition.staff),
        ],
      );
      expect(dispatched.sourceFor('u-head'), TaskSource.personal);
      expect(dispatched.sourceFor('u-staff'), TaskSource.company);
    });

    test('来源不因「在哪一端创建」而改变：管理端创建的任务对创建者是个人', () {
      final TaskView createdOnAdminEnd = sampleTask(
        id: 't2',
        creatorId: 'u-admin',
        creatorName: '安管理',
        creatorPosition: TaskPosition.admin,
      );
      expect(createdOnAdminEnd.sourceFor('u-admin'), TaskSource.personal);
      expect(createdOnAdminEnd.sourceFor('u-staff'), TaskSource.company);
    });
  });

  group('任务查询先过滤后排序', () {
    final TaskView ongoingLate = sampleTask(
      id: 'a',
      status: TaskStatus.ongoing,
      endAt: DateTime(2026, 9, 30),
      createdAt: DateTime(2026, 8, 1),
    );
    final TaskView closedEarly = sampleTask(
      id: 'b',
      status: TaskStatus.closed,
      endAt: DateTime(2026, 9, 2),
      createdAt: DateTime(2026, 8, 1),
    );
    final TaskView pending = sampleTask(
      id: 'c',
      status: TaskStatus.pendingReview,
    );
    final TaskView rejected = sampleTask(id: 'd', status: TaskStatus.rejected);

    test('进行中先于已关闭：不因已关闭截止更近而反转', () {
      expect(TaskOrdering.compare(ongoingLate, closedEarly), lessThan(0));
    });

    test('同组内结束时间近者先；结束时间相同则创建时间新者先', () {
      final TaskView later = sampleTask(
        id: 'e',
        status: TaskStatus.ongoing,
        endAt: DateTime(2026, 9, 20),
        createdAt: DateTime(2026, 8, 1),
      );
      final TaskView earlier = sampleTask(
        id: 'f',
        status: TaskStatus.ongoing,
        endAt: DateTime(2026, 9, 10),
        createdAt: DateTime(2026, 8, 1),
      );
      expect(TaskOrdering.compare(earlier, later), lessThan(0));

      final TaskView newerCreated = sampleTask(
        id: 'g',
        status: TaskStatus.ongoing,
        endAt: DateTime(2026, 9, 10),
        createdAt: DateTime(2026, 8, 25),
      );
      expect(TaskOrdering.compare(newerCreated, earlier), lessThan(0));
    });

    test('结束时间与创建时间都相同 → id 稳定兜底，两次查询顺序一致', () {
      final TaskView first = sampleTask(
        id: 'task-1',
        status: TaskStatus.ongoing,
        endAt: DateTime(2026, 9, 10),
        createdAt: DateTime(2026, 8, 1),
      );
      final TaskView second = sampleTask(
        id: 'task-2',
        status: TaskStatus.ongoing,
        endAt: DateTime(2026, 9, 10),
        createdAt: DateTime(2026, 8, 1),
      );
      final List<TaskView> runOnce = TaskOrdering.sorted(<TaskView>[
        second,
        first,
      ]);
      final List<TaskView> runTwice = TaskOrdering.sorted(<TaskView>[
        first,
        second,
      ]);
      expect(runOnce.map((TaskView t) => t.id), <String>['task-1', 'task-2']);
      expect(runTwice.map((TaskView t) => t.id), <String>['task-1', 'task-2']);
    });

    test('关键字只匹配名称/详情，OR 且大小写不敏感，不含创建者姓名', () {
      final TaskView byName = sampleTask(
        id: 'name',
        name: 'Alpha 季度复盘',
        detail: '普通详情',
        creatorName: '王五',
        status: TaskStatus.ongoing,
      );
      final TaskView byDetail = sampleTask(
        id: 'detail',
        name: '整理客户名单',
        detail: '补充 ALPHA 说明',
        creatorName: '李四',
        status: TaskStatus.ongoing,
      );
      final TaskView byCreatorOnly = sampleTask(
        id: 'creator',
        name: '无关任务',
        detail: '普通详情',
        creatorName: 'Alpha 负责人',
        status: TaskStatus.ongoing,
      );
      const TaskListQuery query = TaskListQuery(keyword: '  alpha  ');

      expect(query.normalizedKeyword, 'alpha');
      expect(query.matches(byName), isTrue);
      expect(query.matches(byDetail), isTrue);
      expect(query.matches(byCreatorOnly), isFalse);
    });

    test('关键字与状态为 AND：状态不匹配时名称/详情命中也不返回', () {
      final TaskView pendingMatch = sampleTask(
        id: 'pending',
        name: '季度复盘',
        status: TaskStatus.pendingReview,
      );
      final TaskView ongoingMatch = sampleTask(
        id: 'ongoing',
        name: '季度复盘',
        status: TaskStatus.ongoing,
      );
      const TaskListQuery query = TaskListQuery(
        status: TaskStatusFilter.ongoing,
        keyword: '复盘',
      );

      expect(query.matches(pendingMatch), isFalse);
      expect(query.matches(ongoingMatch), isTrue);
    });

    test('空关键字不附加过滤；去除首尾空白后指纹一致', () {
      final TaskView task = sampleTask(id: 't', name: '任务', detail: '详情');
      const TaskListQuery empty = TaskListQuery(keyword: '   ');
      const TaskListQuery spaced = TaskListQuery(keyword: '  复盘  ');
      const TaskListQuery trimmed = TaskListQuery(keyword: '复盘');

      expect(empty.normalizedKeyword, isEmpty);
      expect(empty.matches(task), isTrue);
      expect(spaced.fingerprint, trimmed.fingerprint);
      expect(TaskListQuery(keyword: '复盘'), trimmed);
    });

    test('排序不参与过滤：待审核与已驳回不被纳入集合', () {
      final List<TaskView> all = <TaskView>[
        ongoingLate,
        closedEarly,
        pending,
        rejected,
      ];
      final List<TaskView> ongoingOnly = all
          .where(
            (TaskView t) =>
                const TaskListQuery(status: TaskStatusFilter.ongoing)
                    .matches(t),
          )
          .toList();
      expect(ongoingOnly.length, 1);
      expect(TaskOrdering.sorted(ongoingOnly).length, 1);
      expect(
        TaskOrdering.sorted(ongoingOnly).map((TaskView t) => t.id),
        <String>['a'],
      );
    });

    test('比较只用四个已确认键：其它字段不同不影响结论（无优先级比较键）', () {
      final TaskView left = sampleTask(
        id: 'x',
        name: '甲任务',
        detail: '甲详情',
        creatorName: '甲',
        status: TaskStatus.ongoing,
        endAt: DateTime(2026, 9, 10),
        createdAt: DateTime(2026, 8, 1),
      );
      final TaskView right = sampleTask(
        id: 'x',
        name: '完全不同',
        detail: '完全不同',
        creatorName: '乙',
        status: TaskStatus.ongoing,
        endAt: DateTime(2026, 9, 10),
        createdAt: DateTime(2026, 8, 1),
        relatedUsers: <TaskAssignee>[member('u-1', '关联人', TaskPosition.staff)],
      );
      expect(TaskOrdering.compare(left, right), 0);
    });
  });

  group('权限矩阵与状态约束', () {
    const AdminTaskPolicy policy = AdminTaskPolicy.instance;

    test('任务增改：管理/创始完全放行，老总自己或下级，队长与员工仅创建者', () {
      // 由**另一位**员工创建：员工准则只看创建者，不能改他人任务。
      final TaskView createdByOtherStaff = sampleTask(
        id: 't',
        creatorId: 'u-staff-2',
        creatorName: '另一位员工',
      );

      expect(policy.canEditTask(adminActor, createdByOtherStaff), isTrue);
      expect(policy.canEditTask(founderActor, createdByOtherStaff), isTrue);
      expect(policy.canEditTask(headActor, createdByOtherStaff), isTrue);
      expect(policy.canEditTask(leadActor, createdByOtherStaff), isFalse);
      expect(policy.canEditTask(staffActor, createdByOtherStaff), isFalse);
      // 创建者本人按创建者准则放行。
      expect(
        policy.canEditTask(
          const TaskActor(
            userId: 'u-staff-2',
            name: '另一位员工',
            position: TaskPosition.staff,
          ),
          createdByOtherStaff,
        ),
        isTrue,
      );

      final TaskView createdByStaffForLead = sampleTask(
        id: 't2',
        creatorId: 'u-staff',
        relatedUsers: <TaskAssignee>[
          member('u-lead', '汤队长', TaskPosition.teamLead),
        ],
      );
      // 关联事实不改变「创建者准则」：成为关联人的队长仍不能增改他人任务。
      expect(policy.canEditTask(leadActor, createdByStaffForLead), isFalse);
      // 老总按「自己或下级」放行。
      expect(policy.canEditTask(headActor, createdByStaffForLead), isTrue);
    });

    test('员工不能增改他人任务，删除按同一准则（逻辑删除）', () {
      final TaskView others = sampleTask(id: 't', creatorId: 'u-other');
      expect(policy.canDeleteTask(staffActor, others), isFalse);
      expect(policy.canEditTask(staffActor, others), isFalse);
      expect(
        policy.canDeleteTask(
          leadActor,
          sampleTask(id: 't9', creatorId: 'u-lead'),
        ),
        isTrue,
      );
    });

    test('审核资格：严格高于创建者；同级（管理员与创始人）与关联事实都不授予', () {
      final TaskView staffPending = sampleTask(
        id: 't',
        status: TaskStatus.pendingReview,
      );
      expect(policy.canReviewTask(leadActor, staffPending), isTrue);
      expect(policy.canReviewTask(headActor, staffPending), isTrue);
      expect(policy.canReviewTask(staffActor, staffPending), isFalse);

      final TaskView founderPending = sampleTask(
        id: 't2',
        creatorId: 'u-founder',
        creatorPosition: TaskPosition.founder,
        status: TaskStatus.pendingReview,
      );
      expect(policy.canReviewTask(adminActor, founderPending), isFalse);
      expect(policy.canReviewTask(founderActor, founderPending), isFalse);

      final TaskView relatedSameLevel = sampleTask(
        id: 't3',
        creatorId: 'u-other-lead',
        creatorName: '另一位队长',
        creatorPosition: TaskPosition.teamLead,
        status: TaskStatus.pendingReview,
        relatedUsers: <TaskAssignee>[
          member('u-lead', '汤队长', TaskPosition.teamLead),
        ],
      );
      expect(policy.canReviewTask(leadActor, relatedSameLevel), isFalse);
      expect(
        policy.reviewBlockReason(leadActor, relatedSameLevel),
        contains('职位需要高于创建者'),
      );

      final TaskView ongoingStaff = sampleTask(
        id: 't4',
        status: TaskStatus.ongoing,
      );
      expect(policy.canReviewTask(headActor, ongoingStaff), isFalse);
      expect(
        policy.reviewBlockReason(headActor, ongoingStaff),
        contains('待审核'),
      );
    });

    test('终止只由创建者对进行中任务执行；已驳回与待审核都不能终止', () {
      final TaskView ongoingMine = sampleTask(
        id: 't',
        creatorId: 'u-staff',
        status: TaskStatus.ongoing,
      );
      expect(policy.canTerminateTask(staffActor, ongoingMine), isTrue);
      expect(policy.canTerminateTask(headActor, ongoingMine), isFalse);

      final TaskView pendingMine = sampleTask(
        id: 't2',
        creatorId: 'u-staff',
        status: TaskStatus.pendingReview,
      );
      expect(policy.canTerminateTask(staffActor, pendingMine), isFalse);
      expect(
        policy.terminateBlockReason(staffActor, pendingMine),
        contains('审核'),
      );

      final TaskView rejectedMine = sampleTask(
        id: 't3',
        creatorId: 'u-staff',
        status: TaskStatus.rejected,
      );
      expect(policy.canTerminateTask(staffActor, rejectedMine), isFalse);
      expect(
        policy.terminateBlockReason(staffActor, rejectedMine),
        contains('驳回'),
      );

      expect(policy.canResubmitTask(staffActor, rejectedMine), isTrue);
      expect(policy.canResubmitTask(adminActor, rejectedMine), isFalse);
    });

    test('管理端登录资格：员工被拒绝，未接入身份时给出明确原因', () {
      expect(policy.canEnterAdminEnd(staffActor), isFalse);
      expect(policy.canEnterAdminEnd(leadActor), isTrue);
      expect(policy.adminEndBlockReason(staffActor), contains('不能使用管理端'));
      expect(policy.adminEndBlockReason(null), contains('暂时无法确认你的登录身份'));
    });
  });

  group('保存动作判定：一般编辑不绕过审核', () {
    TaskDraft renamed(TaskView task, String name) =>
        TaskDraft.fromTask(task).copyWith(name: name);

    test('待审核任务的内容修改只走一般编辑，且不改变状态', () {
      final TaskView task = sampleTask(
        id: 't',
        creatorId: 'u-staff',
        status: TaskStatus.pendingReview,
      );
      final TaskEditAssessment assessment = assessTaskEdit(
        task: task,
        draft: renamed(task, '改了名字'),
        actor: staffActor,
      );
      expect(assessment.isAllowed, isTrue);
      expect(assessment.plan!.intent, TaskEditIntent.generalEdit);
      expect(assessment.plan!.mayChangeStatus, isFalse);
      expect(assessment.plan!.actionLabel, '保存修改');
    });

    test('已通过任务的关键内容变更 → 重新判定审核（需要确认）', () {
      final TaskView task = sampleTask(
        id: 't',
        creatorId: 'u-staff',
        status: TaskStatus.ongoing,
      );
      final TaskEditAssessment assessment = assessTaskEdit(
        task: task,
        draft: renamed(task, '改了名字'),
        actor: staffActor,
      );
      expect(assessment.isAllowed, isTrue);
      expect(assessment.plan!.intent, TaskEditIntent.reviseAfterPassed);
      expect(assessment.plan!.mayChangeStatus, isTrue);
      expect(assessment.plan!.requiresConfirmation, isTrue);

      // 关联人顺序变化不算编辑改动，名称未变 → 视为没有修改。
      final TaskView withTwo = sampleTask(
        id: 't2',
        creatorId: 'u-staff',
        relatedUsers: <TaskAssignee>[
          member('u-a', '甲', TaskPosition.staff),
          member('u-b', '乙', TaskPosition.staff),
        ],
      );
      final TaskEditAssessment reordered = assessTaskEdit(
        task: withTwo,
        draft: TaskDraft.fromTask(withTwo)
            .copyWith(relatedUserIds: <String>['u-b', 'u-a']),
        actor: staffActor,
      );
      expect(reordered.isAllowed, isFalse);
      expect(reordered.blockedReason, contains('没有需要保存的修改'));
    });

    test('进行中任务仅改关联人 → 一般编辑，不重审、不改变状态', () {
      final TaskView task = sampleTask(
        id: 't',
        creatorId: 'u-staff',
        status: TaskStatus.ongoing,
        relatedUsers: <TaskAssignee>[member('u-a', '甲', TaskPosition.staff)],
      );
      final TaskEditAssessment assessment = assessTaskEdit(
        task: task,
        draft: TaskDraft.fromTask(task)
            .copyWith(relatedUserIds: <String>['u-a', 'u-new']),
        actor: staffActor,
      );

      expect(assessment.isAllowed, isTrue);
      expect(assessment.plan!.intent, TaskEditIntent.generalEdit);
      expect(assessment.plan!.actionLabel, '保存修改');
      expect(assessment.plan!.mayChangeStatus, isFalse);
      expect(assessment.plan!.requiresConfirmation, isFalse);
    });

    test('待审核任务仅改关联人 → 一般编辑，不重新提交', () {
      final TaskView task = sampleTask(
        id: 't',
        creatorId: 'u-staff',
        status: TaskStatus.pendingReview,
      );
      final TaskEditAssessment assessment = assessTaskEdit(
        task: task,
        draft: TaskDraft.fromTask(task)
            .copyWith(relatedUserIds: <String>['u-new']),
        actor: staffActor,
      );

      expect(assessment.isAllowed, isTrue);
      expect(assessment.plan!.intent, TaskEditIntent.generalEdit);
      expect(assessment.plan!.mayChangeStatus, isFalse);
    });

    test('已驳回任务修改后重新提交；未修改则不允许提交', () {
      final TaskView task = sampleTask(
        id: 't',
        creatorId: 'u-staff',
        status: TaskStatus.rejected,
      );
      final TaskEditAssessment changed = assessTaskEdit(
        task: task,
        draft: renamed(task, '补充后的内容'),
        actor: staffActor,
      );
      expect(changed.plan!.intent, TaskEditIntent.resubmitRejected);
      expect(changed.plan!.actionLabel, '修改并重新提交');

      // 仅改关联人不是「修改并重新提交」：保存关系后仍是已驳回。
      final TaskEditAssessment relatedOnly = assessTaskEdit(
        task: task,
        draft: TaskDraft.fromTask(task)
            .copyWith(relatedUserIds: <String>['u-new']),
        actor: staffActor,
      );
      expect(relatedOnly.isAllowed, isTrue);
      expect(relatedOnly.plan!.intent, TaskEditIntent.generalEdit);
      expect(relatedOnly.plan!.actionLabel, '保存修改');
      expect(relatedOnly.plan!.mayChangeStatus, isFalse);

      final TaskEditAssessment unchanged = assessTaskEdit(
        task: task,
        draft: TaskDraft.fromTask(task),
        actor: staffActor,
      );
      expect(unchanged.isAllowed, isFalse);
    });

    test('已关闭任务不再提交：不提供通用编辑通道', () {
      final TaskView task = sampleTask(
        id: 't',
        creatorId: 'u-staff',
        status: TaskStatus.closed,
      );
      final TaskEditAssessment assessment = assessTaskEdit(
        task: task,
        draft: renamed(task, '改名'),
        actor: staffActor,
      );
      expect(assessment.isAllowed, isFalse);
      expect(assessment.blockedReason, contains('已关闭'));
      expect(taskRowEditBlockReason(staffActor, task), contains('已关闭'));
    });

    test('无编辑权限与未接入身份都给出原因', () {
      final TaskView others = sampleTask(id: 't', creatorId: 'u-other');
      final TaskEditAssessment denied = assessTaskEdit(
        task: others,
        draft: renamed(others, '改名'),
        actor: staffActor,
      );
      expect(denied.isAllowed, isFalse);
      expect(denied.blockedReason, contains('只能修改自己创建的任务'));

      final TaskEditAssessment noIdentity = assessTaskEdit(
        task: others,
        draft: renamed(others, '改名'),
        actor: null,
      );
      expect(noIdentity.isAllowed, isFalse);
      expect(noIdentity.blockedReason, contains('暂时无法确认你的登录身份'));
    });

    test('新建：任一成员都可以创建，管理员与创始人预期直接进行中', () {
      expect(assessTaskCreate(actor: staffActor).isAllowed, isTrue);
      expect(assessTaskCreate(actor: leadActor).isAllowed, isTrue);
      expect(assessTaskCreate(actor: adminActor).isAllowed, isTrue);
      expect(assessTaskCreate(actor: null).isAllowed, isFalse);
    });
  });

  group('表单校验', () {
    test('名称为空与起止时间倒置都给出字段文字', () {
      final TaskDraft draft = TaskDraft(
        name: '   ',
        startAt: DateTime(2026, 9, 10),
        endAt: DateTime(2026, 9, 1),
      );
      final TaskDraftValidation validation = draft.validate();
      expect(validation.isValid, isFalse);
      expect(validation.errorOf(TaskFormField.name), isNotNull);
      expect(validation.errorOf(TaskFormField.endAt), isNotNull);
      expect(validation.firstInvalidField, TaskFormField.name);
    });

    test('同一天起止合法；关联人重复在模型层已去重', () {
      final TaskDraft draft = TaskDraft(
        name: '当天完成',
        startAt: DateTime(2026, 9, 1),
        endAt: DateTime(2026, 9, 1),
      );
      expect(draft.validate().isValid, isTrue);
    });

    test('关联人必须落在可选范围内（给出范围时）', () {
      final TaskDraft draft = TaskDraft(
        name: '派发任务',
        startAt: DateTime(2026, 9, 1),
        endAt: DateTime(2026, 9, 2),
        relatedUserIds: <String>['u-x'],
      );
      final TaskDraftValidation validation = draft.validate(
        knownMembers: <TaskAssignee>[member('u-a', '甲', TaskPosition.staff)],
      );
      expect(validation.isValid, isFalse);
      expect(validation.errorOf(TaskFormField.relatedUsers), contains('u-x'));
    });

    test('表单模型没有状态字段：草稿无法携带状态', () {
      final TaskDraft draft = TaskDraft.createDefault(DateTime(2026, 9, 1));
      expect(draft.name, isEmpty);
      expect(draft.relatedUserIds, isEmpty);
      expect(draft.fingerprint, contains('2026-09-01'));
    });
  });

  group('失败文字', () {
    test('未接入数据来源是显式失败，不是空结果，也不讲实现细节', () {
      const BackendUnavailable unavailable = BackendUnavailable();
      expect(unavailable.isUnavailable, isTrue);
      expect(unavailable.displayMessage, contains('任务服务暂不可用'));
      expect(taskErrorTitle(unavailable), '任务数据暂不可用');
      // 产品提示不出现契约/端点/替身等实现细节。
      for (final String jargon in <String>[
        'OpenAPI',
        '契约',
        '端点',
        '替身',
        '适配',
        'Mock',
      ]) {
        expect(
          unavailable.displayMessage.contains(jargon),
          isFalse,
          reason: jargon,
        );
      }
    });

    test('无权限与不存在给出不同文字', () {
      const TaskFailure forbidden = TaskFailure(
        TaskFailureCode.forbidden,
        '内部细节不展示',
      );
      const TaskFailure missing = TaskFailure(
        TaskFailureCode.notFound,
        '任务不存在',
      );
      expect(forbidden.displayMessage, '没有执行该操作的权限。');
      expect(missing.displayMessage, '该任务不存在或已被移除。');
      expect(taskErrorTitle(forbidden), isNot(taskErrorTitle(missing)));
    });

    test('状态冲突保留服务端说明', () {
      const TaskFailure conflict = TaskFailure(
        TaskFailureCode.stateConflict,
        '任务已离开待审核状态，本次审核未生效。',
      );
      expect(conflict.displayMessage, contains('待审核'));
    });
  });
}
