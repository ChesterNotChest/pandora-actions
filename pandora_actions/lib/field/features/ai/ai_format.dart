import 'package:pandora_actions/core/theme/app_theme.dart';

import 'ai_month.dart';

/// 日粒度显示：`YYYY.MM.DD 周X`。
///
/// 星期由该东八自然日的真实星期计算（`AppDate.day`），不是读取时间或运行环境时区
/// 推导出来的近似值。页面所有日粒度日期都走这里，避免各处各写一套格式。
String aiDayLabel(AiDay day) => AppDate.day(day.asLocalDate);

/// 月粒度显示：`YYYY.MM`。
String aiMonthLabel(AiMonth month) => AppDate.month(month.startLocalDate);
