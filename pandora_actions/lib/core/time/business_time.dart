/// 业务时区配置或业务时间换算失败。
///
/// 时间配置错误必须让启动明确失败：不允许悄悄退回某个时区，否则业务日期、
/// 跨日/跨月边界与后端判定会静默不一致。
class BusinessTimeConfigurationException implements Exception {
  const BusinessTimeConfigurationException(this.message);

  final String message;

  @override
  String toString() => 'BusinessTimeConfigurationException: $message';
}

/// 统一业务时区编解码。
///
/// ## 两种值，边界必须分清
///
/// * **UTC 瞬时**：真实时间轴上的时刻，用于 API 收发、认证有效期等绝对时刻。
/// * **业务墙钟**：`DateTime.utc` 承载年/月/日/时/分/秒组件，但这些组件是
///   `PANDORA_TIME_ZONE` 下的墙钟值。例如业务时区 `+08:00` 时，UTC
///   `2026-10-01T01:00Z` 的业务墙钟是 `DateTime.utc(2026, 10, 1, 9)`。
///
/// Dart 的 `DateTime.isUtc` 只区分「UTC」与「主机本地」，无法表达固定偏移
/// 时区。因此本类内部统一以 `DateTime.utc` 的组件承载业务墙钟，任何页面都
/// 不得对墙钟调用 `toLocal()` 或把墙钟直接当 UTC 瞬时使用。
///
/// 日期字段（`journalDate` / `reportDate` / 任务日期筛选等）是**业务日历日**，
/// 只用年月日组件，不做 UTC 偏移；本类用 [dateOnly] 构造 UTC 标记的日历日，
/// 日期加减与比较都基于组件，不依赖运行设备时区。
class BusinessTime {
  const BusinessTime(this.offset);

  /// 后端与前端默认业务时区：UTC+08:00。
  static const Duration defaultOffset = Duration(hours: 8);

  /// 默认时区配置文本。
  static const String defaultConfig = '+08:00';

  /// 默认业务时区实例（不读取编译期配置，供常量上下文使用）。
  static const BusinessTime defaults = BusinessTime(defaultOffset);

  /// 相对 UTC 的固定偏移；不使用夏令时。
  final Duration offset;

  /// 业务时区配置文本，规范化为 `±HH:MM`。
  String get configLabel {
    final int totalMinutes = offset.inMinutes;
    final String sign = totalMinutes < 0 ? '-' : '+';
    final int absolute = totalMinutes.abs();
    final String hours = (absolute ~/ 60).toString().padLeft(2, '0');
    final String minutes = (absolute % 60).toString().padLeft(2, '0');
    return '$sign$hours:$minutes';
  }

  /// 解析构建配置 `PANDORA_TIME_ZONE`。
  ///
  /// 只接受固定偏移 `±HH:MM`：支持 `+08:00`、`+00:00`、`-05:00`、`+05:30`
  /// 等；`UTC+8`、`+8:00`、空串或超出 `-12:00..+14:00` 的值明确失败。
  factory BusinessTime.parseOffset(String raw) {
    final String text = raw.trim();
    final RegExpMatch? match = RegExp(r'^([+-])(\d{2}):(\d{2})$')
        .firstMatch(text);
    if (match == null) {
      throw BusinessTimeConfigurationException(
        'PANDORA_TIME_ZONE 必须是 ±HH:MM 形式的 UTC 偏移（例如 +08:00），'
        '当前值：${_describe(raw)}。',
      );
    }
    final int hours = int.parse(match.group(2)!);
    final int minutes = int.parse(match.group(3)!);
    if (minutes > 59) {
      throw BusinessTimeConfigurationException(
        'PANDORA_TIME_ZONE 的分钟必须在 00..59，当前值：${_describe(raw)}。',
      );
    }
    final int sign = match.group(1) == '-' ? -1 : 1;
    final int totalMinutes = sign * (hours * 60 + minutes);
    if (totalMinutes < -12 * 60 || totalMinutes > 14 * 60) {
      throw BusinessTimeConfigurationException(
        'PANDORA_TIME_ZONE 必须在 -12:00..+14:00 之间，当前值：${_describe(raw)}。',
      );
    }
    return BusinessTime(Duration(minutes: totalMinutes));
  }

  /// 从 `--dart-define` 映射读取业务时区。
  ///
  /// 缺少配置键时使用 [defaultConfig]；键存在但为空或非法时明确失败。
  factory BusinessTime.fromDefines(Map<String, String> defines) {
    if (!defines.containsKey('PANDORA_TIME_ZONE')) {
      return defaults;
    }
    return BusinessTime.parseOffset(defines['PANDORA_TIME_ZONE'] ?? '');
  }

  /// 从编译期 `PANDORA_TIME_ZONE` 读取（默认 `+08:00`）。
  factory BusinessTime.fromEnvironment() {
    const String raw = String.fromEnvironment(
      'PANDORA_TIME_ZONE',
      defaultValue: defaultConfig,
    );
    return BusinessTime.parseOffset(raw);
  }

  static String _describe(String raw) =>
      raw.isEmpty ? '<空>' : '"${raw.replaceAll('\n', ' ')}"';

  /// 把 UTC 瞬时换算为业务墙钟（`DateTime.utc` 组件）。
  ///
  /// API 统一毫秒精度（最多 3 位小数），墙钟也截到毫秒，避免界面值带着
  /// 微秒而在编码时生成 6 位小数。
  DateTime toWall(DateTime instant) {
    final DateTime shifted = instant.toUtc().add(offset);
    return DateTime.utc(
      shifted.year,
      shifted.month,
      shifted.day,
      shifted.hour,
      shifted.minute,
      shifted.second,
      shifted.millisecond,
    );
  }

  /// 把业务墙钟换算为 UTC 瞬时（毫秒精度）。
  DateTime toInstant(DateTime wall) {
    final DateTime asUtc = DateTime.utc(
      wall.year,
      wall.month,
      wall.day,
      wall.hour,
      wall.minute,
      wall.second,
      wall.millisecond,
    );
    return asUtc.subtract(offset);
  }

  /// 当前业务墙钟。
  DateTime nowWall([DateTime Function()? clock]) =>
      toWall((clock ?? DateTime.now)());

  /// 某个 UTC 瞬时所属的业务日历日（UTC 标记、只含年月日）。
  DateTime dateOfInstant(DateTime instant) => dateOnly(toWall(instant));

  /// 后端时刻字段 → 业务日历日（只换算一次）。
  DateTime dateOfApiInstant(Object? raw, {String field = '时刻'}) =>
      dateOnly(parseInstant(raw, field: field));

  /// 当前业务日历日。
  DateTime today([DateTime Function()? clock]) =>
      dateOfInstant((clock ?? DateTime.now)());

  /// 业务日历日（UTC 标记、只含年月日）。
  ///
  /// 只取组件；输入是本地 / UTC 标记都不影响结果，也绝不按主机时区再换算。
  static DateTime dateOnly(DateTime value) =>
      DateTime.utc(value.year, value.month, value.day);

  /// 业务日历日的零点墙钟。
  DateTime startOfBusinessDay(DateTime date) =>
      DateTime.utc(date.year, date.month, date.day);

  /// 业务日历日的最后一毫秒墙钟（23:59:59.999，后端允许的最大精度）。
  DateTime endOfBusinessDay(DateTime date) =>
      DateTime.utc(date.year, date.month, date.day, 23, 59, 59, 999);

  /// 业务日历日 `YYYY-MM-DD` 查询参数。
  String dateToApi(DateTime date) {
    final String year = date.year.toString().padLeft(4, '0');
    final String month = date.month.toString().padLeft(2, '0');
    final String day = date.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  /// 业务年月 `YYYY-MM` 查询参数。
  String yearMonthToApi(DateTime date) {
    final String year = date.year.toString().padLeft(4, '0');
    final String month = date.month.toString().padLeft(2, '0');
    return '$year-$month';
  }

  /// 业务日历日起点换算成 UTC ISO `Z`（用于日期范围开始）。
  String businessDayStartToApi(DateTime date) =>
      instantToApi(toInstant(startOfBusinessDay(date)));

  /// 业务日历日终点换算成 UTC ISO `Z`（用于闭区间日期范围结束）。
  String businessDayEndToApi(DateTime date) =>
      instantToApi(toInstant(endOfBusinessDay(date)));

  /// 绝对瞬时编码成显式 UTC ISO `Z`，小数秒固定 3 位毫秒。
  ///
  /// 显式格式化而不是直接 [DateTime.toIso8601String]：后者在微秒非零时会输出
  /// 6 位小数，超出后端契约（最多 3 位，响应固定 3 位）。
  String instantToApi(DateTime instant) {
    final DateTime utc = instant.toUtc();
    String two(int value) => value.toString().padLeft(2, '0');
    final String year = utc.year.toString().padLeft(4, '0');
    final String millisecond = utc.millisecond.toString().padLeft(3, '0');
    return '$year-${two(utc.month)}-${two(utc.day)}T'
        '${two(utc.hour)}:${two(utc.minute)}:${two(utc.second)}.'
        '${millisecond}Z';
  }

  /// 业务墙钟编码成显式 UTC ISO `Z`。
  String wallToApi(DateTime wall) => instantToApi(toInstant(wall));

  /// 解析后端时刻字段为业务墙钟。
  ///
  /// 后端契约要求 ISO 8601 显式偏移（通常 `Z`）；输入带显式偏移时先归一为
  /// UTC 瞬时，再按配置业务时区换成墙钟。无偏移时刻明确拒绝，
  /// 绝不使用运行设备时区解释。
  DateTime parseInstant(Object? raw, {String field = '时刻'}) {
    if (raw is String) {
      final String text = raw.trim();
      if (!_hasExplicitOffset(text)) {
        throw BusinessTimeConfigurationException(
          '$field 必须带显式 UTC 偏移（Z 或 ±HH:MM），当前值：${_describe(raw)}。',
        );
      }
      if (_fractionalDigits(text) > 3) {
        throw BusinessTimeConfigurationException(
          '$field 的小数秒最多 3 位（毫秒），当前值：${_describe(raw)}。',
        );
      }
      final DateTime? parsed = DateTime.tryParse(text);
      if (parsed == null) {
        throw BusinessTimeConfigurationException('$field 不是合法的日期时刻。');
      }
      return toWall(parsed);
    }
    if (raw is DateTime) {
      if (!raw.isUtc) {
        throw BusinessTimeConfigurationException(
          '$field 必须带显式 UTC 偏移（Z 或 ±HH:MM），不能使用设备本地时间。',
        );
      }
      if (raw.microsecond != 0) {
        throw BusinessTimeConfigurationException(
          '$field 的小数秒最多 3 位（毫秒），当前值含微秒。',
        );
      }
      return toWall(raw);
    }
    throw BusinessTimeConfigurationException('$field 不是合法的日期时刻。');
  }

  /// 解析后端日期字段 `YYYY-MM-DD` 为业务日历日。
  DateTime parseDate(Object? raw, {String field = '日期'}) {
    if (raw is DateTime) {
      // 日期字段没有时刻语义：只取后端给出的年月日。
      return dateOnly(raw);
    }
    if (raw is String) {
      final String text = raw.trim();
      final RegExpMatch? match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$')
          .firstMatch(text);
      if (match != null) {
        final DateTime parsed = DateTime.utc(
          int.parse(match.group(1)!),
          int.parse(match.group(2)!),
          int.parse(match.group(3)!),
        );
        if (parsed.year == int.parse(match.group(1)!) &&
            parsed.month == int.parse(match.group(2)!) &&
            parsed.day == int.parse(match.group(3)!)) {
          return parsed;
        }
      }
    }
    throw BusinessTimeConfigurationException('$field 不是合法的业务日期（YYYY-MM-DD）。');
  }

  /// 可空版本：`null` 返回 `null`，其余错误仍明确抛出。
  DateTime? parseInstantOrNull(Object? raw, {String field = '时刻'}) =>
      raw == null ? null : parseInstant(raw, field: field);

  /// 可空版本：`null` 返回 `null`，其余错误仍明确抛出。
  DateTime? parseDateOrNull(Object? raw, {String field = '日期'}) =>
      raw == null ? null : parseDate(raw, field: field);

  static bool _hasExplicitOffset(String raw) {
    final String text = raw.trim();
    return text.endsWith('Z') || RegExp(r'[+-]\d{2}:\d{2}$').hasMatch(text);
  }

  static int _fractionalDigits(String raw) {
    final RegExpMatch? match = RegExp(
      r'T\d{2}:\d{2}:\d{2}(?:\.(\d+))?(?:Z|[+-]\d{2}:\d{2})$',
    ).firstMatch(raw.trim());
    if (match == null) return 0;
    return match.group(1)?.length ?? 0;
  }

  @override
  bool operator ==(Object other) =>
      other is BusinessTime && other.offset == offset;

  @override
  int get hashCode => offset.hashCode;

  @override
  String toString() => 'BusinessTime($configLabel)';
}
