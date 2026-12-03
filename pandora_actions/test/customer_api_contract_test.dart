import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pandora_actions/core/api/customer_update_patch.dart';
import 'package:pandora_actions/core/api/generated/openapi.enums.swagger.dart'
    as enums;
import 'package:pandora_actions/core/api/generated/openapi.swagger.dart' as api;

/// 客户 B 的生成客户端契约对接：列表/详情/当前会员关系/四项授权/任务客户。
///
/// 请求走真实 Chopper/HTTP 传输边界；响应 JSON 与后端 HTTP 测试断言同形状。
void main() {
  test('客户列表/详情/创建/PATCH 使用当前生成模型', () async {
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
    final benefit = fetched.membershipBenefits!.items!.single;
    expect(benefit.relationId, 11);
    expect(benefit.membershipId, 3);
    expect(benefit.name, '金卡');
    expect(benefit.updatedAt?.millisecond, 123);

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
    expect(patchedBody!.containsKey('name'), isFalse,
        reason: 'PATCH 未出现字段必须省略');
    expect(patchedBody!.containsKey('contactPhone'), isFalse);

    await client.apiCustomersIdPatch(
      authorization: 'Bearer test-token',
      id: 7,
      body: const CustomerUpdatePatch(clearAddress: true),
    );
    expect(patchedBody!.containsKey('address'), isTrue);
    expect(patchedBody!['address'], isNull, reason: '显式清空必须发送 null');
    expect(patchedBody!.containsKey('contactName'), isFalse);
  });

  test('当前会员关系分页与 PUT/DELETE 无请求体全路径', () async {
    var puts = 0;
    var deletes = 0;
    final client = _client((request) async {
      final key = '${request.method} ${request.url.path}';
      switch (key) {
        case 'GET /api/customers/7/memberships':
          expect(request.url.queryParameters['page'], '1');
          expect(request.url.queryParameters['size'], '20');
          expect(request.url.queryParameters.containsKey('projection'), isFalse);
          return _ok(_page(<Object>[_benefitJson()], page: 1));
        case 'PUT /api/customers/7/memberships/3':
          puts++;
          expect(request.body, isEmpty);
          return _ok(_benefitJson());
        case 'DELETE /api/customers/7/memberships/3':
          deletes++;
          expect(request.body, isEmpty);
          return _ok(null);
        default:
          return _notFound(key);
      }
    });

    final page = (await client.apiCustomersIdMembershipsGet(
      authorization: 'Bearer test-token',
      id: 7,
      page: 1,
      size: 20,
    )).body!.data!;
    expect(page.page, 1);
    expect(page.total, 1);
    expect(page.items!.single.name, '金卡');
    expect(page.items!.single.benefitsContent, '权益正文');
    expect(page.items!.single.updatedAt?.year, 2026);

    final created = (await client.apiCustomersIdMembershipsMembershipIdPut(
      authorization: 'Bearer test-token',
      id: 7,
      membershipId: 3,
    )).body!.data!;
    expect(created.relationId, 11);
    expect(created.membershipId, 3);
    expect(puts, 1);

    final removed = await client.apiCustomersIdMembershipsMembershipIdDelete(
      authorization: 'Bearer test-token',
      id: 7,
      membershipId: 3,
    );
    expect(removed.body?.success, isTrue);
    expect(removed.body?.data, isNull);
    expect(deletes, 1);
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
          return _ok(_page(<Object>[_summaryJson()]));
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
    expect(taskCustomers.items!.first.membershipBenefits?.total, 1);

    await client.apiTasksTaskIdCustomersCustomerIdPut(
      authorization: 'Bearer test-token',
      taskId: 9,
      customerId: 7,
    );
    await client.apiTasksTaskIdCustomersCustomerIdDelete(
      authorization: 'Bearer test-token',
      taskId: 9,
      customerId: 7,
    );
    expect(bindSeen, isTrue);
    expect(unbindSeen, isTrue);
  });

  test('四项授权、真实姓名与会员目录生成模型', () async {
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
    expect(grants.items!.first.name, '授权员工');
    expect(grants.items!.first.canViewContact, isTrue);
    expect(grants.items!.first.canViewMembership, isTrue);
    expect(grants.items!.first.active, isTrue);

    final grant = (await client.apiCustomersIdUsersUserIdPut(
      authorization: 'Bearer test-token',
      id: 7,
      userId: 5,
      body: api.CustomerUserWriteRequest(
        canViewContact: true,
        canViewAddress: false,
        canViewNotes: false,
        canViewMembership: true,
      ),
    )).body!.data!;
    expect(grant.canViewContact, isTrue);
    expect(grantBody?['canViewContact'], isTrue);
    expect(grantBody?['canViewContract'], isNull);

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

    await client.apiMembershipsIdPatch(
      authorization: 'Bearer test-token',
      id: 3,
      body: api.MembershipWriteRequest(name: '金卡二期', benefitsContent: '新权益'),
    );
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
    expect(_errorText(invalid),
        allOf(contains('VALIDATION_FAILED'), contains('name')));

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

Map<String, dynamic> _summaryJson() => <String, dynamic>{
  'id': 7,
  'name': '客户A',
  'customerType': 'ENTERPRISE',
};

Map<String, dynamic> _detailJson() => <String, dynamic>{
  ..._summaryJson(),
  'contact': <String, dynamic>{'contactName': 'Alice'},
  'address': null,
  'notes': '备注',
  'membershipBenefits': <String, dynamic>{
    'items': <Object>[_benefitJson()],
    'page': 0,
    'size': 20,
    'total': 1,
  },
};

Map<String, dynamic> _benefitJson() => <String, dynamic>{
  'relationId': 11,
  'membershipId': 3,
  'name': '金卡',
  'benefitsContent': '权益正文',
  'updatedAt': '2026-01-01T00:00:00.123Z',
};

Map<String, dynamic> _grantJson() => <String, dynamic>{
  'id': 21,
  'userId': 5,
  'name': '授权员工',
  'canViewContact': true,
  'canViewAddress': false,
  'canViewNotes': false,
  'canViewMembership': true,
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

http.Response _error(
  int status,
  String code,
  String message,
  Map<String, String> fields,
) =>
    http.Response(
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
      headers: <String, String>{
        'content-type': 'application/json; charset=utf-8',
      },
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

Map<String, dynamic> _page(List<Object> items, {int page = 0}) =>
    <String, dynamic>{
      'items': items,
      'page': page,
      'size': 20,
      'total': items.length,
      'last': true,
    };

http.Response _ok(Object? data) => http.Response(
      jsonEncode(<String, dynamic>{'success': true, 'data': data, 'error': null}),
      200,
      headers: <String, String>{
        'content-type': 'application/json; charset=utf-8',
      },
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
      headers: <String, String>{
        'content-type': 'application/json; charset=utf-8',
      },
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
