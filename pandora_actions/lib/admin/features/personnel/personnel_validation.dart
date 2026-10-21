import 'personnel_models.dart';

/// 字段级校验 —— 纯函数，表单控制器与测试共用同一套规则。
///
/// 口径依据 Q-97 已确认边界：
/// - 姓名：必填（去首尾空白后非空）、单行，最多 **64 个 Unicode 代码点**；
/// - 年龄：可留空；填写时必须是 **0–150** 的整数；变更时留空按 Q-117 保留原值，
///   `0` 是合法年龄，不是留空哨兵；
/// - 电话号码：可留空；去首尾空白后最多 **32 个 Unicode 代码点**，非空时拒绝控制字符；
///   按文本保存，保留前导零与国际区号，不做整数转换；变更时留空清除；
/// - 职位：必填（记录的身份事实，五个取值之一）；
/// - MBTI：可留空；填写时必须是标准 **16 型之一**；密码规则保持既有。
///
/// 长度按 `String.runes.length`（代码点）计算，与服务端 Java 代码点口径对齐，
/// 不按 UTF-16 代码单元或字节数计算。服务端字段级拒绝仍如实回填并保留草稿。
class PersonnelValidation {
  const PersonnelValidation._();

  /// 姓名去首尾空白后的最大 Unicode 代码点数。
  static const int maxNameCodePoints = 64;

  /// 电话号码去首尾空白后的最大 Unicode 代码点数。
  static const int maxPhoneCodePoints = 32;

  /// 年龄允许的最小值（0 是合法年龄，不是未填写）。
  static const int minAge = 0;

  /// 年龄允许的最大值。
  static const int maxAge = 150;

  static const String _nameTooLong = '姓名最多 64 个字符。';
  static const String _phoneTooLong = '电话号码最多 32 个字符。';
  static const String _ageOutOfRange = '年龄需为 0–150 的整数。';

  static final RegExp _controlCharacters = RegExp(r'[\x00-\x1F\x7F]');
  static final RegExp _digitsOnly = RegExp(r'^[0-9]+$');

  /// 登录名：新增人员时必填、单行；编辑时身份字段不可改写。
  ///
  /// 服务端以登录名作为唯一键，必须由管理员在录入时给出；前端只做必填与单行
  /// 结构检查，重复冲突由服务端 `STATE_CONFLICT` 如实返回。
  static String? validateUsername(String raw) {
    final String value = raw.trim();
    if (value.isEmpty) return '请填写登录名。';
    if (_controlCharacters.hasMatch(value)) return '登录名不能包含换行或控制字符。';
    return null;
  }

  /// 姓名：必填、单行；trim 后最多 64 个 Unicode 代码点。
  static String? validateName(String raw) {
    final String value = raw.trim();
    if (value.isEmpty) return '请填写姓名。';
    if (_controlCharacters.hasMatch(value)) return '姓名不能包含换行或控制字符。';
    if (value.runes.length > maxNameCodePoints) return _nameTooLong;
    return null;
  }

  /// 年龄：可留空；填写时必须是 0–150 的整数。
  ///
  /// 0 是合法年龄，不是未填写哨兵；留空在编辑时由服务端按 Q-117 保留原年龄。
  static String? validateAge(String raw) {
    final String value = raw.trim();
    if (value.isEmpty) return null;
    if (parseAge(value) == null) return _ageOutOfRange;
    return null;
  }

  /// 解析年龄；留空、非整数或超出 0–150 返回 `null`。
  ///
  /// 新增时 `null` 表示未填写；变更时 `null` 由服务端按 Q-117 保留原年龄，
  /// 不能被解释为清空，也不能把 `0` 当留空。
  static int? parseAge(String raw) {
    final String value = raw.trim();
    if (!_digitsOnly.hasMatch(value)) return null;
    final int? parsed = int.tryParse(value);
    if (parsed == null || parsed < minAge || parsed > maxAge) return null;
    return parsed;
  }

  /// 职位：必填，取 `backend--user` 的五值之一。
  static String? validatePosition(PositionName? value) {
    if (value == null) return '请选择职位。';
    return null;
  }

  /// 电话号码：可留空；trim 后最多 32 个 Unicode 代码点。
  ///
  /// 按文本保存，保留前导零与区号，不做整数转换；非空时拒绝控制字符。
  static String? validatePhone(String raw) {
    final String value = raw.trim();
    if (value.isEmpty) return null;
    if (_controlCharacters.hasMatch(value)) return '电话号码不能包含换行或控制字符。';
    if (value.runes.length > maxPhoneCodePoints) return _phoneTooLong;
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
