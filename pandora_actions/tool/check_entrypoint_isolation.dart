// 入口与共享边界静态校验（不依赖构建产物，可随时运行）。
//
// 校验内容对应 frontend--client-entrypoints 的可静态判定部分：
//   1. 两个入口文件存在，且各自的 import 闭包不含另一端的代码；
//   2. lib/core/**（共享目录）不 import 任何一端的业务代码；
//   3. 登录界面全工程只有一份实现，且位于 lib/core/auth/；
//   4. 两端路由表不手工重复 /admins 前缀（基础路径由 --base-href 提供）；
//   5. 业务页面不得直接消费生成 client（core/api/generated/**）的响应对象。
//
// 运行：dart run tool/check_entrypoint_isolation.dart
// 退出码：0 通过；1 存在违规；2 运行目录不对。
//
// 注意：本工具只做静态结构校验，不能替代 flutter build 与浏览器验收。

import 'dart:io';

const String _packagePrefix = 'package:pandora_actions/';

void main(List<String> args) {
  final lib = Directory('lib');
  if (!lib.existsSync()) {
    stderr.writeln('请在 pandora_actions 工程根目录运行本工具（找不到 lib/）。');
    exitCode = 2;
    return;
  }

  final problems = <String>[];
  final notes = <String>[];

  const entryField = 'lib/main_field.dart';
  const entryAdmin = 'lib/main_admin.dart';

  for (final entry in <String>[entryField, entryAdmin]) {
    if (!File(entry).existsSync()) {
      problems.add('缺少入口文件：$entry');
    }
  }
  if (problems.isNotEmpty) {
    _report(problems, notes);
    return;
  }

  // 1. 入口 import 闭包与两端隔离
  final fieldClosure = _importClosure(entryField);
  final adminClosure = _importClosure(entryAdmin);
  notes.add('员工端闭包文件数：${fieldClosure.length}');
  notes.add('管理端闭包文件数：${adminClosure.length}');

  for (final path in fieldClosure) {
    if (path.startsWith('lib/admin/')) {
      problems.add('员工端入口闭包包含管理端代码：$path');
    }
  }
  for (final path in adminClosure) {
    if (path.startsWith('lib/field/')) {
      problems.add('管理端入口闭包包含员工端代码：$path');
    }
  }
  final shared = fieldClosure.intersection(adminClosure);
  notes.add('两端共享闭包文件数：${shared.length}');
  for (final path in shared) {
    if (!path.startsWith('lib/core/') && !path.startsWith('lib/main_')) {
      problems.add('两端共享了非 core/ 文件（共享目录边界）：$path');
    }
  }
  if (!fieldClosure.contains('lib/field/field_app.dart')) {
    problems.add('员工端入口没有引用员工端应用根 lib/field/field_app.dart');
  }
  if (!adminClosure.contains('lib/admin/admin_app.dart')) {
    problems.add('管理端入口没有引用管理端应用根 lib/admin/admin_app.dart');
  }

  // 2. 共享目录不得依赖任何一端
  for (final file in _dartFiles('lib/core')) {
    final dir = _dirOf(file.path);
    for (final uri in _importsOf(file.readAsStringSync())) {
      final resolved = _resolveUri(uri, dir);
      if (resolved == null) {
        continue;
      }
      if (resolved.startsWith('lib/field/') ||
          resolved.startsWith('lib/admin/')) {
        problems.add('共享目录依赖端特有代码：${file.path} -> $uri');
      }
    }
  }

  // 3. 登录界面唯一实现
  //    只统计公开类；私有 State（如 `_SharedLoginPageState`）属于同一份实现。
  final loginIcons = <String>[];
  final loginishOutsideCoreAuth = <String>[];
  final loginish = RegExp(
    r'class\s+([A-Z]\w*(?:LoginPage|LoginView|LoginScreen|LoginForm|LoginCard)\w*)',
  );
  for (final file in _dartFiles('lib')) {
    final source = file.readAsStringSync();
    for (final match in loginish.allMatches(source)) {
      final name = match.group(1)!;
      final normalized = _normalize(file.path);
      if (name == 'SharedLoginPage') {
        loginIcons.add(normalized);
      }
      if (!normalized.startsWith('lib/core/auth/')) {
        loginishOutsideCoreAuth.add('$normalized 声明了 $name');
      }
    }
  }
  if (loginIcons.length != 1) {
    problems.add('登录界面实现必须唯一，实际找到 ${loginIcons.length} 处：$loginIcons');
  } else if (loginIcons.first != 'lib/core/auth/login/shared_login_page.dart') {
    problems.add('登录界面实现位置不符合约定：${loginIcons.first}');
  }
  problems.addAll(loginishOutsideCoreAuth);

  // 4. 路由表不得把 /admins 前缀写进应用内路径
  //    允许单独出现部署基础路径本身（'/admins/'，例如运行时信息展示），
  //    但应用内路径不得写成 '/admins/xxx'。
  final prefixedPath = RegExp('[\'"]/admins/[^\'"]');
  for (final dir in <String>['lib/field', 'lib/admin']) {
    for (final file in _dartFiles(dir)) {
      for (final literal in _stringLiterals(file.readAsStringSync())) {
        if (prefixedPath.hasMatch("'$literal'")) {
          problems.add(
            '应用内路径重复了 /admins 前缀（应由 --base-href 提供）：'
            '${file.path} -> "$literal"',
          );
        }
      }
    }
  }

  // 5. 业务页面不得直接消费生成 client
  for (final dir in <String>['lib/field', 'lib/admin']) {
    for (final file in _dartFiles(dir)) {
      final dirPath = _dirOf(file.path);
      final path = _normalize(file.path);
      // 真实接口接入后，生成类型只允许存在于独立 API 适配层及生产装配点。
      // pages、widgets、controllers、领域模型和端口仍必须隔离传输类型。
      final isApiAdapter = isApiAdapterPath(path);
      for (final uri in _importsOf(file.readAsStringSync())) {
        final resolved = _resolveUri(uri, dirPath);
        if (resolved != null &&
            resolved.startsWith('lib/core/api/generated/') &&
            !isApiAdapter) {
          problems.add(
            '业务页面直接消费生成 client（应通过各自的 port）：'
            '${file.path} -> $uri',
          );
        }
      }
    }
  }

  _report(problems, notes);
}

void _report(List<String> problems, List<String> notes) {
  final out = stdout;
  out.writeln('== 入口与共享边界校验 ==');
  for (final note in notes) {
    out.writeln('· $note');
  }
  if (problems.isEmpty) {
    out.writeln('结果：通过（无违规）');
    return;
  }
  out.writeln('结果：发现 ${problems.length} 处违规');
  for (final problem in problems) {
    out.writeln('  ✗ $problem');
  }
  exitCode = 1;
}

// ── 静态解析辅助 ────────────────────────────────────────────────

bool isApiAdapterPath(String path) {
  final normalized = _normalize(path);
  return normalized.startsWith('lib/field/api/') ||
      normalized.startsWith('lib/admin/features/api/') ||
      RegExp(r'^lib/(field|admin)/features/[^/]+/api/').hasMatch(normalized) ||
      normalized == 'lib/admin/shell/admin_backend_dependencies.dart';
}

Iterable<File> _dartFiles(String dir) {
  final directory = Directory(dir);
  if (!directory.existsSync()) {
    return const <File>[];
  }
  return directory
      .listSync(recursive: true)
      .whereType<File>()
      .where((file) => file.path.endsWith('.dart'))
      .toList(growable: false);
}

Set<String> _importClosure(String entryPath) {
  final visited = <String>{};
  final queue = <String>[_normalize(entryPath)];
  while (queue.isNotEmpty) {
    final path = queue.removeLast();
    if (!visited.add(path)) {
      continue;
    }
    final file = File(path);
    if (!file.existsSync()) {
      continue;
    }
    final dir = _dirOf(path);
    for (final uri in _importsOf(file.readAsStringSync())) {
      final resolved = _resolveUri(uri, dir);
      if (resolved != null && !visited.contains(resolved)) {
        queue.add(resolved);
      }
    }
  }
  return visited;
}

Iterable<String> _importsOf(String source) sync* {
  final pattern = RegExp(
    '(?:^|\\n)\\s*(?:import|export)\\s+[\'"]([^\'"]+)[\'"]',
    multiLine: true,
  );
  for (final match in pattern.allMatches(source)) {
    yield match.group(1)!;
  }
}

/// 把 import 的 uri 解析为工程内相对路径；工程外（dart:/其它包）返回 null。
String? _resolveUri(String uri, String fromDir) {
  if (uri.startsWith('dart:')) {
    return null;
  }
  if (uri.startsWith(_packagePrefix)) {
    return _normalize('lib/${uri.substring(_packagePrefix.length)}');
  }
  if (uri.startsWith('package:') || uri.startsWith('/')) {
    return null;
  }
  return _normalize('$fromDir/$uri');
}

String _dirOf(String path) {
  final normalized = _normalize(path);
  final index = normalized.lastIndexOf('/');
  return index < 0 ? '.' : normalized.substring(0, index);
}

String _normalize(String path) {
  final parts = path.replaceAll('\\', '/').split('/');
  final out = <String>[];
  for (final part in parts) {
    if (part.isEmpty || part == '.') {
      continue;
    }
    if (part == '..') {
      if (out.isNotEmpty) {
        out.removeLast();
      }
      continue;
    }
    out.add(part);
  }
  return out.join('/');
}

/// 提取源码中的字符串字面量（注释里的路径不会出现，避免误判）。
List<String> _stringLiterals(String source) {
  final result = <String>[];
  var index = 0;
  while (index < source.length) {
    final char = source[index];
    if (char == "'" || char == '"') {
      final quote = char;
      final buffer = StringBuffer();
      index++;
      while (index < source.length) {
        final current = source[index];
        if (current == '\\' && index + 1 < source.length) {
          buffer.write(source[index + 1]);
          index += 2;
          continue;
        }
        if (current == quote) {
          index++;
          break;
        }
        if (current == '\n') {
          break;
        }
        buffer.write(current);
        index++;
      }
      result.add(buffer.toString());
      continue;
    }
    index++;
  }
  return result;
}
