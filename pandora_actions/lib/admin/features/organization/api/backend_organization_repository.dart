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

      // 部门成员关系是部门列表与团队候选的同一事实来源，必须先于团队候选读取。
      final membersByDepartment = <int, List<int>>{};
      final departmentIdsByUser = <int, Set<int>>{};
      for (final deptId in departmentIds) {
        final memberIds = await _readDepartmentMemberIds(deptId);
        membersByDepartment[deptId] = memberIds;
        for (final userId in memberIds) {
          departmentIdsByUser.putIfAbsent(userId, () => <int>{}).add(deptId);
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
        final members = await _readTeamMembers(
          teamId,
          byId,
          departmentIdsByUser,
        );
        final mapped = OrgTeam(
          id: '$teamId',
          name: team.teamName ?? '',
          departmentId: '$teamDepartmentId',
          leader: _personOrNull(team.leaderId, byId, departmentIdsByUser),
          members: members,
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

  Future<List<int>> _readDepartmentMemberIds(int deptId) async {
    final data = await _context.api.invoke(
      (client, authorization) => client.apiUserDepartmentsGet(
        authorization: authorization,
        deptId: deptId,
      ),
    );
    final entries = _listOfJson(data)
        .map(UserDepartmentEntry.fromJson)
        .toList(growable: false);
    final ids = <int>[];
    for (final entry in entries) {
      final userId = entry.userId;
      if (userId == null) {
        throw AppFailure.malformedResponse(message: '部门成员关系缺少用户标识。');
      }
      ids.add(userId);
    }
    return List<int>.unmodifiable(ids);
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

  Future<List<OrgPerson>> _readTeamMembers(
    int teamId,
    Map<int, AdminUserRecord> byId,
    Map<int, Set<int>> departmentIdsByUser,
  ) async {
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
        result.add(_person(userId, byId, departmentIdsByUser));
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

  @override
  Future<void> addDepartmentMember(DepartmentMemberAddition addition) async {
    await _call(
      (client, authorization) => client.apiUserDepartmentsPost(
        authorization: authorization,
        body: CreateUserDepartmentRequest(
          deptId: _id(addition.departmentId, field: 'deptId'),
          userId: _id(addition.userId, field: 'userId'),
        ),
      ),
    );
  }

  @override
  Future<void> removeDepartmentMember(DepartmentMemberRemoval removal) async {
    await _call(
      (client, authorization) => client.apiUserDepartmentsDelete(
        authorization: authorization,
        deptId: _id(removal.departmentId, field: 'deptId'),
        userId: _id(removal.userId, field: 'userId'),
      ),
    );
  }

  /// 统一响应体 `data` 可能是 JSON 数组；generated 包装类型的 `fromJson` 只接受
  /// 带 `data` 的对象，因此这里按普通 JSON 解析 `UserDepartmentEntry`。
  List<Map<String, dynamic>> _listOfJson(Object? data) {
    if (data is! List) {
      throw AppFailure.malformedResponse(message: '部门成员关系响应不是列表。');
    }
    final result = <Map<String, dynamic>>[];
    for (final item in data) {
      if (item is! Map) {
        throw AppFailure.malformedResponse(message: '部门成员关系条目格式不正确。');
      }
      result.add(<String, dynamic>{
        for (final entry in item.entries) entry.key.toString(): entry.value,
      });
    }
    return result;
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
