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
      case 'team_leader':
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

/// 部门：包含其下团队，并带有部门负责人事实。
@immutable
class OrgDepartment {
  const OrgDepartment({
    required this.id,
    required this.name,
    this.leader,
    this.teams = const <OrgTeam>[],
  });

  final String id;
  final String name;
  final OrgPerson? leader;
  final List<OrgTeam> teams;

  int get teamCount => teams.length;

  @override
  bool operator ==(Object other) =>
      other is OrgDepartment &&
      other.id == id &&
      other.name == name &&
      other.leader == leader &&
      listEquals(other.teams, teams);

  @override
  int get hashCode => Object.hash(id, name, leader, Object.hashAll(teams));

  @override
  String toString() => 'OrgDepartment($id, $name, teams=${teams.length})';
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
