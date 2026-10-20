/// 日历的日期计算 —— 纯函数，不依赖 Widget，可独立单测。
///
/// 规则：周从**周一**开始、周日结束；月视图按**整月七列网格**铺开
/// （从当月 1 日所在周的周一开始，到当月最后一天所在周的周日结束），
/// 因此相邻月份的日期格也在网格内且位置固定 —— 加载、失败、有数据三态一致。
///
/// 日期格式化一律引用 `frontend--design-language` 的 `AppDate`，
/// 不在本页另写一套日期写法。
library;

import 'package:flutter/foundation.dart';

import '../../../core/theme/app_theme.dart';

/// 月视图网格中的一格。
@immutable
class CalendarMonthCell {
  const CalendarMonthCell({required this.day, required this.inMonth});

  /// 该格日期（日粒度）。
  final DateTime day;

  /// 是否属于当前显示月份（相邻月份的日期也在网格里，位置固定）。
  final bool inMonth;

  @override
  bool operator ==(Object other) =>
      other is CalendarMonthCell &&
      other.day == day &&
      other.inMonth == inMonth;

  @override
  int get hashCode => Object.hash(day, inMonth);

  @override
  String toString() => 'CalendarMonthCell(${AppDate.dayShort(day)}, $inMonth)';
}

/// 整月七列网格。
@immutable
class CalendarMonthGrid {
  const CalendarMonthGrid({required this.month, required this.days});

  /// 显示月份（当月 1 日，零时刻）。
  final DateTime month;

  /// 网格内全部日期，长度是 7 的倍数，第一个是当月 1 日所在周的周一。
  final List<DateTime> days;

  /// 网格覆盖的行数（4～6 周）。
  int get weekCount => days.length ~/ 7;

  /// 网格首日（周一）。
  DateTime get start => days.first;

  /// 网格末日（周日）。
  DateTime get end => days.last;

  /// 网格全部格子。
  List<CalendarMonthCell> get cells => <CalendarMonthCell>[
    for (final DateTime day in days)
      CalendarMonthCell(
        day: day,
        inMonth: CalendarDateMath.isSameMonth(day, month),
      ),
  ];

  /// 网格是否覆盖该日期。
  bool contains(DateTime day) {
    final DateTime value = AppDate.dateOnly(day);
    return !value.isBefore(start) && !value.isAfter(end);
  }

  @override
  String toString() =>
      'CalendarMonthGrid(${AppDate.month(month)}, ${days.length} 天)';
}

/// 日历日期计算。
class CalendarDateMath {
  const CalendarDateMath._();

  /// 一周七天。
  static const int daysPerWeek = 7;

  /// 去掉时间部分（统一走 `AppDate`，避免两套「同一天」判断）。
  static DateTime dateOnly(DateTime value) => AppDate.dateOnly(value);

  /// 该日期所在周的周一（零时刻）。
  static DateTime startOfWeek(DateTime value) => AppDate.startOfWeek(value);

  /// 该日期所在月的 1 日（零时刻）。
  static DateTime startOfMonth(DateTime value) => AppDate.startOfMonth(value);

  /// 是否同一天。
  static bool isSameDay(DateTime a, DateTime b) => AppDate.isSameDay(a, b);

  /// 是否同一月（按月粒度比较）。
  static bool isSameMonth(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month;

  /// 日期加法：按「年月日」构造，跨夏令时不会少/多一小时。
  static DateTime addDays(DateTime date, int days) =>
      DateTime.utc(date.year, date.month, date.day + days);

  /// 月份加法（`delta` 可为负）。
  static DateTime addMonths(DateTime month, int delta) {
    final int zeroBased = month.year * 12 + (month.month - 1) + delta;
    final int year = (zeroBased / 12).floor();
    final int monthIndex = zeroBased - year * 12; // 0..11
    return DateTime.utc(year, monthIndex + 1);
  }

  /// 该月天数。
  static int daysInMonth(int year, int month) =>
      DateTime.utc(year, month + 1, 0).day;

  /// 该月最后一天（业务日历日）。
  static DateTime lastDayOfMonth(DateTime month) => DateTime.utc(
    month.year,
    month.month,
    daysInMonth(month.year, month.month),
  );

  /// 该日期所在周（周一至周日，连续七天）。
  static List<DateTime> weekDays(DateTime anyDayInWeek) {
    final DateTime monday = startOfWeek(anyDayInWeek);
    return List<DateTime>.unmodifiable(<DateTime>[
      for (int i = 0; i < daysPerWeek; i++) addDays(monday, i),
    ]);
  }

  /// 整月七列网格：从当月 1 日所在周的周一开始，到最后一天所在周的周日结束。
  static CalendarMonthGrid monthGrid(DateTime month) {
    final DateTime first = startOfMonth(month);
    final DateTime last = lastDayOfMonth(first);
    final DateTime gridStart = startOfWeek(first);
    final DateTime gridEnd = addDays(startOfWeek(last), daysPerWeek - 1);
    final int total = gridEnd.difference(gridStart).inDays + 1;
    return CalendarMonthGrid(
      month: first,
      days: List<DateTime>.unmodifiable(<DateTime>[
        for (int i = 0; i < total; i++) addDays(gridStart, i),
      ]),
    );
  }
}
