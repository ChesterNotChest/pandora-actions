import 'dart:ui' as ui show SemanticsAction, Tristate;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pandora_actions/core/ui/task_status.dart';
import 'package:pandora_actions/field/features/task_detail/task_detail_repository.dart';
import 'package:pandora_actions/field/navigation/field_page_slots.dart';
import 'package:pandora_actions/field/navigation/field_page_dependencies.dart';
import 'package:pandora_actions/field/navigation/field_routes.dart';
import 'package:pandora_actions/field/navigation/field_shell.dart';
import 'package:pandora_actions/field/pages/field_calendar_page.dart';
import 'package:pandora_actions/field/pages/field_task_detail_page.dart';
import 'package:pandora_actions/field/features/person_calendar/field_person_calendar_page.dart';
import 'package:pandora_actions/core/people_lookup/people_lookup_page.dart';

import '../task_detail/fakes.dart';
import '../people_entry_support.dart';
import '../calendar/calendar_test_support.dart' show FakeCalendarRepository;
import 'support/field_auth_harness.dart';

void _expectPeopleBreadcrumb(WidgetTester tester) {
  // 面包屑根（people-path-0）为「人员查找」且可点；当前层（people-path-1）
  // 为「研发部」、选中且不可点。仅按稳定 key 范围断言，不依赖按钮控件类型。
  expect(
    find.descendant(
      of: find.byKey(const ValueKey('people-path-0')),
      matching: find.text('人员查找'),
    ),
    findsOneWidget,
  );
  expect(
    find.descendant(
      of: find.byKey(const ValueKey('people-path-1')),
      matching: find.text('研发部'),
    ),
    findsOneWidget,
  );
  final root = tester
      .getSemantics(find.byKey(const ValueKey('people-path-0')))
      .getSemanticsData();
  expect(root.hasAction(ui.SemanticsAction.tap), isTrue);
  final current = tester
      .getSemantics(find.byKey(const ValueKey('people-path-1')))
      .getSemanticsData();
  expect(current.flagsCollection.isSelected, ui.Tristate.isTrue);
  expect(current.hasAction(ui.SemanticsAction.tap), isFalse);
}

void main() {
  /// 直接路由本身要先过部门资格门；这里注入已读取的上下文，
  /// 只验证创建页页眉/系统返回的既有行为，不绕开生产入口判断。
  Object? createContextFor(String path) => path == FieldRoutes.taskCreate
      ? const TaskCreationContext(
          chooseDepartment: false,
          departmentId: 10,
          departments: <int, String>{10: '研发部'},
        )
      : null;

  for (final system in [false, true]) {
    testWidgets('人员详情${system ? "系统" : "页眉"}返回保留人员查找层级与搜索词', (tester) async {
      final semantics = tester.ensureSemantics();
      final fixture = await peopleEntryFixture();
      await tester.pumpWidget(
        FieldAuthHarness.app(
          fixture.runtime,
          slots: FieldPageSlots(
            calendar: (_) => FieldPageDependenciesScope(
              dependencies: fixture.dependencies,
              child: FieldCalendarPage(repository: FakeCalendarRepository()),
            ),
          ),
        ),
      );
      await pumpFrames(tester);
      await tester.tap(find.text('视图').hitTestable().first);
      await pumpFrames(tester);
      await tester.tap(find.byTooltip('人员查找'));
      await pumpFrames(tester);
      await tester.tap(find.text('研发部'));
      await pumpFrames(tester);
      await tester.enterText(
        find.byKey(const Key('people-lookup-search')),
        '张',
      );
      await tester.pump(const Duration(milliseconds: 350));
      await pumpFrames(tester);
      await tester.tap(find.text('张三'));
      await pumpFrames(tester);
      expect(find.byType(FieldPersonCalendarPage), findsOneWidget);
      if (system) {
        expect(await tester.binding.handlePopRoute(), isTrue);
      } else {
        await tester.tap(find.byTooltip('返回上一页'));
      }
      await pumpFrames(tester);
      expect(find.byType(FieldPersonCalendarPage), findsNothing);
      expect(find.byType(PeopleLookupPage), findsOneWidget);
      _expectPeopleBreadcrumb(tester);
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('people-lookup-search')))
            .controller!
            .text,
        '张',
      );
      for (var depth = 0; depth < 2; depth++) {
        if (system) {
          expect(await tester.binding.handlePopRoute(), isTrue);
        } else {
          await tester.tap(find.byTooltip('返回上一页'));
        }
        await pumpFrames(tester);
      }
      expect(find.byType(PeopleLookupPage), findsNothing);
      expect(find.byType(FieldCalendarPage).hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
      semantics.dispose();
    });
  }

  for (final (page, path, destination) in [
    ('新建任务', FieldRoutes.taskCreate, FieldRoutes.calendar),
    ('任务总表', FieldRoutes.taskOverview, FieldRoutes.calendar),
    ('任务详情', FieldRoutes.taskDetailPath('t1'), FieldRoutes.home),
    ('日志全文', FieldRoutes.journalDetailPath('j1'), FieldRoutes.journal),
    ('人员详情', FieldRoutes.personCalendarPath('p1'), FieldRoutes.calendar),
  ]) {
    for (final system in [false, true]) {
      testWidgets('$page${system ? "系统" : "页眉"}返回保留进入前的页面', (tester) async {
        final runtime = await FieldAuthHarness.signedInRuntime();
        addTearDown(runtime.dispose);
        await tester.pumpWidget(FieldAuthHarness.app(runtime));
        await pumpFrames(tester);
        final shell = tester.state(find.byType(FieldShell));
        final router = GoRouter.of(tester.element(find.byType(FieldShell)));
        router.go(destination);
        await pumpFrames(tester);
        router.push(path, extra: createContextFor(path));
        await pumpFrames(tester);
        if (system) {
          expect(await tester.binding.handlePopRoute(), isTrue);
        } else {
          await tester.tap(find.byTooltip('返回上一页'));
        }
        await pumpFrames(tester);
        expect(tester.takeException(), isNull);
        expect(router.state.uri.path, destination);
        expect(tester.state(find.byType(FieldShell)), same(shell));
      });
    }

    testWidgets('直接打开$page后系统返回到所属页面', (tester) async {
      final runtime = await FieldAuthHarness.signedInRuntime();
      addTearDown(runtime.dispose);
      await tester.pumpWidget(FieldAuthHarness.app(runtime));
      await pumpFrames(tester);
      final router = GoRouter.of(tester.element(find.byType(FieldShell)));
      router.go(path, extra: createContextFor(path));
      await pumpFrames(tester);
      expect(router.canPop(), isFalse);
      expect(await tester.binding.handlePopRoute(), isTrue);
      await pumpFrames(tester);
      expect(tester.takeException(), isNull);
      expect(router.state.uri.path, destination);
    });

    testWidgets('直接打开$page后页眉返回到所属页面', (tester) async {
      final runtime = await FieldAuthHarness.signedInRuntime();
      addTearDown(runtime.dispose);
      await tester.pumpWidget(FieldAuthHarness.app(runtime));
      await pumpFrames(tester);
      final router = GoRouter.of(tester.element(find.byType(FieldShell)));
      router.go(path, extra: createContextFor(path));
      await pumpFrames(tester);
      expect(router.state.uri.path, path);
      await tester.tap(find.byTooltip('返回上一页'));
      await pumpFrames(tester);
      expect(tester.takeException(), isNull);
      expect(router.state.uri.path, destination);
    });
  }

  for (final system in [false, true]) {
    testWidgets('任务详情有未提交修改时${system ? "系统" : "页眉"}返回先确认再回首页', (tester) async {
      tester.view.physicalSize = const Size(1000, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final runtime = await FieldAuthHarness.signedInRuntime();
      addTearDown(runtime.dispose);
      final repository = FakeTaskDetailRepository(
        view: buildView(status: TaskStatus.rejected),
      );
      await tester.pumpWidget(
        FieldAuthHarness.app(
          runtime,
          slots: FieldPageSlots(
            taskDetail: (_, id) =>
                FieldTaskDetailPage(taskId: id, repository: repository),
          ),
        ),
      );
      await pumpFrames(tester);
      final router = GoRouter.of(tester.element(find.byType(FieldShell)));
      router.push(FieldRoutes.taskDetailPath('t1'));
      await pumpFrames(tester);
      await tester.tap(find.text('修改并重新提交'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.ancestor(
          of: find.text('任务名称'),
          matching: find.byType(TextFormField),
        ),
        '未提交草稿',
      );
      await tester.pump();
      if (system) {
        await tester.binding.handlePopRoute();
      } else {
        await tester.tap(find.byTooltip('返回上一页'));
      }
      await tester.pumpAndSettle();
      expect(find.text('放弃未提交的修改？'), findsOneWidget);
      await tester.tap(find.text('继续编辑'));
      await tester.pumpAndSettle();
      expect(find.text('未提交草稿'), findsOneWidget);
      if (system) {
        await tester.binding.handlePopRoute();
      } else {
        await tester.tap(find.byTooltip('返回上一页'));
      }
      await tester.pumpAndSettle();
      await tester.tap(find.text('放弃并返回'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(FieldTaskDetailPage), findsNothing);
      expect(router.state.uri.path, FieldRoutes.home);
    });
  }
}
