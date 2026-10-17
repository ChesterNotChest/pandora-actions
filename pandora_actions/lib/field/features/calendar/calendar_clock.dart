/// 业务时钟 —— 把「今天」固定到后端使用的业务时区（东八区）。
///
/// `backend--task` 的完成率按东八区自然月统计；日历的「当前月」「今天」必须用
/// 同一口径，否则跨时区或跨零点时会出现「回到本月」跳到了昨天所在的月份。
/// 客户端本地日期不作为判据。测试通过 [now] 注入固定时刻。
library;

/// 东八区业务时钟。
class CalendarClock {
  CalendarClock({
    this.timeZoneOffset = const Duration(hours: 8),
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  /// 业务时区相对 UTC 的偏移。
  final Duration timeZoneOffset;

  final DateTime Function() _now;

  /// 此刻。
  DateTime now() => _now();

  /// 业务日期（去时间的当天零点），供范围判定与展示分组使用。
  DateTime businessToday() => businessDateOf(now());

  /// 把任意时刻折算为业务时区下的日期（去时间）。
  DateTime businessDateOf(DateTime moment) {
    final DateTime shifted = moment.toUtc().add(timeZoneOffset);
    return DateTime(shifted.year, shifted.month, shifted.day);
  }
}
