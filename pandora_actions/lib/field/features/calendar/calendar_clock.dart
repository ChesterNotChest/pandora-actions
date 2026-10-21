/// 业务时钟 —— 把「今天」固定到 `PANDORA_TIME_ZONE` 配置的业务时区。
///
/// 日历的「当前月」「今天」必须与后端业务日期同一口径；客户端本地日期不作为
/// 判据。生产默认读取编译期配置，测试通过 [now] 注入固定时刻、通过 [time]
/// 注入其它业务偏移。
library;

import 'package:pandora_actions/core/time/business_time.dart';

class CalendarClock {
  CalendarClock({
    BusinessTime? time,
    Duration? timeZoneOffset,
    DateTime Function()? now,
  }) : time =
           time ??
           (timeZoneOffset == null
               ? BusinessTime.fromEnvironment()
               : BusinessTime(timeZoneOffset)),
       _now = now ?? DateTime.now;

  /// 统一业务时区编解码。
  final BusinessTime time;

  /// 业务时区相对 UTC 的偏移（兼容既有调用）。
  Duration get timeZoneOffset => time.offset;

  final DateTime Function() _now;

  /// 此刻（UTC 瞬时）。
  DateTime now() => _now();

  /// 业务日历日（去时间的当天零点），供范围判定与展示分组使用。
  DateTime businessToday() => businessDateOf(now());

  /// 把任意 UTC 瞬时折算为业务日历日（去时间）。
  DateTime businessDateOf(DateTime moment) => time.dateOfInstant(moment);
}
