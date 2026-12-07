import '../organization_placement.dart';
import '../organization_archive.dart';

import 'package:chopper/chopper.dart';

import '../../../../core/api/generated/openapi.swagger.dart';
import '../../../../core/errors/app_failure.dart';
import '../../api/admin_api_context.dart';
import '../../api/admin_contract_api.dart';
import '../organization_drafts.dart';
import '../organization_models.dart';
import '../organization_repository.dart';

/// 组织树读取单值人员归属，写操作只发送一个归属或任命命令。
/// 归档查询独立于普通任务路径，且在每次请求前检查管理员身份。
class BackendOrganizationRepository
    implements
        OrganizationRepository,
        OrganizationPlacementRepository,
        OrganizationArchiveRepository,
        OrganizationArchiveHistoryRepository {
  BackendOrganizationRepository(this._context);

  @override
  Future<void> placePerson(String userId, OrgPlacement destination) async {
    final id = _id(userId, field: 'userId');
    final target = destination.organizationId;
    switch (destination.kind) {
      case OrgPlacementKind.pool:
        await _command('DELETE', '/api/users/$id/department');
      case OrgPlacementKind.departmentMember:
        await _command('PUT', '/api/users/$id/department', {
          'departmentId': _id(target!, field: 'departmentId'),
        });
      case OrgPlacementKind.teamRemoval:
        await _command('DELETE', '/api/users/$id/team');
      case OrgPlacementKind.teamMember:
        await _command('PUT', '/api/users/$id/team', {
          'teamId': _id(target!, field: 'teamId'),
        });
      case OrgPlacementKind.departmentLeader:
        await _command(
          'PUT',
          '/api/departments/${_id(target!, field: 'departmentId')}/leader',
          {'userId': id},
        );
      case OrgPlacementKind.teamLeader:
        await _command(
          'PUT',
          '/api/teams/${_id(target!, field: 'teamId')}/leader',
          {'userId': id},
        );
    }
  }

  @override
  Future<void> clearLeader(OrgSelection organization) => _command(
    'DELETE',
    '/api/${organization.kind == OrgNodeKind.department ? 'departments' : 'teams'}/${_id(organization.id, field: 'organizationId')}/leader',
  );

  Future<void> _command(
    String method,
    String path, [
    Map<String, dynamic>? body,
  ]) async {
    await adminContractRequest(_context.api, method, path, body: body);
    _context.users.invalidate();
  }

  void _requireArchiveActor() {
    if (!canReadOrganizationArchive(_viewer())) throw AppFailure.forbidden();
  }

  Future<List<Map<String, dynamic>>> _archivePages(
    String path, {
    Map<String, dynamic> parameters = const {},
  }) async {
    final items = <Map<String, dynamic>>[];
    for (var page = 0; page <= 1000; page++) {
      _requireArchiveActor();
      final result = asJsonMap(
        await adminContractRequest(
          _context.api,
          'GET',
          path,
          parameters: {...parameters, 'page': page, 'size': pageSize},
        ),
      );
      _requireArchiveActor();
      if (result['last'] is! bool) {
        throw AppFailure.malformedResponse(message: '归档列表缺少末页标记。');
      }
      items.addAll(asJsonList(result['items'] ?? []).map(asJsonMap));
      if (result['last'] == true) return items;
    }
    throw AppFailure.malformedResponse(message: '归档列表翻页次数异常。');
  }

  @override
  Future<List<ArchivedDepartment>> loadArchivedDepartments() async {
    _requireArchiveActor();
    final departments = await _archivePages('/api/admin/departments/archive');
    final teams = await _archivePages('/api/admin/teams/archive');
    final result = <ArchivedDepartment>[];
    for (final d in departments) {
      final id = requireInt(d['deptId'], label: '归档部门');
      final tasks = await _archivePages(
        '/api/admin/tasks/archive',
        parameters: {'departmentId': id},
      );
      result.add(
        ArchivedDepartment(
          id: '$id',
          name: d['deptName'] as String? ?? '$id',
          teams: [
            for (final t in teams)
              if (t['deptId'] == id)
                t['teamName'] as String? ?? '${t['teamId']}',
          ],
          tasks: [
            for (final task in tasks)
              _archivedTask(task, expectedDepartment: '$id'),
          ],
        ),
      );
    }
    return List.unmodifiable(result);
  }

  ArchivedOrganizationTask _archivedTask(
    Map<String, dynamic> data, {
    String? expectedDepartment,
  }) {
    final departmentId =
        '${requireInt(data['departmentId'], label: '归档任务所属部门')}';
    if (expectedDepartment != null && departmentId != expectedDepartment) {
      throw AppFailure.malformedResponse(message: '归档任务与所属部门不一致。');
    }
    return ArchivedOrganizationTask(
      id: '${requireInt(data['id'], label: '归档任务')}',
      name: data['name'] as String? ?? '',
      departmentId: departmentId,
      status: data['status'] as String? ?? '',
      responsibleName:
          '${requireInt(data['responsibleUserId'], label: '任务负责人')}',
      content: data['detail'] as String? ?? '',
    );
  }

  @override
  Future<ArchivedOrganizationTask> loadArchivedTask(String id) async {
    _requireArchiveActor();
    final data = await adminContractRequest(
      _context.api,
      'GET',
      '/api/admin/tasks/archive/${_id(id, field: 'taskId')}',
    );
    _requireArchiveActor();
    return _archivedTask(asJsonMap(data));
  }

  @override
  Future<List<String>> loadArchivedTaskHistory(String id) async {
    final entries = await _archivePages(
      '/api/admin/task-history/archive/${_id(id, field: 'taskId')}/versions',
    );
    return List.unmodifiable(
      entries.map((entry) {
        final description = entry['summary'];
        if (description is! String) {
          throw AppFailure.malformedResponse(message: '任务历史格式无法识别。');
        }
        final time = entry['recordedAt'];
        return time == null ? description : '$time · $description';
      }),
    );
  }

  static const int pageSize = 100;

  final AdminApiContext _context;

  @override
  Future<OrganizationOverview> loadOverview() async {
    // 三路并行读取；Future.wait 会把首个业务错误原样抛出，
    // 不用 record.wait（它把 AppFailure 包成 ParallelWaitError）。
    final results = await Future.wait<Object>([
      _context.users.loadAll(refresh: true),
      _readAllDepartments(),
      _readAllTeams(),
    ]);
    final users = results[0] as List<AdminUserRecord>;
    final departments = results[1] as List<DepartmentListSummary>;
    final teams = results[2] as List<TeamSummary>;
    if (users.any((u) => !u.hasAffiliationContract)) {
      throw AppFailure.malformedResponse(message: '组织归属信息不完整，请稍后重试。');
    }
    OrgPerson mapPerson(AdminUserRecord user) => OrgPerson(
      id: '${user.id}',
      name: user.name,
      username: user.username,
      position: OrgPosition.parse(user.positionName),
      departmentId: user.departmentId?.toString(),
      teamId: user.teamId?.toString(),
      isEnabled: user.isEnabled,
    );
    final all = [for (final user in users) mapPerson(user)];
    final active = all.where((p) => p.isEnabled).toList();
    OrgPerson? leader(int? id) {
      if (id == null) return null;
      return active.where((p) => p.id == '$id').firstOrNull;
    }

    final byDepartment = <String, List<OrgTeam>>{};
    for (final team in teams) {
      if (team.teamId == null || team.deptId == null) {
        throw AppFailure.malformedResponse(message: '团队信息不完整，请刷新后重试。');
      }
      byDepartment
          .putIfAbsent('${team.deptId}', () => [])
          .add(
            OrgTeam(
              id: '${team.teamId}',
              name: team.teamName ?? '',
              departmentId: '${team.deptId}',
              leader: leader(team.leaderId),
              members: [
                for (final p in active)
                  if (p.teamId == '${team.teamId}' &&
                      p.departmentId == '${team.deptId}')
                    p,
              ],
            ),
          );
    }
    return OrganizationOverview(
      viewer: _currentViewer(users),
      snapshot: OrganizationSnapshot(
        directory: all,
        departments: [
          for (final d in departments)
            if (d.deptId != null)
              OrgDepartment(
                id: '${d.deptId}',
                name: d.deptName ?? '',
                leader: leader(d.leaderId),
                teams: byDepartment['${d.deptId}'] ?? [],
                members: [
                  for (final p in active)
                    if (p.departmentId == '${d.deptId}') p,
                ],
              ),
        ],
      ),
    );
  }

  OrganizationViewer _currentViewer(List<AdminUserRecord> users) {
    final id = _context.actor.userId;
    final current = users
        .where((u) => '${u.id}' == id && u.isEnabled)
        .firstOrNull;
    return OrganizationViewer(
      userId: current == null ? '' : '$id',
      displayName: current?.name ?? '会话身份未知',
      position: OrgPosition.parse(current?.positionName),
    );
  }

  OrganizationViewer _viewer() => OrganizationViewer(
    userId: _context.actor.userId ?? '',
    displayName: _context.actor.displayName ?? '会话身份未知',
    position: OrgPosition.parse(_context.actor.positionName),
  );

  Future<List<DepartmentListSummary>> _readAllDepartments() async {
    final result = <DepartmentListSummary>[];
    var page = 0;
    while (true) {
      final data = await _context.api.invoke(
        (client, authorization) => client.apiDepartmentsGet(
          authorization: authorization,
          page: page,
          size: pageSize,
        ),
      );
      final dto = PageResultDepartmentListSummary.fromJson(asJsonMap(data));
      final last = dto.last;
      if (last == null) {
        throw AppFailure.malformedResponse(message: '部门列表缺少末页标记。');
      }
      result.addAll(dto.items ?? const <DepartmentListSummary>[]);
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

  Future<void> _nameCommand(
    String method,
    String path,
    Map<String, dynamic> body,
    String leaderUserId,
  ) async {
    if (leaderUserId.trim().isNotEmpty) {
      throw AppFailure.validation('负责人请通过组织槽位任命。', fieldName: 'leaderId');
    }
    await _command(method, path, body);
  }

  @override
  Future<void> createDepartment(NewDepartmentDraft draft) => _nameCommand(
    'POST',
    '/api/departments',
    {'deptName': draft.name.trim()},
    draft.leaderUserId,
  );

  @override
  Future<void> updateDepartment(DepartmentUpdateDraft draft) => _nameCommand(
    'PUT',
    '/api/departments/${_id(draft.departmentId, field: 'departmentId')}',
    {'deptName': draft.name.trim()},
    draft.leaderUserId,
  );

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
  Future<void> createTeam(NewTeamDraft draft) =>
      _nameCommand('POST', '/api/teams', {
        'deptId': _id(draft.departmentId, field: 'departmentId'),
        'teamName': draft.name.trim(),
      }, draft.leaderUserId);

  @override
  Future<void> updateTeam(TeamUpdateDraft draft) => _nameCommand(
    'PUT',
    '/api/teams/${_id(draft.teamId, field: 'teamId')}',
    {'teamName': draft.name.trim()},
    draft.leaderUserId,
  );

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
  Future<void> assignTeamLeader(LeaderAssignment assignment) =>
      assignment.leaderUserId.trim().isEmpty
      ? clearLeader(OrgSelection.team(assignment.teamId))
      : placePerson(
          assignment.leaderUserId,
          OrgPlacement.teamLeader(assignment.teamId),
        );
  @override
  Future<void> addTeamMember(MemberAddition addition) =>
      placePerson(addition.userId, OrgPlacement.teamMember(addition.teamId));
  @override
  Future<void> removeTeamMember(MemberRemoval removal) => _command(
    'DELETE',
    '/api/users/${_id(removal.userId, field: 'userId')}/team',
  );
  @override
  Future<void> addDepartmentMember(DepartmentMemberAddition addition) =>
      placePerson(
        addition.userId,
        OrgPlacement.departmentMember(addition.departmentId),
      );
  @override
  Future<void> removeDepartmentMember(DepartmentMemberRemoval removal) =>
      placePerson(removal.userId, const OrgPlacement.pool());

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

  int _id(String raw, {required String field}) {
    final parsed = int.tryParse(raw.trim());
    if (parsed == null || parsed <= 0) {
      throw AppFailure.validation('标识格式不正确。', fieldName: field);
    }
    return parsed;
  }
}
