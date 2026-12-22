import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/ui/paper_feedback.dart';
import 'employee_contract_models.dart';
import 'employee_contract_repository.dart';

/// 合同右栏的展示模式。
enum EmployeeContractPaneMode { list, create }

enum EmployeeContractRecognitionPhase { idle, recognizing, succeeded, failed }

/// 与员工草稿同寿命。更换附件只重置识别，保留人工修改。
class _DraftRecognition {
  final edits = <EmployeeContractField>{};
  EmployeeContractRecognition? result;
  EmployeeContractRecognitionPhase phase =
      EmployeeContractRecognitionPhase.idle;
  String? error;

  void reset() {
    result = null;
    phase = EmployeeContractRecognitionPhase.idle;
    error = null;
  }

  void fail(String message) {
    result = null;
    phase = EmployeeContractRecognitionPhase.failed;
    error = message;
  }
}

/// 附件上传/选择的 UI 状态。
enum EmployeeContractAttachmentPhase {
  empty,
  selected,
  uploading,
  uploaded,
  failed,
}

/// 已选择的本地文件事实；只在提交前保留，不进入已创建合同。
@immutable
class EmployeeContractSelectedFile {
  const EmployeeContractSelectedFile({
    required this.fileName,
    required this.bytes,
    required this.size,
  });

  final String fileName;
  final List<int> bytes;
  final int size;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is EmployeeContractSelectedFile &&
          other.fileName == fileName &&
          employeeContractListEquals(other.bytes, bytes);

  @override
  int get hashCode => Object.hash(fileName, Object.hashAll(bytes));
}

/// 员工合同窗格状态与动作的唯一协调点。
///
/// 控制器负责用户切换代数、列表分页、跨页默认合同、上传代数、创建防重与
/// 停用/下载/提醒失效。它不重算服务端派生状态，也不把空结果当作失败缓解。
class EmployeeContractController extends ChangeNotifier {
  EmployeeContractController({
    required this.repository,
    this.pageSize = defaultPageSize,
  });

  static const int defaultPageSize = 20;

  static const int maxContractNoCodePoints = 64;
  static const int maxAttachmentBytes = 20 * 1024 * 1024;

  final EmployeeContractRepository repository;
  final int pageSize;

  String? _userId;
  EmployeeContractPaneMode _mode = EmployeeContractPaneMode.list;
  AsyncPhase _phase = AsyncPhase.loading;
  AppFailure? _failure;

  EmployeeContractPage? _page;
  int _pageNo = 0;
  int _total = 0;
  bool _isLoadingMore = false;
  bool _listRefreshing = false;
  EmployeeContract? _selectedContract;
  int? _selectedContractId;
  bool _isLoadingSelected = false;

  EmployeeContractDraft _draft = EmployeeContractDraft.empty();
  final Map<String, EmployeeContractDraft> _draftsByUserId =
      <String, EmployeeContractDraft>{};
  final Map<String, EmployeeContractDraft> _defaultDraftsByUserId =
      <String, EmployeeContractDraft>{};
  final Map<String, EmployeeContractSelectedFile?> _filesByUserId =
      <String, EmployeeContractSelectedFile?>{};
  final Map<String, EmployeeContractUploadReceipt?> _receiptsByUserId =
      <String, EmployeeContractUploadReceipt?>{};
  final Map<String, EmployeeContractAttachmentPhase> _attachmentPhasesByUserId =
      <String, EmployeeContractAttachmentPhase>{};
  final Map<String, String?> _attachmentErrorsByUserId = <String, String?>{};
  Map<EmployeeContractField, String> _fieldErrors =
      const <EmployeeContractField, String>{};
  String? _formMessage;
  bool _isSubmitting = false;
  bool _isDisabling = false;
  bool _isDownloading = false;
  String? _actionMessage;
  AppFailure? _downloadFailure;
  AppFailure? _disableFailure;

  EmployeeContractSelectedFile? _selectedFile;
  EmployeeContractUploadReceipt? _receipt;
  EmployeeContractAttachmentPhase _attachmentPhase =
      EmployeeContractAttachmentPhase.empty;
  String? _attachmentError;
  final _recognitionsByUserId = <String, _DraftRecognition>{};
  _DraftRecognition _currentRecognition = _DraftRecognition();
  int _recognitionEpoch = 0;

  EmployeeContractRecognition? get recognition => _currentRecognition.result;
  EmployeeContractRecognitionPhase get recognitionPhase =>
      _currentRecognition.phase;
  String? get recognitionError => _currentRecognition.error;

  int _fileEpoch = 0;
  int _uploadEpoch = 0;
  int _userEpoch = 0;
  int _selectEpoch = 0;
  bool _disposed = false;

  /// 当前员工 id；未进入时为空。
  String? get userId => _userId;

  /// 合同窗格当前模式。
  EmployeeContractPaneMode get mode => _mode;

  /// 列表/详情读取阶段；空表与失败严格分开。
  AsyncPhase get phase => _phase;

  /// 最近一次读取失败。
  AppFailure? get failure => _failure;

  String? get errorMessage => _failure?.userMessage;

  EmployeeContractPage? get page => _page;

  List<EmployeeContract> get history =>
      _page?.items ?? const <EmployeeContract>[];

  int get total => _total;

  bool get hasMore => _page?.hasMore ?? false;

  bool get isLoadingMore => _isLoadingMore;

  /// 已有内容且正在刷新：轻量提示用，不遮挡旧数据。
  bool get isRefreshing => _listRefreshing;

  bool get isLoadingSelected => _isLoadingSelected;

  EmployeeContract? get selectedContract => _selectedContract;

  int? get selectedContractId => _selectedContractId;

  EmployeeContractPaneMode get paneMode => _mode;

  EmployeeContractDraft get draft => _draft;

  Map<EmployeeContractField, String> get fieldErrors =>
      Map<EmployeeContractField, String>.unmodifiable(_fieldErrors);

  String? get formMessage => _formMessage;

  String? get actionMessage => _actionMessage;

  AppFailure? get downloadFailure => _downloadFailure;

  AppFailure? get disableFailure => _disableFailure;

  bool get isSubmitting => _isSubmitting;

  bool get isDisabling => _isDisabling;

  bool get isDownloading => _isDownloading;

  EmployeeContractSelectedFile? get selectedFile => _selectedFile;

  EmployeeContractUploadReceipt? get receipt => _receipt;

  EmployeeContractAttachmentPhase get attachmentPhase => _attachmentPhase;

  String? get attachmentError => _attachmentError;

  bool get hasUnsavedDraft =>
      (!_draft.isBlank && _draft != _defaultDraftsByUserId[_userId]) ||
      _selectedFile != null;

  /// 已上传凭据是否已过有效期；过期后提交前必须重传同一文件。
  bool get isReceiptExpired {
    final receipt = _receipt;
    return receipt != null && receipt.expiresAt.isBefore(DateTime.now());
  }

  bool get canSubmit =>
      !_isSubmitting &&
      _attachmentPhase == EmployeeContractAttachmentPhase.uploaded &&
      !isReceiptExpired &&
      validateDraft(_draft).isEmpty;

  bool get canDisable =>
      _selectedContract != null &&
      !_isLoadingSelected &&
      !_isDisabling &&
      _selectedContract!.contractId == _selectedContractId &&
      !_selectedContract!.isDisabled;

  bool get canDownload =>
      _selectedContract != null &&
      !_isLoadingSelected &&
      !_isDownloading &&
      _selectedContract!.contractId == _selectedContractId;

  /// 加载指定员工的合同。旧员工请求代数失效；已存在的草稿按 userId 保留。
  Future<void> load(String userId) async {
    if (_userId != userId) {
      if (_userId != null) {
        // 离开后旧请求会被丢弃，返回时可用原凭据重试。
        if (recognitionPhase == EmployeeContractRecognitionPhase.recognizing) {
          _currentRecognition.fail('识别已中断，请重新识别。');
        }
        _recognitionsByUserId[_userId!] = _currentRecognition;
        _draftsByUserId[_userId!] = _draft;
        _filesByUserId[_userId!] = _selectedFile;
        _receiptsByUserId[_userId!] = _receipt;
        if (_attachmentPhase == EmployeeContractAttachmentPhase.uploading) {
          _attachmentPhase = EmployeeContractAttachmentPhase.failed;
          _attachmentError = '上传已中断，请重传附件。';
        }
        _attachmentPhasesByUserId[_userId!] = _attachmentPhase;
        _attachmentErrorsByUserId[_userId!] = _attachmentError;
      }
      _recognitionEpoch++;
      _currentRecognition =
          _recognitionsByUserId.remove(userId) ?? _DraftRecognition();
      _userId = userId;
      _userEpoch += 1;
      _mode = EmployeeContractPaneMode.list;
      _draft = _draftsByUserId[userId] ?? EmployeeContractDraft.empty();
      _selectedFile = _filesByUserId[userId];
      _receipt = _receiptsByUserId[userId];
      _attachmentPhase =
          _attachmentPhasesByUserId[userId] ??
          EmployeeContractAttachmentPhase.empty;
      _attachmentError = _attachmentErrorsByUserId[userId];
      _fileEpoch += 1;
      _uploadEpoch += 1;
      _page = null;
      _pageNo = 0;
      _total = 0;
      _selectedContract = null;
      _selectedContractId = null;
      _fieldErrors = const <EmployeeContractField, String>{};
      _formMessage = null;
      _actionMessage = null;
      _downloadFailure = null;
      _disableFailure = null;
      _isSubmitting = false;
      _isDisabling = false;
      _isDownloading = false;
      _phase = AsyncPhase.loading;
      _failure = null;
      _uploadEpoch += 1;
      _fileEpoch += 1;
      _notify();
    }
    await _loadPage(pageNo: 0, refresh: true);
  }

  /// 列表失败重试。
  Future<void> retry() async {
    final String? userId = _userId;
    if (userId == null) return;
    await _loadPage(pageNo: _pageNo, refresh: true);
  }

  /// 追加下一页历史。
  Future<void> loadMore() async {
    final String? userId = _userId;
    if (userId == null || !hasMore || _isLoadingMore) return;
    await _loadPage(pageNo: _pageNo + 1);
  }

  /// 选择历史合同；只改上方展示，不改全局默认合同。
  ///
  /// 每次选择都携带独立代数：快速连续选择时，先发请求的迟到响应不得覆盖
  /// 后选记录；详情响应与当前所选 id 不一致时直接丢弃。
  Future<void> selectContract(int contractId) async {
    final String? userId = _userId;
    if (userId == null) return;
    _selectEpoch += 1;
    final int selectEpoch = _selectEpoch;
    _selectedContractId = contractId;
    _selectedContract = null;
    _isLoadingSelected = true;
    _failure = null;
    _downloadFailure = null;
    _disableFailure = null;
    _notify();
    final int epoch = _userEpoch;
    try {
      final contract = await repository.loadContract(
        userId: userId,
        contractId: '$contractId',
      );
      if (epoch != _userEpoch || _disposed) return;
      if (selectEpoch != _selectEpoch) return;
      if (contract.userId != _intId(userId)) return;
      if (_selectedContractId != contract.contractId) return;
      _selectedContract = contract;
      _phase = AsyncPhase.ready;
    } on AppFailure catch (failure) {
      if (epoch != _userEpoch || _disposed || selectEpoch != _selectEpoch) {
        return;
      }
      _failure = failure;
      if (_isPermissionRevoked(failure)) _revokeContractContent();
    } on Object {
      if (epoch != _userEpoch || _disposed || selectEpoch != _selectEpoch) {
        return;
      }
      _failure = AppFailure.server(message: '合同详情读取失败。');
    } finally {
      if (epoch == _userEpoch && !_disposed && selectEpoch == _selectEpoch) {
        _isLoadingSelected = false;
        _notify();
      }
    }
  }

  /// 进入新建模式；草稿保留，历史表仍可见。
  void startCreate() {
    if (_userId == null) return;
    if (_draft.isBlank) {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final anniversary = DateTime(today.year + 1, today.month, today.day);
      final stamp = now.microsecondsSinceEpoch.toRadixString(36).toUpperCase();
      _draft = EmployeeContractDraft(
        contractNo: 'HT-${_userId!}-$stamp',
        termType: EmployeeContractTermType.fixed,
        signedOn: today,
        startsOn: today,
        endsOn: anniversary.subtract(const Duration(days: 1)),
      );
      _defaultDraftsByUserId[_userId!] = _draft;
    }
    _mode = EmployeeContractPaneMode.create;
    _fieldErrors = const <EmployeeContractField, String>{};
    _formMessage = null;
    _actionMessage = null;
    _downloadFailure = null;
    _disableFailure = null;
    _notify();
  }

  /// 返回资料视图；合同控制器不改变当前员工。
  void backToDetail() {
    if (_userId == null) return;
    _mode = EmployeeContractPaneMode.list;
    _fieldErrors = const <EmployeeContractField, String>{};
    _formMessage = null;
    _notify();
  }

  /// 更新合同编号。
  void updateContractNo(String value) {
    _currentRecognition.edits.add(EmployeeContractField.contractNo);
    _draft = EmployeeContractDraft(
      contractNo: value,
      termType: _draft.termType,
      signedOn: _draft.signedOn,
      startsOn: _draft.startsOn,
      endsOn: _draft.endsOn,
      salary: _draft.salary,
      uploadReceipt: _draft.uploadReceipt,
    );
    _notify();
  }

  /// 更新期限类型；无固定期限清除结束日期。
  void updateTermType(EmployeeContractTermType? value) {
    _currentRecognition.edits.add(EmployeeContractField.termType);
    final start = _draft.startsOn;
    final suggestedEnd = start == null
        ? null
        : DateTime(
            start.year + 1,
            start.month,
            start.day,
          ).subtract(const Duration(days: 1));
    _draft = EmployeeContractDraft(
      contractNo: _draft.contractNo,
      termType: value,
      signedOn: _draft.signedOn,
      startsOn: _draft.startsOn,
      endsOn: value == EmployeeContractTermType.indefinite
          ? null
          : _draft.endsOn ?? suggestedEnd,
      salary: _draft.salary,
      uploadReceipt: _draft.uploadReceipt,
    );
    _notify();
  }

  void updateSignedOn(DateTime? value) {
    _currentRecognition.edits.add(EmployeeContractField.signedOn);
    _draft = EmployeeContractDraft(
      contractNo: _draft.contractNo,
      termType: _draft.termType,
      signedOn: value,
      startsOn: _draft.startsOn,
      endsOn: _draft.endsOn,
      salary: _draft.salary,
      uploadReceipt: _draft.uploadReceipt,
    );
    _notify();
  }

  void updateStartsOn(DateTime? value) {
    _currentRecognition.edits.add(EmployeeContractField.startsOn);
    _draft = EmployeeContractDraft(
      contractNo: _draft.contractNo,
      termType: _draft.termType,
      signedOn: _draft.signedOn,
      startsOn: value,
      endsOn: _draft.endsOn,
      salary: _draft.salary,
      uploadReceipt: _draft.uploadReceipt,
    );
    _notify();
  }

  void updateEndsOn(DateTime? value) {
    _currentRecognition.edits.add(EmployeeContractField.endsOn);
    _draft = EmployeeContractDraft(
      contractNo: _draft.contractNo,
      termType: _draft.termType,
      signedOn: _draft.signedOn,
      startsOn: _draft.startsOn,
      endsOn: value,
      salary: _draft.salary,
      uploadReceipt: _draft.uploadReceipt,
    );
    _notify();
  }

  /// 更新月薪；人工编辑受保护，提交前按与服务端一致的正两位十进制规则校验。
  void updateSalary(String value) {
    _currentRecognition.edits.add(EmployeeContractField.salary);
    _draft = _draft.copyWith(salary: value);
    final error = _salaryError(value);
    _fieldErrors = {..._fieldErrors}..remove(EmployeeContractField.salary);
    if (error != null) _fieldErrors[EmployeeContractField.salary] = error;
    _notify();
  }

  String? _salaryError(String salary) => normalizeContractSalary(salary) == null
      ? '月薪必须大于 0，最多 16 位整数和 2 位小数。'
      : null;

  /// 选择并预检 PDF；通过后才允许上传。
  Future<void> selectFile({
    required String fileName,
    required List<int> bytes,
  }) async {
    final String? userId = _userId;
    if (userId == null) return;
    _resetRecognition();
    final int epoch = ++_fileEpoch;
    final error = validateFile(fileName: fileName, bytes: bytes);
    _selectedFile = error == null
        ? EmployeeContractSelectedFile(
            fileName: fileName,
            bytes: List<int>.unmodifiable(bytes),
            size: bytes.length,
          )
        : null;
    _receipt = null;
    _attachmentError = error;
    _attachmentPhase = error == null
        ? EmployeeContractAttachmentPhase.selected
        : EmployeeContractAttachmentPhase.failed;
    _draft = _draft.copyWith(clearReceipt: true);
    _fieldErrors = {..._fieldErrors, EmployeeContractField.attachment: ?error};
    _notify();
    if (error == null) {
      await _uploadSelected(epoch: epoch);
    }
  }

  /// 上传失败后用同一文件重试；不重新选文件也能恢复。
  Future<void> retryUpload() async {
    final String? userId = _userId;
    if (userId == null || _selectedFile == null) return;
    if (_isSubmitting ||
        _attachmentPhase == EmployeeContractAttachmentPhase.uploading) {
      return;
    }
    _receipt = null;
    _draft = _draft.copyWith(clearReceipt: true);
    _resetRecognition();
    final int epoch = ++_fileEpoch;
    _attachmentPhase = EmployeeContractAttachmentPhase.uploading;
    _attachmentError = null;
    _notify();
    await _uploadSelected(epoch: epoch);
  }

  /// 丢弃本地文件与凭据；已提交合同不受影响。
  void clearFile() {
    _resetRecognition();
    _fileEpoch += 1;
    _uploadEpoch += 1;
    _selectedFile = null;
    _receipt = null;
    _attachmentPhase = EmployeeContractAttachmentPhase.empty;
    _attachmentError = null;
    _draft = _draft.copyWith(clearReceipt: true);
    _fieldErrors = <EmployeeContractField, String>{
      for (final entry in _fieldErrors.entries)
        if (entry.key != EmployeeContractField.attachment)
          entry.key: entry.value,
    };
    _notify();
  }

  /// 提交新合同；成功后清空草稿、刷新历史并选中新合同。
  ///
  /// 附件凭据已过有效期时不发起创建：回到可重传状态，提示对同一文件重传，
  /// 其它输入保持不变；最终有效性仍由 A 复核。
  Future<bool> submit() async {
    final String? userId = _userId;
    if (userId == null || _isSubmitting) return false;
    if (_receipt != null && isReceiptExpired) {
      _isSubmitting = false;
      _enterExpiredReupload();
      _fieldErrors = {
        ...validateDraft(_draft),
        EmployeeContractField.attachment: _attachmentError!,
      };
      _formMessage = null;
      _notify();
      return false;
    }
    final errors = validateDraft(_draft);
    if (errors.isNotEmpty || _receipt == null) {
      _fieldErrors = errors;
      if (_receipt == null) {
        _fieldErrors = {
          ...errors,
          EmployeeContractField.attachment:
              _attachmentError ?? '请先成功上传 PDF 附件。',
        };
      }
      _formMessage = '请先完成必填字段并成功上传附件。';
      _notify();
      return false;
    }
    _isSubmitting = true;
    _formMessage = null;
    _fieldErrors = const <EmployeeContractField, String>{};
    _notify();
    final int userEpoch = _userEpoch;
    final String receipt = _receipt!.receipt;
    try {
      final created = await repository.createContract(
        userId: userId,
        draft: _draft.copyWith(
          uploadReceipt: receipt,
          salary: normalizeContractSalary(_draft.salary),
        ),
      );
      if (userEpoch != _userEpoch || _disposed) return false;
      // 成功也必须复位提交门槛：同一员工可以继续创建下一份合同。
      _isSubmitting = false;
      _mode = EmployeeContractPaneMode.list;
      _draft = EmployeeContractDraft.empty();
      _selectedFile = null;
      _receipt = null;
      _attachmentPhase = EmployeeContractAttachmentPhase.empty;
      _attachmentError = null;
      _fileEpoch += 1;
      _uploadEpoch += 1;
      _forgetRecognition(userId);
      _draftsByUserId.remove(userId);
      _defaultDraftsByUserId.remove(userId);
      _filesByUserId.remove(userId);
      _receiptsByUserId.remove(userId);
      _attachmentPhasesByUserId.remove(userId);
      _attachmentErrorsByUserId.remove(userId);
      _actionMessage = '合同已创建。';
      await _loadPage(pageNo: 0, refresh: true);
      await selectContract(created.contractId);
      return true;
    } on AppFailure catch (failure) {
      if (userEpoch != _userEpoch || _disposed) return false;
      // 服务端先于本地时钟判定过期（A 以 uploadReceipt 字段错误返回）：
      // 进入与本地过期一致的重传流程，不继续使用旧 receipt。
      if (_isReceiptExpiredRejection(failure)) {
        _isSubmitting = false;
        _enterExpiredReupload();
        _fieldErrors = {
          ...validateDraft(_draft),
          EmployeeContractField.attachment: _attachmentError!,
        };
        _formMessage = null;
        _notify();
        return false;
      }
      _isSubmitting = false;
      _formMessage = failure.userMessage;
      _fieldErrors = _fieldErrorsFromFailure(failure);
      if (_isPermissionRevoked(failure)) {
        _revokeContractContent();
      } else if (failure.kind == FailureKind.conflict) {
        unawaited(_loadPage(pageNo: 0, refresh: true));
      }
      _notify();
      return false;
    } on Object {
      if (userEpoch != _userEpoch || _disposed) return false;
      _isSubmitting = false;
      _formMessage = '提交结果暂时无法确认，请勿重新上传，可使用同一凭据重试。';
      _notify();
      return false;
    }
  }

  /// 用同一 receipt 和字段重试；避免结果不明时创建第二份合同。
  Future<bool> retrySubmit() => submit();

  /// 停用当前选中合同；A 只返回停用结果，完整事实按同 id 重读。
  ///
  /// 详情仍在加载或与所选 id 不一致时阻断写动作，避免停用错记录。
  Future<bool> disableSelected() async {
    final String? userId = _userId;
    final int? contractId = _selectedContractId;
    if (userId == null || contractId == null || _isDisabling) return false;
    // 上方展示与所选 id 不一致（详情加载中或响应未回）时禁止停用。
    if (_isLoadingSelected || _selectedContract?.contractId != contractId) {
      return false;
    }
    _isDisabling = true;
    _disableFailure = null;
    _actionMessage = null;
    _notify();
    final int epoch = _userEpoch;
    try {
      final result = await repository.disableContract(
        userId: userId,
        contractId: '$contractId',
      );
      if (epoch != _userEpoch || _disposed) return false;
      // 成功即复位：随后选择其他合同仍可停用。
      _isDisabling = false;
      _actionMessage = '合同已停用。';
      // 按同一合同 id 重读真实详情，再刷新历史（选中保留本合同）。
      try {
        final contract = await repository.loadContract(
          userId: userId,
          contractId: '${result.contractId}',
        );
        if (epoch != _userEpoch || _disposed) return false;
        if (_selectedContractId == contract.contractId) {
          _selectedContract = contract;
        }
      } on AppFailure {
        // 重读失败不推翻已成功的停用；历史刷新会带来服务端最新状态。
      } on Object {
        // 同上：停用事实已成立，解析失败不改变成功结果。
      }
      await _loadPage(pageNo: 0, refresh: true);
      return true;
    } on AppFailure catch (failure) {
      if (epoch == _userEpoch && !_disposed) {
        _isDisabling = false;
        _disableFailure = failure;
        if (_isPermissionRevoked(failure)) _revokeContractContent();
        _notify();
      }
      return false;
    } on Object {
      if (epoch == _userEpoch && !_disposed) {
        _isDisabling = false;
        _disableFailure = AppFailure.server(message: '合同停用失败。');
        _notify();
      }
      return false;
    }
  }

  /// 下载当前选中合同的附件；失败不导向公开地址。
  ///
  /// 成功返回受控附件事实，由宿主把文件交给浏览器下载；控制器只负责
  /// 读取、校验与失败呈现。
  Future<EmployeeContractAttachment?> downloadSelected() async {
    final String? userId = _userId;
    final int? contractId = _selectedContractId;
    if (userId == null || contractId == null || _isDownloading) return null;
    if (_isLoadingSelected || _selectedContract?.contractId != contractId) {
      return null;
    }
    _isDownloading = true;
    _downloadFailure = null;
    _actionMessage = null;
    _notify();
    final int epoch = _userEpoch;
    try {
      final attachment = await repository.downloadAttachment(
        userId: userId,
        contractId: '$contractId',
      );
      if (epoch != _userEpoch || _disposed) return null;
      if (attachment.contractId != contractId) {
        throw AppFailure.malformedResponse(message: '下载结果与所选合同不一致。');
      }
      _actionMessage = '附件已读取。';
      return attachment;
    } on AppFailure catch (failure) {
      if (epoch == _userEpoch && !_disposed) {
        _downloadFailure = failure;
        if (_isPermissionRevoked(failure)) _revokeContractContent();
        _notify();
      }
      return null;
    } on Object {
      if (epoch == _userEpoch && !_disposed) {
        _downloadFailure = AppFailure.server(message: '附件下载失败。');
        _notify();
      }
      return null;
    } finally {
      if (epoch == _userEpoch && !_disposed) {
        _isDownloading = false;
        _notify();
      }
    }
  }

  /// 为同页预览读取当前选中合同的受控附件字节。
  ///
  /// 与 [downloadSelected] 同级职责但状态完全独立：不触碰 [_isDownloading]、
  /// [_downloadFailure]、[_actionMessage]，也不交给浏览器保存。请求携带用户与
  /// 所选合同代数，切换员工/合同、失权时丢弃迟到结果；读取失败原样抛给预览窗
  /// 在窗内呈现，权限撤销则收束合同内容由窗格关闭预览。
  Future<List<int>> loadSelectedAttachmentForPreview() async {
    final String? userId = _userId;
    final int? contractId = _selectedContractId;
    if (userId == null || contractId == null) {
      throw AppFailure.validation('请先选择合同。');
    }
    if (_isLoadingSelected || _selectedContract?.contractId != contractId) {
      throw AppFailure.busy(message: '合同详情尚未就绪。');
    }
    final int epoch = _userEpoch;
    final int selectEpoch = _selectEpoch;
    late final EmployeeContractAttachment attachment;
    try {
      attachment = await repository.downloadAttachment(
        userId: userId,
        contractId: '$contractId',
      );
    } on AppFailure catch (failure) {
      if (epoch != _userEpoch || selectEpoch != _selectEpoch || _disposed) {
        throw AppFailure.cancelled(message: '预览目标已变化。');
      }
      // 权限撤销同样收束合同内容；窗格监听通知后由 isCurrent 关闭预览。
      if (_isPermissionRevoked(failure)) {
        _revokeContractContent();
        _notify();
      }
      rethrow;
    }
    if (epoch != _userEpoch ||
        selectEpoch != _selectEpoch ||
        _disposed ||
        _mode == EmployeeContractPaneMode.create) {
      throw AppFailure.cancelled(message: '预览目标已变化。');
    }
    if (attachment.contractId != contractId) {
      throw AppFailure.malformedResponse(message: '附件与所选合同不一致。');
    }
    return attachment.bytes;
  }

  /// 静态校验；不发起创建请求。
  Map<EmployeeContractField, String> validateDraft(
    EmployeeContractDraft draft,
  ) {
    final errors = <EmployeeContractField, String>{};
    final salaryError = _salaryError(draft.salary);
    if (salaryError != null) errors[EmployeeContractField.salary] = salaryError;
    final String contractNo = draft.contractNo.trim();
    if (contractNo.isEmpty) {
      errors[EmployeeContractField.contractNo] = '请填写合同编号。';
    } else if (contractNo.runes.length > maxContractNoCodePoints) {
      errors[EmployeeContractField.contractNo] =
          '合同编号不能超过 $maxContractNoCodePoints 码点。';
    }
    if (draft.termType == null) {
      errors[EmployeeContractField.termType] = '请选择期限类型。';
    }
    if (draft.signedOn == null) {
      errors[EmployeeContractField.signedOn] = '请选择签订日期。';
    }
    if (draft.startsOn == null) {
      errors[EmployeeContractField.startsOn] = '请选择开始日期。';
    }
    if (draft.termType == EmployeeContractTermType.fixed) {
      if (draft.endsOn == null) {
        errors[EmployeeContractField.endsOn] = '固定期限请选择结束日期。';
      } else if (draft.startsOn != null &&
          _dateOnly(draft.endsOn!).isBefore(_dateOnly(draft.startsOn!))) {
        errors[EmployeeContractField.endsOn] = '结束日期不能早于开始日期。';
      }
    } else if (draft.termType == EmployeeContractTermType.indefinite &&
        draft.endsOn != null) {
      errors[EmployeeContractField.endsOn] = '无固定期限不填写结束日期。';
    }
    return errors;
  }

  /// 前置 PDF 校验：扩展名、文件头与 20 MiB。A 最终按真实字节解析。
  String? validateFile({required String fileName, required List<int> bytes}) {
    final String name = fileName.trim().toLowerCase();
    if (!name.endsWith('.pdf')) {
      return '只支持 PDF 文件。';
    }
    if (bytes.isEmpty) return '请选择非空 PDF 文件。';
    if (bytes.length > maxAttachmentBytes) {
      return 'PDF 不能超过 20 MiB。';
    }
    final bool pdfHeader =
        bytes.length >= 5 &&
        bytes[0] == 0x25 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x44 &&
        bytes[3] == 0x46 &&
        bytes[4] == 0x2d;
    if (!pdfHeader) {
      return '文件不是有效的 PDF。';
    }
    return null;
  }

  void clearActionMessage() {
    _actionMessage = null;
    _notify();
  }

  /// 宿主无法把附件交给浏览器时如实呈现，不伪造下载成功。
  void reportDownloadNotDelivered() {
    _actionMessage = '当前环境无法保存附件，请更换浏览器后重试。';
    _notify();
  }

  void clearFormMessage() {
    _formMessage = null;
    _notify();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  Future<void> _loadPage({required int pageNo, bool refresh = false}) async {
    final String? userId = _userId;
    if (userId == null) return;
    if (refresh) {
      _listRefreshing = true;
      _phase = _page == null ? AsyncPhase.loading : AsyncPhase.ready;
      _failure = null;
      _notify();
    } else {
      _isLoadingMore = true;
      _notify();
    }
    final int epoch = _userEpoch;
    try {
      final result = await repository.listContracts(
        userId: userId,
        page: pageNo,
        size: pageSize,
      );
      if (epoch != _userEpoch || _disposed) return;
      _pageNo = pageNo;
      _total = result.total;
      // 首屏/刷新替换整页；翻页追加，不丢已读历史。
      if (refresh || pageNo == 0) {
        _page = result;
      } else {
        final merged = <EmployeeContract>[...?_page?.items, ...result.items];
        _page = EmployeeContractPage(
          items: List<EmployeeContract>.unmodifiable(merged),
          page: result.page,
          size: result.size,
          total: result.total,
          defaultContractId: result.defaultContractId,
          asOfDate: result.asOfDate,
        );
      }
      _phase = (_page?.items.isEmpty ?? true)
          ? AsyncPhase.empty
          : AsyncPhase.ready;
      // 全局默认合同只在尚无选中时应用；刷新不得把用户已选合同重置回默认。
      final int? defaultId = result.defaultContractId;
      if (_selectedContractId != null) {
        // 保留用户当前选择。
      } else if (defaultId != null &&
          result.items.any((item) => item.contractId == defaultId)) {
        _selectedContract = result.items.firstWhere(
          (item) => item.contractId == defaultId,
        );
        _selectedContractId = defaultId;
        _isLoadingSelected = false;
        _notify();
      } else if (defaultId != null) {
        await selectContract(defaultId);
      } else {
        _selectedContract = null;
        _selectedContractId = null;
        _isLoadingSelected = false;
        _notify();
      }
    } on AppFailure catch (failure) {
      if (epoch != _userEpoch || _disposed) return;
      _failure = failure;
      if (_isPermissionRevoked(failure)) {
        _revokeContractContent();
      } else {
        _phase = _page == null ? AsyncPhase.failed : AsyncPhase.ready;
      }
      _notify();
    } on Object {
      if (epoch != _userEpoch || _disposed) return;
      _failure = AppFailure.server(message: '合同列表读取失败。');
      _phase = _page == null ? AsyncPhase.failed : AsyncPhase.ready;
      _notify();
    } finally {
      if (epoch == _userEpoch && !_disposed) {
        _listRefreshing = false;
        _isLoadingMore = false;
        _notify();
      }
    }
  }

  Future<void> _uploadSelected({required int epoch}) async {
    final String? userId = _userId;
    final EmployeeContractSelectedFile? file = _selectedFile;
    if (userId == null || file == null) return;
    _attachmentPhase = EmployeeContractAttachmentPhase.uploading;
    _attachmentError = null;
    _uploadEpoch += 1;
    final int uploadEpoch = _uploadEpoch;
    _notify();
    try {
      final receipt = await repository.uploadAttachment(
        userId: userId,
        fileName: file.fileName,
        bytes: file.bytes,
      );
      if (epoch != _fileEpoch || uploadEpoch != _uploadEpoch || _disposed) {
        return;
      }
      _receipt = receipt;
      _attachmentPhase = EmployeeContractAttachmentPhase.uploaded;
      _attachmentError = null;
      _draft = _draft.copyWith(uploadReceipt: receipt.receipt);
      _fieldErrors = {..._fieldErrors}
        ..remove(EmployeeContractField.attachment);
      _notify();
      if (epoch == _fileEpoch &&
          uploadEpoch == _uploadEpoch &&
          !_disposed &&
          !isReceiptExpired) {
        unawaited(_recognizeCurrent());
      }
    } on AppFailure catch (failure) {
      if (epoch != _fileEpoch || uploadEpoch != _uploadEpoch || _disposed) {
        return;
      }
      // 上传被服务端判定失权时同样收束合同状态：清列表、选中、草稿与凭据。
      if (_isPermissionRevoked(failure)) {
        _revokeContractContent();
        _notify();
        return;
      }
      _receipt = null;
      _attachmentPhase = EmployeeContractAttachmentPhase.failed;
      _attachmentError = failure.userMessage;
      _fieldErrors = {
        ..._fieldErrors,
        EmployeeContractField.attachment: failure.userMessage,
      };
      _notify();
    } on Object {
      if (epoch != _fileEpoch || uploadEpoch != _uploadEpoch || _disposed) {
        return;
      }
      _receipt = null;
      _attachmentPhase = EmployeeContractAttachmentPhase.failed;
      _attachmentError = '附件上传失败，请重试。';
      _fieldErrors = {
        ..._fieldErrors,
        EmployeeContractField.attachment: _attachmentError!,
      };
      _notify();
    }
  }

  void _resetRecognition() {
    _recognitionEpoch++;
    _currentRecognition.reset();
  }

  Future<void> retryRecognition() async {
    if (_isSubmitting) return;
    await _recognizeCurrent();
  }

  Future<void> _recognizeCurrent() async {
    final userId = _userId;
    final receipt = _receipt;
    if (_disposed ||
        userId == null ||
        receipt == null ||
        recognitionPhase == EmployeeContractRecognitionPhase.recognizing ||
        _attachmentPhase != EmployeeContractAttachmentPhase.uploaded) {
      return;
    }
    if (isReceiptExpired) {
      _enterExpiredReupload();
      _notify();
      return;
    }

    _resetRecognition();
    final epoch = _recognitionEpoch;
    final userEpoch = _userEpoch;
    final fileEpoch = _fileEpoch;
    final uploadEpoch = _uploadEpoch;
    bool current() =>
        !_disposed &&
        userEpoch == _userEpoch &&
        fileEpoch == _fileEpoch &&
        uploadEpoch == _uploadEpoch &&
        epoch == _recognitionEpoch;

    _currentRecognition.phase = EmployeeContractRecognitionPhase.recognizing;
    _notify();
    if (!current()) return;
    try {
      final result = await repository.recognizeContract(
        userId: userId,
        uploadReceipt: receipt.receipt,
      );
      if (!current()) return;
      _currentRecognition.result = result;
      _currentRecognition.phase = EmployeeContractRecognitionPhase.succeeded;
      if (result.hasRecognizableFields) {
        final edits = _currentRecognition.edits;
        _draft = _draft.copyWith(
          startsOn: edits.contains(EmployeeContractField.startsOn)
              ? null
              : result.startsOn,
          endsOn:
              _draft.termType == EmployeeContractTermType.fixed &&
                  !edits.contains(EmployeeContractField.endsOn)
              ? result.endsOn
              : null,
          salary: edits.contains(EmployeeContractField.salary)
              ? null
              : result.salary,
        );
      }
    } on AppFailure catch (failure) {
      if (!current()) return;
      if (_isPermissionRevoked(failure)) {
        _revokeContractContent();
      } else if (_isReceiptExpiredRejection(failure)) {
        _enterExpiredReupload();
      } else {
        _currentRecognition.fail(failure.userMessage);
      }
    } on Object {
      if (!current()) return;
      _currentRecognition.fail('请重试或手工填写。');
    }
    _notify();
  }

  /// 服务端判定的授权失败：失权即收束合同状态，不当普通读取错误重试。
  bool _isPermissionRevoked(AppFailure failure) =>
      failure.kind == FailureKind.forbidden ||
      failure.kind == FailureKind.unauthorized ||
      failure.kind == FailureKind.admissionDenied;

  /// 服务端判定上传凭据过期：A 以 `uploadReceipt` 字段错误返回「上传凭据已过期」。
  bool _isReceiptExpiredRejection(AppFailure failure) =>
      (failure.code ?? '').toUpperCase().contains('EXPIR') ||
      failure.fields['uploadReceipt']?.toString().contains('过期') == true;

  /// 进入过期重传状态：清凭据回到可重传，其它输入保留。
  void _enterExpiredReupload() {
    _receipt = null;
    _attachmentPhase = EmployeeContractAttachmentPhase.failed;
    _attachmentError = '上传凭据已过期，请重新上传同一 PDF 文件。';
    _resetRecognition();
    _currentRecognition.fail(_attachmentError!);
    _draft = _draft.copyWith(clearReceipt: true);
  }

  void _forgetRecognition(String userId) {
    _recognitionEpoch++;
    _currentRecognition = _DraftRecognition();
    _recognitionsByUserId.remove(userId);
  }

  /// 放弃当前员工的完整草稿与附件状态（离开确认中的「放弃」）。
  void discardDraft() {
    final String? userId = _userId;
    if (userId == null) return;
    _draft = EmployeeContractDraft.empty();
    _selectedFile = null;
    _receipt = null;
    _attachmentPhase = EmployeeContractAttachmentPhase.empty;
    _attachmentError = null;
    _fieldErrors = const <EmployeeContractField, String>{};
    _formMessage = null;
    _mode = EmployeeContractPaneMode.list;
    _fileEpoch += 1;
    _uploadEpoch += 1;
    _forgetRecognition(userId);
    _draftsByUserId.remove(userId);
    _defaultDraftsByUserId.remove(userId);
    _filesByUserId.remove(userId);
    _receiptsByUserId.remove(userId);
    _attachmentPhasesByUserId.remove(userId);
    _attachmentErrorsByUserId.remove(userId);
    _notify();
  }

  /// 由提醒请求失权联动调用：清合同内容与在途请求并呈现无权限态。幂等，
  /// 避免与「合同失权 → 清提醒」互相循环通知。
  void revokeContent() {
    if (_phase == AsyncPhase.denied && _draft.isBlank && _receipt == null) {
      return;
    }
    _revokeContractContent();
    _notify();
  }

  /// 失权立即清合同内容与到期数据：清列表、选中、草稿与凭据，丢弃在途
  /// 请求并呈现无权限态；人员基础页不受影响。
  void _revokeContractContent() {
    _userEpoch += 1;
    _selectEpoch += 1;
    _fileEpoch += 1;
    _uploadEpoch += 1;
    _page = null;
    _pageNo = 0;
    _total = 0;
    _selectedContract = null;
    _selectedContractId = null;
    _isLoadingSelected = false;
    _draft = EmployeeContractDraft.empty();
    _selectedFile = null;
    _receipt = null;
    _attachmentPhase = EmployeeContractAttachmentPhase.empty;
    _attachmentError = null;
    _recognitionEpoch++;
    _currentRecognition = _DraftRecognition();
    _recognitionsByUserId.clear();
    _draftsByUserId.clear();
    _defaultDraftsByUserId.clear();
    _filesByUserId.clear();
    _receiptsByUserId.clear();
    _attachmentPhasesByUserId.clear();
    _attachmentErrorsByUserId.clear();
    _fieldErrors = const <EmployeeContractField, String>{};
    _formMessage = null;
    _actionMessage = null;
    _downloadFailure = null;
    _disableFailure = null;
    _isSubmitting = false;
    _isDisabling = false;
    _isDownloading = false;
    _mode = EmployeeContractPaneMode.list;
    _phase = AsyncPhase.denied;
  }

  Map<EmployeeContractField, String> _fieldErrorsFromFailure(
    AppFailure failure,
  ) {
    if (failure.fieldName == null) {
      return const <EmployeeContractField, String>{};
    }
    final map = <EmployeeContractField, String>{};
    for (final entry in failure.fields.entries) {
      final field = switch (entry.key) {
        'contractNo' => EmployeeContractField.contractNo,
        'termType' => EmployeeContractField.termType,
        'signedOn' => EmployeeContractField.signedOn,
        'startsOn' => EmployeeContractField.startsOn,
        'endsOn' => EmployeeContractField.endsOn,
        'salary' => EmployeeContractField.salary,
        'attachmentObjectKey' ||
        'uploadReceipt' => EmployeeContractField.attachment,
        _ => null,
      };
      if (field != null) map[field] = entry.value;
    }
    if (map.isEmpty && failure.fieldName != null) {
      final field = switch (failure.fieldName!) {
        'contractNo' => EmployeeContractField.contractNo,
        'termType' => EmployeeContractField.termType,
        'signedOn' => EmployeeContractField.signedOn,
        'startsOn' => EmployeeContractField.startsOn,
        'endsOn' => EmployeeContractField.endsOn,
        'salary' => EmployeeContractField.salary,
        'attachmentObjectKey' ||
        'uploadReceipt' => EmployeeContractField.attachment,
        _ => null,
      };
      if (field != null) map[field] = failure.userMessage;
    }
    return map;
  }

  int _intId(String raw) {
    final parsed = int.tryParse(raw.trim());
    if (parsed == null || parsed <= 0) {
      throw AppFailure.validation('员工标识不合法。');
    }
    return parsed;
  }

  DateTime _dateOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  void _notify() {
    if (!_disposed) notifyListeners();
  }
}

/// 人员页合同到期提醒的独立控制器；不阻塞人员表。
///
/// 结果按人员 id 缓存：分页增长只请求未查过且不在途的新增去重 id（每批最多
/// 100）；正常页面刷新用第一批作探针重新核对服务端 `asOfDate`，跨业务日即
/// 作废旧天数并为仍显示的员工补齐本日结果，不在客户端重算天数。每次同步有
/// 独立批次代数：旧批响应（成功或失败）不覆盖新批；查询条件/会话变化 [reset]、
/// 写成功 [refreshUser]、失权 [handleRevocation] 都作废旧请求。
enum ContractReminderState { hidden, loading, failed, ready }

class EmployeeContractReminderController extends ChangeNotifier {
  EmployeeContractReminderController({
    required this.repository,
    required this.canManageContracts,
    this.batchSize = 100,
    this.onRevoked,
  });

  final EmployeeContractRepository repository;
  final bool canManageContracts;
  final int batchSize;

  /// 提醒查询被服务端判定失权：通知宿主联动清合同内容、附件入口与草稿。
  /// 仅由查询响应触发；外部 [handleRevocation] 不回调，避免双向循环通知。
  final VoidCallback? onRevoked;

  final Map<String, EmployeeContractReminder> _reminders =
      <String, EmployeeContractReminder>{};
  final Set<String> _queriedIds = <String>{};

  /// 每个批次实际持有的在途 id；释放时只移除本批所有权，不能误删新批同 id。
  final Map<int, Set<String>> _inflightByBatch = <int, Set<String>>{};

  /// 所有批次在途 id 的并集，用于快速去重；所有权仍以 [_inflightByBatch] 为准。
  final Set<String> _inflightIds = <String>{};
  List<String> _visibleIds = const <String>[];
  List<String> _lastIds = const <String>[];
  DateTime? _asOfDate;
  int _batchSeq = 0;
  int _activeBatch = 0;
  bool _loading = false;
  AppFailure? _failure;
  bool _revoked = false;
  bool _disposed = false;

  /// 最近一次响应携带的服务器业务日；null 表示尚未成功查询。
  DateTime? get asOfDate => _asOfDate;

  bool get isLoading => _loading;

  AppFailure? get failure => _failure;

  String? get errorMessage => _failure?.userMessage;

  /// 本会话已因合同域失权收束；幂等联动用。
  bool get isRevoked => _revoked;

  EmployeeContractReminder? reminderFor(String userId) =>
      _reminders[userId.trim()];

  ContractReminderState stateFor(String userId) {
    final key = userId.trim();
    if (!canManageContracts || _revoked || !_visibleIds.contains(key)) {
      return ContractReminderState.hidden;
    }
    if (_queriedIds.contains(key)) return ContractReminderState.ready;
    if (_inflightIds.contains(key) || _failure == null) {
      return ContractReminderState.loading;
    }
    return ContractReminderState.failed;
  }

  static List<String> _normalize(Iterable<String> raw) {
    final seen = <String>{};
    final result = <String>[];
    for (final value in raw) {
      final id = value.trim();
      if (id.isEmpty || !seen.add(id)) continue;
      result.add(id);
    }
    return result;
  }

  /// 页面声明当前仍显示的员工；[verify] 为真时即使全部已查，也用第一批
  /// 作探针重新核对服务端业务日（正常刷新，不启动定时器）。
  Future<void> syncVisible(List<String> userIds, {bool verify = false}) {
    _visibleIds = _normalize(userIds);
    return applyUserIds(_visibleIds, verify: verify);
  }

  /// 查询条件或会话变化：作废全部缓存与在途响应，下次同步全量重查。
  void reset() {
    _invalidate();
    _visibleIds = const <String>[];
    _lastIds = const <String>[];
    _queriedIds.clear();
    _reminders.clear();
    _asOfDate = null;
    _failure = null;
    _revoked = false;
    _notify();
  }

  /// 合同域失权收束（合同请求先失权时由页面调用）：清到期数据，幂等防循环。
  void handleRevocation() {
    if (!canManageContracts || _revoked) return;
    _invalidate();
    _lastIds = const <String>[];
    _queriedIds.clear();
    _reminders.clear();
    _asOfDate = null;
    _failure = AppFailure.forbidden(message: '合同到期信息暂不可用。');
    _revoked = true;
    _notify();
  }

  /// 作废在途批次：旧响应（含失败与旧业务日）不得落地或覆盖新状态。
  void _invalidate() {
    _batchSeq += 1;
    _activeBatch = _batchSeq;
    _inflightByBatch.clear();
    _inflightIds.clear();
    _loading = false;
  }

  /// 同步本批可见员工 id：只请求新增去重且不在途的 id；同批重复同步不重发。
  /// 每个请求带独立批次代数，旧批迟到响应（成功、失败或旧业务日）全部丢弃。
  Future<void> applyUserIds(List<String> userIds, {bool verify = false}) async {
    if (!canManageContracts) return;
    final List<String> ids = _normalize(userIds);
    if (ids.isEmpty) return;
    final List<String> tentative = <String>[
      for (final String id in ids)
        if (!_queriedIds.contains(id) && !_inflightIds.contains(id)) id,
    ];
    // 正常页面刷新没有新增 id 时，用第一批作探针拿服务端最新业务日；
    // 已有请求在途时不另发，保证「每批只请求一次」。
    final bool probe = verify && tentative.isEmpty && _inflightIds.isEmpty;
    if (tentative.isEmpty && !probe) return;

    // 真正的新批次取代旧批：旧批的在途 id 立即交还给当前同步流程。
    // 同一批重复 sync 在上一行已提前返回，不会释放并重复请求自身。
    final int superseded = _activeBatch;
    if (superseded != 0 && _inflightByBatch.containsKey(superseded)) {
      _releaseBatch(superseded);
      _activeBatch = 0;
    }
    final List<String> requestIds = tentative.isNotEmpty
        ? <String>[
            for (final String id in ids)
              if (!_queriedIds.contains(id) && !_inflightIds.contains(id)) id,
          ]
        : ids.sublist(0, batchSize < ids.length ? batchSize : ids.length);
    if (requestIds.isEmpty) return;
    _lastIds = List<String>.of(requestIds);
    final int batch = ++_batchSeq;
    _activeBatch = batch;
    _addInflight(batch, requestIds);
    _loading = true;
    _failure = null;
    _notify();
    try {
      for (int start = 0; start < requestIds.length; start += batchSize) {
        final int end = (start + batchSize) < requestIds.length
            ? start + batchSize
            : requestIds.length;
        final List<String> chunk = requestIds.sublist(start, end);
        final EmployeeContractReminderPage result;
        try {
          result = await repository.queryExpiryReminders(userIds: chunk);
        } on AppFailure catch (failure) {
          if (batch != _activeBatch || _disposed) {
            // 已被新批取代或在 reset/失权时作废：释放本批所有权，旧失败不覆盖新状态。
            _releaseBatch(batch);
            return;
          }
          _releaseBatch(batch);
          _lastIds = requestIds.sublist(start);
          _failure = failure;
          if (_isPermissionRevoked(failure)) _revokeFromResponse(failure);
          return;
        } on Object {
          if (batch != _activeBatch || _disposed) {
            _releaseBatch(batch);
            return;
          }
          _releaseBatch(batch);
          _lastIds = requestIds.sublist(start);
          _failure = AppFailure.server(message: '合同到期信息暂不可用。');
          return;
        }
        if (batch != _activeBatch || _disposed) {
          // 旧批成功也不得覆盖新批；所有权必须释放，新批已接管可见 id。
          _releaseBatch(batch);
          return;
        }
        _releaseChunk(batch, chunk);
        final bool dayChanged = _absorb(result, chunk);
        _failure = null;
        if (dayChanged && _visibleIds.isNotEmpty) {
          // 旧行在新业务日尚无结果：作废旧批次，为仍显示的员工补齐本日事实。
          _invalidate();
          unawaited(syncVisible(_visibleIds));
          return;
        }
      }
    } finally {
      if (batch == _activeBatch && !_disposed) {
        _loading = false;
        _notify();
      }
    }
  }

  /// 把请求 id 登记到具体批次，并维护全局并集。
  void _addInflight(int batch, Iterable<String> ids) {
    final Set<String> owned = _inflightByBatch.putIfAbsent(
      batch,
      () => <String>{},
    );
    for (final String id in ids) {
      owned.add(id);
      _inflightIds.add(id);
    }
  }

  /// 成功一个 chunk 后只释放该 chunk 的本批所有权。
  void _releaseChunk(int batch, Iterable<String> chunk) {
    final Set<String>? owned = _inflightByBatch[batch];
    if (owned == null) return;
    owned.removeAll(chunk);
    for (final String id in chunk) {
      if (!_otherBatchOwns(batch, id)) _inflightIds.remove(id);
    }
    if (owned.isEmpty) _inflightByBatch.remove(batch);
  }

  /// 失败/取消/被取代时释放整批；仍被另一批持有的 id 保留在并集。
  void _releaseBatch(int batch) {
    final Set<String>? owned = _inflightByBatch.remove(batch);
    if (owned == null) return;
    for (final String id in owned) {
      if (!_otherBatchOwns(batch, id)) _inflightIds.remove(id);
    }
  }

  bool _otherBatchOwns(int batch, String id) {
    for (final MapEntry<int, Set<String>> entry in _inflightByBatch.entries) {
      if (entry.key != batch && entry.value.contains(id)) return true;
    }
    return false;
  }

  /// 提醒请求自身失权：清两类数据并通知宿主清合同，普通失败保持可重试。
  void _revokeFromResponse(AppFailure failure) {
    _invalidate();
    _lastIds = const <String>[];
    _queriedIds.clear();
    _reminders.clear();
    _asOfDate = null;
    _failure = failure;
    _revoked = true;
    _notify();
    onRevoked?.call();
  }

  /// 重试上一次未完成的 id 集合；已成功的 id 在 applyUserIds 内自动跳过。
  Future<void> retry() async {
    if (_lastIds.isEmpty) return;
    await applyUserIds(_lastIds);
  }

  /// 写成功后重查指定员工：作废在途响应、清除该员工缓存后重查。
  ///
  /// 同时把仍可见且尚未查过的员工带回新批次：原在途响应已因代数失效，
  /// 若只查当前员工，其它仍显示的员工会永久缺失提醒。已成功缓存的可见
  /// 员工由 [applyUserIds] 自动跳过，不会重复查询。
  void refreshUser(String userId) {
    final String key = userId.trim();
    if (key.isEmpty || !canManageContracts) return;
    _invalidate();
    _reminders.remove(key);
    _queriedIds.remove(key);
    final List<String> refreshIds = <String>[
      ..._visibleIds,
      if (!_visibleIds.contains(key)) key,
    ];
    _notify();
    unawaited(applyUserIds(refreshIds));
  }

  /// 吸收一批响应；返回是否发现服务器业务日变化。旧业务日迟到响应整体
  /// 丢弃（不回退日期、不回写天数），由批次代数与此处双重防护。
  bool _absorb(EmployeeContractReminderPage result, List<String> chunk) {
    final DateTime? serverDay = result.asOfDate;
    bool dayChanged = false;
    if (serverDay != null && _asOfDate != null) {
      final DateTime current = _dateOnly(_asOfDate!);
      final DateTime incoming = _dateOnly(serverDay);
      if (incoming.isBefore(current)) return false;
      dayChanged = incoming != current;
    }
    if (dayChanged) {
      // 服务器业务日变化：全部旧天数作废，本次结果作为新业务日的起点。
      _reminders.clear();
      _queriedIds.clear();
    }
    if (serverDay != null) _asOfDate = serverDay;
    // 本批成功结果是稀疏快照；没有返回的人员须清除先前提示。
    for (final id in chunk) {
      _reminders.remove(id.trim());
    }
    for (final EmployeeContractReminder reminder in result.items) {
      final String key = '${reminder.userId}';
      _reminders[key] = reminder;
      _queriedIds.add(key);
    }
    // 空结果同样是服务端事实：员工确无即将到期的合同，不重复请求。
    for (final String id in chunk) {
      _queriedIds.add(id.trim());
    }
    return dayChanged;
  }

  bool _isPermissionRevoked(AppFailure failure) =>
      failure.kind == FailureKind.forbidden ||
      failure.kind == FailureKind.unauthorized ||
      failure.kind == FailureKind.admissionDenied;

  DateTime _dateOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }
}
