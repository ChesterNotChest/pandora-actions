import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/pages/admin_organization_page.dart';
import 'package:pandora_actions/admin/shell/admin_routes.dart';

import '../ui_audit/web_ui_audit_support.dart';
import 'organization_dense_fixture.dart';

void main() {
  final output = Directory(
    '${Directory.current.parent.path}/.cache/ui-audit/organization-directory-tree',
  )..createSync(recursive: true);
  testWidgets('207人员目录树和分层搜索截图', (tester) async {
    final repository = denseOrganizationRepository();
    await pumpAuditPage(
      tester,
      viewport: const Size(1600, 1600),
      location: AdminRoutes.organization,
      page: AdminOrganizationPage(repository: repository),
    );
    expect(repository.overview!.snapshot.directory, hasLength(207));
    expect(drainLayoutExceptions(tester), isEmpty);
    await captureAuditPng(tester, '01-directory-tree-207', directory: output);
    await tester.tap(find.byKey(const ValueKey('org.toggle.team.dense-d1-t1')));
    await tester.pumpAndSettle();
    tester.view.physicalSize = const Size(1600, 1000);
    await tester.pumpAndSettle();
    await captureAuditPng(tester, '02-directory-outline', directory: output);
    tester.view.physicalSize = const Size(1600, 1600);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('org.toggle.team.dense-d1-t1')));
    await tester.pumpAndSettle();
    for (final scope in ['department.dense-d1', 'team.dense-d1-t1', 'pool']) {
      final field = find.byKey(ValueKey('org.search.$scope'));
      await tester.ensureVisible(field);
      final value = switch (scope) {
        'department.dense-d1' => 'dense-d1-direct-01',
        'team.dense-d1-t1' => 'dense-d1-t1-01',
        _ => 'dense-pool-01',
      };
      await tester.enterText(field, value);
      await tester.pumpAndSettle();
    }
    expect(drainLayoutExceptions(tester), isEmpty);
    await tester.sendEventToBinding(
      PointerScrollEvent(
        position: tester.getCenter(find.byKey(const ValueKey('org.tree'))),
        scrollDelta: const Offset(0, -10000),
      ),
    );
    await tester.pumpAndSettle();
    await captureAuditPng(tester, '03-independent-searches', directory: output);
    await tester.tap(
      find.byKey(const ValueKey('org.toggle.department.dense-d1')),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('org.toggle.department.dense-d2')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('org.toggle.team.dense-d2-t1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('org.search.clear.pool')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('org.row.team.dense-d2-t1')),
      findsOneWidget,
    );
    expect(drainLayoutExceptions(tester), isEmpty);
    await captureAuditPng(tester, '04-product-directory', directory: output);
    expect(repository.moves, isEmpty);
  });

  testWidgets('207人员1280窗口截图', (tester) async {
    await pumpAuditPage(
      tester,
      viewport: const Size(1280, 900),
      location: AdminRoutes.organization,
      page: AdminOrganizationPage(repository: denseOrganizationRepository()),
    );
    expect(drainLayoutExceptions(tester), isEmpty);
    await captureAuditPng(tester, '05-window-1280', directory: output);
  });
}
