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
      final directory = await _activeDirectory();

      final departments = await _readAllDepartments();
      final teams = await _readAllTeams();
      final departmentIds = <int>{
        for (final department in departments)
          if (department.deptId != null) department.deptId!,
      };

      final teamsByDepartment = <int, List<OrgTeam>>{};
      var partial = false;
      String? partialReason;
      for (final team in teams) {
        final teamId = team.teamId;
        final departmentId = team.deptId;
        if (teamId == null || departmentId == null) {
          partial = true;
          partialReason ??= '部分团队缺少标识或所属部门，未纳入组织树。';
          continue;
        }
        if (!departmentIds.contains(departmentId)) {
          partial = true;
          partialReason ??= '部分团队引用了当前不可见的部门，未纳入组织树。';
          continue;
        }
        final members = await _readTeamMembers(teamId);
        final mapped = OrgTeam(
          id: '$teamId',
          name: team.teamName ?? '',
          departmentId: '$departmentId',
          leader: _personOrNull(team.leaderId, byId),
          members: members,
        );
        teamsByDepartment
            .putIfAbsent(departmentId, () => <OrgTeam>[])
            .add(mapped);
      }

      final mappedDepartments = <OrgDepartment>[
        for (final department in departments)
          if (department.deptId != null)
            OrgDepartment(
              id: '${department.deptId}',
              name: department.deptName ?? '',
              leader: _personOrNull(department.leaderId, byId),
              teams: List<OrgTeam>.unmodifiable(
                teamsByDepartment[department.deptId] ?? const <OrgTeam>[],
              ),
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

  Future<List<OrgPerson>> _activeDirectory() async {
    final users = await _context.users.loadActive();
    return List<OrgPerson>.unmodifiable(<OrgPerson>[
      for (final user in users)
        OrgPerson(
          id: '${user.id}',
          name: user.name,
          position: OrgPosition.parse(user.positionName),
          departmentIds: null,
        ),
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

  OrgPerson? _personOrNull(int? userId, Map<int, AdminUserRecord> users) {
    if (userId == null) return null;
    final user = users[userId];
    return OrgPerson(
      id: '$userId',
      name: user?.name ?? '$userId',
      position: OrgPosition.parse(user?.positionName),
      departmentIds: null,
    );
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

  Future<List<OrgPerson>> _readTeamMembers(int teamId) async {
    final byId = <int, AdminUserRecord>{
      for (final user in await _context.users.loadAll()) user.id: user,
    };
    final result = <OrgPerson>[];
    var page = 0;
    while (true) {
      final data = await _context.api.invoke(
        (client, authorization) => client.apiTeamsTeamIdMembersGet(
          authorization: authorization,
          teamId: teamId,
          page: page,
          size: pageSize,
        ),
      );
      final dto = PageResultUserTeamRelationResponse.fromJson(asJsonMap(data));
      final last = dto.last;
      if (last == null) {
        throw AppFailure.malformedResponse(message: '团队成员列表缺少末页标记。');
      }
      for (final relation in dto.items ?? const <UserTeamRelationResponse>[]) {
        final userId = relation.userId;
        if (userId == null) {
          throw AppFailure.malformedResponse(message: '团队成员缺少用户标识。');
        }
        final user = byId[userId];
        result.add(
          OrgPerson(
            id: '$userId',
            name: user?.name ?? '$userId',
            position: OrgPosition.parse(user?.positionName),
            departmentIds: null,
          ),
        );
      }
      if (last) break;
      page += 1;
      if (page > 1000) {
        throw AppFailure.malformedResponse(message: '团队成员翻页次数异常。');
      }
    }
    return List<OrgPerson>.unmodifiable(result);
  }

  @override
  Future<void> createDepartment(NewDepartmentDraft draft) async {
    await _call(
      (client, authorization) => client.apiDepartmentsPost(
        authorization: authorization,
        body: CreateDepartmentRequest(
          deptName: draft.name.trim(),
          leaderId: _optionalId(draft.leaderUserId, field: 'leaderUserId'),
        ),
      ),
    );
  }

  @override
  Future<void> updateDepartment(DepartmentUpdateDraft draft) async {
    await _call(
      (client, authorization) => client.apiDepartmentsDeptIdPut(
        authorization: authorization,
        deptId: _id(draft.departmentId, field: 'departmentId'),
        body: UpdateDepartmentRequest(
          deptName: draft.name.trim(),
          leaderId: _optionalId(draft.leaderUserId, field: 'leaderUserId'),
        ),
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
    await _call(
      (client, authorization) => client.apiTeamsPost(
        authorization: authorization,
        body: CreateTeamRequest(
          deptId: _id(draft.departmentId, field: 'departmentId'),
          teamName: draft.name.trim(),
          leaderId: _optionalId(draft.leaderUserId, field: 'leaderUserId'),
        ),
      ),
    );
  }

  @override
  Future<void> updateTeam(TeamUpdateDraft draft) async {
    await _call(
      (client, authorization) => client.apiTeamsTeamIdPut(
        authorization: authorization,
        teamId: _id(draft.teamId, field: 'teamId'),
        body: UpdateTeamRequest(
          teamName: draft.name.trim(),
          leaderId: _optionalId(draft.leaderUserId, field: 'leaderUserId'),
        ),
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
    final teamId = _id(assignment.teamId, field: 'teamId');
    final leaderId = _id(assignment.leaderUserId, field: 'leaderUserId');
    final current = await _call(
      (client, authorization) => client.apiTeamsTeamIdGet(
        authorization: authorization,
        teamId: teamId,
      ),
    );
    final detail = TeamDetail.fromJson(asJsonMap(current));
    final teamName = detail.teamName;
    if (teamName == null || teamName.trim().isEmpty) {
      throw AppFailure.malformedResponse(message: '团队详情缺少团队名称，无法提交负责人任命。');
    }
    await _call(
      (client, authorization) => client.apiTeamsTeamIdPut(
        authorization: authorization,
        teamId: teamId,
        body: UpdateTeamRequest(teamName: teamName, leaderId: leaderId),
      ),
    );
  }

  @override
  Future<void> addTeamMember(MemberAddition addition) async {
    await _call(
      (client, authorization) => client.apiTeamsTeamIdMembersPost(
        authorization: authorization,
        teamId: _id(addition.teamId, field: 'teamId'),
        body: UserTeamMemberRequest(
          userId: _id(addition.userId, field: 'userId'),
        ),
      ),
    );
  }

  @override
  Future<void> removeTeamMember(MemberRemoval removal) async {
    await _call(
      (client, authorization) => client.apiTeamsTeamIdMembersUserIdDelete(
        authorization: authorization,
        teamId: _id(removal.teamId, field: 'teamId'),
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
