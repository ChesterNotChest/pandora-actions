import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/api/generated/client_index.dart';
import 'package:pandora_actions/field/api/field_api.dart';
import 'package:pandora_actions/field/api/field_data_sources.dart';
import 'package:pandora_actions/field/features/home/home_expanded_page.dart';
import 'package:pandora_actions/field/features/home/home_grid.dart';
import 'package:pandora_actions/field/features/home/home_models.dart';
import 'package:pandora_actions/field/features/home/home_repository.dart';
import 'package:pandora_actions/field/navigation/field_page_dependencies.dart';
import 'package:pandora_actions/field/navigation/field_routes.dart';
import 'package:pandora_actions/field/pages/field_home_page.dart';
import 'package:pandora_actions/field/pages/field_task_detail_page.dart';
import 'package:chopper/chopper.dart';

import '../navigation/support/field_navigation_harness.dart';
import '../task_detail/fakes.dart';
import 'home_audit_support.dart';

/// 不访问网络的 API 替身；只用于构造真实 FieldDataSources。
class _NoCallFieldApi implements FieldApi {
  @override
  String? get authorization => 'Bearer test-token';

  @override
  String? get currentUserId => '42';

  @override
  Future<dynamic> invoke(
    Future<Response<dynamic>> Function(Openapi, String?) request,
  ) => throw StateError('no network in home navigation test');
}

class _HomeRepository implements FieldHomeRepository {
  _HomeRepository(this.tasks);

  final List<HomeTaskSummary> tasks;

  @override
  Future<List<HomeGoalSummary>> loadCompanyGoals() async => const [];

  @override
  Future<List<HomeTaskSummary>> loadCompanyTopTasks() async => tasks;

  @override
  Future<List<HomeTaskSummary>> loadMyRelatedTasks() async => tasks;

  @override
  Future<List<HomeJournalSummary>> loadRecentJournals() async => const [];
}

void main() {
  for (final section in [
    HomeSectionId.companyTasks,
    HomeSectionId.myRelatedTasks,
  ]) {
    testWidgets('$section 展开列表打开任务详情时，详情是最上层路由且返回保留列表', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final tasks = [
        for (var i = 1; i <= 12; i++)
          testTask('t$i', dueAt: DateTime(2026, 10, 24)),
      ];
      final repository = _HomeRepository(tasks);
      final fakeDetail = FakeTaskDetailRepository(
        view: buildView(
          id: 't8',
          name: '真实详情 t8',
          detail: '详情正文来自注入的 FakeTaskDetailRepository。',
        ),
      );
      final baseSources = FieldDataSources.fromApi(_NoCallFieldApi());
      final sources = FieldDataSources(
        homeRepository: baseSources.homeRepository,
        taskOverviewRepository: baseSources.taskOverviewRepository,
        calendarRepository: baseSources.calendarRepository,
        journalRepository: baseSources.journalRepository,
        personalTopTasksRepository: baseSources.personalTopTasksRepository,
        taskDetailRepository: fakeDetail,
        assigneeDirectory: FakeAssigneeDirectory(),
        aiRepository: baseSources.aiRepository,
        profileRepository: baseSources.profileRepository,
        annotationRepository: baseSources.annotationRepository,
      );
      final dependencies = FieldPageDependencies(dataSources: sources);
      final harness = FieldNavigationHarness(
        pageFor: (BuildContext context, String path) {
          if (path == FieldRoutes.home) {
            return FieldPageDependenciesScope(
              dependencies: dependencies,
              child: FieldHomePage(
                repository: repository,
                clock: TestHomeClock(DateTime(2026, 10, 22)),
              ),
            );
          }
          if (path.startsWith('/task/')) {
            return FieldTaskDetailPage(taskId: path.split('/').last);
          }
          return const SizedBox.shrink();
        },
      );
      addTearDown(harness.dispose);

      await harness.pump(tester, nestedRouter: true);
      final cell = find.byKey(HomeSectionCard.keyFor(section));
      expect(cell.hitTestable(), findsOneWidget);
      await tester.tap(cell);
      await harness.settle(tester);
      expect(find.byType(HomeExpandedPage), findsOneWidget);
      expect(
        FieldPageDependencies.of(tester.element(find.byType(HomeExpandedPage)))
            .dataSources
            ?.taskDetailRepository,
        same(fakeDetail),
      );

      final list = find
          .descendant(
            of: find.byType(HomeExpandedPage),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        find.text('任务 t8'),
        100,
        scrollable: list,
      );
      await harness.settle(tester);
      final offset = tester.state<ScrollableState>(list).position.pixels;

      await tester.tap(find.text('任务 t8').last);
      await harness.settle(tester, frames: 12);

      // 真实路由树断言：详情必须是当前最上层路由；只断言回调/路由被触发会漏掉
      // “详情被不透明展开页视觉覆盖”的层级错误。
      final detail = find.byType(FieldTaskDetailPage);
      expect(
        find.byType(FieldTaskDetailPage, skipOffstage: false),
        findsOneWidget,
      );
      expect(detail, findsOneWidget);
      expect(
        ModalRoute.of(tester.element(detail))?.isCurrent,
        isTrue,
        reason: '详情必须压在展开列表之上，不能停留在展开页下面',
      );
      // 依赖必须从展开页路由重放给详情页；否则这里会走 Unavailable
      // 仓库，显示不可用页而不是注入的真实 FakeTaskDetailRepository 数据。
      expect(fakeDetail.loadCount, 1);
      expect(
        FieldPageDependencies.of(tester.element(detail))
            .dataSources
            ?.taskDetailRepository,
        same(fakeDetail),
      );
      expect(find.text('真实详情 t8'), findsOneWidget);
      expect(find.text('详情正文来自注入的 FakeTaskDetailRepository。'), findsOneWidget);

      Navigator.of(tester.element(detail)).pop();
      await harness.settle(tester);
      expect(find.byType(HomeExpandedPage).hitTestable(), findsOneWidget);
      expect(
        tester.state<ScrollableState>(list).position.pixels,
        closeTo(offset, 0.5),
      );

      Navigator.of(tester.element(find.byType(HomeExpandedPage))).pop();
      await harness.settle(tester);
      expect(find.byType(HomeExpandedPage), findsNothing);
      expect(cell.hitTestable(), findsOneWidget);
    });
  }
}
