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

    testWidgets('八条业务路由都渲染在同一个外壳里', (tester) async {
      const expected = <String, String>{
        AdminRoutes.home: '测试页面：目标',
        AdminRoutes.customerImport: '测试页面：客户导入',
        AdminRoutes.taskHistory: '测试页面：任务历史',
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
      for (final (Size size, double scale) in <(Size, double)>[
        (const Size(720, 640), 1.3),
        (const Size(800, 640), 1.6),
        (const Size(1024, 768), 1.0),
        (const Size(1440, 900), 1.0),
      ]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

        await pumpAdminApp(tester, session: admittedSession());
        final String where = '${size.width.toInt()}@$scale';
        final bool compact = size.width < 760;

        expect(
          find.byType(AdminWorkArea),
          findsOneWidget,
          reason: '$where 缺少工作区',
        );
        final Rect workBefore = rectOf(tester, find.byType(AdminWorkArea));

        if (compact) {
          // 宽度不足以同时容纳导航与内容：不常驻侧栏，改为可展开的完整导航。
          expect(
            find.byType(AdminNavRail),
            findsNothing,
            reason: '$where 不应常驻侧栏',
          );
          final Finder openNav = find.byKey(
            const ValueKey<String>('admin-open-navigation'),
          );
          expect(openNav, findsOneWidget, reason: '$where 缺少打开导航入口');
          await tester.tap(openNav);
          await tester.pumpAndSettle();
        }

        // 展开后是可读的完整导航，文字标签齐全。
        expect(
          find.byType(AdminNavRail),
          findsOneWidget,
          reason: '$where 导航不可用',
        );
        for (final item in AdminNav.items) {
          expect(
            find.descendant(
              of: find.byKey(ValueKey<String>('admin-nav-${item.id}')),
              matching: find.text(item.label),
            ),
            findsOneWidget,
            reason: '$where 导航缺少文字标签 ${item.label}',
          );
        }

        // 退出与明暗切换仍然可到达（必要时经滚动）。
        for (final Finder control in <Finder>[
          find.byKey(AdminSessionFooter.logoutButtonKey),
          find.byKey(AdminSessionFooter.brightnessButtonKey),
        ]) {
          expect(control, findsOneWidget, reason: '$where 缺少会话动作');
          await tester.ensureVisible(control);
          await tester.pumpAndSettle();
          final Rect rect = rectOf(tester, control);
          expect(rect.height, greaterThan(0), reason: '$where 会话动作不可见');
          expect(
            rect.top,
            greaterThanOrEqualTo(0),
            reason: '$where 会话动作越出视口上沿',
          );
          expect(
            rect.bottom,
            lessThanOrEqualTo(size.height + 0.1),
            reason: '$where 会话动作越出视口下沿',
          );
        }

        // 选择页面：窄窗口收起导航，工作区保持可用宽度。
        await tester.tap(
          find.byKey(ValueKey<String>('admin-nav-${AdminNav.personnel.id}')),
        );
        await tester.pumpAndSettle();
        expect(find.text('测试页面：人员'), findsOneWidget, reason: where);
        if (compact) {
          expect(
            find.byType(AdminNavRail),
            findsNothing,
            reason: '$where 选择页面后应收起导航',
          );
          final Rect workAfter = rectOf(tester, find.byType(AdminWorkArea));
          expect(
            workAfter.width,
            moreOrLessEquals(workBefore.width, epsilon: 0.1),
            reason: '$where 收起导航后工作区宽度未释放',
          );
        }
        expect(tester.takeException(), isNull, reason: where);
      }
    });

    testWidgets('文字放大后工作区仍可用且无溢出异常', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await pumpAdminApp(tester, session: admittedSession());

      expect(find.byType(AdminNavRail), findsOneWidget);
      expect(find.byType(AdminWorkArea), findsOneWidget);
      expect(find.text('测试页面：目标'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('工作区按视觉基线保留 44 横向边距并公布自身矩形', (tester) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      for (final (width, left) in [(800.0, 244.0), (1600.0, 276.0)]) {
        tester.view.physicalSize = Size(width, 900);
        await pumpAdminApp(tester, session: admittedSession());

        final work = rectOf(tester, find.byType(AdminWorkArea));
        final page = rectOf(tester, find.text('测试页面：目标'));
        expect(page.left - work.left, moreOrLessEquals(44, epsilon: 0.01));
        // 面包屑、10 像素标题间距和分隔线共同决定工作区起点。
        expect(page.top - work.top, moreOrLessEquals(108, epsilon: 0.01));
        expect(page.left, moreOrLessEquals(left, epsilon: 0.01));

        final context = tester.element(find.text('测试页面：目标'));
        final bounds = AdminWorkAreaScope.boundsOf(context);
        expect(bounds, isNotNull);
        expect(bounds!.left, moreOrLessEquals(work.left, epsilon: 0.01));
        expect(bounds.top, moreOrLessEquals(work.top, epsilon: 0.01));
      }
    });
  });
}
