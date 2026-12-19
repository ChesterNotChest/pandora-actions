import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/goal_archive/goal_archive_repository.dart';
import 'package:pandora_actions/admin/pages/admin_audit_page.dart';
import 'package:pandora_actions/admin/pages/admin_goal_archive_page.dart';
import 'package:pandora_actions/admin/pages/admin_goal_page.dart';
import 'package:pandora_actions/admin/features/customer_import/customer_import_page.dart';
import 'package:pandora_actions/admin/pages/admin_organization_page.dart';
import 'package:pandora_actions/admin/pages/admin_personnel_page.dart';
import 'package:pandora_actions/admin/pages/admin_task_history_page.dart';
import 'package:pandora_actions/admin/shell/admin_routes.dart';
import 'package:pandora_actions/admin/shell/admin_work_area.dart';
import 'package:pandora_actions/admin/features/organization/widgets/organization_common.dart';
import 'package:pandora_actions/core/ui/paper_button.dart';
import 'package:pandora_actions/core/ui/paper_icon_button.dart';

import '../audit/audit_test_support.dart'
    show FakeAdminAuditRepository, auditClock, auditBusinessTime;
import '../goal_archive/goal_archive_test_doubles.dart';
import '../organization/organization_test_support.dart';
import 'task_history_preview_test.dart' show PreviewHistory;
import 'web_final_audit_fixtures.dart';
import 'web_ui_audit_support.dart';

void main() {
  for (final (route, label, page) in <(String, String, Widget Function())>[
    (
      AdminRoutes.customerImport,
      '客户导入',
      () => CustomerImportPage(metrics: auditHomeRepository()),
    ),
    (
      AdminRoutes.goals,
      '目标管理',
      () => AdminGoalPage(repository: auditGoalRepository()),
    ),
  ]) {
    testWidgets('$route 深色主题标题和品牌文字可读', (tester) async {
      await pumpAuditPage(
        tester,
        viewport: const Size(1280, 800),
        brightness: Brightness.dark,
        adminDensity: true,
        location: route,
        page: page(),
      );
      final title = find.descendant(
        of: find.byType(AdminWorkArea),
        matching: find.text(label),
      );
      expect(title, findsOneWidget);
      for (final finder in [title, find.text('Pandora')]) {
        final text = tester.widget<Text>(finder);
        final color = text.style!.color!;
        final context = tester.element(finder);
        expect(color, Theme.of(context).colorScheme.onSurface);
      }
      expect(drainLayoutExceptions(tester), isEmpty);
    });
  }

  testWidgets('800×600 两倍字号组织建部门表单可校验并提交', (tester) async {
    final repository = FakeOrganizationRepository(
      overview: auditOrganizationOverview(),
    );
    await pumpAuditPage(
      tester,
      viewport: const Size(800, 600),
      textScale: 2,
      adminDensity: true,
      location: AdminRoutes.organization,
      page: AdminOrganizationPage(repository: repository),
    );
    final create = find.byKey(OrganizationKeys.createDepartment);
    await tester.ensureVisible(create);
    await tester.pumpAndSettle();
    await tester.tap(create);
    await tester.pumpAndSettle();
    final submit = find.text('创建部门');
    await tester.ensureVisible(submit);
    await tester.pumpAndSettle();
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(repository.createdDepartments, isEmpty);
    final validation = find.text('请输入部门名称');
    expect(validation, findsOneWidget);
    await tester.ensureVisible(validation);
    await tester.pumpAndSettle();
    expect(tester.getRect(validation).bottom, lessThanOrEqualTo(600));
    final field = find.byType(TextField).last;
    await tester.ensureVisible(field);
    await tester.enterText(field, '验收部门');
    await tester.ensureVisible(submit);
    await tester.pumpAndSettle();
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(repository.createdDepartments.single.name, '验收部门');
    expect(drainLayoutExceptions(tester), isEmpty);
  });

  testWidgets('800×600 两倍字号下目标选择入口可达', (tester) async {
    await pumpAuditPage(
      tester,
      viewport: const Size(800, 600),
      textScale: 2,
      adminDensity: true,
      location: AdminRoutes.goals,
      page: AdminGoalPage(repository: auditGoalRepository()),
    );
    final choose = find.text('选择目标…');
    expect(choose, findsOneWidget);
    await tester.ensureVisible(choose);
    await tester.pumpAndSettle();
    expect(tester.getRect(choose).bottom, lessThanOrEqualTo(600));
    await tester.tap(choose);
    await tester.pumpAndSettle();
    final confirm = find.text('确认选择');
    expect(confirm, findsOneWidget);
    await tester.ensureVisible(confirm);
    await tester.pumpAndSettle();
    expect(tester.getRect(confirm).bottom, lessThanOrEqualTo(600));
    expect(drainLayoutExceptions(tester), isEmpty);
  });

  testWidgets('800×600 两倍字号下客户导入与外壳保持可滚动', (tester) async {
    await pumpAuditPage(
      tester,
      viewport: const Size(800, 600),
      textScale: 2,
      adminDensity: true,
      location: AdminRoutes.customerImport,
      page: CustomerImportPage(metrics: auditHomeRepository()),
    );
    expect(find.text('客户导入'), findsWidgets);
    expect(find.byType(AdminWorkArea), findsOneWidget);
    await tester.ensureVisible(find.text('选择 Excel'));
    await tester.pumpAndSettle();
    final legend = tester.getRect(find.text('选择 Excel'));
    expect(legend.bottom, lessThanOrEqualTo(600));
    expect(legend.top, greaterThanOrEqualTo(0));
    expect(drainLayoutExceptions(tester), isEmpty);
  });

  final pages = <(String, Widget Function())>[
    (
      AdminRoutes.customerImport,
      () => CustomerImportPage(metrics: auditHomeRepository()),
    ),
    (
      AdminRoutes.personnel,
      () => AdminPersonnelPage(
        repository: auditPersonnelRepository(),
        viewer: auditAdminViewer,
      ),
    ),
    (
      AdminRoutes.organization,
      () => AdminOrganizationPage(
        repository: FakeOrganizationRepository(
          overview: auditOrganizationOverview(),
        ),
      ),
    ),
    (AdminRoutes.goals, () => AdminGoalPage(repository: auditGoalRepository())),
    (
      AdminRoutes.goalArchive,
      () => AdminGoalArchivePage(
        repository: ScriptedGoalArchiveRepository(<GoalArchiveReadResult>[
          readPage(
            auditArchivedGoals(),
            hasMore: false,
            total: auditArchivedGoals().length,
          ),
        ]),
        onBack: () {},
      ),
    ),
    (
      AdminRoutes.taskHistory,
      () => AdminTaskHistoryPage(repository: PreviewHistory()),
    ),
    (
      AdminRoutes.audit,
      () => AdminAuditPage(
        repository: FakeAdminAuditRepository(),
        clock: auditClock,
        businessTime: auditBusinessTime,
      ),
    ),
  ];

  for (final (route, buildPage) in pages) {
    testWidgets('$route 管理密度下文字按钮保留紧凑外观与点击区域', (tester) async {
      await pumpAuditPage(
        tester,
        viewport: const Size(1600, 900),
        adminDensity: true,
        location: route,
        page: buildPage(),
      );
      final buttons = find.descendant(
        of: find.byType(AdminWorkArea),
        matching: find.byType(PaperButton),
      );
      expect(buttons, findsWidgets, reason: '$route 应检查实际页面动作');
      for (final element in buttons.evaluate()) {
        final button = element.widget as PaperButton;
        final finder = find.byWidget(button);
        final surface = find.descendant(
          of: finder,
          matching: find.byType(AnimatedContainer),
        );
        expect(surface, findsOneWidget, reason: '$route: ${button.label}');
        expect(
          tester.getSize(surface).height,
          lessThanOrEqualTo(28),
          reason: '$route: ${button.label}',
        );
        expect(
          tester.getSize(finder).height,
          greaterThanOrEqualTo(44),
          reason: '$route: ${button.label}',
        );
        expect(button.cartoon, isFalse, reason: '$route: ${button.label}');
      }
      final icons = find.descendant(
        of: find.byType(AdminWorkArea),
        matching: find.byType(PaperIconButton),
      );
      for (final element in icons.evaluate()) {
        final icon = element.widget as PaperIconButton;
        final finder = find.byWidget(icon);
        expect(icon.semanticLabel, isNotEmpty, reason: route);
        expect(
          tester.getSize(finder).height,
          greaterThanOrEqualTo(44),
          reason: '$route: ${icon.semanticLabel}',
        );
        final visual = find.descendant(
          of: finder,
          matching: find.byType(Container),
        );
        expect(visual, findsWidgets, reason: '$route: ${icon.semanticLabel}');
        expect(
          tester.getSize(visual.first).height,
          lessThanOrEqualTo(28),
          reason: '$route: ${icon.semanticLabel}',
        );
      }
      expect(drainLayoutExceptions(tester), isEmpty);
    });

    testWidgets('$route 页面标题保持36且正文不超过标题', (tester) async {
      await pumpAuditPage(
        tester,
        viewport: const Size(1600, 900),
        location: route,
        page: buildPage(),
      );
      final textFinder = find.descendant(
        of: find.byType(AdminWorkArea),
        matching: find.byType(Text),
      );
      var titles = 0;
      for (final element in textFinder.evaluate()) {
        final text = element.widget as Text;
        final style = DefaultTextStyle.of(element).style.merge(text.style);
        final size = style.fontSize;
        if (size == null) continue;
        expect(size, lessThanOrEqualTo(36), reason: '$route: ${text.data}');
        if (size == 36) titles++;
      }
      expect(titles, 1, reason: '$route 应保留一个 36 号页面标题');
      expect(drainLayoutExceptions(tester), isEmpty);
    });
  }

  testWidgets('人员创建弹窗文字不超过所在页标题', (tester) async {
    await pumpAuditPage(
      tester,
      viewport: const Size(1600, 900),
      location: AdminRoutes.personnel,
      page: AdminPersonnelPage(
        repository: auditPersonnelRepository(),
        viewer: auditAdminViewer,
      ),
    );
    await tester.tap(find.byKey(const Key('personnel-create')));
    await tester.pumpAndSettle();
    final dialog = find.byType(AlertDialog);
    expect(dialog, findsOneWidget);
    for (final element
        in find
            .descendant(of: dialog, matching: find.byType(Text))
            .evaluate()) {
      final text = element.widget as Text;
      final size = DefaultTextStyle.of(element).style
          .merge(text.style)
          .fontSize;
      if (size != null) expect(size, lessThanOrEqualTo(36), reason: text.data);
    }
    expect(drainLayoutExceptions(tester), isEmpty);
  });
}
