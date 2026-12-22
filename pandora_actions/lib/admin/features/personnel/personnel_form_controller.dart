import 'package:flutter/foundation.dart';

import '../../../../core/errors/app_failure.dart';
import '../../../../core/time/business_time.dart';
import 'employee_contract_controller.dart';
import 'employee_contract_models.dart';
import 'employee_contract_repository.dart';
import 'personnel_models.dart';
import 'personnel_repository.dart';
import 'personnel_validation.dart';

/// 表单模式。
enum PersonnelFormMode {
  /// 新增人员：初始密码由系统生成并一次性交付。
  create('新建人员'),

  /// 变更资料：表单内**不存在**新密码字段，服务端也不接受密码。
  edit('编辑人员资料');

  const PersonnelFormMode(this.title);

  final String title;
}

/// 首份合同识别阶段。
enum ContractRecognitionPhase { idle, recognizing, succeeded, failed }

/// 表单原始输入（未校验）。
///
/// **没有密码字段**：资料编辑不指定他人新密码；初始密码与重置密码都由系统生成。
@immutable
class PersonnelFormValues {
  const PersonnelFormValues({
    this.username = '',
    this.name = '',
    this.idCard = '',
    this.email = '',
    this.position,
    this.phone = '',
    this.mbti,
  });

  /// 由既有记录回填（编辑模式）。独立生日字段不回填，只从身份证推导展示。
  factory PersonnelFormValues.from(Personnel personnel) => PersonnelFormValues(
    username: personnel.username,
    name: personnel.name,
    idCard: personnel.idCard,
    email: personnel.email,
    position: personnel.position,
    phone: personnel.phone,
    mbti: personnel.mbti,
  );

  final String username;
  final String name;
  final String idCard;
  final String email;

  final PositionName? position;
  final String phone;
  final MbtiType? mbti;

  PersonnelFormValues copyWith({
    String? username,
    String? name,
    String? idCard,
    String? email,
    PositionName? position,
    bool clearPosition = false,
    String? phone,
    MbtiType? mbti,
    bool clearMbti = false,
  }) {
    return PersonnelFormValues(
      username: username ?? this.username,
      name: name ?? this.name,
      idCard: idCard ?? this.idCard,
      email: email ?? this.email,
      position: clearPosition ? null : (position ?? this.position),
      phone: phone ?? this.phone,
      mbti: clearMbti ? null : (mbti ?? this.mbti),
    );
  }
}

/// 表单提交结果。
@immutable
class PersonnelFormResult {
  const PersonnelFormResult.submitted(this.personnel, {this.credential});

  /// 服务端返回的记录（新增或变更后）。
  final Personnel personnel;

  /// 新增时系统生成的初始密码 —— **仅此一次**，由调用方立即交付后丢弃。
  final OneTimeCredential? credential;

  /// 是否为新增结果（带初始密码）。
  bool get isCreation => credential != null;
}

/// 人员表单控制器 —— 校验、提交中状态与失败呈现。
///
/// 责任边界：
/// - 非管理员提交一律在客户端拦截（`FORBIDDEN`），且不调用 repository；
///   服务端仍按 `backend--role-permission` 独立拒绝。
/// - 同一动作不重复提交；提交失败保留输入、给出文字，不产生假成功。
/// - 表单内没有密码字段，提交形状 [PersonnelDraft] 也没有密码参数。
class PersonnelFormController extends ChangeNotifier {
  PersonnelFormController({
    required this.repository,
    required this.access,
    this.contractRepository = const UnavailableEmployeeContractRepository(),
    Personnel? editing,
  }) : _editing = editing,
       _values = editing == null
           ? const PersonnelFormValues(position: PositionName.staff)
           : PersonnelFormValues.from(editing) {
    _contractDraft = _defaultContractDraft();
  }

  static final RegExp _salaryPattern = RegExp(
    r'^(0|[1-9][0-9]{0,15})(\.[0-9]{1,2})?$',
  );

  /// 注入的数据端口（只读字段）。
  final AdminPersonnelRepository repository;

  /// 面向待入职首合同上传与识别的端口。
  final EmployeeContractRepository contractRepository;

  /// 页面级权限事实（只读字段；服务端授权不受其影响）。
  final PersonnelAccess access;

  final Personnel? _editing;

  PersonnelFormValues _values;
  Map<PersonnelField, String> _fieldErrors = <PersonnelField, String>{};
  PersonnelFailure? _failure;
  bool _submitting = false;
  bool _disposed = false;

  late EmployeeContractDraft _contractDraft;
  Map<EmployeeContractField, String> _contractFieldErrors =
      <EmployeeContractField, String>{};
  EmployeeContractUploadReceipt? _contractReceipt;
  EmployeeContractAttachmentPhase _contractAttachmentPhase =
      EmployeeContractAttachmentPhase.empty;
  ContractRecognitionPhase _recognitionPhase = ContractRecognitionPhase.idle;
  EmployeeContractRecognition? _recognition;
  String? _recognitionError;
  EmployeeContractSelectedFile? _selectedContractFile;
  String? _attachmentError;
  final Set<EmployeeContractField> _manualContractEdits =
      <EmployeeContractField>{};
  final Set<PersonnelField> _manualPersonEdits = <PersonnelField>{};
  int _fileEpoch = 0;
  int _uploadEpoch = 0;
  int _recognitionEpoch = 0;
  int _userEpoch = 0;

  /// 新建 / 编辑。
  PersonnelFormMode get mode =>
      _editing == null ? PersonnelFormMode.create : PersonnelFormMode.edit;

  /// 是否编辑既有记录。
  bool get isEditing => _editing != null;

  /// 编辑对象的 id（新建时为 `null`）。
  String? get editingUserId => _editing?.id;

  /// 编辑对象的原记录（新建时为 `null`）。
  Personnel? get editing => _editing;

  /// 原始输入。
  PersonnelFormValues get values => _values;

  /// 生日只从合法身份证号推导；没有合法证件号时为 `null`。
  DateTime? get derivedBirthday =>
      PersonnelValidation.birthdayFromIdCard(_values.idCard);

  /// 字段级错误（本地校验或服务端 `VALIDATION_FAILED` 回填）。
  Map<PersonnelField, String> get fieldErrors => _fieldErrors;

  /// 单个字段的错误文字。
  String? fieldError(PersonnelField field) => _fieldErrors[field];

  /// 是否正在提交。
  bool get isSubmitting => _submitting;

  /// 最近一次失败。
  PersonnelFailure? get failure => _failure;

  /// 提交失败的统一文字（按钮不吞错误，这里给出可读文字）。
  String? get submitError => _failure?.userMessage;

  Personnel? get duplicatePerson => isEditing ? null : _failure?.existingPerson;

  EmployeeContractDraft get contractDraft => _contractDraft;

  Map<EmployeeContractField, String> get contractFieldErrors =>
      Map.unmodifiable(_contractFieldErrors);

  String? contractFieldError(EmployeeContractField field) =>
      _contractFieldErrors[field];

  EmployeeContractUploadReceipt? get contractReceipt => _contractReceipt;

  EmployeeContractAttachmentPhase get attachmentPhase =>
      _contractAttachmentPhase;

  EmployeeContractAttachmentPhase get contractAttachmentPhase =>
      _contractAttachmentPhase;

  ContractRecognitionPhase get recognitionPhase => _recognitionPhase;

  EmployeeContractRecognition? get recognition => _recognition;

  String? get recognitionError => _recognitionError;

  String? get attachmentError => _attachmentError;

  EmployeeContractSelectedFile? get selectedContractFile =>
      _selectedContractFile;

  Set<EmployeeContractField> get manualContractEdits =>
      Set.unmodifiable(_manualContractEdits);

  Set<PersonnelField> get manualPersonEdits =>
      Set.unmodifiable(_manualPersonEdits);

  bool get isContractReceiptExpired {
    final receipt = _contractReceipt;
    return receipt != null && !receipt.expiresAt.isAfter(DateTime.now());
  }

  bool get recognitionEmpty =>
      _recognition != null && !_recognition!.hasRecognizableFields;

  Future<PersonnelFormResult?> reinstateDuplicate() async {
    final person = duplicatePerson;
    if (!access.canManageOthers ||
        person == null ||
        !person.isDisabled ||
        person.isRoot ||
        _submitting) {
      return null;
    }
    final lifecycle = repository;
    if (lifecycle is! PersonnelReinstatementRepository) {
      return null;
    }
    _submitting = true;
    _notify();
    try {
      final restored = await (lifecycle as PersonnelReinstatementRepository)
          .reinstatePersonnel(person.id);
      return PersonnelFormResult.submitted(restored);
    } on PersonnelFailure catch (failure) {
      _failure = failure;
      return null;
    } on Object {
      _failure = const PersonnelFailure(PersonnelFailureKind.internalError);
      return null;
    } finally {
      _submitting = false;
      _notify();
    }
  }

  /// 是否允许提交（页面级权限事实）。
  bool get canSubmit => access.canManageOthers;

  /// 是否可编辑姓名与身份证号 —— 权限矩阵之外只放行管理员。
  bool get canEditIdentity => access.canManageOthers;

  /// 变更登录名（仅新增时使用）。
  void updateUsername(String value) {
    _manualPersonEdits.add(PersonnelField.username);
    _update(_values.copyWith(username: value), PersonnelField.username);
  }

  /// 变更姓名（身份字段，仅管理员可改）。
  void updateName(String value) {
    _manualPersonEdits.add(PersonnelField.name);
    _update(_values.copyWith(name: value), PersonnelField.name);
  }

  /// 变更身份证号（身份字段，仅管理员可改）。留空表示清除登记。
  void updateIdCard(String value) {
    _manualPersonEdits.add(PersonnelField.idCard);
    _update(_values.copyWith(idCard: value), PersonnelField.idCard);
  }

  /// 变更邮箱。留空表示清除登记。
  void updateEmail(String value) {
    _manualPersonEdits.add(PersonnelField.email);
    _update(_values.copyWith(email: value), PersonnelField.email);
  }

  /// 变更电话号码（原样文本，不做整数转换）。
  void updatePhone(String value) {
    _manualPersonEdits.add(PersonnelField.phone);
    _update(_values.copyWith(phone: value), PersonnelField.phone);
  }

  /// 变更 MBTI；`null` 表示未填写。
  void updateMbti(MbtiType? value) {
    _manualPersonEdits.add(PersonnelField.mbti);
    _update(
      value == null
          ? _values.copyWith(clearMbti: true)
          : _values.copyWith(mbti: value),
      PersonnelField.mbti,
    );
  }

  void _clearContractError(EmployeeContractField field) {
    if (_contractFieldErrors.containsKey(field)) {
      final next = Map<EmployeeContractField, String>.from(_contractFieldErrors)
        ..remove(field);
      _contractFieldErrors = next;
    }
  }

  void _updateContract(
    EmployeeContractDraft next,
    EmployeeContractField field,
  ) {
    _manualContractEdits.add(field);
    _contractDraft = next;
    _clearContractError(field);
    _failure = null;
    _notify();
  }

  void updateContractNo(String value) => _updateContract(
    _contractDraft.copyWith(contractNo: value),
    EmployeeContractField.contractNo,
  );

  void updateContractTermType(EmployeeContractTermType value) {
    final next = EmployeeContractDraft(
      contractNo: _contractDraft.contractNo,
      termType: value,
      signedOn: _contractDraft.signedOn,
      startsOn: _contractDraft.startsOn,
      endsOn: value == EmployeeContractTermType.indefinite
          ? null
          : _contractDraft.endsOn,
      salary: _contractDraft.salary,
      uploadReceipt: _contractDraft.uploadReceipt,
    );
    _updateContract(next, EmployeeContractField.termType);
  }

  void updateContractSignedOn(DateTime? value) => _updateContract(
    EmployeeContractDraft(
      contractNo: _contractDraft.contractNo,
      termType: _contractDraft.termType,
      signedOn: value,
      startsOn: _contractDraft.startsOn,
      endsOn: _contractDraft.endsOn,
      salary: _contractDraft.salary,
      uploadReceipt: _contractDraft.uploadReceipt,
    ),
    EmployeeContractField.signedOn,
  );

  void updateContractStartsOn(DateTime? value) => _updateContract(
    EmployeeContractDraft(
      contractNo: _contractDraft.contractNo,
      termType: _contractDraft.termType,
      signedOn: _contractDraft.signedOn,
      startsOn: value,
      endsOn: _contractDraft.endsOn,
      salary: _contractDraft.salary,
      uploadReceipt: _contractDraft.uploadReceipt,
    ),
    EmployeeContractField.startsOn,
  );

  void updateContractEndsOn(DateTime? value) => _updateContract(
    EmployeeContractDraft(
      contractNo: _contractDraft.contractNo,
      termType: _contractDraft.termType,
      signedOn: _contractDraft.signedOn,
      startsOn: _contractDraft.startsOn,
      endsOn: value,
      salary: _contractDraft.salary,
      uploadReceipt: _contractDraft.uploadReceipt,
    ),
    EmployeeContractField.endsOn,
  );

  void updateContractSalary(String value) => _updateContract(
    EmployeeContractDraft(
      contractNo: _contractDraft.contractNo,
      termType: _contractDraft.termType,
      signedOn: _contractDraft.signedOn,
      startsOn: _contractDraft.startsOn,
      endsOn: _contractDraft.endsOn,
      salary: value,
      uploadReceipt: _contractDraft.uploadReceipt,
    ),
    EmployeeContractField.salary,
  );

  EmployeeContractDraft _defaultContractDraft() {
    if (isEditing) return EmployeeContractDraft.empty();
    final wall = BusinessTime.fromEnvironment().toWall(DateTime.now());
    final today = DateTime(wall.year, wall.month, wall.day);
    final stamp = DateTime.now().millisecondsSinceEpoch
        .toRadixString(36)
        .toUpperCase();
    return EmployeeContractDraft(
      contractNo: 'HT-$stamp',
      termType: EmployeeContractTermType.fixed,
      signedOn: today,
      startsOn: null,
      endsOn: null,
      salary: '',
      uploadReceipt: null,
    );
  }

  Future<void> selectContractFile({
    required String fileName,
    required List<int> bytes,
  }) async {
    if (isEditing) return;
    final fileEpoch = ++_fileEpoch;
    _uploadEpoch += 1;
    _recognitionEpoch += 1;
    final error = EmployeeContractRules.validateFile(
      fileName: fileName,
      bytes: bytes,
    );
    _selectedContractFile = error == null
        ? EmployeeContractSelectedFile(
            fileName: fileName,
            bytes: List<int>.unmodifiable(bytes),
            size: bytes.length,
          )
        : null;
    _contractReceipt = null;
    _recognition = null;
    _recognitionError = null;
    _recognitionPhase = ContractRecognitionPhase.idle;
    _attachmentError = error;
    _contractAttachmentPhase = error == null
        ? EmployeeContractAttachmentPhase.selected
        : EmployeeContractAttachmentPhase.failed;
    _contractDraft = EmployeeContractDraft(
      contractNo: _contractDraft.contractNo,
      termType: _contractDraft.termType,
      signedOn: _contractDraft.signedOn,
      startsOn: _contractDraft.startsOn,
      endsOn: _contractDraft.endsOn,
      salary: _contractDraft.salary,
      uploadReceipt: null,
    );
    if (error != null) {
      _contractFieldErrors = {
        ..._contractFieldErrors,
        EmployeeContractField.attachment: error,
      };
    } else {
      _clearContractError(EmployeeContractField.attachment);
    }
    _failure = null;
    _notify();
    if (error == null) {
      await _uploadOnboardingAttachment(fileEpoch: fileEpoch);
    }
  }

  Future<void> retryUpload() async {
    if (isEditing ||
        _selectedContractFile == null ||
        _contractAttachmentPhase == EmployeeContractAttachmentPhase.uploading) {
      return;
    }
    final fileEpoch = ++_fileEpoch;
    _uploadEpoch += 1;
    _recognitionEpoch += 1;
    await _uploadOnboardingAttachment(fileEpoch: fileEpoch);
  }

  Future<void> _uploadOnboardingAttachment({required int fileEpoch}) async {
    final file = _selectedContractFile;
    if (file == null || isEditing) return;
    final uploadEpoch = ++_uploadEpoch;
    final userEpoch = _userEpoch;
    _contractAttachmentPhase = EmployeeContractAttachmentPhase.uploading;
    _contractDraft = EmployeeContractDraft(
      contractNo: _contractDraft.contractNo,
      termType: _contractDraft.termType,
      signedOn: _contractDraft.signedOn,
      startsOn: _contractDraft.startsOn,
      endsOn: _contractDraft.endsOn,
      salary: _contractDraft.salary,
      uploadReceipt: null,
    );
    _attachmentError = null;
    _clearContractError(EmployeeContractField.attachment);
    _notify();
    try {
      final receipt = await contractRepository.uploadOnboardingAttachment(
        fileName: file.fileName,
        bytes: file.bytes,
      );
      if (_disposed ||
          fileEpoch != _fileEpoch ||
          uploadEpoch != _uploadEpoch ||
          userEpoch != _userEpoch) {
        return;
      }
      _contractReceipt = receipt;
      _contractAttachmentPhase = EmployeeContractAttachmentPhase.uploaded;
      _attachmentError = null;
      _contractDraft = EmployeeContractDraft(
        contractNo: _contractDraft.contractNo,
        termType: _contractDraft.termType,
        signedOn: _contractDraft.signedOn,
        startsOn: _contractDraft.startsOn,
        endsOn: _contractDraft.endsOn,
        salary: _contractDraft.salary,
        uploadReceipt: receipt.receipt,
      );
      _recognition = null;
      _recognitionError = null;
      _recognitionPhase = ContractRecognitionPhase.idle;
      _notify();
      await _recognizeOnboarding(
        fileEpoch: fileEpoch,
        uploadEpoch: uploadEpoch,
      );
    } on Object catch (failure) {
      if (_disposed ||
          fileEpoch != _fileEpoch ||
          uploadEpoch != _uploadEpoch ||
          userEpoch != _userEpoch) {
        return;
      }
      _contractReceipt = null;
      _contractDraft = EmployeeContractDraft(
        contractNo: _contractDraft.contractNo,
        termType: _contractDraft.termType,
        signedOn: _contractDraft.signedOn,
        startsOn: _contractDraft.startsOn,
        endsOn: _contractDraft.endsOn,
        salary: _contractDraft.salary,
        uploadReceipt: null,
      );
      _contractAttachmentPhase = EmployeeContractAttachmentPhase.failed;
      _attachmentError = _failureMessage(failure, fallback: '合同上传失败，请重试');
      _contractFieldErrors = {
        ..._contractFieldErrors,
        EmployeeContractField.attachment: _attachmentError!,
      };
      _handlePermissionFailure(failure);
      _notify();
    }
  }

  Future<void> retryRecognition() async {
    if (isEditing ||
        _contractReceipt == null ||
        isContractReceiptExpired ||
        _recognitionPhase == ContractRecognitionPhase.recognizing) {
      return;
    }
    await _recognizeOnboarding(
      fileEpoch: _fileEpoch,
      uploadEpoch: _uploadEpoch,
    );
  }

  Future<void> _recognizeOnboarding({
    required int fileEpoch,
    required int uploadEpoch,
  }) async {
    final receipt = _contractReceipt;
    if (receipt == null) return;
    final token = ++_recognitionEpoch;
    final userEpoch = _userEpoch;
    _recognitionPhase = ContractRecognitionPhase.recognizing;
    _recognitionError = null;
    _notify();
    try {
      final result = await contractRepository.recognizeOnboardingContract(
        uploadReceipt: receipt.receipt,
      );
      if (_disposed ||
          token != _recognitionEpoch ||
          fileEpoch != _fileEpoch ||
          uploadEpoch != _uploadEpoch ||
          userEpoch != _userEpoch) {
        return;
      }
      _recognition = result;
      _recognitionError = null;
      _recognitionPhase = ContractRecognitionPhase.succeeded;
      if (result.hasRecognizableFields) {
        _applyRecognition(result);
      }
      _notify();
    } on Object catch (failure) {
      if (_disposed ||
          token != _recognitionEpoch ||
          fileEpoch != _fileEpoch ||
          uploadEpoch != _uploadEpoch ||
          userEpoch != _userEpoch) {
        return;
      }
      _recognitionPhase = ContractRecognitionPhase.failed;
      _recognitionError = _failureMessage(failure, fallback: '识别失败，可重试或手动填写');
      _handlePermissionFailure(failure);
      _notify();
    }
  }

  void _applyRecognition(EmployeeContractRecognition result) {
    if (result.name != null &&
        !_manualPersonEdits.contains(PersonnelField.name)) {
      _values = _values.copyWith(name: result.name!);
    }
    if (result.idCard != null &&
        !_manualPersonEdits.contains(PersonnelField.idCard)) {
      _values = _values.copyWith(idCard: result.idCard!);
    }
    if (result.phone != null &&
        !_manualPersonEdits.contains(PersonnelField.phone)) {
      _values = _values.copyWith(phone: result.phone!);
    }
    DateTime? startsOn = _contractDraft.startsOn;
    if (result.startsOn != null &&
        !_manualContractEdits.contains(EmployeeContractField.startsOn)) {
      startsOn = result.startsOn;
    }
    DateTime? endsOn = _contractDraft.endsOn;
    if (_contractDraft.termType == EmployeeContractTermType.fixed &&
        result.endsOn != null &&
        !_manualContractEdits.contains(EmployeeContractField.endsOn)) {
      endsOn = result.endsOn;
    }
    String salary = _contractDraft.salary;
    if (result.salary != null &&
        !_manualContractEdits.contains(EmployeeContractField.salary)) {
      final normalized = _normalizeSalary(result.salary!);
      if (normalized != null) salary = normalized;
    }
    _contractDraft = EmployeeContractDraft(
      contractNo: _contractDraft.contractNo,
      termType: _contractDraft.termType,
      signedOn: _contractDraft.signedOn,
      startsOn: startsOn,
      endsOn: endsOn,
      salary: salary,
      uploadReceipt: _contractDraft.uploadReceipt,
    );
  }

  void clearContractFile() {
    if (isEditing) return;
    _fileEpoch += 1;
    _uploadEpoch += 1;
    _recognitionEpoch += 1;
    _selectedContractFile = null;
    _contractReceipt = null;
    _contractAttachmentPhase = EmployeeContractAttachmentPhase.empty;
    _attachmentError = null;
    _recognition = null;
    _recognitionError = null;
    _recognitionPhase = ContractRecognitionPhase.idle;
    _contractDraft = EmployeeContractDraft(
      contractNo: _contractDraft.contractNo,
      termType: _contractDraft.termType,
      signedOn: _contractDraft.signedOn,
      startsOn: _contractDraft.startsOn,
      endsOn: _contractDraft.endsOn,
      salary: _contractDraft.salary,
      uploadReceipt: null,
    );
    _clearContractError(EmployeeContractField.attachment);
    _notify();
  }

  String? _normalizeSalary(String raw) {
    if (!_salaryPattern.hasMatch(raw.trim())) return null;
    final parts = raw.trim().split('.');
    final intPart = parts[0];
    final frac = parts.length > 1 ? parts[1].padRight(2, '0') : '00';
    final ok = intPart.length <= 16 && RegExp(r'^[0-9]+$').hasMatch(intPart);
    if (!ok) return null;
    final canonical = '$intPart.${frac.substring(0, 2)}';
    return canonical == '0.00' ? null : canonical;
  }

  /// 本地校验；返回是否通过。
  bool validate() {
    final bool editingEmptyIdCard =
        isEditing &&
        PersonnelValidation.normalizeIdCard(_editing!.idCard).isEmpty;
    final errors = PersonnelValidation.validateForm(
      name: _values.name,
      idCard: _values.idCard,
      email: _values.email,
      position: _values.position,
      phone: _values.phone,
      mbti: _values.mbti,
      allowEmptyIdCard: editingEmptyIdCard,
    );
    if (!isEditing) {
      final usernameError = PersonnelValidation.validateUsername(
        _values.username,
      );
      if (usernameError != null) {
        errors[PersonnelField.username] = usernameError;
      }
    }
    // 存量姓名可能在规则收紧前录入（含字母、空格或连字符）。编辑时若姓名未被
    // 改写，就不按新规则拦截，否则管理员无法只改手机号或邮箱。
    if (isEditing &&
        PersonnelValidation.normalizeName(_values.name) == _editing!.name) {
      errors.remove(PersonnelField.name);
    }
    _fieldErrors = errors;
    if (isEditing) {
      _contractFieldErrors = <EmployeeContractField, String>{};
    } else {
      final contractErrors = Map<EmployeeContractField, String>.from(
        EmployeeContractRules.validateDraft(_contractDraft),
      );
      if (_contractAttachmentPhase !=
              EmployeeContractAttachmentPhase.uploaded ||
          _contractReceipt == null) {
        contractErrors[EmployeeContractField.attachment] =
            _attachmentError ?? '请先上传首份劳动合同 PDF。';
      } else if (isContractReceiptExpired) {
        contractErrors[EmployeeContractField.attachment] =
            '上传凭据已过期，请重新上传同一 PDF。';
      }
      _contractFieldErrors = contractErrors;
    }
    _failure = null;
    _notify();
    return _fieldErrors.isEmpty && _contractFieldErrors.isEmpty;
  }

  /// 提交。
  ///
  /// 返回 `null` 表示失败（权限、校验或服务端失败）：调用方不得据此显示成功，
  /// 也不得关闭「提交成功」之后的取消入口 —— 本类不产生任何假成功。
  Future<PersonnelFormResult?> submit() async {
    if (_submitting) {
      return null;
    }
    if (!access.canManageOthers) {
      _failure = const PersonnelFailure(PersonnelFailureKind.forbidden);
      _notify();
      return null;
    }
    if (!validate()) {
      return null;
    }

    // 创建必须有合法证件号；编辑原有空证件时保留空串，更新请求传 null
    // 由服务端保持原值。原有非空证件不能清空，主动填写仍按合法/唯一规则校验。
    // 邮箱仍以空串表示清除。生日不在提交形状里。
    // 职位是记录的身份事实，由 validate() 保证非空。
    final PositionName? position = _values.position;
    if (position == null) {
      return null;
    }

    final String normalizedName = PersonnelValidation.normalizeName(
      _values.name,
    );
    EmployeeContractDraft? firstContract;
    if (!isEditing) {
      final receipt = _contractReceipt;
      if (receipt == null) return null;
      final decimalSalary = _normalizeSalary(_contractDraft.salary);
      if (decimalSalary == null) return null;
      firstContract = EmployeeContractDraft(
        contractNo: _contractDraft.contractNo.trim(),
        termType: _contractDraft.termType,
        signedOn: _contractDraft.signedOn,
        startsOn: _contractDraft.startsOn,
        endsOn: _contractDraft.termType == EmployeeContractTermType.indefinite
            ? null
            : _contractDraft.endsOn,
        salary: decimalSalary,
        uploadReceipt: receipt.receipt,
      );
    }
    final PersonnelDraft draft = PersonnelDraft(
      username: isEditing ? '' : _values.username.trim(),
      // 编辑时姓名未变则留空：更新请求省略 realName，服务端保留存量原值。
      name: isEditing && normalizedName == _editing!.name ? '' : normalizedName,
      idCard: PersonnelValidation.normalizeIdCard(_values.idCard),
      email: _values.email.trim(),

      phone: _values.phone.trim(),
      mbti: _values.mbti,
      firstContract: firstContract,
    );

    _submitting = true;
    _failure = null;
    _notify();
    try {
      if (_editing != null) {
        final Personnel updated = await repository.updatePersonnel(
          userId: _editing.id,
          draft: draft,
        );
        return PersonnelFormResult.submitted(updated);
      }
      final PersonnelCreation creation = await repository.createPersonnel(
        draft,
      );
      _clearTransientContractState();
      return PersonnelFormResult.submitted(
        creation.personnel,
        credential: creation.credential,
      );
    } on PersonnelFailure catch (failure) {
      _failure = failure;
      if (failure.fieldErrors.isNotEmpty) {
        _fieldErrors = Map<PersonnelField, String>.from(failure.fieldErrors);
      }
      if (failure.contractFieldErrors.isNotEmpty) {
        _contractFieldErrors = Map<EmployeeContractField, String>.from(
          failure.contractFieldErrors,
        );
      }
      return null;
    } on Object catch (_) {
      _failure = const PersonnelFailure(PersonnelFailureKind.internalError);
      return null;
    } finally {
      _submitting = false;
      _notify();
    }
  }

  void _clearTransientContractState() {
    _fileEpoch += 1;
    _uploadEpoch += 1;
    _recognitionEpoch += 1;
    _contractDraft = _defaultContractDraft();
    _contractFieldErrors = <EmployeeContractField, String>{};
    _contractReceipt = null;
    _contractAttachmentPhase = EmployeeContractAttachmentPhase.empty;
    _recognitionPhase = ContractRecognitionPhase.idle;
    _recognition = null;
    _recognitionError = null;
    _selectedContractFile = null;
    _attachmentError = null;
    _manualContractEdits.clear();
    _manualPersonEdits.clear();
  }

  String _failureMessage(Object failure, {required String fallback}) {
    if (failure is AppFailure) {
      final message = failure.userMessage.trim();
      if (message.isNotEmpty) return message;
    }
    return fallback;
  }

  void _handlePermissionFailure(Object failure) {
    if (failure is AppFailure &&
        (failure.kind == FailureKind.forbidden ||
            failure.kind == FailureKind.unauthorized)) {
      _failure = PersonnelFailure(
        failure.kind == FailureKind.unauthorized
            ? PersonnelFailureKind.unauthenticated
            : PersonnelFailureKind.forbidden,
        message: failure.userMessage,
      );
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _userEpoch += 1;
    _fileEpoch += 1;
    _uploadEpoch += 1;
    _recognitionEpoch += 1;
    super.dispose();
  }

  void _update(PersonnelFormValues values, PersonnelField field) {
    _values = values;
    if (_fieldErrors.containsKey(field)) {
      final Map<PersonnelField, String> next = Map<PersonnelField, String>.from(
        _fieldErrors,
      );
      next.remove(field);
      _fieldErrors = next;
    }
    _failure = null;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }
}
