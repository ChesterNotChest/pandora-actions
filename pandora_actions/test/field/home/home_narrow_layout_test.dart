import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/ui/task_status.dart';
import 'package:pandora_actions/field/features/home/home_models.dart';

import 'home_test_support.dart';

void main() {
  testWidgets('360x800 / 1.3：两区与每日事项完整呈现且无溢出', (WidgetTester tester) async {
    final TestHomeRepository repo = TestHomeRepository()
      ..goals = <HomeGoalSummary>[testGoal('g1')]
      ..companyTasks = <HomeTaskSummary>[
        testTask('t1', status: TaskStatus.ongoing, dueAt: DateTime(2030, 1, 1)),
      ];
    await pumpHome(
      tester,
      repository: repo,
      viewport: const Size(360, 800),
      textScale: 1.3,
    );

    expect(find.text('公司十大目标'), findsOneWidget);
    expect(find.text('公司十大重要事项'), findsOneWidget);
    expect(find.text('每日事项'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('360x800 / 1.3：失败说明与重试按钮完整可达', (WidgetTester tester) async {
    await pumpHome(
      tester,
      repository: failedHomeRepository(),
      viewport: const Size(360, 800),
      textScale: 1.3,
    );

    expect(find.textContaining('读取失败'), findsNWidgets(2));
    expect(find.text('重新读取'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('360x800 / 1.3：空态说明可读且没有可见重试', (WidgetTester tester) async {
    await pumpHome(
      tester,
      repository: TestHomeRepository(),
      viewport: const Size(360, 800),
      textScale: 1.3,
    );

    expect(find.textContaining('管理端还没有配置公司目标。'), findsOneWidget);
    expect(find.textContaining('今天和未来没有即将到期的任务。'), findsOneWidget);
    expect(find.text('重新读取'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
