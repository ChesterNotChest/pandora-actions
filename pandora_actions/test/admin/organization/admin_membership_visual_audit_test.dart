import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/personnel/personnel_models.dart';
import 'package:pandora_actions/admin/pages/admin_organization_page.dart';
import 'package:pandora_actions/admin/pages/admin_personnel_page.dart';
import 'package:pandora_actions/admin/shell/admin_routes.dart';

import '../personnel/support/fake_personnel_repository.dart'
    as personnel_support;
import '../ui_audit/web_ui_audit_support.dart';
import 'organization_test_support.dart';

import 'package:pandora_actions/admin/features/organization/organization_placement.dart';

/// 组织成员闭环的真实 Widget 渲染证据。
///
/// 这不是像素基线：用真实外壳、真实页面、完整部门成员关系，在用户要求的两个
/// 桌面尺寸与 light/dark 下渲染 PNG；断言只覆盖可证明的布局问题（异常、动作越界、
/// 详情不可用）。
void main() {
  const sizes = <Size>[Size(1493, 722), Size(1531, 730)];
  final output = _outputDirectory();

  testWidgets('组织拖拽工作区截图', (tester) async {
    await pumpAuditPage(
      tester,
      viewport: const Size(1440, 1000),
      location: AdminRoutes.organization,
      brightness: Brightness.light,
      page: AdminOrganizationPage(repository: BoardArchiveRepository()),
    );
    expect(drainLayoutExceptions(tester), isEmpty);
    expect(find.text('用户池'), findsOneWidget);
    final path = await captureAuditPng(
      tester,
      'admin-assignment-board',
      directory: output,
    );
    auditNote('assignment board screenshot=$path');
    await tester.tap(find.text('部门归档'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('旧研发部'));
    await tester.pumpAndSettle();
    await captureAuditPng(
      tester,
      'admin-department-archive',
      directory: output,
    );
    await tester.tap(find.text('历史任务'));
    await tester.pumpAndSettle();
    await captureAuditPng(tester, 'admin-archived-task', directory: output);
  });

  testWidgets('组织拖动任命过程截图', (tester) async {
    final repository = BoardArchiveRepository();
    await repository.placePerson(personDeptHead.id, const OrgPlacement.pool());
    await repository.placePerson(
      personMember2.id,
      const OrgPlacement.departmentMember('d1'),
    );
    await pumpAuditPage(
      tester,
      viewport: const Size(1600, 1300),
      location: AdminRoutes.organization,
      brightness: Brightness.light,
      page: AdminOrganizationPage(repository: repository),
    );
    expect(drainLayoutExceptions(tester), isEmpty);
    await captureAuditPng(
      tester,
      'admin-organization-vacancy',
      directory: output,
    );
    final source = find.text(personNoDepartment.name).hitTestable().first;
    final target = find.byKey(const ValueKey('org.drop.departmentLeader.d1'));
    final gesture = await tester.startGesture(tester.getCenter(source));
    await gesture.moveBy(const Offset(-20, 0));
    await gesture.moveTo(tester.getCenter(target));
    await tester.pumpAndSettle();
    await captureAuditPng(
      tester,
      'admin-organization-dragging',
      directory: output,
    );
    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(
      repository.overview!.snapshot.departmentOf('d1')!.leader!.id,
      personNoDepartment.id,
    );
    await captureAuditPng(
      tester,
      'admin-organization-appointed',
      directory: output,
    );
    expect(drainLayoutExceptions(tester), isEmpty);
  });

  testWidgets('人员角色只读截图', (tester) async {
    await pumpAuditPage(
      tester,
      viewport: const Size(1440, 1000),
      location: AdminRoutes.personnel,
      brightness: Brightness.light,
      page: AdminPersonnelPage(
        repository: personnel_support.FakePersonnelRepository(
          records: [
            personnel_support.testPersonnel(
              id: 'admin',
              name: '管理员甲',
              username: 'admin',
              position: PositionName.admin,
            ),
            personnel_support.testPersonnel(
              id: 'founder',
              name: '创始人甲',
              username: 'founder',
              position: PositionName.founder,
            ),
            personnel_support.testPersonnel(
              id: 'member',
              name: '周予安',
              username: 'zhou-yuan',
            ),
          ],
        ),
        viewer: personnel_support.adminViewer,
      ),
    );
    await captureAuditPng(
      tester,
      'admin-personnel-root-section',
      directory: output,
    );
    await tester.tap(find.text('新建人员').first);
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const Key('personnel-form-position')),
    );
    await tester.pumpAndSettle();
    expect(drainLayoutExceptions(tester), isEmpty);
    await captureAuditPng(
      tester,
      'admin-personnel-role-readonly',
      directory: output,
    );
  });

  for (final size in sizes) {
    for (final brightness in [Brightness.light, Brightness.dark]) {
      testWidgets('组织树槽栈截图 $size $brightness', (tester) async {
        await pumpAuditPage(
          tester,
          viewport: size,
          location: AdminRoutes.organization,
          brightness: brightness,
          page: AdminOrganizationPage(repository: BoardArchiveRepository()),
        );
        expect(drainLayoutExceptions(tester), isEmpty);
        expect(find.text('用户池'), findsOneWidget);
        final path = await captureAuditPng(
          tester,
          'admin-board-${viewportToken(size)}-${brightness.name}',
          directory: output,
        );
        expect(File(path).existsSync(), isTrue);
      });
    }
  }
}

Directory _outputDirectory() {
  final current = Directory.current;
  final repoRoot = current.path.endsWith('pandora_actions')
      ? current.parent
      : current;
  final output = Directory(
    <String>[
      repoRoot.path,
      '.cache',
      'ui-audit',
      'admin-membership-final',
    ].join(Platform.pathSeparator),
  );
  output.createSync(recursive: true);
  return output;
}
