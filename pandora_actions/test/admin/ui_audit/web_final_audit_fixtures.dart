import 'package:flutter/material.dart';
import 'package:pandora_actions/admin/features/goal_archive/goal_archive_models.dart';
import 'package:pandora_actions/admin/features/personnel/personnel_models.dart';
import 'package:pandora_actions/admin/features/task/company_top_task_config.dart';
import 'package:pandora_actions/admin/features/task/task_models.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart' show TaskStatus;

import '../goal_archive/goal_archive_test_doubles.dart';
import '../personnel/support/fake_personnel_repository.dart';
import '../task/test_support.dart';

/// 最终 Web 审计的生产 Widget 夹具：只存在于 `test/admin/**`。
///
/// 数据刻意使用长中文姓名、长任务名与真实权限身份，用于在
/// 1024×768 / 1366×768、字号 1.0 / 1.3 下暴露拥挤、裁切与长文本问题。

const String longPersonName = '诸葛云帆·华东区域跨境履约负责人';
const String longPhone = '+86 138 0013 8000 转 271';
const String longTaskName = '把跨境履约时效从平均 72 小时压缩到 48 小时以内并完成全链路可视化';
const String longTaskDetail =
    '目标：在不牺牲清关合规的前提下，把跨境履约的端到端时效从平均 72 小时压缩到 48 小时以内。\n'
    '范围：华东区域全部直营仓、合作保税仓与两条干线运输链路；包含异常件的回访与责任归属。\n'
    '交付物：时效看板、异常归因周报、仓库与承运商的联合复盘机制。\n'
    '约束：不改变既有的清关责任边界，不新增未确认的客户承诺。';

const PersonnelOperator auditAdminViewer = PersonnelOperator(
  id: 'u-admin-1',
  name: '安管·管理员甲',
  position: PositionName.admin,
);

/// 管理端任务页的当前身份：管理员，按既有矩阵拥有任务写入口。
const TaskActor auditAdminActor = TaskActor(
  userId: 'u-admin-1',
  name: '安管·管理员甲',
  position: TaskPosition.admin,
);

FakePersonnelRepository auditPersonnelRepository() {
  return FakePersonnelRepository(
    records: <Personnel>[
      const Personnel(
        id: 'u-1001',
        username: 'zhuge.yunfan',
        name: longPersonName,
        age: 36,
        position: PositionName.departmentHead,
        phone: longPhone,
        mbti: MbtiType.entj,
      ),
      const Personnel(
        id: 'u-1002',
        username: 'ouyang.xinghe',
        name: '欧阳星河·智能供应链平台团队长',
        age: 31,
        position: PositionName.teamLead,
        phone: '138-0013-8001',
        mbti: MbtiType.intj,
      ),
      const Personnel(
        id: 'u-1003',
        username: 'shangguan.mingyue',
        name: '上官明月',
        age: 28,
        position: PositionName.staff,
        phone: '0000-1234-5678',
        mbti: MbtiType.infp,
      ),
      const Personnel(
        id: 'u-1004',
        username: 'sima.qingshan',
        name: '司马青衫·已离职的历史负责人',
        age: 40,
        position: PositionName.departmentHead,
        phone: '010-8888 6666',
        mbti: MbtiType.estj,
        status: PersonnelStatus.disabled,
      ),
      const Personnel(
        id: 'u-1005',
        username: 'huangfu.ting',
        name: '皇甫听澜·仓储自动化与机器人集成团队',
        age: 33,
        position: PositionName.teamLead,
        phone: '021-5566 7788',
        mbti: MbtiType.infj,
      ),
    ],
  );
}

List<TaskView> auditTasks() => <TaskView>[
  sampleTask(
    id: 'task-long-1',
    name: longTaskName,
    detail: longTaskDetail,
    creatorId: 'u-staff-1',
    creatorName: '袁员工·华东区域运营专员',
    creatorPosition: TaskPosition.staff,
    status: TaskStatus.pendingReview,
    startAt: DateTime(2026, 8, 1),
    endAt: DateTime(2026, 9, 30),
    createdAt: DateTime(2026, 7, 25, 9, 30),
    relatedUsers: const <TaskAssignee>[
      TaskAssignee(
        userId: 'u-lead-long',
        name: '欧阳星河·智能供应链平台团队长',
        position: TaskPosition.teamLead,
      ),
      TaskAssignee(
        userId: 'u-head-long',
        name: '诸葛云帆·华东区域跨境履约负责人',
        position: TaskPosition.departmentHead,
      ),
      TaskAssignee(
        userId: 'u-staff-long',
        name: '司马青衫·资深数据产品经理',
        position: TaskPosition.staff,
      ),
    ],
  ),
  sampleTask(
    id: 'task-long-2',
    name: '建立面向一线团队长的月度经营复盘机制，覆盖全部十二个区域团队',
    detail: '统一复盘模板、节奏与责任人，避免重复汇报。',
    creatorId: 'u-admin-1',
    creatorName: '安管·管理员甲',
    creatorPosition: TaskPosition.admin,
    status: TaskStatus.ongoing,
    startAt: DateTime(2026, 8, 15),
    endAt: DateTime(2026, 12, 31),
    relatedUsers: const <TaskAssignee>[
      TaskAssignee(
        userId: 'u-lead-long',
        name: '欧阳星河·智能供应链平台团队长',
        position: TaskPosition.teamLead,
      ),
    ],
  ),
  sampleTask(
    id: 'task-3',
    name: '完成仓储自动化试点验收',
    creatorId: 'u-staff-1',
    creatorName: '袁员工',
    creatorPosition: TaskPosition.staff,
    status: TaskStatus.ongoing,
    startAt: DateTime(2026, 9, 1),
    endAt: DateTime(2026, 9, 20),
  ),
  sampleTask(
    id: 'task-4',
    name: '建立客户成功分级服务标准',
    creatorId: 'u-staff-2',
    creatorName: '张三',
    creatorPosition: TaskPosition.staff,
    status: TaskStatus.closed,
    startAt: DateTime(2026, 6, 1),
    endAt: DateTime(2026, 8, 1),
    completedAt: DateTime(2026, 8, 2),
  ),
  sampleTask(
    id: 'task-5',
    name: '将供应商准入周期缩短到十个工作日',
    creatorId: 'u-staff-3',
    creatorName: '李四',
    creatorPosition: TaskPosition.staff,
    status: TaskStatus.rejected,
    startAt: DateTime(2026, 8, 1),
    endAt: DateTime(2026, 9, 1),
  ),
];

FakeAdminTaskRepository auditTaskRepository({bool withTopConfig = false}) {
  final List<TaskView> tasks = auditTasks();
  return FakeAdminTaskRepository(
    actor: auditAdminActor,
    tasks: tasks,
    members: const <TaskAssignee>[
      TaskAssignee(
        userId: 'u-staff-1',
        name: '袁员工·华东区域运营专员',
        position: TaskPosition.staff,
      ),
      TaskAssignee(
        userId: 'u-lead-long',
        name: '欧阳星河·智能供应链平台团队长',
        position: TaskPosition.teamLead,
      ),
      TaskAssignee(
        userId: 'u-head-long',
        name: '诸葛云帆·华东区域跨境履约负责人',
        position: TaskPosition.departmentHead,
      ),
      TaskAssignee(
        userId: 'u-staff-long',
        name: '司马青衫·资深数据产品经理',
        position: TaskPosition.staff,
      ),
    ],
    topConfig: withTopConfig
        ? CompanyTopTaskConfig(
            entries: <CompanyTopTaskEntry>[
              for (final TaskView task in tasks.take(5))
                CompanyTopTaskEntry(taskId: task.id),
            ],
          )
        : const CompanyTopTaskConfig(),
  );
}

List<GoalSummary> auditArchivedGoals() => <GoalSummary>[
  archivedGoal(
    'archive-long-1',
    text: longTaskName,
    creatorName: '诸葛云帆·华东区域跨境履约负责人',
    lastEditedAt: DateTime(2026, 9, 1, 9, 30),
  ),
  archivedGoal(
    'archive-long-2',
    text: '建立面向一线团队长的月度经营复盘机制，覆盖全部十二个区域团队',
    creatorName: '欧阳星河·智能供应链平台团队长',
    lastEditedAt: DateTime(2026, 8, 31, 18, 10),
  ),
  archivedGoal(
    'archive-3',
    text: '完成仓储自动化试点验收',
    creatorName: '张三',
    lastEditedAt: DateTime(2026, 7, 18, 10),
  ),
  archivedGoal(
    'archive-4',
    text: '完成数据资产目录一期建设',
    creatorName: '李四',
    lastEditedAt: DateTime(2026, 6, 30, 16),
  ),
];

/// 页面顶部放一个与真实对话框同源的「打开」入口，用于截图时承载浮层。
///
/// 该入口只存在于测试夹具，不进入生产页面。
Widget dialogLaunchHarness({
  required Widget Function(BuildContext context) builder,
  required String label,
}) {
  return Scaffold(
    body: Center(
      child: Builder(
        builder: (BuildContext context) => TextButton(
          onPressed: () => showDialog<void>(
            context: context,
            builder: (BuildContext dialogContext) => builder(dialogContext),
          ),
          child: Text(label),
        ),
      ),
    ),
  );
}
