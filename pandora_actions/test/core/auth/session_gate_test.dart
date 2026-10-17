import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/auth/auth_session.dart';
import 'package:pandora_actions/core/auth/auth_session_controller.dart';
import 'package:pandora_actions/core/auth/login/shared_login_page.dart';
import 'package:pandora_actions/core/auth/session_gate.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/runtime/client_endpoint.dart';
import 'package:pandora_actions/core/runtime/runtime_info.dart';
import 'package:pandora_actions/core/runtime/runtime_scope.dart';

import 'fakes.dart';

void main() {
  Widget host({
    required AuthSessionController controller,
    bool requiresAdminAdmission = false,
    Widget? child,
    WidgetBuilder? loginBuilder,
    bool withScope = true,
  }) {
    final gate = SessionGate(
      controller: controller,
      requiresAdminAdmission: requiresAdminAdmission,
      loginBuilder: loginBuilder,
      child: child ?? const Text('工作区内容'),
    );
    return MaterialApp(
      home: withScope
          ? RuntimeScope(
              handle: RuntimeHandle(
                info: RuntimeInfo.resolve(
                  endpoint: controller.endpoint,
                  defines: const <String, String>{},
                  isWeb: false,
                  isRelease: false,
                  isProfile: false,
                ),
                authRepository: controller.repository,
                session: controller,
                sessionStore: controller.store,
              ),
              child: gate,
            )
          : gate,
    );
  }

  AuthSessionController buildController({
    ClientEndpoint endpoint = ClientEndpoint.field,
    FakeAuthRepository? repository,
    FailingSessionStore? store,
  }) {
    final controller = AuthSessionController(
      endpoint: endpoint,
      repository: repository ?? FakeAuthRepository(endpoint: endpoint),
      store: store ?? FailingSessionStore(),
    );
    addTearDown(controller.dispose);
    return controller;
  }

  testWidgets('未登录：不渲染工作区，改为共用登录界面', (tester) async {
    final controller = buildController();
    await controller.restore();

    await tester.pumpWidget(host(controller: controller));
    await tester.pumpAndSettle();

    expect(find.text('工作区内容'), findsNothing);
    expect(find.byType(SharedLoginPage), findsOneWidget);
  });

  testWidgets('会话恢复中：显示占位而不放行工作区', (tester) async {
    final controller = buildController(
      store: FailingSessionStore(initial: fakeSession()),
    );

    await tester.pumpWidget(host(controller: controller));
    await tester.pump();

    expect(controller.state.status, AuthStatus.unknown);
    expect(find.text('工作区内容'), findsNothing);
    expect(find.textContaining('正在恢复登录状态'), findsOneWidget);

    // 占位里有持续旋转的进度指示器：显式卸载，避免残留动画。
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('已登录：渲染工作区', (tester) async {
    final controller = buildController(
      store: FailingSessionStore(initial: fakeSession()),
    );
    await controller.restore();

    await tester.pumpWidget(host(controller: controller));
    await tester.pumpAndSettle();

    expect(find.text('工作区内容'), findsOneWidget);
    expect(find.byType(SharedLoginPage), findsNothing);
  });

  testWidgets('登录成功后会从登录界面自动切换到工作区', (tester) async {
    final store = FailingSessionStore();
    final controller = buildController(store: store);
    await controller.restore();

    await tester.pumpWidget(host(controller: controller));
    await tester.pumpAndSettle();
    expect(find.byType(SharedLoginPage), findsOneWidget);

    await controller.login(username: 'zhangsan', password: 'secret');
    await tester.pumpAndSettle();

    expect(find.text('工作区内容'), findsOneWidget);
    expect(find.byType(SharedLoginPage), findsNothing);
  });

  testWidgets('管理端准入不足：回到登录界面且不渲染工作区', (tester) async {
    final controller = buildController(
      endpoint: ClientEndpoint.admin,
      repository: FakeAuthRepository(
        endpoint: ClientEndpoint.admin,
        session: fakeAdminSession(admission: AdminAdmission.unavailable),
      ),
      store: FailingSessionStore(),
    );
    await controller.login(username: 'boss', password: 'p');

    await tester.pumpWidget(
      host(controller: controller, requiresAdminAdmission: true),
    );
    await tester.pumpAndSettle();

    expect(find.text('工作区内容'), findsNothing);
    expect(find.byType(SharedLoginPage), findsOneWidget);
  });

  testWidgets('管理端降级后自动退出工作区', (tester) async {
    final controller = buildController(
      endpoint: ClientEndpoint.admin,
      repository: FakeAuthRepository(
        endpoint: ClientEndpoint.admin,
        session: fakeAdminSession(),
      ),
      store: FailingSessionStore(initial: fakeAdminSession()),
    );
    await controller.restore();

    await tester.pumpWidget(
      host(controller: controller, requiresAdminAdmission: true),
    );
    await tester.pumpAndSettle();
    expect(find.text('工作区内容'), findsOneWidget);

    await controller.handleFailure(AppFailure.admissionDenied());
    await tester.pumpAndSettle();

    expect(find.text('工作区内容'), findsNothing);
    expect(find.byType(SharedLoginPage), findsOneWidget);
  });

  testWidgets('可注入自定义登录界面', (tester) async {
    final controller = buildController();
    await controller.restore();

    await tester.pumpWidget(
      host(
        controller: controller,
        loginBuilder: (context) => const Text('自定义登录'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('自定义登录'), findsOneWidget);
    expect(find.byType(SharedLoginPage), findsNothing);
  });

  testWidgets('缺少运行时上下文时显示普通提示而不放行', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: SessionGate(controller: null, child: const Text('工作区内容')),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('工作区内容'), findsNothing);
    expect(find.text('暂时无法确认登录状态，请稍后重试。'), findsOneWidget);
    // 接线细节不进界面。
    expect(find.textContaining('RuntimeScope'), findsNothing);
  });

  testWidgets('管理端准入开关误用于员工端时仍然失败关闭', (tester) async {
    final controller = buildController();
    await controller.restore();

    await tester.pumpWidget(
      host(controller: controller, requiresAdminAdmission: true),
    );
    await tester.pumpAndSettle();

    expect(find.text('工作区内容'), findsNothing);
    expect(find.text('暂时无法确认登录状态，请稍后重试。'), findsOneWidget);
  });

  testWidgets('wrapper 与员工端 sessionGate 槽位签名一致', (tester) async {
    final controller = buildController(
      store: FailingSessionStore(initial: fakeSession()),
    );
    await controller.restore();
    final Widget Function(BuildContext, Widget) gate = SessionGate.wrapper(
      controller: controller,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(builder: (context) => gate(context, const Text('工作区内容'))),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('工作区内容'), findsOneWidget);
  });
}
