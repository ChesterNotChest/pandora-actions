import 'package:flutter/foundation.dart';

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
    Personnel? editing,
  }) : _editing = editing,
       _values = editing == null
           ? const PersonnelFormValues(position: PositionName.staff)
           : PersonnelFormValues.from(editing);

  /// 注入的数据端口（只读字段）。
  final AdminPersonnelRepository repository;

  /// 页面级权限事实（只读字段；服务端授权不受其影响）。
  final PersonnelAccess access;

  final Personnel? _editing;

  PersonnelFormValues _values;
  Map<PersonnelField, String> _fieldErrors = <PersonnelField, String>{};
  PersonnelFailure? _failure;
  bool _submitting = false;
  bool _disposed = false;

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
  ///
  /// 判定依据是操作者是否为管理员（[PersonnelAccess.canManageOthers] 由职位派生），
  /// **不是**「能否进入人员页」；非管理员看到的是只读文本，没有输入控件。
  bool get canEditIdentity => access.canManageOthers;

  /// 变更登录名（仅新增时使用）。
  void updateUsername(String value) =>
      _update(_values.copyWith(username: value), PersonnelField.username);

  /// 变更姓名（身份字段，仅管理员可改）。
  void updateName(String value) =>
      _update(_values.copyWith(name: value), PersonnelField.name);

  /// 变更身份证号（身份字段，仅管理员可改）。留空表示清除登记。
  void updateIdCard(String value) =>
      _update(_values.copyWith(idCard: value), PersonnelField.idCard);

  /// 变更邮箱。留空表示清除登记。
  void updateEmail(String value) =>
      _update(_values.copyWith(email: value), PersonnelField.email);

  /// 变更电话号码（原样文本，不做整数转换）。
  void updatePhone(String value) =>
      _update(_values.copyWith(phone: value), PersonnelField.phone);

  /// 变更 MBTI；`null` 表示未填写。
  void updateMbti(MbtiType? value) => _update(
    value == null
        ? _values.copyWith(clearMbti: true)
        : _values.copyWith(mbti: value),
    PersonnelField.mbti,
  );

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
    _failure = null;
    _notify();
    return _fieldErrors.isEmpty;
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
    final PersonnelDraft draft = PersonnelDraft(
      username: isEditing ? '' : _values.username.trim(),
      // 编辑时姓名未变则留空：更新请求省略 realName，服务端保留存量原值。
      name: isEditing && normalizedName == _editing!.name ? '' : normalizedName,
      idCard: PersonnelValidation.normalizeIdCard(_values.idCard),
      email: _values.email.trim(),

      phone: _values.phone.trim(),
      mbti: _values.mbti,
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
      return PersonnelFormResult.submitted(
        creation.personnel,
        credential: creation.credential,
      );
    } on PersonnelFailure catch (failure) {
      _failure = failure;
      if (failure.fieldErrors.isNotEmpty) {
        _fieldErrors = Map<PersonnelField, String>.from(failure.fieldErrors);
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

  @override
  void dispose() {
    _disposed = true;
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
