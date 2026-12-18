import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/customer_import/api/admin_customer_import_repository.dart';

import '../support/test_admin_api.dart';

void main() {
  test(
    'customer import keeps omitted fields and explicit null distinct',
    () async {
      final harness = MockBackend();
      harness.handler = (request) async {
        final payload = jsonDecode(request.body) as Map;
        final row = (payload['rows'] as List).single as Map;
        final customer = row['customer'] as Map;
        expect(request.method, 'POST');
        if (request.url.path == '/api/customers/import/preview') {
          expect(customer.containsKey('notes'), isFalse);
          expect(customer.containsKey('customerType'), isFalse);
          return ok({'rows': []});
        }
        expect(request.url.path, '/api/customers/import');
        expect(row['expectedCustomerId'], 9);
        expect(customer, containsPair('notes', null));
        return ok({'created': 0, 'updated': 1, 'skipped': 0});
      };
      addTearDown(harness.api.close);
      final gateway = AdminCustomerImportRepository(harness.api);
      await gateway.previewCustomerImport([
        {
          'row': 2,
          'customer': {'name': '客户'},
        },
      ]);
      final result = await gateway.commitCustomerImport([
        {
          'row': 2,
          'expectedCustomerId': 9,
          'customer': {'name': '客户', 'notes': null},
        },
      ]);
      expect(result['updated'], 1);
    },
  );
}
