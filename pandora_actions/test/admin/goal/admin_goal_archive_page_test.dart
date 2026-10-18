import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/pages/admin_goal_archive_page.dart'
    show AdminGoalArchivePage;
import 'package:pandora_actions/admin/pages/admin_goal_page.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';

import 'fake_goal_repository.dart';

/// 归档目标页**本体**由 `frontend--admin-goal-archive` owner 交付，
/// 其行为覆盖记录见该 owner 的 `test/admin/goal_archive/**` 与
/// `coverage/frontend--admin-goal-archive.md`。
///
/// 本文件只覆盖 `frontend--admin-goal` 一侧的接线契约：
/// 目标管理页提供进入**独立归档目标页**的入口，且入口真的导航到该页面，
/// 不新增导航项、不在本页内联归档列表。
void main() {
  group('目标管理页 → 独立归档目标页', () {
    test('归档路径与外壳路由一致（不新增导航项）', () {
      expect(AdminGoalRoutes.goals, '/goals');
      expect(AdminGoalRoutes.archive, '/goals/archive');
      expect(AdminGoalRoutes.archive, startsWith('${AdminGoalRoutes.goals}/'));
    });

    testWidgets('外壳未注入回调时，入口仍真实导航到归档目标页', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1360, 860);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final FakeAdminGoalRepository repository = FakeAdminGoalRepository(
        ongoing: <AdminGoal>[],
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: AdminGoalPage(repository: repository),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('查看归档目标'));
      await tester.pumpAndSettle();

      // 独立归档目标页被真实推入（页面本体与只读行为由归档能力 owner 覆盖）。
      expect(find.byType(AdminGoalArchivePage), findsOneWidget);
    });
  });
}
