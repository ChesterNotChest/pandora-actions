import 'package:pandora_actions/core/time/business_time.dart';

/// 员工身份字段的前端规则：姓名与大陆居民身份证号。
///
/// 这里的判定只负责录入结构与身份证校验位，不替代服务端授权、唯一性与
/// 真实身份核验。实现由管理端表单与员工端只读展示共用，避免两处口径漂移。
class ChinaIdentityRules {
  const ChinaIdentityRules._();

  /// 姓名 trim 后的最大 Unicode 代码点数。
  static const int nameMaxCodePoints = 32;

  static const String nameRequired = '请填写姓名。';
  static const String nameTooLong = '姓名最多 32 个字符。';
  static const String nameInvalid = '姓名只能包含汉字和·，不能包含字母、数字、空格、表情或控制字符。';

  static const String idCardRequired = '请填写身份证号。';
  static const String idCardShape = '身份证号需为 18 位，前 17 位为数字，末位为数字或 X。';
  static const String idCardDateInvalid = '身份证号中的出生日期无效。';
  static const String idCardChecksumInvalid = '身份证号校验位不正确。';

  static final DateTime _minBirthday = DateTime(1900, 1, 1);

  /// 姓名允许：汉字（基本区、扩展 A、兼容表意文字）与间隔号 ·。
  ///
  /// 字母、数字、空格、连字符、撇号、emoji、换行和控制字符都不在该集合内；
  /// 首尾空白由 trim 去掉。区间与服务端 `UserService.NAME_PATTERN` 保持一致。
  static final RegExp _namePattern = RegExp(
    '^[\\u3400-\\u4DBF\\u4E00-\\u9FFF\\uF900-\\uFAFF\\u00B7]+\$',
  );

  static final RegExp _idCardShapePattern = RegExp(r'^\d{17}[\dX]$');
  static final RegExp _nameControls = RegExp(
    r'[\x00-\x1F\x7F-\x9F\u2028\u2029]',
  );

  static const List<int> _weights = <int>[
    7,
    9,
    10,
    5,
    8,
    4,
    2,
    1,
    6,
    3,
    7,
    9,
    10,
    5,
    8,
    4,
    2,
  ];

  static const String _checkCodes = '10X98765432';

  /// 姓名归一：只去掉首尾空白，内部空格与连接符原样保留。
  static String normalizeName(String raw) => raw.trim();

  /// 姓名：trim 后 1..32 个 Unicode 代码点，并限制为姓名可用字符。
  static String? validateName(String raw) {
    if (_nameControls.hasMatch(raw)) return nameInvalid;
    final String value = raw.trim();
    if (value.isEmpty) return nameRequired;
    if (value.runes.length > nameMaxCodePoints) return nameTooLong;
    if (!_namePattern.hasMatch(value)) return nameInvalid;
    return null;
  }

  /// 身份证号归一：去首尾空白，末位小写 `x` 转为大写 `X`。
  static String normalizeIdCard(String raw) => raw.trim().toUpperCase();

  /// 身份证号：必填、18 位、出生日期有效且 GB 11643 校验位正确。
  ///
  /// [today] 仅供测试注入；默认取业务时区当天。出生日期不得晚于今天，也不得
  /// 早于 1900-01-01（与既有生日边界一致）。
  static String? validateIdCard(String raw, {DateTime? today}) {
    final String value = normalizeIdCard(raw);
    if (value.isEmpty) return idCardRequired;
    if (!_idCardShapePattern.hasMatch(value)) return idCardShape;

    final DateTime? birthday = _birthdayFromNormalized(value, today: today);
    if (birthday == null) return idCardDateInvalid;

    if (!_hasValidChecksum(value)) return idCardChecksumInvalid;
    return null;
  }

  /// 从合法身份证号推导生日；形状、日期或校验位任一无效时返回 `null`。
  static DateTime? birthdayFromIdCard(String raw, {DateTime? today}) {
    final String value = normalizeIdCard(raw);
    if (!_idCardShapePattern.hasMatch(value)) return null;
    final DateTime? birthday = _birthdayFromNormalized(value, today: today);
    if (birthday == null || !_hasValidChecksum(value)) return null;
    return birthday;
  }

  static DateTime? _birthdayFromNormalized(String value, {DateTime? today}) {
    final int year = int.parse(value.substring(6, 10));
    final int month = int.parse(value.substring(10, 12));
    final int day = int.parse(value.substring(12, 14));
    final DateTime date = DateTime(year, month, day);
    if (date.year != year || date.month != month || date.day != day) {
      return null;
    }

    final DateTime now = today ?? BusinessTime.fromEnvironment().today();
    final DateTime latest = DateTime(now.year, now.month, now.day);
    if (date.isAfter(latest) || date.isBefore(_minBirthday)) return null;
    return date;
  }

  static bool _hasValidChecksum(String value) {
    int sum = 0;
    for (int i = 0; i < _weights.length; i++) {
      sum += int.parse(value[i]) * _weights[i];
    }
    return _checkCodes[sum % 11] == value[17];
  }
}
