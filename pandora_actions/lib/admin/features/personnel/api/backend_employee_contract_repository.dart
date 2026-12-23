import 'package:flutter/foundation.dart' show Uint8List;
import 'package:http/http.dart' as http;

import '../../../../core/api/generated/openapi.swagger.dart' as generated;
import '../../../../core/errors/app_failure.dart';
import '../../api/admin_api.dart';
import '../../api/admin_api_context.dart';
import '../employee_contract_models.dart';
import '../employee_contract_repository.dart';

/// 劳动合同的适配器：消费 A 的正式生成客户端，只有受控附件走原始字节通道。
///
/// 列表/详情/上传/创建/停用/提醒六组 JSON 响应端点全部由
/// `openapi.swagger.chopper.dart` 的生成方法发出，请求体也使用生成 DTO；
/// attachment 是 `application/pdf` 流，继续复用共享 [AdminApi.fetchBinary]，
/// 不在客户端拼 OSS 地址或签名 URL。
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
    final data = await _context.api.invoke(
      (client, authorization) => client.apiUsersUserIdEmployeeContractsGet(
        authorization: authorization,
        userId: _id(userId),
        page: page,
        size: size,
      ),
    );
    return EmployeeContractPage.fromJson(asJsonMap(data));
  }

  @override
  Future<EmployeeContract> loadContract({
    required String userId,
    required String contractId,
  }) async {
    final data = await _context.api.invoke(
      (client, authorization) =>
          client.apiUsersUserIdEmployeeContractsContractIdGet(
            authorization: authorization,
            userId: _id(userId),
            contractId: _id(contractId),
          ),
    );
    return EmployeeContract.fromJson(asJsonMap(data));
  }

  http.MultipartFile _pdfPart(String fileName, List<int> bytes) {
    if (bytes.isEmpty) {
      throw AppFailure.validation('请选择 PDF 文件。');
    }
    return http.MultipartFile.fromBytes(
      'file',
      bytes,
      filename: fileName,
      contentType: http.MediaType('application', 'pdf'),
    );
  }

  @override
  Future<EmployeeContractUploadReceipt> uploadOnboardingAttachment({
    required String fileName,
    required List<int> bytes,
  }) async {
    final data = await _context.api.invoke(
      (client, authorization) => client.apiEmployeeContractUploadsPost(
        authorization: authorization,
        file: _pdfPart(fileName, bytes),
      ),
    );
    return EmployeeContractUploadReceipt.fromJson(asJsonMap(data));
  }

  @override
  Future<EmployeeContractRecognition> recognizeOnboardingContract({
    required String uploadReceipt,
  }) async {
    final receipt = uploadReceipt.trim();
    if (receipt.isEmpty) {
      throw AppFailure.validation('缺少已上传的附件凭据。');
    }
    final data = await _context.api.invoke(
      (client, authorization) => client.apiEmployeeContractRecognitionsPost(
        authorization: authorization,
        body: generated.EmployeeContractRecognitionRequest(
          uploadReceipt: receipt,
        ),
      ),
      requestTimeout: const Duration(seconds: 180),
    );
    try {
      return EmployeeContractRecognition.fromJson(asJsonMap(data));
    } on Object {
      throw AppFailure.malformedResponse(message: '合同识别结果格式不正确。');
    }
  }

  @override
  Future<EmployeeContractRecognition> recognizeContract({
    required String userId,
    required String uploadReceipt,
  }) async {
    final receipt = uploadReceipt.trim();
    if (receipt.isEmpty) {
      throw AppFailure.validation('缺少已上传的附件凭据。');
    }
    final data = await _context.api.invoke(
      (client, authorization) =>
          client.apiUsersUserIdEmployeeContractRecognitionsPost(
            authorization: authorization,
            userId: _id(userId),
            body: generated.EmployeeContractRecognitionRequest(
              uploadReceipt: receipt,
            ),
          ),
      requestTimeout: const Duration(seconds: 180),
    );
    try {
      return EmployeeContractRecognition.fromJson(asJsonMap(data));
    } on Object {
      throw AppFailure.malformedResponse(message: '合同识别结果格式不正确。');
    }
  }

  @override
  Future<EmployeeContractUploadReceipt> uploadAttachment({
    required String userId,
    required String fileName,
    required List<int> bytes,
  }) async {
    final data = await _context.api.invoke(
      (client, authorization) =>
          client.apiUsersUserIdEmployeeContractUploadsPost(
            authorization: authorization,
            userId: _id(userId),
            file: _pdfPart(fileName, bytes),
          ),
    );
    // multipart part 已携带真实文件名；未提交表单的展示名取自服务端回执，
    // 合同提交后的 attachmentName 仍只信服务端派生值。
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
    if (draft.signedOn == null || draft.startsOn == null) {
      throw AppFailure.validation('签订日期与开始日期不能为空。');
    }
    final termType = draft.termType;
    if (termType == null) {
      throw AppFailure.validation('请选择期限类型。');
    }
    if (termType == EmployeeContractTermType.fixed && draft.endsOn == null) {
      throw AppFailure.validation('固定期限必须填写结束日期。');
    }
    final salary = _normalizeSalary(draft.salary);
    if (salary == null) {
      throw AppFailure.validation('月薪必须大于 0，最多 16 位整数和 2 位小数。');
    }
    final data = await _context.api.invoke(
      (client, authorization) => client.apiUsersUserIdEmployeeContractsPost(
        authorization: authorization,
        userId: _id(userId),
        body: generated.EmployeeContractCreateRequest(
          contractNo: draft.contractNo.trim(),
          termType: termType.wireName,
          signedOn: draft.signedOn!,
          startsOn: draft.startsOn!,
          endsOn: termType == EmployeeContractTermType.indefinite
              ? null
              : draft.endsOn,
          salary: salary,
          uploadReceipt: receipt,
        ),
      ),
    );
    return EmployeeContract.fromJson(asJsonMap(data));
  }

  @override
  Future<EmployeeContractDisableResult> disableContract({
    required String userId,
    required String contractId,
  }) async {
    final data = await _context.api.invoke(
      (client, authorization) =>
          client.apiUsersUserIdEmployeeContractsContractIdDisablePost(
            authorization: authorization,
            userId: _id(userId),
            contractId: _id(contractId),
          ),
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
    final Uint8List bytes = await _context.api.fetchBinary(path, label: '合同附件');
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
    final data = await _context.api.invoke(
      (client, authorization) =>
          client.apiEmployeeContractsExpiryRemindersQueryPost(
            authorization: authorization,
            body: generated.EmployeeContractReminderQuery(userIds: normalized),
          ),
    );
    return EmployeeContractReminderPage.fromJson(asJsonMap(data));
  }

  static String? _normalizeSalary(String raw) {
    final value = raw.trim();
    if (!RegExp(r'^(0|[1-9][0-9]{0,15})(\.[0-9]{1,2})?$').hasMatch(value)) {
      return null;
    }
    final parts = value.split('.');
    final fraction = parts.length > 1 ? parts[1].padRight(2, '0') : '00';
    final normalized = '${parts[0]}.$fraction';
    return normalized == '0.00' ? null : normalized;
  }

  int _id(String raw) {
    final parsed = int.tryParse(raw.trim());
    if (parsed == null || parsed <= 0) {
      throw AppFailure.validation('标识不合法。');
    }
    return parsed;
  }
}
