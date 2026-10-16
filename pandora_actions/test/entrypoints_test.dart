import 'package:flutter/material.dart';

import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/admin_app.dart';
import 'package:pandora_actions/admin/admin_session.dart';
import 'package:pandora_actions/core/api/generated/openapi.swagger.dart';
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
      expect(
        Theme.of(ctx).textTheme.bodyMedium?.fontFamily,
        AppTheme.fontFamily,
      );
    });
  });

  group('管理端入口', () {
    testWidgets('可启动并渲染首页', (tester) async {
      await tester.pumpWidget(AdminApp(session: await admittedSession()));
      await tester.pumpAndSettle();

      expect(find.text('管理后台'), findsOneWidget);
    });

    testWidgets('主题使用内嵌中文字体', (tester) async {
      await tester.pumpWidget(AdminApp(session: await admittedSession()));
      await tester.pumpAndSettle();

      final ctx = tester.element(find.byType(Scaffold).first);
      expect(
        Theme.of(ctx).textTheme.bodyMedium?.fontFamily,
        AppTheme.fontFamily,
      );
    });

    testWidgets('二级路由 /system 可直达', (tester) async {
      await tester.pumpWidget(AdminApp(session: await admittedSession()));
      await tester.pumpAndSettle();

      // 通过首页按钮进入二级路由
      await tester.tap(find.text('前往二级路由（验证深链）'));
      await tester.pumpAndSettle();

      expect(find.text('系统信息'), findsOneWidget);
    });

    testWidgets('未登录不能通过深链进入工作区', (tester) async {
      await tester.pumpWidget(const AdminApp());
      await tester.pumpAndSettle();
      expect(find.text('管理端登录'), findsOneWidget);
      expect(find.text('管理后台'), findsNothing);
    });

    testWidgets('降级后下一次页面请求清除管理端登录态', (tester) async {
      var denied = false;
      final session = await admittedSession(denied: () => denied);
      await tester.pumpWidget(AdminApp(session: session));
      await tester.pumpAndSettle();
      denied = true;
      await tester.tap(find.text('前往二级路由（验证深链）'));
      await tester.pumpAndSettle();
      expect(session.signedIn, isFalse);
      expect(find.text('管理端登录'), findsOneWidget);
      expect(find.text('没有管理端登录资格'), findsOneWidget);
      expect(find.text('系统信息'), findsNothing);
    });
  });

  group('两端隔离', () {
    test('员工端与管理端的应用根是两个独立类型', () {
      expect(const FieldApp(), isNot(isA<AdminApp>()));
    });
  });
}

Future<AdminSession> admittedSession({bool Function()? denied}) async {
  final api = Openapi.create(
    baseUrl: Uri.parse('https://test.invalid'),
    httpClient: MockClient((request) async {
      final login = request.url.path.endsWith('/login');
      if (!login && denied?.call() == true) {
        return http.Response(
          jsonEncode({
            'success': false,
            'data': null,
            'error': {'code': 'FORBIDDEN', 'message': '无权限'},
          }),
          403,
          headers: {'content-type': 'application/json'},
        );
      }
      return http.Response(
        jsonEncode({
          'success': true,
          'error': null,
          'data': login
              ? {'token': 'test-token', 'userId': 1, 'role': 'ADMIN'}
              : {'id': 1, 'name': '测试用户', 'role': 'ADMIN'},
        }),
        200,
        headers: {'content-type': 'application/json'},
      );
    }),
  );
  final session = AdminSession(api);
  await session.login(1, 'test-password');
  return session;
}
