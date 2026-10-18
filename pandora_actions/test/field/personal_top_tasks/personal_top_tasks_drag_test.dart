import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart' show DragHandleClaim;
import 'package:pandora_actions/field/features/personal_top_tasks/personal_top_tasks_models.dart';

import 'fake_personal_top_tasks_repository.dart';
import 'page_test_harness.dart';

/// 比 `kLongPressTimeout`（500ms）更长：触摸长按到拖动真正开始。
const Duration kLongPressDragDelay = Duration(milliseconds: 700);

Finder itemOf(String taskId) =>
    find.byKey(Key('personal-top-tasks-item-$taskId'));

Finder handleOf(String taskId) =>
    find.byKey(Key('personal-top-tasks-handle-$taskId'));

Finder titleOf(String taskId) =>
    find.byKey(Key('personal-top-tasks-title-$taskId'));

ScrollController listScrollController(WidgetTester tester) {
  return tester
      .widget<ReorderableListView>(
        find.byKey(const Key('personal-top-tasks-list')),
      )
      .scrollController!;
}

void main() {
  // 公共把手用应用级标记声明「本次手势由排序把手独占」；用例之间复位，
  // 避免某个用例中途结束让后续用例的下拉刷新被误挡。
  setUp(DragHandleClaim.instance.resetForTesting);
  tearDown(DragHandleClaim.instance.resetForTesting);

  group('把手拖动重排', () {
    testWidgets('长按把手拖到别的落点后松手：本地顺序更新，保存才持久化', (WidgetTester tester) async {
      final FakePersonalTopTasksRepository repository =
          FakePersonalTopTasksRepository(
            saved: <PersonalTopTaskSummary>[
              ongoingTask('t1'),
              ongoingTask('t2'),
              ongoingTask('t3'),
            ],
          );
      await pumpPersonalTopTasksPage(tester, repository: repository);
      await enterEditMode(tester);
      final List<String> ids = <String>['t1', 't2', 't3'];
      expect(visibleOrder(tester, ids), <String>['t1', 't2', 't3']);

      final TestGesture gesture = await tester.startGesture(
        tester.getCenter(handleOf('t1')),
      );
      await tester.pump(kLongPressDragDelay);
      // 拖到第三行下沿之外的 40 像素：落点明确在末尾（不以行高假设断言下标）。
      final Offset belowT3 =
          tester.getBottomLeft(itemOf('t3')) + const Offset(0, 40);
      await gesture.moveTo(belowT3);
      await tester.pump();
      await gesture.up();
      await settleDrop(tester);

      expect(visibleOrder(tester, ids), <String>['t2', 't3', 't1']);
      // 拖动只改本地草稿：没有写入请求。
      expect(repository.saveCalls, isEmpty);
      expect(
        find.byKey(const Key('personal-top-tasks-unsaved-hint')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('personal-top-tasks-save')));
      await tester.pump();
      await tester.pump(kAsyncSettle);

      expect(repository.saveCalls, <List<String>>[
        <String>['t2', 't3', 't1'],
      ]);
    });

    testWidgets('长按把末项向上拖到首位：顺序上移，保存持久化该顺序', (WidgetTester tester) async {
      final FakePersonalTopTasksRepository repository =
          FakePersonalTopTasksRepository(
            saved: <PersonalTopTaskSummary>[
              ongoingTask('t1'),
              ongoingTask('t2'),
              ongoingTask('t3'),
            ],
          );
      await pumpPersonalTopTasksPage(tester, repository: repository);
      await enterEditMode(tester);
      final List<String> ids = <String>['t1', 't2', 't3'];
      expect(visibleOrder(tester, ids), <String>['t1', 't2', 't3']);

      // 真实向上拖动（与向下用例同一时序，方向相反）：
      // 按下**可见把手** → 长按起拖 → 分步上移 → 越过首项上沿 40 像素的明确落点 → 松手。
      // 40 像素余量的来源：浮层顶边 = 指针 - 把手抓取偏移，落点必须让浮层**整体**
      // 越过首项起点，拖动落点才会被判为「首项之前」；只看指针刚好贴住首项顶边不够。
      final Rect firstRow = tester.getRect(itemOf('t1'));
      final TestGesture gesture = await tester.startGesture(
        tester.getCenter(handleOf('t3')),
      );
      await tester.pump(kLongPressDragDelay);
      await gesture.moveBy(const Offset(0, -12));
      await tester.pump();
      await gesture.moveBy(const Offset(0, -40));
      await tester.pump();
      await gesture.moveTo(Offset(firstRow.center.dx, firstRow.top - 120));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));

      await gesture.up();
      await settleDrop(tester);

      expect(visibleOrder(tester, ids), <String>['t3', 't1', 't2']);
      // 拖动只改本地草稿：还没有写入请求。
      expect(repository.saveCalls, isEmpty);
      expect(
        find.byKey(const Key('personal-top-tasks-unsaved-hint')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('personal-top-tasks-save')));
      await tester.pump();
      await tester.pump(kAsyncSettle);

      // 保存提交的正是向上重排后的顺序，且服务端已持久化同一顺序。
      expect(repository.saveCalls, <List<String>>[
        <String>['t3', 't1', 't2'],
      ]);
      expect(idsOf(repository.saved), <String>['t3', 't1', 't2']);
      expect(
        find.byKey(const Key('personal-top-tasks-unsaved-hint')),
        findsNothing,
      );
    });

    testWidgets('拖动取消恢复拖动前顺序，不触发详情与保存', (WidgetTester tester) async {
      final FakePersonalTopTasksRepository repository =
          FakePersonalTopTasksRepository(
            saved: <PersonalTopTaskSummary>[
              ongoingTask('t1'),
              ongoingTask('t2'),
              ongoingTask('t3'),
            ],
          );
      final List<String> opened = <String>[];
      await pumpPersonalTopTasksPage(
        tester,
        repository: repository,
        openTaskDetail: opened.add,
      );
      await enterEditMode(tester);
      final List<String> ids = <String>['t1', 't2', 't3'];

      final TestGesture gesture = await tester.startGesture(
        tester.getCenter(handleOf('t1')),
      );
      await tester.pump(kLongPressDragDelay);
      final Offset belowT3 =
          tester.getBottomLeft(itemOf('t3')) + const Offset(0, 40);
      await gesture.moveTo(belowT3);
      await tester.pump();
      await gesture.cancel();
      await settleDrop(tester);

      expect(visibleOrder(tester, ids), <String>['t1', 't2', 't3']);
      expect(repository.saveCalls, isEmpty);
      expect(opened, isEmpty);
      expect(
        find.byKey(const Key('personal-top-tasks-unsaved-hint')),
        findsNothing,
      );
    });

    testWidgets('从行内容发起的拖动只滚动，不重排也不进入详情', (WidgetTester tester) async {
      final FakePersonalTopTasksRepository repository =
          FakePersonalTopTasksRepository(saved: manyTasks(12));
      final List<String> opened = <String>[];
      await pumpPersonalTopTasksPage(
        tester,
        repository: repository,
        openTaskDetail: opened.add,
        size: const Size(430, 620),
      );
      await enterEditMode(tester);
      final List<String> ids = <String>[for (int i = 1; i <= 12; i++) 't$i'];
      final ScrollController controller = listScrollController(tester);
      expect(controller.offset, 0);

      // 起点直接取行内**单行标题文本**：纵向占优的拖动应交给父级列表滚动
      // （`OverflowText` 的纵向手势已由 design-language owner 修好；
      // 这里用最贴近用户的位置验证「行内容拖动只滚动」，而不是绕开文本）。
      await tester.drag(titleOf('t1'), const Offset(0, -260));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(controller.offset, greaterThan(0));
      final List<String> visible = visibleOrder(tester, ids);
      expect(visible, isNotEmpty);
      // 已构建的条目仍按名单原有相对顺序排列：滚动没有改变名单顺序。
      expect(visible, ids.where(visible.contains).toList());
      expect(repository.saveCalls, isEmpty);
      expect(opened, isEmpty);
    });

    testWidgets('在行内文本上起的纵向拖动不重排、不跳详情', (WidgetTester tester) async {
      final FakePersonalTopTasksRepository repository =
          FakePersonalTopTasksRepository(saved: manyTasks(12));
      final List<String> opened = <String>[];
      await pumpPersonalTopTasksPage(
        tester,
        repository: repository,
        openTaskDetail: opened.add,
        size: const Size(430, 620),
      );
      await enterEditMode(tester);
      final List<String> ids = <String>[for (int i = 1; i <= 12; i++) 't$i'];

      await tester.drag(titleOf('t1'), const Offset(0, -260));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      // 无论纵向位移最终由谁消费：都不得重排、不得跳详情、不得写服务端。
      final List<String> visible = visibleOrder(tester, ids);
      expect(visible, isNotEmpty);
      expect(visible, ids.where(visible.contains).toList());
      expect(repository.saveCalls, isEmpty);
      expect(opened, isEmpty);
    });

    testWidgets('拖动中被抓起行以浮层与重点轮廓标出，松手后撤销', (WidgetTester tester) async {
      final FakePersonalTopTasksRepository repository =
          FakePersonalTopTasksRepository(
            saved: <PersonalTopTaskSummary>[
              ongoingTask('t1'),
              ongoingTask('t2'),
              ongoingTask('t3'),
            ],
          );
      await pumpPersonalTopTasksPage(tester, repository: repository);
      await enterEditMode(tester);
      const Key proxyKey = Key('personal-top-tasks-drag-proxy');
      expect(find.byKey(proxyKey), findsNothing);

      final TestGesture gesture = await tester.startGesture(
        tester.getCenter(handleOf('t1')),
      );
      await tester.pump(kLongPressDragDelay);
      await gesture.moveTo(tester.getCenter(itemOf('t3')));
      await tester.pump();

      // 被抓起行以浮层呈现：与其它行可区分（浮层带 2 像素主文字色轮廓）。
      expect(find.byKey(proxyKey), findsOneWidget);
      final Finder proxyOutlines = find.descendant(
        of: find.byKey(proxyKey),
        matching: find.byType(DecoratedBox),
      );
      final DecoratedBox outline = tester.widget<DecoratedBox>(
        proxyOutlines.first,
      );
      final BoxDecoration decoration = outline.decoration as BoxDecoration;
      final Border border = decoration.border! as Border;
      expect(border.top.width, AppStroke.strong);

      await gesture.up();
      await settleDrop(tester);
      expect(find.byKey(proxyKey), findsNothing);
    });

    testWidgets('拖动期间已选名单区域高度不变', (WidgetTester tester) async {
      final FakePersonalTopTasksRepository repository =
          FakePersonalTopTasksRepository(
            saved: <PersonalTopTaskSummary>[
              ongoingTask('t1'),
              ongoingTask('t2'),
              ongoingTask('t3'),
            ],
          );
      await pumpPersonalTopTasksPage(tester, repository: repository);
      await enterEditMode(tester);

      final Finder region = find.byKey(
        const Key('personal-top-tasks-list-region'),
      );
      final Size before = tester.getSize(region);
      expect(
        find.byKey(const Key('personal-top-tasks-unsaved-hint')),
        findsNothing,
      );

      final TestGesture gesture = await tester.startGesture(
        tester.getCenter(handleOf('t1')),
      );
      await tester.pump(kLongPressDragDelay);
      await gesture.moveTo(tester.getRect(itemOf('t3')).bottomCenter);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));

      // 拖动期间：名单区域不展开、不折叠、高度不变。
      expect(tester.getSize(region), before);

      await gesture.up();
      await settleDrop(tester);

      // 松手后重排已写入草稿 → 出现「有未保存的顺序」提示（21 像素密集行）。
      // 区域高度之差恰好等于该提示高度，说明拖动与收尾都没有让名单区域自行
      // 展开或折叠 —— 高度变化只来自这条如实提示，不来自拖动。
      final Finder hint = find.byKey(
        const Key('personal-top-tasks-unsaved-hint'),
      );
      expect(hint, findsOneWidget);
      expect(
        tester.getSize(region).height,
        before.height - tester.getSize(hint).height,
      );
    });
    testWidgets('拖到可视范围之外时边缘自动滚动，松手按当前落点取序', (WidgetTester tester) async {
      final FakePersonalTopTasksRepository repository =
          FakePersonalTopTasksRepository(saved: manyTasks(10));
      await pumpPersonalTopTasksPage(
        tester,
        repository: repository,
        size: const Size(430, 560),
      );
      await enterEditMode(tester);
      final ScrollController controller = listScrollController(tester);
      expect(controller.offset, 0);

      final Rect listRect = tester.getRect(
        find.byKey(const Key('personal-top-tasks-list-region')),
      );
      final TestGesture gesture = await tester.startGesture(
        tester.getCenter(handleOf('t1')),
      );
      await tester.pump(kLongPressDragDelay);
      // 拖到名单可视范围的下边缘：触发框架的边缘自动滚动。
      await gesture.moveTo(Offset(listRect.center.dx, listRect.bottom - 4));
      await tester.pump();
      for (int i = 0; i < 18; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }

      expect(controller.offset, greaterThan(0));

      await gesture.up();
      await settleDrop(tester);

      await tester.tap(find.byKey(const Key('personal-top-tasks-save')));
      await tester.pump();
      await tester.pump(kAsyncSettle);

      expect(repository.saveCalls, hasLength(1));
      final List<String> persisted = repository.saveCalls.single;
      expect(persisted, hasLength(10));
      expect(persisted.toSet().length, 10);
      expect(persisted.first, isNot('t1'));
      // 松手时落点在末尾：被抓起行落到了当前落点，而不是中途经过的位置。
      expect(persisted.last, 't1');
    });
  });

  group('键盘与辅助技术的等价重排', () {
    testWidgets('聚焦把手后用上下方向键重排', (WidgetTester tester) async {
      final FakePersonalTopTasksRepository repository =
          FakePersonalTopTasksRepository(
            saved: <PersonalTopTaskSummary>[
              ongoingTask('t1'),
              ongoingTask('t2'),
              ongoingTask('t3'),
            ],
          );
      await pumpPersonalTopTasksPage(tester, repository: repository);
      await enterEditMode(tester);
      final List<String> ids = <String>['t1', 't2', 't3'];

      // 编辑模式里第一个可聚焦控件就是第一行的排序把手。
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(visibleOrder(tester, ids), <String>[
        't2',
        't1',
        't3',
      ], reason: '聚焦第一行把手后按 ↓ 应下移一位（键盘等价重排）');
      expect(repository.saveCalls, isEmpty);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pump();
      expect(visibleOrder(tester, ids), <String>['t1', 't2', 't3']);

      // 再下移一位后保存：键盘重排与拖动一样，只在保存时持久化。
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      await tester.tap(find.byKey(const Key('personal-top-tasks-save')));
      await tester.pump();
      await tester.pump(kAsyncSettle);
      expect(repository.saveCalls, <List<String>>[
        <String>['t2', 't1', 't3'],
      ]);
    });

    testWidgets('把手暴露上移/下移的无障碍自定义动作并可用它重排', (WidgetTester tester) async {
      // `SemanticsHandle` 必须在用例体内释放：框架在 teardown 之前就校验
      // 「没有未释放的句柄」，用 addTearDown 释放会被判失败。
      final SemanticsHandle semanticsHandle = tester.ensureSemantics();
      try {
        final FakePersonalTopTasksRepository repository =
            FakePersonalTopTasksRepository(
              saved: <PersonalTopTaskSummary>[
                ongoingTask('t1'),
                ongoingTask('t2'),
                ongoingTask('t3'),
              ],
            );
        await pumpPersonalTopTasksPage(tester, repository: repository);
        await enterEditMode(tester);
        final List<String> ids = <String>['t1', 't2', 't3'];

        final SemanticsNode node = tester.semantics.find(handleOf('t2'));
        final List<int>? customActionIds = node
            .getSemanticsData()
            .customSemanticsActionIds;
        expect(customActionIds, isNotNull);
        expect(customActionIds, hasLength(2));

        final int moveUpId = CustomSemanticsAction.getIdentifier(
          const CustomSemanticsAction(label: '上移一位'),
        );
        expect(customActionIds, contains(moveUpId));

        tester.semantics.performAction(
          find.semantics.byLabel(
            RegExp('拖动排序：${RegExp.escape(personalTopTaskTitle('t2'))}'),
          ),
          SemanticsAction.customAction,
          args: moveUpId,
        );
        await tester.pump();

        expect(visibleOrder(tester, ids), <String>['t2', 't1', 't3']);
      } finally {
        semanticsHandle.dispose();
      }
    });
  });
}
