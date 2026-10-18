import 'package:flutter/foundation.dart';

/// 东八区业务日期（UTC+08:00）。
///
/// `backend--journal` 明确：日志以**服务端配置的东八区业务日期**确定归属，
/// 「客户端本地日期不作为写入判据」。因此页面判定「今天」时也不能直接用设备
/// 本地日期：设备时区被改过（或运行在其它时区）时，本地日期可能比业务日期早/晚
/// 一天，会把「跨日拒绝」判错。
///
/// 本类只做时间换算，不承担任何显示格式：日期文案一律取 `core/theme` 的
/// `AppDate.day`，避免出现第二套 `YYYY.MM.DD 周X` 写法。
class JournalBusinessDay {
  const JournalBusinessDay._();

  /// 业务时区相对 UTC 的偏移。
  static const Duration utcOffset = Duration(hours: 8);

  /// 取日粒度（去掉时间部分）。
  static DateTime dateOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  /// 某个瞬时时刻归属的东八区业务日期。
  static DateTime businessDateOf(DateTime instant) {
    final DateTime shifted = instant.toUtc().add(utcOffset);
    return DateTime(shifted.year, shifted.month, shifted.day);
  }

  /// 是否同一业务日（只比年月日，不比时刻与时间戳）。
  static bool isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}

/// 当前时刻的来源。
///
/// 抽成 port 是为了让「东八跨日拒绝」可以被真实测试：固定时钟注入后，
/// 页面在业务日界前后的行为可复现，不依赖跑测试的机器时间。
abstract interface class JournalClock {
  /// 当前瞬时时刻（可带时区，内部会转 UTC 再按东八区取日）。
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
