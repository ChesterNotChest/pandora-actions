import 'dart:async';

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
import 'package:pandora_actions/admin/shell/admin_session.dart';

import '../shell/support/admin_shell_test_support.dart';

AdminPageBindings _deferredBindings({
  required Future<void> Function({Future<void> Function()? beforeBatch})
  codePreparation,
  required void Function(String path) onBuild,
}) => AdminPageBindings(
  home: (context, state) {
    onBuild('home');
    return const Text('page-home');
  },
  personnel: (context, state) {
    onBuild('personnel');
    return const Text('page-personnel');
  },
  organization: (context, state) {
    onBuild('organization');
    return const Text('page-organization');
  },
  goals: (context, state) {
    onBuild('goals');
    return const Text('page-goals');
  },
  goalArchive: (context, state) {
    onBuild('goalArchive');
    return const Text('page-goal-archive');
  },
  audit: (context, state) {
    onBuild('audit');
    return const Text('page-audit');
  },
  customerImport: (context, state) {
    onBuild('customerImport');
    return const Text('page-customer-import');
  },
  taskHistory: (context, state) {
    onBuild('taskHistory');
    return const Text('page-task-history');
  },
  codePreparation: codePreparation,
);

void main() {
  testWidgets('loginThenLoadsAllBusinessCodeWithoutCreatingPages', (
    tester,
  ) async {
    final code = Completer<void>();
    final builds = <String>[];
    final bindings = _deferredBindings(
      codePreparation: ({beforeBatch}) => code.future,
      onBuild: builds.add,
    );
    final controller = AdminWorkspacePreparationController(
      fontRegistry: AdminWebFontRegistry(
        manifest: primaryOnlyAdminWebFontManifest(),
      ),
      manifestLoader: () async => AdminRuntimeAssetManifest.fromJson({
        'schemaVersion': 1,
        'assets': <Object>[],
      }),
      codePreparation: bindings.codePreparation,
    );
    final session = FakeAdminSessionPort(
      initial: const AdminSessionSnapshot(
        status: AdminAdmissionStatus.unauthenticated,
      ),
    );
    await tester.pumpWidget(
      AdminApp(
        session: session,
        preparation: controller,
        bindings: bindings,
        initialLocation: AdminRoutes.personnel,
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(find.byType(AdminLoginGate), findsOneWidget);
    expect(builds, isEmpty);
    expect(controller.isReady, isFalse);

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
    expect(controller.isPreparing, isTrue);
    expect(
      find.byKey(AdminWorkspacePreparationGate.loadingKey),
      findsOneWidget,
    );
    expect(builds, isEmpty, reason: 'code loadLibrary is not complete');

    code.complete();
    await tester.pump();
    await tester.pump();
    expect(controller.isReady, isTrue);
    expect(builds, ['home']);
    expect(find.text('page-home'), findsOneWidget);
    expect(find.byKey(AdminWorkspacePreparationGate.loadingKey), findsNothing);
  });

  test('productionBindingsLoadAllDeferredLibraries', () async {
    expect(AdminPageBindings.production.codePreparation, isNotNull);
    await AdminPageBindings.production.codePreparation!();
  });
}
