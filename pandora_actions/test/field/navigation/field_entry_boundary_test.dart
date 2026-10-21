import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/navigation/field_branch.dart';

/// 守卫：员工端代码不得引用管理端代码，管理端不得引用员工端页面。
///
/// `frontend--client-entrypoints` 要求两套产物彼此独立。这条约束最容易在
/// 「顺手 import 一下」时被破坏，而破坏后普通单元测试**不会**失败——
/// 只有构建产物体积与依赖关系会悄悄变化。所以在这里以源码断言固定住。
void main() {
  final libDir = Directory('lib');
  final fieldDir = Directory('lib/field');
  final adminDir = Directory('lib/admin');

  List<File> dartFilesIn(Directory dir) => dir
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'))
      .toList();

  test('员工端代码不 import 管理端', () {
    expect(fieldDir.existsSync(), isTrue, reason: '找不到 lib/field');
    final offenders = <String>[];
    for (final file in dartFilesIn(fieldDir)) {
      final source = file.readAsStringSync();
      if (source.contains("admin/") &&
          RegExp(r'''import\s+['"][^'"]*admin/''').hasMatch(source)) {
        offenders.add(file.path);
      }
    }
    expect(offenders, isEmpty, reason: '员工端不得依赖管理端：$offenders');
  });

  test('管理端代码不 import 员工端页面', () {
    expect(adminDir.existsSync(), isTrue, reason: '找不到 lib/admin');
    final offenders = <String>[];
    for (final file in dartFilesIn(adminDir)) {
      final source = file.readAsStringSync();
      if (RegExp(r'''import\s+['"][^'"]*field/''').hasMatch(source)) {
        offenders.add(file.path);
      }
    }
    expect(offenders, isEmpty, reason: '管理端不得依赖员工端：$offenders');
  });

  test('两个入口文件都存在且彼此独立', () {
    expect(libDir.existsSync(), isTrue);
    final entries = libDir
        .listSync()
        .whereType<File>()
        .map((f) => f.uri.pathSegments.last)
        .toSet();
    expect(entries, contains('main_field.dart'));
    expect(entries, contains('main_admin.dart'));

    final fieldEntry = File('lib/main_field.dart').readAsStringSync();
    final adminEntry = File('lib/main_admin.dart').readAsStringSync();
    expect(fieldEntry, contains('field/field_app.dart'));
    expect(fieldEntry, isNot(contains('admin_app.dart')));
    expect(adminEntry, contains('admin/admin_app.dart'));
    expect(adminEntry, isNot(contains('field_app.dart')));
  });

  test('底部导航只有五个栏，不存在第六个值', () {
    expect(FieldBranch.values.length, 5);
  });

  group('保活结构守卫（防止回归到「同一 child 挂多份」）', () {
    // 曾经的真实缺陷：外壳把路由 child 传给每一个已激活栏、overlay 再挂一次，
    // 同一个 go_router Navigator/GlobalKey 被重复挂载，切栏会把当前页克隆到所有栏。
    // 这类错误普通断言很难发现（页面「看起来都在」），所以钉死结构。
    test('路由表用 StatefulShellRoute.indexedStack（每栏独立 Navigator）', () {
      final source = File('lib/field/field_app.dart').readAsStringSync();
      expect(
        source,
        contains('StatefulShellRoute.indexedStack('),
        reason: '保活必须交给 go_router 的分支容器：每栏一个独立 Navigator',
      );
      expect(source, contains('branches: <StatefulShellBranch>['));
      expect(source, isNot(contains('widget.child')), reason: '路由表不该自己拼装分支内容');
    });

    test('外壳不再接收/复制路由 child，只把分支容器挂一次', () {
      final source = File('lib/field/navigation/field_shell.dart')
          .readAsStringSync();
      expect(
        source,
        isNot(contains('child: widget.child')),
        reason: '同一个 child 挂多份会让页面被克隆、来源 State 丢失',
      );
      expect(
        source,
        isNot(contains('final Widget child;')),
        reason: '外壳不应再持有路由 child；分支内容由 go_router 自己管',
      );
      expect(
        source,
        contains('widget.navigationShell'),
        reason: '外壳必须把 StatefulNavigationShell 挂进树里',
      );
    });
  });
}
