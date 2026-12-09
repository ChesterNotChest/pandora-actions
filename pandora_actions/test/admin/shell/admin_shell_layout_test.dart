import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/shell/admin_login_gate.dart';
import 'package:pandora_actions/admin/shell/admin_nav.dart';
import 'package:pandora_actions/admin/shell/admin_nav_rail.dart';
import 'package:pandora_actions/admin/shell/admin_routes.dart';
import 'package:pandora_actions/admin/shell/admin_work_area.dart';

import 'support/admin_shell_test_support.dart';

/// 主规格「管理端采用左侧导航加右侧工作区」的行为验证。
void main() {
  group('管理端采用左侧导航加右侧工作区', () {
    testWidgets('进入任一页面都是左导航、右工作区', (tester) async {
      await pumpAdminApp(
        tester,
        session: admittedSession(),
        initialLocation: AdminRoutes.personnel,
      );

      expect(find.byType(AdminNavRail), findsOneWidget);
      expect(find.byType(AdminWorkArea), findsOneWidget);
      expect(find.byType(AdminLoginGate), findsNothing);

      final rail = rectOf(tester, find.byType(AdminNavRail));
      final work = rectOf(tester, find.byType(AdminWorkArea));
      // 左导航在左、工作区在右，二者不重叠且同高。
      expect(rail.left, lessThan(work.left));
      expect(rail.right, lessThanOrEqualTo(work.left + 0.01));
      expect(rail.top, moreOrLessEquals(work.top, epsilon: 0.01));
      expect(rail.bottom, moreOrLessEquals(work.bottom, epsilon: 0.01));
      // 页面渲染在工作区内部。
      expect(find.text('测试页面：人员'), findsOneWidget);
      final pageRect = rectOf(tester, find.text('测试页面：人员'));
      expect(work.contains(pageRect.topLeft), isTrue);
    });

    testWidgets('七条业务路由都渲染在同一个外壳里', (tester) async {
      const expected = <String, String>{
        AdminRoutes.home: '测试页面：首页',
        AdminRoutes.personnel: '测试页面：人员',
        AdminRoutes.organization: '测试页面：组织',
        AdminRoutes.goals: '测试页面：目标',
        AdminRoutes.goalArchive: '测试页面：归档目标',
        AdminRoutes.audit: '测试页面：系统日志',
      };

      for (final entry in expected.entries) {
        await pumpAdminApp(
          tester,
          session: admittedSession(),
          initialLocation: entry.key,
        );
        expect(find.text('Pandora'), findsOneWidget);
        expect(
          find.byType(AdminNavRail),
          findsOneWidget,
          reason: '${entry.key} 缺少左侧导航',
        );
        expect(
          find.byType(AdminWorkArea),
          findsOneWidget,
          reason: '${entry.key} 缺少右侧工作区',
        );
        expect(
          find.text(entry.value),
          findsOneWidget,
          reason: '${entry.key} 未渲染对应工作区内容',
        );
      }
    });

    testWidgets('窄窗口可展开完整文字导航并释放工作区宽度', (tester) async {
      tester.view.physicalSize = const Size(720, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await pumpAdminApp(tester, session: admittedSession());

      // 窄窗口不常驻侧栏，工作区占满可用宽度。
      expect(find.byType(AdminNavRail), findsNothing);
      expect(find.byType(AdminWorkArea), findsOneWidget);
      final Rect workBefore = rectOf(tester, find.byType(AdminWorkArea));

      final Finder openNav = find.byKey(
        const ValueKey<String>('admin-open-navigation'),
      );
      expect(openNav, findsOneWidget);
      await tester.tap(openNav);
      await tester.pumpAndSettle();

      // 打开后是可读的完整导航，文字标签齐全，退出仍可到达。
      expect(find.byType(AdminNavRail), findsOneWidget);
      for (final item in AdminNav.items) {
        expect(
          find.descendant(
            of: find.byKey(ValueKey<String>('admin-nav-${item.id}')),
            matching: find.text(item.label),
          ),
          findsOneWidget,
          reason: '窄屏导航缺少文字标签 ${item.label}',
        );
      }
      expect(
        find.byKey(AdminSessionFooter.logoutButtonKey),
        findsOneWidget,
        reason: '窄屏导航须提供退出入口',
      );

      // 选择页面后导航收起，业务工作区继续使用可用宽度。
      await tester.tap(
        find.byKey(ValueKey<String>('admin-nav-${AdminNav.personnel.id}')),
      );
      await tester.pumpAndSettle();
      expect(find.byType(AdminNavRail), findsNothing);
      expect(find.text('测试页面：人员'), findsOneWidget);
      final Rect workAfter = rectOf(tester, find.byType(AdminWorkArea));
      expect(workAfter.width, moreOrLessEquals(workBefore.width, epsilon: 0.1));
      expect(tester.takeException(), isNull);
    });

    testWidgets('文字放大后工作区仍可用且无溢出异常', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await pumpAdminApp(tester, session: admittedSession());

      expect(find.byType(AdminNavRail), findsOneWidget);
      expect(find.byType(AdminWorkArea), findsOneWidget);
      expect(find.text('测试页面：首页'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('工作区按视觉基线保留 24 边距并公布自身矩形', (tester) async {
      await pumpAdminApp(tester, session: admittedSession());

      final work = rectOf(tester, find.byType(AdminWorkArea));
      final page = rectOf(tester, find.text('测试页面：首页'));
      expect(page.left - work.left, moreOrLessEquals(48, epsilon: 0.01));
      expect(page.top - work.top, moreOrLessEquals(52, epsilon: 0.01));

      final context = tester.element(find.text('测试页面：首页'));
      final bounds = AdminWorkAreaScope.boundsOf(context);
      expect(bounds, isNotNull);
      expect(bounds!.left, moreOrLessEquals(work.left, epsilon: 0.01));
      expect(bounds.top, moreOrLessEquals(work.top, epsilon: 0.01));
    });
  });
}
