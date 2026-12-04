import 'package:chopper/chopper.dart';
import 'package:pandora_actions/core/api/generated/openapi.swagger.dart' as gen;
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/time/business_time.dart';

import 'package:pandora_actions/core/people_lookup/people_lookup_repository.dart';

typedef PeopleLookupRequest = Future<Response<dynamic>> Function(
  gen.Openapi client,
  String? authorization,
);
typedef PeopleLookupInvoke = Future<dynamic> Function(
  PeopleLookupRequest request,
);

/// 只使用现有生成客户端，不依赖员工端或管理端 feature。
class PeopleLookupApiRepository implements PeopleLookupRepository {
  PeopleLookupApiRepository(
    this._invoke, {
    required this.currentUserId,
    BusinessTime? time,
  }) : time = time ?? BusinessTime.defaults;
  final PeopleLookupInvoke _invoke;
  final String? Function() currentUserId;
  final BusinessTime time;
  String? _owner;
  Future<List<Map<String, dynamic>>>? _departmentsCache;
  Future<List<Map<String, dynamic>>>? _teamsCache;
  Future<List<LookupPerson>>? _usersCache;
  final Map<String, Future<Set<String>>> _departmentMembers = {};
  final Map<String, Future<Set<String>>> _teamMembers = {};

  @override
  void invalidate() {
    _departmentsCache = null;
    _teamsCache = null;
    _usersCache = null;
    _departmentMembers.clear();
    _teamMembers.clear();
  }

  @override
  Future<List<PeopleLookupRow>> load(
    PeopleLookupLocation location, {
    required String keyword,
    required PeopleLookupScope scope,
  }) async {
    final owner = currentUserId();
    if (_owner != owner) {
      invalidate();
      _owner = owner;
    }
    if (owner == null) throw AppFailure.unauthorized();
    final query = keyword.trim().toLowerCase();
    if (query.isEmpty && location.level == PeopleLookupLevel.root) {
      return [
        for (final department in await _departments())
          PeopleLookupRow.group(
            label: _text(department, 'deptName'),
            subtitle: '查看团队和部门全部人员',
            destination: PeopleLookupLocation(
              level: PeopleLookupLevel.department,
              id: _id(department, 'deptId'),
              label: _text(department, 'deptName'),
            ),
            restrictedBusiness: _requiredBool(department, 'restrictedBusiness'),
          ),
        const PeopleLookupRow.group(
          label: '其他人员',
          subtitle: '管理员、创始人及无部门人员',
          destination: PeopleLookupLocation(
            level: PeopleLookupLevel.other,
            id: 'other',
            label: '其他人员',
          ),
        ),
      ];
    }
    if (query.isEmpty && location.level == PeopleLookupLevel.department) {
      return [
        PeopleLookupRow.group(
          label: '部门全部人员',
          subtitle: '包含未加入团队的部门成员',
          destination: PeopleLookupLocation(
            level: PeopleLookupLevel.departmentPeople,
            id: location.id,
            label: '${location.label} · 全部人员',
          ),
        ),
        for (final team in await _teams())
          if (_id(team, 'deptId') == location.id)
            PeopleLookupRow.group(
              label: _text(team, 'teamName'),
              subtitle: '查看团队成员',
              destination: PeopleLookupLocation(
                level: PeopleLookupLevel.team,
                id: _id(team, 'teamId'),
                label: _text(team, 'teamName'),
              ),
            ),
      ];
    }
    Set<String>? members;
    switch (location.level) {
      case PeopleLookupLevel.department:
      case PeopleLookupLevel.departmentPeople:
        members = await _departmentIds(location.id);
      case PeopleLookupLevel.team:
        members = await _teamIds(location.id);
      case PeopleLookupLevel.other:
        members = await _otherIds();
      case PeopleLookupLevel.root:
        break;
    }
    final unique = <String, PeopleLookupRow>{};
    for (final person in await _users()) {
      if (!scope.allows(person.id) ||
          (members != null && !members.contains(person.id))) {
        continue;
      }
      if (query.isNotEmpty &&
          !person.name.toLowerCase().contains(query) &&
          !person.username.toLowerCase().contains(query)) {
        continue;
      }
      unique[person.id] = PeopleLookupRow.person(person);
    }
    // 每次进入人员层或刷新均复核，不缓存授权结果。最多两个候选并发，
    // 每人两种资源各读一条；不以职位/目录可见性猜测业务权限。
    final candidates = unique.values.toList();
    if (!scope.requireBusinessAccess) return List.unmodifiable(candidates);
    final checked = <PeopleLookupRow>[];
    for (var start = 0; start < candidates.length; start += 2) {
      final end = start + 2 < candidates.length ? start + 2 : candidates.length;
      checked.addAll(
        await Future.wait([
          for (final row in candidates.sublist(start, end))
            _withBusinessAccess(row),
        ]),
      );
    }
    return List.unmodifiable(checked);
  }

  Future<PeopleLookupRow> _withBusinessAccess(PeopleLookupRow row) async {
    final person = row.person!;
    final id = int.parse(person.id);
    // 后端按创建人和日期区间分页；空日期是 400，不是“无权限”。
    final today = time.dateToApi(time.today());
    Future<bool> allowed(PeopleLookupRequest request) async {
      try {
        await _invoke(request);
        return true;
      } on AppFailure catch (failure) {
        if (failure.kind == FailureKind.forbidden) return false;
        rethrow;
      }
    }

    final access = await Future.wait([
      allowed(
        (client, auth) => client.apiTasksGet(
          authorization: auth,
          associatedUserId: id,
          page: 0,
          size: 1,
        ),
      ),
      allowed(
        (client, auth) => client.apiJournalsGet(
          authorization: auth,
          creatorId: id,
          start: today,
          end: today,
          page: 0,
          size: 1,
        ),
      ),
    ]);
    return PeopleLookupRow.person(
      LookupPerson(
        id: person.id,
        name: person.name,
        username: person.username,
        position: person.position,
        canViewBusiness: access.every((value) => value),
      ),
    );
  }

  Future<List<Map<String, dynamic>>> _departments() => _departmentsCache ??=
      _pages(
        (page) => _invoke(
          (client, auth) => client.apiDepartmentsGet(
            authorization: auth,
            page: page,
            size: 100,
          ),
        ),
      ).catchError((Object error) {
        _departmentsCache = null;
        throw error;
      });
  Future<List<Map<String, dynamic>>> _teams() => _teamsCache ??=
      _pages(
        (page) => _invoke(
          (client, auth) =>
              client.apiTeamsGet(authorization: auth, page: page, size: 100),
        ),
      ).catchError((Object error) {
        _teamsCache = null;
        throw error;
      });
  Future<List<LookupPerson>> _users() =>
      _usersCache ??= _readUsers().catchError((Object error) {
        _usersCache = null;
        throw error;
      });
  Future<List<LookupPerson>> _readUsers() async {
    final rows = await _pages(
      (page) => _invoke(
        (client, auth) => client.apiUsersGet(
          authorization: auth,
          page: page,
          size: 100,
          status: 'ENABLED',
        ),
      ),
    );
    return [
      for (final row in rows)
        LookupPerson(
          id: _id(row, 'userId'),
          name: _optionalText(row, 'realName').isEmpty
              ? _text(row, 'username')
              : _optionalText(row, 'realName'),
          username: _text(row, 'username'),
          position: _optionalText(row, 'position'),
        ),
    ];
  }

  Future<Set<String>> _departmentIds(String id) =>
      _departmentMembers.putIfAbsent(
        id,
        () => _readDepartmentIds(id).catchError((Object error) {
          _departmentMembers.remove(id);
          throw error;
        }),
      );
  Future<Set<String>> _readDepartmentIds(String id) async {
    final rows = await _pages(
      (page) => _invoke(
        (client, auth) => client.apiUsersGet(
          authorization: auth,
          departmentId: int.parse(id),
          page: page,
          size: 100,
        ),
      ),
    );
    return {for (final row in rows) _id(row, 'userId')};
  }

  Future<Set<String>> _teamIds(String id) => _teamMembers.putIfAbsent(
    id,
    () => _readTeamIds(id).catchError((Object error) {
      _teamMembers.remove(id);
      throw error;
    }),
  );
  Future<Set<String>> _readTeamIds(String id) async {
    final rows = await _pages(
      (page) => _invoke(
        (client, auth) => client.apiUsersGet(
          authorization: auth,
          teamId: int.parse(id),
          page: page,
          size: 100,
        ),
      ),
    );
    return {for (final row in rows) _id(row, 'userId')};
  }

  Future<Set<String>> _otherIds() async {
    final departments = await _departments();
    final assigned = <String>{};
    // 现有关系接口需按部门查询，只在进入“其他人员”时读取；最多四个并发。
    for (int start = 0; start < departments.length; start += 4) {
      final end = start + 4 < departments.length
          ? start + 4
          : departments.length;
      final groups = await Future.wait([
        for (final department in departments.sublist(start, end))
          _departmentIds(_id(department, 'deptId')),
      ]);
      for (final group in groups) {
        assigned.addAll(group);
      }
    }
    return {
      for (final person in await _users())
        if (!assigned.contains(person.id) || _isCompanyRole(person.position))
          person.id,
    };
  }

  bool _isCompanyRole(String role) =>
      const {'ADMIN', 'FOUNDER', '管理员', '创始人'}.contains(role.toUpperCase());

  Future<List<Map<String, dynamic>>> _pages(
    Future<dynamic> Function(int page) request,
  ) async {
    final result = <Map<String, dynamic>>[];
    for (int page = 0; ; page++) {
      final raw = await request(page);
      if (raw is! Map) throw _malformed();
      final rows = _list(raw['items']);
      result.addAll(rows);
      if (raw['last'] == true) return result;
      if (raw['last'] != false || rows.isEmpty) throw _malformed();
    }
  }

  List<Map<String, dynamic>> _list(Object? raw) {
    if (raw is! List) throw _malformed();
    return [
      for (final row in raw)
        if (row is Map) Map<String, dynamic>.from(row) else throw _malformed(),
    ];
  }

  String _id(Map<String, dynamic> row, String field) {
    final value = row[field];
    if (value is! int || value <= 0) throw _malformed();
    return '$value';
  }

  String _text(Map<String, dynamic> row, String field) {
    final value = _optionalText(row, field);
    if (value.isEmpty) throw _malformed();
    return value;
  }

  bool _requiredBool(Map<String, dynamic> row, String field) {
    final value = row[field];
    if (value is! bool) throw _malformed();
    return value;
  }

  String _optionalText(Map<String, dynamic> row, String field) {
    final value = row[field];
    if (value == null) return '';
    if (value is! String) throw _malformed();
    return value.trim();
  }

  AppFailure _malformed() =>
      AppFailure.malformedResponse(developerDetail: '人员目录响应不符合分页或摘要契约。');
}
