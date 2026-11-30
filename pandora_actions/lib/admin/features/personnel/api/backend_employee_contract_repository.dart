import 'package:chopper/chopper.dart';

import '../../../../core/errors/app_failure.dart';
import '../../api/admin_api.dart';
import '../../api/admin_api_context.dart';
import '../../api/admin_contract_api.dart';
import '../employee_contract_models.dart';
import '../employee_contract_repository.dart';

/// 劳动合同的乐观适配器。
///
/// A 的生成客户端尚未进入 dev。这里先通过共享 [AdminApi] 的请求边界固化
/// A 契约的路径、参数与失败形状；A 生成方法就绪后，只需把每个方法切到对应
/// 的 `client.apiUsers...` 调用，不改变领域端口、控制器或页面。
///
/// 合同下载是二进制响应，第一版先约定 `data` 为字节数组的乐观接缝；A 生成
/// 客户端接入时切到受控附件端点的真实字节读取，不拼公开 OSS 地址。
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
    final data = await _context.api.invoke(
      (client, authorization) => client.client.send<dynamic, dynamic>(
        Request(
          'POST',
          Uri.parse('/api/users/${_id(userId)}/employee-contract-uploads'),
          client.client.baseUrl,
          parts: <PartValue>[PartValueFile<List<int>>('file', bytes)],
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
  Future<EmployeeContract> disableContract({
    required String userId,
    required String contractId,
  }) async {
    final data = await _request(
      'POST',
      '/api/users/${_id(userId)}/employee-contracts/'
          '${_id(contractId)}/disable',
    );
    return EmployeeContract.fromJson(asJsonMap(data));
  }

  @override
  Future<EmployeeContractAttachment> downloadAttachment({
    required String userId,
    required String contractId,
  }) async {
    final contract = await loadContract(userId: userId, contractId: contractId);
    final data = await _request(
      'GET',
      '/api/users/${_id(userId)}/employee-contracts/'
          '${_id(contractId)}/attachment',
    );
    final bytes = data is List<int>
        ? List<int>.unmodifiable(data)
        : List<int>.unmodifiable(asJsonList(data).cast<int>());
    if (bytes.isEmpty) {
      throw AppFailure.malformedResponse(message: '合同附件内容为空。');
    }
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
