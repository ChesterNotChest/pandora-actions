import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/ui/task_status.dart';
import 'package:pandora_actions/field/features/daily_plans/daily_plans_section.dart';
import 'package:pandora_actions/field/features/home/home_expanded_page.dart';
import 'package:pandora_actions/field/features/home/home_grid.dart';
import 'package:pandora_actions/field/features/home/home_models.dart';
import 'package:pandora_actions/field/features/home/home_tiles.dart';

import 'home_test_support.dart';

void main() {
  testWidgets('顶部两区共享一个摘要条、同高且日历占其余高度', (WidgetTester tester) async {
    await pumpHome(tester, withDownloads: true);

    expect(find.byType(HomeSummaryStrip), findsOneWidget);
    final Rect goals = tester.getRect(
      find.byKey(HomeSectionCard.keyFor(HomeSectionId.companyGoals)),
    );
    final Rect tasks = tester.getRect(
      find.byKey(HomeSectionCard.keyFor(HomeSectionId.companyTasks)),
    );
    final Rect strip = tester.getRect(find.byType(HomeSummaryStrip));
    expect(goals.height, closeTo(tasks.height, 0.5));
    expect(goals.top, closeTo(tasks.top, 0.5));
    expect(goals.left, closeTo(strip.left, 0.5));
    expect(tasks.right, closeTo(strip.right, 0.5));
    expect(goals.right, closeTo(tasks.left, 0.5));
    expect(goals.width + tasks.width, closeTo(strip.width, 0.5));
    expect(goals.width, closeTo(174, 0.5));
    expect(tasks.width, closeTo(184, 0.5));
    final double calendar = tester
        .getSize(find.byType(DailyPlansSection))
        .height;
    final double top = strip.height;
    expect(calendar, greaterThan(top * 4));
    expect(calendar, lessThan(top * 6));
  });

  testWidgets('只有进行中任务进入公司重要事项，且没有可见状态标签', (WidgetTester tester) async {
    for (final TaskStatus status in TaskStatus.values) {
      final TestHomeRepository repo = TestHomeRepository()
        ..companyTasks = <HomeTaskSummary>[
          testTask('t-$status', status: status, dueAt: DateTime(2030, 1, 1)),
        ];
      await pumpHome(tester, repository: repo);
      final Finder tasks = find.byKey(
        HomeSectionCard.keyFor(HomeSectionId.companyTasks),
      );
      if (status == TaskStatus.ongoing) {
        expect(
          find.descendant(of: tasks, matching: find.text('任务 t-$status')),
          findsOneWidget,
          reason: status.name,
        );
      } else {
        expect(
          find.descendant(of: tasks, matching: find.text('任务 t-$status')),
          findsNothing,
          reason: status.name,
        );
      }
      expect(
        find.descendant(of: tasks, matching: find.text(status.label)),
        findsNothing,
        reason: status.name,
      );
      expect(tester.takeException(), isNull, reason: status.name);
    }
  });

  testWidgets('任务摘要只显示视觉状态，不显示可见状态标签', (WidgetTester tester) async {
    final TestHomeRepository repo = TestHomeRepository()
      ..companyTasks = <HomeTaskSummary>[
        testTask('t1', status: TaskStatus.ongoing),
      ];
    await pumpHome(tester, repository: repo);

    final Finder tasks = find.byKey(
      HomeSectionCard.keyFor(HomeSectionId.companyTasks),
    );
    expect(
      find.descendant(of: tasks, matching: find.text('进行中')),
      findsNothing,
    );
    expect(
      find.descendant(of: tasks, matching: find.text('任务 t1')),
      findsOneWidget,
    );
  });

  testWidgets('长目标与长任务自然换行，不破坏两区版式', (WidgetTester tester) async {
    final String longText = '公司目标与公司重要事项的完整长文本，用于检查换行、省略与可读性。' * 5;
    final TestHomeRepository repo = TestHomeRepository()
      ..goals = <HomeGoalSummary>[HomeGoalSummary(id: 'g-long', text: longText)]
      ..companyTasks = <HomeTaskSummary>[
        HomeTaskSummary(
          id: 't-long',
          title: longText,
          status: TaskStatus.ongoing,
          dueAt: DateTime(2030, 1, 1),
        ),
      ];
    await pumpHome(tester, repository: repo);

    expect(find.text('公司十大目标'), findsOneWidget);
    expect(find.text('公司十大重要事项'), findsOneWidget);
    expect(find.text(longText), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('长内容/加载/空/失败都不改变顶部摘要高度', (WidgetTester tester) async {
    Future<double> topHeight(TestHomeRepository repo) async {
      await pumpHome(
        tester,
        repository: repo,
        viewport: const Size(390, 844),
        textScale: 1.3,
      );
      await tester.pump();
      return tester.getSize(find.byType(HomeSummaryStrip)).height;
    }

    final double base = await topHeight(readyHomeRepository());
    final String longText = '公司目标与任务的长文本用于检查顶部摘要高度不变。' * 6;
    final double long = await topHeight(
      TestHomeRepository()
        ..goals = <HomeGoalSummary>[
          HomeGoalSummary(id: 'g-long', text: longText),
        ]
        ..companyTasks = <HomeTaskSummary>[
          HomeTaskSummary(
            id: 't-long',
            title: longText,
            status: TaskStatus.ongoing,
            dueAt: DateTime(2030, 1, 1),
          ),
        ],
    );
    final double empty = await topHeight(TestHomeRepository());
    final double failed = await topHeight(failedHomeRepository());

    final TestHomeRepository loading = TestHomeRepository()
      ..goalsGate = Completer<List<HomeGoalSummary>>()
      ..companyTasksGate = Completer<List<HomeTaskSummary>>();
    final double loadingHeight = await topHeight(loading);
    loading.goalsGate!.complete(const <HomeGoalSummary>[]);
    loading.companyTasksGate!.complete(const <HomeTaskSummary>[]);
    await tester.pump();

    expect(long, closeTo(base, 0.5), reason: '长目标/长任务不撑高顶部');
    expect(empty, closeTo(base, 0.5), reason: '空态不改变顶部高度');
    expect(failed, closeTo(base, 0.5), reason: '失败态不改变顶部高度');
    expect(loadingHeight, closeTo(base, 0.5), reason: '加载态不改变顶部高度');
  });

  testWidgets('长公司任务标题最多两行并明确省略', (WidgetTester tester) async {
    final String longText = '公司重要事项的长标题需要在顶部摘要中明确省略，完整内容只在展开页查看。' * 6;
    final TestHomeRepository repo = TestHomeRepository()
      ..companyTasks = <HomeTaskSummary>[
        HomeTaskSummary(
          id: 't-long',
          title: longText,
          status: TaskStatus.ongoing,
          dueAt: DateTime(2030, 1, 1),
        ),
      ];
    await pumpHome(
      tester,
      repository: repo,
      viewport: const Size(390, 844),
      textScale: 1.3,
    );

    final Finder card = find.byKey(
      HomeSectionCard.keyFor(HomeSectionId.companyTasks),
    );
    final Finder title = find.descendant(
      of: card,
      matching: find.text(longText),
    );
    expect(title, findsOneWidget);
    final Text text = tester.widget<Text>(title);
    // 顶部紧凑预览实际用 1 行；spec 的上限是“最多两行”，不能把实现上限写成必须两行。
    expect(text.maxLines, lessThanOrEqualTo(2));
    expect(text.maxLines, greaterThanOrEqualTo(1));
    expect(text.overflow, TextOverflow.ellipsis);
  });

  testWidgets('公司目标摘要显示准确+n并可进入对应展开页', (WidgetTester tester) async {
    final TestHomeRepository repo = TestHomeRepository()
      ..goals = <HomeGoalSummary>[
        for (int i = 0; i < 10; i++) HomeGoalSummary(id: 'g$i', text: '目标 $i'),
      ];
    await pumpHome(
      tester,
      repository: repo,
      viewport: const Size(390, 844),
      textScale: 1.0,
    );
    await tester.pump();

    final Finder goalTiles = find.byType(HomeGoalTile);
    final int visible = tester.widgetList<HomeGoalTile>(goalTiles).length;
    expect(visible, greaterThan(0));
    expect(visible, lessThan(10));
    final Finder label = find.byKey(const Key('home-overflow-label'));
    expect(label, findsOneWidget);
    expect(
      tester.widget<Text>(label).data,
      '+${10 - visible}',
      reason: '未展示条数必须等于总数减去实际可见目标条数',
    );

    await tester.tap(find.text('公司十大目标'));
    await tester.pump();
    await tester.pumpAndSettle();
    expect(find.byType(HomeExpandedPage), findsOneWidget);
  });

  testWidgets('深色 1.3 字号仍保留两区标题和日历', (WidgetTester tester) async {
    await pumpHome(
      tester,
      viewport: const Size(390, 844),
      textScale: 1.3,
      brightness: Brightness.dark,
    );

    expect(find.text('公司十大目标'), findsOneWidget);
    expect(find.text('公司十大重要事项'), findsOneWidget);
    expect(find.text('每日事项'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
