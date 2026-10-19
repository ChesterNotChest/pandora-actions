import 'personnel_models.dart';

/// 字段级校验 —— 纯函数，表单控制器与测试共用同一套规则。
///
/// 口径依据 `QUESTIONS.md` Q-97（表单字段的可空、长度及密码策略缺少统一口径）：
/// 只保留**必要的输入结构检查**；未确认的长度上限、数值上限、可空规则与字符集限制
/// 不在前端自行阻断，服务端的字段级拒绝（`VALIDATION_FAILED`）如实回填并保留草稿。
///
/// 保留的结构检查：
/// - 姓名：必填（去首尾空白后非空）、单行；**不设长度上限**；
/// - 年龄：可留空；填写时必须是**非负整数**；**不设上限**；变更时留空保留原值；
/// - 电话号码：可留空；按文本原样保存，保留前导零与国际区号，**不做整数转换**，
///   也**不限制字符集与长度**；变更时留空清除；
/// - 职位：必填（记录的身份事实，五个取值之一）；
/// - MBTI：可留空；填写时必须是标准 **16 型之一**。
class PersonnelValidation {
  const PersonnelValidation._();

  static final RegExp _controlCharacters = RegExp(r'[\x00-\x1F\x7F]');
  static final RegExp _digitsOnly = RegExp(r'^[0-9]+$');

  /// 登录名：新增人员时必填、单行；编辑时身份字段不可改写。
  ///
  /// 服务端以登录名作为唯一键，必须由管理员在录入时给出；前端不做字符集与
  /// 长度限制，重复冲突由服务端 `STATE_CONFLICT` 如实返回。
  static String? validateUsername(String raw) {
    final String value = raw.trim();
    if (value.isEmpty) return '请填写登录名。';
    if (_controlCharacters.hasMatch(value)) return '登录名不能包含换行或控制字符。';
    return null;
  }

  /// 姓名：必填、单行；不设长度上限（长度口径未确认）。
  static String? validateName(String raw) {
    final String value = raw.trim();
    if (value.isEmpty) return '请填写姓名。';
    if (_controlCharacters.hasMatch(value)) return '姓名不能包含换行或控制字符。';
    return null;
  }

  /// 年龄：可留空；填写时必须是非负整数。不设上限。
  static String? validateAge(String raw) {
    final String value = raw.trim();
    if (value.isEmpty) return null;
    if (!_digitsOnly.hasMatch(value)) return '年龄必须是非负整数。';
    return null;
  }

  /// 解析年龄；留空或非整数返回 `null`。
  ///
  /// 新增时 `null` 表示未填写；变更时 `null` 由服务端按 Q-117 保留原年龄，
  /// 不能被解释为清空，也不能改写为 `0`。
  static int? parseAge(String raw) {
    final String value = raw.trim();
    if (!_digitsOnly.hasMatch(value)) return null;
    return int.tryParse(value);
  }

  /// 职位：必填，取 `backend--user` 的五值之一。
  static String? validatePosition(PositionName? value) {
    if (value == null) return '请选择职位。';
    return null;
  }

  /// 电话号码：可留空；按文本保存，保留前导零与区号。
  ///
  /// 不做整数转换、不限制字符集与长度；只要求是单行文本。
  static String? validatePhone(String raw) {
    final String value = raw.trim();
    if (value.isEmpty) return null;
    if (_controlCharacters.hasMatch(value)) return '电话号码不能包含换行或控制字符。';
    return null;
  }

  /// MBTI（枚举选择）：完整 16 型之一或未填写。
  static String? validateMbti(MbtiType? value) {
    // 枚举本身即合法集合；未填写（null）允许。
    if (value == null) return null;
    return MbtiType.values.contains(value) ? null : '请选择有效的 MBTI 类型。';
  }

  /// MBTI 原始文本（适配器/测试用）：必须能对上 16 型之一，未填写允许留空。
  static String? validateMbtiText(String raw) {
    final String value = raw.trim();
    if (value.isEmpty) return null;
    if (MbtiType.tryParse(value) == null) {
      return 'MBTI 需为 16 型之一（如 INTJ），或留空表示未填写。';
    }
    return null;
  }

  /// 汇总表单校验结果；返回空表表示通过。
  static Map<PersonnelField, String> validateForm({
    required String name,
    required String age,
    required PositionName? position,
    required String phone,
    MbtiType? mbti,
  }) {
    final Map<PersonnelField, String> errors = <PersonnelField, String>{};
    final String? nameError = validateName(name);
    if (nameError != null) errors[PersonnelField.name] = nameError;
    final String? ageError = validateAge(age);
    if (ageError != null) errors[PersonnelField.age] = ageError;
    final String? positionError = validatePosition(position);
    if (positionError != null) errors[PersonnelField.position] = positionError;
    final String? phoneError = validatePhone(phone);
    if (phoneError != null) errors[PersonnelField.phone] = phoneError;
    final String? mbtiError = validateMbti(mbti);
    if (mbtiError != null) errors[PersonnelField.mbti] = mbtiError;
    return errors;
  }
}
