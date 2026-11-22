import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/api/generated/openapi.swagger.dart' as api;

void main() {
  test(
    'team rename omits department and leader; leader uses its own command',
    () {
      final json = const api.UpdateTeamRequest(teamName: 'Renamed').toJson();
      expect(json.containsKey('deptId'), isFalse);
      expect(json['teamName'], 'Renamed');
      expect(json.containsKey('leaderId'), isFalse);
    },
  );

  test('single affiliation retains values beyond 32 bits', () {
    const userId = 4294967296;
    final json = const api.Summary(
      userId: userId,
      departmentId: 3,
      teamId: null,
    ).toJson();
    expect(json['userId'], userId);
    expect(api.Summary.fromJson(json).userId, userId);
    expect(api.Summary.fromJson(json).departmentId, 3);
    expect(api.Summary.fromJson(json).teamId, isNull);
  });

  test('department and team write bodies do not carry leaderId', () {
    expect(
      const api.CreateDepartmentRequest(deptName: '研发部').toJson().keys,
      <String>['deptName'],
    );
    expect(
      const api.CreateTeamRequest(deptId: 10, teamName: '平台组').toJson().keys,
      containsAll(<String>['deptId', 'teamName']),
    );
    expect(
      const api.CreateTeamRequest(deptId: 10, teamName: '平台组').toJson(),
      isNot(contains('leaderId')),
    );
  });
}
