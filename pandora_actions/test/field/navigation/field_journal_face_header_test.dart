import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pandora_actions/field/features/personal_top_tasks/personal_top_tasks_models.dart';
import 'package:pandora_actions/field/navigation/field_routes.dart';
import 'package:pandora_actions/field/pages/field_personal_top_tasks_page.dart';

import '../personal_top_tasks/fake_personal_top_tasks_repository.dart';

/// 个人十大任务页眉返回视图动作的导航专项回归。
///
/// 生产页不再出现「切换到日志」；页眉唯一动作是「返回视图」。深链直达
/// （没有可 pop 的视图栏子路由栈）时也必须回到 `/calendar`。
void main() {
  testWidgets('页眉提供「返回视图」动作；深链直达也回到 /calendar', (tester) async {
    final FakePersonalTopTasksRepository repository =
        FakePersonalTopTasksRepository(
          saved: <PersonalTopTaskSummary>[ongoingTask('t1')],
        );
    final GoRouter router = GoRouter(
      initialLocation: FieldRoutes.calendarPersonalTopTasks,
      routes: <RouteBase>[
        GoRoute(
          path: FieldRoutes.calendar,
          builder: (BuildContext context, GoRouterState state) =>
              const Scaffold(body: Center(child: Text('日历页'))),
        ),
        GoRoute(
          path: FieldRoutes.calendarPersonalTopTasks,
          builder: (BuildContext context, GoRouterState state) =>
              FieldPersonalTopTasksPage(repository: repository),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    final Finder back = find.byTooltip('返回视图');
    expect(back, findsOneWidget);
    expect(find.byTooltip('切换到日志'), findsNothing);
    expect(
      find.descendant(of: find.byType(Scaffold), matching: back),
      findsOneWidget,
      reason: '返回动作必须落在正常页眉，而不是悬浮控件',
    );

    await tester.tap(back);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(router.state.uri.path, FieldRoutes.calendar);
    expect(find.text('日历页'), findsOneWidget);
  });
}
