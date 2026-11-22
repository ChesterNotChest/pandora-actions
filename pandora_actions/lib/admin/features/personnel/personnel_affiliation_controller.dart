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
    required this.person,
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
    if (person == null) {
      throw AppFailure.malformedResponse(message: '未能读取该人员的组织归属，请重试。');
    }
    if (person.departmentId != null &&
        snapshot.departmentOf(person.departmentId!) == null) {
      throw AppFailure.malformedResponse(message: '人员所属部门无法读取，请重试。');
    }
    if (person.teamId != null && snapshot.teamOf(person.teamId!) == null) {
      throw AppFailure.malformedResponse(message: '人员所属团队无法读取，请重试。');
    }
    final knownDepartmentId = person.departmentId;
    final departments = <OrgDepartment>[
      for (final department in snapshot.departments)
        if (knownDepartmentId == department.id) department,
    ]..sort((a, b) => a.name.compareTo(b.name));
    return PersonnelAffiliation(
      userId: userId,
      person: person,
      departments: List<OrgDepartment>.unmodifiable(departments),
      teamsLed: snapshot.teamsLedBy(userId),
      teamsJoined: [
        for (final department in snapshot.departments)
          for (final team in department.teams)
            if (person.teamId == team.id &&
                person.departmentId == team.departmentId)
              team,
      ],
      policy: OrganizationPolicy.fromSnapshot(overview.viewer, snapshot),
    );
  }

  final String userId;

  /// 目标人员在组织读取结果中的职位事实；缺失时按未知处理，不授予写入口。
  final OrgPerson person;

  final List<OrgDepartment> departments;
  final List<OrgTeam> teamsLed;
  final List<OrgTeam> teamsJoined;
  final OrganizationPolicy policy;

  bool get isEmpty =>
      departments.isEmpty && teamsLed.isEmpty && teamsJoined.isEmpty;

  /// 可进入部门成员维护：组织范围允许，且目标人员职位不超过部门层级。
  bool canManageDepartment(OrgDepartment department) =>
      person.isEnabled && policy.canAddDepartmentMember(department, person);

  /// 可进入团队维护：组织范围允许，且目标人员职位不超过团队层级。
  bool canManageTeam(OrgTeam team) =>
      person.isEnabled && policy.canAddTeamMember(team, person);

  /// 当前身份能否为该人员分配一个部门（用于“暂无归属”时的下一步）。
  ///
  /// 只按职位上限与横向组织范围判断：管理员/创始人任意部门；部门老总
  /// 本人负责部门；团队长与员工没有部门关系写资格。管理员/创始人目标
  /// 与未知职位不提供分配入口。
  bool get canAssignAnyDepartment {
    if (!person.isEnabled || !person.position.canBeDepartmentParticipant) {
      return false;
    }
    if (policy.viewer.position.isAdminLevel) return true;
    if (policy.viewer.position != OrgPosition.departmentHead) return false;
    return policy.ledDepartmentIds.isNotEmpty;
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
    _affiliation = null;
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
