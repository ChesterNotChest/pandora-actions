import 'package:flutter/foundation.dart';

/// 最近 52 周热力图一天的业务日聚合。
@immutable
class AuditDayCount {
  const AuditDayCount({
    required this.date,
    required this.success,
    required this.failed,
    required this.total,
    required this.future,
  });

  /// 业务日历日（UTC 标记、仅年月日，不使用设备本地时区）。
  final DateTime date;

  final int success;
  final int failed;
  final int total;

  /// 服务端标记的未来日期：窗口含本周剩余日，但不渲染格子。
  final bool future;

  bool get hasSuccess => success > 0;
  bool get hasFailed => failed > 0;

  AuditDayStatus get status {
    if (hasSuccess && hasFailed) return AuditDayStatus.mixed;
    if (hasSuccess) return AuditDayStatus.success;
    if (hasFailed) return AuditDayStatus.failure;
    return AuditDayStatus.none;
  }

  @override
  bool operator ==(Object other) =>
      other is AuditDayCount &&
      other.date == date &&
      other.success == success &&
      other.failed == failed &&
      other.total == total &&
      other.future == future;

  @override
  int get hashCode => Object.hash(date, success, failed, total, future);

  @override
  String toString() =>
      'AuditDayCount(${AuditStats.dateKey(date)}, success: $success, '
      'failed: $failed, future: $future)';
}

/// 热力图日格的状态语义；颜色不是唯一表达，tooltip/读屏使用同一文字。
enum AuditDayStatus {
  none('无操作'),
  success('成功'),
  failure('失败'),
  mixed('好坏参半');

  const AuditDayStatus(this.label);

  final String label;
}

/// `GET /api/audit-logs/stats` 的页面模型。
///
/// 统计数据独立于列表筛选；窗口固定为最近 52 周（364 个业务日，周一起，
/// 含本周）。页面只消费这里的数据，不从列表分页遍历或推算。
@immutable
class AuditStats {
  const AuditStats({
    required this.windowStart,
    required this.windowEnd,
    required this.asOf,
    required this.total,
    required this.succeeded,
    required this.failed,
    required this.days,
  });

  static const int windowDays = 364;
  static const int windowWeeks = 52;

  final DateTime windowStart;
  final DateTime windowEnd;
  final DateTime asOf;
  final int total;
  final int succeeded;
  final int failed;

  /// 364 条业务日，日期升序；未来日期仍在列表中并带 `future=true`。
  final List<AuditDayCount> days;

  bool get isEmpty => total == 0 && succeeded == 0 && failed == 0;

  Map<DateTime, AuditDayCount> get byDate => <DateTime, AuditDayCount>{
    for (final AuditDayCount day in days) day.date: day,
  };

  int get maxSuccessCount {
    int max = 0;
    for (final AuditDayCount day in days) {
      if (!day.future && day.success > max) max = day.success;
    }
    return max;
  }

  int get maxFailedCount {
    int max = 0;
    for (final AuditDayCount day in days) {
      if (!day.future && day.failed > max) max = day.failed;
    }
    return max;
  }

  static String dateKey(DateTime date) {
    String two(int value) => value.toString().padLeft(2, '0');
    return '${date.year.toString().padLeft(4, '0')}-'
        '${two(date.month)}-${two(date.day)}';
  }

  @override
  bool operator ==(Object other) =>
      other is AuditStats &&
      other.windowStart == windowStart &&
      other.windowEnd == windowEnd &&
      other.asOf == asOf &&
      other.total == total &&
      other.succeeded == succeeded &&
      other.failed == failed &&
      _sameDays(other.days, days);

  @override
  int get hashCode => Object.hash(
    windowStart,
    windowEnd,
    asOf,
    total,
    succeeded,
    failed,
    days.length,
  );

  static bool _sameDays(List<AuditDayCount> a, List<AuditDayCount> b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  String toString() =>
      'AuditStats(${dateKey(windowStart)}..${dateKey(windowEnd)}, '
      'total: $total, succeeded: $succeeded, failed: $failed)';
}
