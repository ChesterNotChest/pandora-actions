import 'package:flutter/foundation.dart';

/// 组织维护动作的**应用层草稿/意图**。
///
/// 这些类型只描述“页面要做什么”，不是请求 DTO：不含路径、方法、字段编码或序列化逻辑。
/// 真实适配器按服务端派生契约把草稿映射为具体调用。
/// 依据 `backend--department`、`backend--team`、`backend--user-team`。

/// 新建部门并任命部门负责人（`backend--department`：管理员或创始人）。
@immutable
class NewDepartmentDraft {
  const NewDepartmentDraft({required this.name, required this.leaderUserId});

  final String name;
  final String leaderUserId;
}

/// 修改部门名称与部门负责人。
@immutable
class DepartmentUpdateDraft {
  const DepartmentUpdateDraft({
    required this.departmentId,
    required this.name,
    required this.leaderUserId,
  });

  final String departmentId;
  final String name;
  final String leaderUserId;
}

/// 逻辑删除部门：其下团队一并逻辑删除，不改属其他部门。
@immutable
class DepartmentDeletion {
  const DepartmentDeletion({required this.departmentId});

  final String departmentId;
}

/// 在指定部门下新建团队并任命负责人（部门不可在后续变更）。
@immutable
class NewTeamDraft {
  const NewTeamDraft({
    required this.departmentId,
    required this.name,
    required this.leaderUserId,
  });

  final String departmentId;
  final String name;
  final String leaderUserId;
}

/// 修改团队名称与（可空的）负责人；团队所属部门不可变更。
@immutable
class TeamUpdateDraft {
  const TeamUpdateDraft({
    required this.teamId,
    required this.name,
    required this.leaderUserId,
  });

  final String teamId;
  final String name;

  /// 空串表示清空负责人。
  final String leaderUserId;
}

/// 仅修改团队名称；不包含负责人或所属部门字段。
@immutable
class TeamRenameDraft {
  const TeamRenameDraft({required this.teamId, required this.name});

  final String teamId;
  final String name;
}

/// 逻辑删除团队：成员关系与用户/任务记录保留。
@immutable
class TeamDeletion {
  const TeamDeletion({required this.teamId});

  final String teamId;
}

/// 任命/更换团队负责人。
@immutable
class LeaderAssignment {
  const LeaderAssignment({required this.teamId, required this.leaderUserId});

  final String teamId;
  final String leaderUserId;
}

/// 为团队新增成员关系。
@immutable
class MemberAddition {
  const MemberAddition({required this.teamId, required this.userId});

  final String teamId;
  final String userId;
}

/// 移除团队成员关系（不删除用户或团队记录）。
@immutable
class MemberRemoval {
  const MemberRemoval({required this.teamId, required this.userId});

  final String teamId;
  final String userId;
}

/// 为用户新增一条部门归属（`backend--user-department`，多对多按对写入）。
@immutable
class DepartmentMemberAddition {
  const DepartmentMemberAddition({
    required this.departmentId,
    required this.userId,
  });

  final String departmentId;
  final String userId;
}

/// 按「用户 + 部门」对移除一条部门归属；不删除用户或部门记录。
@immutable
class DepartmentMemberRemoval {
  const DepartmentMemberRemoval({
    required this.departmentId,
    required this.userId,
  });

  final String departmentId;
  final String userId;
}
