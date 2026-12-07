import 'package:pandora_actions/admin/features/organization/organization_placement.dart';
import 'package:pandora_actions/admin/features/organization/organization_archive.dart';

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/pages/admin_organization_page.dart';
import 'package:pandora_actions/admin/features/organization/organization_drafts.dart';
import 'package:pandora_actions/admin/features/organization/organization_failure.dart';
import 'package:pandora_actions/admin/features/organization/organization_models.dart';
import 'package:pandora_actions/admin/features/organization/organization_repository.dart';
import 'package:pandora_actions/admin/features/organization/widgets/organization_common.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/core/ui/paper_density.dart';

/// 产品文案与界面中**不得出现**的实现状态词（接口 / 契约 / 端点 / 适配器 / 接入方式等）。
///
/// 仓库层与页面层测试共用同一份清单，避免两处漂移；实现细节只允许留在
/// `AppFailure.developerDetail`、代码注释与 coverage 记录里。
const List<String> kImplementationTerms = <String>[
  'OpenAPI',
  '契约',
  '接口',
  '端点',
  '适配器',
  '客户端',
  'DTO',
  'Mock',
  'Exception',
  'paths',
  'schemas',
  '尚未接入',
  '接入',
];

/// 组织架构页测试使用的**显式测试替身**（不进入生产代码）。
///
/// - 默认不提供任何数据：没有设置 [overview] 时读取抛
///   [OrganizationFailures.backendUnavailable]，与生产默认端口同样真实失败；
/// - 可配置失败、可挂起（用 [loadGate]/[mutationGate] 验证并发与重复提交）；
/// - 成功写入后按后端语义更新内存快照，使页面重新读取后能看到真实变化。
class FakeOrganizationRepository
    implements OrganizationRepository, OrganizationPlacementRepository {
  FakeOrganizationRepository({
    this.overview,
    this.overviewError,
    this.mutationError,
  });

  OrganizationOverview? overview;

  /// 非 null 时读取抛出该对象（通常是共享失败类型 AppFailure）。
  Object? overviewError;

  /// 非 null 时写操作抛出该对象。
  Object? mutationError;

  /// 挂起读取（验证同一数据源不重复并发）。
  Completer<void>? loadGate;

  /// 挂起写操作（验证提交中忽略重复提交）。
  Completer<void>? mutationGate;

  int loadCount = 0;
  final List<String> calls = <String>[];
  final List<NewDepartmentDraft> createdDepartments = <NewDepartmentDraft>[];
  final List<DepartmentUpdateDraft> updatedDepartments =
      <DepartmentUpdateDraft>[];
  final List<DepartmentDeletion> deletedDepartments = <DepartmentDeletion>[];
  final List<NewTeamDraft> createdTeams = <NewTeamDraft>[];
  final List<TeamUpdateDraft> updatedTeams = <TeamUpdateDraft>[];
  final List<TeamDeletion> deletedTeams = <TeamDeletion>[];
  final List<LeaderAssignment> leaderAssignments = <LeaderAssignment>[];
  final List<MemberAddition> memberAdditions = <MemberAddition>[];
  final List<MemberRemoval> memberRemovals = <MemberRemoval>[];
  final List<DepartmentMemberAddition> departmentMemberAdditions =
      <DepartmentMemberAddition>[];
  final List<DepartmentMemberRemoval> departmentMemberRemovals =
      <DepartmentMemberRemoval>[];

  final placements = <(String, OrgPlacement)>[];
  final clearedSlots = <OrgSelection>[];
  @override
  Future<void> placePerson(String id, OrgPlacement target) async {
    await _write('placePerson');
    placements.add((id, target));
    _applyPlacement(id, target);
  }

  void _applyPlacement(String id, OrgPlacement target) {
    final current = overview!;
    final snapshot = current.snapshot;
    final old = snapshot.personOf(id)!;
    final team = target.organizationId == null
        ? null
        : snapshot.teamOf(target.organizationId!);
    final departmentId = switch (target.kind) {
      OrgPlacementKind.pool => null,
      OrgPlacementKind.departmentMember ||
      OrgPlacementKind.departmentLeader => target.organizationId,
      OrgPlacementKind.teamRemoval => old.departmentId,
      _ => team!.departmentId,
    };
    final teamId = switch (target.kind) {
      OrgPlacementKind.teamMember ||
      OrgPlacementKind.teamLeader => target.organizationId,
      _ => null,
    };
    final changed = OrgPerson(
      id: id,
      name: old.name,
      username: old.username,
      departmentId: departmentId,
      teamId: teamId,
      position: switch (target.kind) {
        OrgPlacementKind.departmentLeader => OrgPosition.departmentHead,
        OrgPlacementKind.teamLeader => OrgPosition.teamLeader,
        _ => OrgPosition.employee,
      },
    );
    final people = [
      for (final person in snapshot.directory)
        person.id == id ? changed : person,
    ];
    overview = OrganizationOverview(
      viewer: current.viewer,
      snapshot: OrganizationSnapshot(
        directory: people,
        departments: [
          for (final d in snapshot.departments)
            OrgDepartment(
              id: d.id,
              name: d.name,
              leader:
                  target.kind == OrgPlacementKind.departmentLeader &&
                      d.id == departmentId
                  ? changed
                  : d.leader?.id == id
                  ? null
                  : d.leader,
              members: [
                for (final p in people)
                  if (p.isEnabled && p.departmentId == d.id) p,
              ],
              teams: [
                for (final t in d.teams)
                  OrgTeam(
                    id: t.id,
                    name: t.name,
                    departmentId: d.id,
                    leader:
                        target.kind == OrgPlacementKind.teamLeader &&
                            t.id == teamId
                        ? changed
                        : t.leader?.id == id
                        ? null
                        : t.leader,
                    members: [
                      for (final p in people)
                        if (p.isEnabled && p.teamId == t.id) p,
                    ],
                  ),
              ],
            ),
        ],
      ),
    );
  }

  @override
  Future<void> clearLeader(OrgSelection organization) async {
    await _write('clearLeader');
    clearedSlots.add(organization);
    final snapshot = overview!.snapshot;
    final person = organization.kind == OrgNodeKind.department
        ? snapshot.departmentOf(organization.id)?.leader
        : snapshot.teamOf(organization.id)?.leader;
    if (person != null) {
      _applyPlacement(
        person.id,
        organization.kind == OrgNodeKind.department
            ? OrgPlacement.departmentMember(organization.id)
            : OrgPlacement.teamMember(organization.id),
      );
    }
  }

  @override
  Future<OrganizationOverview> loadOverview() async {
    loadCount += 1;
    calls.add('loadOverview');
    final gate = loadGate;
    if (gate != null) await gate.future;
    final error = overviewError;
    if (error != null) throw error;
    final current = overview;
    if (current == null) throw OrganizationFailures.backendUnavailable;
    return current;
  }

  Future<void> _write(String name) async {
    calls.add(name);
    final gate = mutationGate;
    if (gate != null) await gate.future;
    final error = mutationError;
    if (error != null) throw error;
  }

  @override
  Future<void> createDepartment(NewDepartmentDraft draft) async {
    await _write('createDepartment');
    createdDepartments.add(draft);
    final snapshot = overview?.snapshot;
    if (snapshot == null) return;
    final leader = _personOf(draft.leaderUserId);
    overview = _withDepartments(snapshot, <OrgDepartment>[
      ...snapshot.departments,
      OrgDepartment(
        id: 'd-${snapshot.departments.length + 1}',
        name: draft.name,
        leader: leader,
      ),
    ]);
  }

  @override
  Future<void> updateDepartment(DepartmentUpdateDraft draft) async {
    await _write('updateDepartment');
    updatedDepartments.add(draft);
    final snapshot = overview?.snapshot;
    if (snapshot == null) return;
    overview = _withDepartments(snapshot, <OrgDepartment>[
      for (final department in snapshot.departments)
        if (department.id == draft.departmentId)
          OrgDepartment(
            id: department.id,
            name: draft.name,
            leader: department.leader,
            teams: department.teams,
            members: department.members,
          )
        else
          department,
    ]);
  }

  @override
  Future<void> deleteDepartment(DepartmentDeletion deletion) async {
    await _write('deleteDepartment');
    deletedDepartments.add(deletion);
    final snapshot = overview?.snapshot;
    if (snapshot == null) return;
    overview = _withDepartments(snapshot, <OrgDepartment>[
      for (final department in snapshot.departments)
        if (department.id != deletion.departmentId) department,
    ]);
  }

  @override
  Future<void> createTeam(NewTeamDraft draft) async {
    await _write('createTeam');
    createdTeams.add(draft);
    final snapshot = overview?.snapshot;
    if (snapshot == null) return;
    final leader = _personOf(draft.leaderUserId);
    overview = _withDepartments(snapshot, <OrgDepartment>[
      for (final department in snapshot.departments)
        if (department.id == draft.departmentId)
          OrgDepartment(
            id: department.id,
            name: department.name,
            leader: department.leader,
            teams: <OrgTeam>[
              ...department.teams,
              OrgTeam(
                id: 't-${snapshot.teamCount + 1}',
                name: draft.name,
                departmentId: department.id,
                leader: leader,
              ),
            ],
            members: department.members,
          )
        else
          department,
    ]);
  }

  @override
  Future<void> updateTeam(TeamUpdateDraft draft) async {
    await _write('updateTeam');
    updatedTeams.add(draft);
    _replaceTeam(
      draft.teamId,
      (team) => OrgTeam(
        id: team.id,
        name: draft.name,
        departmentId: team.departmentId,
        leader: team.leader,
        members: team.members,
      ),
    );
  }

  @override
  Future<void> deleteTeam(TeamDeletion deletion) async {
    await _write('deleteTeam');
    deletedTeams.add(deletion);
    final snapshot = overview?.snapshot;
    if (snapshot == null) return;
    overview = _withDepartments(snapshot, <OrgDepartment>[
      for (final department in snapshot.departments)
        OrgDepartment(
          id: department.id,
          name: department.name,
          leader: department.leader,
          teams: <OrgTeam>[
            for (final team in department.teams)
              if (team.id != deletion.teamId) team,
          ],
          members: department.members,
        ),
    ]);
  }

  @override
  Future<void> assignTeamLeader(LeaderAssignment assignment) async {
    await _write('assignTeamLeader');
    leaderAssignments.add(assignment);
    final leader = _personOf(assignment.leaderUserId);
    _replaceTeam(
      assignment.teamId,
      (team) => OrgTeam(
        id: team.id,
        name: team.name,
        departmentId: team.departmentId,
        leader: leader,
        members: team.members,
      ),
    );
  }

  @override
  Future<void> addTeamMember(MemberAddition addition) async {
    await _write('addTeamMember');
    memberAdditions.add(addition);
    final member = _personOf(addition.userId);
    if (member == null) return;
    _replaceTeam(
      addition.teamId,
      (team) => OrgTeam(
        id: team.id,
        name: team.name,
        departmentId: team.departmentId,
        leader: team.leader,
        members: <OrgPerson>[...team.members, member],
      ),
    );
  }

  @override
  Future<void> removeTeamMember(MemberRemoval removal) async {
    await _write('removeTeamMember');
    memberRemovals.add(removal);
    _replaceTeam(
      removal.teamId,
      (team) => OrgTeam(
        id: team.id,
        name: team.name,
        departmentId: team.departmentId,
        leader: team.leader,
        members: <OrgPerson>[
          for (final member in team.members)
            if (member.id != removal.userId) member,
        ],
      ),
    );
  }

  @override
  Future<void> addDepartmentMember(DepartmentMemberAddition addition) async {
    await _write('addDepartmentMember');
    departmentMemberAdditions.add(addition);
    _setDepartmentMembership(
      addition.departmentId,
      addition.userId,
      isMember: true,
    );
  }

  @override
  Future<void> removeDepartmentMember(DepartmentMemberRemoval removal) async {
    await _write('removeDepartmentMember');
    departmentMemberRemovals.add(removal);
    _setDepartmentMembership(
      removal.departmentId,
      removal.userId,
      isMember: false,
    );
  }

  void _setDepartmentMembership(
    String departmentId,
    String userId, {
    required bool isMember,
  }) {
    final snapshot = overview?.snapshot;
    if (snapshot == null) return;
    final person = snapshot.personOf(userId);
    if (person == null) return;
    final updatedPerson = person.withDepartmentId(
      isMember ? departmentId : null,
    );
    final directory = <OrgPerson>[
      for (final user in snapshot.directory)
        user.id == userId ? updatedPerson : user,
    ];
    final departments = <OrgDepartment>[
      for (final department in snapshot.departments)
        OrgDepartment(
          id: department.id,
          name: department.name,
          leader: department.leader?.id == userId
              ? updatedPerson
              : department.leader,
          teams: <OrgTeam>[
            for (final team in department.teams)
              OrgTeam(
                id: team.id,
                name: team.name,
                departmentId: team.departmentId,
                leader: team.leader?.id == userId ? updatedPerson : team.leader,
                members: <OrgPerson>[
                  for (final member in team.members)
                    member.id == userId ? updatedPerson : member,
                ],
              ),
          ],
          members: <OrgPerson>[
            for (final member in department.members)
              if (member.id != userId) member,
            if (isMember && department.id == departmentId) updatedPerson,
          ],
        ),
    ];
    overview = _withSnapshot(
      snapshot,
      departments: departments,
      directory: directory,
    );
  }

  OrgPerson? _personOf(String userId) {
    final snapshot = overview?.snapshot;
    if (snapshot == null) return null;
    return snapshot.personOf(userId);
  }

  OrganizationOverview _withDepartments(
    OrganizationSnapshot snapshot,
    List<OrgDepartment> departments,
  ) {
    return _withSnapshot(snapshot, departments: departments);
  }

  OrganizationOverview _withSnapshot(
    OrganizationSnapshot snapshot, {
    List<OrgDepartment>? departments,
    List<OrgPerson>? directory,
  }) {
    return OrganizationOverview(
      viewer: overview!.viewer,
      snapshot: OrganizationSnapshot(
        departments: departments ?? snapshot.departments,
        directory: directory ?? snapshot.directory,
        isPartial: snapshot.isPartial,
        partialReason: snapshot.partialReason,
      ),
    );
  }

  void _replaceTeam(String teamId, OrgTeam Function(OrgTeam team) update) {
    final snapshot = overview?.snapshot;
    if (snapshot == null) return;
    overview = _withDepartments(snapshot, <OrgDepartment>[
      for (final department in snapshot.departments)
        OrgDepartment(
          id: department.id,
          name: department.name,
          leader: department.leader,
          teams: <OrgTeam>[
            for (final team in department.teams)
              if (team.id == teamId) update(team) else team,
          ],
          members: department.members,
        ),
    ]);
  }
}

// ---------------------------------------------------------------------------
// 固定夹具：两个部门、三个团队、真实负责人与成员关系
// ---------------------------------------------------------------------------

const OrgPerson personAdmin = OrgPerson(
  id: 'u-admin',
  name: '安管',
  position: OrgPosition.admin,
  departmentId: null,
);
const OrgPerson personFounder = OrgPerson(
  id: 'u-founder',
  name: '创始',
  position: OrgPosition.founder,
  departmentId: null,
);
const OrgPerson personDeptHead = OrgPerson(
  id: 'u-head1',
  name: '老总甲',
  position: OrgPosition.departmentHead,
  departmentId: 'd1',
);
const OrgPerson personDeptHead2 = OrgPerson(
  id: 'u-head2',
  name: '老总乙',
  position: OrgPosition.departmentHead,
  departmentId: 'd2',
);
const OrgPerson personLead1 = OrgPerson(
  id: 'u-lead1',
  name: '队长乙',
  position: OrgPosition.teamLeader,
  departmentId: 'd1',
  teamId: 't1',
);
const OrgPerson personLead2 = OrgPerson(
  id: 'u-lead2',
  name: '队长戊',
  position: OrgPosition.teamLeader,
  departmentId: 'd1',
  teamId: 't2',
);
const OrgPerson personMember1 = OrgPerson(
  id: 'u-m1',
  name: '成员丙',
  position: OrgPosition.employee,
  departmentId: 'd1',
  teamId: 't1',
);
const OrgPerson personMember2 = OrgPerson(
  id: 'u-m2',
  name: '成员丁',
  position: OrgPosition.employee,
  departmentId: 'd1',
  teamId: 't1',
);
const OrgPerson personOtherDept = OrgPerson(
  id: 'u-other',
  name: '外部己',
  position: OrgPosition.employee,
  departmentId: 'd2',
  teamId: 't3',
);
const OrgPerson personLeadOtherDept = OrgPerson(
  id: 'u-lead3',
  name: '队长己',
  position: OrgPosition.teamLeader,
  departmentId: 'd2',
  teamId: 't3',
);
const OrgPerson personLeadUnknownDepartments = OrgPerson(
  id: 'u-lead-unknown-dept',
  name: '关系未知队长',
  position: OrgPosition.teamLeader,
);
const OrgPerson personNoDepartment = OrgPerson(
  id: 'u-nodep',
  name: '无部门庚',
  position: OrgPosition.employee,
  departmentId: null,
);
const OrgPerson personUnknownDepartments = OrgPerson(
  id: 'u-unk',
  name: '关系未知辛',
  position: OrgPosition.employee,
);
const OrgPerson personUnknownRole = OrgPerson(
  id: 'u-unknown-role',
  name: '职位未知壬',
  position: OrgPosition.unknown,
  departmentId: null,
);

const List<OrgPerson> directoryFixture = <OrgPerson>[
  personAdmin,
  personFounder,
  personDeptHead,
  personDeptHead2,
  personLead1,
  personLead2,
  personLeadOtherDept,
  personLeadUnknownDepartments,
  personMember1,
  personMember2,
  personOtherDept,
  personNoDepartment,
  personUnknownDepartments,
  personUnknownRole,
];

const OrgTeam teamA = OrgTeam(
  id: 't1',
  name: 'A 组',
  departmentId: 'd1',
  leader: personLead1,
  members: <OrgPerson>[personMember1, personMember2],
);
const OrgTeam teamB = OrgTeam(
  id: 't2',
  name: 'B 组',
  departmentId: 'd1',
  leader: personLead2,
  members: <OrgPerson>[],
);
const OrgTeam teamC = OrgTeam(
  id: 't3',
  name: 'C 组',
  departmentId: 'd2',
  leader: personLeadOtherDept,
  members: <OrgPerson>[personOtherDept],
);
const OrgDepartment departmentD1 = OrgDepartment(
  id: 'd1',
  name: '研发部',
  leader: personDeptHead,
  teams: <OrgTeam>[teamA, teamB],
  members: <OrgPerson>[
    personDeptHead,
    personLead1,
    personLead2,
    personMember1,
    personMember2,
  ],
);
const OrgDepartment departmentD2 = OrgDepartment(
  id: 'd2',
  name: '市场部',
  leader: personDeptHead2,
  teams: <OrgTeam>[teamC],
  members: <OrgPerson>[personDeptHead2, personOtherDept],
);

/// 专门保留的非法遗留数据：管理员担任部门负责人、部门老总担任团队负责人。
///
/// 常规夹具使用合法职位；这些数据只进入专门的层级回归，证明页面仍如实展示
/// 既有关系，但候选与新提交不会借此放行。
const OrgPerson illegalAdminInDepartment = OrgPerson(
  id: 'u-illegal-admin',
  name: '遗留管理员',
  position: OrgPosition.admin,
  departmentId: 'd-illegal',
);
const OrgPerson illegalDepartmentHeadInTeam = OrgPerson(
  id: 'u-illegal-head',
  name: '遗留老总',
  position: OrgPosition.departmentHead,
  departmentId: 'd-illegal',
);
const OrgTeam illegalTeam = OrgTeam(
  id: 't-illegal',
  name: '遗留组',
  departmentId: 'd-illegal',
  leader: illegalDepartmentHeadInTeam,
  members: <OrgPerson>[illegalAdminInDepartment],
);
const OrgDepartment illegalDepartment = OrgDepartment(
  id: 'd-illegal',
  name: '遗留部门',
  leader: illegalAdminInDepartment,
  teams: <OrgTeam>[illegalTeam],
  members: <OrgPerson>[illegalAdminInDepartment, illegalDepartmentHeadInTeam],
);

OrganizationSnapshot illegalSnapshotFixture() => const OrganizationSnapshot(
  departments: <OrgDepartment>[illegalDepartment],
  directory: <OrgPerson>[illegalAdminInDepartment, illegalDepartmentHeadInTeam],
);

OrganizationOverview illegalOverviewFixture() => const OrganizationOverview(
  viewer: adminViewer,
  snapshot: OrganizationSnapshot(
    departments: <OrgDepartment>[illegalDepartment],
    directory: <OrgPerson>[
      illegalAdminInDepartment,
      illegalDepartmentHeadInTeam,
    ],
  ),
);

OrganizationSnapshot snapshotFixture({
  List<OrgDepartment> departments = const <OrgDepartment>[
    departmentD1,
    departmentD2,
  ],
  bool isPartial = false,
  String? partialReason,
}) {
  return OrganizationSnapshot(
    departments: departments,
    directory: directoryFixture,
    isPartial: isPartial,
    partialReason: partialReason,
  );
}

OrganizationOverview overviewFixture({
  OrganizationViewer viewer = const OrganizationViewer(
    userId: 'u-admin',
    displayName: '安管',
    position: OrgPosition.admin,
  ),
  List<OrgDepartment> departments = const <OrgDepartment>[
    departmentD1,
    departmentD2,
  ],
  bool isPartial = false,
  String? partialReason,
}) {
  return OrganizationOverview(
    viewer: viewer,
    snapshot: snapshotFixture(
      departments: departments,
      isPartial: isPartial,
      partialReason: partialReason,
    ),
  );
}

/// 以管理员身份查看夹具组织。
FakeOrganizationRepository adminRepository() =>
    FakeOrganizationRepository(overview: overviewFixture());

/// 以指定身份查看夹具组织。
FakeOrganizationRepository repositoryForViewer(
  OrganizationViewer viewer, {
  List<OrgDepartment> departments = const <OrgDepartment>[
    departmentD1,
    departmentD2,
  ],
}) => FakeOrganizationRepository(
  overview: overviewFixture(viewer: viewer, departments: departments),
);

const OrganizationViewer adminViewer = OrganizationViewer(
  userId: 'u-admin',
  displayName: '安管',
  position: OrgPosition.admin,
);
const OrganizationViewer founderViewer = OrganizationViewer(
  userId: 'u-founder',
  displayName: '创始',
  position: OrgPosition.founder,
);
const OrganizationViewer departmentHeadViewer = OrganizationViewer(
  userId: 'u-head1',
  displayName: '老总甲',
  position: OrgPosition.departmentHead,
);
const OrganizationViewer teamLeaderViewer = OrganizationViewer(
  userId: 'u-lead1',
  displayName: '队长乙',
  position: OrgPosition.teamLeader,
);
const OrganizationViewer otherTeamLeaderViewer = OrganizationViewer(
  userId: 'u-lead2',
  displayName: '队长戊',
  position: OrgPosition.teamLeader,
);
const OrganizationViewer employeeViewer = OrganizationViewer(
  userId: 'u-m1',
  displayName: '成员丙',
  position: OrgPosition.employee,
);

/// 有限 pump：等待某个**明确状态**成立，而不是等待“界面完全静止”。
///
/// 界面上的持续动画（输入框光标闪烁、自动滚动文本）会让 `pumpAndSettle` 永远等不到静止，
/// 因此涉及焦点输入、对话框与下拉菜单的等待一旦以状态为条件，就用这里的有限步进；
/// 条件满足后由调用方照常断言行为，超时则直接失败（不掩盖也不放宽断言）。
Future<void> pumpUntil(
  WidgetTester tester,
  bool Function() condition, {
  required String describe,
  Duration step = const Duration(milliseconds: 50),
  int maxSteps = 60,
}) async {
  for (var i = 0; i < maxSteps; i++) {
    await tester.pump(step);
    if (condition()) return;
  }
  throw TestFailure('有限等待超时（${step.inMilliseconds * maxSteps}ms）：$describe');
}

/// 等待维护对话框的提交按钮**可交互**（对话框已就位、遮罩不再挡住它）。
Future<void> pumpUntilDialogSubmittable(WidgetTester tester) => pumpUntil(
  tester,
  () => find
      .byKey(OrganizationKeys.dialogSubmit)
      .hitTestable()
      .evaluate()
      .isNotEmpty,
  describe: '维护对话框提交按钮可交互',
);

/// 等待维护对话框关闭。
Future<void> pumpUntilDialogClosed(WidgetTester tester) => pumpUntil(
  tester,
  () => find.byKey(OrganizationKeys.dialog).evaluate().isEmpty,
  describe: '维护对话框关闭',
);

/// 等待某段文案出现（例如字段级校验错误、成功/失败横幅）。
Future<void> pumpUntilText(WidgetTester tester, Pattern text) => pumpUntil(
  tester,
  () => find.textContaining(text).evaluate().isNotEmpty,
  describe: '文案出现：$text',
);

/// 等待某个 Key 对应的控件出现。
Future<void> pumpUntilKey(WidgetTester tester, Key key) => pumpUntil(
  tester,
  () => find.byKey(key).evaluate().isNotEmpty,
  describe: '控件出现：${key.toString()}',
);

/// 把组织架构页放进与管理端一致的主题中，并按需设置视口与文字缩放。
Future<void> pumpOrganizationPage(
  WidgetTester tester, {
  required OrganizationRepository? repository,
  Size size = const Size(1440, 1000),
  double textScale = 1.0,
  String? initialDepartmentId,
  String? initialTeamId,
  String? focusUserId,
  String? sessionKey,
  Future<void> Function(String userId)? onOpenPersonnel,
  bool adminDensity = false,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final Widget app = MaterialApp(
    theme: AppTheme.light(),
    builder: (context, child) {
      final media = MediaQuery.of(context);
      return MediaQuery(
        data: media.copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      );
    },
    home: AdminOrganizationPage(
      repository: repository,
      initialDepartmentId: initialDepartmentId,
      initialTeamId: initialTeamId,
      focusUserId: focusUserId,
      sessionKey: sessionKey,
      onOpenPersonnel: onOpenPersonnel,
    ),
  );
  await tester.pumpWidget(
    adminDensity
        ? PaperDensityScope(density: const PaperDensity(), child: app)
        : app,
  );
  // 首屏没有任何焦点输入与自动滚动，正常静止；这里同时验证页面不会持续排帧。
  await tester.pumpAndSettle();
}

/// 在职工树选择页搜索并确认一个人员。
///
/// 用**可点中**的候选项作为条件（下拉内部为测量而构建的隐藏项不可点中），
/// 选完后等到对话框提交按钮重新可交互（菜单遮罩消失），再交给调用方继续断言。
Future<void> selectPersonOption(
  WidgetTester tester,
  Key fieldKey,
  String personLabel,
) async {
  await openPersonOptions(tester, fieldKey);
  await confirmPersonOption(tester, personLabel);
  await pumpUntilDialogSubmittable(tester);
}

Future<void> openPersonOptions(WidgetTester tester, Key fieldKey) async {
  final button = find
      .descendant(of: find.byKey(fieldKey), matching: find.byType(PaperButton))
      .last;
  await tester.ensureVisible(button);
  await tester.tap(button);
  await pumpUntil(
    tester,
    () => find.byKey(const Key('people-lookup-search')).evaluate().isNotEmpty,
    describe: '职工树选择页面出现',
  );
  await tester.pumpAndSettle();
}

Future<void> searchPersonOption(WidgetTester tester, String label) async {
  await tester.enterText(
    find.byKey(const Key('people-lookup-search')),
    label.split('（').first,
  );
  await tester.pumpAndSettle();
}

Finder personOption(String label) => find.descendant(
  of: find.byType(ListTile),
  matching: find.text(label.split('（').first),
);

Future<void> expectPersonOption(
  WidgetTester tester,
  String label,
  Matcher matcher, {
  String? reason,
}) async {
  await searchPersonOption(tester, label);
  expect(personOption(label), matcher, reason: reason);
}

Future<void> confirmPersonOption(WidgetTester tester, String label) async {
  await searchPersonOption(tester, label);
  await tester.tap(personOption(label).last);
  await tester.pumpAndSettle();
  expect(tester.widget<Checkbox>(find.byType(Checkbox).last).value, isTrue);
  await tester.tap(find.text('确认').hitTestable().last);
  await tester.pumpAndSettle();
}

class BoardPlacementRepository extends FakeOrganizationRepository
    implements OrganizationPlacementRepository {
  BoardPlacementRepository() : super(overview: adminRepository().overview);
  final moves = <(String, OrgPlacement)>[];
  @override
  Future<void> placePerson(String id, OrgPlacement target) async {
    moves.add((id, target));
    await super.placePerson(id, target);
  }
}

class BoardArchiveRepository extends BoardPlacementRepository
    implements OrganizationArchiveRepository {
  int archiveReads = 0;
  int taskReads = 0;
  static const task = ArchivedOrganizationTask(
    id: 'archived-task',
    name: '历史任务',
    departmentId: 'archived-department',
    status: '待审核',
    responsibleName: '原负责人',
    content: '历史正文',
    history: ['历史记录'],
  );
  @override
  Future<List<ArchivedDepartment>> loadArchivedDepartments() async {
    archiveReads++;
    return [
      const ArchivedDepartment(
        id: 'archived-department',
        name: '旧研发部',
        teams: ['旧团队'],
        tasks: [task],
      ),
    ];
  }

  @override
  Future<ArchivedOrganizationTask> loadArchivedTask(String id) async {
    taskReads++;
    return task;
  }
}
