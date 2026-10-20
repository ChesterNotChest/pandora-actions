import 'package:flutter/foundation.dart';

/// 东八区固定偏移（中国标准时间，不使用夏令时）。
///
/// `backend--task` 的完成率按**东八区自然月**统计；客户端时区可能不是东八区，
/// 所以归属计算一律先把时刻换算到东八区再取年月日，不看运行环境的本地时区。
const Duration kEast8Offset = Duration(hours: 8);

/// 一个东八自然日（只有年月日，不含时刻，也不含运行环境时区）。
///
/// 这是页面的视图值类型，**不是** API DTO：不序列化、不解析后端字段。
@immutable
class AiDay implements Comparable<AiDay> {
  const AiDay(this.year, this.month, this.day);

  /// 把任意时刻换算到东八区后取自然日。
  factory AiDay.of(DateTime instant) {
    final DateTime shifted = instant.toUtc().add(kEast8Offset);
    return AiDay(shifted.year, shifted.month, shifted.day);
  }

  final int year;
  final int month;
  final int day;

  /// 供 `AppDate.day` 之类的日粒度格式使用。
  ///
  /// 这里构造的是本地日历日期，只为取「这一天」的年月日与星期，
  /// 不代表任何具体时刻，所以不会再做一次时区换算。
  DateTime get asLocalDate => DateTime(year, month, day);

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

/// 一个东八自然月（只有年月）。
///
/// 任务统计按用户选择的自然月归属，默认当前自然月；日志记录情况始终按
/// 当前自然月归属。跨月后切换到新月份，**不是**滚动 30 天窗口。
@immutable
class AiMonth implements Comparable<AiMonth> {
  const AiMonth(this.year, this.month);

  /// 把任意时刻换算到东八区后取年月。
  factory AiMonth.of(DateTime instant) {
    final AiDay day = AiDay.of(instant);
    return AiMonth(day.year, day.month);
  }

  final int year;
  final int month;

  /// 该月的天数（按公历，与运行环境时区无关）。
  static int daysIn(int year, int month) => DateTime(year, month + 1, 0).day;

  int get dayCount => daysIn(year, month);

  /// 该月第一天的本地日历日期，仅用于月粒度格式显示与比较。
  DateTime get startLocalDate => DateTime(year, month, 1);

  bool containsDay(AiDay day) => day.year == year && day.month == month;

  bool containsInstant(DateTime instant) => containsDay(AiDay.of(instant));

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
