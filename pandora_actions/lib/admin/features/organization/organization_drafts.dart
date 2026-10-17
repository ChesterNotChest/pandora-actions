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
