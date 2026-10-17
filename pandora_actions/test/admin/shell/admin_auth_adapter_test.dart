import '../../core/auth/in_memory_session_store.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/admin_app.dart';
import 'package:pandora_actions/admin/shell/admin_auth_adapter.dart';
import 'package:pandora_actions/admin/shell/admin_login_gate.dart';
import 'package:pandora_actions/admin/shell/admin_nav_rail.dart';
import 'package:pandora_actions/admin/shell/admin_routes.dart';
import 'package:pandora_actions/admin/shell/admin_session.dart';
import 'package:pandora_actions/admin/shell/admin_work_area.dart';
import 'package:pandora_actions/core/auth/auth.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/runtime/client_endpoint.dart';
import 'package:pandora_actions/core/runtime/runtime_info.dart';
import 'package:pandora_actions/core/runtime/runtime_scope.dart';

import 'support/admin_shell_test_support.dart';

/// 与 `frontend--client-entrypoints` 的共享会话控制器对接的行为验证。
///
/// 这些测试使用对方**已发布的公共 API**（`AuthSessionController`、
/// `InMemorySessionStore`、`UnavailableAuthRepository`、`SharedLoginPage`），
/// 不引入任何测试专用文件，也不复制第二套登录或会话实现。
void main() {
  AuthSession sessionFor({
    required ClientEndpoint endpoint,
    required AdminAdmission admission,
    String positionName = '管理员',
    String displayName = '管理员甲',
  }) {
    return AuthSession(
      endpoint: endpoint,
      token: 'token-${endpoint.name}',
      user: SessionUser(
        id: 'u-1',
        username: 'admin01',
        displayName: displayName,
        positionName: positionName,
      ),
      issuedAt: DateTime.now().toUtc(),
      adminAdmission: admission,
    );
  }

  RuntimeHandle handleFor(
    InMemorySessionStore store,
    AuthSessionController controller,
  ) {
    return RuntimeHandle(
      info: RuntimeInfo.resolve(
        endpoint: ClientEndpoint.admin,
        defines: const <String, String>{},
        isWeb: false,
        isRelease: false,
        isProfile: false,
      ),
      authRepository: const UnavailableAuthRepository(
        endpoint: ClientEndpoint.admin,
      ),
      session: controller,
      sessionStore: store,
    );
  }

  group('mapAdminSessionState', () {
    test('只有后端 granted 才映射为已准入', () {
      final snapshot = mapAdminSessionState(
        AuthSessionState(
          status: AuthStatus.signedIn,
          session: sessionFor(
            endpoint: ClientEndpoint.admin,
            admission: AdminAdmission.granted,
          ),
        ),
      );
      expect(snapshot.status, AdminAdmissionStatus.admitted);
      expect(snapshot.isAdmitted, isTrue);
      expect(snapshot.principal!.displayName, '管理员甲');
      expect(snapshot.principal!.position, AdminPosition.administrator);
    });

    test('后端拒绝与未给出结论都不放行', () {
      final denied = mapAdminSessionState(
        AuthSessionState(
          status: AuthStatus.signedIn,
          session: sessionFor(
            endpoint: ClientEndpoint.admin,
            admission: AdminAdmission.denied,
          ),
        ),
      );
      expect(denied.status, AdminAdmissionStatus.deniedNotEligible);
      expect(denied.isAdmitted, isFalse);

      final unavailable = mapAdminSessionState(
        AuthSessionState(
          status: AuthStatus.signedIn,
          session: sessionFor(
            endpoint: ClientEndpoint.admin,
            admission: AdminAdmission.unavailable,
          ),
        ),
      );
      expect(unavailable.status, AdminAdmissionStatus.unavailable);
      expect(unavailable.isAdmitted, isFalse);
    });

    test('员工端会话不适用于管理端工作区', () {
      final snapshot = mapAdminSessionState(
        AuthSessionState(
          status: AuthStatus.signedIn,
          session: sessionFor(
            endpoint: ClientEndpoint.field,
            admission: AdminAdmission.notApplicable,
          ),
        ),
      );
      expect(snapshot.isAdmitted, isFalse);
      expect(snapshot.status, AdminAdmissionStatus.unavailable);
    });

    test('恢复与登录中映射为 checking，不当作未登录', () {
      for (final status in <AuthStatus>[
        AuthStatus.unknown,
        AuthStatus.restoring,
        AuthStatus.signingIn,
      ]) {
        final snapshot = mapAdminSessionState(AuthSessionState(status: status));
        expect(
          snapshot.status,
          AdminAdmissionStatus.checking,
          reason: '$status 不应映射为未登录',
        );
        expect(snapshot.isAdmitted, isFalse);
      }
    });

    test('准入被拒的失败映射为已退出管理端，说明取自失败信息', () {
      final snapshot = mapAdminSessionState(
        AuthSessionState(
          status: AuthStatus.signedOut,
          failure: AppFailure.admissionDenied(message: '职位已变更，管理端登录态已清除。'),
        ),
      );
      expect(snapshot.status, AdminAdmissionStatus.deniedDowngraded);
      expect(snapshot.message, '职位已变更，管理端登录态已清除。');
    });

    test('未给出准入结论的失败映射为不可用，并保留可展示说明', () {
      final failure = AppFailure.adminAdmissionUnavailable();
      final snapshot = mapAdminSessionState(
        AuthSessionState(status: AuthStatus.signedOut, failure: failure),
      );
      expect(snapshot.status, AdminAdmissionStatus.unavailable);
      expect(snapshot.isAdmitted, isFalse);
      // 说明直接取自公共失败类型，不复制 core 的文案（文案后续调整不需要改本测试）。
      expect(snapshot.message, failure.userMessage);
      expect(snapshot.message, isNotEmpty);
    });

    test('未识别的职位名不猜测', () {
      final snapshot = mapAdminSessionState(
        AuthSessionState(
          status: AuthStatus.signedIn,
          session: sessionFor(
            endpoint: ClientEndpoint.admin,
            admission: AdminAdmission.granted,
            positionName: '未知职位名',
          ),
        ),
      );
      expect(snapshot.isAdmitted, isTrue);
      expect(snapshot.principal!.position, isNull);
    });

    test('职位名只接受既有取值，不做字符串猜测', () {
      // 既有取值：枚举名与规格中的中文职位名。
      expect(
        AdminPosition.tryParse('administrator'),
        AdminPosition.administrator,
      );
      expect(AdminPosition.tryParse('管理员'), AdminPosition.administrator);
      expect(
        AdminPosition.tryParse('departmentHead'),
        AdminPosition.departmentHead,
      );
      expect(AdminPosition.tryParse('部门老总'), AdminPosition.departmentHead);
      expect(AdminPosition.tryParse('teamLead'), AdminPosition.teamLead);
      expect(AdminPosition.tryParse('employee'), AdminPosition.employee);
      // 仅容忍首尾空白，不做其它变形。
      expect(AdminPosition.tryParse('  员工 '), AdminPosition.employee);
      // 别名 / 大小写变体 / 分隔符变体 / 模糊值一律不猜 → null。
      expect(AdminPosition.tryParse('admin'), isNull);
      expect(AdminPosition.tryParse('staff'), isNull);
      expect(AdminPosition.tryParse('department_head'), isNull);
      expect(AdminPosition.tryParse('Admin'), isNull);
      expect(AdminPosition.tryParse('董事长'), isNull);
      expect(AdminPosition.tryParse(''), isNull);
      expect(AdminPosition.tryParse(null), isNull);
    });
  });

  group('AuthSessionControllerAdminPort', () {
    testWidgets('准入由共享会话控制器给出；降级只清管理端会话并返回登录页', (tester) async {
      final store = InMemorySessionStore();
      // 同一台设备上同时存在员工端会话：管理端降级不得影响它。
      await store.write(
        ClientEndpoint.field,
        sessionFor(
          endpoint: ClientEndpoint.field,
          admission: AdminAdmission.notApplicable,
        ),
      );
      await store.write(
        ClientEndpoint.admin,
        sessionFor(
          endpoint: ClientEndpoint.admin,
          admission: AdminAdmission.granted,
        ),
      );

      final controller = AuthSessionController(
        endpoint: ClientEndpoint.admin,
        repository: const UnavailableAuthRepository(
          endpoint: ClientEndpoint.admin,
        ),
        store: store,
      );
      addTearDown(controller.dispose);
      await controller.restore();

      final adapter = AuthSessionControllerAdminPort(controller);
      addTearDown(adapter.dispose);

      await pumpAdminApp(
        tester,
        session: adapter,
        initialLocation: AdminRoutes.personnel,
      );

      // 后端 granted → 进入工作区。
      expect(find.byType(AdminWorkArea), findsOneWidget);
      expect(find.byType(AdminLoginGate), findsNothing);
      expect(find.text('职位：管理员'), findsOneWidget);

      // 下一次管理端请求被拒（职位已降为员工）。
      await adapter.reportAdmissionDenied(
        AdminDenialReason.downgradedToEmployee,
      );
      await tester.pumpAndSettle();

      expect(find.byType(AdminWorkArea), findsNothing);
      expect(find.byType(AdminNavRail), findsNothing);
      expect(find.textContaining('管理端登录态已清除'), findsOneWidget);
      // 只清管理端本机会话；员工端会话保持不变。
      expect(store.contains(ClientEndpoint.admin), isFalse);
      expect(store.contains(ClientEndpoint.field), isTrue);
      expect(controller.state.isSignedIn, isFalse);
    });

    testWidgets('有 RuntimeScope 时登录路由使用共用登录界面', (tester) async {
      final store = InMemorySessionStore();
      final controller = AuthSessionController(
        endpoint: ClientEndpoint.admin,
        repository: const UnavailableAuthRepository(
          endpoint: ClientEndpoint.admin,
        ),
        store: store,
      );
      addTearDown(controller.dispose);
      await controller.restore();
      final handle = handleFor(store, controller);

      await tester.pumpWidget(
        RuntimeScope(
          handle: handle,
          child: AdminApp(
            bindings: shellTestBindings(),
            initialLocation: AdminRoutes.login,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 共用登录界面（唯一实现），不是外壳的兜底视图。
      expect(find.byType(SharedLoginPage), findsOneWidget);
      expect(find.byType(AdminLoginGate), findsNothing);
      expect(find.byKey(LoginKeys.usernameField), findsOneWidget);
      expect(find.byKey(LoginKeys.passwordField), findsOneWidget);
      expect(find.byKey(LoginKeys.submitButton), findsOneWidget);
      // 未连接后端时提交后如实失败，不自动进入工作区。
      expect(find.byType(AdminWorkArea), findsNothing);
    });

    testWidgets('RuntimeScope 恢复出已准入管理端会话时进入工作区', (tester) async {
      final store = InMemorySessionStore();
      await store.write(
        ClientEndpoint.admin,
        sessionFor(
          endpoint: ClientEndpoint.admin,
          admission: AdminAdmission.granted,
        ),
      );
      final controller = AuthSessionController(
        endpoint: ClientEndpoint.admin,
        repository: const UnavailableAuthRepository(
          endpoint: ClientEndpoint.admin,
        ),
        store: store,
      );
      addTearDown(controller.dispose);
      await controller.restore();
      expect(controller.state.canEnterAdminWorkspace, isTrue);
      final handle = handleFor(store, controller);

      await tester.pumpWidget(
        RuntimeScope(
          handle: handle,
          child: AdminApp(
            bindings: shellTestBindings(),
            initialLocation: AdminRoutes.system,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(AdminWorkArea), findsOneWidget);
      expect(find.text('测试页面：系统'), findsOneWidget);
      expect(find.text('管理员甲 · 管理员'), findsOneWidget);
    });
  });

  group('准入只取服务端事实（职位名不参与判定）', () {
    /// 用真实共享会话控制器恢复出一个管理端会话，并适配成外壳端口。
    Future<AuthSessionControllerAdminPort> adapterWithStoredSession({
      required AdminAdmission admission,
      String positionName = '管理员',
    }) async {
      final store = InMemorySessionStore();
      await store.write(
        ClientEndpoint.admin,
        sessionFor(
          endpoint: ClientEndpoint.admin,
          admission: admission,
          positionName: positionName,
        ),
      );
      final controller = AuthSessionController(
        endpoint: ClientEndpoint.admin,
        repository: const UnavailableAuthRepository(
          endpoint: ClientEndpoint.admin,
        ),
        store: store,
      );
      addTearDown(controller.dispose);
      await controller.restore();
      final adapter = AuthSessionControllerAdminPort(controller);
      addTearDown(adapter.dispose);
      return adapter;
    }

    testWidgets('服务端 granted：四个允许职位名都进入工作区', (tester) async {
      for (final positionName in <String>['管理员', '创始人', '部门老总', '团队长']) {
        final adapter = await adapterWithStoredSession(
          admission: AdminAdmission.granted,
          positionName: positionName,
        );
        await pumpAdminApp(
          tester,
          session: adapter,
          initialLocation: AdminRoutes.personnel,
        );

        expect(
          find.byType(AdminWorkArea),
          findsOneWidget,
          reason: '$positionName 未进入工作区',
        );
        expect(find.byType(AdminLoginGate), findsNothing);
        expect(find.text('职位：$positionName'), findsOneWidget);
      }
    });

    testWidgets('服务端 granted 不因职位名是员工而被前端拦下（事实优先）', (tester) async {
      final adapter = await adapterWithStoredSession(
        admission: AdminAdmission.granted,
        positionName: '员工',
      );

      await pumpAdminApp(
        tester,
        session: adapter,
        initialLocation: AdminRoutes.personnel,
      );

      // 前端不按职位名自行判定准入：以服务端结论为准。
      expect(find.byType(AdminWorkArea), findsOneWidget);
      expect(find.text('职位：员工'), findsOneWidget);
      expect(find.byType(AdminLoginGate), findsNothing);
    });

    testWidgets('服务端 denied：职位名是管理员也不进入工作区', (tester) async {
      final adapter = await adapterWithStoredSession(
        admission: AdminAdmission.denied,
        positionName: '管理员',
      );

      await pumpAdminApp(
        tester,
        session: adapter,
        initialLocation: AdminRoutes.personnel,
      );

      expect(find.byType(AdminWorkArea), findsNothing);
      expect(find.byType(AdminNavRail), findsNothing);
      expect(find.textContaining('没有管理端登录资格'), findsOneWidget);
    });

    testWidgets('服务端未给出准入结论：不进入工作区并如实说明', (tester) async {
      // 先以服务端 granted 进入，再收到「未取得准入结论」的请求层失败。
      final adapter = await adapterWithStoredSession(
        admission: AdminAdmission.granted,
      );

      await pumpAdminApp(
        tester,
        session: adapter,
        initialLocation: AdminRoutes.tasks,
      );
      expect(find.byType(AdminWorkArea), findsOneWidget);

      await adapter.controller.handleFailure(
        AppFailure.adminAdmissionUnavailable(),
      );
      await tester.pumpAndSettle();

      // 端口层先如实给出状态与说明，界面再据此呈现（不进入工作区）。
      expect(adapter.snapshot.value.status, AdminAdmissionStatus.unavailable);
      final reason = adapter.snapshot.value.message;
      expect(reason, isNotNull);
      expect(reason, isNotEmpty);
      expect(find.byType(AdminWorkArea), findsNothing);
      expect(find.byType(AdminNavRail), findsNothing);
      // 界面如实呈现端口给出的原因（登录页与工作区占位共用同一份文案）。
      expect(find.text(reason!), findsOneWidget);
    });

    testWidgets('会话恢复中：不展示工作区也不跳到登录页', (tester) async {
      final store = InMemorySessionStore();
      await store.write(
        ClientEndpoint.admin,
        sessionFor(
          endpoint: ClientEndpoint.admin,
          admission: AdminAdmission.granted,
        ),
      );
      final controller = AuthSessionController(
        endpoint: ClientEndpoint.admin,
        repository: const UnavailableAuthRepository(
          endpoint: ClientEndpoint.admin,
        ),
        store: store,
      );
      addTearDown(controller.dispose);
      // 尚未 restore：状态是 unknown / restoring。
      final adapter = AuthSessionControllerAdminPort(controller);
      addTearDown(adapter.dispose);

      await pumpAdminApp(
        tester,
        session: adapter,
        initialLocation: AdminRoutes.personnel,
      );

      expect(find.byType(AdminWorkArea), findsNothing);
      expect(find.byType(AdminLoginGate), findsNothing);
      expect(find.textContaining('正在确认管理端准入'), findsOneWidget);

      // 恢复完成后按服务端结论进入工作区。
      await controller.restore();
      await tester.pumpAndSettle();

      expect(find.byType(AdminWorkArea), findsOneWidget);
      expect(find.text('测试页面：人员'), findsOneWidget);
    });
  });
}
