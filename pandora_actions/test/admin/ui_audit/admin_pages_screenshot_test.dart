import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/audit/audit_models.dart';
import 'package:pandora_actions/admin/pages/admin_audit_page.dart';
import 'package:pandora_actions/admin/pages/admin_goal_archive_page.dart';
import 'package:pandora_actions/admin/pages/admin_goal_page.dart';
import 'package:pandora_actions/admin/pages/admin_home_page.dart';
import 'package:pandora_actions/admin/pages/admin_organization_page.dart';
import 'package:pandora_actions/admin/pages/admin_personnel_page.dart';
import 'package:pandora_actions/admin/shell/admin_routes.dart';

import '../audit/audit_test_support.dart'
    show
        FakeAdminAuditRepository,
        auditBusinessTime,
        auditClock,
        auditPageOf,
        auditZeroStats,
        commentEntry,
        failedCreateEntry,
        membershipEntry,
        passwordResetEntry,
        tagRelationEntry,
        taskUpdateEntry;
import '../goal_archive/goal_archive_test_doubles.dart';
import '../organization/organization_test_support.dart';
import 'web_final_audit_fixtures.dart';
import 'web_ui_audit_support.dart';

/// 管理端每个页面的真实渲染截图（1366×768，浅色，内嵌中文字体）。
///
/// 输出目录：仓库根 `.cache/ui-audit/admin-pages/`。系统日志页额外展开一条
/// 记录，展示 before_json / after_json 的统一 JSON 树。
void main() {
  final Directory output = Directory(
    <String>[
      Directory.current.parent.path,
      '.cache',
      'ui-audit',
      'admin-pages',
    ].join(Platform.pathSeparator),
  )..createSync(recursive: true);

  Future<void> shot(
    WidgetTester tester,
    String name,
    Widget page,
    String location,
  ) async {
    await pumpAuditPage(
      tester,
      viewport: const Size(1600, 900),
      location: location,
      page: page,
    );
    expect(drainLayoutExceptions(tester), isEmpty, reason: '$name 不应有布局异常');
    final String path = await captureAuditPng(tester, name, directory: output);
    expect(File(path).existsSync(), isTrue);
    expect(File(path).lengthSync(), greaterThan(1000));
    auditNote('admin page screenshot $name -> $path');
  }

  testWidgets('首页截图', (WidgetTester tester) async {
    await shot(
      tester,
      'admin-home-1366x768-light',
      AdminHomePage(
        repository: auditHomeRepository(),
        clock: () => DateTime.utc(2026, 9, 1, 3),
      ),
      AdminRoutes.home,
    );
  });

  testWidgets('目标页截图', (WidgetTester tester) async {
    await shot(
      tester,
      'admin-goals-1366x768-light',
      AdminGoalPage(repository: auditGoalRepository()),
      AdminRoutes.goals,
    );
  });

  testWidgets('目标归档页截图', (WidgetTester tester) async {
    await shot(
      tester,
      'admin-goal-archive-1366x768-light',
      AdminGoalArchivePage(
        repository: ScriptedGoalArchiveRepository([
          readPage(
            auditArchivedGoals(),
            hasMore: false,
            total: auditArchivedGoals().length,
          ),
        ]),
        onBack: () {},
      ),
      AdminRoutes.goalArchive,
    );
  });

  testWidgets('组织页截图', (WidgetTester tester) async {
    await shot(
      tester,
      'admin-organization-1366x768-light',
      AdminOrganizationPage(
        repository: FakeOrganizationRepository(
          overview: auditOrganizationOverview(),
        ),
      ),
      AdminRoutes.organization,
    );
  });

  testWidgets('人员页截图', (WidgetTester tester) async {
    await shot(
      tester,
      'admin-personnel-1366x768-light',
      AdminPersonnelPage(
        repository: auditPersonnelRepository(),
        viewer: auditAdminViewer,
      ),
      AdminRoutes.personnel,
    );
    await tester.tap(find.text('编辑资料'));
    await tester.pumpAndSettle();
    expect(drainLayoutExceptions(tester), isEmpty);
    await captureAuditPng(
      tester,
      'admin-personnel-edit-1600x900-light',
      directory: output,
    );
  });

  testWidgets('深色系统日志页截图', (WidgetTester tester) async {
    final repository = FakeAdminAuditRepository(
      handler: (AuditQuery query) => Future<AuditPage>.value(
        auditPageOf(<AuditEntry>[taskUpdateEntry(), failedCreateEntry()]),
      ),
      statsHandler: () async => auditZeroStats(),
    );
    await pumpAuditPage(
      tester,
      viewport: const Size(1600, 900),
      location: AdminRoutes.audit,
      brightness: Brightness.dark,
      page: AdminAuditPage(
        repository: repository,
        clock: auditClock,
        businessTime: auditBusinessTime,
      ),
    );
    expect(drainLayoutExceptions(tester), isEmpty);
    await captureAuditPng(
      tester,
      'admin-audit-list-1600x900-dark',
      directory: output,
    );
  });

  testWidgets('系统日志页截图（展开 JSON 树）', (WidgetTester tester) async {
    final FakeAdminAuditRepository repository = FakeAdminAuditRepository(
      handler: (AuditQuery query) => Future<AuditPage>.value(
        auditPageOf(<AuditEntry>[
          taskUpdateEntry(),
          passwordResetEntry(),
          membershipEntry(),
          tagRelationEntry(),
          commentEntry(),
          failedCreateEntry(),
        ]),
      ),
      statsHandler: () async => auditZeroStats(),
    );
    await pumpAuditPage(
      tester,
      viewport: const Size(1600, 900),
      location: AdminRoutes.audit,
      page: AdminAuditPage(
        repository: repository,
        clock: auditClock,
        businessTime: auditBusinessTime,
      ),
    );
    expect(drainLayoutExceptions(tester), isEmpty, reason: '系统日志页不应有布局异常');
    await captureAuditPng(
      tester,
      'admin-audit-list-1600x900-light',
      directory: output,
    );
    await tester.tap(
      find.byKey(const ValueKey<String>('audit-detail-toggle-6')),
    );
    await tester.pumpAndSettle();
    // 滚动列表，让 before_json / after_json 的 JSON 树进入截图。
    await tester.drag(
      find.byKey(AdminAuditPage.listKey),
      const Offset(0, -180),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey<String>('audit-json-tree-before')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('audit-json-tree-after')),
      findsOneWidget,
    );
    final String path = await captureAuditPng(
      tester,
      'admin-audit-1366x768-light',
      directory: output,
    );
    expect(File(path).existsSync(), isTrue);
    auditNote('admin page screenshot audit -> $path');
  });

  testWidgets('系统日志触发式操作截图', (WidgetTester tester) async {
    final FakeAdminAuditRepository repository = FakeAdminAuditRepository(
      handler: (AuditQuery query) => Future<AuditPage>.value(
        auditPageOf(<AuditEntry>[passwordResetEntry()]),
      ),
      statsHandler: () async => auditZeroStats(),
    );
    await pumpAuditPage(
      tester,
      viewport: const Size(1600, 900),
      location: AdminRoutes.audit,
      page: AdminAuditPage(
        repository: repository,
        clock: auditClock,
        businessTime: auditBusinessTime,
      ),
    );
    await tester.tap(
      find.byKey(const ValueKey<String>('audit-detail-toggle-1')),
    );
    await tester.pumpAndSettle();
    await tester.drag(
      find.byKey(AdminAuditPage.listKey),
      const Offset(0, -180),
    );
    await tester.pumpAndSettle();
    expect(find.text('触发式操作'), findsWidgets);
    final String path = await captureAuditPng(
      tester,
      'admin-audit-trigger-1366x768-light',
      directory: output,
    );
    expect(File(path).existsSync(), isTrue);
    auditNote('admin page screenshot audit trigger -> $path');
  });
}
