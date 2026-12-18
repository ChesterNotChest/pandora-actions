import 'dart:async';

import 'package:chopper/chopper.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/api/backend_api.dart';
import 'package:pandora_actions/core/api/generated/client_index.dart';
import 'package:pandora_actions/core/auth/auth.dart';
import 'package:pandora_actions/core/runtime/client_endpoint.dart';
import 'package:pandora_actions/core/runtime/runtime_scope.dart';
import 'package:pandora_actions/field/api/field_api.dart';
import 'package:pandora_actions/field/api/field_data_sources.dart';
import 'package:pandora_actions/field/features/notifications/push/emas_push_bootstrap.dart';
import 'package:pandora_actions/field/features/notifications/push/emas_push_gateway.dart';
import 'package:pandora_actions/field/field_app.dart';
import 'package:pandora_actions/field/navigation/field_page_dependencies.dart';
import 'package:pandora_actions/field/navigation/field_page_slots.dart';

import '../../navigation/support/field_auth_harness.dart';

class _TwoUserAuthRepository implements AuthRepository {
  int _sequence = 0;

  @override
  ClientEndpoint get endpoint => ClientEndpoint.field;

  @override
  Future<AuthSession> login({
    required String username,
    required String password,
  }) async {
    _sequence++;
    return AuthSession(
      endpoint: endpoint,
      token: 'token-$username-$_sequence',
      user: SessionUser(
        id: username.toUpperCase(),
        username: username,
        displayName: '用户 $username',
        positionName: '员工',
      ),
      issuedAt: DateTime.utc(2026, 12, 13, 1),
      expiresAt: DateTime.utc(2026, 12, 14, 1),
    );
  }

  @override
  Future<void> logout(AuthSession session) async {}

  @override
  Future<AuthSession> refreshSession(AuthSession session) async => session;
}

class _NoCallFieldApi implements FieldApi {
  const _NoCallFieldApi(this.currentUserId);

  @override
  final String? currentUserId;

  @override
  String? get authorization => 'Bearer test';

  @override
  Future<dynamic> invoke(
    Future<Response<dynamic>> Function(Openapi, String?) request,
  ) => throw StateError('push lifecycle test must not access network');

  @override
  Future<dynamic> invokeFull({
    required String cacheKey,
    required Future<Response<dynamic>> Function(Openapi, String?) request,
  }) => throw StateError('push lifecycle test must not access network');

  @override
  Future<ConditionalReadResult> invokeConditional({
    required String cacheKey,
    required Future<Response<dynamic>> Function(Openapi, String?, String?)
    request,
  }) => throw StateError('push lifecycle test must not access network');
}

void main() {
  const secureStorage = MethodChannel(
    'plugins.it_nomads.com/flutter_secure_storage',
  );
  late InMemoryEmasPushGateway gateway;

  setUp(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(secureStorage, (_) async => null);
    gateway = InMemoryEmasPushGateway();
    await EmasPushBootstrap.resetForTest(pushGateway: gateway);
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(secureStorage, null);
    await EmasPushBootstrap.resetForTest();
    await gateway.dispose();
  });

  testWidgets('A解绑未完成时B登录并resume不提前绑定B', (WidgetTester tester) async {
    addTearDown(() => tester.pumpWidget(const SizedBox.shrink()));
    addTearDown(
      () => tester.binding.handleAppLifecycleStateChanged(
        AppLifecycleState.resumed,
      ),
    );

    final runtime = await FieldAuthHarness.signedOutRuntime(
      repository: _TwoUserAuthRepository(),
    );
    addTearDown(runtime.dispose);

    await tester.pumpWidget(
      RuntimeScope(
        handle: runtime,
        child: FieldApp(
          dataSourcesFactory: (RuntimeHandle runtime) =>
              FieldDataSources.fromApi(
                _NoCallFieldApi(runtime.session.user?.id),
              ),
          slots: FieldPageSlots(
            home: (FieldPageDependencies _) =>
                const Scaffold(body: Text('home')),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await runtime.session.login(username: 'a', password: 'secret');
    await tester.pumpAndSettle();
    expect(gateway.registeredAccounts, <String>['A']);

    // A 退出后 unbind 一直未完成；此时切 B 并触发前台 resume。
    final unbindGate = Completer<void>();
    gateway.unbindGate = unbindGate;
    await runtime.session.logout();
    await tester.pump();
    expect(gateway.lifecycleEvents, contains('unbind:start'));
    expect(gateway.lifecycleEvents, isNot(contains('unbind:end')));

    await runtime.session.login(username: 'b', password: 'secret');
    await tester.pump();
    await tester.pump();
    expect(
      gateway.registeredAccounts,
      isNot(contains('B')),
      reason: 'B 的 start 必须排在 A 的 stop 之后',
    );

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    await tester.pump();
    expect(
      gateway.registeredAccounts,
      isNot(contains('B')),
      reason: 'A 解绑未完成时，前台 resume 不得绕过队列提前绑定 B',
    );

    unbindGate.complete();
    gateway.unbindGate = null;
    await tester.pumpAndSettle();

    expect(gateway.registeredAccounts.last, 'B');
    final int firstBBind = gateway.lifecycleEvents.indexOf('bind:B');
    final int lastUnbindEnd = gateway.lifecycleEvents.lastIndexOf('unbind:end');
    expect(firstBBind, isNonNegative);
    expect(
      firstBBind,
      greaterThan(lastUnbindEnd),
      reason: '最终绑定必须发生在旧账号清理完成之后，且仍属于 B',
    );
  });
}
