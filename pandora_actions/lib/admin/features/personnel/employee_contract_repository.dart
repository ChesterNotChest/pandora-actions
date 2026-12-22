import '../../../core/errors/app_failure.dart';
import 'employee_contract_models.dart';

/// 员工合同管理的纯前端仓储端口。
///
/// 端口只承载页面和控制器需要的操作；分页、失败映射、凭据、附件名与授权都
/// 交给实现方。默认实现显式失败，不伪造空列表、空提醒或成功提示。
abstract interface class EmployeeContractRepository {
  /// 按 starts_on DESC、contract_id DESC 读取一页历史。
  ///
  /// 返回页必须包含 A 的全局 [EmployeeContractPage.defaultContractId]，
  /// 默认合同不在当前页时，控制器仍按 id 单独读详情。
  Future<EmployeeContractPage> listContracts({
    required String userId,
    required int page,
    required int size,
  });

  /// 按 id 读取指定合同，不把历史第一页当作默认合同。
  Future<EmployeeContract> loadContract({
    required String userId,
    required String contractId,
  });

  /// 上传首份合同，凭据仅用于待入职流程。
  Future<EmployeeContractUploadReceipt> uploadOnboardingAttachment({
    required String fileName,
    required List<int> bytes,
  });

  /// 使用待入职上传凭据识别人员与首份合同候选字段。
  Future<EmployeeContractRecognition> recognizeOnboardingContract({
    required String uploadReceipt,
  });

  /// 上传新合同附件；成功才返回可提交的 [EmployeeContractUploadReceipt]。
  Future<EmployeeContractUploadReceipt> uploadAttachment({
    required String userId,
    required String fileName,
    required List<int> bytes,
  });

  /// 使用本次上传凭据读取人员与合同六字段候选（不落库、不消耗凭据）。
  Future<EmployeeContractRecognition> recognizeContract({
    required String userId,
    required String uploadReceipt,
  });

  /// 用本次上传凭据创建合同；同 receipt 同字段可由 A 幂等复核。
  Future<EmployeeContract> createContract({
    required String userId,
    required EmployeeContractDraft draft,
  });

  /// 不可逆停用；返回 A 的 `DisableResult`（contractId/disabledAt），
  /// 完整事实由调用方按同 id 重读。
  Future<EmployeeContractDisableResult> disableContract({
    required String userId,
    required String contractId,
  });

  /// 按所选合同下载真实附件，不返回签名 URL 或公开地址。
  Future<EmployeeContractAttachment> downloadAttachment({
    required String userId,
    required String contractId,
  });

  /// 对人员页本批 id 一次批量查询 0–30 天到期提醒。
  Future<EmployeeContractReminderPage> queryExpiryReminders({
    required List<String> userIds,
  });
}

/// 契约尚未接入或目标用户无资格时的默认实现；页面呈现失败，不吞错。
class UnavailableEmployeeContractRepository
    implements EmployeeContractRepository {
  const UnavailableEmployeeContractRepository();

  static AppFailure failureFor() =>
      AppFailure.backendUnavailable(message: '劳动合同能力尚未接入。');

  @override
  Future<EmployeeContractPage> listContracts({
    required String userId,
    required int page,
    required int size,
  }) async => throw failureFor();

  @override
  Future<EmployeeContract> loadContract({
    required String userId,
    required String contractId,
  }) async => throw failureFor();

  @override
  Future<EmployeeContractUploadReceipt> uploadOnboardingAttachment({
    required String fileName,
    required List<int> bytes,
  }) async => throw failureFor();

  @override
  Future<EmployeeContractRecognition> recognizeOnboardingContract({
    required String uploadReceipt,
  }) async => throw failureFor();

  @override
  Future<EmployeeContractUploadReceipt> uploadAttachment({
    required String userId,
    required String fileName,
    required List<int> bytes,
  }) async => throw failureFor();

  @override
  Future<EmployeeContractRecognition> recognizeContract({
    required String userId,
    required String uploadReceipt,
  }) async => throw failureFor();

  @override
  Future<EmployeeContract> createContract({
    required String userId,
    required EmployeeContractDraft draft,
  }) async => throw failureFor();

  @override
  Future<EmployeeContractDisableResult> disableContract({
    required String userId,
    required String contractId,
  }) async => throw failureFor();

  @override
  Future<EmployeeContractAttachment> downloadAttachment({
    required String userId,
    required String contractId,
  }) async => throw failureFor();

  @override
  Future<EmployeeContractReminderPage> queryExpiryReminders({
    required List<String> userIds,
  }) async => throw failureFor();
}
