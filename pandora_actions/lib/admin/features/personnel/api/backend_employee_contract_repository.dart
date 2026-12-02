import 'package:chopper/chopper.dart';
import 'package:http/http.dart' as http;

import '../../../../core/errors/app_failure.dart';
import '../../api/admin_api.dart';
import '../../api/admin_api_context.dart';
import '../../api/admin_contract_api.dart';
import '../employee_contract_models.dart';
import '../employee_contract_repository.dart';

/// 劳动合同的适配器：按 A 的 `feat/contract-a-backend` 实际契约消费响应。
///
/// 列表/详情/创建/停用/上传/提醒走共享 `AdminApi` 的 JSON envelope 边界；
/// 附件端点直接返回 `application/pdf` 原始字节，经共享层 [AdminApi.fetchBinary]
/// 读取，复用同一认证、超时与失败映射，不走 JSON 拆包。下载路径优先使用 A 在
/// 合同 Item 中下发的 `downloadPath`，缺失时按 A 契约路径回退，不拼 OSS 地址。
class BackendEmployeeContractRepository implements EmployeeContractRepository {
  BackendEmployeeContractRepository(this._context);

  final AdminApiContext _context;

  @override
  Future<EmployeeContractPage> listContracts({
    required String userId,
    required int page,
    required int size,
  }) async {
    if (page < 0 || size < 1 || size > 100) {
      throw AppFailure.validation('合同分页参数不合法。');
    }
    final data = await _request(
      'GET',
      '/api/users/${_id(userId)}/employee-contracts',
      parameters: <String, dynamic>{'page': page, 'size': size},
    );
    return EmployeeContractPage.fromJson(asJsonMap(data));
  }

  @override
  Future<EmployeeContract> loadContract({
    required String userId,
    required String contractId,
  }) async {
    final data = await _request(
      'GET',
      '/api/users/${_id(userId)}/employee-contracts/${_id(contractId)}',
    );
    return EmployeeContract.fromJson(asJsonMap(data));
  }

  @override
  Future<EmployeeContractUploadReceipt> uploadAttachment({
    required String userId,
    required String fileName,
    required List<int> bytes,
  }) async {
    if (bytes.isEmpty) {
      throw AppFailure.validation('请选择 PDF 文件。');
    }
    // A 以 `@RequestPart("file") MultipartFile` 接收：文件 part 必须携带原始
    // 文件名与 PDF 类型，不能发无名 part。
    final data = await _context.api.invoke(
      (client, authorization) => client.client.send<dynamic, dynamic>(
        Request(
          'POST',
          Uri.parse('/api/users/${_id(userId)}/employee-contract-uploads'),
          client.client.baseUrl,
          parts: <PartValue>[
            PartValue<http.MultipartFile>(
              'file',
              http.MultipartFile.fromBytes(
                'file',
                bytes,
                filename: fileName,
                contentType: http.MediaType('application', 'pdf'),
              ),
            ),
          ],
          multipart: true,
          headers: <String, String>{'Authorization': ?authorization},
        ),
      ),
    );
    return EmployeeContractUploadReceipt.fromJson(asJsonMap(data));
  }

  @override
  Future<EmployeeContract> createContract({
    required String userId,
    required EmployeeContractDraft draft,
  }) async {
    final receipt = draft.uploadReceipt?.trim() ?? '';
    if (receipt.isEmpty) {
      throw AppFailure.validation('缺少已上传的附件凭据。');
    }
    final data = await _request(
      'POST',
      '/api/users/${_id(userId)}/employee-contracts',
      body: <String, dynamic>{
        'contractNo': draft.contractNo.trim(),
        'termType': draft.termType?.wireName,
        'signedOn': _date(draft.signedOn),
        'startsOn': _date(draft.startsOn),
        'endsOn': draft.termType == EmployeeContractTermType.indefinite
            ? null
            : _date(draft.endsOn),
        'uploadReceipt': receipt,
      },
    );
    return EmployeeContract.fromJson(asJsonMap(data));
  }

  @override
  Future<EmployeeContractDisableResult> disableContract({
    required String userId,
    required String contractId,
  }) async {
    // A 的停用端点只返回 contractId/disabledAt；完整事实由控制器按同 id 重读。
    final data = await _request(
      'POST',
      '/api/users/${_id(userId)}/employee-contracts/'
          '${_id(contractId)}/disable',
    );
    return EmployeeContractDisableResult.fromJson(asJsonMap(data));
  }

  @override
  Future<EmployeeContractAttachment> downloadAttachment({
    required String userId,
    required String contractId,
  }) async {
    final contract = await loadContract(userId: userId, contractId: contractId);
    // A 的附件端点返回 application/pdf 原始字节（不套 JSON envelope），
    // 经共享 fetchBinary 读取；路径优先用服务端下发的受控 downloadPath。
    final String path =
        contract.downloadPath ??
        '/api/users/${_id(userId)}/employee-contracts/'
            '${_id(contractId)}/attachment';
    final bytes = await _context.api.fetchBinary(path, label: '合同附件');
    return EmployeeContractAttachment(
      contractId: contract.contractId,
      fileName: contract.attachmentName,
      bytes: bytes,
    );
  }

  @override
  Future<EmployeeContractReminderPage> queryExpiryReminders({
    required List<String> userIds,
  }) async {
    final normalized = <int>[];
    final seen = <int>{};
    for (final raw in userIds) {
      final id = _id(raw);
      if (seen.add(id)) normalized.add(id);
    }
    if (normalized.isEmpty) {
      throw AppFailure.validation('合同提醒缺少员工列表。');
    }
    if (normalized.length > 100) {
      throw AppFailure.validation('合同提醒一次最多查询 100 名员工。');
    }
    final data = await _request(
      'POST',
      '/api/employee-contracts/expiry-reminders/query',
      body: <String, dynamic>{'userIds': normalized},
    );
    return EmployeeContractReminderPage.fromJson(asJsonMap(data));
  }

  Future<dynamic> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
    Map<String, dynamic> parameters = const {},
  }) {
    return adminContractRequest(
      _context.api,
      method,
      path,
      body: body,
      parameters: parameters,
    );
  }

  String _date(DateTime? value) {
    if (value == null) return '';
    String two(int part) => part.toString().padLeft(2, '0');
    return '${value.year.toString().padLeft(4, '0')}-'
        '${two(value.month)}-${two(value.day)}';
  }

  int _id(String raw) {
    final parsed = int.tryParse(raw.trim());
    if (parsed == null || parsed <= 0) {
      throw AppFailure.validation('标识不合法。');
    }
    return parsed;
  }
}
