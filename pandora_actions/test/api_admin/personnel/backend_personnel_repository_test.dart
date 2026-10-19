import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:pandora_actions/admin/features/api/admin_api_context.dart';
import 'package:pandora_actions/admin/features/personnel/api/backend_personnel_repository.dart';
import 'package:pandora_actions/admin/features/personnel/personnel_models.dart';

import '../support/test_admin_api.dart';

void main() {
  late MockBackend backend;
  late AdminApiContext context;
  late BackendAdminPersonnelRepository repository;

  setUp(() {
    backend = MockBackend();
    context = AdminApiContext(api: backend.api);
    repository = BackendAdminPersonnelRepository(context);
  });

  Map<String, dynamic> user({
    required int id,
    required String username,
    required String name,
    required String status,
    String position = '员工',
  }) => <String, dynamic>{
    'userId': id,
    'username': username,
    'realName': name,
    'age': 30,
    'position': position,
    'phone': '010-1234',
    'mbti': 'INTJ',
    'status': status,
  };

  test('按在职状态读取分页，并映射用户名/职位/状态', () async {
    backend.handler = (http.Request request) async => ok(<String, dynamic>{
      'items': <Map<String, dynamic>>[
        user(id: 2, username: 'alice', name: '张三', status: 'ENABLED'),
      ],
      'page': 0,
      'size': 20,
      'total': 1,
      'last': true,
    });

    final slice = await repository.listPersonnel(
      query: const PersonnelQuery(status: PersonnelStatusFilter.active),
      offset: 0,
      limit: 20,
    );

    expect(slice.items.single.username, 'alice');
    expect(slice.items.single.name, '张三');
    expect(slice.items.single.position, PositionName.staff);
    expect(slice.items.single.status, PersonnelStatus.active);
    expect(slice.hasMore, isFalse);
    expect(slice.total, 1);
    expect(backend.requests.single.url.queryParameters, <String, String>{
      'page': '0',
      'size': '20',
      'status': 'ENABLED',
      'keyword': '',
    });
  });

  test('“全部”合并在职与离职两组，并按 offset/limit 切片', () async {
    backend.handler = (http.Request request) async {
      final status = request.url.queryParameters['status'];
      final items = status == 'ENABLED'
          ? <Map<String, dynamic>>[
              user(id: 1, username: 'a', name: '甲', status: 'ENABLED'),
              user(id: 3, username: 'c', name: '丙', status: 'ENABLED'),
            ]
          : <Map<String, dynamic>>[
              user(id: 2, username: 'b', name: '乙', status: 'DISABLED'),
            ];
      return ok(<String, dynamic>{
        'items': items,
        'page': 0,
        'size': 100,
        'total': items.length,
        'last': true,
      });
    };

    final slice = await repository.listPersonnel(
      query: const PersonnelQuery(),
      offset: 1,
      limit: 1,
    );

    // 「全部」按在职、离职两组服务端分页合并；offset=1 落在第一组第二条。
    expect(slice.items.single.id, '3');
    expect(slice.items.single.status, PersonnelStatus.active);
    expect(slice.hasMore, isTrue);
    expect(slice.total, 3);
    expect(
      backend.requests.map((r) => r.url.queryParameters['status']).toSet(),
      <String>{'ENABLED', 'DISABLED'},
    );
    // 只读取合并范围所需的页，不一次性拉全表。
    expect(
      backend.requests.any(
        (r) =>
            r.url.queryParameters['size'] == '100' &&
            r.url.queryParameters['page'] != '0',
      ),
      isFalse,
    );
  });

  test('关键字搜索由服务端过滤并分页', () async {
    backend.handler = (request) async {
      expect(request.url.queryParameters['keyword'], '张');
      expect(request.url.queryParameters['page'], '1');
      expect(request.url.queryParameters['size'], '20');
      return ok({
        'items': [],
        'page': 1,
        'size': 20,
        'total': 20,
        'last': true,
      });
    };
    final result = await repository.listPersonnel(
      query: const PersonnelQuery(
        keyword: '张',
        status: PersonnelStatusFilter.active,
      ),
      offset: 20,
      limit: 20,
    );
    expect(result.items, isEmpty);
    expect(backend.requests.length, 1);
  });

  test('录入提交登录名且只在本结果中交付一次性初始密码', () async {
    backend.handler = (http.Request request) async => ok(<String, dynamic>{
      'userId': 9,
      'username': 'new-user',
      'initialPassword': 'One-Time!42',
    });

    final creation = await repository.createPersonnel(
      const PersonnelDraft(
        username: 'new-user',
        name: '新同事',
        age: 24,
        position: PositionName.teamLead,
        phone: '13800000000',
        mbti: MbtiType.entj,
      ),
    );

    expect(creation.personnel.id, '9');
    expect(creation.personnel.username, 'new-user');
    expect(creation.personnel.position, PositionName.teamLead);
    expect(creation.credential.userId, '9');
    expect(creation.credential.password, 'One-Time!42');
    expect(creation.credential.isUsable, isTrue);

    final body = requestJson(backend.requests.single);
    expect(body['username'], 'new-user');
    expect(body['realName'], '新同事');
    expect(body['position'], '团队长');
    expect(body['mbti'], 'ENTJ');
    expect(body.containsKey('password'), isFalse);
  });

  test('变更资料不提交登录名与密码，清空电话/MBTI 用空串表达', () async {
    backend.handler = (http.Request request) async => ok(<String, dynamic>{
      'userId': 9,
      'username': 'new-user',
      'realName': '新名字',
      'age': 25,
      'position': '员工',
      'phone': null,
      'mbti': null,
      'status': 'ENABLED',
    });

    final updated = await repository.updatePersonnel(
      userId: '9',
      draft: const PersonnelDraft(
        name: '新名字',
        age: 25,
        position: PositionName.staff,
        phone: '',
      ),
    );

    expect(updated.name, '新名字');
    expect(updated.phone, '');
    expect(updated.mbti, isNull);
    final body = requestJson(backend.requests.single);
    expect(body['realName'], '新名字');
    expect(body.containsKey('username'), isFalse);
    expect(body.containsKey('password'), isFalse);
    expect(body['phone'], '');
    expect(body['mbti'], '');
  });

  test('离职保留记录并返回 DISABLED；重置密码交付一次性凭据', () async {
    var detailCalls = 0;
    backend.handler = (http.Request request) async {
      if (request.method == 'GET') {
        detailCalls++;
        return ok(user(id: 9, username: 'u9', name: '同事', status: 'ENABLED'));
      }
      if (request.url.path.endsWith('/disable')) {
        return ok(null);
      }
      if (request.url.path.endsWith('/password-reset')) {
        return ok(<String, dynamic>{
          'userId': 9,
          'username': 'u9',
          'initialPassword': 'Reset!42',
        });
      }
      return apiFail('NOT_FOUND', 'unexpected');
    };

    final disabled = await repository.disablePersonnel('9');
    expect(disabled.status, PersonnelStatus.disabled);
    expect(detailCalls, 1);
    expect(backend.requests[1].method, 'POST');
    expect(backend.requests[1].url.path, '/api/users/9/disable');

    final credential = await repository.resetPersonnelPassword('9');
    expect(credential.userId, '9');
    expect(credential.password, 'Reset!42');
    expect(backend.requests.last.url.path, '/api/users/9/password-reset');
  });

  test('人员新增/变更/离职后失效用户目录缓存', () async {
    backend.handler = (http.Request request) async {
      if (request.url.path == '/api/users' && request.method == 'GET') {
        return ok(<String, dynamic>{
          'items': <Map<String, dynamic>>[
            user(id: 1, username: 'a', name: '甲', status: 'ENABLED'),
          ],
          'page': 0,
          'size': 100,
          'total': 1,
          'last': true,
        });
      }
      return ok(<String, dynamic>{
        'userId': 9,
        'username': 'new-user',
        'initialPassword': 'Init!42',
      });
    };

    await context.users.loadAll();
    final before = backend.requests.length;
    await repository.createPersonnel(
      const PersonnelDraft(
        username: 'new-user',
        name: '新同事',
        position: PositionName.staff,
        phone: '',
      ),
    );
    await context.users.loadAll();

    final userRequests = backend.requests
        .skip(before)
        .where(
          (request) =>
              request.method == 'GET' && request.url.path == '/api/users',
        )
        .length;
    expect(userRequests, 2, reason: '新增后下一次目录读取应重新向服务端读取两组状态');
  });

  test('带 adminAdmission=DENIED 的 403 映射为管理端准入拒绝', () async {
    backend.handler = (http.Request request) async => apiFail(
      'FORBIDDEN',
      '管理端准入已失效，请重新登录',
      status: 403,
      fields: <String, dynamic>{'adminAdmission': 'DENIED'},
    );

    await expectLater(
      repository.listPersonnel(
        query: const PersonnelQuery(status: PersonnelStatusFilter.active),
        offset: 0,
        limit: 20,
      ),
      throwsA(
        isA<PersonnelFailure>().having(
          (failure) => failure.kind,
          'kind',
          PersonnelFailureKind.admissionDenied,
        ),
      ),
    );
  });

  test('409 映射并发冲突，字段错误映射到人员字段', () async {
    backend.handler = (http.Request request) async =>
        apiFail('STATE_CONFLICT', '已被他人修改', status: 409);
    await expectLater(
      repository.updatePersonnel(
        userId: '9',
        draft: const PersonnelDraft(
          name: '名字',
          position: PositionName.staff,
          phone: '',
        ),
      ),
      throwsA(
        isA<PersonnelFailure>().having(
          (failure) => failure.kind,
          'kind',
          PersonnelFailureKind.stateConflict,
        ),
      ),
    );

    backend.handler = (http.Request request) async => apiFail(
      'VALIDATION_FAILED',
      '请求参数校验失败',
      fields: <String, dynamic>{'realName': '姓名不能为空'},
    );
    await expectLater(
      repository.updatePersonnel(
        userId: '9',
        draft: const PersonnelDraft(
          name: '',
          position: PositionName.staff,
          phone: '',
        ),
      ),
      throwsA(
        isA<PersonnelFailure>().having(
          (failure) => failure.fieldErrors[PersonnelField.name],
          'field error',
          '请求参数校验失败',
        ),
      ),
    );
  });
}
