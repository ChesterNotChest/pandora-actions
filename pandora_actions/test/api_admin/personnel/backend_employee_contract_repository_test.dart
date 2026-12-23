import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:pandora_actions/admin/features/api/admin_api_context.dart';
import 'package:pandora_actions/admin/features/personnel/api/backend_employee_contract_repository.dart';
import 'package:pandora_actions/admin/features/personnel/employee_contract_controller.dart';
import 'package:pandora_actions/admin/features/personnel/employee_contract_models.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';

import '../support/test_admin_api.dart';

void main() {
  late MockBackend backend;
  late AdminApiContext context;
  late BackendEmployeeContractRepository repository;

  setUp(() {
    backend = MockBackend();
    context = AdminApiContext(api: backend.api);
    repository = BackendEmployeeContractRepository(context);
  });

  Map<String, dynamic> contractJson({
    required int id,
    String contractNo = 'HT-001',
    String termType = 'FIXED',
    String status = 'ACTIVE',
    String attachmentName = 'contract-2026-1.pdf',
    String salary = '12000.00',
    String? downloadPath,
    int? daysRemaining,
  }) => <String, dynamic>{
    'contractId': id,
    'userId': 1,
    'contractNo': contractNo,
    'termType': termType,
    'signedOn': '2026-01-01',
    'startsOn': '2026-01-02',
    'endsOn': termType == 'FIXED' ? '2026-12-31' : null,
    'salary': salary,
    'disabledAt': null,
    'status': status,
    'attachmentName': attachmentName,
    'downloadPath': downloadPath,
    'daysRemaining': daysRemaining,
  };

  test('列表请求携带员工 id 与分页参数，并映射领域模型与全局默认合同', () async {
    backend.handler = (http.Request request) async => ok(<String, dynamic>{
      'items': <Map<String, dynamic>>[contractJson(id: 7)],
      'page': 0,
      'size': 20,
      'total': 1,
      'defaultContractId': 7,
      'asOfDate': '2026-06-01',
    });

    final page = await repository.listContracts(userId: '1', page: 0, size: 20);

    expect(backend.requests.single.url.path, '/api/users/1/employee-contracts');
    expect(backend.requests.single.url.queryParameters, <String, String>{
      'page': '0',
      'size': '20',
    });
    final contract = page.items.single;
    expect(contract.contractId, 7);
    expect(contract.contractNo, 'HT-001');
    expect(contract.termType, EmployeeContractTermType.fixed);
    expect(contract.status, EmployeeContractStatus.active);
    expect(contract.endsOn, isNotNull);
    expect(contract.salary, '12000.00');
    expect(contract.attachmentName, 'contract-2026-1.pdf');
    expect(contract.downloadPath, isNull);
    expect(contract.daysRemaining, isNull);
    expect(page.defaultContractId, 7);
    expect(page.total, 1);
    expect(page.hasMore, isFalse);
  });

  test('INDEFINITE 与 A 的 PENDING 字面量按契约收敛；未知状态报损坏', () async {
    backend.handler = (http.Request request) async => ok(<String, dynamic>{
      'items': <Map<String, dynamic>>[
        contractJson(
          id: 8,
          termType: 'INDEFINITE',
          status: 'PENDING',
          downloadPath: '/api/users/1/employee-contracts/8/attachment',
          daysRemaining: 45,
        ),
      ],
      'page': 0,
      'size': 20,
      'total': 1,
    });

    final page = await repository.listContracts(userId: '1', page: 0, size: 20);

    expect(page.items.single.termType, EmployeeContractTermType.indefinite);
    expect(page.items.single.status, EmployeeContractStatus.pendingActivation);
    expect(page.items.single.endsOn, isNull);
    expect(
      page.items.single.downloadPath,
      '/api/users/1/employee-contracts/8/attachment',
    );
    expect(page.items.single.daysRemaining, 45);

    backend.handler = (http.Request request) async => ok(<String, dynamic>{
      'items': <Map<String, dynamic>>[
        contractJson(id: 9, status: 'PENDING_ACTIVATION'),
      ],
      'page': 0,
      'size': 20,
      'total': 1,
    });
    await expectLater(
      repository.listContracts(userId: '1', page: 0, size: 20),
      throwsA(
        isA<StateError>().having(
          (StateError error) => error.message,
          'message',
          contains('状态缺失或无法识别'),
        ),
      ),
    );
  });

  test('详情按路径读取；停用返回 contractId 与 disabledAt 事实', () async {
    backend.handler = (http.Request request) async {
      if (request.url.path == '/api/users/1/employee-contracts/7') {
        return ok(contractJson(id: 7));
      }
      if (request.url.path == '/api/users/1/employee-contracts/7/disable') {
        return ok(<String, dynamic>{
          'contractId': 7,
          'disabledAt': '2026-06-01T08:30:00',
        });
      }
      return apiFail('NOT_FOUND', '未知路径', status: 404);
    };

    final contract = await repository.loadContract(
      userId: '1',
      contractId: '7',
    );
    expect(contract.contractId, 7);
    expect(backend.requests.single.method, 'GET');

    final disabled = await repository.disableContract(
      userId: '1',
      contractId: '7',
    );
    expect(
      backend.requests.last.url.path,
      '/api/users/1/employee-contracts/7/disable',
    );
    expect(backend.requests.last.method, 'POST');
    expect(disabled.contractId, 7);
    expect(disabled.disabledAt, DateTime(2026, 6, 1, 8, 30));
  });

  test('合同识别仅发送上传凭据并保留本地日期与空字段', () async {
    backend.handler = (_) async => ok({
      'startsOn': '2028-02-29',
      'salary': '8000.00',
      'name': '王明',
      'endsOn': null,
    });
    final result = await repository.recognizeContract(
      userId: '7',
      uploadReceipt: 'receipt',
    );
    final request = backend.requests.single;
    expect(request.method, 'POST');
    expect(request.url.path, '/api/users/7/employee-contract-recognitions');
    expect(request.headers['Authorization'], 'Bearer test-token');
    expect(requestJson(request), {'uploadReceipt': 'receipt'});
    expect(backend.api.lastRequestTimeout, const Duration(seconds: 180));
    expect(result.startsOn, DateTime(2028, 2, 29));
    expect(result.startsOn!.isUtc, isFalse);
    expect(result.endsOn, isNull);
    expect(result.salary, '8000.00');
    expect(result.name, '王明');
    expect(result.phone, isNull);
    expect(result.idCard, isNull);
    for (final value in [
      '2027-02-29',
      '2026-1-01',
      '2026-01-01T00:00:00Z',
      123,
    ]) {
      backend.handler = (_) async => ok({'endsOn': value});
      await expectLater(
        repository.recognizeContract(userId: '7', uploadReceipt: 'r'),
        throwsA(
          isA<AppFailure>().having(
            (e) => e.kind,
            'kind',
            FailureKind.malformedResponse,
          ),
        ),
      );
    }
  });

  test('创建合同提交契约字段与上传凭据', () async {
    backend.handler = (http.Request request) async => ok(contractJson(id: 9));
    final draft = EmployeeContractDraft(
      contractNo: ' HT-009 ',
      termType: EmployeeContractTermType.fixed,
      signedOn: DateTime(2026, 5, 1),
      startsOn: DateTime(2026, 5, 2),
      endsOn: DateTime(2026, 12, 31),
      salary: '12000.5',
      uploadReceipt: 'receipt-1',
    );

    final created = await repository.createContract(userId: '1', draft: draft);

    expect(created.contractId, 9);
    expect(backend.requests.single.method, 'POST');
    expect(backend.requests.single.url.path, '/api/users/1/employee-contracts');
    final body = requestJson(backend.requests.single);
    expect(body['salary'], '12000.50');
    expect(
      body.keys,
      unorderedEquals([
        'contractNo',
        'termType',
        'signedOn',
        'startsOn',
        'endsOn',
        'uploadReceipt',
        'salary',
      ]),
    );
    expect(body['contractNo'], 'HT-009');
    expect(body['termType'], 'FIXED');
    expect(body['signedOn'], '2026-05-01');
    expect(body['startsOn'], '2026-05-02');
    expect(body['endsOn'], '2026-12-31');
    expect(body['uploadReceipt'], 'receipt-1');
  });

  test('创建合同提交 salary 两位小数', () async {
    final cases = <(String, String)>[
      ('12000', '12000.00'),
      ('12000.5', '12000.50'),
      ('9999999999999999.99', '9999999999999999.99'),
    ];
    for (final (input, expected) in cases) {
      backend.requests.clear();
      backend.handler = (http.Request request) async {
        final body = requestJson(request);
        return ok(contractJson(id: 9, salary: body['salary'] as String));
      };
      final created = await repository.createContract(
        userId: '1',
        draft: EmployeeContractDraft(
          contractNo: 'HT-SAL',
          termType: EmployeeContractTermType.fixed,
          signedOn: DateTime(2026, 5, 1),
          startsOn: DateTime(2026, 5, 2),
          endsOn: DateTime(2026, 12, 31),
          salary: input,
          uploadReceipt: 'receipt-1',
        ),
      );
      expect(requestJson(backend.requests.single)['salary'], expected);
      expect(created.salary, expected);
    }
  });

  test('识别请求发送 receipt 并解析六字段空值', () async {
    backend.handler = (http.Request request) async => ok(<String, dynamic>{
      'idCard': '110101199504160111',
      'name': null,
      'phone': '13800001001',
      'startsOn': '2027-01-01',
      'endsOn': null,
      'salary': '8500.00',
    });
    final result = await repository.recognizeContract(
      userId: '1',
      uploadReceipt: 'receipt-1',
    );
    expect(backend.requests.single.method, 'POST');
    expect(
      backend.requests.single.url.path,
      '/api/users/1/employee-contract-recognitions',
    );
    expect(requestJson(backend.requests.single)['uploadReceipt'], 'receipt-1');
    expect(result.idCard, '110101199504160111');
    expect(result.name, isNull);
    expect(result.phone, '13800001001');
    expect(result.startsOn, DateTime(2027, 1, 1));
    expect(result.endsOn, isNull);
    expect(result.salary, '8500.00');
    expect(result.hasRecognizableFields, isTrue);

    final empty = EmployeeContractRecognition.fromJson(<String, dynamic>{
      'idCard': null,
      'name': null,
      'phone': null,
      'startsOn': null,
      'endsOn': null,
      'salary': null,
    });
    expect(empty.hasRecognizableFields, isFalse);
    expect(
      () => EmployeeContractRecognition.fromJson(<String, dynamic>{
        'startsOn': '2027/01/01',
      }),
      throwsFormatException,
    );
  });

  test('识别调用显式传递requestTimeout预算', () async {
    backend.handler = (http.Request request) async => ok(<String, dynamic>{
      'idCard': null,
      'name': null,
      'phone': null,
      'startsOn': null,
      'endsOn': null,
      'salary': null,
    });
    await repository.recognizeContract(userId: '1', uploadReceipt: 'receipt-1');
    expect(backend.api.lastRequestTimeout, const Duration(seconds: 180));

    backend.handler = (http.Request request) async => ok(<String, dynamic>{
      'items': <Map<String, dynamic>>[],
      'page': 0,
      'size': 20,
      'total': 0,
      'asOfDate': '2026-06-01',
    });
    await repository.listContracts(userId: '1', page: 0, size: 20);
    expect(backend.api.lastRequestTimeout, isNull);
  });

  test('INDEFINITE 创建不提交 endsOn，缺凭据被本地拦截', () async {
    backend.handler = (http.Request request) async {
      final body = requestJson(request);
      return ok(
        contractJson(id: 10, termType: 'INDEFINITE')
          ..['endsOn'] = body['endsOn'],
      );
    };
    final draft = EmployeeContractDraft(
      contractNo: 'HT-010',
      termType: EmployeeContractTermType.indefinite,
      signedOn: DateTime(2026, 5, 1),
      startsOn: DateTime(2026, 5, 2),
      endsOn: DateTime(2026, 12, 31),
      salary: '12000',

      uploadReceipt: 'receipt-1',
    );

    await repository.createContract(userId: '1', draft: draft);

    expect(requestJson(backend.requests.single)['endsOn'], isNull);
    expect(requestJson(backend.requests.single)['salary'], '12000.00');

    await expectLater(
      repository.createContract(
        userId: '1',
        draft: EmployeeContractDraft(
          contractNo: 'HT-010',
          termType: EmployeeContractTermType.indefinite,
          signedOn: DateTime(2026, 5, 1),
          startsOn: DateTime(2026, 5, 2),
          endsOn: null,
          salary: '12000',
          uploadReceipt: ' ',
        ),
      ),
      throwsA(
        isA<AppFailure>().having(
          (AppFailure failure) => failure.kind,
          'kind',
          FailureKind.validation,
        ),
      ),
    );
    expect(backend.requests.length, 1, reason: '缺凭据不发创建请求');
  });

  test('生成客户端上传捕获真实 MultipartRequest 的文件 part 与字节', () async {
    final client = _MultipartCapturingClient();
    final adapter = BackendEmployeeContractRepository(
      AdminApiContext(api: TestAdminApi(httpClient: client)),
    );
    const bytes = <int>[0x25, 0x50, 0x44, 0x46, 0x2d, 0x31];

    final receipt = await adapter.uploadAttachment(
      userId: '1',
      fileName: 'contract.pdf',
      bytes: bytes,
    );

    final request = client.requests.single as http.MultipartRequest;
    expect(request.method, 'POST');
    expect(request.url.path, '/api/users/1/employee-contract-uploads');
    expect(request.headers['Authorization'], 'Bearer test-token');
    final file = request.files.single;
    expect(file.field, 'file');
    expect(file.filename, 'contract.pdf');
    expect(file.contentType.mimeType, 'application/pdf');
    expect(file.contentType.parameters, isEmpty);
    expect(file.length, bytes.length);
    expect(_containsSublist(client.sentBody, bytes), isTrue);
    expect(receipt.receipt, 'receipt-wire');
    expect(receipt.fileName, 'contract.pdf');
  });

  test('待入职上传走 multipart 单 file', () async {
    final client = _MultipartCapturingClient();
    final adapter = BackendEmployeeContractRepository(
      AdminApiContext(api: TestAdminApi(httpClient: client)),
    );
    const bytes = <int>[0x25, 0x50, 0x44, 0x46, 0x2d, 0x31];

    final receipt = await adapter.uploadOnboardingAttachment(
      fileName: 'contract.pdf',
      bytes: bytes,
    );

    final request = client.requests.single as http.MultipartRequest;
    expect(request.method, 'POST');
    expect(request.url.path, '/api/employee-contract-uploads');
    expect(request.headers['Authorization'], 'Bearer test-token');
    final file = request.files.single;
    expect(file.field, 'file');
    expect(file.filename, 'contract.pdf');
    expect(file.contentType.mimeType, 'application/pdf');
    expect(file.contentType.parameters, isEmpty);
    expect(file.length, bytes.length);
    expect(_containsSublist(client.sentBody, bytes), isTrue);
    expect(receipt.receipt, 'receipt-wire');
    expect(receipt.fileName, 'contract.pdf');
  });

  test('待入职识别调用显式传递requestTimeout预算', () async {
    backend.handler = (http.Request request) async => ok(<String, dynamic>{
      'idCard': null,
      'name': null,
      'phone': null,
      'startsOn': null,
      'endsOn': null,
      'salary': null,
    });

    await repository.recognizeOnboardingContract(uploadReceipt: 'receipt-1');
    expect(backend.api.lastRequestTimeout, const Duration(seconds: 180));
  });

  test('待入职识别发送凭据并解析六字段空值', () async {
    backend.handler = (http.Request request) async {
      expect(request.method, 'POST');
      expect(request.url.path, '/api/employee-contract-recognitions');
      expect(requestJson(request), <String, dynamic>{
        'uploadReceipt': 'receipt-1',
      });
      return ok(<String, dynamic>{
        'name': '王五',
        'idCard': null,
        'phone': null,
        'startsOn': '2026-02-01',
        'endsOn': null,
        'salary': '9000.50',
      });
    };

    final recognized = await repository.recognizeOnboardingContract(
      uploadReceipt: ' receipt-1 ',
    );

    expect(recognized.name, '王五');
    expect(recognized.idCard, isNull);
    expect(recognized.phone, isNull);
    expect(recognized.startsOn, DateTime(2026, 2, 1));
    expect(recognized.endsOn, isNull);
    expect(recognized.salary, '9000.50');
    expect(recognized.hasRecognizableFields, isTrue);
    expect(
      backend.requests.single.headers['Authorization'],
      'Bearer test-token',
    );
  });

  test('待入职识别拒绝空凭据且不请求；畸形响应报损坏', () async {
    await expectLater(
      repository.recognizeOnboardingContract(uploadReceipt: '   '),
      throwsA(
        isA<AppFailure>().having(
          (AppFailure failure) => failure.kind,
          'kind',
          FailureKind.validation,
        ),
      ),
    );
    expect(backend.requests, isEmpty);

    backend.handler = (_) async => ok(<String, dynamic>{'name': 123});
    await expectLater(
      repository.recognizeOnboardingContract(uploadReceipt: 'receipt-1'),
      throwsA(
        isA<AppFailure>().having(
          (AppFailure failure) => failure.kind,
          'kind',
          FailureKind.malformedResponse,
        ),
      ),
    );
  });

  test('上传走 multipart 端点并携带授权', () async {
    backend.handler = (http.Request request) async => ok(<String, dynamic>{
      'uploadReceipt': 'receipt-1',
      'fileName': 'contract.pdf',
      'size': 6,
      'expiresAt': '2026-06-02T00:00:00',
    });

    final receipt = await repository.uploadAttachment(
      userId: '1',
      fileName: 'contract.pdf',
      bytes: <int>[0x25, 0x50, 0x44, 0x46, 0x2d, 0x31],
    );

    expect(receipt.receipt, 'receipt-1');
    expect(receipt.expiresAt, DateTime(2026, 6, 2));
    final request = backend.requests.single;
    expect(request.method, 'POST');
    expect(request.url.path, '/api/users/1/employee-contract-uploads');
    // Bearer 注入由共享请求层完成：适配器只依赖 AdminApiContext。
    expect(request.headers['authorization'], 'Bearer test-token');
    // A 以 @RequestPart("file") 接收：multipart 必须携带原始文件名与 PDF 类型。
    expect(request.body, contains('name="file"'));
    expect(request.body, contains('filename="contract.pdf"'));
    expect(request.headers['content-type'], contains('multipart/form-data'));
  });

  test('预览沿用受控附件路径与认证', () async {
    const pdfBytes = <int>[0x25, 0x50, 0x44, 0x46, 0x2d];
    backend.handler = (request) async {
      if (request.url.path == '/api/users/1/employee-contracts') {
        return ok(<String, dynamic>{
          'items': [contractJson(id: 7)],
          'page': 0,
          'size': 20,
          'total': 1,
          'defaultContractId': 7,
          'asOfDate': '2026-06-01',
        });
      }
      if (request.url.path == '/api/users/1/employee-contracts/7') {
        return ok(
          contractJson(
            id: 7,
            downloadPath: '/api/users/1/employee-contracts/7/attachment',
          ),
        );
      }
      return http.Response.bytes(
        pdfBytes,
        200,
        headers: {'content-type': 'application/pdf'},
      );
    };
    final controller = EmployeeContractController(repository: repository);
    addTearDown(controller.dispose);
    await controller.load('1');
    backend.requests.clear();
    expect(await controller.loadSelectedAttachmentForPreview(), pdfBytes);
    expect(backend.requests.map((request) => request.url.path), [
      '/api/users/1/employee-contracts/7',
      '/api/users/1/employee-contracts/7/attachment',
    ]);
    for (final request in backend.requests) {
      expect(request.method, 'GET');
      expect(request.headers['authorization'], 'Bearer test-token');
    }
    expect(controller.isDownloading, isFalse);
  });

  test('下载读取服务端 downloadPath 的原始 PDF 字节；空内容报失败', () async {
    const pdfBytes = <int>[0x25, 0x50, 0x44, 0x46, 0x2d, 0x31];
    backend.handler = (http.Request request) async {
      if (request.url.path == '/api/users/1/employee-contracts/7') {
        return ok(
          contractJson(
            id: 7,
            attachmentName: 'contract-2026-1.pdf',
            downloadPath: '/api/users/1/employee-contracts/7/attachment',
          ),
        );
      }
      if (request.url.path == '/api/users/1/employee-contracts/7/attachment') {
        // A 的附件端点返回 application/pdf 原始字节，不套 JSON envelope。
        return http.Response.bytes(
          pdfBytes,
          200,
          headers: <String, String>{'content-type': 'application/pdf'},
        );
      }
      return apiFail('NOT_FOUND', '未知路径', status: 404);
    };

    final attachment = await repository.downloadAttachment(
      userId: '1',
      contractId: '7',
    );

    expect(attachment.contractId, 7);
    expect(attachment.fileName, 'contract-2026-1.pdf');
    expect(attachment.bytes, pdfBytes);
    expect(
      backend.requests.last.url.path,
      '/api/users/1/employee-contracts/7/attachment',
    );
    expect(backend.requests.last.headers['authorization'], 'Bearer test-token');

    backend.requests.clear();
    backend.handler = (http.Request request) async {
      if (request.url.path == '/api/users/1/employee-contracts/7') {
        return ok(contractJson(id: 7));
      }
      if (request.url.path == '/api/users/1/employee-contracts/7/attachment') {
        return http.Response.bytes(
          const <int>[],
          200,
          headers: <String, String>{'content-type': 'application/pdf'},
        );
      }
      return apiFail('NOT_FOUND', '未知路径', status: 404);
    };
    await expectLater(
      repository.downloadAttachment(userId: '1', contractId: '7'),
      throwsA(
        isA<AppFailure>().having(
          (AppFailure failure) => failure.kind,
          'kind',
          FailureKind.malformedResponse,
        ),
      ),
    );
  });

  test('到期提醒批量查询：去重、上限与请求体', () async {
    backend.handler = (http.Request request) async => ok(<String, dynamic>{
      'asOfDate': '2026-06-01',
      'items': <Map<String, dynamic>>[
        <String, dynamic>{
          'userId': 1,
          'contractId': 7,
          'daysRemaining': 30,
          'kind': 'EXPIRING',
        },
      ],
    });

    final page = await repository.queryExpiryReminders(
      userIds: <String>['1', ' 1 ', '2'],
    );

    expect(page.items.single.daysRemaining, 30);
    expect(page.asOfDate, DateTime(2026, 6, 1));
    expect(backend.requests.single.method, 'POST');
    expect(
      backend.requests.single.url.path,
      '/api/employee-contracts/expiry-reminders/query',
    );
    expect(requestJson(backend.requests.single)['userIds'], <int>[1, 2]);

    await expectLater(
      repository.queryExpiryReminders(
        userIds: List<String>.generate(101, (int i) => '${i + 1}'),
      ),
      throwsA(
        isA<AppFailure>().having(
          (AppFailure failure) => failure.kind,
          'kind',
          FailureKind.validation,
        ),
      ),
    );
  });

  test('非法分页与非法 id 在本地拦截，不发请求', () async {
    await expectLater(
      repository.listContracts(userId: '1', page: -1, size: 20),
      throwsA(
        isA<AppFailure>().having(
          (AppFailure failure) => failure.kind,
          'kind',
          FailureKind.validation,
        ),
      ),
    );
    await expectLater(
      repository.listContracts(userId: 'x', page: 0, size: 20),
      throwsA(
        isA<AppFailure>().having(
          (AppFailure failure) => failure.kind,
          'kind',
          FailureKind.validation,
        ),
      ),
    );
    expect(backend.requests, isEmpty);
  });

  test('服务端失败映射到 AppFailure 并保留字段错误', () async {
    backend.handler = (http.Request request) async => apiFail(
      'CONTRACT_NO_CONFLICT',
      '合同编号已存在。',
      status: 409,
      fields: <String, dynamic>{'contractNo': '合同编号已存在。'},
    );

    try {
      await repository.loadContract(userId: '1', contractId: '7');
      fail('应抛出失败');
    } on AppFailure catch (failure) {
      expect(failure.kind, FailureKind.conflict);
      expect(failure.statusCode, 409);
      expect(failure.fields['contractNo'], '合同编号已存在。');
    }
  });

  test('端到端：选人→上传→冲突重试→创建→下载→停用→提醒→切人草稿', () async {
    const pdfBytes = <int>[0x25, 0x50, 0x44, 0x46, 0x2d, 0x31];
    final String expiresAt = DateTime.now()
        .add(const Duration(days: 7))
        .toIso8601String();
    int createCalls = 0;
    final seen = <String>{};
    backend.handler = (http.Request request) async {
      final String path = request.url.path;
      seen.add('${request.method} $path');
      if (path == '/api/users/1/employee-contracts' &&
          request.method == 'GET') {
        return ok(<String, dynamic>{
          'items': <Map<String, dynamic>>[
            contractJson(id: 7, attachmentName: 'contract-7.pdf'),
            if (createCalls > 1)
              contractJson(id: 9, termType: 'INDEFINITE', contractNo: 'HT-NEW'),
          ],
          'page': 0,
          'size': 20,
          'total': createCalls > 1 ? 2 : 1,
          'defaultContractId': 7,
          'asOfDate': '2026-06-01',
        });
      }
      if (path == '/api/users/2/employee-contracts' &&
          request.method == 'GET') {
        return ok(<String, dynamic>{
          'items': <Map<String, dynamic>>[],
          'page': 0,
          'size': 20,
          'total': 0,
          'asOfDate': '2026-06-01',
        });
      }
      if (path == '/api/users/1/employee-contract-recognitions') {
        return ok({
          'name': '李明',
          'idCard': '5678X',
          'phone': '13900000000',
          'salary': '9700.00',
        });
      }
      if (path == '/api/users/1/employee-contract-uploads') {
        return ok(<String, dynamic>{
          'uploadReceipt': 'receipt-e2e',
          'fileName': 'contract.pdf',
          'size': pdfBytes.length,
          'expiresAt': expiresAt,
        });
      }
      if (path == '/api/users/1/employee-contracts' &&
          request.method == 'POST') {
        createCalls += 1;
        if (createCalls == 1) {
          // A 的重叠冲突：保留草稿与同一 receipt，刷新历史后按同请求重试。
          return apiFail(
            'CONTRACT_OVERLAP',
            '合同日期重叠。',
            status: 409,
            fields: <String, dynamic>{'startsOn': '合同日期重叠。'},
          );
        }
        return ok(
          contractJson(id: 9, termType: 'INDEFINITE', contractNo: 'HT-NEW'),
        );
      }
      if (path == '/api/users/1/employee-contracts/7') {
        return ok(
          contractJson(
            id: 7,
            attachmentName: 'contract-7.pdf',
            downloadPath: '/api/users/1/employee-contracts/7/attachment',
          ),
        );
      }
      if (path == '/api/users/1/employee-contracts/9') {
        return ok(
          contractJson(id: 9, termType: 'INDEFINITE', contractNo: 'HT-NEW'),
        );
      }
      if (path == '/api/users/1/employee-contracts/7/disable') {
        return ok(<String, dynamic>{
          'contractId': 7,
          'disabledAt': '2026-06-01T08:30:00',
        });
      }
      if (path == '/api/users/1/employee-contracts/7/attachment') {
        return http.Response.bytes(
          pdfBytes,
          200,
          headers: <String, String>{'content-type': 'application/pdf'},
        );
      }
      if (path == '/api/employee-contracts/expiry-reminders/query') {
        return ok(<String, dynamic>{
          'asOfDate': '2026-06-01',
          'items': <Map<String, dynamic>>[
            <String, dynamic>{
              'userId': 1,
              'contractId': 9,
              'daysRemaining': 5,
              'kind': 'EXPIRING',
            },
          ],
        });
      }
      return apiFail('NOT_FOUND', '未知路径', status: 404);
    };

    final controller = EmployeeContractController(repository: repository);
    addTearDown(controller.dispose);

    // 选员工：全局 defaultContractId 在首页直接选中，不另发详情请求。
    await controller.load('1');
    expect(controller.selectedContractId, 7);

    // 新建草稿并真实上传：成功后提交门槛才打开。
    controller.startCreate();
    controller.updateContractNo('HT-NEW');
    controller.updateTermType(EmployeeContractTermType.indefinite);
    controller.updateSignedOn(DateTime(2026, 5, 1));
    controller.updateStartsOn(DateTime(2026, 5, 2));
    controller.updateSalary('8500');

    await controller.selectFile(fileName: 'contract.pdf', bytes: pdfBytes);
    await Future<void>.delayed(Duration.zero);
    expect(controller.recognition?.name, '李明');
    expect(controller.receipt?.receipt, 'receipt-e2e');
    expect(controller.canSubmit, isTrue);

    // 冲突：显示实际原因、保留输入与同一凭据，再用同请求重试成功。
    expect(await controller.submit(), isFalse);
    expect(controller.draft.contractNo, 'HT-NEW');
    expect(controller.draft.uploadReceipt, 'receipt-e2e');
    final firstCreate = backend.requests.firstWhere(
      (http.Request r) =>
          r.method == 'POST' && r.url.path == '/api/users/1/employee-contracts',
    );
    final body = requestJson(firstCreate);
    expect(body['uploadReceipt'], 'receipt-e2e');
    expect(body['salary'], '8500.00');
    expect(body.keys, isNot(contains('name')));
    expect(body.keys, isNot(contains('idCard')));
    expect(body.keys, isNot(contains('phone')));

    expect(await controller.submit(), isTrue);
    expect(createCalls, 2);
    expect(controller.selectedContractId, 9);
    expect(controller.draft.isBlank, isTrue);

    // 历史下载：绑定所选合同 id，返回服务端规范名与原 PDF 字节。
    await controller.selectContract(7);
    final attachment = await controller.downloadSelected();
    expect(attachment, isNotNull);
    expect(attachment!.fileName, 'contract-7.pdf');
    expect(attachment.bytes, pdfBytes);

    // 停用：按所选 id 执行并刷新历史。
    expect(await controller.disableSelected(), isTrue);

    // 到期提醒：按真实端点批量查询，业务日与天数来自服务端。
    final reminders = await repository.queryExpiryReminders(
      userIds: <String>['1', '1', '2'],
    );
    expect(reminders.asOfDate, DateTime(2026, 6, 1));
    expect(reminders.items.single.daysRemaining, 5);
    final reminderRequest = backend.requests.lastWhere(
      (http.Request r) =>
          r.url.path == '/api/employee-contracts/expiry-reminders/query',
    );
    expect(requestJson(reminderRequest)['userIds'], <int>[1, 2]);

    // 切人草稿：员工 1 的草稿按 userId 保留，切回后恢复。
    controller.startCreate();
    controller.updateContractNo('HT-KEEP');
    await controller.load('2');
    expect(controller.draft.contractNo, isEmpty);
    await controller.load('1');
    expect(controller.draft.contractNo, 'HT-KEEP');

    // 七组接口与 multipart 事实都经真实共享请求层到达 Mock 后端。
    expect(
      seen,
      containsAll(<String>[
        'GET /api/users/1/employee-contracts',
        'GET /api/users/1/employee-contracts/7',
        'POST /api/users/1/employee-contract-uploads',
        'POST /api/users/1/employee-contracts',
        'GET /api/users/1/employee-contracts/7/attachment',
        'POST /api/users/1/employee-contracts/7/disable',
        'POST /api/employee-contracts/expiry-reminders/query',
        'GET /api/users/2/employee-contracts',
      ]),
    );
    final uploadRequest = backend.requests.firstWhere(
      (http.Request r) =>
          r.url.path == '/api/users/1/employee-contract-uploads',
    );
    expect(uploadRequest.headers['authorization'], 'Bearer test-token');
    expect(uploadRequest.body, contains('name="file"'));
    expect(uploadRequest.body, contains('filename="contract.pdf"'));
  });
}

/// 在最终 wire 层记录 BaseRequest，并真实 finalize multipart 请求体。
///
/// 这比 MockClient 只看到已合并的普通 Request 更早一步，可断言
/// `MultipartFile.field/filename/contentType` 与实际发出的 PDF 字节。
class _MultipartCapturingClient extends http.BaseClient {
  final List<http.BaseRequest> requests = <http.BaseRequest>[];
  final List<int> sentBody = <int>[];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    requests.add(request);
    sentBody.addAll(await request.finalize().toBytes());
    final response = http.Response(
      jsonEncode(<String, dynamic>{
        'success': true,
        'data': <String, dynamic>{
          'uploadReceipt': 'receipt-wire',
          'fileName': 'contract.pdf',
          'size': 6,
          'expiresAt': DateTime.now()
              .add(const Duration(hours: 1))
              .toIso8601String(),
        },
        'error': null,
      }),
      200,
      headers: <String, String>{
        'content-type': 'application/json; charset=utf-8',
      },
    );
    return http.StreamedResponse(
      Stream<List<int>>.value(response.bodyBytes),
      response.statusCode,
      headers: response.headers,
      request: request,
    );
  }
}

bool _containsSublist(List<int> haystack, List<int> needle) {
  for (int start = 0; start + needle.length <= haystack.length; start++) {
    bool equal = true;
    for (int offset = 0; offset < needle.length; offset++) {
      if (haystack[start + offset] != needle[offset]) {
        equal = false;
        break;
      }
    }
    if (equal) return true;
  }
  return false;
}
