import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pandora_actions/core/api/adapters/auth_repository_adapter.dart';
import 'package:pandora_actions/core/auth/auth_repository.dart';
import 'package:pandora_actions/core/auth/auth_session.dart';
import 'package:pandora_actions/core/auth/auth_session_controller.dart';
import 'package:pandora_actions/core/auth/session_store.dart';
import 'package:pandora_actions/core/router/app_router.dart';
import 'package:pandora_actions/core/runtime/client_bootstrap.dart';
import 'package:pandora_actions/core/runtime/client_endpoint.dart';
import 'package:pandora_actions/core/runtime/runtime_scope.dart';

import '../auth/fakes.dart';

/// 读取永不完成的存储：用于验证启动不被会话恢复阻塞。
class _PendingReadStore implements SessionStore {
  final Completer<AuthSession?> completer = Completer<AuthSession?>();

  @override
  Future<AuthSession?> read(ClientEndpoint endpoint) => completer.future;

  @override
  Future<void> write(ClientEndpoint endpoint, AuthSession session) async {}

  @override
  Future<void> clear(ClientEndpoint endpoint) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('入口启动（ClientBootstrap）', () {
    test('启动不发起任何后端请求，只读取本机会话', () async {
      final repository = FakeAuthRepository();
      final store = FailingSessionStore(initial: fakeSession());

      final handle = await ClientBootstrap.start(
        ClientEndpoint.field,
        repositoryFactory: (_) => repository,
        sessionStore: store,
        defines: const <String, String>{},
        restoreSessionOnStart: false,
        initializeBindings: false,
        usePathRouting: false,
      );
      addTearDown(handle.dispose);

      await handle.session.restore();

      expect(handle.session.isSignedIn, isTrue);
      expect(repository.loginCalls, 0);
      expect(repository.refreshCalls, 0);
      expect(repository.logoutCalls, 0);
      expect(store.readCount, 1);
      expect(handle.info.endpoint, ClientEndpoint.field);
    });

    test('未注入适配器时使用未连接实现：登录明确失败', () async {
      final handle = await ClientBootstrap.start(
        ClientEndpoint.admin,
        sessionStore: FailingSessionStore(),
        defines: const <String, String>{},
        restoreSessionOnStart: false,
        initializeBindings: false,
        usePathRouting: false,
      );
      addTearDown(handle.dispose);

      expect(handle.authRepository, isA<UnavailableAuthRepository>());
      expect(handle.businessApiConnected, isFalse);
      expect(ClientBootstrap.isBusinessApiConnected, isFalse);

      final outcome = await handle.session.login(username: 'u', password: 'p');

      expect(outcome, isA<AuthLoginFailed>());
      expect(handle.session.isSignedIn, isFalse);
      // 用户只看到普通不可用文案；原因留在开发记录里。
      expect(handle.session.state.failure?.userMessage, '登录暂时不可用，请稍后重试。');
      expect(handle.session.state.failure?.code, 'AUTH_UNAVAILABLE');
      expect(
        handle.session.state.failure?.developerDetail,
        contains('PANDORA_API_BASE_URL'),
      );
    });

    test('配置后端地址时生产默认路径注入真实适配器', () async {
      final handle = await ClientBootstrap.start(
        ClientEndpoint.field,
        sessionStore: FailingSessionStore(),
        defines: const <String, String>{
          'PANDORA_API_BASE_URL': 'https://pandora.example.com',
        },
        restoreSessionOnStart: false,
        initializeBindings: false,
        usePathRouting: false,
      );
      addTearDown(handle.dispose);

      expect(handle.authRepository, isA<BackendAuthRepository>());
      expect(handle.businessApiConnected, isTrue);
      expect(handle.info.apiBaseUrl.toString(), 'https://pandora.example.com');
    });

    test('管理端 Web 启动带默认 /admins/ 基础路径', () async {
      final handle = await ClientBootstrap.start(
        ClientEndpoint.admin,
        sessionStore: FailingSessionStore(),
        defines: const <String, String>{},
        restoreSessionOnStart: false,
        initializeBindings: false,
        usePathRouting: false,
        isWeb: true,
      );
      addTearDown(handle.dispose);

      expect(handle.info.baseHref, '/admins/');
    });

    test('原生启动不带 Web 基础路径，也不谎报地址', () async {
      final handle = await ClientBootstrap.start(
        ClientEndpoint.admin,
        sessionStore: FailingSessionStore(),
        defines: const <String, String>{},
        restoreSessionOnStart: false,
        initializeBindings: false,
        usePathRouting: false,
        isWeb: false,
      );
      addTearDown(handle.dispose);

      expect(handle.info.baseHref, isNull);
      expect(handle.info.rendererLabel, '原生');
    });

    test('默认会在启动后异步恢复会话，不阻塞调用方', () async {
      final store = _PendingReadStore();

      final handle = await ClientBootstrap.start(
        ClientEndpoint.field,
        sessionStore: store,
        defines: const <String, String>{},
        initializeBindings: false,
        usePathRouting: false,
      );
      addTearDown(handle.dispose);

      // 存储读取尚未完成，但启动已经返回：首帧不被会话恢复阻塞。
      expect(handle.session.state.status, AuthStatus.restoring);

      store.completer.complete(fakeSession());
      await Future<void>.delayed(Duration.zero);

      expect(handle.session.isSignedIn, isTrue);
    });
  });

  group('RuntimeScope 注入', () {
    testWidgets('页面可取得同一份运行时依赖', (tester) async {
      final repository = FakeAuthRepository();
      final store = FailingSessionStore(initial: fakeSession());
      final handle = await ClientBootstrap.start(
        ClientEndpoint.field,
        repositoryFactory: (_) => repository,
        sessionStore: store,
        defines: const <String, String>{},
        restoreSessionOnStart: false,
        initializeBindings: false,
        usePathRouting: false,
      );
      addTearDown(handle.dispose);

      late RuntimeHandle seen;
      late BuildContext captured;
      await tester.pumpWidget(
        RuntimeScope(
          handle: handle,
          child: MaterialApp(
            home: Builder(
              builder: (context) {
                captured = context;
                seen = RuntimeScope.of(context);
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );

      expect(identical(seen, handle), isTrue);
      expect(
        identical(RuntimeScope.sessionOf(captured), handle.session),
        isTrue,
      );
      expect(identical(RuntimeScope.infoOf(captured), handle.info), isTrue);
      expect(RuntimeScope.maybeOf(captured), isNotNull);
    });

    testWidgets('未安装 RuntimeScope 时给出可诊断的错误', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              expect(() => RuntimeScope.of(context), throwsFlutterError);
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      expect(
        RuntimeScope.maybeOf(tester.element(find.byType(SizedBox).first)),
        isNull,
      );
    });
  });

  group('路由工具', () {
    test('原生与测试环境调用 usePathRouting 是空操作', () {
      expect(() => AppRouter.usePathRouting(), returnsNormally);
    });

    test('登录路径判定覆盖查询串与子路径', () {
      expect(AppRoutes.login, '/login');
      expect(AppRoutes.isLoginLocation('/login'), isTrue);
      expect(AppRoutes.isLoginLocation('/login?next=/'), isTrue);
      expect(AppRoutes.isLoginLocation('/login/help'), isTrue);
      expect(AppRoutes.isLoginLocation('/'), isFalse);
      expect(AppRoutes.isLoginLocation('/logins'), isFalse);
    });

    testWidgets('createRouter 使用共用兜底页', (tester) async {
      final router = AppRouter.createRouter(
        routes: <RouteBase>[
          GoRoute(path: '/', builder: (context, state) => const Text('首页')),
        ],
        initialLocation: '/missing',
      );

      await tester.pumpWidget(MaterialApp.router(routerConfig: router));
      await tester.pumpAndSettle();

      expect(find.text('页面不存在'), findsOneWidget);
      expect(find.textContaining('/missing'), findsOneWidget);
    });
  });
}
