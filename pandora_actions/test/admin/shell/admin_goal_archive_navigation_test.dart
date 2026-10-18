import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/shell/admin_nav.dart';
import 'package:pandora_actions/admin/shell/admin_nav_rail.dart';
import 'package:pandora_actions/admin/shell/admin_page_bindings.dart';
import 'package:pandora_actions/admin/shell/admin_routes.dart';

import 'support/admin_shell_test_support.dart';

/// 目标管理页 ↔ 归档目标页的导航接线。
///
/// 覆盖两条规格要求：
/// - 归档目标页只由目标管理页进入（导航栏没有归档条目）；
/// - 返回只做导航，保留目标管理页的位置与未保存编辑（不重建目标页），
///   深链直达、没有可回退栈时才回到 `/goals`。
void main() {
  testWidgets('进入归档页不重建目标页，返回后目标页状态仍在', (tester) async {
    GoalsProbePage.reset();
    await pumpAdminApp(
      tester,
      session: admittedSession(),
      bindings: navigationProbeBindings(),
      initialLocation: AdminRoutes.goals,
    );

    expect(find.text('目标页'), findsOneWidget);
    final firstState = GoalsProbePage.lastState;
    expect(firstState, isNotNull);
    expect(GoalsProbePage.initCount, 1);

    await tester.tap(find.text('打开归档'));
    await tester.pumpAndSettle();

    // 归档页成为可见表面，导航仍高亮目标管理。
    expect(find.text('归档页'), findsOneWidget);
    final goalsTiles = tester.widgetList<AdminNavTile>(
      find.byKey(const ValueKey<String>('admin-nav-goals')),
    );
    expect(goalsTiles, isNotEmpty);
    expect(
      goalsTiles.every((tile) => tile.selected),
      isTrue,
      reason: '归档子路由应高亮目标管理',
    );
    // 目标页没有被重建：initState 只运行过一次，State 实例不变。
    expect(GoalsProbePage.initCount, 1, reason: '进入归档页不应重建目标页');
    expect(GoalsProbePage.lastState, same(firstState));

    await tester.tap(find.text('返回目标页'));
    await tester.pumpAndSettle();

    expect(find.text('目标页'), findsOneWidget);
    expect(GoalsProbePage.initCount, 1, reason: '返回只做导航，不重建目标页');
    expect(GoalsProbePage.lastState, same(firstState));
  });

  testWidgets('深链直达归档页时返回回到目标管理页', (tester) async {
    GoalsProbePage.reset();
    await pumpAdminApp(
      tester,
      session: admittedSession(),
      bindings: navigationProbeBindings(),
      initialLocation: AdminRoutes.goalArchive,
    );

    expect(find.text('归档页'), findsOneWidget);
    expect(GoalsProbePage.lastState, isNull, reason: '深链没有来源页可保留');

    await tester.tap(find.text('返回目标页'));
    await tester.pumpAndSettle();

    expect(find.text('目标页'), findsOneWidget);
    expect(GoalsProbePage.initCount, 1);
  });

  testWidgets('导航栏不提供归档入口：只能从目标页进入', (tester) async {
    await pumpAdminApp(
      tester,
      session: admittedSession(),
      initialLocation: AdminRoutes.goals,
    );

    expect(
      find.descendant(
        of: find.byType(AdminNavRail),
        matching: find.text('归档目标'),
      ),
      findsNothing,
    );
    expect(AdminNav.isNavPath(AdminRoutes.goalArchive), isFalse);
    expect(AdminNav.selectedFor(AdminRoutes.goalArchive)!.id, 'goals');
  });
}

/// 目标页探针：记录 State 实例与 initState 次数，并提供进入归档页的入口。
class GoalsProbePage extends StatefulWidget {
  const GoalsProbePage({super.key});

  static int initCount = 0;
  static Object? lastState;

  static void reset() {
    initCount = 0;
    lastState = null;
  }

  @override
  State<GoalsProbePage> createState() => _GoalsProbePageState();
}

class _GoalsProbePageState extends State<GoalsProbePage> {
  @override
  void initState() {
    super.initState();
    GoalsProbePage.initCount += 1;
    GoalsProbePage.lastState = this;
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        const Text('目标页'),
        TextButton(
          onPressed: () => openGoalArchive(context),
          child: const Text('打开归档'),
        ),
      ],
    );
  }
}

/// 归档页探针：通过外壳的返回策略回到目标管理页。
class ArchiveProbePage extends StatelessWidget {
  const ArchiveProbePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        const Text('归档页'),
        TextButton(
          onPressed: () => returnFromGoalArchive(context),
          child: const Text('返回目标页'),
        ),
      ],
    );
  }
}

/// 只绑定目标页与归档页的探针绑定；其余路径与本测试无关。
AdminPageBindings navigationProbeBindings() => AdminPageBindings(
  goals: (context, state) => const GoalsProbePage(),
  goalArchive: (context, state) => const ArchiveProbePage(),
);
