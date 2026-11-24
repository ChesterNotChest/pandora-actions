import 'package:pandora_actions/core/people_lookup/people_lookup_repository.dart';

import 'organization_models.dart';

/// 复用已由服务端授权读取的真实组织快照，不创建第二套组织或推测归属。
class OrganizationPeopleLookupRepository implements PeopleLookupRepository {
  OrganizationPeopleLookupRepository(this.snapshot);
  final OrganizationSnapshot snapshot;

  LookupPerson _person(OrgPerson person) => LookupPerson(
    id: person.id,
    name: person.name,
    username: person.username,
    position: person.position.label,
  );

  Set<String> _departmentIds(OrgDepartment department) => {
    for (final person in department.members) person.id,
    if (department.leader != null) department.leader!.id,
    for (final person in snapshot.directory)
      if (person.isEnabled && person.departmentId == department.id) person.id,
    for (final team in department.teams) ...[
      for (final person in team.members) person.id,
      if (team.leader != null) team.leader!.id,
    ],
  };

  @override
  Future<List<PeopleLookupRow>> load(
    PeopleLookupLocation location, {
    required String keyword,
    required PeopleLookupScope scope,
  }) async {
    final query = keyword.trim().toLowerCase();
    final departments = snapshot.departments;
    final people = <String, OrgPerson>{
      for (final person in snapshot.directory) person.id: person,
      for (final department in departments) ...{
        for (final person in department.members) person.id: person,
        if (department.leader != null)
          department.leader!.id: department.leader!,
        for (final team in department.teams) ...{
          for (final person in team.members) person.id: person,
          if (team.leader != null) team.leader!.id: team.leader!,
        },
      },
    };
    if (query.isEmpty && location.level == PeopleLookupLevel.root) {
      return [
        for (final department in departments)
          PeopleLookupRow.group(
            label: department.name,
            destination: PeopleLookupLocation(
              level: PeopleLookupLevel.department,
              id: department.id,
              label: department.name,
            ),
          ),
        const PeopleLookupRow.group(
          label: '其他人员',
          subtitle: '当前目录中未定位到部门的可见人员',
          destination: PeopleLookupLocation(
            level: PeopleLookupLevel.other,
            id: 'other',
            label: '其他人员',
          ),
        ),
      ];
    }
    final department = snapshot.departmentOf(location.id);
    if (query.isEmpty &&
        location.level == PeopleLookupLevel.department &&
        department != null) {
      return [
        PeopleLookupRow.group(
          label: '部门全部人员',
          destination: PeopleLookupLocation(
            level: PeopleLookupLevel.departmentPeople,
            id: department.id,
            label: '${department.name} · 全部人员',
          ),
        ),
        for (final team in department.teams)
          PeopleLookupRow.group(
            label: team.name,
            destination: PeopleLookupLocation(
              level: PeopleLookupLevel.team,
              id: team.id,
              label: team.name,
            ),
          ),
      ];
    }
    Set<String>? ids;
    switch (location.level) {
      case PeopleLookupLevel.root:
        break;
      case PeopleLookupLevel.department:
      case PeopleLookupLevel.departmentPeople:
        ids = department == null ? <String>{} : _departmentIds(department);
      case PeopleLookupLevel.team:
        final team = snapshot.teamOf(location.id);
        ids = {
          if (team != null) ...[
            for (final person in team.members) person.id,
            if (team.leader != null) team.leader!.id,
          ],
        };
      case PeopleLookupLevel.other:
        final located = {
          for (final department in departments) ..._departmentIds(department),
        };
        ids = people.keys.where((id) => !located.contains(id)).toSet();
    }
    return [
      for (final person in people.values)
        if (scope.allows(person.id) &&
            (ids == null || ids.contains(person.id)) &&
            (query.isEmpty ||
                person.name.toLowerCase().contains(query) ||
                person.username.toLowerCase().contains(query)))
          PeopleLookupRow.person(_person(person)),
    ];
  }

  @override
  void invalidate() {} // 业务表单每次打开使用当前控制器快照，写入仍重新授权。
}
