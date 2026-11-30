import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/ui/paper_feedback.dart';
import 'employee_contract_models.dart';
import 'employee_contract_repository.dart';

/// 合同右栏的展示模式。
enum EmployeeContractPaneMode { list, create }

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
  int _fileEpoch = 0;
  int _uploadEpoch = 0;
  int _userEpoch = 0;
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

  bool get hasUnsavedDraft => !_draft.isBlank || _selectedFile != null;

  bool get canSubmit =>
      !_isSubmitting &&
      _attachmentPhase == EmployeeContractAttachmentPhase.uploaded &&
      validateDraft(_draft).isEmpty;

  bool get canDisable =>
      _selectedContract != null &&
      !_selectedContract!.isDisabled &&
      !_isDisabling;

  bool get canDownload =>
      _selectedContract != null && !_isLoadingSelected && !_isDownloading;

  /// 加载指定员工的合同。旧员工请求代数失效；已存在的草稿按 userId 保留。
  Future<void> load(String userId) async {
    if (_userId != userId) {
      if (_userId != null) {
        _draftsByUserId[_userId!] = _draft;
        _filesByUserId[_userId!] = _selectedFile;
        _receiptsByUserId[_userId!] = _receipt;
        _attachmentPhasesByUserId[_userId!] = _attachmentPhase;
        _attachmentErrorsByUserId[_userId!] = _attachmentError;
      }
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
  Future<void> selectContract(int contractId) async {
    final String? userId = _userId;
    if (userId == null || _selectedContractId == contractId) return;
    _selectedContractId = contractId;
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
      if (contract.userId != _intId(userId)) return;
      _selectedContract = contract;
      _selectedContractId = contract.contractId;
      _phase = AsyncPhase.ready;
    } on AppFailure catch (failure) {
      if (epoch != _userEpoch || _disposed) return;
      _failure = failure;
    } on Object {
      if (epoch != _userEpoch || _disposed) return;
      _failure = AppFailure.server(message: '合同详情读取失败。');
    } finally {
      if (epoch == _userEpoch && !_disposed) {
        _isLoadingSelected = false;
        _notify();
      }
    }
  }

  /// 进入新建模式；草稿保留，历史表仍可见。
  void startCreate() {
    if (_userId == null) return;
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
    _draft = EmployeeContractDraft(
      contractNo: value,
      termType: _draft.termType,
      signedOn: _draft.signedOn,
      startsOn: _draft.startsOn,
      endsOn: _draft.endsOn,
      uploadReceipt: _draft.uploadReceipt,
    );
    _notify();
  }

  /// 更新期限类型；无固定期限清除结束日期。
  void updateTermType(EmployeeContractTermType? value) {
    _draft = EmployeeContractDraft(
      contractNo: _draft.contractNo,
      termType: value,
      signedOn: _draft.signedOn,
      startsOn: _draft.startsOn,
      endsOn: value == EmployeeContractTermType.indefinite
          ? null
          : _draft.endsOn,
      uploadReceipt: _draft.uploadReceipt,
    );
    _notify();
  }

  void updateSignedOn(DateTime? value) {
    _draft = EmployeeContractDraft(
      contractNo: _draft.contractNo,
      termType: _draft.termType,
      signedOn: value,
      startsOn: _draft.startsOn,
      endsOn: _draft.endsOn,
      uploadReceipt: _draft.uploadReceipt,
    );
    _notify();
  }

  void updateStartsOn(DateTime? value) {
    _draft = EmployeeContractDraft(
      contractNo: _draft.contractNo,
      termType: _draft.termType,
      signedOn: _draft.signedOn,
      startsOn: value,
      endsOn: _draft.endsOn,
      uploadReceipt: _draft.uploadReceipt,
    );
    _notify();
  }

  void updateEndsOn(DateTime? value) {
    _draft = EmployeeContractDraft(
      contractNo: _draft.contractNo,
      termType: _draft.termType,
      signedOn: _draft.signedOn,
      startsOn: _draft.startsOn,
      endsOn: value,
      uploadReceipt: _draft.uploadReceipt,
    );
    _notify();
  }

  /// 选择并预检 PDF；通过后才允许上传。
  Future<void> selectFile({
    required String fileName,
    required List<int> bytes,
  }) async {
    final String? userId = _userId;
    if (userId == null) return;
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
    _draft = _draft.copyWith(uploadReceipt: null);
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
    if (_attachmentPhase == EmployeeContractAttachmentPhase.uploading) return;
    final int epoch = ++_fileEpoch;
    _attachmentPhase = EmployeeContractAttachmentPhase.uploading;
    _attachmentError = null;
    _notify();
    await _uploadSelected(epoch: epoch);
  }

  /// 丢弃本地文件与凭据；已提交合同不受影响。
  void clearFile() {
    _fileEpoch += 1;
    _uploadEpoch += 1;
    _selectedFile = null;
    _receipt = null;
    _attachmentPhase = EmployeeContractAttachmentPhase.empty;
    _attachmentError = null;
    _draft = _draft.copyWith(uploadReceipt: null);
    _fieldErrors = <EmployeeContractField, String>{
      for (final entry in _fieldErrors.entries)
        if (entry.key != EmployeeContractField.attachment)
          entry.key: entry.value,
    };
    _notify();
  }

  /// 提交新合同；成功后清空草稿、刷新历史并选中新合同。
  Future<bool> submit() async {
    final String? userId = _userId;
    if (userId == null || _isSubmitting) return false;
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
        draft: _draft.copyWith(uploadReceipt: receipt),
      );
      if (userEpoch != _userEpoch || _disposed) return false;
      _mode = EmployeeContractPaneMode.list;
      _draft = EmployeeContractDraft.empty();
      _selectedFile = null;
      _receipt = null;
      _attachmentPhase = EmployeeContractAttachmentPhase.empty;
      _attachmentError = null;
      _fileEpoch += 1;
      _uploadEpoch += 1;
      _draftsByUserId.remove(userId);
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
      _isSubmitting = false;
      _formMessage = failure.userMessage;
      _fieldErrors = _fieldErrorsFromFailure(failure);
      if (failure.kind == FailureKind.conflict) {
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

  /// 停用当前选中合同；成功后刷新历史和提醒失效回调由页面桥接。
  Future<bool> disableSelected() async {
    final String? userId = _userId;
    final int? contractId = _selectedContractId;
    if (userId == null || contractId == null || _isDisabling) return false;
    _isDisabling = true;
    _disableFailure = null;
    _actionMessage = null;
    _notify();
    final int epoch = _userEpoch;
    try {
      final updated = await repository.disableContract(
        userId: userId,
        contractId: '$contractId',
      );
      if (epoch != _userEpoch || _disposed) return false;
      _selectedContract = updated;
      _actionMessage = '合同已停用。';
      await _loadPage(pageNo: 0, refresh: true);
      return true;
    } on AppFailure catch (failure) {
      if (epoch == _userEpoch && !_disposed) {
        _isDisabling = false;
        _disableFailure = failure;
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
  Future<EmployeeContractAttachment?> downloadSelected() async {
    final String? userId = _userId;
    final int? contractId = _selectedContractId;
    if (userId == null || contractId == null || _isDownloading) return null;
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

  /// 静态校验；不发起创建请求。
  Map<EmployeeContractField, String> validateDraft(
    EmployeeContractDraft draft,
  ) {
    final errors = <EmployeeContractField, String>{};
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
      _phase = _page == null ? AsyncPhase.failed : AsyncPhase.ready;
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
      _notify();
    } on AppFailure catch (failure) {
      if (epoch != _fileEpoch || uploadEpoch != _uploadEpoch || _disposed) {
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

/// 人员页本批到期提醒的独立控制器；不阻塞人员表。
class EmployeeContractReminderController extends ChangeNotifier {
  EmployeeContractReminderController({
    required this.repository,
    required this.canManageContracts,
    this.batchSize = 100,
  });

  final EmployeeContractRepository repository;
  final bool canManageContracts;
  final int batchSize;

  final Map<String, EmployeeContractReminder> _reminders =
      <String, EmployeeContractReminder>{};
  String? _batchKey;
  int _batchEpoch = 0;
  bool _loading = false;
  AppFailure? _failure;
  bool _disposed = false;

  /// 当前查询键；页面条件或分页变化时由调用方更新。
  String? get batchKey => _batchKey;

  bool get isLoading => _loading;

  AppFailure? get failure => _failure;

  String? get errorMessage => _failure?.userMessage;

  EmployeeContractReminder? reminderFor(String userId) =>
      _reminders[userId.trim()];

  /// 应用本批可见员工 id；去重、上限 100、旧响应丢弃。
  Future<void> applyUserIds(List<String> userIds) async {
    if (!canManageContracts) return;
    final ids = _normalize(userIds);
    final key = ids.join('|');
    // 同一批次且上次已成功（含空结果）时不重发；失败后同 key 允许重试。
    if (key == _batchKey && _failure == null) return;
    _batchEpoch += 1;
    _batchKey = key;
    _loading = true;
    _failure = null;
    _notify();
    final int epoch = _batchEpoch;
    try {
      final result = await repository.queryExpiryReminders(userIds: ids);
      if (epoch != _batchEpoch || _disposed) return;
      _reminders
        ..clear()
        ..addEntries([
          for (final reminder in result.items)
            MapEntry('${reminder.userId}', reminder),
        ]);
      _failure = null;
    } on AppFailure catch (failure) {
      if (epoch != _batchEpoch || _disposed) return;
      _failure = failure;
    } on Object {
      if (epoch != _batchEpoch || _disposed) return;
      _failure = AppFailure.server(message: '合同到期信息暂不可用。');
    } finally {
      if (epoch == _batchEpoch && !_disposed) {
        _loading = false;
        _notify();
      }
    }
  }

  /// 重试当前批次。
  Future<void> retry() async {
    final List<String> ids = _batchKey == null || _batchKey!.isEmpty
        ? const <String>[]
        : _batchKey!.split('|');
    if (ids.isEmpty) return;
    await applyUserIds(ids);
  }

  /// 创建或停用后失效指定员工提醒。
  void invalidateUser(String userId) {
    final String key = userId.trim();
    if (key.isEmpty) return;
    _reminders.remove(key);
    _notify();
  }

  List<String> _normalize(List<String> userIds) {
    final seen = <String>{};
    final result = <String>[];
    for (final raw in userIds) {
      final id = raw.trim();
      if (id.isEmpty || !seen.add(id)) continue;
      result.add(id);
    }
    return List<String>.unmodifiable(result.take(batchSize));
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }
}
