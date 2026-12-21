import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/admin_app.dart';
import 'package:pandora_actions/admin/loading/admin_font_manifest_bootstrap.dart';
import 'package:pandora_actions/admin/shell/admin_nav_rail.dart';
import 'package:pandora_actions/admin/shell/admin_page_bindings.dart';

import '../shell/support/admin_shell_test_support.dart';

import 'package:pandora_actions/admin/features/personnel/personnel_models.dart';
import 'package:pandora_actions/admin/pages/admin_personnel_page.dart';
import 'package:pandora_actions/admin/shell/admin_routes.dart';

import '../personnel/support/fake_personnel_repository.dart';
import 'web_final_audit_fixtures.dart';
import 'web_ui_audit_support.dart';

void main() {
  testWidgets('准备期间不显示栏目截图', (tester) async {
    tester.view.physicalSize = const Size(1600, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(loadAuditFont);
    final preparation = FakeAdminWorkspacePreparation(ready: false);
    await tester.pumpWidget(
      RepaintBoundary(
        key: auditBoundaryKey,
        child: AdminApp(
          session: admittedSession(),
          preparation: preparation,
          fontManifestLoader: () async => primaryOnlyAdminWebFontManifest(),
          initialLocation: AdminRoutes.personnel,
          bindings: AdminPageBindings(
            personnel: (context, state) => AdminPersonnelPage(
              repository: auditPersonnelRepository(),
              viewer: auditAdminViewer,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.byType(AdminNavRail), findsNothing);
    expect(find.text('正在准备工作区'), findsOneWidget);
    final output = Directory('../.cache/ui-audit/personnel-workspace')
      ..createSync(recursive: true);
    await captureAuditPng(
      tester,
      'workspace-preparing-no-sidebar',
      directory: output,
    );
    preparation.setReady(true);
    await tester.pumpAndSettle();
    expect(find.byType(AdminNavRail), findsOneWidget);
    expect(find.byType(AdminPersonnelPage), findsOneWidget);
  });

  testWidgets('管理员空身份证编辑态真实截图', (tester) async {
    final repository = FakePersonnelRepository(
      records: <Personnel>[
        const Personnel(
          id: '28',
          username: 'admin',
          name: '管理员甲',
          idCard: '',
          email: 'admin@example.com',
          position: PositionName.admin,
          phone: '13800138000',
          mbti: MbtiType.intj,
        ),
      ],
    );
    await pumpAuditPage(
      tester,
      viewport: const Size(1366, 768),
      location: AdminRoutes.personnel,
      page: AdminPersonnelPage(
        repository: repository,
        viewer: auditAdminViewer,
      ),
    );
    await tester.tap(find.text('管理员甲 · 管理员'));
    await tester.pumpAndSettle(const Duration(milliseconds: 50));
    await tester.tap(find.text('编辑资料'));
    await tester.pumpAndSettle(const Duration(milliseconds: 50));
    expect(drainLayoutExceptions(tester), isEmpty);
    expect(find.byKey(const Key('personnel-inline-idCard')), findsOneWidget);
    expect(find.text('管理合同'), findsNothing);
    final Directory output = Directory(
      '../outputs/screenshots/admin-profile-20261221',
    )..createSync(recursive: true);
    final String path = await captureAuditPng(
      tester,
      'admin-edit-empty-idcard',
      directory: output,
    );
    auditNote('admin edit screenshot -> $path');
  });

  for (final width in [1200, 960, 800]) {
    testWidgets('人员工作区 $width 宽及两倍字级截图', (tester) async {
      final output = Directory('../.cache/ui-audit/personnel-workspace')
        ..createSync(recursive: true);
      await pumpAuditPage(
        tester,
        viewport: Size(width.toDouble(), 900),
        textScale: 2,
        location: AdminRoutes.personnel,
        page: AdminPersonnelPage(
          repository: auditPersonnelRepository(),
          viewer: auditAdminViewer,
        ),
      );
      expect(drainLayoutExceptions(tester), isEmpty);
      await captureAuditPng(
        tester,
        'personnel-$width-left-2x',
        directory: output,
      );
      await tester.drag(
        find.byKey(const Key('personnel-workspace-horizontal')),
        const Offset(-1800, 0),
      );
      await tester.pumpAndSettle();
      expect(drainLayoutExceptions(tester), isEmpty);
      await captureAuditPng(
        tester,
        'personnel-$width-right-2x',
        directory: output,
      );
    });
  }
}
