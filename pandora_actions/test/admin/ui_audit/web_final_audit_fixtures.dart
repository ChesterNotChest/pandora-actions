import 'package:flutter/material.dart';
import 'package:pandora_actions/admin/features/goal_archive/goal_archive_models.dart';
import 'package:pandora_actions/admin/features/personnel/personnel_models.dart';

import '../goal_archive/goal_archive_test_doubles.dart';
import '../personnel/support/fake_personnel_repository.dart';

/// 最终 Web 审计的生产 Widget 夹具：只存在于 `test/admin/**`。
///
/// 数据刻意使用长中文姓名、长任务名与真实权限身份，用于在
/// 1024×768 / 1366×768、字号 1.0 / 1.3 下暴露拥挤、裁切与长文本问题。

const String longPersonName = '诸葛云帆·华东区域跨境履约负责人';
const String longPhone = '+86 138 0013 8000 转 271';
const String longTaskName = '把跨境履约时效从平均 72 小时压缩到 48 小时以内并完成全链路可视化';

const PersonnelOperator auditAdminViewer = PersonnelOperator(
  id: 'u-admin-1',
  name: '安管·管理员甲',
  position: PositionName.admin,
);

FakePersonnelRepository auditPersonnelRepository() {
  return FakePersonnelRepository(
    records: <Personnel>[
      const Personnel(
        id: 'u-1001',
        username: 'zhuge.yunfan',
        name: longPersonName,
        idCard: '110101199001013611',
        email: 'zhuge.yunfan@example.com',
        position: PositionName.departmentHead,
        phone: longPhone,
        mbti: MbtiType.entj,
      ),
      const Personnel(
        id: 'u-1002',
        username: 'ouyang.xinghe',
        name: '欧阳星河·智能供应链平台团队长',
        idCard: '110101199501013124',
        email: 'ouyang.xinghe@example.com',
        position: PositionName.teamLead,
        phone: '138-0013-8001',
        mbti: MbtiType.intj,
      ),
      const Personnel(
        id: 'u-1003',
        username: 'shangguan.mingyue',
        name: '上官明月',
        idCard: '11010119980101281X',
        email: 'shangguan.mingyue@example.com',
        position: PositionName.staff,
        phone: '0000-1234-5678',
        mbti: MbtiType.infp,
      ),
      const Personnel(
        id: 'u-1004',
        username: 'sima.qingshan',
        name: '司马青衫·已离职的历史负责人',
        idCard: '110101198601014015',
        email: 'sima.qingshan@example.com',
        position: PositionName.departmentHead,
        phone: '010-8888 6666',
        mbti: MbtiType.estj,
        status: PersonnelStatus.disabled,
      ),
      const Personnel(
        id: 'u-1005',
        username: 'huangfu.ting',
        name: '皇甫听澜·仓储自动化与机器人集成团队',
        idCard: '110101199301013314',
        email: 'huangfu.ting@example.com',
        position: PositionName.teamLead,
        phone: '021-5566 7788',
        mbti: MbtiType.infj,
      ),
    ],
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
