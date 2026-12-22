import 'dart:async';

import 'package:pandora_actions/admin/features/personnel/employee_contract_models.dart';
import 'package:pandora_actions/admin/features/personnel/employee_contract_repository.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';

/// 可配置的合同仓储替身：记录调用并按脚本返回或抛失败。
class FakeEmployeeContractRepository implements EmployeeContractRepository {
  /// 按 pageNo 索引的列表脚本；缺页时抛 [AppFailure.server]。
  /// 构造时复制为可变 map，测试可在运行中补页。
  final Map<int, EmployeeContractPage> pages;

  /// 按 contractId 索引的详情脚本；缺记录时抛 [AppFailure.notFound]。
  final Map<int, EmployeeContract> contracts;

  /// 按文件名索引的上传脚本；缺记录时抛 [AppFailure.server]。
  final Map<String, EmployeeContractUploadReceipt> receipts;

  /// 按 contractId 索引的附件脚本；缺记录时抛 [AppFailure.notFound]。
  final Map<int, EmployeeContractAttachment> attachments;

  EmployeeContractReminderPage? reminders;

  FakeEmployeeContractRepository({
    Map<int, EmployeeContractPage> pages = const <int, EmployeeContractPage>{},
    Map<int, EmployeeContract> contracts = const <int, EmployeeContract>{},
    Map<String, EmployeeContractUploadReceipt> receipts =
        const <String, EmployeeContractUploadReceipt>{},
    Map<int, EmployeeContractAttachment> attachments =
        const <int, EmployeeContractAttachment>{},
    this.reminders,
  }) : pages = Map<int, EmployeeContractPage>.of(pages),
       contracts = Map<int, EmployeeContract>.of(contracts),
       receipts = Map<String, EmployeeContractUploadReceipt>.of(receipts),
       attachments = Map<int, EmployeeContractAttachment>.of(attachments);

  /// 创建成功的响应事实；未配置时抛 [AppFailure.server]。
  EmployeeContract? createdContract;

  /// 停用成功的 disabledAt 事实；缺省为固定时间，便于断言。
  DateTime disabledAt = DateTime(2026, 6, 1);

  /// 每次调用可覆盖一次性的失败与响应。
  AppFailure? nextListFailure;
  AppFailure? nextLoadFailure;
  AppFailure? nextUploadFailure;
  AppFailure? nextRecognitionFailure;
  EmployeeContractRecognition? recognition;
  AppFailure? nextCreateFailure;
  AppFailure? nextDisableFailure;
  AppFailure? nextDownloadFailure;
  AppFailure? nextRemindersFailure;
  AppFailure? nextRecognitionFailure;

  /// 延迟门：让列表响应可以在测试断言后再完成，验证代数丢弃。
  Completer<void>? listGate;

  /// 指定员工的列表读取直接失败；用于验证切员工后的旧响应丢弃。
  Set<String> listFailsForUserIds = <String>{};

  /// 上传延迟门：挂起上传响应，验证迟到响应按文件代数丢弃。
  Completer<void>? uploadGate;

  /// 识别延迟门：挂起待入职识别响应，验证迟到响应按代次丢弃。
  Completer<void>? recognitionGate;

  /// 待入职识别脚本；未配置为全空字段成功。
  EmployeeContractRecognition recognition =
      const EmployeeContractRecognition();

  /// 每次待入职识别收到的凭据。
  final List<String> recognizedOnboardingReceipts = <String>[];

  /// 详情延迟门：挂起详情响应，验证并发的合同选择按代数丢弃旧响应。
  Completer<void>? loadGate;

  Completer<void>? downloadGate;

  /// 提醒延迟门：挂起提醒响应，验证条件变化后旧响应按代数丢弃。
  Completer<void>? remindersGate;

  /// 按调用序号（1 起）配置的延迟门/响应/失败：用于验证请求交错时
  /// 旧批响应不覆盖新批，以及服务端业务日倒序到达。
  final Map<int, Completer<void>> remindersGatesByCall =
      <int, Completer<void>>{};
  final Map<int, EmployeeContractReminderPage> remindersByCall =
      <int, EmployeeContractReminderPage>{};
  final Map<int, AppFailure> reminderFailuresByCall = <int, AppFailure>{};

  final recognitionCalls = <({String userId, String uploadReceipt})>[];
  Future<EmployeeContractRecognition> Function()? onRecognize;

  @override
  Future<EmployeeContractRecognition> recognizeContract({
    required String userId,
    required String uploadReceipt,
  }) async {
    recognitionCalls.add((userId: userId, uploadReceipt: uploadReceipt));
    final recognize = onRecognize;
    return recognize == null
        ? const EmployeeContractRecognition()
        : await recognize();
  }

  int listCallCount = 0;
  int loadCallCount = 0;
  int uploadCallCount = 0;
  int recognitionCallCount = 0;
  int createCallCount = 0;
  int disableCallCount = 0;
  int downloadCallCount = 0;
  int remindersCallCount = 0;

  final List<String> createdUserIds = <String>[];
  final List<EmployeeContractDraft> createdDrafts = <EmployeeContractDraft>[];
  final List<List<String>> remindersUserIds = <List<String>>[];
  final List<String> disabledContractIds = <String>[];
  final List<String> downloadedContractIds = <String>[];
  final List<String> loadedContractIds = <String>[];

  @override
  Future<EmployeeContractPage> listContracts({
    required String userId,
    required int page,
    required int size,
  }) async {
    listCallCount += 1;
    final gate = listGate;
    if (gate != null) {
      await gate.future;
    }
    if (nextListFailure != null) throw nextListFailure!;
    if (listFailsForUserIds.contains(userId)) {
      throw AppFailure.server(message: '替身拒绝员工 $userId 的列表。');
    }
    final result = pages[page];
    if (result == null) {
      throw AppFailure.server(message: '替身未配置第 $page 页。');
    }
    return result;
  }

  @override
  Future<EmployeeContract> loadContract({
    required String userId,
    required String contractId,
  }) async {
    loadCallCount += 1;
    loadedContractIds.add(contractId);
    final gate = loadGate;
    if (gate != null) {
      await gate.future;
    }
    if (nextLoadFailure != null) throw nextLoadFailure!;
    final id = int.tryParse(contractId);
    final contract = id == null ? null : contracts[id];
    if (contract == null) {
      throw AppFailure.notFound(message: '替身没有合同 $contractId。');
    }
    return contract;
  }

  @override
  Future<EmployeeContractUploadReceipt> uploadOnboardingAttachment({
    required String fileName,
    required List<int> bytes,
  }) => _upload(fileName, bytes);

  @override
  Future<EmployeeContractRecognition> recognizeOnboardingContract({
    required String uploadReceipt,
  }) async {
    recognitionCallCount += 1;
    recognizedOnboardingReceipts.add(uploadReceipt);
    final gate = recognitionGate;
    if (gate != null) {
      await gate.future;
    }
    if (nextRecognitionFailure != null) throw nextRecognitionFailure!;
    return recognition;
  }

  /// 既有员工识别端口（基础变更）共用同一识别脚本。
  Future<EmployeeContractRecognition> recognizeContract({
    required String userId,
    required String uploadReceipt,
  }) => recognizeOnboardingContract(uploadReceipt: uploadReceipt);

  @override
  Future<EmployeeContractUploadReceipt> uploadAttachment({
    required String userId,
    required String fileName,
    required List<int> bytes,
  }) => _upload(fileName, bytes);

  Future<EmployeeContractUploadReceipt> _upload(
    String fileName,
    List<int> bytes,
  ) async {
    uploadCallCount += 1;
    final gate = uploadGate;
    if (gate != null) {
      await gate.future;
    }
    if (nextUploadFailure != null) throw nextUploadFailure!;
    final receipt = receipts[fileName];
    if (receipt == null) {
      throw AppFailure.server(message: '替身未配置文件 $fileName 的上传。');
    }
    return receipt;
  }

  @override
  Future<EmployeeContract> createContract({
    required String userId,
    required EmployeeContractDraft draft,
  }) async {
    createCallCount += 1;
    createdUserIds.add(userId);
    createdDrafts.add(draft);
    if (nextCreateFailure != null) throw nextCreateFailure!;
    final created = createdContract;
    if (created == null) {
      throw AppFailure.server(message: '替身未配置创建结果。');
    }
    return created;
  }

  @override
  Future<EmployeeContractDisableResult> disableContract({
    required String userId,
    required String contractId,
  }) async {
    disableCallCount += 1;
    disabledContractIds.add(contractId);
    if (nextDisableFailure != null) throw nextDisableFailure!;
    final id = int.tryParse(contractId);
    if (id == null || !contracts.containsKey(id)) {
      throw AppFailure.notFound(message: '替身没有合同 $contractId。');
    }
    return EmployeeContractDisableResult(
      contractId: id,
      disabledAt: disabledAt,
    );
  }

  @override
  Future<EmployeeContractAttachment> downloadAttachment({
    required String userId,
    required String contractId,
  }) async {
    downloadCallCount += 1;
    downloadedContractIds.add(contractId);
    final gate = downloadGate;
    if (gate != null) await gate.future;
    if (nextDownloadFailure != null) throw nextDownloadFailure!;
    final id = int.tryParse(contractId);
    final attachment = id == null ? null : attachments[id];
    if (attachment == null) {
      throw AppFailure.notFound(message: '替身没有附件 $contractId。');
    }
    return attachment;
  }

  @override
  Future<EmployeeContractReminderPage> queryExpiryReminders({
    required List<String> userIds,
  }) async {
    remindersCallCount += 1;
    remindersUserIds.add(userIds);
    final gate = remindersGatesByCall[remindersCallCount] ?? remindersGate;
    if (gate != null) {
      await gate.future;
    }
    final failure =
        reminderFailuresByCall[remindersCallCount] ?? nextRemindersFailure;
    if (failure != null) throw failure;
    final page = remindersByCall[remindersCallCount] ?? reminders;
    if (page == null) {
      throw AppFailure.server(message: '替身未配置提醒结果。');
    }
    // 与服务端一致：只返回本批请求 id 的提醒，不回传无关员工的结果。
    final requested = <String>{for (final id in userIds) id.trim()};
    return EmployeeContractReminderPage(
      asOfDate: page.asOfDate,
      items: <EmployeeContractReminder>[
        for (final item in page.items)
          if (requested.contains('${item.userId}')) item,
      ],
    );
  }
}

/// 构造测试用合同事实。
EmployeeContract contractFixture({
  required int contractId,
  int userId = 1,
  String contractNo = 'HT-001',
  EmployeeContractStatus status = EmployeeContractStatus.active,
  DateTime? startsOn,
  DateTime? endsOn,
  String salary = '12000.00',
  String attachmentName = 'contract-1.pdf',
}) => EmployeeContract(
  contractId: contractId,
  userId: userId,
  contractNo: contractNo,
  termType: endsOn == null
      ? EmployeeContractTermType.indefinite
      : EmployeeContractTermType.fixed,
  signedOn: startsOn ?? DateTime(2026, 1, 1),
  startsOn: startsOn ?? DateTime(2026, 1, 1),
  endsOn: endsOn,
  salary: salary,
  disabledAt: status == EmployeeContractStatus.disabled
      ? DateTime(2026, 6, 1)
      : null,
  status: status,
  attachmentName: attachmentName,
);

/// 构造测试用一页合同。
EmployeeContractPage pageFixture({
  required List<EmployeeContract> items,
  required int page,
  int total = 1,
  int? defaultContractId,
}) => EmployeeContractPage(
  items: items,
  page: page,
  size: 20,
  total: total,
  defaultContractId: defaultContractId,
  asOfDate: DateTime(2026, 6, 1),
);
