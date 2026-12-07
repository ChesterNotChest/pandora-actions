import 'package:pandora_actions/core/ui/paper_ui.dart';

// Browser acceptance fixture only. Never imported by a production entrypoint.
import 'dart:convert';
import 'dart:js_interop';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:pandora_actions/admin/admin_app.dart';
import 'package:pandora_actions/admin/features/audit/audit_repository.dart';
import 'package:pandora_actions/admin/features/goal/goal_repository.dart';
import 'package:pandora_actions/admin/features/goal_archive/goal_archive_repository.dart';
import 'package:pandora_actions/admin/features/home/admin_home_repository.dart';
import 'package:pandora_actions/admin/features/personnel/widgets/personnel_detail_pane.dart';
import 'package:pandora_actions/admin/loading/admin_font_manifest_bootstrap.dart';
import 'package:pandora_actions/admin/pages/admin_organization_page.dart';
import 'package:pandora_actions/admin/shell/admin_page_bindings.dart';
import 'package:pandora_actions/admin/shell/admin_page_dependencies.dart';

import '../personnel/support/fake_personnel_repository.dart' hide adminViewer;
import '../shell/support/admin_shell_test_support.dart';
import 'admin_membership_router_flow_test.dart' show routerOverview;
import 'organization_test_support.dart';

@JS('window.personnelHistorySnapshot')
external set _snapshot(JSFunction value);

SemanticsHandle? _semantics;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AdminPageBindings.loadAllBusinessCode();
  _semantics = SemanticsBinding.instance.ensureSemantics();
  final personnel = FakePersonnelRepository(
    records: [
      testPersonnel(id: 'u-1', name: '张三'),
      testPersonnel(id: 'u-2', name: '李四'),
    ],
  );
  _snapshot = (() {
    String? selected;
    String? keyword;
    bool ascending = false;
    bool organization = false;
    void inspect(Element element) {
      final widget = element.widget;
      if (widget is PersonnelDetailPane &&
          (ModalRoute.of(element)?.isCurrent ?? true)) {
        selected = widget.userId;
      }
      if (widget is AdminOrganizationPage &&
          (ModalRoute.of(element)?.isCurrent ?? true)) {
        organization = true;
      }
      if (widget is PaperTextField &&
          widget.key == const Key('personnel-search')) {
        keyword = widget.controller?.text;
      }
      if (widget is Text && widget.data == '姓名 ↑') ascending = true;
      element.visitChildren(inspect);
    }

    WidgetsBinding.instance.rootElement?.visitChildren(inspect);
    return jsonEncode({
      'selected': selected,
      'keyword': keyword,
      'ascending': ascending,
      'organization': organization,
      'calls': personnel.calls,
      'semantics': _semantics != null,
    });
  }).toJS;
  runApp(
    AdminApp(
      session: admittedSession(),
      preparation: FakeAdminWorkspacePreparation(),
      fontManifestLoader: () async => primaryOnlyAdminWebFontManifest(),
      initialLocation: '/personnel?userId=u-1',
      bindings: AdminPageBindings.production,
      dependencies: AdminPageDependencies(
        home: const UnconnectedAdminHomeRepository(),
        organization: FakeOrganizationRepository(overview: routerOverview()),
        personnel: personnel,
        goals: const UnavailableAdminGoalRepository(),
        goalArchive: const UnavailableGoalArchiveRepository(),
        audit: const UnavailableAdminAuditRepository(),
      ),
    ),
  );
}
