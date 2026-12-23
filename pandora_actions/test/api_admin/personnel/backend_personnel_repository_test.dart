import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:pandora_actions/admin/features/api/admin_api_context.dart';
import 'package:pandora_actions/admin/features/personnel/api/backend_personnel_repository.dart';
import 'package:pandora_actions/admin/features/personnel/employee_contract_models.dart';
import 'package:pandora_actions/admin/features/personnel/personnel_models.dart';
import 'package:pandora_actions/admin/features/personnel/personnel_form_controller.dart';

import '../../admin/personnel/support/fake_employee_contract_repository.dart';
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

  EmployeeContractDraft validContract({
    String contractNo = 'HT-1',
    String salary = '8000',
    String? receipt = 'receipt-1',
    EmployeeContractTermType termType = EmployeeContractTermType.fixed,
  }) => EmployeeContractDraft(
    contractNo: contractNo,
    termType: termType,
    signedOn: DateTime(2026, 1, 1),
    startsOn: DateTime(2026, 1, 1),
    endsOn: termType == EmployeeContractTermType.fixed
        ? DateTime(2026, 12, 31)
        : null,
    salary: salary,
    uploadReceipt: receipt,
  );

  PersonnelDraft createDraft({
    String username = 'new-user',
    String name = '张三',
    String idCard = '110101199001011237',
    String email = '',
    String phone = '',
    MbtiType? mbti,
    EmployeeContractDraft? contract,
  }) => PersonnelDraft(
    username: username,
    name: name,
    idCard: idCard,
    email: email,
    phone: phone,
    mbti: mbti,
    firstContract: contract ?? validContract(),
  );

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
    'idCard': '110101199001011237',
    'email': '$username@example.com',
    'birthday': '1990-01-01',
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
    expect(
      slice.items.single.idCard,
      isEmpty,
      reason: '列表摘要不含身份证号 —— 它只在详情中出现',
    );
    expect(slice.hasMore, isFalse);
    expect(slice.total, 1);
    expect(backend.requests.single.url.queryParameters, <String, String>{
      'page': '0',
      'size': '20',
      'status': 'ENABLED',
    }, reason: '空关键词不施加内容限制，客户端不发送空 keyword 参数');
  });

  test('组合筛选和排序在同一次请求中提交，状态不与旧参数并存', () async {
    backend.handler = (http.Request request) async => ok(<String, dynamic>{
      'items': <Map<String, dynamic>>[],
      'page': 0,
      'size': 20,
      'total': 0,
      'last': true,
    });
    await repository.listPersonnel(
      query: const PersonnelQuery(
        keyword: ' 张 ',
        nameContains: ' 张 ',
        usernameContains: '_%',
        phoneContains: '138',
        positions: {PositionName.staff, PositionName.teamLead},
        statuses: {PersonnelStatus.active, PersonnelStatus.disabled},
        sortBy: PersonnelSortColumn.realName,
        sortDirection: PersonnelSortDirection.desc,
      ),
      offset: 0,
      limit: 20,
    );
    final params = backend.requests.single.url.queryParametersAll;
    expect(params['keyword'], ['张']);
    expect(params['realName'], ['张']);
    expect(params['username'], ['_%']);
    expect(params['phone'], ['138']);
    expect(params['positions'], unorderedEquals(['TEAM_LEAD', 'STAFF']));
    expect(params['statuses'], unorderedEquals(['ENABLED', 'DISABLED']));
    expect(params['status'], isNull);
    expect(params['sortBy'], ['realName']);
    expect(params['sortDirection'], ['DESC']);
  });

  test('超长筛选不会发出请求', () async {
    await expectLater(
      repository.listPersonnel(
        query: PersonnelQuery(nameContains: '字' * 33),
        offset: 0,
        limit: 20,
      ),
      throwsA(isA<PersonnelFailure>()),
    );
    expect(backend.requests, isEmpty);
  });

  test('每个排序列和方向都准确传给服务端', () async {
    backend.handler = (http.Request request) async => ok(<String, dynamic>{
      'items': <Map<String, dynamic>>[],
      'page': 0,
      'size': 20,
      'total': 0,
      'last': true,
    });
    for (final column in PersonnelSortColumn.values) {
      for (final direction in PersonnelSortDirection.values) {
        await repository.listPersonnel(
          query: PersonnelQuery(
            nameContains: '张',
            positions: const {PositionName.staff, PositionName.teamLead},
            sortBy: column,
            sortDirection: direction,
          ),
          offset: 0,
          limit: 20,
        );
        final params = backend.requests.last.url.queryParametersAll;
        expect(params['sortBy'], [column.name]);
        expect(params['sortDirection'], [direction.name.toUpperCase()]);
        expect(params['realName'], ['张']);
        expect(params['positions'], unorderedEquals(['STAFF', 'TEAM_LEAD']));
      }
    }
  });

  test('新建时邮箱留空并省略生日、角色和归属', () async {
    backend.handler = (http.Request request) async => ok(<String, dynamic>{
      'userId': 9,
      'username': 'new-user',
      'initialPassword': 'One-Time!42',
    });
    await repository.createPersonnel(
      createDraft(
        username: 'new-user',
        name: '张三',
        idCard: '110101199001011237',
        email: '',
        phone: '',
      ),
    );
    final body = requestJson(backend.requests.single);
    expect(body['email'], '');
    for (final field in ['birthday', 'position', 'departmentId', 'teamId']) {
      expect(body.containsKey(field), isFalse);
    }
  });

  test('“全部”只发一次 status=ALL，不分组读取或拼接', () async {
    backend.handler = (http.Request request) async => ok(<String, dynamic>{
      'items': <Map<String, dynamic>>[
        user(id: 1, username: 'a', name: '甲', status: 'ENABLED'),
        user(id: 2, username: 'b', name: '乙', status: 'DISABLED'),
      ],
      'page': 1,
      'size': 20,
      'total': 25,
      'last': false,
    });

    final slice = await repository.listPersonnel(
      query: const PersonnelQuery(),
      offset: 20,
      limit: 20,
    );

    expect(backend.requests.length, 1, reason: 'ALL 必须是单次服务端统一查询');
    expect(backend.requests.single.url.queryParameters, <String, String>{
      'page': '1',
      'size': '20',
      'status': 'ALL',
    }, reason: 'ALL 与空关键词同一次请求，空关键词不发送内容条件');
    expect(slice.items.map((Personnel p) => p.id).toList(), <String>['1', '2']);
    expect(slice.total, 25, reason: 'total 直接采用同一服务端查询的结果');
    expect(slice.hasMore, isTrue, reason: '末页判据直接采用服务端 last');
  });

  test('关键词只 trim 后一次透传，服务端返回页不再做客户端过滤', () async {
    backend.handler = (http.Request request) async => ok(<String, dynamic>{
      'items': <Map<String, dynamic>>[
        user(id: 1, username: 'alpha', name: '甲', status: 'DISABLED'),
        // 该行不包含关键词；适配器必须信任服务端结果，不自行剔除。
        user(id: 2, username: 'beta', name: '乙', status: 'DISABLED'),
      ],
      'page': 0,
      'size': 20,
      'total': 2,
      'last': true,
    });

    final slice = await repository.listPersonnel(
      query: const PersonnelQuery(
        keyword: '  ALPHA  ',
        status: PersonnelStatusFilter.disabled,
      ),
      offset: 0,
      limit: 20,
    );

    expect(backend.requests.length, 1);
    expect(backend.requests.single.url.queryParameters, <String, String>{
      'page': '0',
      'size': '20',
      'status': 'DISABLED',
      'keyword': 'ALPHA',
    });
    expect(slice.items.map((Personnel p) => p.id).toList(), <String>['1', '2']);
    expect(slice.total, 2);
  });

  test('特殊字符关键词只 trim 后按字面提交', () async {
    backend.handler = (http.Request request) async => ok(<String, dynamic>{
      'items': <Map<String, dynamic>>[],
      'page': 0,
      'size': 20,
      'total': 0,
      'last': true,
    });

    await repository.listPersonnel(
      query: const PersonnelQuery(keyword: '  A%_!  '),
      offset: 0,
      limit: 20,
    );

    expect(backend.requests.single.url.queryParameters['keyword'], 'A%_!');
  });

  test('状态筛选映射为 ALL / ENABLED / DISABLED', () async {
    backend.handler = (http.Request request) async => ok(<String, dynamic>{
      'items': <Map<String, dynamic>>[],
      'page': 0,
      'size': 20,
      'total': 0,
      'last': true,
    });

    for (final PersonnelStatusFilter filter in PersonnelStatusFilter.values) {
      await repository.listPersonnel(
        query: PersonnelQuery(status: filter),
        offset: 0,
        limit: 20,
      );
    }

    expect(
      backend.requests
          .map((http.Request request) => request.url.queryParameters['status'])
          .toList(),
      <String>['ALL', 'ENABLED', 'DISABLED'],
    );
  });

  test('roleReadOnly', () async {
    backend.handler = (http.Request request) async => ok(<String, dynamic>{
      'userId': 9,
      'username': 'new-user',
      'initialPassword': 'One-Time!42',
    });

    final creation = await repository.createPersonnel(
      createDraft(
        username: 'new-user',
        name: '新同事',
        idCard: '110101199001011237',
        email: 'new-user@example.com',
        phone: '13800000000',
        mbti: MbtiType.entj,
      ),
    );

    expect(creation.personnel.id, '9');
    expect(creation.personnel.username, 'new-user');
    expect(creation.personnel.position, PositionName.staff);
    expect(creation.personnel.idCard, '110101199001011237');
    expect(creation.personnel.email, 'new-user@example.com');
    expect(creation.personnel.birthday, isNull);
    expect(creation.credential.userId, '9');
    expect(creation.credential.password, 'One-Time!42');
    expect(creation.credential.isUsable, isTrue);

    final body = requestJson(backend.requests.single);
    expect(body['username'], 'new-user');
    expect(body['realName'], '新同事');
    expect(body['idCard'], '110101199001011237');
    expect(body['email'], 'new-user@example.com');
    expect(
      body.containsKey('birthday'),
      isFalse,
      reason: '生日只从身份证推导，写入请求不提交独立 birthday',
    );
    expect(
      body.containsKey('position'),
      isFalse,
      reason: '职位由组织任命派生，资料写入口不再提交 position',
    );
    expect(body['mbti'], 'ENTJ');
    expect(body.containsKey('age'), isFalse);
    expect(body.containsKey('password'), isFalse);
  });

  test('affiliationReadOnlyAndOrgCommandEntry', () async {
    backend.handler = (http.Request request) async => ok(<String, dynamic>{
      'userId': 9,
      'username': 'new-user',
      'realName': '新名字',
      'idCard': '110101199001011237',
      'email': null,
      'birthday': '1990-01-01',
      'position': '员工',
      'phone': null,
      'mbti': null,
      'status': 'ENABLED',
    });

    final updated = await repository.updatePersonnel(
      userId: '9',
      draft: const PersonnelDraft(
        name: '新名字',
        idCard: '110101199001011237',

        phone: '',
      ),
    );

    expect(updated.name, '新名字');
    expect(updated.idCard, '110101199001011237');
    expect(updated.email, '');
    expect(
      updated.birthday,
      DateTime(1990, 1, 1),
      reason: '请求省略 birthday，证件不变，详情回读 1990-01-01',
    );
    expect(updated.phone, '');
    expect(updated.mbti, isNull);
    final body = requestJson(backend.requests.single);
    expect(body['realName'], '新名字');
    expect(body.containsKey('username'), isFalse);
    expect(body.containsKey('password'), isFalse);
    expect(body['phone'], '', reason: '清空电话必须发空串；null 会被后端当成保留');
    expect(body['mbti'], '', reason: '清空 MBTI 必须发空串；null 会被后端当成保留');
    expect(body['idCard'], '110101199001011237', reason: '身份证必填，不能通过空串清除');
    expect(body['email'], '', reason: '清空邮箱必须发空串；null 会被后端当成保留');
    expect(
      body.containsKey('birthday'),
      isFalse,
      reason: '生日只能从身份证推导，变更请求不提交独立 birthday',
    );
  });

  test('编辑空身份证账号保持原值，显式填重复仍由后端返回 409', () async {
    backend.handler = (http.Request request) async {
      final body = requestJson(request);
      if (body['idCard'] != null) {
        return apiFail('STATE_CONFLICT', '当前状态不允许此操作，请刷新后重试', status: 409);
      }
      return ok(<String, dynamic>{
        ...user(id: 28, username: 'admin', name: '管理员甲', status: 'ENABLED'),
        'idCard': null,
        'email': 'admin@example.com',
        'phone': '13800138000',
        'mbti': 'INTJ',
      });
    };

    final updated = await repository.updatePersonnel(
      userId: '28',
      draft: const PersonnelDraft(
        name: '',
        idCard: '',
        email: 'admin@example.com',
        phone: '13800138000',
        mbti: MbtiType.intj,
      ),
    );
    expect(updated.idCard, isEmpty);
    expect(updated.email, 'admin@example.com');
    expect(updated.phone, '13800138000');
    expect(updated.mbti, MbtiType.intj);
    final omittedBody = requestJson(backend.requests.single);
    expect(omittedBody['idCard'], isNull);
    expect(omittedBody['realName'], isNull);
    expect(omittedBody['email'], 'admin@example.com');
    expect(omittedBody['phone'], '13800138000');
    expect(omittedBody['mbti'], 'INTJ');

    final form = PersonnelFormController(
      repository: repository,
      access: const PersonnelAccess(
        canView: true,
        canManageOthers: true,
        canResetOthersPassword: true,
      ),
      editing: const Personnel(
        id: '28',
        name: '管理员甲',
        position: PositionName.admin,
        phone: '',
      ),
    );
    addTearDown(form.dispose);
    form.updateIdCard('11010519491231002X');
    expect(await form.submit(), isNull);
    expect(form.failure?.kind, PersonnelFailureKind.stateConflict);
    final duplicateBody = requestJson(backend.requests.last);
    expect(duplicateBody['idCard'], '11010519491231002X');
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
      createDraft(username: 'new-user', name: '新同事', phone: ''),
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
        draft: const PersonnelDraft(name: '名字', phone: ''),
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
        draft: const PersonnelDraft(name: '', phone: ''),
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
  test('contract 字段错误映射到合同错误表', () async {
    backend.handler = (_) async => apiFail(
      'VALIDATION_FAILED',
      '请求参数校验失败',
      fields: {
        'realName': '姓名不能为空',
        'contract.contractNo': '编号重复',
        'contract.uploadReceipt': '凭据失效',
        'contract.endsOn': '结束日无效',
      },
    );
    await expectLater(
      repository.createPersonnel(
        createDraft(username: 'new', name: '新人', phone: ''),
      ),
      throwsA(
        isA<PersonnelFailure>()
            .having(
              (f) => f.fieldErrors.containsKey(PersonnelField.name),
              '人员错误',
              true,
            )
            .having((f) => f.contractFieldErrors, '合同错误', {
              EmployeeContractField.contractNo: '编号重复',
              EmployeeContractField.attachment: '凭据失效',
              EmployeeContractField.endsOn: '结束日无效',
            }),
      ),
    );
  });

  test('新增人员请求嵌套首份合同与待入职凭据', () async {
    backend.handler = (_) async => ok(<String, dynamic>{
      'userId': 9,
      'username': 'new-user',
      'initialPassword': 'One-Time!42',
    });
    final draft = createDraft(
      username: 'new-user',
      name: '张三',
      contract: validContract(salary: '9000.5', receipt: 'receipt-pending'),
    );

    await repository.createPersonnel(draft);

    final body = requestJson(backend.requests.single);
    final contract = body['contract'] as Map<String, dynamic>;
    expect(contract['contractNo'], 'HT-1');
    expect(contract['termType'], 'FIXED');
    expect(contract['signedOn'], '2026-01-01');
    expect(contract['startsOn'], '2026-01-01');
    expect(contract['endsOn'], '2026-12-31');
    expect(contract['salary'], '9000.50');
    expect(contract['uploadReceipt'], 'receipt-pending');
  });

  test('缺少首份合同时不发请求并返回合同字段错误', () async {
    await expectLater(
      repository.createPersonnel(
        const PersonnelDraft(username: 'new', name: '新人', phone: ''),
      ),
      throwsA(
        isA<PersonnelFailure>()
            .having(
              (f) => f.kind,
              'kind',
              PersonnelFailureKind.validationFailed,
            )
            .having(
              (f) => f.contractFieldErrors[EmployeeContractField.attachment],
              'attachment',
              isNotNull,
            ),
      ),
    );
    expect(backend.requests, isEmpty);
  });

  test('新增人员重复身份证映射在岗离职提示与复职入口', () async {
    backend.handler = (request) async {
      if (request.method == 'POST') {
        return apiFail(
          'STATE_CONFLICT',
          '请为其办理复职（已离职）',
          status: 409,
          fields: {'idCard': '请为其办理复职（已离职）', 'existingUserId': '9'},
        );
      }
      return ok(user(id: 9, username: 'nine', name: '九', status: 'DISABLED'));
    };

    await expectLater(
      repository.createPersonnel(createDraft()),
      throwsA(
        isA<PersonnelFailure>()
            .having((f) => f.kind, 'kind', PersonnelFailureKind.stateConflict)
            .having((f) => f.existingPerson?.id, 'existing', '9')
            .having((f) => f.existingPerson?.isDisabled, 'disabled', true),
      ),
    );
    expect(backend.requests.map((r) => r.url.path), [
      '/api/users',
      '/api/users/9',
    ]);
  });

  test('singleAffiliationDetail', () async {
    backend.handler = (request) async {
      if (request.url.path == '/api/users/9') {
        return ok(user(id: 9, username: 'nine', name: '九', status: 'DISABLED'));
      }
      return ok({
        'items': [
          {
            ...user(id: 9, username: 'nine', name: '九', status: 'DISABLED'),
            'departmentId': 10,
            'teamId': 20,
          },
        ],
        'last': true,
      });
    };
    final directory = await context.users.loadAll();
    expect(directory.single.departmentId, 10);
    expect(directory.single.teamId, 20);
    expect(directory.single.hasAffiliationContract, isTrue);
    expect((await repository.loadPersonnel('9')).isDisabled, isTrue);
    expect(
      backend.requests.every(
        (r) => r.method == 'GET' && r.url.path.startsWith('/api/users'),
      ),
      isTrue,
    );
  });

  test('复职只用独立命令并读取最新人员不发密码', () async {
    backend.handler = (request) async => request.method == 'POST'
        ? ok(null)
        : ok(user(id: 9, username: 'nine', name: '九', status: 'ENABLED'));
    final restored = await repository.reinstatePersonnel('9');
    expect(restored.status, PersonnelStatus.active);
    expect(restored.position, PositionName.staff);
    expect(backend.requests.map((r) => '${r.method} ${r.url.path}'), [
      'POST /api/users/9/restore',
      'GET /api/users/9',
    ]);
    expect(requestJson(backend.requests.first), isEmpty);
  });

  test('重复身份证仅信任明确标识及详情精确核对', () async {
    for (final status in ['ENABLED', 'DISABLED']) {
      backend.requests.clear();
      backend.handler = (request) async => request.method == 'POST'
          ? apiFail(
              'STATE_CONFLICT',
              '身份证已存在',
              status: 409,
              fields: {
                'idCard': status == 'DISABLED' ? '请为其办理复职（已离职）' : '已有此人（仍然在岗）',
                'existingUserId': '9',
              },
            )
          : ok(user(id: 9, username: 'nine', name: '九', status: status));
      await expectLater(
        repository.createPersonnel(
          createDraft(
            username: 'new',
            name: '新',
            idCard: '110101199001011237',
            phone: '',
          ),
        ),
        throwsA(
          isA<PersonnelFailure>()
              .having((f) => f.existingPerson?.id, 'existing ID', '9')
              .having(
                (f) => f.existingPerson?.isDisabled,
                'status',
                status == 'DISABLED',
              ),
        ),
      );
      expect(backend.requests.map((r) => r.url.path), [
        '/api/users',
        '/api/users/9',
      ]);
    }
    for (final mode in ['missing', 'mismatch', 'forbidden']) {
      backend.requests.clear();
      backend.handler = (request) async {
        if (request.method == 'POST') {
          return apiFail(
            'STATE_CONFLICT',
            '请为其办理复职（已离职）',
            status: 409,
            fields: mode == 'missing' ? {} : {'existingUserId': '9'},
          );
        }
        if (mode == 'forbidden') {
          return apiFail('FORBIDDEN', '无权读取', status: 403);
        }
        return ok({
          ...user(id: 9, username: 'nine', name: '九', status: 'DISABLED'),
          'idCard': 'different',
        });
      };
      await expectLater(
        repository.createPersonnel(
          createDraft(
            username: 'new',
            name: '新',
            idCard: '110101199001011237',
            phone: '',
          ),
        ),
        throwsA(
          isA<PersonnelFailure>().having(
            (f) => f.existingPerson,
            'no guessed person',
            isNull,
          ),
        ),
      );
      expect(backend.requests.where((r) => r.method == 'POST'), hasLength(1));
      expect(
        backend.requests.any((r) => r.url.path.endsWith('/restore')),
        isFalse,
      );
    }
  });

  test('真实身份证冲突合同接通表单复职且只恢复原账户', () async {
    var restored = false;
    backend.handler = (request) async {
      switch ('${request.method} ${request.url.path}') {
        case 'POST /api/users':
          return apiFail(
            'STATE_CONFLICT',
            '请为其办理复职（已离职）',
            status: 409,
            fields: {'idCard': '请为其办理复职（已离职）', 'existingUserId': '9'},
          );
        case 'POST /api/users/9/restore':
          expect(requestJson(request), isEmpty);
          restored = true;
          return ok(null);
        case 'GET /api/users/9':
          return ok({
            ...user(
              id: 9,
              username: 'nine',
              name: '九',
              status: restored ? 'ENABLED' : 'DISABLED',
              position: restored ? '员工' : '团队长',
            ),
            'departmentId': restored ? null : 10,
            'teamId': restored ? null : 20,
          });
        default:
          fail('不应发送额外请求：${request.method} ${request.url.path}');
      }
    };
    final contracts = FakeEmployeeContractRepository(
      receipts: <String, EmployeeContractUploadReceipt>{
        'contract.pdf': EmployeeContractUploadReceipt(
          receipt: 'receipt-1',
          fileName: 'contract.pdf',
          size: 7,
          expiresAt: DateTime.now().add(const Duration(hours: 1)),
        ),
      },
    );
    final form = PersonnelFormController(
      repository: repository,
      access: const PersonnelAccess(
        canView: true,
        canManageOthers: true,
        canResetOthersPassword: true,
      ),
      contractRepository: contracts,
    );
    addTearDown(form.dispose);
    form.updateUsername('new');
    form.updateName('李四');
    form.updateIdCard('110101199001011237');
    form.updatePhone('13800138000');
    await form.selectContractFile(
      fileName: 'contract.pdf',
      bytes: <int>[0x25, 0x50, 0x44, 0x46, 0x2d, 0x31, 0x37],
    );
    form.updateContractStartsOn(DateTime(2026, 1, 1));
    form.updateContractEndsOn(DateTime(2026, 12, 31));
    form.updateContractSalary('8000');
    expect(await form.submit(), isNull);
    expect(form.duplicatePerson?.id, '9');
    expect(form.duplicatePerson?.isDisabled, isTrue);
    expect(restored, isFalse, reason: '识别到离职账户不等于确认复职');
    final result = await form.reinstateDuplicate();
    expect(result?.personnel.id, '9');
    expect(result?.personnel.username, 'nine');
    expect(result?.personnel.status, PersonnelStatus.active);
    expect(result?.personnel.position, PositionName.staff);
    expect(result?.credential, isNull);
    expect(backend.requests.map((r) => '${r.method} ${r.url.path}'), [
      'POST /api/users',
      'GET /api/users/9',
      'POST /api/users/9/restore',
      'GET /api/users/9',
    ]);
  });
}
