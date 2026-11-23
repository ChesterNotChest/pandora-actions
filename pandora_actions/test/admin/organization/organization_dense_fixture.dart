import 'package:pandora_actions/admin/features/organization/organization_models.dart';

import 'organization_test_support.dart';

/// Test-only 207 people: 3 departments, 6 teams, 120 team members,
/// 36 direct members, 40 candidates, 9 leaders and 2 root identities.
BoardArchiveRepository denseOrganizationRepository() =>
    BoardArchiveRepository()..overview = denseOrganizationOverview();

OrganizationOverview denseOrganizationOverview() {
  const surnames = ['林', '陈', '王', '张', '刘', '周', '李', '许', '吴', '郑', '赵'];
  const names = [
    '予安',
    '清禾',
    '一诺',
    '明远',
    '知夏',
    '子墨',
    '书宁',
    '思齐',
    '若溪',
    '景行',
    '星澜',
    '嘉树',
    '雨桐',
    '亦辰',
    '可欣',
    '沐阳',
    '语晨',
    '安然',
    '云舟',
    '若初',
  ];
  var index = 0;
  final directory = <OrgPerson>[personAdmin, personFounder];
  OrgPerson person(
    String id, {
    String? department,
    String? team,
    OrgPosition role = OrgPosition.employee,
  }) {
    final n = index++;
    final result = OrgPerson(
      id: id,
      name: '${surnames[n ~/ names.length]}${names[n % names.length]}',
      username: id,
      position: role,
      departmentId: department,
      teamId: team,
    );
    directory.add(result);
    return result;
  }

  final departments = <OrgDepartment>[];
  const departmentNames = ['研发部', '产品部', '市场部'];
  const teamNames = [
    ['客户端组', '服务端组'],
    ['产品设计组', '用户研究组'],
    ['品牌增长组', '客户运营组'],
  ];
  for (var d = 0; d < 3; d++) {
    final id = 'dense-d${d + 1}';
    final head = person(
      '$id-head',
      department: id,
      role: OrgPosition.departmentHead,
    );
    final members = <OrgPerson>[head];
    for (var i = 1; i <= 12; i++) {
      members.add(
        person('$id-direct-${i.toString().padLeft(2, '0')}', department: id),
      );
    }
    final teams = <OrgTeam>[];
    for (var t = 0; t < 2; t++) {
      final teamId = '$id-t${t + 1}';
      final leader = person(
        '$teamId-head',
        department: id,
        team: teamId,
        role: OrgPosition.teamLeader,
      );
      final teamMembers = <OrgPerson>[leader];
      for (var i = 1; i <= 20; i++) {
        teamMembers.add(
          person(
            '$teamId-${i.toString().padLeft(2, '0')}',
            department: id,
            team: teamId,
          ),
        );
      }
      members.addAll(teamMembers);
      teams.add(
        OrgTeam(
          id: teamId,
          name: teamNames[d][t],
          departmentId: id,
          leader: leader,
          members: teamMembers,
        ),
      );
    }
    departments.add(
      OrgDepartment(
        id: id,
        name: departmentNames[d],
        leader: head,
        members: members,
        teams: teams,
      ),
    );
  }
  for (var i = 1; i <= 40; i++) {
    person('dense-pool-${i.toString().padLeft(2, '0')}');
  }
  return OrganizationOverview(
    viewer: adminViewer,
    snapshot: OrganizationSnapshot(
      departments: departments,
      directory: directory,
    ),
  );
}
