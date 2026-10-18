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
  static const String formHasErrors = '请先修正表单中标出的字段';
  static const String operationInProgress = '上一次维护操作仍在进行，请稍候再试';
  static const String noCandidateUsers =
      '当前没有可选的用户：本次读取未提供用户目录，或可见范围内没有符合条件的人员。';

  static String noDepartmentMemberCandidates(String departmentName) =>
      '当前没有可加入「$departmentName」的候选人员：候选来自真实用户目录与现有部门成员，已在部门中的人员不会重复出现。';

  static String noTeamMemberCandidates(String departmentName) =>
      '当前没有已归属「$departmentName」且尚未加入本团队的人员。'
      '请先在部门「$departmentName」的成员列表中添加其部门关系；'
      '普通成员需管理员或创始人先加入部门，部门老总只维护本人负责部门下团队负责人，'
      '再加入团队。';

  static String personNotInDirectory(String personName) =>
      '「$personName」不在本次可选的用户目录中，请重新选择。';

  /// 目标节点已不在当前读取结果里（例如刚被他人删除）：普通说法 + 下一步，
  /// 不回显内部标识（标识只进 `AppFailure.developerDetail`）。
  static const String departmentNotVisible = '该部门已不在当前可见范围内，请重新读取组织架构后再试。';

  static const String teamNotVisible = '该团队已不在当前可见范围内，请重新读取组织架构后再试。';

  /// 部门一致性：负责人与成员的用户—部门关系必须包含团队所属部门。
  /// 页面如实拒绝并说明，**不自动补建**部门关系。
  static String departmentConsistency(
    String personName,
    String departmentName,
  ) =>
      '「$personName」尚无「$departmentName」的用户—部门关系；本页不自动补建部门关系，'
      '请先在部门成员关系中维护其部门归属后再提交。';

  static String memberNotInTeam(String personName, String teamName) =>
      '「$personName」不在团队「$teamName」的当前成员列表中，请重新读取后再试。';

  static String memberAlreadyInTeam(String personName, String teamName) =>
      '「$personName」已经是团队「$teamName」的成员。';

  static String departmentMemberAlready(
    String personName,
    String departmentName,
  ) => '「$personName」已经是部门「$departmentName」的成员。';

  static String departmentMemberNotInDepartment(
    String personName,
    String departmentName,
  ) => '「$personName」不在部门「$departmentName」的当前成员列表中，请重新读取后再试。';

  static String departmentMemberOutsideDirectScope(
    String personName,
    String departmentName,
  ) =>
      '部门老总只能维护本人负责部门下团队负责人的部门关系；「$personName」不是「$departmentName」下团队的负责人，不能直接维护其部门归属。';

  /// 移除部门关系会破坏团队一致性时的可操作指引：列出用户仍涉及的团队及角色。
  static String departmentRemovalBlocked(
    String personName,
    String departmentName,
    List<String> teamRoles,
  ) =>
      '「$personName」仍涉及「$departmentName」下的团队：${teamRoles.join('、')}。'
      '移除其部门归属会破坏团队负责人/成员的部门一致性，服务端已拒绝本次操作。'
      '请先移除对应团队关系；若其仍是团队负责人，请先更换团队负责人，再移除部门归属。';
}

/// 维护动作成功后的如实说明（不夸大、不含未返回的字段）。
class OrgSuccessMessages {
  const OrgSuccessMessages._();

  static String departmentCreated(String name, String leaderName) =>
      '已创建部门「$name」，负责人：$leaderName。';

  static String departmentUpdated(String name, String leaderName) =>
      '已更新部门「$name」的名称与负责人（负责人：$leaderName）。';

  static String departmentDeleted(String name, int teamCount) =>
      '已逻辑删除部门「$name」：该部门与其下 $teamCount 个团队一并标记为已停用，'
      '不改属其他部门，用户、任务与日志记录保持保留。';

  static String teamCreated(
    String teamName,
    String departmentName,
    String leaderName,
  ) => '已在部门「$departmentName」下创建团队「$teamName」，负责人：$leaderName。';

  static String teamUpdated(
    String teamName,
    String departmentName,
    String leaderName,
  ) => '已更新部门「$departmentName」下的团队「$teamName」，负责人：$leaderName。';

  static String teamDeleted(String teamName, String departmentName) =>
      '已逻辑删除部门「$departmentName」下的团队「$teamName」：团队不再作为有效节点展示，'
      '成员关系、用户、任务与日志记录保持保留。';

  static String leaderAssigned(String teamName, String leaderName) =>
      '团队「$teamName」的负责人已任命为「$leaderName」。';

  static String memberAdded(String teamName, String personName) =>
      '已将「$personName」加入团队「$teamName」的成员关系。';

  static String memberRemoved(String teamName, String personName) =>
      '已移除「$personName」与团队「$teamName」的成员关系（用户与团队记录保留）。';

  static String departmentMemberAdded(
    String departmentName,
    String personName,
  ) => '已将「$personName」加入部门「$departmentName」的成员关系。';

  static String departmentMemberAlready(
    String departmentName,
    String personName,
  ) => '已确认「$personName」在部门「$departmentName」的成员关系（已存在，未重复写入）。';

  static String departmentMemberRemoved(
    String departmentName,
    String personName,
  ) => '已移除「$personName」与部门「$departmentName」的成员关系（用户与部门记录保留）。';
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
      '部门删除为逻辑删除：部门与其下全部团队一并标记为已停用，不物理删除记录。',
      if (teamCount > 0)
        '下属 $teamCount 个团队（${teamNames.join('、')}）将一并逻辑删除。'
      else
        '该部门当前没有下属团队。',
      '团队不会改属其他部门，部门与团队的已有关系记录保留。',
      '该操作不删除用户、任务或日志。',
    ];
    return List<String>.unmodifiable(lines);
  }
}
