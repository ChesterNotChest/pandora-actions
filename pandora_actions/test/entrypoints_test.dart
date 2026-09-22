import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/admin_app.dart';
import 'package:pandora_actions/core/router/app_router.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/field/field_app.dart';

/// 两个入口的冒烟测试。
///
/// 验证点不只是「能启动」，还包括两条容易无声退化的约束：
///
/// - **两个入口共用同一个内嵌中文字体**。字体若在某端被漏掉，内网环境下
///   该端的中文会显示为豆腐块 —— 而这个问题在联网的开发机上看不出来。
/// - **两端都不写死初始路由**。写死会让深链与刷新塌回首页，而
///   openspec/specs/admin-web-hosting 要求它们停在原处。
void main() {
  // 两个入口都会建 Session 并读安全存储。测试环境没有平台通道，
  // 给一份空存储即可 —— 空存储即未登录，应用随之停在登录页，
  // 正好是这两个冒烟测试要断言的状态（也顺带避免真实网络调用）。
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  group('员工端入口', () {
    testWidgets('未登录时停在登录页', (tester) async {
      await tester.pumpWidget(const FieldApp());
      await tester.pump(); // 让 restore 的 future 完成
      await tester.pumpAndSettle();

      expect(find.text('员工端'), findsOneWidget);
    });

    testWidgets('主题使用内嵌中文字体', (tester) async {
      await tester.pumpWidget(const FieldApp());
      await tester.pump();
      await tester.pumpAndSettle();

      final ctx = tester.element(find.byType(Scaffold).first);
      expect(Theme.of(ctx).textTheme.bodyMedium?.fontFamily,
          AppTheme.fontFamily);
    });
  });

  group('管理端入口', () {
    testWidgets('未登录时停在登录页', (tester) async {
      await tester.pumpWidget(const AdminApp());
      await tester.pump();
      await tester.pumpAndSettle();

      expect(find.text('管理端'), findsOneWidget);
    });

    testWidgets('主题使用内嵌中文字体', (tester) async {
      await tester.pumpWidget(const AdminApp());
      await tester.pump();
      await tester.pumpAndSettle();

      final ctx = tester.element(find.byType(Scaffold).first);
      expect(Theme.of(ctx).textTheme.bodyMedium?.fontFamily,
          AppTheme.fontFamily);
    });
  });

  group('两端隔离', () {
    test('员工端与管理端的应用根是两个独立类型', () {
      expect(const FieldApp(), isNot(isA<AdminApp>()));
    });
  });

  group('初始路由', () {
    // Web 上取地址栏、按挂载前缀剥掉 —— 那段在单元测试里跑不到
    // （kIsWeb 为 false），只能测非 Web 的回落。
    test('非 Web 平台回落到根路径', () {
      expect(AppRouter.captureInitialLocation(), '/');
      expect(AppRouter.captureInitialLocation(mountPath: '/admins'), '/');
    });
  });
}
