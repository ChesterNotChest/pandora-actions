import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/api/generated/openapi.swagger.dart' as api;

void main() {
  test('team rename omits department and supports clearing leader', () {
    final json = const api.UpdateTeamRequest(teamName: 'Renamed').toJson();
    expect(json.containsKey('deptId'), isFalse);
    expect(json['teamName'], 'Renamed');
    expect(json.containsKey('leaderId'), isTrue);
    expect(json['leaderId'], isNull);
  });

  test('external user identity retains values beyond 32 bits', () {
    const userId = 4294967296;
    final json = const api.CreateUserDepartmentRequest(
      userId: userId,
      deptId: 3,
    ).toJson();
    expect(json['userId'], userId);
    expect(api.CreateUserDepartmentRequest.fromJson(json).userId, userId);
  });
}
