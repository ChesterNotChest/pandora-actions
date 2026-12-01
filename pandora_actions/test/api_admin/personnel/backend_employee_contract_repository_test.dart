import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:pandora_actions/admin/features/api/admin_api_context.dart';
import 'package:pandora_actions/admin/features/personnel/api/backend_employee_contract_repository.dart';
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

  test('创建合同提交契约字段与上传凭据', () async {
    backend.handler = (http.Request request) async => ok(contractJson(id: 9));
    final draft = EmployeeContractDraft(
      contractNo: ' HT-009 ',
      termType: EmployeeContractTermType.fixed,
      signedOn: DateTime(2026, 5, 1),
      startsOn: DateTime(2026, 5, 2),
      endsOn: DateTime(2026, 12, 31),
      uploadReceipt: 'receipt-1',
    );

    final created = await repository.createContract(userId: '1', draft: draft);

    expect(created.contractId, 9);
    expect(backend.requests.single.method, 'POST');
    expect(backend.requests.single.url.path, '/api/users/1/employee-contracts');
    final body = requestJson(backend.requests.single);
    expect(body['contractNo'], 'HT-009');
    expect(body['termType'], 'FIXED');
    expect(body['signedOn'], '2026-05-01');
    expect(body['startsOn'], '2026-05-02');
    expect(body['endsOn'], '2026-12-31');
    expect(body['uploadReceipt'], 'receipt-1');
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
      uploadReceipt: 'receipt-1',
    );

    await repository.createContract(userId: '1', draft: draft);

    expect(requestJson(backend.requests.single)['endsOn'], isNull);

    await expectLater(
      repository.createContract(
        userId: '1',
        draft: EmployeeContractDraft(
          contractNo: 'HT-010',
          termType: EmployeeContractTermType.indefinite,
          signedOn: DateTime(2026, 5, 1),
          startsOn: DateTime(2026, 5, 2),
          endsOn: null,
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
        <String, dynamic>{'userId': 1, 'contractId': 7, 'daysRemaining': 30},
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
}
