import 'dart:io';

import 'package:pandora_actions/core/api/generated/openapi.swagger.dart' as api;
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/api/admin_contract_api.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';

import 'api_admin/support/test_admin_api.dart';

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
