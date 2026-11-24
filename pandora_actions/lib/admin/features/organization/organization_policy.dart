import 'package:flutter/foundation.dart';

import 'organization_models.dart';

/// 组织维护资格判定（`frontend--admin-organization` + `backend--role-permission`）。
///
/// 规则要点：
/// - 管理员与创始人保留全局组织维护能力；
/// - 部门老总只维护**本人负责部门**，部门内能否查看或增改仍按职位权限矩阵；
/// - 团队长只维护**本人负责团队**的成员，不创建团队、不任命负责人、不改属部门；
/// - 任何角色都没有“团队改属部门”的入口；
/// - 管理员、创始人、未知身份和已离职人员不能进入普通组织槽位；
///   其他在职人员可在源/目标权限允许时调任，角色由新任命派生；
/// - “本人负责”以读取结果中的负责人事实为据，不按职位名称放行；职位未知一律不放行。
///
/// 前端入口只是按资格提供动作；服务端仍是唯一授权方，前端可见性不构成权限。
@immutable
class OrganizationPolicy {
  const OrganizationPolicy({
    required this.viewer,
    this.ledDepartmentIds = const <String>{},
    this.ledDepartmentNames = const <String>[],
    this.ledTeamIds = const <String>{},
    this.ledTeamNames = const <String>[],
  });

  /// 从读取结果推导“本人负责”事实：部门/团队的负责人字段就是资源本身关联人。
  factory OrganizationPolicy.fromSnapshot(
    OrganizationViewer viewer,
    OrganizationSnapshot snapshot,
  ) {
    final ledDepartmentIds = <String>{};
    final ledDepartmentNames = <String>[];
    final ledTeamIds = <String>{};
    final ledTeamNames = <String>[];
    if (viewer.isKnown) {
      for (final department in snapshot.departments) {
        if (department.leader?.id == viewer.userId) {
          ledDepartmentIds.add(department.id);
          ledDepartmentNames.add(department.name);
        }
        for (final team in department.teams) {
          if (team.leader?.id == viewer.userId) {
            ledTeamIds.add(team.id);
            ledTeamNames.add(team.name);
          }
        }
      }
    }
    return OrganizationPolicy(
      viewer: viewer,
      ledDepartmentIds: Set<String>.unmodifiable(ledDepartmentIds),
      ledDepartmentNames: List<String>.unmodifiable(ledDepartmentNames),
      ledTeamIds: Set<String>.unmodifiable(ledTeamIds),
      ledTeamNames: List<String>.unmodifiable(ledTeamNames),
    );
  }

  final OrganizationViewer viewer;
  final Set<String> ledDepartmentIds;
  final List<String> ledDepartmentNames;
  final Set<String> ledTeamIds;
  final List<String> ledTeamNames;

  /// 部门创建：仅管理员或创始人（`backend--department`）。
  bool get canCreateDepartment => viewer.position.isAdminLevel;

  /// 部门名称与负责人修改：按部门修改矩阵与本人负责部门范围判定。
  ///
  /// 管理员/创始人任意部门；部门老总本人负责部门；团队长与员工不提供。
  bool canEditDepartment(OrgDepartment department) {
    if (viewer.position.isAdminLevel) return true;
    if (viewer.position == OrgPosition.departmentHead) {
      return ledDepartmentIds.contains(department.id);
    }
    return false;
  }

  /// 部门删除：仍仅管理员或创始人，不因部门修改资格而扩大。
  bool get canDeleteDepartment => viewer.position.isAdminLevel;

  /// 横向维护范围：管理员/创始人任意部门；部门老总仅本人负责部门。
  ///
  /// 这里只判断组织范围，不判断目标人员职位；候选与新增另用
  /// [canAddDepartmentMember]。
  bool canManageDepartmentMembers(OrgDepartment department) {
    if (viewer.position.isAdminLevel) return true;
    if (viewer.position == OrgPosition.departmentHead) {
      return ledDepartmentIds.contains(department.id);
    }
    return false;
  }

  /// 移除既有部门关系或展示成员行时使用：只看组织范围。
  bool canManageDepartmentMember(OrgDepartment department, OrgPerson person) =>
      canManageDepartmentMembers(department);

  /// 新增部门关系：同时要求组织范围与目标人员职位上限。
  bool canAddDepartmentMember(OrgDepartment department, OrgPerson person) =>
      canManageDepartmentMembers(department) &&
      person.isEnabled &&
      person.position.canBeDepartmentParticipant;

  /// 在部门 [department] 下新建团队。
  bool canCreateTeamIn(OrgDepartment department) {
    if (viewer.position.isAdminLevel) return true;
    if (viewer.position == OrgPosition.departmentHead) {
      return ledDepartmentIds.contains(department.id);
    }
    return false;
  }

  /// 任命/更换团队 [team] 的负责人（横向范围；目标职位另用 [canUseTeamLeader]）。
  bool canAssignTeamLeader(OrgTeam team) {
    if (viewer.position.isAdminLevel) return true;
    if (viewer.position == OrgPosition.departmentHead) {
      return ledDepartmentIds.contains(team.departmentId);
    }
    return false;
  }

  /// 修改团队名称：管理员/创始人任意团队；部门老总本人负责部门；
  /// 团队长本人负责团队；员工不提供。
  bool canRenameTeam(OrgTeam team) {
    if (viewer.position.isAdminLevel) return true;
    if (viewer.position == OrgPosition.departmentHead) {
      return ledDepartmentIds.contains(team.departmentId);
    }
    if (viewer.position == OrgPosition.teamLeader) {
      return ledTeamIds.contains(team.id);
    }
    return false;
  }

  /// 维护团队 [team] 的成员关系（横向范围）。
  ///
  /// 管理员/创始人任意团队；部门老总本人负责部门内团队；团队长本人负责团队。
  /// 目标人员职位上限另用 [canAddTeamMember]。
  bool canManageMembers(OrgTeam team) {
    if (viewer.position.isAdminLevel) return true;
    if (viewer.position == OrgPosition.departmentHead) {
      return ledDepartmentIds.contains(team.departmentId);
    }
    if (viewer.position == OrgPosition.teamLeader) {
      return ledTeamIds.contains(team.id);
    }
    return false;
  }

  /// 新增团队成员：同时要求横向范围与目标人员职位上限。
  bool canAddTeamMember(OrgTeam team, OrgPerson person) =>
      canManageMembers(team) &&
      person.isEnabled &&
      person.position.canBeTeamParticipant;

  /// 有效普通人员可经合法任命担任部门负责人。
  bool canUseDepartmentLeader(OrgPerson person) =>
      person.isEnabled && person.position.canBeDepartmentParticipant;

  /// 有效普通人员可经合法调任担任团队负责人。
  bool canUseTeamLeader(OrgPerson person) =>
      person.isEnabled && person.position.canBeDepartmentParticipant;

  /// 改属团队部门：任何角色都不提供该入口（`backend--team` 返回 `FORBIDDEN`）。
  bool get canChangeTeamDepartment => false;

  @override
  bool operator ==(Object other) =>
      other is OrganizationPolicy &&
      other.viewer == viewer &&
      setEquals(other.ledDepartmentIds, ledDepartmentIds) &&
      listEquals(other.ledDepartmentNames, ledDepartmentNames) &&
      setEquals(other.ledTeamIds, ledTeamIds) &&
      listEquals(other.ledTeamNames, ledTeamNames);

  @override
  int get hashCode => Object.hash(
    viewer,
    Object.hashAllUnordered(ledDepartmentIds),
    Object.hashAll(ledDepartmentNames),
    Object.hashAllUnordered(ledTeamIds),
    Object.hashAll(ledTeamNames),
  );
}
