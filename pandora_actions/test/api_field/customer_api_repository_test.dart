import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/field/api/field_data_sources.dart';
import 'package:pandora_actions/field/features/customer/customer_import.dart';
import 'package:pandora_actions/field/features/customer/api/customer_projection_codec.dart';
import 'package:pandora_actions/field/features/customer/customer_models.dart';

import 'support.dart';

const _base = {'id': 9, 'name': '客户', 'customerType': 'ORDINARY'};
final _input = (
  name: '客户',
  customerType: CustomerType.ordinary,
  contactName: null,
  contactPhone: null,
  address: '',
  notes: null,
  membershipExpiresOn: DateTime.utc(2027, 1, 31),
  benefitsReturnedAmount: '12.30',
  activityParticipationCount: 3,
  noWinCount: 1,
);

Map<String, Object> _page(List<Object> items, {int page = 0}) => {
  'items': items,
  'page': page,
  'size': 20,
  'total': items.length,
};

Map<String, Object?> _grant() => {
  'id': 1,
  'userId': 42,
  'name': '授权员工',
  'canViewContact': false,
  'canViewAddress': false,
  'canViewNotes': false,
  'canViewMembership': true,
  'canViewActivityParticipationCount': true,
  'canViewNoWinCount': false,
  'grantedBy': 1,
  'createdAt': '2026-01-01T00:00:00.123Z',
  'revokeAt': null,
};

void main() {
  test(
    'customer import keeps omitted fields and explicit null distinct',
    () async {
      final harness = FieldApiTestHarness((request) async {
        final payload = jsonDecode(request.body) as Map;
        final row = (payload['rows'] as List).single as Map;
        final customer = row['customer'] as Map;
        expect(request.method, 'POST');
        if (request.url.path.endsWith('/preview')) {
          expect(customer.containsKey('notes'), isFalse);
          expect(customer.containsKey('customerType'), isFalse);
          return jsonResponse({'rows': []});
        }
        expect(request.url.path, '/api/customers/import');
        expect(row['expectedCustomerId'], 9);
        expect(customer, containsPair('notes', null));
        return jsonResponse({'created': 0, 'updated': 1, 'skipped': 0});
      });
      addTearDown(harness.dispose);
      final gateway =
          FieldDataSources.fromApi(await harness.build()).customerRepository!
              as CustomerImportGateway;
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
              'membershipExpiresOn': '2027-01-31',
              'benefitsReturnedAmount': '12.30',
              'activityParticipationCount': 3,
              'noWinCount': 1,
            });
          case 'POST /api/customers':
            expect(
              jsonDecode(request.body),
              containsPair('customerType', 'ORDINARY'),
            );
            expect(
              jsonDecode(request.body),
              containsPair('membershipExpiresOn', '2027-01-31'),
            );
            return jsonResponse(_base);
          case 'PATCH /api/customers/9':
            final body = jsonDecode(request.body) as Map;
            expect(body, containsPair('address', null));
            expect(body.containsKey('contactName'), isFalse);
            expect(body.containsKey('contactPhone'), isFalse);
            expect(body, containsPair('membershipExpiresOn', '2027-01-31'));
            expect(body, containsPair('benefitsReturnedAmount', '12.30'));
            expect(body, containsPair('activityParticipationCount', 3));
            expect(body, containsPair('noWinCount', 1));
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
      expect(detail.membershipExpiresOn!.value, DateTime.utc(2027, 1, 31));
      expect(detail.benefitsReturnedAmount!.value, '12.30');
      expect(detail.activityParticipationCount!.value, 3);
      expect(detail.noWinCount!.value, 1);
      expect(detail.isMemberOn(DateTime.utc(2027, 1, 30)), isTrue);
      expect(detail.isMemberOn(DateTime.utc(2027, 2, 1)), isFalse);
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

  test('liaison 路径与 customerId 映射', () async {
    final harness = FieldApiTestHarness((request) async {
      expect(request.method, 'GET');
      expect(request.url.path, '/api/customers/9/liaisons');
      expect(request.url.queryParameters, containsPair('size', '2'));
      switch (request.url.queryParameters['page']) {
        case '0':
          return jsonResponse({
            'items': [
              {
                'id': 11,
                'customerId': 9,
                'authorUserId': 17,
                'authorName': '王敏',
                'liaisonAt': '2026-01-02T03:04:05.678Z',
                'content': '第一行\n第二行',
                'status': 'APPROVED',
                'reviewerUserId': 17,
                'reviewedAt': '2026-01-02T03:05:05.678Z',
              },
              {
                'id': 12,
                'customerId': 9,
                'authorUserId': 18,
                'authorName': '李倩',
                'liaisonAt': '2026-01-01T08:00:00.123Z',
                'content': '另一条',
                'status': 'APPROVED',
                'reviewerUserId': 18,
                'reviewedAt': '2026-01-01T08:01:00.123Z',
              },
            ],
            'page': 0,
            'size': 2,
            'total': 3,
          });
        case '1':
          return jsonResponse({
            'items': <Object>[],
            'page': 1,
            'size': 2,
            'total': 3,
          });
        default:
          fail('Unexpected liaison page: ${request.url}');
      }
    });
    addTearDown(harness.dispose);
    final repository = FieldDataSources.fromApi(await harness.build())
        .customerRepository!;

    final first = await repository.listCustomerLiaisons(9, page: 0, size: 2);
    expect(first.items, hasLength(2));
    expect(first.items.first.id, 11);
    expect(first.items.first.customerId, 9);
    expect(first.items.first.authorUserId, 17);
    expect(first.items.first.authorName, '王敏');
    expect(first.items.first.liaisonAt.toUtc().millisecond, 678);
    expect(first.items.first.content, '第一行\n第二行');
    expect(first.items.last.authorUserId, 18);
    expect(first.items.last.authorName, '李倩');
    expect(first.total, 3);
    expect(first.hasMore, isTrue);

    final last = await repository.listCustomerLiaisons(9, page: 1, size: 2);
    expect(last.items, isEmpty);
    expect(last.page, 1);
    expect(last.size, 2);
    expect(last.total, 3);
    expect(last.hasMore, isFalse);
    expect(harness.requests, hasLength(2));
    expect(
      harness.requests.every(
        (r) => r.headers['Authorization'] == 'Bearer test-token',
      ),
      isTrue,
    );
  });

  test('客户对接单条读取与审核走新增契约', () async {
    final harness = FieldApiTestHarness((request) async {
      if (request.method == 'GET') {
        expect(request.url.path, '/api/customers/9/liaisons/11');
        return jsonResponse({
          'id': 11,
          'customerId': 9,
          'authorUserId': 17,
          'authorName': '王敏',
          'liaisonAt': '2026-01-02T03:04:05.678Z',
          'content': '第一行',
          'status': 'PENDING',
        });
      }
      expect(request.method, 'POST');
      expect(request.url.path, '/api/customers/9/liaisons/11/review');
      expect(request.body, contains('"decision":"ACCEPT"'));
      expect(request.body, contains('"reviewComment":"通过"'));
      return jsonResponse({
        'id': 11,
        'customerId': 9,
        'authorUserId': 17,
        'authorName': '王敏',
        'liaisonAt': '2026-01-02T03:04:05.678Z',
        'content': '第一行',
        'status': 'APPROVED',
        'reviewerUserId': 13,
        'reviewedAt': '2026-01-03T00:00:00.000Z',
        'reviewComment': '通过',
      });
    });
    addTearDown(harness.dispose);
    final repository = FieldDataSources.fromApi(await harness.build())
        .customerRepository!;

    final pending = await repository.loadCustomerLiaison(9, 11);
    expect(pending.status, CustomerLiaisonStatus.pending);
    expect(pending.reviewerUserId, isNull);

    final approved = await repository.reviewCustomerLiaison(
      9,
      11,
      decision: 'ACCEPT',
      reviewComment: '通过',
    );
    expect(approved.status, CustomerLiaisonStatus.approved);
    expect(approved.reviewerUserId, 13);
    expect(approved.reviewComment, '通过');
  });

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

  test('generated transport covers six-bool access and tasks', () async {
    final harness = FieldApiTestHarness((request) async {
      switch ('${request.method} ${request.url.path}') {
        case 'GET /api/customers/9/users':
          expect(
            request.url.queryParameters.containsKey('includeInactive'),
            isFalse,
          );
          return jsonResponse(_page([_grant()]));
        case 'PUT /api/customers/9/users/42':
          expect(jsonDecode(request.body), {
            'canViewContact': false,
            'canViewAddress': false,
            'canViewNotes': false,
            'canViewMembership': true,
            'canViewActivityParticipationCount': true,
            'canViewNoWinCount': false,
          }, reason: '缺键保持：编辑未动收回时间时不得出现 revokeAt 键');
          return jsonResponse(_grant());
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
    final users = await repository.listCustomerUsers(9, page: 0, size: 20);
    expect(users.items.single.name, '授权员工');
    expect(users.items.single.access.canViewMembership, isTrue);
    expect(users.items.single.access.canViewActivityParticipationCount, isTrue);
    expect(users.items.single.access.canViewNoWinCount, isFalse);
    expect(users.items.single.createdAt.toUtc().millisecond, 123);
    expect(users.items.single.revokeAt, isNull);
    await repository.setCustomerUser(
      9,
      42,
      users.items.single.access,
      keepRevokeAt: true,
    );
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
    expect(harness.requests, hasLength(7));
  });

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

  test('absent customer groups remain absent; member fields stay separate', () {
    final view = CustomerProjectionCodec.customer({
      ..._base,
      'address': null,
      'membershipExpiresOn': '2026-04-01',
      'benefitsReturnedAmount': null,
      'activityParticipationCount': 0,
      'noWinCount': 2,
    });
    expect(view.type, CustomerType.ordinary);
    expect(view.contact, isNull);
    expect(view.address, isNotNull);
    expect(view.address!.value, isNull);
    expect(view.notes, isNull);
    expect(view.membershipExpiresOn!.value, DateTime.utc(2026, 4, 1));
    expect(view.benefitsReturnedAmount, isNotNull);
    expect(view.benefitsReturnedAmount!.value, isNull);
    expect(view.activityParticipationCount!.value, 0);
    expect(view.noWinCount!.value, 2);
  });

  test('membership response does not manufacture stats', () {
    final view = CustomerProjectionCodec.customer({
      ..._base,
      'membershipExpiresOn': '2026-04-01',
      'benefitsReturnedAmount': '8.00',
    });
    expect(view.membershipExpiresOn!.value, DateTime.utc(2026, 4, 1));
    expect(view.benefitsReturnedAmount!.value, '8.00');
    expect(view.activityParticipationCount, isNull);
    expect(view.noWinCount, isNull);
    expect(view.contact, isNull);
    expect(view.address, isNull);
    expect(view.notes, isNull);
  });

  test('unknown customer type fails rather than displaying the wrong type', () {
    expect(
      () =>
          CustomerProjectionCodec.customer({..._base, 'customerType': 'OTHER'}),
      throwsFormatException,
    );
  });

  test('新增走创建 POST 且请求体带收回时间三态', () async {
    final harness = FieldApiTestHarness((request) async {
      expect(request.method, 'POST');
      expect(request.url.path, '/api/customers/9/users');
      return jsonResponse(_grant());
    });
    addTearDown(harness.dispose);
    final repository = FieldDataSources.fromApi(await harness.build())
        .customerRepository!;
    const access = CustomerUserAccess(
      canViewContact: true,
      canViewAddress: false,
      canViewNotes: true,
      canViewMembership: false,
      canViewActivityParticipationCount: true,
      canViewNoWinCount: false,
    );
    await repository.createCustomerUser(9, 42, access);
    expect(jsonDecode(harness.requests[0].body), {
      'userId': 42,
      'canViewContact': true,
      'canViewAddress': false,
      'canViewNotes': true,
      'canViewMembership': false,
      'canViewActivityParticipationCount': true,
      'canViewNoWinCount': false,
      'revokeAt': null,
    }, reason: '新增未设置收回时间 = 显式 null（长期有效）');
    await repository.createCustomerUser(
      9,
      42,
      access,
      revokeAt: DateTime.utc(2026, 12, 31, 8, 30),
    );
    expect(
      jsonDecode(harness.requests[1].body),
      containsPair('revokeAt', '2026-12-31T08:30:00.000Z'),
      reason: '非空收回时间按 UTC 提交',
    );
  });

  test('编辑走 PUT：缺键保持、显式 null 清空、非空 UTC 设置', () async {
    final bodies = <Object>[];
    final harness = FieldApiTestHarness((request) async {
      expect(request.method, 'PUT');
      expect(request.url.path, '/api/customers/9/users/42');
      bodies.add(jsonDecode(request.body));
      return jsonResponse(_grant());
    });
    addTearDown(harness.dispose);
    final repository = FieldDataSources.fromApi(await harness.build())
        .customerRepository!;
    const access = CustomerUserAccess();
    await repository.setCustomerUser(9, 42, access, keepRevokeAt: true);
    await repository.setCustomerUser(9, 42, access, keepRevokeAt: false);
    await repository.setCustomerUser(
      9,
      42,
      access,
      keepRevokeAt: false,
      revokeAt: DateTime.utc(2027, 1, 2, 3, 4),
    );
    expect(bodies[0], {
      'canViewContact': false,
      'canViewAddress': false,
      'canViewNotes': false,
      'canViewMembership': false,
      'canViewActivityParticipationCount': false,
      'canViewNoWinCount': false,
    });
    expect(
      (bodies[0] as Map).containsKey('revokeAt'),
      isFalse,
      reason: '缺键保持：不得出现 revokeAt 键',
    );
    expect(
      bodies[1],
      containsPair('revokeAt', null),
      reason: '清空收回时间 = 显式 null',
    );
    expect(bodies[2], containsPair('revokeAt', '2027-01-02T03:04:00.000Z'));
  });
}
