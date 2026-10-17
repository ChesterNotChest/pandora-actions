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
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      // 页面自带 Scaffold（`FieldPageFrame`），这里不再套一层。
      home: FieldPersonalTopTasksPage(
        repository: repository,
        openTaskDetail: openTaskDetail,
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

/// 从「添加任务」进入任务选择列表。
Future<void> openPicker(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('personal-top-tasks-add')));
  await tester.pump();
  await tester.pump(kAsyncSettle);
}
