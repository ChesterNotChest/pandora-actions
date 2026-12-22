import 'package:pandora_actions/core/identity/china_identity_rules.dart';

import 'personnel_models.dart';

/// 字段级校验 —— 纯函数，表单控制器与测试共用同一套规则。
///
/// 员工资料录入规则，与服务端字段校验保持一致：
/// - 姓名：必填（去首尾空白后非空）、单行，最多 **32 个 Unicode 代码点**；
///   只允许汉字与间隔号 `·`，字母、数字、空格、连字符与撇号都拒绝；
/// - 身份证号：创建时必填；编辑原空账号可留空，原非空不可清空；非空时 18 位，
///   出生日期有效，GB 11643 校验位正确，小写 `x` 按大写归一；
/// - 邮箱：可留空；非空时需符合单个 `@` 的地址形状，长度不超过 **128**；
/// - 电话号码：可留空；非空时为 11 位中国大陆手机号；
/// - 生日只从身份证号推导，不是独立可写字段；
/// - 职位：必填（记录的身份事实，五个取值之一）；
/// - MBTI：可留空；填写时必须是标准 **16 型之一**；密码规则保持既有。
///
/// 长度按 `String.runes.length`（代码点）计算，与服务端 Java 代码点口径对齐，
/// 不按 UTF-16 代码单元或字节数计算。服务端字段级拒绝仍如实回填并保留草稿。
class PersonnelValidation {
  const PersonnelValidation._();

  /// 姓名去首尾空白后的最大 Unicode 代码点数。
  static const int maxNameCodePoints = ChinaIdentityRules.nameMaxCodePoints;

  /// 中国大陆手机号的位数。
  static const int maxPhoneCodePoints = 11;

  /// 邮箱长度上限，与服务端列宽一致。
  static const int maxEmailLength = 128;

  static final RegExp _phonePattern = RegExp(r'^1[3-9][0-9]{9}$');
  static const String _emailShape = '邮箱格式不正确，请填写如 name@example.com 的地址。';

  static final RegExp _controlCharacters = RegExp(r'[\x00-\x1F\x7F]');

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

  /// 姓名：必填、单行；trim 后最多 32 个 Unicode 代码点，只允许姓名可用字符。
  static String? validateName(String raw) =>
      ChinaIdentityRules.validateName(raw);

  /// 姓名归一：只去掉首尾空白，内部空格与连接符原样保留。
  static String normalizeName(String raw) =>
      ChinaIdentityRules.normalizeName(raw);

  /// 身份证号的归一读法：去首尾空白并转大写（末位 `x` → `X`）。
  static String normalizeIdCard(String raw) =>
      ChinaIdentityRules.normalizeIdCard(raw);

  /// 身份证号：必填、18 位、日期有效、校验位正确。
  static String? validateIdCard(String raw, {DateTime? today}) =>
      ChinaIdentityRules.validateIdCard(raw, today: today);

  /// 从身份证号推导生日；无效证件号返回 `null`，不读取独立生日字段。
  static DateTime? birthdayFromIdCard(String raw, {DateTime? today}) =>
      ChinaIdentityRules.birthdayFromIdCard(raw, today: today);

  /// 邮箱：可留空；非空时须符合单个 `@` 的地址形状。
  static String? validateEmail(String raw) {
    final String value = raw.trim();
    if (value.isEmpty) return null;
    if (value.runes.length > maxEmailLength) return '邮箱最多 128 个字符。';
    if (!_emailPattern.hasMatch(value)) {
      return _emailShape;
    }
    return null;
  }

  /// 职位：必填，取 `backend--user` 的五值之一。
  static String? validatePosition(PositionName? value) {
    if (value == null) return '请选择职位。';
    return null;
  }

  /// 电话号码：可留空；非空时须为 11 位中国大陆手机号。
  static String? validatePhone(String raw) {
    final String value = raw.trim();
    if (value.isEmpty) return null;
    if (!_phonePattern.hasMatch(value)) return '请填写 11 位中国大陆手机号。';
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
  ///
  /// [allowEmptyIdCard] 只用于编辑原有身份证号即为空的账号：保留空值并传 null 给
  /// `idCard`，由服务端保持原值。创建与原有号码非空的编辑仍要求合法证件号；
  /// 主动填写非空值时无论何种模式都按原有规则校验。
  static Map<PersonnelField, String> validateForm({
    required String name,
    required String idCard,
    required String email,
    required PositionName? position,
    required String phone,
    MbtiType? mbti,
    DateTime? today,
    bool allowEmptyIdCard = false,
  }) {
    final Map<PersonnelField, String> errors = <PersonnelField, String>{};
    final String? nameError = validateName(name);
    if (nameError != null) errors[PersonnelField.name] = nameError;
    final bool idCardEmpty = normalizeIdCard(idCard).isEmpty;
    final String? idCardError = allowEmptyIdCard && idCardEmpty
        ? null
        : validateIdCard(idCard, today: today);
    if (idCardError != null) errors[PersonnelField.idCard] = idCardError;
    final String? emailError = validateEmail(email);
    if (emailError != null) errors[PersonnelField.email] = emailError;
    final String? positionError = validatePosition(position);
    if (positionError != null) errors[PersonnelField.position] = positionError;
    final String? phoneError = validatePhone(phone);
    if (phoneError != null) errors[PersonnelField.phone] = phoneError;
    final String? mbtiError = validateMbti(mbti);
    if (mbtiError != null) errors[PersonnelField.mbti] = mbtiError;
    return errors;
  }
}
