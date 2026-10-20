import 'package:flutter/foundation.dart';

/// 组织架构页对用户可见的固定文案：校验、失败与成功。
///
/// 表单控件与控制器共用同一份文案，避免两处校验给出不一致的措辞；
/// 文案只描述页面动作，不含端点、字段名或传输细节。
class OrgValidationMessages {
  const OrgValidationMessages._();

  static const String departmentNameRequired = '请输入部门名称';
  static const String teamNameRequired = '请输入团队名称';
  static const String departmentLeaderRequired = '请选择部门负责人';
  static const String teamLeaderRequired = '请选择团队负责人';
  static const String memberRequired = '请选择要加入团队的成员';
  static const String departmentMemberRequired = '请选择要加入部门的人员';
  static const String formHasErrors = '请检查表单中标出的内容。';
  static const String operationInProgress = '上一次操作还在进行，请稍候再试。';
  static const String noCandidateUsers = '当前没有符合条件的人员。';
  static const String noIdentityCandidates = '该身份下没有可选人员，请更换筛选。';

  static const String noDepartmentMemberCandidates = '没有可添加的人员。';

  static const String noTeamMemberCandidates = '没有可加入的成员。请先在部门成员中添加。';

  static String personNotInDirectory(String personName) =>
      '「$personName」已不在可选人员中，请重新选择。';

  static String personIdentityUnknown(String personName) =>
      '「$personName」的职位信息不完整，暂不能加入；请先在人员管理中补全职位后再试。';

  /// 目标人员职位超过目标组织允许的职位上限。
  static String positionNotAllowed(String personName, String action) =>
      '「$personName」的职位不能$action。';

  /// 目标节点已不在当前页面里（例如刚被他人删除）：普通说法 + 下一步。
  static const String departmentNotVisible = '该部门已不可用，请刷新后重试。';

  static const String teamNotVisible = '该团队已不可用，请刷新后重试。';

  /// 部门一致性：负责人与成员须先属于团队所属部门。
  static String departmentConsistency(
    String personName,
    String departmentName,
  ) => '「$personName」还未加入「$departmentName」。请先将其加入部门，再继续。';

  static String memberNotInTeam(String personName, String teamName) =>
      '「$personName」已不在团队「$teamName」中，请刷新后重试。';

  static String memberAlreadyInTeam(String personName, String teamName) =>
      '「$personName」已在团队「$teamName」中。';

  static String departmentMemberAlready(
    String personName,
    String departmentName,
  ) => '「$personName」已在部门「$departmentName」中。';

  static String departmentMemberNotInDepartment(
    String personName,
    String departmentName,
  ) => '「$personName」已不在部门「$departmentName」中，请刷新后重试。';

  static String departmentMemberOutsideDirectScope(
    String personName,
    String departmentName,
  ) => '「$personName」不在本人负责部门的可维护范围内。';

  /// 移除部门关系会破坏团队归属时的可操作指引：列出用户仍涉及的团队及角色。
  static String departmentRemovalBlocked(
    String personName,
    String departmentName,
    List<String> teamRoles,
  ) =>
      '「$personName」仍在「$departmentName」的团队中：${teamRoles.join('、')}。'
      '请先退出这些团队；若仍是团队负责人，请先更换负责人，再移出部门。';
}

/// 维护动作成功后的如实说明（不夸大、不含未返回的字段）。
class OrgSuccessMessages {
  const OrgSuccessMessages._();

  static String departmentCreated(String name, String? leaderName) {
    final leader = leaderName?.trim() ?? '';
    return leader.isEmpty
        ? '已创建部门「$name」，暂未任命负责人。'
        : '已创建部门「$name」，负责人：$leader。';
  }

  static String departmentUpdated(String name, String? leaderName) {
    final leader = leaderName?.trim() ?? '';
    return leader.isEmpty
        ? '已更新部门「$name」，暂未任命负责人。'
        : '已更新部门「$name」的名称与负责人（负责人：$leader）。';
  }

  static String departmentDeleted(String name, int teamCount) =>
      '已删除部门「$name」，其下 $teamCount 个团队不再显示；用户、任务与日志记录保留。';

  static String teamCreated(
    String teamName,
    String departmentName,
    String? leaderName,
  ) {
    final leader = leaderName?.trim() ?? '';
    return leader.isEmpty
        ? '已在部门「$departmentName」下创建团队「$teamName」，暂未任命负责人。'
        : '已在部门「$departmentName」下创建团队「$teamName」，负责人：$leader。';
  }

  static String teamUpdated(
    String teamName,
    String departmentName,
    String leaderName,
  ) => '已更新部门「$departmentName」下的团队「$teamName」，负责人：$leaderName。';

  static String teamRenamed(String teamName) => '已保存团队名称「$teamName」。';

  static String teamDeleted(String teamName, String departmentName) =>
      '已删除部门「$departmentName」下的团队「$teamName」；成员、用户、任务与日志记录保留。';

  static String leaderAssigned(String teamName, String leaderName) =>
      '团队「$teamName」的负责人已任命为「$leaderName」。';

  static String memberAdded(String teamName, String personName) =>
      '已将「$personName」加入团队「$teamName」。';

  static String memberRemoved(String teamName, String personName) =>
      '已将「$personName」移出团队「$teamName」。';

  static String departmentMemberAdded(
    String departmentName,
    String personName,
  ) => '已将「$personName」加入部门「$departmentName」。';

  static String departmentMemberAlready(
    String departmentName,
    String personName,
  ) => '「$personName」已在部门「$departmentName」中。';

  static String departmentMemberRemoved(
    String departmentName,
    String personName,
  ) => '已将「$personName」移出部门「$departmentName」。';
}

/// 逻辑删除规则：组织树上删除部门时必须显示的业务规则。
@immutable
class DepartmentDeletionRule {
  const DepartmentDeletionRule({
    required this.departmentName,
    required this.teamCount,
    required this.teamNames,
  });

  final String departmentName;
  final int teamCount;
  final List<String> teamNames;

  /// 规则条目：逐条可读，不依赖颜色单独表意。
  List<String> get lines {
    final lines = <String>[
      if (teamCount > 0)
        '下属 $teamCount 个团队（${teamNames.join('、')}）也会一并删除。'
      else
        '该部门当前没有团队。',
      '团队不会改属其他部门。',
      '用户、任务与日志记录保留。',
    ];
    return List<String>.unmodifiable(lines);
  }
}
