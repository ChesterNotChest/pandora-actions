import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'admin_home_models.dart';

/// 绿墙网格里的一格：一个业务日期 + 该日真实条数。
///
/// [isData] 为 `false` 表示这一格不属于「请求窗口 ∩ 服务端声明覆盖」的范围
/// （网格为了按周对齐而多出来的日期），不参与呈现，也不冒充 0。
@immutable
class JournalWallCell {
  const JournalWallCell({
    required this.date,
    required this.count,
    required this.isData,
  });

  final DateTime date;
  final int count;
  final bool isData;

  @override
  bool operator ==(Object other) =>
      other is JournalWallCell &&
      other.date == date &&
      other.count == count &&
      other.isData == isData;

  @override
  int get hashCode => Object.hash(date, count, isData);

  @override
  String toString() =>
      'JournalWallCell(${date.toIso8601String()}, $count, '
      'isData: $isData)';
}

/// 绿墙网格的一列：以周一开头的一周（7 格）。
@immutable
class JournalWallWeek {
  const JournalWallWeek({required this.monday, required this.cells});

  final DateTime monday;
  final List<JournalWallCell> cells;

  @override
  String toString() =>
      'JournalWallWeek(${monday.toIso8601String()}, ${cells.length} 格)';
}

/// 绿墙按业务日期对齐后的展示数据。
@immutable
class JournalWallData {
  const JournalWallData({
    required this.requestedStart,
    required this.requestedEnd,
    required this.coveredStart,
    required this.coveredEnd,
    required this.displayStart,
    required this.displayEnd,
    required this.days,
    required this.weeks,
    required this.maxCount,
  });

  /// 校验服务端聚合读数并换算成展示数据。
  ///
  /// - 显示窗口 = 请求窗口 ∩ 服务端声明覆盖范围（空交集或读数自相矛盾 → 抛
  ///   [JournalWallReadException]，绝不猜）；
  /// - 显示窗口内未被返回的日期按 0 条补齐（服务端声明已覆盖该范围，这些日期的
  ///   真实条数就是 0）；
  /// - 同一业务日期出现多个值 → 抛异常，**不求和**：改写不能让一人同日被计两次。
  factory JournalWallData.fromRead({
    required DateTime requestedStart,
    required DateTime requestedEnd,
    required JournalWallRead read,
  }) {
    final DateTime requestStart = _dateOnly(requestedStart);
    final DateTime requestEnd = _dateOnly(requestedEnd);
    if (requestStart.isAfter(requestEnd)) {
      throw const JournalWallReadException('绿墙统计范围的起止日期倒置');
    }

    final DateTime coveredStart = _dateOnly(read.from);
    final DateTime coveredEnd = _dateOnly(read.to);
    if (coveredStart.isAfter(coveredEnd)) {
      throw const JournalWallReadException('绿墙数据的起止日期倒置');
    }

    final DateTime displayStart = requestStart.isAfter(coveredStart)
        ? requestStart
        : coveredStart;
    final DateTime displayEnd = requestEnd.isBefore(coveredEnd)
        ? requestEnd
        : coveredEnd;
    if (displayStart.isAfter(displayEnd)) {
      throw const JournalWallReadException('绿墙数据与统计范围没有交集');
    }

    final Map<DateTime, int> counts = <DateTime, int>{};
    for (final JournalDayCount day in read.days) {
      final DateTime date = _dateOnly(day.businessDate);
      if (date.isBefore(coveredStart) || date.isAfter(coveredEnd)) {
        throw const JournalWallReadException('绿墙数据包含统计范围之外的日期');
      }
      if (day.count < 0) {
        throw const JournalWallReadException('绿墙数据出现负数条数');
      }
      if (counts.containsKey(date)) {
        throw const JournalWallReadException('绿墙数据同一天给出多个值，无法确认是否重复计数');
      }
      counts[date] = day.count;
    }

    final List<JournalDayCount> days = <JournalDayCount>[];
    int maxCount = 0;
    for (
      DateTime date = displayStart;
      !date.isAfter(displayEnd);
      date = date.add(const Duration(days: 1))
    ) {
      final int count = counts[date] ?? 0;
      if (count > maxCount) {
        maxCount = count;
      }
      days.add(JournalDayCount(businessDate: date, count: count));
    }

    return JournalWallData(
      requestedStart: requestStart,
      requestedEnd: requestEnd,
      coveredStart: coveredStart,
      coveredEnd: coveredEnd,
      displayStart: displayStart,
      displayEnd: displayEnd,
      days: List<JournalDayCount>.unmodifiable(days),
      weeks: List<JournalWallWeek>.unmodifiable(
        _buildWeeks(days, displayStart, displayEnd),
      ),
      maxCount: maxCount,
    );
  }

  /// 请求的读取窗口起始业务日期（含）。
  final DateTime requestedStart;

  /// 请求的读取窗口结束业务日期（含）。
  final DateTime requestedEnd;

  /// 服务端声明已聚合的起始业务日期（含）。
  final DateTime coveredStart;

  /// 服务端声明已聚合的结束业务日期（含）。
  final DateTime coveredEnd;

  /// 实际显示的起始业务日期（含）。
  final DateTime displayStart;

  /// 实际显示的结束业务日期（含）。
  final DateTime displayEnd;

  /// 显示窗口内每一天（升序，缺记录为 0）。
  final List<JournalDayCount> days;

  /// 按周一对齐的网格列。
  final List<JournalWallWeek> weeks;

  /// 显示窗口内的最大日条数；0 表示窗口内没有有效日志。
  final int maxCount;

  int get dayCount => days.length;

  /// 服务端声明覆盖范围与请求窗口是否不一致（不一致时页面要写明）。
  bool get hasCoverageGap =>
      displayStart != requestedStart || displayEnd != requestedEnd;

  /// 取某一天的真实条数；不在显示窗口内返回 `null`（不是 0）。
  int? countOn(DateTime date) {
    final DateTime target = _dateOnly(date);
    if (target.isBefore(displayStart) || target.isAfter(displayEnd)) {
      return null;
    }
    for (final JournalDayCount day in days) {
      if (day.businessDate == target) {
        return day.count;
      }
    }
    return null;
  }

  @override
  String toString() =>
      'JournalWallData(${displayStart.toIso8601String()}..'
      '${displayEnd.toIso8601String()}, days: ${days.length}, max: $maxCount)';
}

/// 绿墙深浅标尺：**只**由该日真实条数决定，深浅不承载等级或效率含义。
///
/// 显示窗口内的最大条数对应最深；有日志的最小值也保持可见。映射
/// `0.18 + 0.82 × log(1+count)/log(1+max)` 对条数严格单调 —— 两个业务日期的
/// 条数不同，格的深浅就一定不同（0 条为空白格）。
@immutable
class JournalWallScale {
  const JournalWallScale(this.maxCount);

  /// 有日志时的最小可见深度。
  static const double minVisibleShade = 0.18;

  /// 显示窗口内的最大日条数。
  final int maxCount;

  /// 窗口内是否没有任何有效日志（全部日期真实为 0）。
  bool get isEmptyWindow => maxCount <= 0;

  double shadeFor(int count) {
    if (count <= 0 || maxCount <= 0) {
      return 0;
    }
    if (maxCount <= 1 || count >= maxCount) {
      return 1;
    }
    final double ratio = math.log(1 + count) / math.log(1 + maxCount);
    return minVisibleShade + (1 - minVisibleShade) * ratio;
  }
}

/// 归一化到「只取年月日」的 UTC 日期：业务日期不携带时刻，也不受设备时区影响。
DateTime _dateOnly(DateTime value) =>
    DateTime.utc(value.year, value.month, value.day);

List<JournalWallWeek> _buildWeeks(
  List<JournalDayCount> days,
  DateTime displayStart,
  DateTime displayEnd,
) {
  final Map<DateTime, int> counts = <DateTime, int>{
    for (final JournalDayCount day in days) day.businessDate: day.count,
  };
  final DateTime gridStart = displayStart.subtract(
    Duration(days: displayStart.weekday - 1),
  );
  final DateTime gridEnd = displayEnd.add(
    Duration(days: DateTime.sunday - displayEnd.weekday),
  );

  final List<JournalWallWeek> weeks = <JournalWallWeek>[];
  for (
    DateTime monday = gridStart;
    !monday.isAfter(gridEnd);
    monday = monday.add(const Duration(days: 7))
  ) {
    final List<JournalWallCell> cells = <JournalWallCell>[];
    for (int offset = 0; offset < 7; offset++) {
      final DateTime date = monday.add(Duration(days: offset));
      final bool isData =
          !date.isBefore(displayStart) && !date.isAfter(displayEnd);
      cells.add(
        JournalWallCell(
          date: date,
          count: isData ? (counts[date] ?? 0) : 0,
          isData: isData,
        ),
      );
    }
    weeks.add(
      JournalWallWeek(
        monday: monday,
        cells: List<JournalWallCell>.unmodifiable(cells),
      ),
    );
  }
  return weeks;
}
