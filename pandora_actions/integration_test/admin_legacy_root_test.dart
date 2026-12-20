// 旧根地址与返回栈。由 tool/admin_legacy_root.py 在隔离的本地站点运行。
import 'package:flutter/material.dart';
import 'package:pandora_actions/admin/admin_app.dart';
import 'package:pandora_actions/admin/loading/admin_font_manifest_bootstrap.dart';
import 'package:pandora_actions/admin/loading/admin_workspace_preparation_controller.dart';
import 'package:pandora_actions/admin/shell/admin_backend_dependencies.dart';
import 'package:pandora_actions/admin/shell/admin_page_bindings.dart';
import 'package:pandora_actions/core/auth/auth_session.dart';
import 'package:pandora_actions/core/runtime/runtime.dart';
import 'package:pandora_actions/main_admin.dart';

import '../test/core/auth/fakes.dart';

class _Prepared extends ChangeNotifier implements AdminWorkspacePreparation {
  @override
  bool get isReady => true;
  @override
  bool get isPreparing => false;
  @override
  Object? get error => null;
  @override
  Future<void> ensurePrepared() async {}
  @override
  Future<void> retry() async {}
  @override
  void markRequired() {}
  @override
  void setPageVisible(bool visible) {}
  @override
  void setSaveData(bool value) {}
}

Future<void> main() async {
  if (!Uri.base.isScheme('http') || Uri.base.host != '127.0.0.1') {
    throw StateError('Local test site only');
  }
  final session = fakeSession(
    endpoint: ClientEndpoint.admin,
    user: fakeUser(positionName: '管理员'),
    adminAdmission: AdminAdmission.granted,
  );
  final runtime = await startAdminRuntime(
    repositoryFactory: (_) =>
        FakeAuthRepository(endpoint: ClientEndpoint.admin, session: session),
    sessionStore: FailingSessionStore(initial: session),
    defines: {'PANDORA_API_BASE_URL': Uri.base.origin},
  );
  await AdminPageBindings.loadAllBusinessCode();
  WidgetsBinding.instance.ensureSemantics();
  runApp(
    RuntimeScope(
      handle: runtime,
      child: AdminApp(
        dependencies: AdminBackendDependencies.tryCreate(runtime),
        preparation: _Prepared(),
        fontManifestLoader: () async => primaryOnlyAdminWebFontManifest(),
      ),
    ),
  );
}
