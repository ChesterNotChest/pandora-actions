import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/admin_app.dart';
import 'package:pandora_actions/admin/shell/admin_page_bindings.dart';
import 'package:pandora_actions/admin/shell/admin_routes.dart';
import 'package:pandora_actions/admin/shell/admin_session.dart';
import 'package:pandora_actions/admin/shell/admin_work_area.dart';

import 'support/admin_shell_test_support.dart';

/// 业务页面绑定边界：未交付的页面如实报告未接入，不用占位业务内容替代。
void main() {
  group('AdminPageBindings', () {
    test('unbound 覆盖全部业务路径', () {
      expect(
        AdminPageBindings.unbound.unboundPaths.toSet(),
        AdminRoutes.businessPaths.toSet(),
      );
      for (final path in AdminRoutes.businessPaths) {
        expect(AdminPageBindings.unbound.forPath(path), isNull);
      }
    });

    test('capability 与路径一一对应', () {
      expect(
        AdminRoutes.capabilities[AdminRoutes.customerImport],
        'frontend--admin-customer-import',
      );
      expect(
        AdminRoutes.capabilities[AdminRoutes.goals],
        'frontend--admin-goal',
      );
      expect(
        AdminRoutes.capabilities[AdminRoutes.goalArchive],
        'frontend--admin-goal-archive',
      );
      expect(
        AdminRoutes.capabilities[AdminRoutes.personnel],
        'frontend--admin-personnel',
      );
      expect(
        AdminRoutes.capabilities[AdminRoutes.audit],
        'frontend--admin-operation-audit',
      );
    });

    test('production 绑定覆盖全部业务路径（正式路由不指向占位页）', () {
      expect(AdminPageBindings.production.unboundPaths, isEmpty);
      for (final path in AdminRoutes.businessPaths) {
        expect(
          AdminPageBindings.production.forPath(path),
          isNotNull,
          reason: '$path 未绑定真实页面',
        );
      }
    });

    test('会话职位到页面职位事实的映射覆盖全部取值', () {
      expect(personnelPositionOf(AdminPosition.administrator), isNotNull);
      expect(personnelPositionOf(AdminPosition.founder), isNotNull);
      expect(personnelPositionOf(AdminPosition.departmentHead), isNotNull);
      expect(personnelPositionOf(AdminPosition.teamLead), isNotNull);
      expect(personnelPositionOf(AdminPosition.employee), isNotNull);
      expect(personnelPositionOf(null), isNull);
    });

    test('tasksRouteAndPageBindingsRemoved', () {
      expect(AdminRoutes.businessPaths, isNot(contains('/tasks')));
      expect(AdminPageBindings.production.forPath('/tasks'), isNull);
      expect(AdminPageBindings.unbound.forPath('/tasks'), isNull);
      expect(AdminRoutes.capabilities.containsKey('/tasks'), isFalse);
    });

    testWidgets('未绑定的业务路由显示通用不可用状态，不泄露交付细节', (tester) async {
      await pumpAdminApp(
        tester,
        session: admittedSession(),
        bindings: AdminPageBindings.unbound,
        initialLocation: AdminRoutes.personnel,
      );

      expect(find.byType(AdminWorkArea), findsOneWidget);
      expect(find.byKey(AdminUnavailablePage.viewKey), findsOneWidget);
      expect(find.text('该页面暂时不可用'), findsOneWidget);
      // 不伪造业务内容与成功状态。
      expect(find.text('测试页面：人员'), findsNothing);
      expect(find.textContaining('保存成功'), findsNothing);
      // 开发/交付细节不得进入产品视图。
      for (final leaked in <String>[
        'frontend--',
        'capability',
        'lib/admin',
        'AdminPageBindings',
        '尚未接入',
        '接入方式',
        '路由 ',
      ]) {
        expect(
          find.textContaining(leaked),
          findsNothing,
          reason: '产品视图泄露了交付细节：$leaked',
        );
      }
    });

    testWidgets('每条未绑定路由都渲染通用不可用状态', (tester) async {
      for (final path in AdminRoutes.businessPaths) {
        await pumpAdminApp(
          tester,
          session: admittedSession(),
          bindings: AdminPageBindings.unbound,
          initialLocation: path,
        );
        expect(
          find.byKey(AdminUnavailablePage.viewKey),
          findsOneWidget,
          reason: '$path 缺少通用不可用状态',
        );
      }
    });
  });

  group('AdminApp 可测试性', () {
    test('const 构造可用于测试', () {
      const app = AdminApp();
      expect(app, isA<AdminApp>());
      expect(app.bindings, same(AdminPageBindings.production));
    });

    testWidgets('未授予准入时默认不进入工作区', (tester) async {
      await tester.pumpWidget(const AdminApp());
      await tester.pumpAndSettle();

      expect(find.byType(AdminWorkArea), findsNothing);
    });
  });
}
