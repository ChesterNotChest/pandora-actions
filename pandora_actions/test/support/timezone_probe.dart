// ignore_for_file: avoid_print

import 'dart:convert';

import 'package:pandora_actions/core/time/business_time.dart';

/// 独立进程探针：验证同一业务时区换算在不同主机时区（`TZ`）下不变。
///
/// 该文件不是测试用例；由 `timezone_process_isolation_test.dart` 以不同的
/// `TZ` 环境变量启动，输出一行 JSON 供测试比较。
void main() {
  final BusinessTime time = BusinessTime.parseOffset('+05:30');
  final DateTime instant = DateTime.utc(2026, 9, 30, 16, 0, 0, 123, 456);
  final DateTime wall = time.toWall(instant);
  final Map<String, Object?> result = <String, Object?>{
    // 只用于证明两个子进程的主机本地时区确实不同。
    'localOffsetMinutes': DateTime(2026, 9, 1, 12).timeZoneOffset.inMinutes,
    'wall': wall.toIso8601String(),
    'api': time.instantToApi(instant),
    'roundTrip': time.instantToApi(time.toInstant(wall)),
    'businessDate': time
        .dateOfInstant(DateTime.utc(2026, 9, 30, 19))
        .toIso8601String(),
    'dayStart': time.businessDayStartToApi(DateTime.utc(2026, 10, 1)),
    'dayEnd': time.businessDayEndToApi(DateTime.utc(2026, 10, 1)),
    'dateOnly': BusinessTime.dateOnly(DateTime(2026, 9, 1, 23, 59))
        .toIso8601String(),
  };
  print(jsonEncode(result));
}
