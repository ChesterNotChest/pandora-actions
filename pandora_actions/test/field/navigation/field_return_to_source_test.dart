import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pandora_actions/field/api/field_data_sources.dart';
import 'package:pandora_actions/field/features/home/home_expanded_page.dart';
import 'package:pandora_actions/field/features/home/home_grid.dart';
import 'package:pandora_actions/field/features/home/home_models.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_read_page.dart';
import 'package:pandora_actions/core/ui/task_status.dart';
import 'package:pandora_actions/field/navigation/field_page_slots.dart';
import 'package:pandora_actions/field/navigation/field_page_dependencies.dart';
import 'package:pandora_actions/field/navigation/field_routes.dart';
import 'package:pandora_actions/field/navigation/field_shell.dart';
import 'package:pandora_actions/field/pages/field_home_page.dart';
import 'package:pandora_actions/field/pages/field_calendar_page.dart';
import 'package:pandora_actions/field/pages/field_task_detail_page.dart';
import 'package:pandora_actions/field/features/person_calendar/field_person_calendar_page.dart';
import 'package:pandora_actions/shared/people_lookup/people_lookup_page.dart';

import '../home/home_audit_support.dart';
import '../task_detail/fakes.dart';
import '../people_entry_support.dart';
import '../calendar/calendar_test_support.dart' show FakeCalendarRepository;
import '../journal/support/journal_test_support.dart'
    show FakeJournalRepository, sampleEntry;
import 'support/field_auth_harness.dart';

void main() {
  for (final system in [false, true]) {
    testWidgets('人员详情${system ? "系统" : "页眉"}返回保留人员查找层级与搜索词', (tester) async {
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
      expect(find.text('人员查找 / 研发部'), findsOneWidget);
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
        router.push(path);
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
      router.go(path);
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
      router.go(path);
      await pumpFrames(tester);
      expect(router.state.uri.path, path);
      await tester.tap(find.byTooltip('返回上一页'));
      await pumpFrames(tester);
      expect(tester.takeException(), isNull);
      expect(router.state.uri.path, destination);
    });
  }

  for (final system in [false, true]) {
    testWidgets('首页日志全文${system ? "系统" : "页眉"}返回后仍显示首页', (tester) async {
      final runtime = await FieldAuthHarness.signedInRuntime();
      addTearDown(runtime.dispose);
      final home = readyHomeRepository()..journals = [];
      final journal = FakeJournalRepository(
        entries: [
          sampleEntry(
            id: 'j1',
            businessDate: DateTime(2026, 9, 20),
            body: '今天的日志全文',
          ),
        ],
      );
      final base = FieldDataSources.fromApi(NoCallFieldApi());
      final sources = FieldDataSources(
        homeRepository: home,
        taskOverviewRepository: base.taskOverviewRepository,
        calendarRepository: base.calendarRepository,
        journalRepository: journal,
        personalTopTasksRepository: base.personalTopTasksRepository,
        taskDetailRepository: base.taskDetailRepository,
        assigneeDirectory: base.assigneeDirectory,
        aiRepository: base.aiRepository,
        profileRepository: base.profileRepository,
        annotationRepository: base.annotationRepository,
      );
      await tester.pumpWidget(
        FieldAuthHarness.app(
          runtime,
          slots: FieldPageSlots(
            home: (_) => FieldPageDependenciesScope(
              dependencies: FieldPageDependencies(
                sessionController: runtime.session,
                dataSources: sources,
              ),
              child: FieldHomePage(
                repository: home,
                clock: TestHomeClock(DateTime(2026, 9, 20)),
              ),
            ),
          ),
        ),
      );
      await pumpFrames(tester);
      // 首屏尚无日志，展开时重新读取已经新增的今天日志。
      home.journals = [testJournal('j1', DateTime(2026, 9, 20))];
      await tester.tap(
        find.byKey(HomeSectionCard.keyFor(HomeSectionId.recentJournals)),
      );
      await pumpFrames(tester);
      expect(find.byType(HomeExpandedPage), findsOneWidget);
      expect(find.byType(JournalReadPage), findsOneWidget);
      expect(find.text('今天的日志全文'), findsOneWidget);
      if (system) {
        expect(await tester.binding.handlePopRoute(), isTrue);
      } else {
        await tester.tap(find.byTooltip('返回上一页'));
      }
      await pumpFrames(tester);
      expect(tester.takeException(), isNull);
      expect(find.byType(HomeExpandedPage), findsNothing);
      expect(find.byType(FieldHomePage).hitTestable(), findsOneWidget);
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
