import 'dart:io';

import 'package:pandora_actions/core/api/generated/openapi.swagger.dart' as api;
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/api/admin_contract_api.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';

import 'api_admin/support/test_admin_api.dart';

void main() {
  // Generated transport remains owned by A; D must not hand-edit it.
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

  test('noLegacyAffiliationRepositoryCalls', () {
    for (final file
        in Directory('lib/admin')
            .listSync(recursive: true)
            .whereType<File>()
            .where((f) => f.path.endsWith('.dart'))) {
      final source = file.readAsStringSync();
      expect(
        RegExp(
          r'client\.apiUserDepartments|client\.apiUsers[^ (]*Teams|client\.apiTeams[^ (]*Members',
        ).hasMatch(source),
        isFalse,
        reason: file.path,
      );
      expect(
        source.contains("'/api/user-departments"),
        isFalse,
        reason: file.path,
      );
    }
  });
  test('personnelProfileRejectsAffiliationFields', () async {
    final backend = MockBackend();
    addTearDown(() => backend.api.close());
    backend.handler = (_) async => apiFail(
      'VALIDATION_FAILED',
      '归属请在组织页操作',
      fields: {'departmentId': '禁止写入'},
    );
    await expectLater(
      adminContractRequest(
        backend.api,
        'PUT',
        '/api/users/3',
        body: {'departmentId': 10},
      ),
      throwsA(
        isA<AppFailure>()
            .having((f) => f.kind, 'kind', FailureKind.validation)
            .having((f) => f.fieldName, 'field', 'departmentId'),
      ),
    );
    expect(backend.requests, hasLength(1), reason: '拒绝后不通过旧关系接口补写');
  });
}
