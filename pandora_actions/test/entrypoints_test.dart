import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/admin_app.dart';
import 'package:pandora_actions/core/runtime/client_endpoint.dart';
import 'package:pandora_actions/field/splash/field_splash_screen.dart';
import 'package:pandora_actions/core/runtime/runtime_scope.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/field/field_app.dart';
import 'package:pandora_actions/main_admin.dart' as main_admin;
import 'package:pandora_actions/main_field.dart' as main_field;

import 'core/auth/fakes.dart';
import '../tool/check_entrypoint_isolation.dart' as boundaries;

/// 两个入口的结构与启动验证。
///
/// 覆盖 frontend--client-entrypoints 的「双入口结构」「共享代码的边界」
/// 「共用界面元素的单一实现」以及构建资源部分的静态可判定项。
/// 产物级隔离与浏览器预算由 tool/ 下的脚本验证（父执行）。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('双入口结构', () {
    const themeStorage = MethodChannel(
      'plugins.it_nomads.com/flutter_secure_storage',
    );
    setUp(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(themeStorage, (_) async => null);
    });
    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(themeStorage, null);
    });
    test('两个入口文件与共享目录都存在', () {
      expect(File('lib/main_field.dart').existsSync(), isTrue);
      expect(File('lib/main_admin.dart').existsSync(), isTrue);
      expect(Directory('lib/core').existsSync(), isTrue);
    });

    test('入口只包含本端代码', () {
      final fieldSource = File('lib/main_field.dart').readAsStringSync();
      final adminSource = File('lib/main_admin.dart').readAsStringSync();

      expect(fieldSource, contains("import 'field/field_app.dart'"));
      expect(fieldSource, isNot(contains("import 'admin/")));
      expect(adminSource, contains("import 'admin/admin_app.dart'"));
      expect(adminSource, isNot(contains("import 'field/")));
    });

    testWidgets('入口通过 RuntimeScope 注入运行时上下文，并用各自的应用根', (tester) async {
      final handle = fakeRuntimeHandle();
      addTearDown(handle.dispose);

      final fieldRoot = main_field.fieldAppRoot(
        handle,
        splashMinimum: Duration.zero,
      );
      expect(fieldRoot, isA<RuntimeScope>());
      expect((fieldRoot as RuntimeScope).handle, same(handle));
      await tester.pumpWidget(fieldRoot);
      for (var frame = 0; frame < 20; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
        if (find.byType(FieldApp).evaluate().isNotEmpty) break;
      }
      expect(find.byType(FieldApp), findsOneWidget);
      expect(find.byType(AdminApp), findsNothing);
      expect(
        RuntimeScope.of(tester.element(find.byType(FieldApp))),
        same(handle),
      );
      await tester.pumpWidget(const SizedBox.shrink());

      final adminHandle = fakeRuntimeHandle(endpoint: ClientEndpoint.admin);
      addTearDown(adminHandle.dispose);
      final adminRoot = main_admin.adminAppRoot(adminHandle);
      expect((adminRoot as RuntimeScope).child, isA<AdminApp>());
    });

    test('入口启动函数按端创建，且默认未连接业务接口', () async {
      final field = await main_field.startFieldRuntime(
        sessionStore: FailingSessionStore(),
        defines: const <String, String>{},
        restoreSessionOnStart: false,
        initializeBindings: false,
        usePathRouting: false,
      );
      addTearDown(field.dispose);
      final admin = await main_admin.startAdminRuntime(
        sessionStore: FailingSessionStore(),
        defines: const <String, String>{},
        restoreSessionOnStart: false,
        initializeBindings: false,
        usePathRouting: false,
        // 管理端发布形态是 Web：据此断言默认基础路径。
        isWeb: true,
      );
      addTearDown(admin.dispose);

      expect(field.info.endpoint, ClientEndpoint.field);
      expect(admin.info.endpoint, ClientEndpoint.admin);
      expect(admin.info.baseHref, '/admins/');
    });

    testWidgets('员工端入口 main() 先显示开屏，再渲染员工端界面', (tester) async {
      await main_field.main();
      await tester.pump();

      // 开屏先于应用出现，且至少停留 3 秒；逐帧推进避免动画时间跳变。
      expect(find.byType(FieldSplashScreen), findsOneWidget);
      for (var i = 0; i < 156; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(find.byType(FieldSplashScreen), findsOneWidget);
      expect(find.byType(FieldApp), findsNothing);
      for (var i = 0; i < 34; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(find.byType(FieldApp), findsOneWidget);
      await tester.pumpAndSettle();

      expect(find.byType(RuntimeScope), findsOneWidget);
      expect(find.byType(FieldApp), findsOneWidget);
      expect(find.byType(AdminApp), findsNothing);

      // 显式卸载外壳，避免残留动画/计时器影响后续用例。
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('管理端入口 main() 可启动并渲染管理端界面', (tester) async {
      // 直接调用 runApp 前先建立本用例的帧时钟，避免沿用上一用例的 warm-up 时间。
      tester.binding.resetEpoch();
      await main_admin.main();
      await tester.pump();
      // VM 中的 deferred loadLibrary 使用零时长计时器；推进到后台预加载结束。
      await tester.pumpAndSettle();

      expect(find.byType(RuntimeScope), findsOneWidget);
      expect(find.byType(AdminApp), findsOneWidget);
      expect(find.byType(FieldApp), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
    });
  });

  group('两端隔离', () {
    test('路由表不手工重复 /admins 前缀（基础路径由构建参数提供）', () {
      // 允许单独出现部署基础路径本身（如运行时信息展示），
      // 但应用内路径不得写成 '/admins/xxx'。
      final prefixedPath = RegExp('[\'"]/admins/[^\'"]');
      for (final path in <String>[
        'lib/field/field_app.dart',
        'lib/admin/admin_app.dart',
        'lib/main_field.dart',
        'lib/main_admin.dart',
      ]) {
        final source = File(path).readAsStringSync();
        expect(
          prefixedPath.hasMatch(source),
          isFalse,
          reason: '$path 把 /admins 前缀写进了应用内路径',
        );
      }
    });

    test('共享目录不依赖任何一端（core 边界）', () {
      final offenders = <String>[];
      for (final entity in Directory('lib/core').listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) {
          continue;
        }
        final source = entity.readAsStringSync();
        if (source.contains("package:pandora_actions/field/") ||
            source.contains("package:pandora_actions/admin/") ||
            source.contains("'../../field/") ||
            source.contains("'../../admin/")) {
          offenders.add(entity.path);
        }
      }

      expect(offenders, isEmpty, reason: '共享目录不得出现端特有代码');
    });

    test('通知领域端口不依赖 API 传输与 JSON 映射', () {
      final source = File(
        'lib/field/features/notifications/notification_repository.dart',
      ).readAsStringSync();
      for (final dependency in [
        'core/api/generated/',
        'field_api.dart',
        'field_api_mapping.dart',
        'fromJson',
        'api.invoke',
      ]) {
        expect(
          source,
          isNot(contains(dependency)),
          reason: '通知传输与映射必须放在 api/ 适配器',
        );
      }
    });

    test('业务页面不直接消费生成 client', () {
      final offenders = <String>[];
      for (final dir in <String>['lib/field', 'lib/admin']) {
        final directory = Directory(dir);
        if (!directory.existsSync()) {
          continue;
        }
        for (final entity in directory.listSync(recursive: true)) {
          if (entity is! File || !entity.path.endsWith('.dart')) {
            continue;
          }
          final source = entity.readAsStringSync();
          if (source.contains('core/api/generated/') &&
              !boundaries.isApiAdapterPath(entity.path)) {
            offenders.add(entity.path);
          }
        }
      }

      expect(offenders, isEmpty, reason: '页面数据与操作必须走各自的 port，不得直接拿响应 JSON');
    });
  });

  group('共用界面元素的单一实现', () {
    test('登录界面全工程只有一份实现', () {
      // 只统计公开类（`class XxxLoginPage`）；`_SharedLoginPageState` 是同一份
      // 实现的私有 State，不算第二份登录界面。
      final declarations = <String>[];
      final publicLoginClass = RegExp(
        r'class\s+([A-Z]\w*(?:LoginPage|LoginView|LoginScreen|LoginForm|LoginCard)\w*)',
      );
      for (final entity in Directory('lib').listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) {
          continue;
        }
        for (final match in publicLoginClass.allMatches(
          entity.readAsStringSync(),
        )) {
          // 统一为 `/`，避免 Windows 反斜杠让断言依赖平台。
          declarations.add(
            '${entity.path.replaceAll('\\', '/')}#${match.group(1)}',
          );
        }
      }

      expect(declarations, hasLength(1));
      expect(
        declarations.single,
        allOf(
          contains('lib/core/auth/login/shared_login_page.dart'),
          contains('#SharedLoginPage'),
        ),
      );
      for (final path in [
        'lib/field/field_app.dart',
        'lib/admin/admin_app.dart',
      ]) {
        final source = File(path).readAsStringSync();
        expect(source, contains('SharedLoginPage('), reason: '$path 应使用共用登录页');
      }
    });
  });

  group('发布构建资源（静态可判定项）', () {
    testWidgets('文字层级全部映射内嵌中文字体（避免公网字体回退请求）', (tester) async {
      late BuildContext captured;
      late ThemeData theme;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Builder(
            builder: (context) {
              captured = context;
              theme = Theme.of(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      final themeStyles = <String, TextStyle?>{
        'displayLarge': theme.textTheme.displayLarge,
        'displayMedium': theme.textTheme.displayMedium,
        'displaySmall': theme.textTheme.displaySmall,
        'headlineLarge': theme.textTheme.headlineLarge,
        'headlineMedium': theme.textTheme.headlineMedium,
        'headlineSmall': theme.textTheme.headlineSmall,
        'titleLarge': theme.textTheme.titleLarge,
        'titleMedium': theme.textTheme.titleMedium,
        'titleSmall': theme.textTheme.titleSmall,
        'bodyLarge': theme.textTheme.bodyLarge,
        'bodyMedium': theme.textTheme.bodyMedium,
        'bodySmall': theme.textTheme.bodySmall,
        'labelLarge': theme.textTheme.labelLarge,
        'labelMedium': theme.textTheme.labelMedium,
        'labelSmall': theme.textTheme.labelSmall,
      };
      themeStyles.forEach((name, style) {
        // null 的层级会继承主题默认字体族，不算缺口。
        if (style == null) {
          return;
        }
        expect(
          style.fontFamily,
          AppTheme.fontFamily,
          reason: 'TextTheme.$name 未映射内嵌字体，运行时可能回退到公网字体',
        );
      });

      final appText = AppTheme.text(captured);
      final appStyles = <String, TextStyle>{
        'pageTitle': appText.pageTitle,
        'section': appText.section,
        'body': appText.body,
        'dense': appText.dense,
        'nav': appText.nav,
      };
      appStyles.forEach((name, style) {
        expect(
          style.fontFamily,
          AppTheme.fontFamily,
          reason: 'AppTextStyles.$name 未映射内嵌字体，运行时可能回退到公网字体',
        );
      });
    });

    test('管理端引导脚本使用产物内置渲染引擎且含构建占位符', () {
      final source = File('web/flutter_bootstrap.js').readAsStringSync();

      expect(source, contains('{{flutter_js}}'));
      expect(source, contains('{{flutter_build_config}}'));
      expect(source, contains('canvaskit'));
      expect(source, isNot(contains('gstatic')));
      expect(source, contains('__pandoraEntryReady'));
    });

    test('入口页面使用基础路径占位符且不引用外部域名', () {
      final source = File('web/index.html').readAsStringSync();

      expect(source, contains(r'$FLUTTER_BASE_HREF'));
      expect(source, contains('flutter_bootstrap.js'));
      expect(source, isNot(contains('gstatic')));
      expect(source, isNot(contains('http://')));
      expect(source, isNot(contains('https://')));
    });

    test('两端都内嵌中文字体', () {
      final pubspec = File('pubspec.yaml').readAsStringSync();

      expect(pubspec, contains('NotoSansSC'));
      expect(pubspec, contains('assets/fonts/NotoSansSC-VF.ttf'));
    });

    test('预压缩与浏览器验收工具存在（远端/父执行）', () {
      expect(File('tool/check_entrypoint_isolation.dart').existsSync(), isTrue);
      expect(File('tool/check_web_release.dart').existsSync(), isTrue);
      expect(File('tool/browser_load_acceptance.dart').existsSync(), isTrue);
    });
  });
}
