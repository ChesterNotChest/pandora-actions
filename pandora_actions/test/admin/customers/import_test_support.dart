import 'package:pandora_actions/admin/features/home/admin_home_repository.dart';

import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/customer_import/api/admin_customer_import_repository.dart';
import 'package:pandora_actions/admin/features/customer_import/customer_import.dart';
import 'package:pandora_actions/admin/features/customer_import/customer_import_page.dart';
import 'package:pandora_actions/admin/shell/admin_page_bindings.dart';
import 'package:pandora_actions/admin/shell/admin_routes.dart';

import '../../api_admin/support/test_admin_api.dart';
import '../shell/support/admin_shell_test_support.dart';

XFile importFixture() => XFile.fromData(
  Uint8List(1),
  name: 'customers.xlsx',
  path: 'customers.xlsx',
);

Map<String, dynamic> previewProjection(int number) => {
  'row': number,
  'matchedCustomerId': 42,
  'status': 'UPDATE',
  'existing': {
    'customerType': 'ENTERPRISE',
    'notes': '库内备注',
    'membershipExpiresOn': '2027-01-01',
    'sourceOrderAt': 1790814600000,
    'updatedAt': '2026-12-01T00:00:00.123Z',
  },
  'errors': <String, String>{},
};

Future<void> pumpImport(
  WidgetTester tester,
  FakeAdminSessionPort session,
  MockBackend backend, {
  int rowCount = 2,
  AdminHomeRepository? metrics,
  Future<XFile?> Function()? picker,
}) async {
  addTearDown(backend.api.close);
  await pumpAdminApp(
    tester,
    session: session,
    initialLocation: AdminRoutes.customerImport,
    bindings: AdminPageBindings(
      customerImport: (_, state) => CustomerImportPage(
        metrics: metrics,
        gateway: AdminCustomerImportRepository(backend.api),
        pickFile: picker ?? () async => importFixture(),
        parseFile: (_) async => [
          for (var i = 4; i < 4 + rowCount; i++)
            CustomerImportRow(
              number: i,
              source: [
                '样例客户$i',
                '2028-01-01',
                '30',
                '8',
                '2',
                '2026-10-01 08:30:00',
              ],
              membershipExpiresOn: DateTime.utc(2028),
              sourceOrderAt: 1790814600000,
              errors: const {},
            ),
        ],
      ),
    ),
  );
  await tester.tap(find.text('选择 Excel'));
  await tester.pump();
}
