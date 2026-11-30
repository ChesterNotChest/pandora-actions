import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/pages/admin_personnel_page.dart';
import 'package:pandora_actions/admin/shell/admin_routes.dart';

import 'web_final_audit_fixtures.dart';
import 'web_ui_audit_support.dart';

void main() {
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
