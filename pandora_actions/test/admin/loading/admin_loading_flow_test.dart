import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/admin_app.dart';
import 'package:pandora_actions/admin/loading/admin_font_manifest_bootstrap.dart';
import 'package:pandora_actions/admin/loading/admin_web_font_registry.dart';
import 'package:pandora_actions/admin/loading/admin_workspace_preparation_gate.dart';
import 'package:pandora_actions/admin/shell/admin_login_gate.dart';
import 'package:pandora_actions/admin/shell/admin_routes.dart';
import 'package:pandora_actions/admin/shell/admin_session.dart';

import '../shell/support/admin_shell_test_support.dart';

Future<void> _pump(
  WidgetTester tester, {
  required AdminSessionPort session,
  required FakeAdminWorkspacePreparation preparation,
  String initialLocation = AdminRoutes.home,
}) async {
  await tester.pumpWidget(
    AdminApp(
      key: ValueKey<String>(
        'loading-flow-${identityHashCode(session)}-$initialLocation',
      ),
      session: session,
      preparation: preparation,
      bindings: shellTestBindings(),
      initialLocation: initialLocation,
    ),
  );
  await tester.pump();
  await tester.pump();
}

void main() {
  testWidgets('loginEntryLoadsOnlyRequiredResources', (tester) async {
    final preparation = FakeAdminWorkspacePreparation();
    final session = FakeAdminSessionPort(
      initial: const AdminSessionSnapshot(
        status: AdminAdmissionStatus.unauthenticated,
      ),
    );
    await _pump(tester, session: session, preparation: preparation);
    expect(find.byType(AdminLoginGate), findsOneWidget);
    expect(find.byType(ShellTestPage), findsNothing);
    expect(preparation.ensureCalls, 1);
    expect(preparation.markRequiredCalls, 0);
  });

  testWidgets('backgroundStartsAfterLoginReadyBeforeAdmission', (tester) async {
    final manifest = Completer<AdminWebFontManifest>();
    final preparation = FakeAdminWorkspacePreparation(ready: false);
    final session = FakeAdminSessionPort(
      initial: const AdminSessionSnapshot(
        status: AdminAdmissionStatus.unauthenticated,
      ),
    );
    await tester.pumpWidget(
      AdminApp(
        session: session,
        preparation: preparation,
        bindings: shellTestBindings(),
        fontManifestLoader: () => manifest.future,
        initialLocation: AdminRoutes.home,
      ),
    );
    await tester.pump();
    expect(preparation.ensureCalls, 0);
    expect(find.byType(AdminFontManifestBootstrap), findsOneWidget);
    expect(session.snapshot.value.status, AdminAdmissionStatus.unauthenticated);

    manifest.complete(primaryOnlyAdminWebFontManifest());
    await tester.pump();
    await tester.pump();

    expect(find.byType(AdminLoginGate), findsOneWidget);
    expect(preparation.ensureCalls, 1);
    expect(preparation.markRequiredCalls, 0);
    expect(session.snapshot.value.status, AdminAdmissionStatus.unauthenticated);
  });

  testWidgets('waitsForCodeFontsAndStaticAssetsBeforeBusinessBuild', (
    tester,
  ) async {
    final preparation = FakeAdminWorkspacePreparation(ready: false);
    await _pump(
      tester,
      session: admittedSession(),
      preparation: preparation,
      initialLocation: AdminRoutes.personnel,
    );
    expect(
      find.byKey(AdminWorkspacePreparationGate.loadingKey),
      findsOneWidget,
    );
    expect(find.byType(ShellTestPage), findsNothing);

    preparation.setReady(true);
    await tester.pump();
    expect(find.byKey(AdminWorkspacePreparationGate.loadingKey), findsNothing);
    expect(find.byType(ShellTestPage), findsOneWidget);
  });

  testWidgets('readyEntersImmediatelyButDeniedOrExpiredNeverEnters', (
    tester,
  ) async {
    final admitted = FakeAdminWorkspacePreparation();
    await _pump(tester, session: admittedSession(), preparation: admitted);
    expect(find.byType(ShellTestPage), findsOneWidget);
    expect(find.byKey(AdminWorkspacePreparationGate.loadingKey), findsNothing);

    final denied = FakeAdminWorkspacePreparation();
    await _pump(
      tester,
      session: FakeAdminSessionPort(
        initial: const AdminSessionSnapshot(
          status: AdminAdmissionStatus.deniedDowngraded,
        ),
      ),
      preparation: denied,
    );
    expect(find.byType(AdminLoginGate), findsOneWidget);
    expect(find.byType(ShellTestPage), findsNothing);
    expect(denied.ensureCalls, 1);
  });

  testWidgets('authenticationRunsAlongsidePreparation', (tester) async {
    final preparation = FakeAdminWorkspacePreparation(ready: false);
    final session = FakeAdminSessionPort(
      initial: const AdminSessionSnapshot(
        status: AdminAdmissionStatus.checking,
      ),
    );
    await _pump(tester, session: session, preparation: preparation);
    expect(preparation.ensureCalls, 0);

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
    expect(preparation.ensureCalls, 1);
    expect(
      find.byKey(AdminWorkspacePreparationGate.loadingKey),
      findsOneWidget,
    );

    preparation.setReady(true);
    await tester.pump();
    expect(find.byType(ShellTestPage), findsOneWidget);
  });
}
