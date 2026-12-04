import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/field/api/field_data_sources.dart';
import 'package:pandora_actions/field/features/customer/api/customer_projection_codec.dart';
import 'package:pandora_actions/field/features/customer/customer_models.dart';

import 'support.dart';

const _base = {'id': 9, 'name': '客户', 'customerType': 'ORDINARY'};
const _input = (
  name: '客户',
  customerType: CustomerType.ordinary,
  contactName: null,
  contactPhone: null,
  address: '',
  notes: null,
);

Map<String, Object> _page(List<Object> items, {int page = 0}) => {
  'items': items,
  'page': page,
  'size': 20,
  'total': items.length,
};

void main() {
  test(
    'production data source preserves projection presence and PATCH semantics',
    () async {
      final harness = FieldApiTestHarness((request) async {
        final path = request.url.path;
        switch ('${request.method} $path') {
          case 'GET /api/customers':
            expect(request.url.queryParameters, containsPair('keyword', '客户'));
            return jsonResponse(_page([_base]));
          case 'GET /api/customers/9':
            return jsonResponse({
              ..._base,
              'address': null,
              'membershipContracts': _page([
                {
                  'relationId': 3,
                  'contractNo': 'C-03',
                  'signedOn': '2026-11-29',
                },
              ]),
            });
          case 'POST /api/customers':
            expect(
              jsonDecode(request.body),
              containsPair('customerType', 'ORDINARY'),
            );
            return jsonResponse(_base);
          case 'PATCH /api/customers/9':
            final body = jsonDecode(request.body) as Map;
            expect(body, containsPair('address', null));
            expect(body.containsKey('contactName'), isFalse);
            return jsonResponse(_base);
          default:
            fail('Unexpected request: ${request.method} $path');
        }
      });
      addTearDown(harness.dispose);
      final repository = FieldDataSources.fromApi(await harness.build())
          .customerRepository!;
      expect(
        (await repository.listCustomers(
          keyword: '客户',
          page: 0,
          size: 20,
        )).items.single.name,
        '客户',
      );
      final detail = await repository.loadCustomer(9);
      expect(detail.contact, isNull);
      expect(detail.address, isNotNull);
      expect(detail.address!.value, isNull);
      expect(detail.membershipBenefits, isNull);
      expect(
        detail.membershipContracts!.items.single.signedOn,
        DateTime(2026, 11, 29),
      );
      expect((await repository.createCustomer(_input)).id, 9);
      expect((await repository.updateCustomer(9, _input)).id, 9);
      expect(
        harness.requests.every(
          (r) => r.headers['authorization'] == 'Bearer test-token',
        ),
        isTrue,
      );
    },
  );

  test('创建前候选只按本人 customer_user 查询', () async {
    final harness = FieldApiTestHarness((request) async {
      expect(request.method, 'GET');
      expect(request.url.path, '/api/customers/task-create-candidates');
      expect(request.url.queryParameters.containsKey('taskId'), isFalse);
      expect(request.url.queryParameters, containsPair('keyword', '客户'));
      expect(request.url.queryParameters, containsPair('page', '0'));
      expect(request.url.queryParameters, containsPair('size', '20'));
      return jsonResponse(_page([_base]));
    });
    addTearDown(harness.dispose);
    final repository = FieldDataSources.fromApi(await harness.build())
        .customerRepository!;

    final page = await repository.listTaskCreateCandidates(
      keyword: '客户',
      page: 0,
      size: 20,
    );
    expect(page.items.single.id, 9);
    expect(harness.requests, hasLength(1));
    expect(
      harness.requests.single.headers['Authorization'],
      'Bearer test-token',
    );
  });

  test('创建前候选分页、排序与128码点', () async {
    final keyword = List.filled(128, '客').join();
    final harness = FieldApiTestHarness((request) async {
      expect(request.url.path, '/api/customers/task-create-candidates');
      expect(request.url.queryParameters, containsPair('keyword', keyword));
      expect(request.url.queryParameters, containsPair('page', '1'));
      expect(request.url.queryParameters, containsPair('size', '2'));
      return jsonResponse({
        'items': [
          {..._base, 'id': 21, 'name': '同序客户'},
          {..._base, 'id': 22, 'name': '同序客户'},
        ],
        'page': 1,
        'size': 2,
        'total': 3,
      });
    });
    addTearDown(harness.dispose);
    final repository = FieldDataSources.fromApi(await harness.build())
        .customerRepository!;

    final page = await repository.listTaskCreateCandidates(
      keyword: keyword,
      page: 1,
      size: 2,
    );
    expect(page.items.map((item) => item.id), <int>[21, 22]);
    expect(page.total, 3);
    expect(page.hasMore, isFalse);
  });

  test(
    'generated transport covers membership, access and task relations',
    () async {
      final dates = {'startsOn': '2026-01-01', 'endsOn': '2026-12-31'};
      final contract = {
        'relationId': 3,
        'contractNo': 'C-03',
        'signedOn': '2026-01-01',
      };
      final member = {'id': 7, 'name': '年卡', 'benefitsContent': '权益'};
      final grant = {
        'id': 1,
        'userId': 42,
        'canViewContact': false,
        'canViewAddress': false,
        'canViewNotes': false,
        'canViewMembership': false,
        'canViewContract': true,
        'grantedBy': 1,
        'active': true,
      };
      final management = {...contract, ...dates, 'membershipId': 7};
      final harness = FieldApiTestHarness((request) async {
        switch ('${request.method} ${request.url.path}') {
          case 'GET /api/memberships':
            return jsonResponse(_page([member]));
          case 'POST /api/memberships':
          case 'PATCH /api/memberships/7':
            expect(
              jsonDecode(request.body),
              containsPair('benefitsContent', '权益'),
            );
            return jsonResponse(member);
          case 'GET /api/customers/9/memberships':
            final projection = request.url.queryParameters['projection'];
            expect(request.url.queryParameters, containsPair('page', '1'));
            return jsonResponse(
              _page([
                switch (projection) {
                  'management' => management,
                  'benefits' => {
                    'relationId': 3,
                    'name': '年卡',
                    'benefitsContent': '权益',
                    ...dates,
                  },
                  'contracts' => contract,
                  _ => fail('Unknown projection: $projection'),
                },
              ], page: 1),
            );
          case 'POST /api/customers/9/memberships':
          case 'PATCH /api/customers/9/memberships/3':
            expect(jsonDecode(request.body), {
              'membershipId': 7,
              'contractNo': 'C-03',
              'signedOn': '2026-01-01',
              ...dates,
            });
            return jsonResponse(management);
          case 'GET /api/customers/9/users':
            return jsonResponse(_page([grant]));
          case 'PUT /api/customers/9/users/42':
            expect(jsonDecode(request.body), {
              'canViewContact': false,
              'canViewAddress': false,
              'canViewNotes': false,
              'canViewMembership': false,
              'canViewContract': true,
            });
            return jsonResponse(grant);
          case 'DELETE /api/customers/9/users/42':
          case 'PUT /api/tasks/6/customers/9':
          case 'DELETE /api/tasks/6/customers/9':
            return jsonResponse(null);
          case 'GET /api/customers/task-candidates':
            expect(request.url.queryParameters, containsPair('taskId', '6'));
            expect(request.url.queryParameters, containsPair('keyword', '客户'));
            return jsonResponse(_page([_base]));
          case 'GET /api/tasks/6/customers':
            return jsonResponse(_page([_base]));
          default:
            fail('Unexpected request: ${request.method} ${request.url.path}');
        }
      });
      addTearDown(harness.dispose);
      final repository = FieldDataSources.fromApi(await harness.build())
          .customerRepository!;
      expect(
        (await repository.listMemberships(page: 0, size: 20)).items.single.id,
        7,
      );
      await repository.saveMembership(name: '年卡', benefitsContent: '权益');
      await repository.saveMembership(id: 7, name: '年卡', benefitsContent: '权益');
      final managed = await repository.listCustomerMemberships(
        9,
        page: 1,
        size: 20,
      );
      expect(managed.items.single.values.membershipId, 7);
      expect(
        (await repository.listCustomerBenefits(
          9,
          page: 1,
          size: 20,
        )).items.single.name,
        '年卡',
      );
      expect(
        (await repository.listCustomerContracts(
          9,
          page: 1,
          size: 20,
        )).items.single.contractNo,
        'C-03',
      );
      await repository.saveCustomerMembership(9, managed.items.single.values);
      await repository.saveCustomerMembership(
        9,
        managed.items.single.values,
        relationId: 3,
      );
      final users = await repository.listCustomerUsers(9, page: 0, size: 20);
      expect(users.items.single.access.canViewContract, isTrue);
      expect(users.items.single.access.canViewMembership, isFalse);
      await repository.setCustomerUser(9, 42, users.items.single.access);
      await repository.removeCustomerUser(9, 42);
      expect(
        (await repository.listTaskCandidates(
          6,
          keyword: '客户',
          page: 0,
          size: 20,
        )).items.single.id,
        9,
      );
      expect(
        (await repository.listTaskCustomers(
          6,
          page: 0,
          size: 20,
        )).items.single.id,
        9,
      );
      await repository.bindTaskCustomer(6, 9);
      await repository.unbindTaskCustomer(6, 9);
      expect(harness.requests, hasLength(15));
    },
  );

  test('forbidden and invalid projections become typed failures', () async {
    final harness = FieldApiTestHarness((request) async {
      if (request.url.path.endsWith('/9')) {
        return errorResponse(403, code: 'FORBIDDEN', message: '无权限');
      }
      return jsonResponse({..._base, 'customerType': 'UNKNOWN'});
    });
    addTearDown(harness.dispose);
    final repository = FieldDataSources.fromApi(await harness.build())
        .customerRepository!;
    await expectLater(
      repository.loadCustomer(9),
      throwsA(
        isA<AppFailure>().having((f) => f.kind, 'kind', FailureKind.forbidden),
      ),
    );
    await expectLater(
      repository.loadCustomer(10),
      throwsA(
        isA<AppFailure>().having(
          (f) => f.kind,
          'kind',
          FailureKind.malformedResponse,
        ),
      ),
    );
  });

  test('absent projections remain absent, including other membership data', () {
    final view = CustomerProjectionCodec.customer({
      ..._base,
      'address': null,
      'membershipContracts': {
        'items': [
          {'relationId': 3, 'contractNo': 'C-03', 'signedOn': '2026-11-29'},
        ],
        'page': 0,
        'size': 20,
        'total': 21,
      },
    });
    expect(view.type, CustomerType.ordinary);
    expect(view.contact, isNull);
    expect(view.address, isNotNull);
    expect(view.address!.value, isNull);
    expect(view.membershipBenefits, isNull);
    expect(view.membershipContracts!.items.single.contractNo, 'C-03');
    expect(view.membershipContracts!.hasMore, isTrue);
  });

  test('benefits-only response does not manufacture contracts', () {
    final view = CustomerProjectionCodec.customer({
      ..._base,
      'membershipBenefits': {'items': [], 'page': 0, 'size': 20, 'total': 0},
    });
    expect(view.membershipBenefits!.items, isEmpty);
    expect(view.membershipContracts, isNull);
  });

  test('unknown customer type fails rather than displaying the wrong type', () {
    expect(
      () =>
          CustomerProjectionCodec.customer({..._base, 'customerType': 'OTHER'}),
      throwsFormatException,
    );
  });
}
