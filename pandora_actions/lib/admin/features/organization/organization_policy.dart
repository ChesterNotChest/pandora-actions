import 'package:flutter/foundation.dart';

import 'organization_models.dart';

/// 组织维护资格判定（`frontend--admin-organization` Requirement 1 + `backend--team`、
/// `backend--user-team`、`backend--department`、`backend--role-permission`）。
///
/// 规则要点：
/// - 管理员与创始人保留全局组织维护能力；
/// - 部门老总只维护**本人负责部门**下的团队与负责人，不直接维护普通成员、不创建部门；
/// - 团队长只维护**本人负责团队**的成员，不创建团队、不任命负责人、不改属部门；
/// - 任何角色都没有“团队改属部门”的入口；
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
    this.teamLeaderIdsByDepartment = const <String, Set<String>>{},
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
    final teamLeaderIdsByDepartment = <String, Set<String>>{};
    if (viewer.isKnown) {
      for (final department in snapshot.departments) {
        if (department.leader?.id == viewer.userId) {
          ledDepartmentIds.add(department.id);
          ledDepartmentNames.add(department.name);
        }
        final leaderIds = <String>{
          for (final team in department.teams)
            if (team.leader != null) team.leader!.id,
        };
        if (leaderIds.isNotEmpty) {
          teamLeaderIdsByDepartment[department.id] = Set<String>.unmodifiable(
            leaderIds,
          );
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
      teamLeaderIdsByDepartment: Map<String, Set<String>>.unmodifiable(
        teamLeaderIdsByDepartment,
      ),
    );
  }

  final OrganizationViewer viewer;
  final Set<String> ledDepartmentIds;
  final List<String> ledDepartmentNames;
  final Set<String> ledTeamIds;
  final List<String> ledTeamNames;

  /// 各可见部门下团队的负责人用户 id（部门事实，供部门老总候选过滤）。
  final Map<String, Set<String>> teamLeaderIdsByDepartment;

  /// 部门创建：仅管理员或创始人（`backend--department`）。
  bool get canCreateDepartment => viewer.position.isAdminLevel;

  /// 部门记录维护（名称、部门负责人、逻辑删除）：仅管理员或创始人。
  ///
  /// 部门老总在服务端可修改本人负责部门，本页按最小范围只开放下属团队与负责人维护，
  /// 部门记录本身交给管理员/创始人（前端更窄，不越权）。
  bool get canManageDepartmentRecords => viewer.position.isAdminLevel;

  /// 维护部门 [department] 的用户—部门成员关系。
  ///
  /// 管理员/创始人任意部门；部门老总仅本人负责部门，且目标范围受
  /// [canManageDepartmentMember] 再收紧到该部门下团队负责人。
  bool canManageDepartmentMembers(OrgDepartment department) {
    if (viewer.position.isAdminLevel) return true;
    if (viewer.position == OrgPosition.departmentHead) {
      return ledDepartmentIds.contains(department.id);
    }
    return false;
  }

  /// 是否可以维护 [person] 与 [department] 的这一条部门关系。
  ///
  /// 部门老总只能维护本人负责部门下**团队负责人**的部门关系；普通成员、
  /// 团队长本人、其它部门一律不放行。管理员/创始人保留全局能力。
  bool canManageDepartmentMember(OrgDepartment department, OrgPerson person) {
    if (viewer.position.isAdminLevel) return true;
    if (viewer.position != OrgPosition.departmentHead) return false;
    if (!ledDepartmentIds.contains(department.id)) return false;
    return teamLeaderIdsByDepartment[department.id]?.contains(person.id) ??
        false;
  }

  /// 该人员是否属于部门老总可维护的「本部门团队负责人」范围。
  bool isDepartmentTeamLeaderScope(OrgDepartment department, String userId) =>
      teamLeaderIdsByDepartment[department.id]?.contains(userId) ?? false;

  /// 在部门 [department] 下新建团队。
  bool canCreateTeamIn(OrgDepartment department) {
    if (viewer.position.isAdminLevel) return true;
    if (viewer.position == OrgPosition.departmentHead) {
      return ledDepartmentIds.contains(department.id);
    }
    return false;
  }

  /// 任命/更换团队 [team] 的负责人。
  bool canAssignTeamLeader(OrgTeam team) {
    if (viewer.position.isAdminLevel) return true;
    if (viewer.position == OrgPosition.departmentHead) {
      return ledDepartmentIds.contains(team.departmentId);
    }
    return false;
  }

  /// 维护团队 [team] 的成员关系。
  ///
  /// 部门老总即使是该团队的部门负责人也不得直接维护普通成员。
  bool canManageMembers(OrgTeam team) {
    if (viewer.position.isAdminLevel) return true;
    if (viewer.position == OrgPosition.departmentHead) return false;
    if (viewer.position == OrgPosition.teamLeader) {
      return ledTeamIds.contains(team.id);
    }
    return false;
  }

  /// 改属团队部门：任何角色都不提供该入口（`backend--team` 返回 `FORBIDDEN`）。
  bool get canChangeTeamDepartment => false;

  @override
  bool operator ==(Object other) =>
      other is OrganizationPolicy &&
      other.viewer == viewer &&
      setEquals(other.ledDepartmentIds, ledDepartmentIds) &&
      listEquals(other.ledDepartmentNames, ledDepartmentNames) &&
      setEquals(other.ledTeamIds, ledTeamIds) &&
      listEquals(other.ledTeamNames, ledTeamNames) &&
      mapEquals(other.teamLeaderIdsByDepartment, teamLeaderIdsByDepartment);

  @override
  int get hashCode => Object.hash(
    viewer,
    Object.hashAllUnordered(ledDepartmentIds),
    Object.hashAll(ledDepartmentNames),
    Object.hashAllUnordered(ledTeamIds),
    Object.hashAll(ledTeamNames),
    Object.hashAllUnordered(
      teamLeaderIdsByDepartment.entries.map(
        (entry) => Object.hash(entry.key, Object.hashAllUnordered(entry.value)),
      ),
    ),
  );
}
