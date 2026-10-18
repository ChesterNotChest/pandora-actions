import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import 'paper_test_host.dart';

/// 「分页列表按视口可见需求加载」的全部场景。
void main() {
  /// 计数式测试替身：显式记录每次请求的 offset/limit，并由后端给出 hasMore。
  late List<int> requestedOffsets;
  late int totalItems;
  late PagedListController<String> controller;

  PagedListController<String> buildController({
    int total = 45,
    int pageSize = 20,
    Object queryKey = 'journal:history',
    Future<PageResult<String>> Function(int offset, int limit)? loader,
  }) {
    requestedOffsets = <int>[];
    totalItems = total;
    return PagedListController<String>(
      queryKey: queryKey,
      pageSize: pageSize,
      prefetchDistance: 300,
      loader:
          loader ??
          (int offset, int limit) async {
            requestedOffsets.add(offset);
            final int end = (offset + limit) > totalItems
                ? totalItems
                : offset + limit;
            return PageResult<String>(
              items: <String>[for (int i = offset; i < end; i++) '条目 $i'],
              // 末页由后端显式给出（hasMore），不以条数猜。
              hasMore: end < totalItems,
              total: totalItems,
            );
          },
    );
  }

  setUp(() {
    controller = buildController();
  });

  tearDown(() {
    controller.dispose();
  });

  group('PagedListController', () {
    test('首屏只请求一次，重复进入复用已加载数据', () async {
      await controller.loadInitialIfNeeded();
      expect(requestedOffsets, <int>[0]);
      expect(controller.items.length, 20);
      expect(controller.loadedPages, 1);

      // 同一查询条件下重新进入：不重复请求同一页。
      await controller.loadInitialIfNeeded();
      expect(requestedOffsets, <int>[0]);
      expect(controller.items.length, 20);
    });

    test('按可见需求加载：滚动到末尾附近才追加下一页', () async {
      await controller.loadInitialIfNeeded();
      controller.onViewportChanged(0, 600);
      await Future<void>.delayed(Duration.zero);
      expect(requestedOffsets, <int>[0], reason: '首屏已填满且未滚到需要更多数据处');

      await controller.loadMore();
      expect(requestedOffsets, <int>[0, 20]);
      expect(controller.items.length, 40);
      expect(controller.loadedPages, 2);
      // 不重置已加载内容。
      expect(controller.items.first, '条目 0');
      expect(controller.items.last, '条目 39');
    });

    test('不重复请求同一页', () async {
      await controller.loadInitialIfNeeded();
      await Future.wait<void>(<Future<void>>[
        controller.loadMore(),
        controller.loadMore(),
        controller.loadMore(),
      ]);
      expect(requestedOffsets, <int>[0, 20]);
    });

    test('已到末尾：不再请求，也不重复呈现加载中', () async {
      await controller.loadInitialIfNeeded();
      await controller.loadMore();
      await controller.loadMore();
      expect(requestedOffsets, <int>[0, 20, 40]);
      expect(controller.hasMore, isFalse);

      await controller.loadMore();
      expect(requestedOffsets, <int>[0, 20, 40]);
      expect(controller.isLoadingNext, isFalse);
    });

    test('空列表：呈现空状态，不呈现加载中，也不填充占位条目', () async {
      final PagedListController<String> empty = buildController(total: 0);
      addTearDown(empty.dispose);
      await empty.loadInitialIfNeeded();
      expect(empty.items, isEmpty);
      expect(empty.isEmpty, isTrue);
      expect(empty.isInitialLoading, isFalse);
      expect(empty.hasMore, isFalse);
      expect(empty.error, isNull);
    });

    test('页面不可见时不请求、不呈现加载态', () async {
      controller.setVisible(false);
      await controller.loadInitialIfNeeded();
      await controller.loadMore();
      expect(requestedOffsets, isEmpty);
      expect(controller.isInitialLoading, isFalse);
      expect(controller.isLoadingNext, isFalse);
    });

    test('查询改变时取消未完成的加载，其结果不写入当前列表', () async {
      final Completer<PageResult<String>> pending =
          Completer<PageResult<String>>();
      final PagedListController<String> async = buildController(
        loader: (int offset, int limit) => pending.future,
      );
      addTearDown(async.dispose);

      final Future<void> inFlight = async.loadInitialIfNeeded();
      expect(async.isInitialLoading, isTrue);

      async.changeQuery('journal:other-month');
      pending.complete(
        const PageResult<String>(items: <String>['旧查询的条目'], hasMore: false),
      );
      await inFlight;

      expect(async.items, isEmpty, reason: '旧世代结果不得写入');
      expect(async.error, isNull);
      expect(async.hasLoadedOnce, isFalse);
    });

    test('加载中离开可见范围：未完成的加载被作废', () async {
      final Completer<PageResult<String>> pending =
          Completer<PageResult<String>>();
      final PagedListController<String> async = buildController(
        loader: (int offset, int limit) => pending.future,
      );
      addTearDown(async.dispose);

      final Future<void> inFlight = async.loadInitialIfNeeded();
      async.setVisible(false);
      pending.complete(
        const PageResult<String>(items: <String>['迟到的条目'], hasMore: true),
      );
      await inFlight;

      expect(async.items, isEmpty);
      expect(async.isInitialLoading, isFalse);
    });

    test('加载失败可重试：已加载内容保持，不显示为已到末尾', () async {
      bool failNext = true;
      final PagedListController<String> flaky = buildController(
        loader: (int offset, int limit) async {
          requestedOffsets.add(offset);
          if (failNext) {
            failNext = false;
            throw const _PageLoadFailed('网络中断');
          }
          return const PageResult<String>(
            items: <String>['恢复后的条目'],
            hasMore: true,
          );
        },
      );
      addTearDown(flaky.dispose);

      await flaky.loadInitialIfNeeded();
      expect(flaky.error, isA<_PageLoadFailed>());
      expect(flaky.hasMore, isTrue, reason: '失败不得被当作已到末尾');
      expect(flaky.isInitialLoading, isFalse);

      await flaky.retry();
      expect(flaky.error, isNull);
      expect(flaky.items, <String>['恢复后的条目']);
    });

    test('下一页失败：已加载内容保持且提供重试', () async {
      int calls = 0;
      final PagedListController<String> flaky = buildController(
        loader: (int offset, int limit) async {
          calls += 1;
          if (calls == 2) throw const _PageLoadFailed('下一页失败');
          final int end = offset + limit;
          return PageResult<String>(
            items: <String>[for (int i = offset; i < end; i++) '条目 $i'],
            hasMore: true,
          );
        },
      );
      addTearDown(flaky.dispose);

      await flaky.loadInitialIfNeeded();
      expect(flaky.items.length, 20);
      await flaky.loadMore();
      expect(flaky.error, isNotNull);
      expect(flaky.items.length, 20, reason: '已加载内容保持');
      expect(flaky.hasMore, isTrue);

      await flaky.retry();
      expect(flaky.error, isNull);
      expect(flaky.items.length, 40);
    });

    test('显式刷新：首批重建、作废旧后续页、不混合新旧分页', () async {
      await controller.loadInitialIfNeeded();
      await controller.loadMore();
      await controller.loadMore();
      expect(controller.items.length, 45);
      expect(requestedOffsets, <int>[0, 20, 40]);

      requestedOffsets = <int>[];
      await controller.refresh();

      expect(requestedOffsets, <int>[0], reason: '不预先重取已加载的后续页');
      expect(controller.items.length, 20);
      expect(controller.loadedPages, 1);
      expect(controller.items.first, '条目 0');
      expect(controller.items.last, '条目 19');
      // 不一次拉取全部历史。
      expect(controller.items.length, lessThan(45));
    });

    test('显式刷新期间旧页响应到达：不混合进新分页', () async {
      bool firstCall = true;
      Completer<PageResult<String>>? firstBatch;
      Completer<PageResult<String>>? refreshBatch;
      final PagedListController<String> gated = buildController(
        loader: (int offset, int limit) {
          requestedOffsets.add(offset);
          final Completer<PageResult<String>> c =
              Completer<PageResult<String>>();
          if (firstCall) {
            firstCall = false;
            firstBatch = c;
          } else {
            refreshBatch = c;
          }
          return c.future;
        },
      );
      addTearDown(gated.dispose);

      final Future<void> initial = gated.loadInitialIfNeeded();
      // 首批在途时发起刷新：刷新必须先等在途请求落地，不能两轮交错。
      final Future<void> refresh = gated.refresh();
      expect(refreshBatch, isNull, reason: '在途请求未结束前，刷新不得开启新一轮');

      firstBatch!.complete(
        PageResult<String>(
          items: <String>[for (int i = 0; i < 20; i++) '旧 $i'],
          hasMore: true,
        ),
      );
      await initial;
      // 让 refresh 继续推进到开启新一轮。
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      expect(gated.items, isEmpty, reason: '刷新先重建，不把新首批拼到旧分页上');
      expect(refreshBatch, isNotNull, reason: '在途请求结束后刷新才开新一轮');

      refreshBatch!.complete(
        PageResult<String>(
          items: <String>[for (int i = 0; i < 20; i++) '新 $i'],
          hasMore: true,
        ),
      );
      await refresh;

      expect(gated.items.length, 20);
      expect(gated.items.first, '新 0');
      expect(
        gated.items.any((String item) => item.startsWith('旧')),
        isFalse,
        reason: '旧轮次的响应不得混进新分页',
      );
    });
  });

  group('PagedListView 视口判定', () {
    testWidgets('首屏填满且未滚动到需要更多数据时不请求下一页', (tester) async {
      await pumpPaper(
        tester,
        PagedListView<String>(
          controller: controller,
          itemBuilder: (BuildContext context, String item, int index) =>
              SizedBox(height: 56, child: Center(child: Text(item))),
        ),
      );
      await tester.pumpAndSettle();

      expect(requestedOffsets, <int>[0]);
      expect(find.text('条目 0'), findsOneWidget);
    });

    testWidgets('滚动到已加载数据末尾附近：请求下一页并追加，不重置已加载内容', (tester) async {
      await pumpPaper(
        tester,
        PagedListView<String>(
          controller: controller,
          itemBuilder: (BuildContext context, String item, int index) =>
              SizedBox(height: 56, child: Center(child: Text(item))),
        ),
      );
      await tester.pumpAndSettle();
      expect(requestedOffsets, <int>[0]);

      await tester.drag(find.byType(ListView), const Offset(0, -900));
      await tester.pumpAndSettle();

      // 追加：先请求第 2 页；不重置已加载内容。
      expect(requestedOffsets.take(2), <int>[0, 20]);
      expect(controller.items.length, greaterThanOrEqualTo(40));
      expect(controller.items.first, '条目 0');
      expect(controller.items[19], '条目 19');
    });

    testWidgets('滚到最底后到末页即停：不再请求也不重复呈现加载中', (tester) async {
      await pumpPaper(
        tester,
        PagedListView<String>(
          controller: controller,
          itemBuilder: (BuildContext context, String item, int index) =>
              SizedBox(height: 56, child: Center(child: Text(item))),
        ),
      );
      await tester.pumpAndSettle();

      // 一路拖到底：可见需求驱动补齐到末页（45 条 = 3 页）。
      for (int i = 0; i < 6; i++) {
        await tester.drag(find.byType(ListView), const Offset(0, -900));
        await tester.pumpAndSettle();
      }

      expect(requestedOffsets, <int>[
        0,
        20,
        40,
      ], reason: '末页由 hasMore=false 显式终止');
      expect(controller.items.length, 45);
      expect(controller.hasMore, isFalse);

      // 到底后再拖也不再有新请求。
      await tester.drag(find.byType(ListView), const Offset(0, -900));
      await tester.pumpAndSettle();
      expect(requestedOffsets, <int>[0, 20, 40]);
      expect(find.text('没有更多了'), findsOneWidget);
    });

    testWidgets('页面不可见时不请求，也不呈现加载动画', (tester) async {
      await pumpPaper(
        tester,
        PagedListView<String>(
          controller: controller,
          isVisible: false,
          itemBuilder: (BuildContext context, String item, int index) =>
              SizedBox(height: 56, child: Center(child: Text(item))),
        ),
      );
      await tester.pumpAndSettle();
      expect(requestedOffsets, isEmpty);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(controller.isInitialLoading, isFalse);
    });

    testWidgets('切回该页：从已加载状态继续，不回到第一页', (tester) async {
      Widget view({required bool isVisible, String tag = 'v1'}) =>
          PaperTestHost(
            key: ValueKey<String>(tag),
            child: PagedListView<String>(
              controller: controller,
              isVisible: isVisible,
              itemBuilder: (BuildContext context, String item, int index) =>
                  SizedBox(height: 56, child: Center(child: Text(item))),
            ),
          );

      await tester.pumpWidget(view(isVisible: true));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView), const Offset(0, -900));
      await tester.pumpAndSettle();
      expect(controller.items.length, greaterThanOrEqualTo(40));
      expect(requestedOffsets.take(2), <int>[0, 20]);

      // 离开可见范围。
      requestedOffsets = <int>[];
      await tester.pumpWidget(view(isVisible: false, tag: 'v2'));
      await tester.pumpAndSettle();
      expect(requestedOffsets, isEmpty);

      // 切回：从已加载状态继续，不从第一页重来、不叠加重复请求。
      await tester.pumpWidget(view(isVisible: true, tag: 'v3'));
      await tester.pumpAndSettle();

      expect(requestedOffsets, isEmpty, reason: '切回不重复请求已加载的页');
      expect(controller.items.length, greaterThanOrEqualTo(40));
      expect(controller.items.first, '条目 0');
    });

    testWidgets('空列表呈现空状态，不呈现加载中，也不填充占位条目', (tester) async {
      final PagedListController<String> empty = buildController(total: 0);
      addTearDown(empty.dispose);
      await pumpPaper(
        tester,
        PagedListView<String>(
          controller: empty,
          itemBuilder: (BuildContext context, String item, int index) =>
              Text(item),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('暂无数据'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets('已到末尾：显示明确末页，不重复呈现加载中', (tester) async {
      final PagedListController<String> short = buildController(total: 3);
      addTearDown(short.dispose);
      await pumpPaper(
        tester,
        PagedListView<String>(
          controller: short,
          itemBuilder: (BuildContext context, String item, int index) =>
              SizedBox(height: 56, child: Center(child: Text(item))),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('没有更多了'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(requestedOffsets, <int>[0]);
    });
  });
}

class _PageLoadFailed implements Exception {
  const _PageLoadFailed(this.message);

  final String message;

  @override
  String toString() => message;
}
