import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pandora_actions/core/runtime/runtime_scope.dart';
import 'package:pandora_actions/field/api/field_data_sources.dart';
import 'package:pandora_actions/field/features/task_detail/task_detail_models.dart';
import 'package:pandora_actions/field/features/task_detail/task_detail_repository.dart';
import 'package:pandora_actions/field/field_app.dart';
import 'package:pandora_actions/field/navigation/field_routes.dart';
import 'package:pandora_actions/field/navigation/field_shell.dart';
import 'package:pandora_actions/field/pages/field_task_create_page.dart';

import '../calendar/calendar_test_support.dart';
import '../home/home_audit_support.dart' show readyHomeRepository;
import '../people_entry_support.dart';
import '../task_detail/fakes.dart';
import 'support/field_auth_harness.dart';

/// 新建任务入口与直接路由共用同一部门事实：
/// - 普通无部门：点击入口只提示原文，不进入 `/task/new`；
/// - 直接路由：不渲染创建表单，只显示原文；
/// - 读取中/失败：不误判为无部门；
/// - 创始人/有部门普通员工：正常进入创建页，且只读取一次上下文。
void main() {
  Future<FakeTaskDetailRepository> pumpApp(WidgetTester tester) async {
    final runtime = await FieldAuthHarness.signedInRuntime();
    addTearDown(runtime.dispose);
    final tasks = FakeTaskDetailRepository(view: buildView());
    final FieldDataSources base = FieldDataSources.fromApi(NoCallFieldApi());
    final sources = FieldDataSources(
      homeRepository: readyHomeRepository(),
      taskOverviewRepository: base.taskOverviewRepository,
      calendarRepository: FakeCalendarRepository(),
      journalRepository: base.journalRepository,
      personalTopTasksRepository: base.personalTopTasksRepository,
      taskDetailRepository: tasks,
      assigneeDirectory: FakeAssigneeDirectory(),
      aiRepository: base.aiRepository,
      profileRepository: base.profileRepository,
    );
    await tester.pumpWidget(
      RuntimeScope(
        handle: runtime,
        child: FieldApp(dataSources: sources),
      ),
    );
    await pumpFrames(tester, frames: 20);
    return tasks;
  }

  GoRouter routerOf(WidgetTester tester) =>
      GoRouter.of(tester.element(find.byType(FieldShell, skipOffstage: false)));

  Future<GoRouter> openCalendar(WidgetTester tester) async {
    final router = routerOf(tester);
    router.go(FieldRoutes.calendar);
    await pumpFrames(tester, frames: 12);
    return router;
  }

  Future<void> tapCreateEntry(WidgetTester tester) async {
    await tester.tap(find.byTooltip('新建任务').hitTestable());
    await pumpFrames(tester, frames: 8);
  }

  testWidgets('普通无部门用户点击新建任务入口提示原文且不导航', (tester) async {
    final tasks = await pumpApp(tester);
    tasks.creationContext = const TaskCreationContext(
      chooseDepartment: false,
      departments: <int, String>{},
    );
    final router = await openCalendar(tester);

    await tapCreateEntry(tester);

    expect(find.text('当前不属于任何部门'), findsOneWidget);
    expect(find.byType(FieldTaskCreatePage), findsNothing);
    expect(router.state.uri.path, FieldRoutes.calendar);
    expect(tasks.calls, isEmpty);
  });

  testWidgets('有部门普通用户点击入口进入创建页并复用部门事实', (tester) async {
    final tasks = await pumpApp(tester);
    final router = await openCalendar(tester);

    await tapCreateEntry(tester);

    expect(find.byType(FieldTaskCreatePage), findsOneWidget);
    expect(find.text('所属部门：研发部'), findsOneWidget);
    expect(router.state.uri.path, FieldRoutes.taskCreate);
    expect(tasks.creationContextLoads, 1, reason: '入口已读，页面不再重复读取');
  });

  testWidgets('创始人点击入口进入创建页并保留部门选择器', (tester) async {
    final tasks = await pumpApp(tester);
    tasks.creationContext = const TaskCreationContext(
      chooseDepartment: true,
      departments: <int, String>{10: '研发部', 20: '产品部'},
    );
    await openCalendar(tester);

    await tapCreateEntry(tester);

    expect(find.byType(FieldTaskCreatePage), findsOneWidget);
    expect(find.byKey(const Key('task-create-department')), findsOneWidget);
  });

  testWidgets('入口读取中不判定无部门且不重复导航', (tester) async {
    final tasks = await pumpApp(tester);
    final gate = Completer<void>();
    tasks.creationContextGate = gate;
    final router = await openCalendar(tester);

    await tester.tap(find.byTooltip('新建任务').hitTestable());
    await tester.pump();
    expect(find.text('当前不属于任何部门'), findsNothing);
    expect(find.byType(FieldTaskCreatePage), findsNothing);
    expect(router.state.uri.path, FieldRoutes.calendar);

    await tester.tap(find.byTooltip('新建任务').hitTestable());
    await tester.pump();
    expect(tasks.creationContextLoads, 1);

    gate.complete();
    await pumpFrames(tester, frames: 12);
    expect(find.byType(FieldTaskCreatePage), findsOneWidget);
  });

  testWidgets('入口读取失败提示失败且不进入创建页', (tester) async {
    final tasks = await pumpApp(tester);
    tasks.creationContextFailure = TaskDetailFailure.unavailable;
    final router = await openCalendar(tester);

    await tapCreateEntry(tester);

    expect(find.text('所属部门读取失败，请重试。'), findsOneWidget);
    expect(find.text('当前不属于任何部门'), findsNothing);
    expect(find.byType(FieldTaskCreatePage), findsNothing);
    expect(router.state.uri.path, FieldRoutes.calendar);
  });

  testWidgets('直接访问新建任务路由时无部门不显示表单', (tester) async {
    final tasks = await pumpApp(tester);
    tasks.creationContext = const TaskCreationContext(
      chooseDepartment: false,
      departments: <int, String>{},
    );
    final router = routerOf(tester);

    router.go(FieldRoutes.taskCreate);
    await pumpFrames(tester, frames: 12);

    expect(find.text('当前不属于任何部门'), findsOneWidget);
    expect(find.byType(FieldTaskCreatePage), findsNothing);
    expect(find.byKey(const Key('task-create-department')), findsNothing);
    expect(tasks.calls, isEmpty);
  });

  testWidgets('直接路由读取失败可重试', (tester) async {
    final tasks = await pumpApp(tester);
    tasks.creationContextFailure = TaskDetailFailure.unavailable;
    final router = routerOf(tester);

    router.go(FieldRoutes.taskCreate);
    await pumpFrames(tester, frames: 12);

    expect(find.text('所属部门读取失败，请重试。'), findsOneWidget);
    expect(find.byType(FieldTaskCreatePage), findsNothing);

    tasks.creationContextFailure = null;
    await tester.tap(find.text('重新读取所属部门'));
    await pumpFrames(tester, frames: 12);

    expect(find.byType(FieldTaskCreatePage), findsOneWidget);
    expect(find.text('所属部门：研发部'), findsOneWidget);
  });
}
