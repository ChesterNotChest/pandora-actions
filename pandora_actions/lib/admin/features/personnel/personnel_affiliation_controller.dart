import 'package:flutter/foundation.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';

import '../organization/organization_models.dart';
import '../organization/organization_policy.dart';
import '../organization/organization_repository.dart';

/// 单个人员的组织归属快照：由共享的组织读取结果派生，不复制关系状态。
@immutable
class PersonnelAffiliation {
  const PersonnelAffiliation({
    required this.userId,
    required this.departments,
    required this.teamsLed,
    required this.teamsJoined,
    required this.policy,
  });

  factory PersonnelAffiliation.fromOverview({
    required String userId,
    required OrganizationOverview overview,
  }) {
    final snapshot = overview.snapshot;
    final person = snapshot.personOf(userId);
    final knownDepartmentIds = person?.departmentIds;
    final departments = <OrgDepartment>[
      for (final department in snapshot.departments)
        if (department.hasMember(userId) ||
            (knownDepartmentIds?.contains(department.id) ?? false))
          department,
    ]..sort((a, b) => a.name.compareTo(b.name));
    return PersonnelAffiliation(
      userId: userId,
      departments: List<OrgDepartment>.unmodifiable(departments),
      teamsLed: snapshot.teamsLedBy(userId),
      teamsJoined: snapshot.teamsJoinedBy(userId),
      policy: OrganizationPolicy.fromSnapshot(overview.viewer, snapshot),
    );
  }

  final String userId;
  final List<OrgDepartment> departments;
  final List<OrgTeam> teamsLed;
  final List<OrgTeam> teamsJoined;
  final OrganizationPolicy policy;

  bool get isEmpty =>
      departments.isEmpty && teamsLed.isEmpty && teamsJoined.isEmpty;

  /// 可进入部门成员维护：管理员/创始人任意部门；部门老总仅本人部门的团队负责人。
  bool canManageDepartment(OrgDepartment department) =>
      policy.canManageDepartmentMember(department, _personFor(department));

  /// 可进入团队维护：管理员/创始人任意团队；团队长仅本人负责团队。
  bool canManageTeam(OrgTeam team) => policy.canManageMembers(team);

  /// 当前身份能否为该人员分配一个部门（用于“暂无归属”时的下一步）。
  ///
  /// 部门老总只能维护本部门下团队负责人；人员没有部门归属但仍是这些团队的
  /// 负责人时，才显示分配入口，避免把普通员工指向不可操作的页面。
  bool get canAssignAnyDepartment {
    if (policy.viewer.position.isAdminLevel) return true;
    if (policy.viewer.position != OrgPosition.departmentHead) return false;
    if (policy.ledDepartmentIds.isEmpty) return false;
    return teamsLed.any(
      (team) => policy.ledDepartmentIds.contains(team.departmentId),
    );
  }

  /// 该人员在部门下的角色文本。
  String departmentRole(OrgDepartment department) {
    if (department.leader?.id == userId) return '部门负责人';
    return '部门成员';
  }

  /// 该人员在团队下的角色文本；负责人和成员关系可同时存在。
  String teamRole(OrgTeam team) {
    final isLeader = team.leader?.id == userId;
    final isMember = team.hasMember(userId);
    if (isLeader && isMember) return '团队负责人（同时也是成员）';
    if (isLeader) return '团队负责人';
    if (isMember) return '团队成员';
    return '未关联';
  }

  /// 该人员归属的团队（去重），按部门名、团队名稳定排序。
  List<OrgTeam> get teams {
    final byId = <String, OrgTeam>{};
    for (final team in <OrgTeam>[...teamsLed, ...teamsJoined]) {
      byId[team.id] = team;
    }
    final result = byId.values.toList()
      ..sort((a, b) {
        final departmentA = _departmentOfTeam(a, departments)?.name ?? '';
        final departmentB = _departmentOfTeam(b, departments)?.name ?? '';
        final byDepartment = departmentA.compareTo(departmentB);
        return byDepartment != 0 ? byDepartment : a.name.compareTo(b.name);
      });
    return List<OrgTeam>.unmodifiable(result);
  }

  OrgDepartment? departmentOfTeam(OrgTeam team) {
    for (final department in departments) {
      if (department.id == team.departmentId) return department;
    }
    return null;
  }

  OrgPerson _personFor(OrgDepartment department) {
    for (final member in department.members) {
      if (member.id == userId) return member;
    }
    return OrgPerson(id: userId, name: userId);
  }

  static OrgDepartment? _departmentOfTeam(
    OrgTeam team,
    List<OrgDepartment> departments,
  ) {
    for (final department in departments) {
      if (department.id == team.departmentId) return department;
    }
    return null;
  }
}

/// 人员详情的归属读取控制器。
///
/// - 只读、可重试；空归属是成功结果，不提供失败重试；
/// - 使用 epoch 忽略旧人员的迟到响应；
/// - 读取完整的组织快照以复用 [OrganizationPolicy]，不定义第二套资格规则。
class PersonnelAffiliationController extends ChangeNotifier {
  PersonnelAffiliationController({required this.repository});

  final OrganizationRepository repository;

  String? _userId;
  PersonnelAffiliation? _affiliation;
  AppFailure? _failure;
  bool _loading = false;
  bool _disposed = false;
  int _epoch = 0;

  String? get userId => _userId;
  PersonnelAffiliation? get affiliation => _affiliation;
  AppFailure? get failure => _failure;
  String? get errorMessage => _failure?.userMessage;
  bool get isLoading => _loading;
  bool get hasLoaded => _affiliation != null;
  bool get isEmpty => _affiliation?.isEmpty ?? false;

  Future<void> load(String userId) async {
    _userId = userId;
    _epoch += 1;
    final epoch = _epoch;
    _loading = true;
    _failure = null;
    _notify();
    try {
      final overview = await repository.loadOverview();
      if (epoch != _epoch) return;
      _affiliation = PersonnelAffiliation.fromOverview(
        userId: userId,
        overview: overview,
      );
    } on AppFailure catch (failure) {
      if (epoch != _epoch) return;
      _failure = failure;
    } on Object catch (error) {
      if (epoch != _epoch) return;
      _failure = AppFailure.unknown(cause: error);
    } finally {
      if (epoch == _epoch) {
        _loading = false;
        _notify();
      }
    }
  }

  Future<void> retry() async {
    final id = _userId;
    if (id == null) return;
    await load(id);
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }
}
