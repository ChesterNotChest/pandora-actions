import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/admin_app.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/field/field_app.dart';

/// 两个入口的冒烟测试。
///
/// 验证点不只是「能启动」，还包括一条容易无声退化的约束：
/// **两个入口共用同一个内嵌中文字体**。字体若在某端被漏掉，
/// 内网环境下该端的中文会显示为豆腐块，而这个问题在联网的开发机上
/// 完全看不出来。
void main() {
  group('员工端入口', () {
    testWidgets('可启动并渲染首页', (tester) async {
      await tester.pumpWidget(const FieldApp());
      await tester.pumpAndSettle();

      expect(find.text('员工端'), findsOneWidget);
    });

    testWidgets('主题使用内嵌中文字体', (tester) async {
      await tester.pumpWidget(const FieldApp());
      await tester.pumpAndSettle();

      final ctx = tester.element(find.byType(Scaffold).first);
      expect(Theme.of(ctx).textTheme.bodyMedium?.fontFamily,
          AppTheme.fontFamily);
    });
  });

  group('管理端入口', () {
    testWidgets('可启动并渲染首页', (tester) async {
      await tester.pumpWidget(const AdminApp());
      await tester.pumpAndSettle();

      expect(find.text('管理后台'), findsOneWidget);
    });

    testWidgets('主题使用内嵌中文字体', (tester) async {
      await tester.pumpWidget(const AdminApp());
      await tester.pumpAndSettle();

      final ctx = tester.element(find.byType(Scaffold).first);
      expect(Theme.of(ctx).textTheme.bodyMedium?.fontFamily,
          AppTheme.fontFamily);
    });

    testWidgets('二级路由 /system 可直达', (tester) async {
      await tester.pumpWidget(const AdminApp());
      await tester.pumpAndSettle();

      // 通过首页按钮进入二级路由
      await tester.tap(find.text('前往二级路由（验证深链）'));
      await tester.pumpAndSettle();

      expect(find.text('系统信息'), findsOneWidget);
    });
  });

  group('两端隔离', () {
    test('员工端与管理端的应用根是两个独立类型', () {
      expect(const FieldApp(), isNot(isA<AdminApp>()));
    });
  });
}
