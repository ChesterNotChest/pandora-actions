@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 不同主机时区必须得到同一业务墙钟、同一 UTC 编码与同一业务日期。
///
/// 纯函数测试只能证明「给定 offset 的数学换算」；这里额外启动两个真实 Dart
/// 子进程，分别设置 POSIX `TZ=UTC0` 与 `TZ=EST5EDT`，先断言两个进程的
/// 本地偏移确实不同，再断言业务时区换算结果逐字段相同。
void main() {
  test('独立进程 TZ=UTC0 / TZ=EST5EDT 下业务日期与 UTC 毫秒编码一致', () async {
    final String dart = _dartExecutable();
    final Map<String, Object?> utc = await _probe(dart, 'UTC0');
    final Map<String, Object?> eastern = await _probe(dart, 'EST5EDT');

    expect(
      utc['localOffsetMinutes'],
      isNot(eastern['localOffsetMinutes']),
      reason: '两个子进程必须真的处于不同主机时区，测试才有证明力',
    );

    final Set<String> businessKeys = utc.keys
        .where((String key) => key != 'localOffsetMinutes')
        .toSet();
    for (final String key in businessKeys) {
      expect(eastern[key], utc[key], reason: '主机时区变化不得改变业务值 $key');
    }

    expect(utc['api'], '2026-09-30T16:00:00.123Z');
    expect(utc['roundTrip'], utc['api']);
    expect(utc['wall'], '2026-09-30T21:30:00.123Z');
    expect(utc['businessDate'], '2026-10-01T00:00:00.000Z');
    expect(utc['dayStart'], '2026-09-30T18:30:00.000Z');
    expect(utc['dayEnd'], '2026-10-01T18:29:59.999Z');
    // 输入带微秒也只能输出固定 3 位毫秒，不能出现 6 位小数。
    expect(RegExp(r'\.\d{3}Z$').hasMatch(utc['api']! as String), isTrue);
    expect(utc['dateOnly'], '2026-09-01T00:00:00.000Z');
  }, timeout: const Timeout(Duration(minutes: 2)));
}

String _dartExecutable() {
  final String? flutterRoot = Platform.environment['FLUTTER_ROOT'];
  if (flutterRoot != null && flutterRoot.isNotEmpty) {
    final String separator = Platform.pathSeparator;
    final String executable = Platform.isWindows ? 'dart.exe' : 'dart';
    final String candidate = <String>[
      flutterRoot,
      'bin',
      'cache',
      'dart-sdk',
      'bin',
      executable,
    ].join(separator);
    if (File(candidate).existsSync()) return candidate;
  }
  return Platform.isWindows ? 'dart.exe' : 'dart';
}

Future<Map<String, Object?>> _probe(String dart, String timeZone) async {
  final ProcessResult result = await Process.run(
    dart,
    <String>['run', 'test/support/timezone_probe.dart'],
    workingDirectory: Directory.current.path,
    environment: <String, String>{...Platform.environment, 'TZ': timeZone},
    stdoutEncoding: utf8,
    stderrEncoding: utf8,
  );
  if (result.exitCode != 0) {
    fail(
      '子进程 TZ=$timeZone 失败（exit=${result.exitCode}）\n'
      'stdout:\n${result.stdout}\nstderr:\n${result.stderr}',
    );
  }
  final List<String> lines = (result.stdout as String)
      .split(RegExp(r'\r?\n'))
      .where((String line) => line.trim().isNotEmpty)
      .toList(growable: false);
  if (lines.isEmpty) {
    fail('子进程 TZ=$timeZone 没有输出');
  }
  final Object? decoded = jsonDecode(lines.last);
  if (decoded is! Map) {
    fail('子进程 TZ=$timeZone 输出不是 JSON 对象：$decoded');
  }
  return <String, Object?>{
    for (final MapEntry<Object?, Object?> entry in decoded.entries)
      '${entry.key}': entry.value,
  };
}
