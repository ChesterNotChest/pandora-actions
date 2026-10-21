import 'package:flutter/foundation.dart';

/// 组织架构页（`frontend--admin-organization`）的应用层视图模型。
///
/// 这些类型是页面自己的**应用层端口数据**：不是 OpenAPI 请求/响应 DTO，
/// 不参与任何序列化。端点、字段名与分页方式由服务端派生契约确定后，
/// 再由适配器映射到这里的形状。
///
/// 依据：
/// - `openspec/specs/frontend--admin-organization/spec.md`
/// - `openspec/specs/backend--department/spec.md`
/// - `openspec/specs/backend--team/spec.md`
/// - `openspec/specs/backend--user-team/spec.md`
/// - `openspec/specs/backend--user-department/spec.md`
/// - `openspec/specs/backend--role-permission/spec.md`

/// 职位显示语义（不是 API 枚举，不序列化）。
enum OrgPosition {
  admin('管理员'),
  founder('创始人'),
  departmentHead('部门老总'),
  teamLeader('团队长'),
  employee('员工'),
  unknown('职位未知');

  const OrgPosition(this.label);

  /// 完整职位文本：职位影响维护资格，必须与权限结论一并显示。
  final String label;

  /// 兼容后端既有字面量；无法识别返回 [unknown]，不猜测、也不授予维护资格。
  static OrgPosition parse(Object? raw) {
    if (raw is! String) return OrgPosition.unknown;
    final value = raw.trim();
    for (final position in OrgPosition.values) {
      if (position.label == value) return position;
    }
    switch (value) {
      case 'ADMIN':
      case 'admin':
        return OrgPosition.admin;
      case 'FOUNDER':
      case 'founder':
        return OrgPosition.founder;
      case 'DEPT_HEAD':
      case 'DEPARTMENT_HEAD':
      case 'dept_head':
      case 'department_head':
        return OrgPosition.departmentHead;
      case 'TEAM_LEADER':
      case 'TEAM_LEAD':
      case 'team_leader':
      case 'team_lead':
        return OrgPosition.teamLeader;
      case 'EMPLOYEE':
      case 'employee':
        return OrgPosition.employee;
      default:
        return OrgPosition.unknown;
    }
  }

  /// 管理员与创始人同级（`backend--user` 的职位层级），二者保留全局组织维护能力。
  bool get isAdminLevel =>
      this == OrgPosition.admin || this == OrgPosition.founder;

  /// 管理端准入资格：管理员、创始人、部门老总、团队长（`backend--role-permission`）。
  bool get canEnterAdminWorkspace =>
      this == OrgPosition.admin ||
      this == OrgPosition.founder ||
      this == OrgPosition.departmentHead ||
      this == OrgPosition.teamLeader;

  /// 可被纳入部门或担任部门负责人的职位上限：管理员与创始人不可。
  bool get canBeDepartmentParticipant =>
      this == OrgPosition.departmentHead ||
      this == OrgPosition.teamLeader ||
      this == OrgPosition.employee;

  /// 可被纳入团队或担任团队负责人的职位上限：部门老总及以上不可。
  bool get canBeTeamParticipant =>
      this == OrgPosition.teamLeader || this == OrgPosition.employee;
}

/// 组织关系中的用户摘要（负责人、成员、候选人员）。
@immutable
class OrgPerson {
  const OrgPerson({
    required this.id,
    required this.name,
    this.position = OrgPosition.unknown,
    this.departmentIds,
  });

  final String id;
  final String name;
  final OrgPosition position;

  /// 已知的用户—部门关系部门 id 集合（`backend--user-department`）。
  ///
  /// `null` 表示本次读取未提供该事实（未知）：一致性校验不据此拒绝，交由后端判定；
  /// 空集合表示明确不归属任何部门。两种情形不得混为一谈，也不得用空集合冒充未知。
  final Set<String>? departmentIds;

  /// 与团队所属部门的一致性结论：`true`/`false` 为已知结论，`null` 为未知。
  bool? membershipIn(String departmentId) {
    final known = departmentIds;
    if (known == null) return null;
    return known.contains(departmentId);
  }

  /// 选择控件与只读行的显示名；职位未知时只显示姓名，不猜职位。
  String get displayLabel =>
      position == OrgPosition.unknown ? name : '$name（${position.label}）';

  /// 用已知的部门归属事实回填摘要（适配器读取用户—部门关系后使用）。
  ///
  /// 不传参数表示保留原事实；[departmentIds] 为 `null` 表示事实未知。
  OrgPerson withDepartmentIds(Set<String>? departmentIds) => OrgPerson(
    id: id,
    name: name,
    position: position,
    departmentIds: departmentIds,
  );

  @override
  bool operator ==(Object other) =>
      other is OrgPerson &&
      other.id == id &&
      other.name == name &&
      other.position == position &&
      setEquals(other.departmentIds, departmentIds);

  @override
  int get hashCode => Object.hash(
    id,
    name,
    position,
    departmentIds == null ? null : Object.hashAllUnordered(departmentIds!),
  );

  @override
  String toString() => 'OrgPerson($id, $name, ${position.label})';
}

/// 团队：显式归属一个部门，负责人与成员分别来自团队实体与用户—团队关系。
@immutable
class OrgTeam {
  const OrgTeam({
    required this.id,
    required this.name,
    required this.departmentId,
    this.leader,
    this.members = const <OrgPerson>[],
  });

  final String id;
  final String name;

  /// 团队所属部门（`backend--team` 的显式关联）；任何角色都不得改属。
  final String departmentId;

  final OrgPerson? leader;

  /// 团队成员（`backend--user-team` 的关系事实），不替代负责人字段。
  final List<OrgPerson> members;

  int get memberCount => members.length;

  bool hasMember(String userId) => members.any((member) => member.id == userId);

  @override
  bool operator ==(Object other) =>
      other is OrgTeam &&
      other.id == id &&
      other.name == name &&
      other.departmentId == departmentId &&
      other.leader == leader &&
      listEquals(other.members, members);

  @override
  int get hashCode =>
      Object.hash(id, name, departmentId, leader, Object.hashAll(members));

  @override
  String toString() =>
      'OrgTeam($id, $name, dept=$departmentId, members=${members.length})';
}

/// 部门：包含其下团队、部门负责人事实与用户—部门成员关系。
@immutable
class OrgDepartment {
  const OrgDepartment({
    required this.id,
    required this.name,
    this.leader,
    this.teams = const <OrgTeam>[],
    this.members = const <OrgPerson>[],
  });

  final String id;
  final String name;
  final OrgPerson? leader;
  final List<OrgTeam> teams;

  /// 部门成员（`backend--user-department` 的真实关系事实）。
  final List<OrgPerson> members;

  int get teamCount => teams.length;

  int get memberCount => members.length;

  bool hasMember(String userId) => members.any((member) => member.id == userId);

  @override
  bool operator ==(Object other) =>
      other is OrgDepartment &&
      other.id == id &&
      other.name == name &&
      other.leader == leader &&
      listEquals(other.teams, teams) &&
      listEquals(other.members, members);

  @override
  int get hashCode => Object.hash(
    id,
    name,
    leader,
    Object.hashAll(teams),
    Object.hashAll(members),
  );

  @override
  String toString() =>
      'OrgDepartment($id, $name, teams=${teams.length}, members=${members.length})';
}

/// 一次组织架构读取的完整结果（按查看权限过滤后的真实数据）。
@immutable
class OrganizationSnapshot {
  const OrganizationSnapshot({
    required this.departments,
    this.directory = const <OrgPerson>[],
    this.isPartial = false,
    this.partialReason,
  });

  /// 空集合是成功的读取结果，不是失败，也不得以占位部门填充。
  static const OrganizationSnapshot empty = OrganizationSnapshot(
    departments: <OrgDepartment>[],
  );

  final List<OrgDepartment> departments;

  /// 负责人任命与成员维护的候选人员（已按查看权限过滤；未提供时为空）。
  final List<OrgPerson> directory;

  /// 适配器只能取到部分可见数据时置 `true`，并由 [partialReason] 说明原因；
  /// 页面据此如实提示，不把部分结果当成完整组织。
  final bool isPartial;
  final String? partialReason;

  bool get isEmpty => departments.isEmpty;

  int get teamCount => departments.fold<int>(
    0,
    (total, department) => total + department.teams.length,
  );

  OrgDepartment? departmentOf(String id) {
    for (final department in departments) {
      if (department.id == id) return department;
    }
    return null;
  }

  OrgTeam? teamOf(String id) {
    for (final department in departments) {
      for (final team in department.teams) {
        if (team.id == id) return team;
      }
    }
    return null;
  }

  OrgDepartment? departmentOfTeam(String teamId) {
    for (final department in departments) {
      for (final team in department.teams) {
        if (team.id == teamId) return department;
      }
    }
    return null;
  }

  /// 用户目录按姓名稳定排序（同姓名按 id），供选择控件稳定呈现。
  List<OrgPerson> get sortedDirectory {
    final sorted = List<OrgPerson>.of(directory)
      ..sort((a, b) {
        final byName = a.name.compareTo(b.name);
        return byName != 0 ? byName : a.id.compareTo(b.id);
      });
    return List<OrgPerson>.unmodifiable(sorted);
  }

  OrgPerson? personOf(String id) {
    for (final person in directory) {
      if (person.id == id) return person;
    }
    for (final department in departments) {
      final leader = department.leader;
      if (leader != null && leader.id == id) return leader;
      for (final member in department.members) {
        if (member.id == id) return member;
      }
      for (final team in department.teams) {
        final teamLeader = team.leader;
        if (teamLeader != null && teamLeader.id == id) return teamLeader;
        for (final member in team.members) {
          if (member.id == id) return member;
        }
      }
    }
    return null;
  }

  /// 用户可见的组织归属（部门端事实），按部门名称稳定排序。
  List<OrgDepartment> departmentsOfPerson(String userId) {
    final result = <OrgDepartment>[
      for (final department in departments)
        if (department.hasMember(userId)) department,
    ]..sort((a, b) => a.name.compareTo(b.name));
    return List<OrgDepartment>.unmodifiable(result);
  }

  /// 用户负责的团队（负责人事实），按部门名称、团队名称稳定排序。
  List<OrgTeam> teamsLedBy(String userId) {
    final result =
        <OrgTeam>[
          for (final department in departments)
            for (final team in department.teams)
              if (team.leader?.id == userId) team,
        ]..sort((a, b) {
          final byDepartment = (departmentOfTeam(a.id)?.name ?? '').compareTo(
            departmentOfTeam(b.id)?.name ?? '',
          );
          return byDepartment != 0 ? byDepartment : a.name.compareTo(b.name);
        });
    return List<OrgTeam>.unmodifiable(result);
  }

  /// 用户以成员关系加入的团队，按部门名称、团队名称稳定排序。
  List<OrgTeam> teamsJoinedBy(String userId) {
    final result =
        <OrgTeam>[
          for (final department in departments)
            for (final team in department.teams)
              if (team.hasMember(userId)) team,
        ]..sort((a, b) {
          final byDepartment = (departmentOfTeam(a.id)?.name ?? '').compareTo(
            departmentOfTeam(b.id)?.name ?? '',
          );
          return byDepartment != 0 ? byDepartment : a.name.compareTo(b.name);
        });
    return List<OrgTeam>.unmodifiable(result);
  }

  /// 部门下团队的负责人（去重），供部门老总的部门关系候选用。
  List<OrgPerson> teamLeadersOfDepartment(String departmentId) {
    final department = departmentOf(departmentId);
    if (department == null) return const <OrgPerson>[];
    final byId = <String, OrgPerson>{};
    for (final team in department.teams) {
      final leader = team.leader;
      if (leader != null) byId[leader.id] = leader;
    }
    final result = byId.values.toList()
      ..sort((a, b) => a.name.compareTo(b.name));
    return List<OrgPerson>.unmodifiable(result);
  }

  /// 用户是否为部门下任一团队的负责人。
  bool personLeadsTeamOfDepartment(String userId, String departmentId) {
    final department = departmentOf(departmentId);
    if (department == null) return false;
    return department.teams.any((team) => team.leader?.id == userId);
  }

  /// 用户在该部门下负责或加入的团队（用于移除部门关系时解释约束）。
  List<OrgTeam> teamsOfPersonInDepartment(String userId, String departmentId) {
    final department = departmentOf(departmentId);
    if (department == null) return const <OrgTeam>[];
    return List<OrgTeam>.unmodifiable(<OrgTeam>[
      for (final team in department.teams)
        if (team.leader?.id == userId || team.hasMember(userId)) team,
    ]);
  }
}

/// 当前会话身份（应用层）：由适配器把会话事实映射进来，本页不定义第二套鉴权。
@immutable
class OrganizationViewer {
  const OrganizationViewer({
    required this.userId,
    required this.displayName,
    this.position = OrgPosition.unknown,
  });

  /// 身份未知时的占位：不授予任何维护资格，页面据此如实说明。
  static const OrganizationViewer unknown = OrganizationViewer(
    userId: '',
    displayName: '会话身份未知',
  );

  final String userId;
  final String displayName;
  final OrgPosition position;

  bool get isKnown => userId.isNotEmpty;

  @override
  bool operator ==(Object other) =>
      other is OrganizationViewer &&
      other.userId == userId &&
      other.displayName == displayName &&
      other.position == position;

  @override
  int get hashCode => Object.hash(userId, displayName, position);
}

/// 组织架构读取结果：会话身份 + 可见组织树。
@immutable
class OrganizationOverview {
  const OrganizationOverview({required this.viewer, required this.snapshot});

  final OrganizationViewer viewer;
  final OrganizationSnapshot snapshot;

  @override
  bool operator ==(Object other) =>
      other is OrganizationOverview &&
      other.viewer == viewer &&
      other.snapshot == snapshot;

  @override
  int get hashCode => Object.hash(viewer, snapshot);
}

/// 组织树中被选中的节点类别。
enum OrgNodeKind { department, team }

/// 组织树当前选择（主从布局中的“主”）。
@immutable
class OrgSelection {
  const OrgSelection.department(this.id) : kind = OrgNodeKind.department;

  const OrgSelection.team(this.id) : kind = OrgNodeKind.team;

  final OrgNodeKind kind;
  final String id;

  @override
  bool operator ==(Object other) =>
      other is OrgSelection && other.kind == kind && other.id == id;

  @override
  int get hashCode => Object.hash(kind, id);

  @override
  String toString() => 'OrgSelection(${kind.name}:$id)';
}

/// 维护表单里用于定位错误的字段标识（与表单控件共用）。
class OrgFieldIds {
  const OrgFieldIds._();

  static const String name = 'name';
  static const String leader = 'leader';
  static const String member = 'member';
  static const String department = 'department';
}

/// 可明确恢复的部门关系缺口：目标人员、目标部门与「已加载确实缺归属」事实。
///
/// 只有控制器在本地一致性校验确认 `membershipIn(department) == false` 且当前
/// 身份按 policy 可以维护该成员的部门关系时才生成。未知事实、未指定目标、
/// 无权限与普通读取/写入失败都不会产生本对象。
@immutable
class OrgDepartmentJoinProposal {
  const OrgDepartmentJoinProposal({
    required this.personId,
    required this.personName,
    required this.departmentId,
    required this.departmentName,
  });

  final String personId;
  final String personName;
  final String departmentId;
  final String departmentName;

  @override
  bool operator ==(Object other) =>
      other is OrgDepartmentJoinProposal &&
      other.personId == personId &&
      other.personName == personName &&
      other.departmentId == departmentId &&
      other.departmentName == departmentName;

  @override
  int get hashCode =>
      Object.hash(personId, personName, departmentId, departmentName);

  @override
  String toString() =>
      'OrgDepartmentJoinProposal($personName / $departmentName)';
}
