import 'package:chopper/chopper.dart';

import '../../../../core/api/generated/openapi.swagger.dart';
import '../../../../core/errors/app_failure.dart';
import '../../api/admin_api_context.dart';
import '../organization_drafts.dart';
import '../organization_models.dart';
import '../organization_repository.dart';

/// 组织架构页的真实适配器（部门、团队、负责人、团队成员）。
///
/// 读取使用生成客户端的分页接口；组织树需要完整可见集合，因此逐页读取直到
/// 服务端显式 `last=true`，不以条数猜末页。团队成员没有批量接口，按团队逐个
/// 读取（服务端契约所限，报告里单独记录）。
///
/// 写入只调用生成客户端已有的端点，不自动补建用户—部门关系：服务端按
/// `backend--team` / `backend--user-team` 的一致性规则拒绝时，失败原样抛给页面。
class BackendOrganizationRepository implements OrganizationRepository {
  BackendOrganizationRepository(this._context);

  static const int pageSize = 100;

  final AdminApiContext _context;

  @override
  Future<OrganizationOverview> loadOverview() async {
    try {
      final users = await _context.users.loadAll(refresh: true);
      final byId = <int, AdminUserRecord>{
        for (final user in users) user.id: user,
      };

      final departments = await _readAllDepartments();
      final departmentIds = <int>{
        for (final department in departments)
          if (department.deptId != null) department.deptId!,
      };

      // 单值归属是唯一事实来源：部门成员与团队成员都由人员的
      // departmentId/teamId 派生，不再读取用户—部门/团队关系接口。
      final departmentIdsByUser = <int, Set<int>>{
        for (final user in users)
          if (user.departmentId != null) user.id: <int>{user.departmentId!},
      };
      final membersByDepartment = <int, List<int>>{};
      final membersByTeam = <int, List<int>>{};
      for (final user in users) {
        final deptId = user.departmentId;
        if (deptId != null && departmentIds.contains(deptId)) {
          membersByDepartment.putIfAbsent(deptId, () => <int>[]).add(user.id);
        }
        final teamId = user.teamId;
        if (teamId != null) {
          membersByTeam.putIfAbsent(teamId, () => <int>[]).add(user.id);
        }
      }

      final directory = await _activeDirectory(byId, departmentIdsByUser);

      final teams = await _readAllTeams();
      final teamsByDepartment = <int, List<OrgTeam>>{};
      var partial = false;
      String? partialReason;
      for (final team in teams) {
        final teamId = team.teamId;
        final teamDepartmentId = team.deptId;
        if (teamId == null || teamDepartmentId == null) {
          partial = true;
          partialReason ??= '部分团队信息不完整，未能显示。';
          continue;
        }
        if (!departmentIds.contains(teamDepartmentId)) {
          partial = true;
          partialReason ??= '部分团队所属部门不可用，未能显示。';
          continue;
        }
        final members = <OrgPerson>[
          for (final userId in membersByTeam[teamId] ?? const <int>[])
            _person(userId, byId, departmentIdsByUser),
        ];
        final mapped = OrgTeam(
          id: '$teamId',
          name: team.teamName ?? '',
          departmentId: '$teamDepartmentId',
          leader: _personOrNull(team.leaderId, byId, departmentIdsByUser),
          members: List<OrgPerson>.unmodifiable(members),
        );
        teamsByDepartment
            .putIfAbsent(teamDepartmentId, () => <OrgTeam>[])
            .add(mapped);
      }

      final mappedDepartments = <OrgDepartment>[
        for (final department in departments)
          if (department.deptId != null)
            OrgDepartment(
              id: '${department.deptId}',
              name: department.deptName ?? '',
              leader: _personOrNull(
                department.leaderId,
                byId,
                departmentIdsByUser,
              ),
              teams: List<OrgTeam>.unmodifiable(
                teamsByDepartment[department.deptId] ?? const <OrgTeam>[],
              ),
              members: List<OrgPerson>.unmodifiable(<OrgPerson>[
                for (final userId
                    in membersByDepartment[department.deptId] ?? const <int>[])
                  _person(userId, byId, departmentIdsByUser),
              ]),
            ),
      ];

      return OrganizationOverview(
        viewer: _viewer(),
        snapshot: OrganizationSnapshot(
          departments: List<OrgDepartment>.unmodifiable(mappedDepartments),
          directory: directory,
          isPartial: partial,
          partialReason: partialReason,
        ),
      );
    } on AppFailure {
      rethrow;
    } on Object catch (error) {
      throw AppFailure.from(error);
    }
  }

  Future<List<OrgPerson>> _activeDirectory(
    Map<int, AdminUserRecord> byId,
    Map<int, Set<int>> departmentIdsByUser,
  ) async {
    final users = await _context.users.loadActive();
    return List<OrgPerson>.unmodifiable(<OrgPerson>[
      for (final user in users)
        _person(user.id, byId, departmentIdsByUser, fallback: user),
    ]);
  }

  OrganizationViewer _viewer() {
    final actor = _context.actor;
    return OrganizationViewer(
      userId: actor.userId ?? '',
      displayName: actor.displayName ?? '会话身份未知',
      position: OrgPosition.parse(actor.positionName),
    );
  }

  OrgPerson _person(
    int userId,
    Map<int, AdminUserRecord> users,
    Map<int, Set<int>> departmentIdsByUser, {
    AdminUserRecord? fallback,
  }) {
    final user = users[userId] ?? fallback;
    return OrgPerson(
      id: '$userId',
      name: user?.name ?? '$userId',
      username: user?.username ?? '',
      position: OrgPosition.parse(user?.positionName),
      departmentIds: Set<String>.unmodifiable(<String>{
        for (final deptId in departmentIdsByUser[userId] ?? const <int>{})
          '$deptId',
      }),
    );
  }

  OrgPerson? _personOrNull(
    int? userId,
    Map<int, AdminUserRecord> users,
    Map<int, Set<int>> departmentIdsByUser,
  ) {
    if (userId == null) return null;
    // 负责人记录若不在用户目录中，仍保留其部门关系未知，交由后端一致性校验。
    if (!users.containsKey(userId)) {
      return OrgPerson(id: '$userId', name: '$userId');
    }
    return _person(userId, users, departmentIdsByUser);
  }

  Future<List<DepartmentSummary>> _readAllDepartments() async {
    final result = <DepartmentSummary>[];
    var page = 0;
    while (true) {
      final data = await _context.api.invoke(
        (client, authorization) => client.apiDepartmentsGet(
          authorization: authorization,
          page: page,
          size: pageSize,
        ),
      );
      final dto = PageResultDepartmentSummary.fromJson(asJsonMap(data));
      final last = dto.last;
      if (last == null) {
        throw AppFailure.malformedResponse(message: '部门列表缺少末页标记。');
      }
      result.addAll(dto.items ?? const <DepartmentSummary>[]);
      if (last) break;
      page += 1;
      if (page > 1000) {
        throw AppFailure.malformedResponse(message: '部门列表翻页次数异常。');
      }
    }
    return result;
  }

  Future<List<TeamSummary>> _readAllTeams() async {
    final result = <TeamSummary>[];
    var page = 0;
    while (true) {
      final data = await _context.api.invoke(
        (client, authorization) => client.apiTeamsGet(
          authorization: authorization,
          page: page,
          size: pageSize,
        ),
      );
      final dto = PageResultTeamSummary.fromJson(asJsonMap(data));
      final last = dto.last;
      if (last == null) {
        throw AppFailure.malformedResponse(message: '团队列表缺少末页标记。');
      }
      result.addAll(dto.items ?? const <TeamSummary>[]);
      if (last) break;
      page += 1;
      if (page > 1000) {
        throw AppFailure.malformedResponse(message: '团队列表翻页次数异常。');
      }
    }
    return result;
  }

  @override
  Future<void> createDepartment(NewDepartmentDraft draft) async {
    final result = await _call(
      (client, authorization) => client.apiDepartmentsPost(
        authorization: authorization,
        body: CreateDepartmentRequest(deptName: draft.name.trim()),
      ),
    );
    final deptId = DepartmentDetail.fromJson(asJsonMap(result)).deptId;
    if (deptId == null) {
      throw AppFailure.malformedResponse(message: '创建部门响应缺少部门标识。');
    }
    await _applyDepartmentLeader(
      deptId,
      _optionalId(draft.leaderUserId, field: 'leaderUserId'),
      clearWhenEmpty: false,
    );
  }

  @override
  Future<void> updateDepartment(DepartmentUpdateDraft draft) async {
    final deptId = _id(draft.departmentId, field: 'departmentId');
    await _call(
      (client, authorization) => client.apiDepartmentsDeptIdPut(
        authorization: authorization,
        deptId: deptId,
        body: UpdateDepartmentRequest(deptName: draft.name.trim()),
      ),
    );
    await _applyDepartmentLeader(
      deptId,
      _optionalId(draft.leaderUserId, field: 'leaderUserId'),
    );
  }

  Future<void> _applyDepartmentLeader(
    int deptId,
    int? leaderId, {
    bool clearWhenEmpty = true,
  }) async {
    if (leaderId == null) {
      if (!clearWhenEmpty) return;
      await _call(
        (client, authorization) => client.apiDepartmentsDeptIdLeaderDelete(
          authorization: authorization,
          deptId: deptId,
        ),
      );
      return;
    }
    await _call(
      (client, authorization) => client.apiDepartmentsDeptIdLeaderPut(
        authorization: authorization,
        deptId: deptId,
        body: LeaderAppointment(userId: leaderId),
      ),
    );
  }

  @override
  Future<void> deleteDepartment(DepartmentDeletion deletion) async {
    await _call(
      (client, authorization) => client.apiDepartmentsDeptIdDelete(
        authorization: authorization,
        deptId: _id(deletion.departmentId, field: 'departmentId'),
      ),
    );
  }

  @override
  Future<void> createTeam(NewTeamDraft draft) async {
    final result = await _call(
      (client, authorization) => client.apiTeamsPost(
        authorization: authorization,
        body: CreateTeamRequest(
          deptId: _id(draft.departmentId, field: 'departmentId'),
          teamName: draft.name.trim(),
        ),
      ),
    );
    final teamId = TeamDetail.fromJson(asJsonMap(result)).teamId;
    if (teamId == null) {
      throw AppFailure.malformedResponse(message: '创建团队响应缺少团队标识。');
    }
    await _applyTeamLeader(
      teamId,
      _optionalId(draft.leaderUserId, field: 'leaderUserId'),
      clearWhenEmpty: false,
    );
  }

  @override
  Future<void> updateTeam(TeamUpdateDraft draft) async {
    final teamId = _id(draft.teamId, field: 'teamId');
    await _call(
      (client, authorization) => client.apiTeamsTeamIdPut(
        authorization: authorization,
        teamId: teamId,
        body: UpdateTeamRequest(teamName: draft.name.trim()),
      ),
    );
    await _applyTeamLeader(
      teamId,
      _optionalId(draft.leaderUserId, field: 'leaderUserId'),
    );
  }

  Future<void> _applyTeamLeader(
    int teamId,
    int? leaderId, {
    bool clearWhenEmpty = true,
  }) async {
    if (leaderId == null) {
      if (!clearWhenEmpty) return;
      await _call(
        (client, authorization) => client.apiTeamsTeamIdLeaderDelete(
          authorization: authorization,
          teamId: teamId,
        ),
      );
      return;
    }
    await _call(
      (client, authorization) => client.apiTeamsTeamIdLeaderPut(
        authorization: authorization,
        teamId: teamId,
        body: LeaderAppointment(userId: leaderId),
      ),
    );
  }

  @override
  Future<void> deleteTeam(TeamDeletion deletion) async {
    await _call(
      (client, authorization) => client.apiTeamsTeamIdDelete(
        authorization: authorization,
        teamId: _id(deletion.teamId, field: 'teamId'),
      ),
    );
  }

  @override
  Future<void> assignTeamLeader(LeaderAssignment assignment) async {
    await _applyTeamLeader(
      _id(assignment.teamId, field: 'teamId'),
      _id(assignment.leaderUserId, field: 'leaderUserId'),
    );
  }

  @override
  Future<void> addTeamMember(MemberAddition addition) async {
    await _call(
      (client, authorization) => client.apiUsersUserIdTeamPut(
        authorization: authorization,
        userId: _id(addition.userId, field: 'userId'),
        body: TeamAssignment(teamId: _id(addition.teamId, field: 'teamId')),
      ),
    );
  }

  @override
  Future<void> removeTeamMember(MemberRemoval removal) async {
    await _call(
      (client, authorization) => client.apiUsersUserIdTeamDelete(
        authorization: authorization,
        userId: _id(removal.userId, field: 'userId'),
      ),
    );
  }

  @override
  Future<void> addDepartmentMember(DepartmentMemberAddition addition) async {
    await _call(
      (client, authorization) => client.apiUsersUserIdDepartmentPut(
        authorization: authorization,
        userId: _id(addition.userId, field: 'userId'),
        body: DepartmentAssignment(
          departmentId: _id(addition.departmentId, field: 'departmentId'),
        ),
      ),
    );
  }

  @override
  Future<void> removeDepartmentMember(DepartmentMemberRemoval removal) async {
    await _call(
      (client, authorization) => client.apiUsersUserIdDepartmentDelete(
        authorization: authorization,
        userId: _id(removal.userId, field: 'userId'),
      ),
    );
  }

  Future<Object?> _call(
    Future<Response<dynamic>> Function(Openapi client, String? authorization)
    request,
  ) async {
    try {
      return await _context.api.invoke(request);
    } on AppFailure {
      rethrow;
    } on Object catch (error) {
      throw AppFailure.from(error);
    }
  }

  int? _optionalId(String raw, {required String field}) {
    final text = raw.trim();
    if (text.isEmpty) return null;
    return _id(text, field: field);
  }

  int _id(String raw, {required String field}) {
    final parsed = int.tryParse(raw.trim());
    if (parsed == null || parsed <= 0) {
      throw AppFailure.validation('标识格式不正确。', fieldName: field);
    }
    return parsed;
  }
}
