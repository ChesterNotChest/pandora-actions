import 'package:pandora_actions/core/time/business_time.dart';

import 'personnel_models.dart';

/// 字段级校验 —— 纯函数，表单控制器与测试共用同一套规则。
///
/// 口径与服务端 `UserService` 对齐（`backend--user`）：
/// - 姓名：必填（去首尾空白后非空）、单行，最多 **64 个 Unicode 代码点**；
/// - 身份证号：可留空；非空时为 **18 位**，前 17 位数字，末位数字或 `X`
///   （小写 `x` 按大写归一，与服务端一致）；
/// - 邮箱：可留空；非空时需符合单个 `@` 的地址形状，长度不超过 **128**；
/// - 生日：可留空；非空时不得晚于今天，也不得早于 **1900-01-01**；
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

  /// 邮箱长度上限，与服务端列宽一致。
  static const int maxEmailLength = 128;

  /// 生日的合理下界：早于它一律视为录入错误，不是「更早出生」。
  static final DateTime minBirthday = DateTime(1900, 1, 1);

  static const String _nameTooLong = '姓名最多 64 个字符。';
  static const String _phoneTooLong = '电话号码最多 32 个字符。';
  static const String _idCardShape = '身份证号需为 18 位，前 17 位为数字，末位为数字或 X。';
  static const String _emailShape = '邮箱格式不正确，请填写如 name@example.com 的地址。';
  static const String _birthdayTooLate = '生日不能晚于今天。';
  static const String _birthdayTooEarly = '生日不能早于 1900-01-01。';

  static final RegExp _controlCharacters = RegExp(r'[\x00-\x1F\x7F]');

  /// 身份证号形状：17 位数字 + 数字或大写 `X`（归一后）。
  static final RegExp _idCardPattern = RegExp(r'^\d{17}[\dX]$');

  /// 邮箱形状：与服务端同一条正则 —— 单个 `@`，域名含点号，顶级域至少两位字母。
  static final RegExp _emailPattern = RegExp(
    r'^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$',
  );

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

  /// 身份证号的归一读法：去首尾空白并转大写（末位 `x` → `X`）。
  static String normalizeIdCard(String raw) => raw.trim().toUpperCase();

  /// 身份证号：可留空；非空时须为 18 位，末位可为 `X`。
  ///
  /// 只做形状校验，不校验末位校验码 —— 那判定的是号码真伪，不是登记要求。
  static String? validateIdCard(String raw) {
    final String value = normalizeIdCard(raw);
    if (value.isEmpty) return null;
    if (!_idCardPattern.hasMatch(value)) return _idCardShape;
    return null;
  }

  /// 邮箱：可留空；非空时须符合单个 `@` 的地址形状。
  static String? validateEmail(String raw) {
    final String value = raw.trim();
    if (value.isEmpty) return null;
    if (value.length > maxEmailLength || !_emailPattern.hasMatch(value)) {
      return _emailShape;
    }
    return null;
  }

  /// 生日：可留空；非空时不得晚于 [today]，不得早于 1900-01-01。
  ///
  /// 只比较日历日组件，不做时区换算：生日是日历日期，不是时刻。
  /// 「今天」取**业务时区**（`BUSINESS_ZONE`，默认 +08:00），不是设备本地日 ——
  /// 设备与业务时区不同时，本地日会把业务当天误判成「未来」。
  /// [today] 供测试注入。
  static String? validateBirthday(DateTime? value, {DateTime? today}) {
    if (value == null) return null;
    final DateTime date = DateTime(value.year, value.month, value.day);
    final DateTime now = today ?? BusinessTime.fromEnvironment().today();
    final DateTime limit = DateTime(now.year, now.month, now.day);
    if (date.isAfter(limit)) return _birthdayTooLate;
    if (date.isBefore(minBirthday)) return _birthdayTooEarly;
    return null;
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
    required String idCard,
    required String email,
    DateTime? birthday,
    required PositionName? position,
    required String phone,
    MbtiType? mbti,
    DateTime? today,
  }) {
    final Map<PersonnelField, String> errors = <PersonnelField, String>{};
    final String? nameError = validateName(name);
    if (nameError != null) errors[PersonnelField.name] = nameError;
    final String? idCardError = validateIdCard(idCard);
    if (idCardError != null) errors[PersonnelField.idCard] = idCardError;
    final String? emailError = validateEmail(email);
    if (emailError != null) errors[PersonnelField.email] = emailError;
    final String? birthdayError = validateBirthday(birthday, today: today);
    if (birthdayError != null) errors[PersonnelField.birthday] = birthdayError;
    final String? positionError = validatePosition(position);
    if (positionError != null) errors[PersonnelField.position] = positionError;
    final String? phoneError = validatePhone(phone);
    if (phoneError != null) errors[PersonnelField.phone] = phoneError;
    final String? mbtiError = validateMbti(mbti);
    if (mbtiError != null) errors[PersonnelField.mbti] = mbtiError;
    return errors;
  }
}
