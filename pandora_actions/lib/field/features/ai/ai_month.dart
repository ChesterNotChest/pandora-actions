import 'package:flutter/foundation.dart';
import 'package:pandora_actions/core/time/business_time.dart';

/// 默认业务偏移（与构建配置默认值一致）。
///
/// 使用方应优先传注入的 [BusinessTime.offset]；保留常量只为兼容既有调用。
const Duration kEast8Offset = BusinessTime.defaultOffset;

/// 一个业务自然日（只有年月日，不含时刻，也不含运行环境时区）。
///
/// 这是页面的视图值类型，**不是** API DTO：不序列化、不解析后端字段。
@immutable
class AiDay implements Comparable<AiDay> {
  const AiDay(this.year, this.month, this.day);

  /// 把任意 UTC 瞬时换算到业务时区后取自然日。
  factory AiDay.of(
    DateTime instant, {
    Duration offset = BusinessTime.defaultOffset,
  }) {
    final DateTime shifted = instant.toUtc().add(offset);
    return AiDay(shifted.year, shifted.month, shifted.day);
  }

  /// 从业务墙钟（已是业务组件）取自然日。
  ///
  /// API 适配器把后端时刻转成业务墙钟后使用本构造，避免二次偏移。
  factory AiDay.fromWall(DateTime wall) =>
      AiDay(wall.year, wall.month, wall.day);

  final int year;
  final int month;
  final int day;

  /// 供 `AppDate.day` 之类的日粒度格式使用。
  ///
  /// 这里构造的是 UTC 标记的日历日期，只为取「这一天」的年月日与星期，
  /// 不代表任何具体时刻，也不会再做一次时区换算。
  DateTime get asLocalDate => DateTime.utc(year, month, day);

  @override
  int compareTo(AiDay other) {
    if (year != other.year) return year - other.year;
    if (month != other.month) return month - other.month;
    return day - other.day;
  }

  @override
  bool operator ==(Object other) =>
      other is AiDay &&
      other.year == year &&
      other.month == month &&
      other.day == day;

  @override
  int get hashCode => Object.hash(year, month, day);

  @override
  String toString() =>
      'AiDay($year-${month.toString().padLeft(2, '0')}-'
      '${day.toString().padLeft(2, '0')})';
}

/// 一个业务自然月（只有年月）。
///
/// 任务统计按用户选择的自然月归属，默认当前自然月；日志记录情况始终按
/// 当前自然月归属。跨月后切换到新月份，**不是**滚动 30 天窗口。
@immutable
class AiMonth implements Comparable<AiMonth> {
  const AiMonth(this.year, this.month);

  /// 把任意 UTC 瞬时换算到业务时区后取年月。
  factory AiMonth.of(
    DateTime instant, {
    Duration offset = BusinessTime.defaultOffset,
  }) {
    final AiDay day = AiDay.of(instant, offset: offset);
    return AiMonth(day.year, day.month);
  }

  /// 从业务墙钟取年月。
  factory AiMonth.fromWall(DateTime wall) {
    final AiDay day = AiDay.fromWall(wall);
    return AiMonth(day.year, day.month);
  }

  final int year;
  final int month;

  /// 该月的天数（按公历，与运行环境时区无关）。
  static int daysIn(int year, int month) =>
      DateTime.utc(year, month + 1, 0).day;

  int get dayCount => daysIn(year, month);

  /// 该月第一天，仅用于月粒度格式显示与比较（UTC 标记日历日）。
  DateTime get startLocalDate => DateTime.utc(year, month, 1);

  bool containsDay(AiDay day) => day.year == year && day.month == month;

  bool containsInstant(
    DateTime instant, {
    Duration offset = BusinessTime.defaultOffset,
  }) => containsDay(AiDay.of(instant, offset: offset));

  /// 判断业务墙钟（已换算好的时刻）是否属于本月。
  bool containsWall(DateTime wall) => containsDay(AiDay.fromWall(wall));

  @override
  int compareTo(AiMonth other) {
    if (year != other.year) return year - other.year;
    return month - other.month;
  }

  @override
  bool operator ==(Object other) =>
      other is AiMonth && other.year == year && other.month == month;

  @override
  int get hashCode => Object.hash(year, month);

  @override
  String toString() => 'AiMonth($year-${month.toString().padLeft(2, '0')})';
}
