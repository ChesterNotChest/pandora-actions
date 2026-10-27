import 'package:flutter/foundation.dart';
import 'package:pandora_actions/core/time/business_time.dart';

/// 业务日期（`PANDORA_TIME_ZONE`，默认 `+08:00`）。
///
/// `backend--journal` 明确：日志以**服务端配置的业务日期**确定归属，
/// 「客户端本地日期不作为写入判据」。因此页面判定「今天」时也不能直接用设备
/// 本地日期：设备时区被改过（或运行在其它时区）时，本地日期可能比业务日期早/晚
/// 一天，会把「跨日拒绝」判错。
///
/// 本类只做时间换算，不承担任何显示格式：日期文案一律取 `core/theme` 的
/// `AppDate.day`，避免出现第二套 `YYYY.MM.DD 周X` 写法。
class JournalBusinessDay {
  const JournalBusinessDay._();

  /// 向后兼容的默认偏移（与构建配置默认一致）。
  static const Duration utcOffset = BusinessTime.defaultOffset;

  /// 取业务日历日（UTC 标记，只含年月日）。
  static DateTime dateOnly(DateTime value) => BusinessTime.dateOnly(value);

  /// 某个 UTC 瞬时归属的业务日历日。
  ///
  /// 可注入 [time] 使用构建配置之外的业务时区（测试）。
  static DateTime businessDateOf(DateTime instant, {BusinessTime? time}) =>
      (time ?? BusinessTime.fromEnvironment()).dateOfInstant(instant);

  /// 是否同一业务日（只比年月日，不比时刻与时间戳）。
  static bool isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  /// 目标日是否就是当前业务日（只有今天允许修改已有日志/正文）。
  static bool isToday(DateTime date, DateTime today) => isSameDay(date, today);

  /// 目标日是否落在补写窗口的 D-1/D-2（只允许创建缺失日志）。
  static bool canBackfill(DateTime date, DateTime today) {
    final int age = _ageInBusinessDays(date, today);
    return age == 1 || age == 2;
  }

  /// 目标日是否仍在 D-2 至 D 的写入窗口内（用于跨日复核）。
  ///
  /// 今天由 [isToday] 单独处理；本方法只表示「不能未来、也不能早于 D-2」。
  static bool isWithinWriteWindow(DateTime date, DateTime today) {
    final int age = _ageInBusinessDays(date, today);
    return age >= 0 && age <= 2;
  }

  static int _ageInBusinessDays(DateTime date, DateTime today) {
    final DateTime day = DateTime.utc(date.year, date.month, date.day);
    final DateTime current = DateTime.utc(today.year, today.month, today.day);
    return current.difference(day).inDays;
  }
}

/// 当前时刻的来源。
///
/// 抽成 port 是为了让「跨业务日拒绝」可以被真实测试：固定时钟注入后，
/// 页面在业务日界前后的行为可复现，不依赖跑测试的机器时间。
abstract interface class JournalClock {
  /// 当前 UTC 瞬时时刻（内部会按业务时区取日）。
  DateTime now();
}

/// 生产默认时钟。
class SystemJournalClock implements JournalClock {
  const SystemJournalClock();

  @override
  DateTime now() => DateTime.now();
}

/// 固定瞬时时刻的时钟（跨日、时区与过期响应测试）。
@immutable
class FixedJournalClock implements JournalClock {
  const FixedJournalClock(this.instant);

  /// 固定返回的时刻。
  final DateTime instant;

  @override
  DateTime now() => instant;
}
