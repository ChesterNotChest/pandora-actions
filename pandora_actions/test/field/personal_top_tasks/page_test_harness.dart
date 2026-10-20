import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/field/features/personal_top_tasks/personal_top_tasks_repository.dart';
import 'package:pandora_actions/field/pages/field_personal_top_tasks_page.dart';

/// 页面测试画布：足够高，避免无关的滚动干扰；拖动与自动滚动测试会自行改小。
const Size kDefaultTestViewSize = Size(430, 900);

/// 等待一次真实异步读取完成（测试替身立即回包，两帧足够）。
const Duration kAsyncSettle = Duration(milliseconds: 30);

/// 挂载个人十大任务页。
Future<void> pumpPersonalTopTasksPage(
  WidgetTester tester, {
  required PersonalTopTasksRepository repository,
  ValueChanged<String>? openTaskDetail,
  Size size = kDefaultTestViewSize,
  double textScale = 1.0,
  bool dark = false,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MaterialApp(
      theme: dark ? AppTheme.dark() : AppTheme.light(),
      // 页面自带 Scaffold（`FieldPageFrame`），这里不再套一层。
      home: MediaQuery(
        data: MediaQueryData(
          size: size,
          devicePixelRatio: 1,
          textScaler: TextScaler.linear(textScale),
        ),
        child: FieldPersonalTopTasksPage(
          repository: repository,
          openTaskDetail: openTaskDetail,
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(kAsyncSettle);
  await tester.pump(kAsyncSettle);
}

/// 等一次拖放动画走完（框架默认 250ms）并重建到新顺序。
Future<void> settleDrop(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump();
}

/// 按屏幕上的实际纵向位置读出名单顺序：断言的是用户看到的东西，不是内部字段。
List<String> visibleOrder(WidgetTester tester, List<String> taskIds) {
  final List<String> visible = <String>[
    for (final String taskId in taskIds)
      if (find
          .byKey(Key('personal-top-tasks-item-$taskId'))
          .evaluate()
          .isNotEmpty)
        taskId,
  ];
  visible.sort((String a, String b) {
    final double topA = tester
        .getTopLeft(find.byKey(Key('personal-top-tasks-item-$a')))
        .dy;
    final double topB = tester
        .getTopLeft(find.byKey(Key('personal-top-tasks-item-$b')))
        .dy;
    return topA.compareTo(topB);
  });
  return visible;
}

/// 进入编辑模式（点「编辑名单」并等首帧布局完成）。
Future<void> enterEditMode(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('personal-top-tasks-edit')));
  await tester.pump();
  await tester.pump(kAsyncSettle);
}

/// 从已选名单末尾的「添加任务」虚线条目进入任务选择列表。
///
/// 添加入口现在位于名单同一滚动区末尾（不再固定页底），名单较长时先滚到
/// footer 再点击；这不改变业务断言，只是让测试像用户一样先到达入口。
Future<void> openPicker(WidgetTester tester) async {
  final Finder add = find.byKey(const Key('personal-top-tasks-add'));
  if (add.evaluate().isEmpty) {
    final Finder list = find.byKey(const Key('personal-top-tasks-list'));
    final ScrollController controller = tester
        .widget<ReorderableListView>(list)
        .scrollController!;
    // footer 是懒构建的：每次跳到底会撑大 maxScrollExtent，直到它进入视口。
    for (int i = 0; i < 8 && add.evaluate().isEmpty; i++) {
      controller.jumpTo(controller.position.maxScrollExtent);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
    }
  }
  expect(add, findsOneWidget, reason: '编辑名单末尾必须有「添加任务」虚线条目');
  await tester.ensureVisible(add);
  await tester.pump();
  await tester.tap(add);
  await tester.pump();
  await tester.pump(kAsyncSettle);
}
