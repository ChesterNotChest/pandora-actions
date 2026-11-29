import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pandora_actions/core/api/customer_update_patch.dart';
import 'package:pandora_actions/core/api/generated/openapi.enums.swagger.dart'
    as enums;
import 'package:pandora_actions/core/api/generated/openapi.swagger.dart' as api;

/// 客户后端 A 的生成客户端契约对接。
///
/// 这里消费真实导出的生成模型：请求走 Chopper/HTTP 传输边界，响应 JSON 是
/// 后端 HTTP 测试断言的同一形状。它不替代 B 的页面联调，只证明 A 交付的
/// 生成客户端能读取列表、详情、三种会员投影、授权、候选与任务客户绑定。
void main() {
  test('客户列表/详情/创建/PATCH 使用具体模型且 PATCH 只携带出现字段', () async {
    final detail = _detailJson();
    Map<String, dynamic>? createdBody;
    Map<String, dynamic>? patchedBody;
    final client = _client((request) async {
      final key = '${request.method} ${request.url.path}';
      switch (key) {
        case 'GET /api/customers':
          expect(request.url.queryParameters['keyword'], '客户');
          return _ok(_page(<Object>[detail]));
        case 'GET /api/customers/7':
          return _ok(detail);
        case 'POST /api/customers':
          createdBody = _json(request);
          return _ok(detail);
        case 'PATCH /api/customers/7':
          patchedBody = _json(request);
          return _ok(detail);
        default:
          return _notFound(key);
      }
    });

    final page = (await client.apiCustomersGet(
      authorization: 'Bearer test-token',
      keyword: '客户',
    )).body!.data!;
    expect(page.items, hasLength(1));
    expect(page.items!.first.id, 7);
    expect(page.items!.first.customerType?.value, 'ENTERPRISE');

    final fetched = (await client.apiCustomersIdGet(
      authorization: 'Bearer test-token',
      id: 7,
    )).body!.data!;
    expect(fetched.id, 7);
    expect(fetched.contact?.contactName, 'Alice');
    expect(fetched.address, isNull);
    expect(fetched.membershipBenefits?.items?.first.name, '金卡');
    expect(fetched.membershipContracts?.items?.first.contractNo, 'C-1');

    await client.apiCustomersPost(
      authorization: 'Bearer test-token',
      body: api.CustomerCreateRequest(
        name: '客户A',
        customerType: enums.CustomerCreateRequestCustomerType.enterprise,
        contactName: 'Alice',
      ),
    );
    expect(createdBody?['name'], '客户A');
    expect(createdBody?['customerType'], 'ENTERPRISE');

    await client.apiCustomersIdPatch(
      authorization: 'Bearer test-token',
      id: 7,
      body: const CustomerUpdatePatch(contactName: 'Bob'),
    );
    expect(patchedBody?['contactName'], 'Bob');
    expect(
      patchedBody!.containsKey('name'),
      isFalse,
      reason: 'PATCH 未出现字段必须省略',
    );

    await client.apiCustomersIdPatch(
      authorization: 'Bearer test-token',
      id: 7,
      body: const CustomerUpdatePatch(clearAddress: true),
    );
    expect(patchedBody!.containsKey('address'), isTrue);
    expect(patchedBody!['address'], isNull, reason: '显式清空必须发送 null，而不是省略');
    expect(patchedBody!.containsKey('contactName'), isFalse);
  });

  test('三种会员投影的生成模型保留分页与具体 items 字段', () async {
    final client = _client((request) async {
      expect(request.url.path, '/api/customers/7/memberships');
      switch (request.url.queryParameters['projection']) {
        case 'management':
          return _ok(
            _page(<Object>[
              <String, dynamic>{
                'relationId': 11,
                'membershipId': 3,
                'membershipName': '金卡',
                'benefitsContent': '权益正文',
                'contractNo': 'C-1',
                'signedOn': '2025-01-01',
                'startsOn': '2025-01-01',
                'endsOn': '2025-12-31',
              },
            ]),
          );
        case 'benefits':
          return _ok(
            _page(<Object>[
              <String, dynamic>{
                'relationId': 11,
                'name': '金卡',
                'benefitsContent': '权益正文',
                'startsOn': '2025-01-01',
                'endsOn': '2025-12-31',
              },
            ]),
          );
        case 'contracts':
          return _ok(
            _page(<Object>[
              <String, dynamic>{
                'relationId': 11,
                'contractNo': 'C-1',
                'signedOn': '2025-01-01',
              },
            ]),
          );
        default:
          return _notFound('projection');
      }
    });

    final management = (await client.apiCustomersIdMembershipsGet(
      authorization: 'Bearer test-token',
      id: 7,
      projection: 'management',
    )).body!.data!;
    expect(management.total, 1);
    expect(management.page, 0);
    expect(management.items, hasLength(1));
    expect(management.items!.first.membershipName, '金卡');
    expect(management.items!.first.membershipId, 3);
    expect(management.items!.first.contractNo, 'C-1');
    expect(management.items!.first.startsOn?.year, 2025);

    final benefits = (await client.apiCustomersIdMembershipsGet(
      authorization: 'Bearer test-token',
      id: 7,
      projection: 'benefits',
    )).body!.data!;
    expect(benefits.items!.first.name, '金卡');
    expect(benefits.items!.first.benefitsContent, '权益正文');
    expect(benefits.items!.first.membershipName, isNull);
    expect(benefits.items!.first.endsOn?.month, 12);

    final contracts = (await client.apiCustomersIdMembershipsGet(
      authorization: 'Bearer test-token',
      id: 7,
      projection: 'contracts',
    )).body!.data!;
    expect(contracts.items!.first.contractNo, 'C-1');
    expect(contracts.items!.first.signedOn?.year, 2025);
    expect(contracts.items!.first.benefitsContent, isNull);
  });

  test('客户会员 POST/PATCH 使用生成写入模型并精确编码 DATE', () async {
    Map<String, dynamic>? postBody;
    Map<String, dynamic>? patchBody;
    final client = _client((request) async {
      final key = '${request.method} ${request.url.path}';
      switch (key) {
        case 'POST /api/customers/7/memberships':
          postBody = _json(request);
          return _ok(
            _managementJson(
              contractNo: 'C-2',
              signedOn: '2025-02-01',
              startsOn: '2025-02-01',
              endsOn: '2025-12-31',
            ),
          );
        case 'PATCH /api/customers/7/memberships/11':
          patchBody = _json(request);
          return _ok(
            _managementJson(
              contractNo: 'C-3',
              signedOn: '2025-03-01',
              startsOn: '2025-03-01',
              endsOn: '2026-03-01',
            ),
          );
        default:
          return _notFound(key);
      }
    });

    final created = (await client.apiCustomersIdMembershipsPost(
      authorization: 'Bearer test-token',
      id: 7,
      body: api.CustomerMembershipWriteRequest(
        membershipId: 3,
        contractNo: 'C-2',
        signedOn: DateTime(2025, 2, 1),
        startsOn: DateTime(2025, 2, 1),
        endsOn: DateTime(2025, 12, 31),
      ),
    )).body!.data!;
    expect(postBody?['membershipId'], 3);
    expect(postBody?['contractNo'], 'C-2');
    _expectDate(postBody!, 'signedOn', '2025-02-01');
    _expectDate(postBody!, 'startsOn', '2025-02-01');
    _expectDate(postBody!, 'endsOn', '2025-12-31');
    expect(created.relationId, 11);
    expect(created.membershipId, 3);
    expect(created.contractNo, 'C-2');
    expect(created.signedOn?.year, 2025);
    expect(created.signedOn?.month, 2);
    expect(created.endsOn?.month, 12);

    final updated = (await client.apiCustomersIdMembershipsRelationIdPatch(
      authorization: 'Bearer test-token',
      id: 7,
      relationId: 11,
      body: api.CustomerMembershipWriteRequest(
        membershipId: 3,
        contractNo: 'C-3',
        signedOn: DateTime(2025, 3, 1),
        startsOn: DateTime(2025, 3, 1),
        endsOn: DateTime(2026, 3, 1),
      ),
    )).body!.data!;
    expect(patchBody?['membershipId'], 3);
    expect(patchBody?['contractNo'], 'C-3');
    _expectDate(patchBody!, 'signedOn', '2025-03-01');
    _expectDate(patchBody!, 'startsOn', '2025-03-01');
    _expectDate(patchBody!, 'endsOn', '2026-03-01');
    expect(updated.relationId, 11);
    expect(updated.contractNo, 'C-3');
    expect(updated.signedOn?.month, 3);
    expect(updated.endsOn?.year, 2026);
  });

  test('候选、任务客户集合与 bind/unbind 无请求体全路径', () async {
    final detail = _detailJson();
    var bindSeen = false;
    var unbindSeen = false;
    final client = _client((request) async {
      final key = '${request.method} ${request.url.path}';
      switch (key) {
        case 'GET /api/customers/task-candidates':
          expect(request.url.queryParameters['taskId'], '9');
          expect(request.url.queryParameters['keyword'], '客户');
          expect(request.url.queryParameters['page'], '0');
          expect(request.url.queryParameters['size'], '20');
          return _ok(
            _page(<Object>[
              <String, dynamic>{
                'id': 7,
                'name': '客户A',
                'customerType': 'ENTERPRISE',
              },
            ]),
          );
        case 'GET /api/tasks/9/customers':
          return _ok(_page(<Object>[detail]));
        case 'PUT /api/tasks/9/customers/7':
          bindSeen = true;
          expect(request.body, isEmpty);
          return _ok(null);
        case 'DELETE /api/tasks/9/customers/7':
          unbindSeen = true;
          expect(request.body, isEmpty);
          return _ok(null);
        default:
          return _notFound(key);
      }
    });

    final candidates = (await client.apiCustomersTaskCandidatesGet(
      authorization: 'Bearer test-token',
      taskId: 9,
      keyword: '客户',
      page: 0,
      size: 20,
    )).body!.data!;
    expect(candidates.total, 1);
    expect(candidates.items!.first.name, '客户A');

    final taskCustomers = (await client.apiTasksTaskIdCustomersGet(
      authorization: 'Bearer test-token',
      taskId: 9,
    )).body!.data!;
    expect(taskCustomers.items, hasLength(1));
    expect(taskCustomers.items!.first.membershipContracts?.total, 1);

    final bind = await client.apiTasksTaskIdCustomersCustomerIdPut(
      authorization: 'Bearer test-token',
      taskId: 9,
      customerId: 7,
    );
    expect(bind.body?.success, isTrue);
    expect(bind.body?.data, isNull);
    expect(bindSeen, isTrue);

    final unbind = await client.apiTasksTaskIdCustomersCustomerIdDelete(
      authorization: 'Bearer test-token',
      taskId: 9,
      customerId: 7,
    );
    expect(unbind.body?.success, isTrue);
    expect(unbind.body?.data, isNull);
    expect(unbindSeen, isTrue);
  });

  test('授权与会员目录的生成模型和请求体字段', () async {
    Map<String, dynamic>? grantBody;
    Map<String, dynamic>? membershipBody;
    final client = _client((request) async {
      final key = '${request.method} ${request.url.path}';
      switch (key) {
        case 'GET /api/customers/7/users':
          return _ok(_page(<Object>[_grantJson()]));
        case 'PUT /api/customers/7/users/5':
          grantBody = _json(request);
          return _ok(_grantJson());
        case 'DELETE /api/customers/7/users/5':
          return _ok(null);
        case 'GET /api/memberships':
          return _ok(_page(<Object>[_membershipJson()]));
        case 'POST /api/memberships':
        case 'PATCH /api/memberships/3':
          membershipBody = _json(request);
          return _ok(_membershipJson());
        default:
          return _notFound(key);
      }
    });

    final grants = (await client.apiCustomersIdUsersGet(
      authorization: 'Bearer test-token',
      id: 7,
    )).body!.data!;
    expect(grants.items!.first.userId, 5);
    expect(grants.items!.first.canViewContact, isTrue);
    expect(grants.items!.first.active, isTrue);

    final grant = (await client.apiCustomersIdUsersUserIdPut(
      authorization: 'Bearer test-token',
      id: 7,
      userId: 5,
      body: api.CustomerUserWriteRequest(
        canViewContact: true,
        canViewAddress: false,
      ),
    )).body!.data!;
    expect(grant.canViewContact, isTrue);
    expect(grantBody?['canViewContact'], isTrue);

    await client.apiCustomersIdUsersUserIdDelete(
      authorization: 'Bearer test-token',
      id: 7,
      userId: 5,
    );

    final directory = (await client.apiMembershipsGet(
      authorization: 'Bearer test-token',
    )).body!.data!;
    expect(directory.items!.first.name, '金卡');
    expect(directory.items!.first.benefitsContent, '权益正文');

    await client.apiMembershipsPost(
      authorization: 'Bearer test-token',
      body: api.MembershipWriteRequest(name: '金卡', benefitsContent: '权益正文'),
    );
    expect(membershipBody?['name'], '金卡');
    expect(membershipBody?['benefitsContent'], '权益正文');

    final updated = (await client.apiMembershipsIdPatch(
      authorization: 'Bearer test-token',
      id: 3,
      body: api.MembershipWriteRequest(name: '金卡二期', benefitsContent: '新权益'),
    )).body!.data!;
    expect(updated.name, '金卡');
    expect(membershipBody?['name'], '金卡二期');
  });

  test('生成客户端保留 400 字段错误与 403 错误体，并传 page/size', () async {
    final client = _client((request) async {
      final key = '${request.method} ${request.url.path}';
      if (key == 'GET /api/customers') {
        expect(request.url.queryParameters['page'], '2');
        expect(request.url.queryParameters['size'], '10');
        return _error(400, 'VALIDATION_FAILED', '请求参数校验失败', <String, String>{
          'name': '不能为空',
        });
      }
      if (key == 'GET /api/customers/7') {
        return _error(403, 'FORBIDDEN', '没有执行该操作的权限', <String, String>{});
      }
      return _notFound(key);
    });

    final invalid = await client.apiCustomersGet(
      authorization: 'Bearer test-token',
      page: 2,
      size: 10,
    );
    expect(invalid.statusCode, 400);
    expect(
      _errorText(invalid),
      allOf(contains('VALIDATION_FAILED'), contains('name')),
    );

    final forbidden = await client.apiCustomersIdGet(
      authorization: 'Bearer test-token',
      id: 7,
    );
    expect(forbidden.statusCode, 403);
    expect(_errorText(forbidden), contains('FORBIDDEN'));
  });
}

api.Openapi _client(Future<http.Response> Function(http.Request) handler) =>
    api.Openapi.create(
      baseUrl: Uri.parse('http://127.0.0.1:8080'),
      httpClient: MockClient(handler),
    );

Map<String, dynamic> _detailJson() => <String, dynamic>{
  'id': 7,
  'name': '客户A',
  'customerType': 'ENTERPRISE',
  'contact': <String, dynamic>{'contactName': 'Alice'},
  'address': null,
  'notes': '备注',
  'membershipBenefits': <String, dynamic>{
    'items': <Object>[
      <String, dynamic>{
        'relationId': 11,
        'name': '金卡',
        'benefitsContent': '权益正文',
        'startsOn': '2025-01-01',
        'endsOn': '2025-12-31',
      },
    ],
    'page': 0,
    'size': 20,
    'total': 1,
  },
  'membershipContracts': <String, dynamic>{
    'items': <Object>[
      <String, dynamic>{
        'relationId': 11,
        'contractNo': 'C-1',
        'signedOn': '2025-01-01',
      },
    ],
    'page': 0,
    'size': 20,
    'total': 1,
  },
};

Map<String, dynamic> _grantJson() => <String, dynamic>{
  'id': 21,
  'userId': 5,
  'canViewContact': true,
  'canViewAddress': false,
  'canViewNotes': false,
  'canViewMembership': false,
  'canViewContract': true,
  'grantedBy': 1,
  'active': true,
  'createdAt': '2026-01-01T00:00:00Z',
  'updatedAt': '2026-01-01T00:00:00Z',
};

Map<String, dynamic> _membershipJson() => <String, dynamic>{
  'id': 3,
  'name': '金卡',
  'benefitsContent': '权益正文',
  'createdAt': '2026-01-01T00:00:00Z',
  'updatedAt': '2026-01-01T00:00:00Z',
};

Map<String, dynamic> _managementJson({
  required String contractNo,
  required String signedOn,
  required String startsOn,
  required String endsOn,
}) => <String, dynamic>{
  'relationId': 11,
  'membershipId': 3,
  'membershipName': '金卡',
  'benefitsContent': '权益正文',
  'contractNo': contractNo,
  'signedOn': signedOn,
  'startsOn': startsOn,
  'endsOn': endsOn,
};

void _expectDate(Map<String, dynamic> body, String key, String expected) {
  final value = body[key];
  expect(value, isA<String>());
  expect(value, matches(RegExp(r'^\d{4}-\d{2}-\d{2}$')));
  expect(value, expected);
  expect(value, isNot(contains('T')));
}

http.Response _error(
  int status,
  String code,
  String message,
  Map<String, String> fields,
) => http.Response(
  jsonEncode(<String, dynamic>{
    'success': false,
    'data': null,
    'error': <String, dynamic>{
      'code': code,
      'message': message,
      'fields': fields,
    },
  }),
  status,
  headers: <String, String>{'content-type': 'application/json; charset=utf-8'},
);

String _errorText(dynamic response) {
  final error = response.error;
  final text = error is Map
      ? jsonEncode(error)
      : error is String
      ? error
      : '${error ?? ''}';
  return '$text ${response.bodyString ?? ''}';
}

Map<String, dynamic> _page(List<Object> items) => <String, dynamic>{
  'items': items,
  'page': 0,
  'size': 20,
  'total': items.length,
  'last': true,
};

http.Response _ok(Object? data) => http.Response(
  jsonEncode(<String, dynamic>{'success': true, 'data': data, 'error': null}),
  200,
  headers: <String, String>{'content-type': 'application/json; charset=utf-8'},
);

http.Response _notFound(String key) => http.Response(
  jsonEncode(<String, dynamic>{
    'success': false,
    'data': null,
    'error': <String, dynamic>{
      'code': 'NOT_FOUND',
      'message': '没有为测试注册该请求',
      'fields': <String, dynamic>{},
    },
  }),
  404,
  headers: <String, String>{'content-type': 'application/json; charset=utf-8'},
);

Map<String, dynamic> _json(http.Request request) {
  final decoded = jsonDecode(request.body);
  if (decoded is Map<String, dynamic>) return decoded;
  if (decoded is Map) {
    return decoded.map<String, dynamic>(
      (key, value) => MapEntry(key.toString(), value),
    );
  }
  throw StateError('请求体不是 JSON 对象：$decoded');
}
