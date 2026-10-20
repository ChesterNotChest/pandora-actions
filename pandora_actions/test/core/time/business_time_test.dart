import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/runtime/client_endpoint.dart';
import 'package:pandora_actions/core/runtime/runtime_info.dart';
import 'package:pandora_actions/core/time/business_time.dart';

void main() {
  group('业务时区配置', () {
    test('支持 +08:00 / +00:00 / -05:00 / +05:30 等固定偏移', () {
      expect(
        BusinessTime.parseOffset('+08:00').offset,
        const Duration(hours: 8),
      );
      expect(BusinessTime.parseOffset('+00:00').offset, Duration.zero);
      expect(
        BusinessTime.parseOffset('-05:00').offset,
        const Duration(hours: -5),
      );
      expect(
        BusinessTime.parseOffset('+05:30').offset,
        const Duration(hours: 5, minutes: 30),
      );
      expect(
        BusinessTime.parseOffset('+14:00').offset,
        const Duration(hours: 14),
      );
      expect(
        BusinessTime.parseOffset('-12:00').offset,
        const Duration(hours: -12),
      );
      expect(BusinessTime.parseOffset('+05:30').configLabel, '+05:30');
      expect(BusinessTime.parseOffset('-05:00').configLabel, '-05:00');
      expect(BusinessTime.parseOffset('-00:00').configLabel, '+00:00');
    });

    test('非法配置明确失败，不静默回退 +08:00', () {
      for (final String raw in <String>[
        '',
        'UTC+8',
        '+8:00',
        '08:00',
        '+05:60',
        '+05:3',
        '+15:00',
        '-12:01',
        '2026-10-01',
      ]) {
        expect(
          () => BusinessTime.parseOffset(raw),
          throwsA(isA<BusinessTimeConfigurationException>()),
          reason: '配置 $raw 必须明确失败',
        );
      }
    });

    test('从 defines 读取：缺省默认 +08:00，显式空值失败', () {
      expect(
        BusinessTime.fromDefines(const <String, String>{}).configLabel,
        '+08:00',
      );
      expect(
        BusinessTime.fromDefines(const <String, String>{
          'PANDORA_TIME_ZONE': '+05:30',
        }).configLabel,
        '+05:30',
      );
      expect(
        () => BusinessTime.fromDefines(const <String, String>{
          'PANDORA_TIME_ZONE': '',
        }),
        throwsA(isA<BusinessTimeConfigurationException>()),
      );
    });

    test('RuntimeInfo 启动时校验时区配置且不把机制放进展示行', () {
      final RuntimeInfo info = RuntimeInfo.resolve(
        endpoint: ClientEndpoint.field,
        defines: const <String, String>{'PANDORA_TIME_ZONE': '+05:30'},
      );
      expect(info.businessTimeZone, '+05:30');
      expect(info.businessTime.offset, const Duration(hours: 5, minutes: 30));

      final RuntimeInfo defaults = RuntimeInfo.resolve(
        endpoint: ClientEndpoint.field,
        defines: const <String, String>{},
      );
      expect(defaults.businessTimeZone, '+08:00');

      expect(
        () => RuntimeInfo.resolve(
          endpoint: ClientEndpoint.field,
          defines: const <String, String>{'PANDORA_TIME_ZONE': 'Asia/Shanghai'},
        ),
        throwsA(isA<BusinessTimeConfigurationException>()),
      );
      expect(
        defaults.displayRows.any(
          (RuntimeInfoRow row) => row.label.contains('时区'),
        ),
        isFalse,
      );
    });
  });

  group('UTC 瞬时与业务墙钟', () {
    test('+05:30 跨日：UTC 18:30 正好进入业务次日 00:00', () {
      final BusinessTime time = BusinessTime.parseOffset('+05:30');
      final DateTime instant = DateTime.utc(2026, 9, 30, 18, 30);
      final DateTime wall = time.toWall(instant);
      expect(wall, DateTime.utc(2026, 10, 1));
      expect(time.toInstant(wall), instant);
      expect(time.dateOfInstant(instant), DateTime.utc(2026, 10, 1));
      expect(
        time.dateOfInstant(DateTime.utc(2026, 9, 30, 18, 29, 59, 999)),
        DateTime.utc(2026, 9, 30),
      );
    });

    test('-05:00 跨月回退：UTC 10/1 01:00 是业务 9/30 20:00', () {
      final BusinessTime time = BusinessTime.parseOffset('-05:00');
      final DateTime instant = DateTime.utc(2026, 10, 1, 1);
      final DateTime wall = time.toWall(instant);
      expect(wall, DateTime.utc(2026, 9, 30, 20));
      expect(time.toInstant(wall), instant);
      expect(time.dateOfInstant(instant), DateTime.utc(2026, 9, 30));
    });

    test('往返保留毫秒，输入微秒被规范到毫秒', () {
      final BusinessTime time = BusinessTime.parseOffset('+08:00');
      final DateTime instant = DateTime.utc(2026, 10, 1, 1, 2, 3, 456, 789);
      final DateTime wall = time.toWall(instant);
      expect(wall, DateTime.utc(2026, 10, 1, 9, 2, 3, 456));
      expect(wall.microsecond, 0);
      expect(
        time.instantToApi(time.toInstant(wall)),
        '2026-10-01T01:02:03.456Z',
      );
    });

    test('UTC 编码固定 3 位毫秒，绝不生成 6 位微秒', () {
      final BusinessTime time = BusinessTime.parseOffset('+00:00');
      final String encoded = time.instantToApi(
        DateTime.utc(2026, 1, 2, 3, 4, 5, 6, 789),
      );
      expect(encoded, '2026-01-02T03:04:05.006Z');
      expect(RegExp(r'\.\d{6}').hasMatch(encoded), isFalse);
    });

    test('业务日边界是 00:00:00.000 与 23:59:59.999', () {
      final BusinessTime time = BusinessTime.parseOffset('+08:00');
      final DateTime day = DateTime.utc(2026, 10, 1);
      expect(time.startOfBusinessDay(day), DateTime.utc(2026, 10, 1));
      expect(
        time.endOfBusinessDay(day),
        DateTime.utc(2026, 10, 1, 23, 59, 59, 999),
      );
      expect(time.businessDayStartToApi(day), '2026-09-30T16:00:00.000Z');
      expect(time.businessDayEndToApi(day), '2026-10-01T15:59:59.999Z');
    });
  });

  group('API 时刻/日期编解码', () {
    final BusinessTime time = BusinessTime.parseOffset('+05:30');

    test('带偏移入参归一 UTC 后固定毫秒输出', () {
      final DateTime wall = time.parseInstant('2026-10-01T08:00:00.123+08:00');
      expect(wall, DateTime.utc(2026, 10, 1, 5, 30, 0, 123));
      expect(time.toInstant(wall), DateTime.utc(2026, 10, 1, 0, 0, 0, 123));
      expect(time.wallToApi(wall), '2026-10-01T00:00:00.123Z');
    });

    test('Z 入参按配置业务时区读成墙钟', () {
      expect(
        time.parseInstant('2026-10-01T00:00:00.123Z'),
        DateTime.utc(2026, 10, 1, 5, 30, 0, 123),
      );
    });

    test('缺少 offset 或超过 3 位小数明确失败', () {
      expect(
        () => time.parseInstant('2026-10-01T08:00:00.123'),
        throwsA(isA<BusinessTimeConfigurationException>()),
      );
      expect(
        () => time.parseInstant('2026-10-01T08:00:00.1234Z'),
        throwsA(isA<BusinessTimeConfigurationException>()),
      );
      expect(
        () => time.parseInstant('2026-10-01T08:00:00.123456+08:00'),
        throwsA(isA<BusinessTimeConfigurationException>()),
      );
      expect(
        () => time.parseInstant(DateTime(2026, 10, 1, 8)),
        throwsA(isA<BusinessTimeConfigurationException>()),
      );
    });

    test('日期字段只按 YYYY-MM-DD 解释，不做 UTC 偏移', () {
      expect(time.parseDate('2026-10-01'), DateTime.utc(2026, 10, 1));
      expect(
        time.parseDate(DateTime(2026, 10, 1, 23, 59)),
        DateTime.utc(2026, 10, 1),
      );
      expect(
        () => time.parseDate('2026-10-01T00:00:00Z'),
        throwsA(isA<BusinessTimeConfigurationException>()),
      );
      expect(
        () => time.parseDate('2026-02-30'),
        throwsA(isA<BusinessTimeConfigurationException>()),
      );
    });
  });
}
