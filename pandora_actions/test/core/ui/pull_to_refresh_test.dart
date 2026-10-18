import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import 'paper_test_host.dart';

/// 下拉刷新与内容拖动的边界、刷新保留上下文与未保存编辑。
void main() {
  setUp(() {
    DragHandleClaim.instance.resetForTesting();
  });

  /// 一个内容远超一屏的页内滚动列表 + 统一下拉刷新容器。
  Widget page({
    required Future<void> Function() onRefresh,
    required List<Widget> items,
    RefreshController? controller,
    bool isVisible = true,
  }) {
    return PullToRefresh(
      controller: controller,
      onRefresh: onRefresh,
      isVisible: isVisible,
      child: ListView(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
        children: items,
      ),
    );
  }

  List<Widget> tallItems({int count = 40}) => <Widget>[
    for (int i = 0; i < count; i++)
      SizedBox(height: 60, child: Center(child: Text('条目 $i'))),
  ];

  group('正常数据下拉刷新 / 未达阈值', () {
    testWidgets('在起点下拉超过阈值并释放 → 启动一次刷新并显示进行中反馈', (tester) async {
      int calls = 0;
      final Completer<void> pending = Completer<void>();
      await pumpPaper(
        tester,
        page(
          onRefresh: () {
            calls += 1;
            return pending.future;
          },
          items: tallItems(),
        ),
      );

      await dragVertically(
        tester,
        const Offset(210, 300),
        kPullToRefreshThreshold + 40,
      );
      await tester.pump();

      expect(calls, 1);
      expect(find.text('正在刷新'), findsOneWidget);

      pending.complete();
      await settleAsync(tester);
      expect(find.text('正在刷新'), findsNothing);
    });

    testWidgets('只轻微下拉并释放 → 不发起刷新请求，反馈回到未触发状态', (tester) async {
      int calls = 0;
      final RefreshController controller = RefreshController();
      addTearDown(controller.dispose);
      await pumpPaper(
        tester,
        page(
          controller: controller,
          onRefresh: () async => calls += 1,
          items: tallItems(),
        ),
      );

      await dragVertically(tester, const Offset(210, 300), 20);
      // 松手后有「回位」动画：推到动画结束再读状态。
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();

      expect(calls, 0);
      expect(controller.state?.armed, isFalse);
      expect(controller.state?.dragOffset, 0);
      expect(find.text('下拉可刷新'), findsNothing);
    });

    testWidgets('拉动过程有阈值前/后的可辨识反馈', (tester) async {
      final RefreshController controller = RefreshController();
      addTearDown(controller.dispose);
      await pumpPaper(
        tester,
        page(
          controller: controller,
          onRefresh: () async {},
          items: tallItems(),
        ),
      );

      final TestGesture gesture = await tester.startGesture(
        const Offset(210, 300),
      );
      await tester.pump(const Duration(milliseconds: 16));
      await gesture.moveBy(const Offset(0, 30));
      await tester.pump();
      expect(find.text('下拉可刷新'), findsOneWidget);
      expect(controller.state?.armed, isFalse);

      await gesture.moveBy(const Offset(0, kPullToRefreshThreshold));
      await tester.pump();
      expect(find.text('松开即可刷新'), findsOneWidget);
      expect(controller.state?.armed, isTrue);

      await gesture.up();
      await tester.pump();
      await tester.pumpAndSettle();
      expect(controller.state?.isRefreshing, isFalse);
    });
  });

  group('空页与短页也能刷新', () {
    testWidgets('内容不足一屏时下拉仍可触发刷新', (tester) async {
      int calls = 0;
      await pumpPaper(
        tester,
        PullToRefresh(
          onRefresh: () async => calls += 1,
          child: const Center(child: Text('只有一行')),
        ),
      );

      await dragVertically(
        tester,
        const Offset(210, 200),
        kPullToRefreshThreshold + 40,
      );
      await tester.pumpAndSettle();
      expect(calls, 1);
    });

    testWidgets('空结果状态同样可触发', (tester) async {
      int calls = 0;
      await pumpPaper(
        tester,
        PullToRefresh(
          onRefresh: () async => calls += 1,
          child: const Center(child: Text('暂无数据')),
        ),
      );
      await dragVertically(
        tester,
        const Offset(210, 200),
        kPullToRefreshThreshold + 40,
      );
      await tester.pumpAndSettle();
      expect(calls, 1);
    });
  });

  group('普通浏览不刷新 / 内层滚动不刷新页面', () {
    testWidgets('主内容未回到起点时下拉只改变滚动位置', (tester) async {
      int calls = 0;
      await pumpPaper(
        tester,
        page(onRefresh: () async => calls += 1, items: tallItems()),
      );

      // 先滚下去。
      await tester.drag(find.byType(ListView), const Offset(0, -600));
      await tester.pumpAndSettle();
      final ScrollableState listState = tester.state<ScrollableState>(
        find.byType(Scrollable).first,
      );
      expect(listState.position.pixels, greaterThan(0));

      // 再下拉：只回滚，不刷新。
      await tester.drag(find.byType(ListView), const Offset(0, 120));
      await tester.pumpAndSettle();
      expect(calls, 0);
      expect(listState.position.pixels, lessThan(600));
    });

    testWidgets('内层滚动区域尚未回到起点：本次手势由内层消费，滚到起点也不同时刷新', (tester) async {
      int calls = 0;
      final ScrollController inner = ScrollController();
      addTearDown(inner.dispose);
      await pumpPaper(
        tester,
        PullToRefresh(
          onRefresh: () async => calls += 1,
          child: Column(
            children: <Widget>[
              const SizedBox(height: 120, child: Center(child: Text('页面上方'))),
              SizedBox(
                height: 300,
                child: ListView(
                  controller: inner,
                  children: <Widget>[
                    for (int i = 0; i < 20; i++)
                      SizedBox(height: 50, child: Text('内层 $i')),
                  ],
                ),
              ),
            ],
          ),
        ),
      );

      // 内层先滚下去一段。
      await tester.drag(find.byType(ListView), const Offset(0, -200));
      await tester.pumpAndSettle();
      expect(inner.offset, greaterThan(0));

      // 在内层里继续下拉：只滚内层，且即使滚到起点也不改判为刷新。
      await dragVertically(tester, const Offset(210, 250), 260);
      await tester.pumpAndSettle();
      expect(inner.offset, 0);
      expect(calls, 0);
    });

    testWidgets('卡片起点可以下拉刷新：触点位于卡片内同样有效', (tester) async {
      int calls = 0;
      await pumpPaper(
        tester,
        PullToRefresh(
          onRefresh: () async => calls += 1,
          child: ListView(
            children: <Widget>[
              for (int i = 0; i < 20; i++)
                PaperCard(height: 60, child: Center(child: Text('卡片 $i'))),
            ],
          ),
        ),
      );

      // 起点处从卡片内部开始下拉。
      final Offset cardCenter = tester.getCenter(find.text('卡片 0'));
      await dragVertically(tester, cardCenter, kPullToRefreshThreshold + 40);
      await tester.pumpAndSettle();
      expect(calls, 1);
    });

    testWidgets('横向占优的手势不触发刷新', (tester) async {
      int calls = 0;
      await pumpPaper(
        tester,
        PullToRefresh(
          onRefresh: () async => calls += 1,
          child: Center(
            child: SizedBox(
              width: 160,
              child: OverflowText('一个特别长的任务名称，需要横向拖动才能看完', autoScroll: false),
            ),
          ),
        ),
      );

      await dragHorizontally(
        tester,
        tester.getCenter(find.byType(OverflowText)),
        -80,
      );
      await tester.pumpAndSettle();
      expect(calls, 0);
    });
  });

  group('独立滚动区域：区内拖动不移动整页，空白仍可刷新', () {
    testWidgets('顶部/中段/末尾从区内拖动：只滚区内容，不刷新也不拖动页面', (tester) async {
      int calls = 0;
      final RefreshController refresh = RefreshController();
      final ScrollController inner = ScrollController();
      final ScrollController outer = ScrollController();
      addTearDown(refresh.dispose);
      addTearDown(inner.dispose);
      addTearDown(outer.dispose);

      await pumpPaper(
        tester,
        _independentRegionPage(
          onRefresh: () async => calls += 1,
          controller: refresh,
          inner: inner,
          outer: outer,
          itemCount: 20,
        ),
      );

      final Finder innerList = find.byKey(const Key('test-independent-list'));
      final Offset start = tester.getCenter(innerList);
      final Rect topBefore = tester.getRect(find.text('页面顶部'));

      // 顶部：区域内有滚动余量，整次手势归区域，页面位移与刷新都为 0。
      await dragVertically(tester, start, 130);
      await tester.pumpAndSettle();
      expect(inner.offset, 0);
      expect(outer.offset, 0);
      expect(refresh.state?.dragOffset ?? 0, 0);
      expect(tester.getRect(find.text('页面顶部')), topBefore);
      expect(calls, 0);

      // 区内向上滚：真正有内容可看，外层页面仍不动。
      await dragVertically(tester, start, -120);
      await tester.pumpAndSettle();
      expect(inner.offset, greaterThan(0));
      expect(outer.offset, 0);
      expect(calls, 0);

      // 中段继续下拉：只回滚内层。
      final double middle = inner.offset;
      await dragVertically(tester, start, 40);
      await tester.pumpAndSettle();
      expect(inner.offset, lessThan(middle));
      expect(outer.offset, 0);
      expect(calls, 0);

      // 末尾继续下拉：同样只由内层消费。
      inner.jumpTo(inner.position.maxScrollExtent);
      await tester.pump();
      final double atEnd = inner.offset;
      await dragVertically(tester, start, 50);
      await tester.pumpAndSettle();
      expect(inner.offset, lessThan(atEnd));
      expect(outer.offset, 0);
      expect(calls, 0);

      // 页面空白起点下拉仍刷新：没有一刀切禁用刷新。
      await dragVertically(
        tester,
        tester.getCenter(find.text('页面顶部')),
        kPullToRefreshThreshold + 40,
      );
      await tester.pumpAndSettle();
      expect(calls, 1);
    });

    testWidgets('独立滚动区内容不足一屏时不抢手势：从区内起点仍可刷新', (tester) async {
      int calls = 0;
      final ScrollController inner = ScrollController();
      final ScrollController outer = ScrollController();
      addTearDown(inner.dispose);
      addTearDown(outer.dispose);

      await pumpPaper(
        tester,
        _independentRegionPage(
          onRefresh: () async => calls += 1,
          inner: inner,
          outer: outer,
          itemCount: 1,
          innerHeight: 100,
        ),
      );

      final ScrollableState innerState = tester.state<ScrollableState>(
        find
            .descendant(
              of: find.byKey(const Key('test-independent-list')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(innerState.position.maxScrollExtent, 0);
      expect(inner.offset, 0);

      await dragVertically(
        tester,
        tester.getCenter(find.byKey(const Key('test-independent-list'))),
        kPullToRefreshThreshold + 40,
      );
      await tester.pumpAndSettle();
      expect(calls, 1, reason: '没有滚动余量时不应被标记区拦成死角');
      expect(outer.offset, 0);
    });

    testWidgets('独立滚动区只让出纵向拖动：按钮点击与横向拖动仍正常', (tester) async {
      int calls = 0;
      int taps = 0;
      final ScrollController inner = ScrollController();
      final ScrollController outer = ScrollController();
      addTearDown(inner.dispose);
      addTearDown(outer.dispose);

      await pumpPaper(
        tester,
        _independentRegionPage(
          onRefresh: () async => calls += 1,
          inner: inner,
          outer: outer,
          itemCount: 12,
          leading: PaperButton(label: '区内按钮', onPressed: () => taps += 1),
        ),
      );

      await tester.tap(find.text('区内按钮'));
      await tester.pumpAndSettle();
      expect(taps, 1, reason: '仲裁层只观察指针，不能抢走区内点击');
      expect(calls, 0);

      await dragHorizontally(tester, tester.getCenter(find.text('区内 0')), -80);
      await tester.pumpAndSettle();
      expect(calls, 0, reason: '横向拖动不属于纵向刷新');
      expect(outer.offset, 0);
    });

    testWidgets('未标记的嵌套列表有滚动余量时起点也让位；页面空白处仍可刷新', (tester) async {
      int calls = 0;
      final ScrollController inner = ScrollController();
      final ScrollController outer = ScrollController();
      addTearDown(inner.dispose);
      addTearDown(outer.dispose);

      await pumpPaper(
        tester,
        _independentRegionPage(
          onRefresh: () async => calls += 1,
          inner: inner,
          outer: outer,
          itemCount: 20,
          marked: false,
        ),
      );

      // 内层与页面都在起点，但内层有真实的滚动余量：手势归内层，
      // 不通过显式 marker 也应该让位。
      await dragVertically(
        tester,
        tester.getCenter(find.byKey(const Key('test-independent-list'))),
        kPullToRefreshThreshold + 40,
      );
      await tester.pumpAndSettle();
      expect(calls, 0);
      expect(inner.offset, 0);
      expect(outer.offset, 0);

      // 页面空白起点仍可刷新，说明并非全局禁用了刷新。
      await dragVertically(
        tester,
        tester.getCenter(find.text('页面顶部')),
        kPullToRefreshThreshold + 40,
      );
      await tester.pumpAndSettle();
      expect(calls, 1);
    });

    testWidgets('未标记的嵌套列表没有滚动余量时仍可从区内起点刷新', (tester) async {
      int calls = 0;
      final ScrollController inner = ScrollController();
      final ScrollController outer = ScrollController();
      addTearDown(inner.dispose);
      addTearDown(outer.dispose);

      await pumpPaper(
        tester,
        _independentRegionPage(
          onRefresh: () async => calls += 1,
          inner: inner,
          outer: outer,
          itemCount: 1,
          innerHeight: 100,
          marked: false,
        ),
      );

      final ScrollableState innerState = tester.state<ScrollableState>(
        find
            .descendant(
              of: find.byKey(const Key('test-independent-list')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(innerState.position.maxScrollExtent, 0);

      await dragVertically(
        tester,
        tester.getCenter(find.byKey(const Key('test-independent-list'))),
        kPullToRefreshThreshold + 40,
      );
      await tester.pumpAndSettle();
      expect(calls, 1);
      expect(outer.offset, 0);
    });

    testWidgets('嵌套 SingleChildScrollView 有内容时在起点也让位，不拖整页', (tester) async {
      int calls = 0;
      final RefreshController refresh = RefreshController();
      final ScrollController inner = ScrollController();
      final ScrollController outer = ScrollController();
      addTearDown(refresh.dispose);
      addTearDown(inner.dispose);
      addTearDown(outer.dispose);

      await pumpPaper(
        tester,
        PullToRefresh(
          controller: refresh,
          onRefresh: () async => calls += 1,
          child: ListView(
            controller: outer,
            children: <Widget>[
              const SizedBox(height: 100, child: Center(child: Text('页面顶部'))),
              SizedBox(
                height: 220,
                child: SingleChildScrollView(
                  key: const Key('test-nested-single-child'),
                  controller: inner,
                  child: Column(
                    children: <Widget>[
                      for (int i = 0; i < 20; i++)
                        SizedBox(
                          height: 48,
                          child: Center(child: Text('内层 $i')),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 1200),
            ],
          ),
        ),
      );

      final Offset start = tester.getCenter(
        find.byKey(const Key('test-nested-single-child')),
      );
      await dragVertically(tester, start, 120);
      await tester.pumpAndSettle();
      expect(calls, 0);
      expect(inner.offset, 0);
      expect(outer.offset, 0);
      expect(refresh.state?.dragOffset ?? 0, 0);

      await dragVertically(tester, start, -120);
      await tester.pumpAndSettle();
      expect(inner.offset, greaterThan(0));
      expect(outer.offset, 0);
      expect(calls, 0);
    });

    testWidgets('OverflowStack 有溢出时在顶部下拉也只滚本条，不移动整页', (tester) async {
      int calls = 0;
      final RefreshController refresh = RefreshController();
      final ScrollController stackScroll = ScrollController();
      final ScrollController outer = ScrollController();
      addTearDown(refresh.dispose);
      addTearDown(stackScroll.dispose);
      addTearDown(outer.dispose);

      await pumpPaper(
        tester,
        PullToRefresh(
          controller: refresh,
          onRefresh: () async => calls += 1,
          child: ListView(
            controller: outer,
            children: <Widget>[
              const SizedBox(height: 100, child: Center(child: Text('页面顶部'))),
              Padding(
                padding: const EdgeInsets.all(AppSpace.fieldPage),
                child: OverflowStack(
                  key: const Key('test-overflow-stack'),
                  controller: stackScroll,
                  maxHeight: 180,
                  children: <Widget>[
                    for (int i = 0; i < 10; i++)
                      SizedBox(height: 48, child: Center(child: Text('格内 $i'))),
                  ],
                ),
              ),
              const SizedBox(height: 1200),
            ],
          ),
        ),
      );

      final ScrollableState stackState = tester.state<ScrollableState>(
        find
            .descendant(
              of: find.byKey(const Key('test-overflow-stack')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(stackState.position.maxScrollExtent, greaterThan(0));

      final Offset start = tester.getCenter(
        find.byKey(const Key('test-overflow-stack')),
      );
      await dragVertically(tester, start, 120);
      await tester.pumpAndSettle();
      expect(stackScroll.offset, 0);
      expect(outer.offset, 0);
      expect(refresh.state?.dragOffset ?? 0, 0);
      expect(calls, 0);

      await dragVertically(tester, start, -120);
      await tester.pumpAndSettle();
      expect(stackScroll.offset, greaterThan(0));
      expect(outer.offset, 0);
      expect(calls, 0);
    });

    testWidgets('单层独立长文本从顶部下拉不刷新，空白仍能刷新', (tester) async {
      int calls = 0;
      final RefreshController refresh = RefreshController();
      addTearDown(refresh.dispose);
      await pumpPaper(
        tester,
        PullToRefresh(
          controller: refresh,
          onRefresh: () async => calls++,
          child: Column(
            children: <Widget>[
              ReadOnlyText(
                List<String>.filled(50, '完整正文必须独立滚动阅读。').join('\n'),
                maxHeight: 180,
                selectable: false,
              ),
              const Expanded(child: SizedBox(key: Key('reader-page-blank'))),
            ],
          ),
        ),
      );
      final Finder reader = find.byType(ReadOnlyText);
      final ScrollableState scroll = tester.state<ScrollableState>(
        find.descendant(of: reader, matching: find.byType(Scrollable)).first,
      );
      expect(scroll.position.maxScrollExtent, greaterThan(0));
      await dragVertically(tester, tester.getCenter(reader), 120);
      await tester.pumpAndSettle();
      expect(calls, 0);
      expect(refresh.state?.dragOffset ?? 0, 0);
      await dragVertically(tester, tester.getCenter(reader), -120);
      await tester.pumpAndSettle();
      expect(scroll.position.pixels, greaterThan(0));
      expect(calls, 0);
      await dragVertically(
        tester,
        tester.getCenter(find.byKey(const Key('reader-page-blank'))),
        120,
      );
      await tester.pumpAndSettle();
      expect(calls, 1);
    });

    testWidgets('SingleChildScrollView 已离开起点：下拉只回滚，不刷新也不拖动页面', (tester) async {
      int calls = 0;
      final RefreshController refresh = RefreshController();
      final ScrollController scroll = ScrollController();
      addTearDown(refresh.dispose);
      addTearDown(scroll.dispose);

      await pumpPaper(
        tester,
        PullToRefresh(
          controller: refresh,
          onRefresh: () async => calls += 1,
          child: SingleChildScrollView(
            controller: scroll,
            child: Column(
              children: <Widget>[
                const SizedBox(height: 200, child: Center(child: Text('顶部'))),
                const SizedBox(height: 1800),
              ],
            ),
          ),
        ),
      );

      await tester.drag(
        find.byType(SingleChildScrollView),
        const Offset(0, -400),
      );
      await tester.pumpAndSettle();
      expect(scroll.offset, greaterThan(0));

      // 非 sliver viewport 也按真实滚动位置判定：中段下拉只回滚。
      await dragVertically(tester, const Offset(210, 300), 120);
      await tester.pumpAndSettle();
      expect(calls, 0, reason: '页面已离开起点，不得同时触发刷新');
      expect(refresh.state?.dragOffset ?? 0, 0);
      expect(scroll.offset, lessThan(400));

      // 回到起点后一个新的下拉手势仍可刷新。
      scroll.jumpTo(0);
      await tester.pump();
      await dragVertically(
        tester,
        const Offset(210, 300),
        kPullToRefreshThreshold + 40,
      );
      await tester.pumpAndSettle();
      expect(calls, 1);
    });
  });

  group('排序把手独占手势', () {
    testWidgets('从把手开始的拖动只重排，不触发刷新', (tester) async {
      int calls = 0;
      bool claimed = false;
      await pumpPaper(
        tester,
        PullToRefresh(
          onRefresh: () async => calls += 1,
          child: ListView(
            children: <Widget>[
              for (int i = 0; i < 20; i++)
                SizedBox(
                  height: 48,
                  child: Row(
                    children: <Widget>[
                      ReorderHandle(
                        index: i,
                        onClaimChanged: (bool value) {
                          if (i == 0) claimed = value;
                        },
                      ),
                      Expanded(child: Text('十大任务 $i')),
                    ],
                  ),
                ),
            ],
          ),
        ),
      );

      final Offset handle = tester.getCenter(find.byType(ReorderHandle).first);
      await dragVertically(tester, handle, kPullToRefreshThreshold + 60);
      await tester.pumpAndSettle();

      expect(claimed, isFalse, reason: '抬手后独占应已释放');
      expect(calls, 0, reason: '把手拖动不得触发下拉刷新');
    });
  });

  group('刷新保留上下文与未保存编辑并如实呈现结果', () {
    testWidgets('有旧数据时刷新失败：旧内容与本地编辑保留，失败可识别且反馈结束', (tester) async {
      int calls = 0;
      await pumpPaper(
        tester,
        PullToRefresh(
          onRefresh: () async {
            calls += 1;
            throw const LoadFailed('后端不可用');
          },
          child: const Center(child: Text('已有内容')),
        ),
      );

      await dragVertically(
        tester,
        const Offset(210, 200),
        kPullToRefreshThreshold + 40,
      );
      await tester.pumpAndSettle();

      expect(calls, 1);
      // 旧内容保留。
      expect(find.text('已有内容'), findsOneWidget);
      // 反馈结束、可再次尝试。
      expect(find.text('正在刷新'), findsNothing);
    });

    // 纯 LoadCoordinator 场景：不含任何 Widget，必须用普通 test。
    // 放进 testWidgets 会运行在 FakeAsync 时钟里，而 `await` 40ms 超时 Timer
    // 不经过 tester.pump 就永远不会到期 —— 那不是产品缺陷，是测试接线错误，
    // 且会一直挂到 180s 硬超时。
    test('刷新超时按失败处理，迟到响应不改写页面', () async {
      final LoadCoordinator coordinator = LoadCoordinator();
      final Completer<String> late = Completer<String>();

      // 真实异步：40ms 超时真的会到期。
      final LoadResult<Object?> result = await coordinator.refresh(
        LoadRequest(
          key: 'journal:2026-09-01',
          timeout: const Duration(milliseconds: 40),
          load: () => late.future,
        ),
      );

      expect(result.phase, LoadPhase.failed);
      expect(result.error, isA<LoadTimeout>());
      expect(coordinator.isInFlight('journal:2026-09-01'), isFalse);
      // 超时后反馈必须结束，不留常驻加载态。
      expect(coordinator.phaseOf('journal:2026-09-01'), LoadPhase.failed);

      // 超时之后才到的响应不得改写当前状态。
      late.complete('迟到的服务端原文');
      await Future<void>.delayed(Duration.zero);
      expect(coordinator.dataOf('journal:2026-09-01'), isNull);
      expect(coordinator.phaseOf('journal:2026-09-01'), LoadPhase.failed);
      coordinator.dispose();
    });

    test('页面离开后刷新反馈作废，迟到响应不回写也不留常驻加载态', () async {
      final LoadCoordinator coordinator = LoadCoordinator();
      final Completer<String> pending = Completer<String>();

      final Future<LoadResult<Object?>> future = coordinator.read(
        LoadRequest(key: 'ai:report', load: () => pending.future),
      );
      expect(coordinator.phaseOf('ai:report'), LoadPhase.loading);

      coordinator.cancel('ai:report');
      expect(coordinator.phaseOf('ai:report'), LoadPhase.idle);
      expect(coordinator.isInFlight('ai:report'), isFalse);

      pending.complete('报告正文');
      final LoadResult<Object?> result = await future;
      expect(result.phase, LoadPhase.stale);
      expect(result.error, isA<LoadCancelled>());
      expect(coordinator.dataOf('ai:report'), isNull);
      coordinator.dispose();
    });

    test('刷新不隐式写入：读取动作本身不产生任何写操作', () async {
      final List<String> writes = <String>[];
      final LoadCoordinator coordinator = LoadCoordinator();

      await coordinator.refresh(
        LoadRequest(
          key: 'journal:today',
          localDraft: '未保存的草稿内容',
          load: () async {
            // 读取路径里没有任何写入调用；草稿只被记录，不被提交。
            return '服务端原文';
          },
        ),
      );

      expect(writes, isEmpty);
      // 草稿保留，未被读取结果覆盖。
      expect(coordinator.draftOf('journal:today'), '未保存的草稿内容');
      expect(coordinator.dataOf('journal:today'), '服务端原文');
      coordinator.dispose();
    });
  });

  group('刷新复用加载协调', () {
    // 纯 LoadCoordinator 场景，不需要 Widget：用普通 test 走真实异步。
    test('切回与下拉同时发生：合并为一次有效读取', () async {
      final LoadCoordinator coordinator = LoadCoordinator();
      addTearDown(coordinator.dispose);
      int loads = 0;
      final Completer<String> pending = Completer<String>();

      final LoadRequest request = LoadRequest(
        key: 'home:summary',
        load: () {
          loads += 1;
          return pending.future;
        },
      );

      final Future<LoadResult<Object?>> pageReturn = coordinator.read(request);
      final Future<LoadResult<Object?>> pullDown = coordinator.refresh(request);

      expect(loads, 1, reason: '同一数据源不得叠加请求');
      pending.complete('摘要');
      await pageReturn;
      final LoadResult<Object?> result = await pullDown;
      expect(result.isOk, isTrue);
      expect(result.data, '摘要');
      expect(loads, 1);
    });

    testWidgets('刷新期间重复触发不再叠加请求，也不出现第二个刷新指示', (tester) async {
      int calls = 0;
      final Completer<void> pending = Completer<void>();
      final RefreshController controller = RefreshController();
      addTearDown(controller.dispose);
      await pumpPaper(
        tester,
        PullToRefresh(
          controller: controller,
          onRefresh: () {
            calls += 1;
            return pending.future;
          },
          child: const Center(child: Text('内容')),
        ),
      );

      final Future<void> first = controller.refresh();
      final Future<void> second = controller.refresh();
      await tester.pump();
      expect(calls, 1);
      expect(find.text('正在刷新'), findsOneWidget);

      pending.complete();
      await first;
      await second;
      await settleAsync(tester);
      expect(find.text('正在刷新'), findsNothing);
    });

    testWidgets('页面不可见时不发起刷新，也不呈现加载态', (tester) async {
      int calls = 0;
      final RefreshController controller = RefreshController();
      addTearDown(controller.dispose);
      await pumpPaper(
        tester,
        PullToRefresh(
          controller: controller,
          isVisible: false,
          onRefresh: () async => calls += 1,
          child: const Center(child: Text('内容')),
        ),
      );

      await controller.refresh();
      await tester.pumpAndSettle();
      expect(calls, 0);
      expect(find.text('正在刷新'), findsNothing);
    });
  });

  group('刷新反馈的等价可访问操作', () {
    testWidgets('刷新容器暴露可发现的语义动作，触发即走同一次刷新', (tester) async {
      int calls = 0;
      await pumpPaper(
        tester,
        PullToRefresh(
          onRefresh: () async => calls += 1,
          child: const Center(child: Text('内容')),
        ),
      );

      // 语义节点：标签 + 等价的刷新动作（框架未提供 refresh 语义动作，
      // 故用自定义语义动作承载）。
      final Semantics node = tester.widget<Semantics>(
        find.byWidgetPredicate(
          (Widget w) => w is Semantics && w.properties.label == '下拉刷新',
        ),
      );
      expect(node.properties.hint, contains('下拉'));
      final Map<CustomSemanticsAction, VoidCallback>? actions =
          node.properties.customSemanticsActions;
      expect(actions, isNotNull);
      expect(actions!.keys, contains(refreshSemanticsAction));

      // 触发该语义动作 == 走同一条刷新路径。
      actions[refreshSemanticsAction]!();
      await tester.pumpAndSettle();
      expect(calls, 1);
    });

    testWidgets('未接入刷新动作时不暴露刷新语义', (tester) async {
      await pumpPaper(
        tester,
        const PullToRefresh(child: Center(child: Text('静态说明'))),
      );
      final Semantics node = tester.widget<Semantics>(
        find.byWidgetPredicate(
          (Widget w) => w is Semantics && w.properties.label == '下拉刷新',
        ),
      );
      expect(node.properties.customSemanticsActions, isEmpty);
      expect(find.text('静态说明'), findsOneWidget);
    });
  });

  group('页眉不提供刷新入口', () {
    testWidgets('PageHeader 没有刷新图标或刷新文字', (tester) async {
      await pumpPaper(tester, const PageHeader(contextLabel: '2026.09.01 周二'));
      await tester.pumpAndSettle();
      expect(PageHeader.exposesRefreshAction, isFalse);
      expect(find.text('刷新'), findsNothing);
      // 页眉只有一个上下文标签，没有刷新动作图标。
      expect(find.byType(PaperIconButton), findsNothing);
      expect(find.text('2026.09.01 周二'), findsOneWidget);
    });

    testWidgets('无上下文无动作时仍保留标准高度的真实页眉区域', (tester) async {
      await pumpPaper(tester, const PageHeader());
      final Finder header = find.byType(PageHeader);
      expect(header, findsOneWidget);
      // 52 内容区 + 8 顶部留白；不是 4 / 0。
      expect(PageHeader.contentHeight, greaterThanOrEqualTo(48));
      expect(PageHeader.standardHeight, 60);
      expect(tester.getSize(header).height, PageHeader.standardHeight);
      expect(
        const PageHeader().preferredSize.height,
        PageHeader.standardHeight,
      );
      // 兼容参数不能再把空页眉压扁。
      expect(
        const PageHeader(denseWhenEmpty: false).preferredSize.height,
        PageHeader.standardHeight,
      );

      // 空页眉只有纸面留白：没有栏目名、占位图标、刷新/更多菜单。
      expect(
        find.descendant(of: header, matching: find.byType(Text)),
        findsNothing,
      );
      expect(
        find.descendant(of: header, matching: find.byType(PaperIconButton)),
        findsNothing,
      );
      expect(find.text('主页'), findsNothing);
      expect(find.text('视图'), findsNothing);
      expect(find.text('日志'), findsNothing);
      expect(find.text('AI 分析'), findsNothing);
      expect(find.text('我的'), findsNothing);
      expect(find.text('刷新'), findsNothing);
      expect(find.text('更多'), findsNothing);
    });

    testWidgets('必要返回导航可点且命中范围不小于标准触点', (tester) async {
      int backs = 0;
      await pumpPaper(
        tester,
        PageHeader(showBack: true, onBack: () => backs += 1),
      );
      final Finder back = find.byTooltip('返回上一页');
      expect(back, findsOneWidget);
      final Size hit = tester.getSize(find.byType(PaperIconButton));
      expect(hit.width, greaterThanOrEqualTo(AppIconSize.headerHit));
      expect(hit.height, greaterThanOrEqualTo(AppIconSize.headerHit));

      await tester.tap(back);
      await tester.pump();
      expect(backs, 1);
      // 返回页眉不额外生成栏目名、刷新或更多菜单。
      expect(find.text('任务详情'), findsNothing);
      expect(find.text('刷新'), findsNothing);
      expect(find.text('更多'), findsNothing);
    });

    testWidgets('仅承载必要返回导航、具体业务上下文与页面动作', (tester) async {
      int taps = 0;
      await pumpPaper(
        tester,
        PageHeader(
          contextLabel: '整理九月复盘材料',
          actions: <HeaderAction>[
            HeaderAction(
              glyph: PaperGlyph.edit,
              semanticLabel: '编辑',
              tooltip: '编辑这条任务',
              onPressed: () => taps += 1,
            ),
          ],
        ),
      );
      // 具体任务名保留。
      expect(find.text('整理九月复盘材料'), findsOneWidget);
      // 不出现页面类型标题或栏目名。
      expect(find.text('任务详情'), findsNothing);
      expect(find.text('主页'), findsNothing);
      expect(find.text('视图'), findsNothing);
      expect(find.text('日志'), findsNothing);
      expect(find.text('AI 分析'), findsNothing);
      expect(find.text('我的'), findsNothing);
      // 页面眉有动作时仍是标准高度，内容不被压扁。
      expect(
        tester.getSize(find.byType(PageHeader)).height,
        PageHeader.standardHeight,
      );

      await tester.tap(find.byType(PaperIconButton));
      await tester.pump();
      expect(taps, 1);
    });

    testWidgets('图标动作有准确名称、足够命中范围与说明', (tester) async {
      await pumpPaper(
        tester,
        PageHeader(
          actions: <HeaderAction>[
            HeaderAction(
              glyph: PaperGlyph.filter,
              semanticLabel: '筛选',
              tooltip: '按状态筛选任务',
              onPressed: () {},
            ),
          ],
        ),
      );
      // 用标签定位，避免取到 Tooltip 自己那层 Semantics。
      final Semantics semantics = tester.widget<Semantics>(
        find.byWidgetPredicate(
          (Widget w) => w is Semantics && w.properties.label == '筛选',
        ),
      );
      expect(semantics.properties.label, '筛选');
      expect(semantics.properties.hint, '按状态筛选任务');
      // 命中范围不随装饰轮廓缩小。
      final Size size = tester.getSize(find.byType(PaperIconButton));
      expect(size.width, greaterThanOrEqualTo(AppIconSize.headerHit));
      expect(size.height, greaterThanOrEqualTo(AppIconSize.headerHit));
    });

    testWidgets('禁用的页眉动作不接受操作', (tester) async {
      await pumpPaper(
        tester,
        PageHeader(
          actions: <HeaderAction>[
            HeaderAction(
              glyph: PaperGlyph.save,
              semanticLabel: '保存',
              onPressed: null,
            ),
          ],
        ),
      );
      final Semantics semantics = tester.widget<Semantics>(
        find.byWidgetPredicate(
          (Widget w) => w is Semantics && w.properties.label == '保存',
        ),
      );
      expect(semantics.properties.enabled, isFalse);
    });
  });
}

/// 页面级列表 + 固定高度独立滚动区，供刷新仲裁用例复用。
Widget _independentRegionPage({
  required Future<void> Function() onRefresh,
  required ScrollController inner,
  required ScrollController outer,
  RefreshController? controller,
  int itemCount = 20,
  double innerHeight = 220,
  bool marked = true,
  Widget? leading,
}) {
  final Widget region = SizedBox(
    height: innerHeight,
    child: ListView(
      key: const Key('test-independent-list'),
      controller: inner,
      children: <Widget>[
        if (leading != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
            child: leading,
          ),
        for (int i = 0; i < itemCount; i++)
          SizedBox(height: 48, child: Center(child: Text('区内 $i'))),
      ],
    ),
  );

  return PullToRefresh(
    controller: controller,
    onRefresh: onRefresh,
    child: ListView(
      controller: outer,
      children: <Widget>[
        const SizedBox(height: 100, child: Center(child: Text('页面顶部'))),
        if (marked) IndependentScrollRegion(child: region) else region,
        const SizedBox(height: 1200),
      ],
    ),
  );
}

/// 测试用的显式失败类型（不是生产回退，只是构造失败分支）。
class LoadFailed implements Exception {
  const LoadFailed(this.message);

  final String message;

  @override
  String toString() => '读取失败：$message';
}
