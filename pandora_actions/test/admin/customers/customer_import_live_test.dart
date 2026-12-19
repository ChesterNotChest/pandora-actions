// Run via AdminImportLiveTest against an isolated MySQL test schema.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:pandora_actions/admin/features/api/admin_api_context.dart';
import 'package:pandora_actions/admin/features/home/api/backend_admin_home_repository.dart';
import 'package:pandora_actions/admin/features/customer_import/api/admin_customer_import_repository.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';

import '../../api_admin/support/test_admin_api.dart';

void main() {
  final env = Platform.environment;
  final port = env['IMPORT_TEST_PORT'];
  final skip = port == null ? 'Run via AdminImportLiveTest' : false;
  late TestAdminApi api;
  setUp(() {
    api = TestAdminApi(
      httpClient: http.Client(),
      token: env['IMPORT_TEST_TOKEN']!,
      baseUrl: Uri.http('127.0.0.1:$port', ''),
    );
    addTearDown(api.close);
  });
  test('核对来源计数与归档口径', () async {
    final repository = BackendAdminHomeRepository(AdminApiContext(api: api));
    expect(
      await Future.wait([
        repository.readActiveHeadcount(),
        repository.readDepartmentCount(),
        repository.readTeamCount(),
        repository.readGoalCount(),
      ]),
      env['IMPORT_TEST_COUNTS']!.split(',').map(int.parse),
    );
  }, skip: skip);
  test('冲突批次无部分写入', () async {
    final repository = AdminCustomerImportRepository(api);
    Map<String, dynamic> row(int index, String suffix, String amount) => {
      'row': index,
      'sourceOrderAt': 1790814600000,
      'customer': {
        'name': env['IMPORT_TEST_PREFIX']! + suffix,
        'membershipExpiresOn': '2027-12-01',
        'benefitsReturnedAmount': amount,
        'activityParticipationCount': 7,
        'noWinCount': 2,
      },
    };
    final first = row(2, 'A', '10.00');
    final existing = row(3, 'Z', '20.00');
    await repository.commitCustomerImport([existing]);
    final before = (await repository.previewCustomerImport([
      existing,
    ]))['rows'].first;
    final conflict = row(3, 'Z', '21.00')
      ..['expectedCustomerId'] = before['matchedCustomerId']
      ..['expectedCustomerUpdatedAt'] = before['existing']['updatedAt'];
    await expectLater(
      repository.commitCustomerImport([first, conflict]),
      throwsA(
        isA<AppFailure>().having(
          (e) => e.fields.keys,
          'fields',
          contains('rows.3.name'),
        ),
      ),
    );
    final after = await repository.previewCustomerImport([first, existing]);
    expect(after['rows'].map((r) => r['status']), ['CREATE', 'SKIP']);
  }, skip: skip);
}
