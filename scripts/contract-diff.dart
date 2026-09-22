// 比较两份 OpenAPI 契约，列出差异。
//
// 用法：
//   dart scripts/contract-diff.dart <实现派生.json> <已提交.json>
//
// 退出码：0 一致；1 有差异；2 用法或读取失败。
//
// 【为什么不直接 diff 文本】
// springdoc 产出的文档里有一段随「访问地址」而变的内容：servers。从本机回环
// 取到的写 http://127.0.0.1:18999，从部署目标取到的写 https://8.153.105.132:8080，
// 未经处理的文本比对会把这段报成契约变更。故这里按 JSON 结构比对：两边都先
// 剔除 servers，其余逐键对照 —— 与 scripts/export-openapi.sh 落盘前的后处理
// 是同一口径（那边剔 servers 后落盘，这边比较前剔除）。
//
// 【为什么用 Dart 写比较器】
// CI 容器（ci/Dockerfile 造的 Jenkins 镜像）里没有 python，也没有 jq —— 但
// Flutter 一定在，Dart 因此一定在，且 dart:convert 自带 JSON。比较这一步就
// 落在一个必然存在的工具上，不再给镜像加依赖（那个 Dockerfile 改了也不生效，
// 见仓库根 Jenkinsfile 的说明）。
//
// 见 openspec/specs/api-contract/ 的「契约链路纳入持续集成」。

import 'dart:convert';
import 'dart:io';

/// 最多列出多少处差异 —— 差异多时日志会被刷屏，列出前若干处并给总数即可。
const int _maxListed = 25;

void main(List<String> args) {
  if (args.length != 2) {
    stderr.writeln('用法：dart scripts/contract-diff.dart <实现派生.json> <已提交.json>');
    exit(2);
  }

  final actual = _load(args[0], '实现派生');
  final expected = _load(args[1], '已提交契约');

  final diffs = <String>[];
  _compare('', actual, expected, diffs);

  if (diffs.isEmpty) {
    final paths = (actual['paths'] as Map?)?.length ?? 0;
    final schemas =
        ((actual['components'] as Map?)?['schemas'] as Map?)?.length ?? 0;
    stdout.writeln('契约一致：paths $paths 条、components.schemas $schemas 个，逐键相同（已忽略 servers）');
    exit(0);
  }

  stderr.writeln('!! 契约漂移：实现派生出的契约与已提交的契约文件不一致 —— 共 ${diffs.length} 处');
  for (final d in diffs.take(_maxListed)) {
    stderr.writeln('   $d');
  }
  if (diffs.length > _maxListed) {
    stderr.writeln('   （其余 ${diffs.length - _maxListed} 处未列出）');
  }
  stderr.writeln('   加号：实现里有、契约文件里没有 —— 契约文件落后于实现。');
  stderr.writeln('   减号：契约文件里有、实现里没有 —— 契约文件超前于实现（接口已删或已改名）。');
  stderr.writeln('   两种都说明两者不同步：重新导出契约并提交（pandora_server/scripts/export-openapi.sh）。');
  exit(1);
}

Map<String, dynamic> _load(String path, String which) {
  final file = File(path);
  if (!file.existsSync()) {
    stderr.writeln('!! 找不到 $which 文件：$path');
    exit(2);
  }
  final Object? decoded;
  try {
    decoded = jsonDecode(file.readAsStringSync(encoding: utf8));
  } on FormatException catch (e) {
    stderr.writeln('!! $which 不是合法 JSON（$path）：${e.message}');
    exit(2);
  }
  if (decoded is! Map<String, dynamic>) {
    stderr.writeln('!! $which 的顶层不是对象（$path）');
    exit(2);
  }
  // 访问地址派生的字段，比对前剔除（见文件头说明）。
  decoded.remove('servers');
  return decoded;
}

void _compare(String path, Object? a, Object? b, List<String> out) {
  if (a is Map && b is Map) {
    for (final key in a.keys) {
      if (!b.containsKey(key)) {
        out.add('+ ${_join(path, key.toString())}（实现有、契约无）');
      } else {
        _compare(_join(path, key.toString()), a[key], b[key], out);
      }
    }
    for (final key in b.keys) {
      if (!a.containsKey(key)) {
        out.add('- ${_join(path, key.toString())}（契约有、实现无）');
      }
    }
    return;
  }

  if (a is List && b is List) {
    if (a.length != b.length) {
      out.add('~ $path：条数 契约=${b.length} 实现=${a.length}');
      return;
    }
    for (var i = 0; i < a.length; i++) {
      _compare('$path[$i]', a[i], b[i], out);
    }
    return;
  }

  // 数字与数字之间按数值比较（1 与 1.0 是同一个数），其余按 == 比较；
  // 类型不同时（string vs integer）上面两条都不成立，落到这里报差异。
  if (a is num && b is num) {
    if (a == b) return;
  } else if (a.runtimeType == b.runtimeType && a == b) {
    return;
  }

  out.add('~ $path：契约=${_show(b)} 实现=${_show(a)}');
}

String _join(String path, String key) => path.isEmpty ? key : '$path.$key';

String _show(Object? v) {
  final s = v == null ? 'null' : jsonEncode(v);
  return s.length <= 80 ? s : '${s.substring(0, 77)}...';
}
