import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/shell/admin_nav.dart';
import 'package:pandora_actions/admin/shell/admin_nav_rail.dart';
import 'package:pandora_actions/admin/shell/admin_routes.dart';
import 'package:pandora_actions/admin/shell/admin_session.dart';

import 'support/admin_shell_test_support.dart';

/// 主规格「导航按业务闭环组织」与「管理端导航提供目标管理入口」的行为验证。
void main() {
  group('导航按业务闭环分组', () {
    test('七个条目包含客户导入与任务历史入口，顺序与路径固定', () {
      expect(AdminNav.items.map((item) => item.id).toList(), <String>[
        'home',
        'customer-import',
        'personnel',
        'organization',
        'goals',
        'audit',
        'task-history',
      ]);
      expect(AdminNav.items.map((item) => item.path).toList(), <String>[
        '/',
        '/customer-import',
        '/personnel',
        '/org',
        '/goals',
        '/audit',
        '/task-history',
      ]);
    });

    test('归档任务只读不恢复任务导航', () {
      expect(
        AdminNav.items.where(
          (item) =>
              item.id == 'tasks' ||
              item.path == '/tasks' ||
              (item.id != 'task-history' &&
                  (item.label.contains('任务') ||
                      item.description.contains('任务'))),
        ),
        isEmpty,
      );
      // 原「目标与任务」闭环收缩为「目标」，不得继续暗示 Web 仍有任务管理。
      expect(AdminNavGroup.operation.label, '目标');
      expect(
        AdminNav.groups.map((group) => group.label),
        isNot(contains('目标与任务')),
      );
      expect(
        AdminNav.groupedItems[AdminNavGroup.operation]!.map((item) => item.id),
        <String>['goals'],
      );
    });

    test('每组的展示名与条目名不重复（分组是闭环名，条目才是页面名）', () {
      for (final group in AdminNav.groups) {
        for (final item in AdminNav.groupedItems[group]!) {
          expect(
            group.label,
            isNot(item.label),
            reason: '${group.label} 与条目 ${item.label} 同名',
          );
        }
      }
    });

    test('每个分组对应一条业务闭环而不是页面类型', () {
      expect(AdminNav.groups.map((group) => group.label).toList(), <String>[
        '概览',
        '组织与人事',
        '目标',
        '系统与运行时',
      ]);
      expect(
        AdminNav.groupedItems[AdminNavGroup.overview]!.map((item) => item.id),
        <String>['home', 'customer-import'],
      );
      expect(
        AdminNav.groupedItems[AdminNavGroup.organization]!.map(
          (item) => item.id,
        ),
        <String>['personnel', 'organization'],
      );
      expect(
        AdminNav.groupedItems[AdminNavGroup.operation]!.map((item) => item.id),
        <String>['goals'],
      );
      expect(
        AdminNav.groupedItems[AdminNavGroup.system]!.map((item) => item.id),
        <String>['audit', 'task-history'],
      );

      // 分组覆盖全部条目，且没有条目落在多个分组。
      final grouped = <String>[
        for (final group in AdminNav.groups)
          for (final item in AdminNav.groupedItems[group]!) item.id,
      ];
      expect(grouped.toSet().length, grouped.length);
      expect(grouped.toSet(), AdminNav.items.map((item) => item.id).toSet());
    });

    test('导航高亮只命中当前地址', () {
      expect(AdminNav.selectedFor('/')!.id, 'home');
      expect(AdminNav.selectedFor('/personnel')!.id, 'personnel');
      expect(AdminNav.selectedFor('/goals')!.id, 'goals');
      expect(AdminNav.selectedFor(AdminRoutes.audit)!.id, 'audit');
      // 归档目标页不是导航项，高亮仍落在目标管理。
      expect(AdminNav.selectedFor(AdminRoutes.goalArchive)!.id, 'goals');
      expect(AdminNav.selectedFor('/unknown'), isNull);
      // 首页只精确匹配根路径。
      expect(AdminNav.home.matches('/personnel'), isFalse);
    });

    test('归档目标不是导航条目', () {
      expect(
        AdminNav.items.any((item) => item.path == AdminRoutes.goalArchive),
        isFalse,
      );
      expect(AdminNav.isNavPath(AdminRoutes.goalArchive), isFalse);
    });

    test('归档子路由的上下文归属目标管理', () {
      final archive = AdminNav.contextFor(AdminRoutes.goalArchive);
      expect(archive.isMatched, isTrue);
      expect(archive.navItem!.id, 'goals');
      expect(archive.subLabel, '归档目标');
      expect(archive.label, '归档目标');

      expect(AdminNav.contextFor(AdminRoutes.goals).label, '目标管理');
      expect(AdminNav.contextFor('/unknown').isMatched, isFalse);
      expect(AdminNav.contextFor('/unknown').label, isEmpty);
    });

    test('应用内路径不重复部署前缀 /admins', () {
      for (final path in <String>[
        AdminRoutes.login,
        ...AdminRoutes.businessPaths,
      ]) {
        expect(path.startsWith('/'), isTrue);
        expect(
          path.startsWith(AdminRoutes.deploymentBaseHref),
          isFalse,
          reason: '$path 不应手工包含部署前缀',
        );
        expect(path.contains('/admins'), isFalse, reason: '$path 不应包含 /admins');
      }
    });
  });

  group('管理端导航提供目标管理入口', () {
    testWidgets('导航中可进入目标管理页', (tester) async {
      await pumpAdminApp(tester, session: admittedSession());

      final goalsTile = find.byKey(const ValueKey<String>('admin-nav-goals'));
      expect(goalsTile, findsOneWidget);
      expect(tester.widget<AdminNavTile>(goalsTile).item.label, '目标管理');

      await tester.tap(goalsTile);
      await tester.pumpAndSettle();

      expect(find.text('测试页面：目标'), findsOneWidget);
      expect(tester.widget<AdminNavTile>(goalsTile).selected, isTrue);
      expect(
        tester
            .widget<AdminNavTile>(
              find.byKey(const ValueKey<String>('admin-nav-home')),
            )
            .selected,
        isFalse,
      );
    });

    testWidgets('任务管理入口与分组文案不再出现在导航中', (tester) async {
      await pumpAdminApp(tester, session: admittedSession());

      expect(
        find.byKey(const ValueKey<String>('admin-nav-tasks')),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byType(AdminNavRail),
          matching: find.text('任务管理'),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byType(AdminNavRail),
          matching: find.text('目标与任务'),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byType(AdminNavRail),
          matching: find.text('目标'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('导航不出现归档目标入口', (tester) async {
      await pumpAdminApp(
        tester,
        session: admittedSession(),
        initialLocation: AdminRoutes.goals,
      );

      expect(find.byType(AdminNavRail), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(AdminNavRail),
          matching: find.text('归档目标'),
        ),
        findsNothing,
      );
      // 归档路由仍存在于路由表，供目标页进入。
      expect(AdminRoutes.businessPaths, contains(AdminRoutes.goalArchive));
      expect(AdminRoutes.goalArchive, startsWith('${AdminRoutes.goals}/'));
    });

    testWidgets('目标管理页内的归档入口由目标页 owner 提供（外壳不代劳）', (tester) async {
      await pumpAdminApp(
        tester,
        session: admittedSession(),
        initialLocation: AdminRoutes.goals,
      );

      // 外壳自身不提供任何进入归档页的控件。
      expect(find.widgetWithText(InkWell, '归档目标'), findsNothing);
      expect(find.widgetWithText(TextButton, '归档目标'), findsNothing);
      expect(find.widgetWithText(ElevatedButton, '归档目标'), findsNothing);
    });
  });

  testWidgets('客户导入入口可进入页面', (tester) async {
    await pumpAdminApp(tester, session: admittedSession());
    final tile = find.byKey(
      const ValueKey<String>('admin-nav-customer-import'),
    );
    await tester.tap(tile);
    await tester.pumpAndSettle();
    expect(tester.widget<AdminNavTile>(tile).selected, isTrue);
    expect(find.text('测试页面：客户导入'), findsOneWidget);
  });

  group('导航与授权分离', () {
    testWidgets('systemGroupContainsOnlySystemLog', (tester) async {
      await pumpAdminApp(tester, session: admittedSession());

      expect(find.text('系统与运行时'), findsOneWidget);
      final Finder auditTile = find.byKey(
        const ValueKey<String>('admin-nav-audit'),
      );
      expect(find.text('系统信息'), findsNothing);
      expect(auditTile, findsOneWidget);
      expect(
        find.descendant(of: auditTile, matching: find.text('系统日志')),
        findsOneWidget,
      );

      await tester.ensureVisible(auditTile);
      await tester.tap(auditTile);
      await tester.pumpAndSettle();
      expect(find.text('测试页面：系统日志'), findsOneWidget);
      expect(tester.widget<AdminNavTile>(auditTile).selected, isTrue);
    });

    testWidgets('五个基础项对四类非管理员职位恰为五条，管理员另含系统日志与任务历史共七项', (tester) async {
      const positions = <AdminPosition>[
        AdminPosition.administrator,
        AdminPosition.founder,
        AdminPosition.departmentHead,
        AdminPosition.teamLead,
        AdminPosition.employee,
      ];
      for (final position in positions) {
        await pumpAdminApp(
          tester,
          session: admittedSession(position: position),
        );
        final bool isAdmin = position == AdminPosition.administrator;
        final visible = AdminNav.visibleItems(isAdministrator: isAdmin);
        expect(visible.map((item) => item.id), [
          'home',
          'customer-import',
          'personnel',
          'organization',
          'goals',
          if (isAdmin) ...['audit', 'task-history'],
        ]);
        for (final item in visible) {
          expect(
            find.descendant(
              of: find.byKey(ValueKey<String>('admin-nav-${item.id}')),
              matching: find.text(item.label),
            ),
            findsOneWidget,
            reason: '${position.label} 缺少导航项 ${item.label}',
          );
        }
        // 创始人不是管理员：入口不能按同层级或职位名自动扩权。
        expect(
          find.byKey(const ValueKey<String>('admin-nav-audit')),
          isAdmin ? findsOneWidget : findsNothing,
          reason: '${position.label} 的系统日志入口可见性不正确',
        );
        expect(
          find.byKey(const ValueKey<String>('admin-nav-task-history')),
          isAdmin ? findsOneWidget : findsNothing,
          reason: '${position.label} 的任务历史入口可见性不正确',
        );
      }
    });

    testWidgets('外壳不提供任何业务动作', (tester) async {
      await pumpAdminApp(
        tester,
        session: admittedSession(position: AdminPosition.departmentHead),
      );

      for (final action in <String>['新建', '编辑', '删除', '归档', '重置密码', '保存']) {
        expect(find.text(action), findsNothing, reason: '外壳不应出现业务动作 $action');
      }
    });

    testWidgets('会话职位作为上下文可达工作区内的页面', (tester) async {
      await pumpAdminApp(
        tester,
        session: admittedSession(
          position: AdminPosition.departmentHead,
          displayName: '老总乙',
        ),
      );

      expect(find.text('职位：部门老总'), findsOneWidget);
      // 外壳只在导航页脚展示本人上下文，不展示能力清单。
      expect(find.text('老总乙 · 部门老总'), findsOneWidget);
    });

    testWidgets('导航项有无障碍名称与说明', (tester) async {
      await pumpAdminApp(tester, session: admittedSession());

      // 条目自身声明的无障碍信息（引擎据此生成语义节点）：
      // 名称、说明、按钮与选中态、可点击动作。
      Finder tileSemantics() => find
          .descendant(
            of: find.byKey(const ValueKey<String>('admin-nav-goals')),
            matching: find.byType(Semantics),
          )
          .first;

      final semantics = tester.widget<Semantics>(tileSemantics());
      expect(semantics.properties.label, '目标管理');
      expect(semantics.properties.hint, '公司十大目标展示配置、目标池与归档目标');
      expect(semantics.properties.button, isTrue);
      expect(semantics.properties.selected, isFalse);
      expect(semantics.properties.onTap, isNotNull);

      // 选中态随地址变化，无障碍信息同步更新。
      await tester.tap(find.byKey(const ValueKey<String>('admin-nav-goals')));
      await tester.pumpAndSettle();

      final selected = tester.widget<Semantics>(tileSemantics());
      expect(selected.properties.selected, isTrue);
    });
  });
}
