/// 员工端公共节假日日历的**应用层视图数据**。
///
/// 数据来自公共只读接口
/// `GET /api/holiday-calendar?from=YYYY-MM-DD&to=YYYY-MM-DD`
/// （左闭右开）。本文件只保留页面真正需要的事实，不复制后端 DTO、来源证据或
/// 第三方响应结构；真实映射集中在
/// `api/holiday_api_repository.dart`，生成客户端就绪后只需替换该适配器的传输调用。
///
/// 关键约束：
/// * `UNKNOWN` 与缺失日期都不产生「休／班」标记，绝不按星期猜测；
/// * `HOLIDAY_REST` 才是公告放假日，`WEEKEND_REST` 只是普通周末，不显示「休」；
/// * 周末颜色由 `day.weekday` 决定，与本文件的 [HolidayCalendarKind] 无关。
library;

import 'package:flutter/foundation.dart';

/// 公共节假日日历的日类型，与后端契约的 `kind` 对齐。
enum HolidayCalendarKind {
  /// 公告安排的休息日，可能落在工作日或周末。
  holidayRest,

  /// 公告补班／调休上班日，通常落在周末。
  makeupWork,

  /// 普通工作日。
  regularWork,

  /// 普通周末。
  weekendRest,

  /// 没有可信覆盖、请求失败或响应无法识别的日期。
  unknown;

  /// 把接口字符串映射成领域枚举。
  ///
  /// 无法识别的字面量返回 [unknown]，不抛异常也不猜测；这样新增枚举值时
  /// 旧客户端只会少显示标记，不会误标。
  static HolidayCalendarKind fromWire(Object? raw) {
    if (raw is! String) return unknown;
    switch (raw.trim().toUpperCase()) {
      case 'HOLIDAY_REST':
        return holidayRest;
      case 'MAKEUP_WORK':
        return makeupWork;
      case 'REGULAR_WORK':
        return regularWork;
      case 'WEEKEND_REST':
        return weekendRest;
      case 'UNKNOWN':
        return unknown;
      default:
        return unknown;
    }
  }

  /// 该类型应显示的日期旁标记；普通日、普通周末与未知都为 null。
  CalendarHolidayMark? get mark => switch (this) {
    HolidayCalendarKind.holidayRest => CalendarHolidayMark.rest,
    HolidayCalendarKind.makeupWork => CalendarHolidayMark.work,
    HolidayCalendarKind.regularWork ||
    HolidayCalendarKind.weekendRest ||
    HolidayCalendarKind.unknown => null,
  };
}

/// 日期旁的「休」/「班」标记。
enum CalendarHolidayMark {
  rest,
  work;

  /// 可见的单个汉字。
  String get label => switch (this) {
    CalendarHolidayMark.rest => '休',
    CalendarHolidayMark.work => '班',
  };

  /// 读屏时使用的完整说明。
  String get semanticsLabel => switch (this) {
    CalendarHolidayMark.rest => '休息日',
    CalendarHolidayMark.work => '补班日',
  };
}

/// 某一个业务日的公共日历结果。
@immutable
class HolidayCalendarDay {
  const HolidayCalendarDay({required this.date, required this.kind, this.name});

  /// 业务日期（UTC 承载的年月日，零时刻）。
  final DateTime date;

  final HolidayCalendarKind kind;

  /// 公告中的节日／补班名称；普通日与未知为 null。仅用于辅助语义，不改变标记。
  final String? name;

  /// 该日期是否有可信分类。
  bool get isKnown => kind != HolidayCalendarKind.unknown;

  /// 是否应显示「休／班」。
  CalendarHolidayMark? get mark => kind.mark;

  @override
  bool operator ==(Object other) =>
      other is HolidayCalendarDay &&
      other.date == date &&
      other.kind == kind &&
      other.name == name;

  @override
  int get hashCode => Object.hash(date, kind, name);

  @override
  String toString() =>
      'HolidayCalendarDay(${date.toIso8601String()}, '
      '${kind.name}${name == null ? '' : ', $name'})';
}
