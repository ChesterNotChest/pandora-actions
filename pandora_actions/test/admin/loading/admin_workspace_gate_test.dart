import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/admin_app.dart';
import 'package:pandora_actions/admin/loading/admin_font_manifest_bootstrap.dart';
import 'package:pandora_actions/admin/loading/admin_static_resource_queue.dart';
import 'package:pandora_actions/admin/loading/admin_web_font_registry.dart';
import 'package:pandora_actions/admin/loading/admin_workspace_preparation_controller.dart';
import 'package:pandora_actions/admin/loading/admin_workspace_preparation_gate.dart';
import 'package:pandora_actions/admin/shell/admin_login_gate.dart';
import 'package:pandora_actions/admin/shell/admin_page_bindings.dart';
import 'package:pandora_actions/admin/shell/admin_routes.dart';
import 'package:pandora_actions/admin/shell/admin_nav_rail.dart';
import 'package:pandora_actions/admin/shell/admin_session.dart';

import '../shell/support/admin_shell_test_support.dart';

AdminPageBindings _bindings(void Function(String path) onBuild) =>
    AdminPageBindings(
      home: (context, state) {
        onBuild('home');
        return const Text('business-home');
      },
      personnel: (context, state) {
        onBuild('personnel');
        return const Text('business-personnel');
      },
      organization: (context, state) {
        onBuild('organization');
        return const Text('business-organization');
      },
      goals: (context, state) {
        onBuild('goals');
        return const Text('business-goals');
      },
      goalArchive: (context, state) {
        onBuild('goalArchive');
        return const Text('business-goal-archive');
      },
      audit: (context, state) {
        onBuild('audit');
        return const Text('business-audit');
      },
      taskHistory: (context, state) {
        onBuild('taskHistory');
        return const Text('business-task-history');
      },
    );

Future<void> _pumpAdminApp(
  WidgetTester tester, {
  required AdminSessionPort session,
  required FakeAdminWorkspacePreparation preparation,
  AdminPageBindings? bindings,
  String initialLocation = AdminRoutes.home,
}) async {
  await tester.pumpWidget(
    AdminApp(
      session: session,
      preparation: preparation,
      bindings: bindings ?? _bindings((_) {}),
      initialLocation: initialLocation,
    ),
  );
  await tester.pump();
  await tester.pump();
}

void main() {
  testWidgets('admissionStartsPreparationOnce', (tester) async {
    final preparation = FakeAdminWorkspacePreparation(ready: false);
    final session = FakeAdminSessionPort(
      initial: const AdminSessionSnapshot(
        status: AdminAdmissionStatus.unauthenticated,
      ),
    );
    await _pumpAdminApp(tester, session: session, preparation: preparation);
    expect(preparation.ensureCalls, 1);
    expect(preparation.markRequiredCalls, 0);

    session.emit(
      const AdminSessionSnapshot(
        status: AdminAdmissionStatus.admitted,
        principal: AdminPrincipal(
          userId: 'u-1',
          displayName: '管理员',
          position: AdminPosition.administrator,
        ),
      ),
    );
    await tester.pump();
    expect(preparation.markRequiredCalls, 1);
    expect(preparation.ensureCalls, 1);
    await tester.pump();
    expect(preparation.ensureCalls, 1);
  });

  testWidgets('businessBuilderNotCalledBeforeReady', (tester) async {
    final preparation = FakeAdminWorkspacePreparation(ready: false);
    final builds = <String>[];
    await _pumpAdminApp(
      tester,
      session: admittedSession(),
      preparation: preparation,
      bindings: _bindings(builds.add),
      initialLocation: AdminRoutes.personnel,
    );
    expect(builds, isEmpty);
    expect(
      find.byKey(AdminWorkspacePreparationGate.loadingKey),
      findsOneWidget,
    );
    expect(find.text('business-personnel'), findsNothing);
    expect(find.byType(AdminNavRail), findsNothing);
    expect(find.byKey(const Key('admin-nav-personnel')), findsNothing);

    preparation.setReady(true);
    await tester.pump();
    expect(builds, ['personnel']);
    expect(find.text('business-personnel'), findsOneWidget);
    expect(find.byType(AdminNavRail), findsOneWidget);
    expect(find.byKey(const Key('admin-nav-personnel')), findsOneWidget);
    expect(find.byKey(AdminWorkspacePreparationGate.loadingKey), findsNothing);
  });

  testWidgets('preparingShowsSpinnerAndText', (tester) async {
    final preparation = FakeAdminWorkspacePreparation(ready: false);
    await _pumpAdminApp(
      tester,
      session: admittedSession(),
      preparation: preparation,
    );
    expect(
      find.byKey(AdminWorkspacePreparationGate.loadingKey),
      findsOneWidget,
    );
    expect(find.text('正在准备工作区'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('failureShowsRetryAndResumes', (tester) async {
    final preparation = FakeAdminWorkspacePreparation(
      ready: false,
      error: StateError('static asset failed'),
    );
    final builds = <String>[];
    await _pumpAdminApp(
      tester,
      session: admittedSession(),
      preparation: preparation,
      bindings: _bindings(builds.add),
      initialLocation: AdminRoutes.home,
    );
    expect(find.byKey(AdminWorkspacePreparationGate.errorKey), findsOneWidget);
    expect(find.byKey(AdminWorkspacePreparationGate.retryKey), findsOneWidget);
    expect(find.byType(AdminNavRail), findsNothing);
    expect(builds, isEmpty);

    await tester.tap(find.byKey(AdminWorkspacePreparationGate.retryKey));
    await tester.pump();
    expect(preparation.retryCalls, 1);
    expect(find.byType(AdminNavRail), findsOneWidget);
    expect(find.text('business-home'), findsOneWidget);
    expect(builds, ['home']);
  });

  testWidgets('unknownRouteHidesNavigationUntilReady', (tester) async {
    final preparation = FakeAdminWorkspacePreparation(ready: false);
    await _pumpAdminApp(
      tester,
      session: admittedSession(),
      preparation: preparation,
      initialLocation: '/missing-workspace?context=kept',
    );
    expect(
      find.byKey(AdminWorkspacePreparationGate.loadingKey),
      findsOneWidget,
    );
    expect(find.byType(AdminNavRail), findsNothing);
    preparation.setReady(true);
    await tester.pump();
    expect(find.byType(AdminNavRail), findsOneWidget);
    expect(find.text('找不到该页面'), findsOneWidget);
    expect(
      find.textContaining('/missing-workspace?context=kept'),
      findsOneWidget,
    );
  });

  testWidgets('readyEntersWithoutFixedDelay', (tester) async {
    final preparation = FakeAdminWorkspacePreparation();
    final builds = <String>[];
    await _pumpAdminApp(
      tester,
      session: admittedSession(),
      preparation: preparation,
      bindings: _bindings(builds.add),
    );
    expect(builds, ['home']);
    expect(find.text('business-home'), findsOneWidget);
    expect(find.byKey(AdminWorkspacePreparationGate.loadingKey), findsNothing);
  });

  testWidgets('deniedOrExpiredNeverEnters', (tester) async {
    final preparation = FakeAdminWorkspacePreparation();
    final builds = <String>[];
    final session = FakeAdminSessionPort(
      initial: const AdminSessionSnapshot(
        status: AdminAdmissionStatus.unauthenticated,
      ),
    );
    await _pumpAdminApp(
      tester,
      session: session,
      preparation: preparation,
      bindings: _bindings(builds.add),
      initialLocation: AdminRoutes.personnel,
    );
    expect(find.byType(AdminLoginGate), findsOneWidget);
    expect(builds, isEmpty);
    expect(preparation.ensureCalls, 1);
    expect(preparation.markRequiredCalls, 0);

    session.emit(
      const AdminSessionSnapshot(
        status: AdminAdmissionStatus.deniedNotEligible,
      ),
    );
    await tester.pump();
    expect(find.byType(AdminLoginGate), findsOneWidget);
    expect(builds, isEmpty);
    expect(preparation.ensureCalls, 1);
    expect(preparation.markRequiredCalls, 0);

    session.emit(
      const AdminSessionSnapshot(status: AdminAdmissionStatus.unauthenticated),
    );
    await tester.pump();
    expect(find.byType(AdminLoginGate), findsOneWidget);
    expect(builds, isEmpty);
  });

  testWidgets('deepLinkKeepsTargetAfterReady', (tester) async {
    final preparation = FakeAdminWorkspacePreparation(ready: false);
    final builds = <String>[];
    await _pumpAdminApp(
      tester,
      session: admittedSession(),
      preparation: preparation,
      bindings: _bindings(builds.add),
      initialLocation: AdminRoutes.personnel,
    );
    expect(
      find.byKey(AdminWorkspacePreparationGate.loadingKey),
      findsOneWidget,
    );
    expect(builds, isEmpty);

    preparation.setReady(true);
    await tester.pump();
    expect(builds, ['personnel']);
    expect(find.text('business-personnel'), findsOneWidget);
  });

  test('preparationControllerReusesInFlight', () async {
    var codeCalls = 0;
    final controller = AdminWorkspacePreparationController(
      fontRegistry: AdminWebFontRegistry(
        manifest: primaryOnlyAdminWebFontManifest(),
      ),
      manifestLoader: () async => AdminRuntimeAssetManifest.fromJson({
        'schemaVersion': 1,
        'assets': <Object>[],
      }),
      codePreparation: ({beforeBatch}) async {
        codeCalls += 1;
      },
    );
    final first = controller.ensurePrepared();
    final second = controller.ensurePrepared();
    expect(identical(first, second), isTrue);
    await first;
    expect(controller.isReady, isTrue);
    expect(codeCalls, 1);
    await controller.ensurePrepared();
    expect(codeCalls, 1);
  });

  test('backgroundSaveDataPausesUntilRequiredThenResumes', () async {
    var codeCalls = 0;
    final controller = AdminWorkspacePreparationController(
      fontRegistry: AdminWebFontRegistry(
        manifest: primaryOnlyAdminWebFontManifest(),
      ),
      manifestLoader: () async => AdminRuntimeAssetManifest.fromJson({
        'schemaVersion': 1,
        'assets': <Object>[],
      }),
      codePreparation: ({beforeBatch}) async {
        codeCalls += 1;
      },
      isSaveData: () => true,
    );
    final preparation = controller.ensurePrepared();
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(controller.isPaused, isTrue);
    expect(controller.isReady, isFalse);
    expect(codeCalls, 0);

    controller.markRequired();
    await preparation;
    expect(controller.isPaused, isFalse);
    expect(controller.isReady, isTrue);
    expect(codeCalls, 1);
  });

  test('controllerSharesFutureAndRetriesOnlyFailedStep', () async {
    var codeCalls = 0;
    final controller = AdminWorkspacePreparationController(
      fontRegistry: AdminWebFontRegistry(
        manifest: primaryOnlyAdminWebFontManifest(),
      ),
      manifestLoader: () async => AdminRuntimeAssetManifest.fromJson({
        'schemaVersion': 1,
        'assets': <Object>[],
      }),
      codePreparation: ({beforeBatch}) async {
        codeCalls += 1;
        if (codeCalls == 1) throw StateError('code preparation failed');
      },
    );
    final first = controller.ensurePrepared();
    final second = controller.ensurePrepared();
    expect(identical(first, second), isTrue);
    await first;
    expect(controller.isReady, isFalse);
    expect(controller.error, isA<StateError>());
    await controller.retry();
    expect(controller.isReady, isTrue);
    expect(controller.error, isNull);
    expect(codeCalls, 2);
  });
}
