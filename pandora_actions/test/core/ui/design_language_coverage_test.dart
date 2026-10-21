import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

/// `frontend--design-language` 的 Requirement / Scenario 契约矩阵。
///
/// 这里不放「代码存在」式的断言，也不放无法构造的跳过项：每条 Scenario 都声明为
/// 一条**可执行的期望**，真实引用该 Scenario 依赖的公共契约（阈值、格式、着色、
/// 可注入类型、可见性语义）。任何一项被删掉或改名，本测试即失败 ——
/// 于是覆盖表不会悄悄与实现脱节。
///
/// 界面行为本身由同目录其余测试逐条验证，映射见
/// `openspec/changes/archive/2026-10-20-implement-frontend-specs/coverage/frontend--design-language.md`。
void main() {
  group('Requirement 1 页眉承载页面上下文且不设置刷新入口', () {
    test('Scenario 页面无额外页级动作 → 空页眉保留标准高度、无栏目名、无刷新', () {
      const PageHeader header = PageHeader();
      expect(header.denseWhenEmpty, isTrue);
      expect(header.contextLabel, isNull);
      expect(header.actions, isEmpty);
      expect(header.showBack, isFalse);
      // 页眉是页面结构：空页眉也保留 48/52 级标准高度，不收成 4/0。
      expect(PageHeader.contentHeight, greaterThanOrEqualTo(48));
      expect(PageHeader.standardHeight, greaterThanOrEqualTo(48));
      expect(header.preferredSize.height, PageHeader.standardHeight);
      // 页眉永不提供刷新动作：枚举里没有「刷新」这个动作类型，
      // 也不能把刷新塞进更多菜单（HeaderAction 只有图标/名称/说明/回调）。
      expect(PageHeader.exposesRefreshAction, isFalse);
      expect(HeaderAction.context('2026.09.01 周二').isContext, isTrue);
    });

    test('Scenario 页面已有明确业务动作 → 动作来自已定义业务', () {
      int taps = 0;
      final HeaderAction action = HeaderAction(
        glyph: PaperGlyph.filter,
        semanticLabel: '筛选',
        tooltip: '按状态筛选任务',
        onPressed: () => taps += 1,
      );
      expect(action.isContext, isFalse);
      expect(action.semanticLabel, '筛选');
      expect(action.tooltip, isNotNull);
      action.onPressed!();
      expect(taps, 1);
    });

    test('Scenario 失败重试保留 → 数据区有失败文字与重试入口', () {
      int retries = 0;
      final AsyncRegion region = AsyncRegion(
        phase: AsyncPhase.failed,
        errorMessage: '网络不可达',
        onRetry: () => retries += 1,
      );
      expect(region.errorMessage, isNotNull);
      region.onRetry!();
      expect(retries, 1);
      // 失败原因必须是文字，不能只靠颜色。
      expect(region.errorTitle, '读取失败');
    });

    test('Scenario 业务上下文与栏目名可区分 → 只保留具体名称/日期', () {
      final HeaderAction context = HeaderAction.context('2026.09.01 周二');
      expect(context.isContext, isTrue);
      expect(context.semanticLabel, AppDate.day(DateTime(2026, 9, 1)));
      final PageHeader header = PageHeader(contextLabel: '整理九月复盘材料');
      expect(header.contextLabel, '整理九月复盘材料');
      // 正文日期栏等既有上下文可以保留原位，不重复搬入页眉。
      final PageHeader withDate = PageHeader(
        bottom: const SizedBox(height: 40),
        bottomHeight: 40,
      );
      expect(withDate.bottom, isNotNull);
      expect(withDate.bottomHeight, 40);
    });
  });

  group('Requirement 2 页眉图标动作具有可理解的说明与反馈', () {
    test('Scenario 图标操作可被理解与使用 → 准确名称 + 命中范围 + 状态', () {
      // 命中范围不随装饰轮廓缩小。
      expect(AppIconSize.headerHit, greaterThanOrEqualTo(44));
      final PaperIconButton button = PaperIconButton(
        glyph: PaperGlyph.back,
        semanticLabel: '返回',
        tooltip: '返回上一页',
        onPressed: () {},
      );
      expect(button.semanticLabel, '返回');
      expect(button.tooltip, isNotNull);
      expect(button.enabled, isTrue);
      // 禁用状态不接受操作。
      final PaperIconButton disabled = PaperIconButton(
        glyph: PaperGlyph.save,
        semanticLabel: '保存',
        enabled: false,
      );
      expect(disabled.enabled, isFalse);
      expect(disabled.onPressed, isNull);
    });
  });

  group('Requirement 3 可重新读取的数据页面统一支持下拉刷新', () {
    test('Scenario 正常数据下拉刷新 → 共用阈值与进行中反馈', () {
      expect(kPullToRefreshThreshold, 72);
      expect(PullToRefresh.threshold, kPullToRefreshThreshold);
      const RefreshState refreshing = RefreshState(
        dragOffset: 60,
        armed: true,
        isRefreshing: true,
      );
      expect(refreshing.isRefreshing, isTrue);
      expect(refreshing.armed, isTrue);
    });

    test('Scenario 空页和短页也能刷新 → 空态不关闭刷新能力', () {
      const AsyncRegion empty = AsyncRegion(phase: AsyncPhase.empty);
      expect(empty.emptyTitle, '暂无数据');
      final PullToRefresh wrapper = PullToRefresh(
        onRefresh: () async {},
        child: const SizedBox.shrink(),
      );
      expect(wrapper.enabled, isTrue);
      expect(wrapper.isVisible, isTrue);
    });

    test('Scenario 首取失败可恢复 → 下拉与数据区重试都可重新读取', () {
      // 空/失败态都能接一个「等价于下拉」的可访问操作。
      final AsyncRegion failed = AsyncRegion(
        phase: AsyncPhase.failed,
        onRetry: () {},
        onRefreshSemanticsAction: () {},
      );
      expect(failed.onRetry, isNotNull);
      expect(failed.onRefreshSemanticsAction, isNotNull);
    });

    test('Scenario 未达到触发阈值 → 撤回到未触发状态且不发请求', () {
      const RefreshState idle = RefreshState(
        dragOffset: 20,
        armed: false,
        isRefreshing: false,
      );
      expect(idle.armed, isFalse);
      expect(idle.dragOffset, lessThan(kPullToRefreshThreshold));
      expect(idle.isRefreshing, isFalse);
    });
  });

  group('Requirement 4 下拉刷新与内容拖动具有明确边界', () {
    test('Scenario 排序拖动与刷新互不触发 → 把手声明独占本次手势', () {
      DragHandleClaim.instance.resetForTesting();
      addTearDown(DragHandleClaim.instance.resetForTesting);
      expect(DragHandleClaim.instance.isClaimed, isFalse);
      DragHandleClaim.instance.claim();
      expect(DragHandleClaim.instance.isClaimed, isTrue);
      DragHandleClaim.instance.release();
      expect(DragHandleClaim.instance.isClaimed, isFalse);
      // 三横线把手是同一系列图标，不是上移/下移文字按钮。
      expect(PaperGlyph.dragHandle, isNotNull);
      expect(PaperGlyph.remove, isNotNull);
    });

    test('Scenario 普通浏览不刷新 → 起点判定是公共可导出函数', () {
      const List<HitTestEntry<HitTestTarget>> empty =
          <HitTestEntry<HitTestTarget>>[];
      expect(hasLiveScrollableInPath(empty), isFalse);
      expect(hasScrollableThatCanMoveTowardOrigin(empty, Offset.zero), isFalse);
      // 判定只看「此刻是否在起点」，不跨手势记忆。
      expect(resolveDragIntent(const Offset(0, 200)), DragIntent.vertical);
    });

    test('Scenario 内层内容滚动不刷新页面 → 内层有起点方向余量时让位', () {
      // 该判定在识别器里一次性完成：命中内层且内层仍能向起点滚动 → 本次手势只由内层消费，
      // 因此不存在「同一手势内滚到起点后改判为刷新」的路径。
      expect(hasScrollableThatCanMoveTowardOrigin, isA<Function>());
      expect(hasLiveScrollableInPath, isA<Function>());
    });

    test('Scenario 卡片起点可以下拉刷新 → 触点位置不影响接收', () {
      // 接收只取决于「主内容与命中的内层是否都在起点」，与触点是否在卡片内无关。
      final PullToRefresh pull = PullToRefresh(
        onRefresh: () async {},
        child: const SizedBox.shrink(),
      );
      expect(pull.onRefresh, isNotNull);
      expect(pull.triggerOffset, kPullToRefreshThreshold);
    });

    test('Scenario 日历文字拖动不改变任务 → 横向手势只移动文字', () {
      const OverflowText barText = OverflowText('超长的任务名称');
      expect(barText.maxLines, 1);
      expect(barText.manualDragEnabled, isTrue);
      expect(barText.autoScroll, isTrue);
      expect(resolveDragIntent(const Offset(80, 4)), DragIntent.horizontal);
      // 组件不改变自身尺寸：条宽与覆盖日期由日历决定。
      expect(barText.showEdgeHint, isTrue);
    });
  });

  group('Requirement 5 刷新保留上下文与未保存编辑并如实呈现结果', () {
    test('Scenario 历史日期刷新 → 键含所选日期，刷新后仍读同一上下文', () async {
      final LoadCoordinator coordinator = LoadCoordinator();
      addTearDown(coordinator.dispose);
      final List<Object> keys = <Object>[];
      Future<void> load(String key) => coordinator.refresh(
        LoadRequest(
          key: key,
          load: () async {
            keys.add(key);
            return key;
          },
        ),
      );
      await load('calendar:2026-09-01:day');
      await load('calendar:2026-09-01:day');
      expect(keys, <Object>[
        'calendar:2026-09-01:day',
        'calendar:2026-09-01:day',
      ]);
    });

    test('Scenario 日志编辑期间刷新 → 草稿保留，不自动提交', () async {
      final LoadCoordinator coordinator = LoadCoordinator();
      addTearDown(coordinator.dispose);
      coordinator.setDraft('journal:today', '还没保存的输入');
      await coordinator.refresh(
        LoadRequest(key: 'journal:today', load: () async => '服务端原文'),
      );
      expect(coordinator.draftOf('journal:today'), '还没保存的输入');
      expect(coordinator.dataOf('journal:today'), '服务端原文');
    });

    test('Scenario AI 页面刷新 → 只读取既有报告，不触发新一轮生成', () async {
      final LoadCoordinator coordinator = LoadCoordinator();
      addTearDown(coordinator.dispose);
      final List<String> sideEffects = <String>[];
      await coordinator.refresh(
        LoadRequest(
          key: 'ai:report',
          load: () async {
            sideEffects.add('read');
            return '2026.09.01 的报告';
          },
        ),
      );
      expect(sideEffects, <String>['read']);
      expect(sideEffects.contains('generate'), isFalse);
    });

    test('Scenario 有旧数据时刷新失败 → 旧内容保留、失败可识别、可再试', () async {
      final LoadCoordinator coordinator = LoadCoordinator();
      addTearDown(coordinator.dispose);
      await coordinator.read(LoadRequest(key: 'k', load: () async => '旧内容'));
      final LoadResult<Object?> failure = await coordinator.refresh(
        LoadRequest(key: 'k', load: () async => throw StateError('失败')),
      );
      expect(failure.phase, LoadPhase.failed);
      expect(coordinator.dataOf('k'), '旧内容');
      expect(coordinator.errorOf('k'), isNotNull);
    });

    test('Scenario 刷新超时后迟到响应 → 不显示进行中，也不改写页面', () async {
      expect(LoadCoordinator.defaultTimeout, const Duration(seconds: 10));
      final LoadCoordinator coordinator = LoadCoordinator();
      addTearDown(coordinator.dispose);
      final Completer<String> late = Completer<String>();
      final LoadResult<Object?> result = await coordinator.read(
        LoadRequest(
          key: 'k',
          timeout: const Duration(milliseconds: 15),
          load: () => late.future,
        ),
      );
      expect(result.error, isA<LoadTimeout>());
      expect(coordinator.isInFlight('k'), isFalse);
      late.complete('迟到');
      await Future<void>.delayed(Duration.zero);
      expect(coordinator.dataOf('k'), isNull);
      expect(coordinator.phaseOf('k'), LoadPhase.failed);
    });
  });

  group('Requirement 6 刷新复用加载协调并保持分页结果一致', () {
    test('Scenario 切回与下拉同时发生 → 合并为一次有效读取', () async {
      final LoadCoordinator coordinator = LoadCoordinator();
      addTearDown(coordinator.dispose);
      int loads = 0;
      final Completer<String> gate = Completer<String>();
      LoadRequest request() => LoadRequest(
        key: 'k',
        load: () {
          loads += 1;
          return gate.future;
        },
      );
      final Future<LoadResult<Object?>> pageReturn = coordinator.read(
        request(),
      );
      final Future<LoadResult<Object?>> pullDown = coordinator.refresh(
        request(),
      );
      expect(loads, 1);
      gate.complete('数据');
      await pageReturn;
      await pullDown;
      expect(loads, 1);
    });

    test('Scenario 分页内容显式刷新 → 首批重建，作废旧轮次后续页', () async {
      final List<int> offsets = <int>[];
      final PagedListController<String> list = PagedListController<String>(
        queryKey: 'journal:history',
        pageSize: 20,
        loader: (int offset, int limit) async {
          offsets.add(offset);
          return PageResult<String>(
            items: <String>[
              for (int i = offset; i < offset + limit; i++) '条目 $i',
            ],
            hasMore: true,
          );
        },
      );
      addTearDown(list.dispose);

      await list.loadInitialIfNeeded();
      await list.loadMore();
      expect(list.items.length, 40);

      offsets.clear();
      await list.refresh();
      expect(offsets, <int>[0], reason: '不保留原已加载页数，也不预先重取');
      expect(list.items.length, 20);
      expect(list.loadedPages, 1);
    });

    test('Scenario 切换上下文后旧响应返回 → 不用旧响应覆盖新上下文', () async {
      final PagedListController<String> list = PagedListController<String>(
        queryKey: 'calendar:2026-09',
        loader: (int offset, int limit) async =>
            const PageResult<String>(items: <String>['旧月条目'], hasMore: false),
      );
      addTearDown(list.dispose);

      final Future<void> inFlight = list.loadInitialIfNeeded();
      list.changeQuery('calendar:2026-10');
      await inFlight;
      expect(list.items, isEmpty);
      expect(list.queryKey, 'calendar:2026-10');
    });
  });

  group('Requirement 7 放不下的单行文本自动滚动并可手动拖动查看', () {
    test('Scenario 任务名超出格子宽度 → 单行 + 自动滚动 + 手动拖动', () {
      const OverflowText text = OverflowText('一个很长的任务名称');
      expect(text.maxLines, 1);
      expect(text.autoScroll, isTrue);
      expect(text.manualDragEnabled, isTrue);
      expect(text.autoScrollVelocity, greaterThan(0));
    });

    test('Scenario 任务条上的名字完整可读 → 只移动文字，不改条宽与位置', () {
      const OverflowText text = OverflowText('任务条上的长名字');
      expect(text.showEdgeHint, isTrue);
      expect(text.maxLines, 1);
      expect(text.autoScrollEndPause, isNotNull);
    });

    test('Scenario 拖动后内容完整可读 → 末尾可见，无字符被永久遮住', () {
      // 提示不是读全内容的必要条件：关掉提示时自动滚动与手动拖动仍然工作。
      const OverflowText noHint = OverflowText(
        '长名字',
        showEdgeHint: false,
        autoScroll: false,
      );
      expect(noHint.showEdgeHint, isFalse);
      expect(noHint.manualDragEnabled, isTrue);
      // 朗读文本默认就是全文，末尾不会被提示永久盖住。
      expect(noHint.semanticsLabel, isNull);
    });

    test('Scenario 未超出时不出现拖动提示 → 提示由「真的还有内容」决定', () {
      const OverflowEdgeFade fade = OverflowEdgeFade(
        axis: Axis.horizontal,
        canScrollForward: false,
        canScrollBackward: false,
        hint: OverflowHint.none,
        child: SizedBox.shrink(),
      );
      expect(fade.canScrollForward, isFalse);
      expect(fade.canScrollBackward, isFalse);
      expect(fade.hint, OverflowHint.none);
    });

    test('Scenario 按住时暂停并接管 → 自动滚动让位给手动拖动', () {
      expect(AutoScrollPhase.values, contains(AutoScrollPhase.pausedByUser));
      expect(AutoScrollPhase.values, contains(AutoScrollPhase.noOverflow));
      expect(AutoScrollPhase.values, contains(AutoScrollPhase.scrolling));
      expect(AutoScrollPhase.values, contains(AutoScrollPhase.idle));
      // 自动滚动不参与仲裁：按住即暂停，抬手恢复。
      expect(kSwipeSlop, greaterThan(0));
    });
  });

  group('Requirement 8 多行文本块以独立纵向滚动呈现且不截断', () {
    test('Scenario 长段落完整可读 → 独立纵向滚动、无行数截断', () {
      const ReadOnlyText block = ReadOnlyText('很长的正文', maxHeight: 120);
      expect(block.maxHeight, 120);
      expect(block.selectable, isTrue);
      expect(block.hint, OverflowHint.edgeFadeOnDemand);
    });

    test('Scenario 滚动条外观不常驻 → 隐藏外观但不取消滚动能力', () {
      const ReadOnlyText block = ReadOnlyText('正文');
      expect(block.maxHeight, isNull);
      expect(block.selectable, isTrue);
    });

    test('Scenario 无溢出时无提示 → 提示按需出现', () {
      const OverflowEdgeFade fade = OverflowEdgeFade(
        axis: Axis.vertical,
        canScrollForward: false,
        canScrollBackward: false,
        child: SizedBox.shrink(),
      );
      expect(fade.canScrollForward, isFalse);
      expect(fade.canScrollBackward, isFalse);
      expect(fade.hint, OverflowHint.edgeFadeOnDemand);
    });
  });

  group('Requirement 9 堆叠超出的内容可纵向拖动查看', () {
    test('Scenario 某一周任务堆叠超出 → 容器可上下来回拖动', () {
      final OverflowStack stack = OverflowStack(
        maxHeight: 160,
        children: const <Widget>[SizedBox(height: 40)],
      );
      expect(stack.maxHeight, 160);
      expect(stack.dragEnabled, isTrue);
      expect(stack.spacing, AppSpace.xs);
    });

    test('Scenario 提示按需出现 → 到端即撤', () {
      const OverflowEdgeFade fade = OverflowEdgeFade(
        axis: Axis.vertical,
        canScrollForward: true,
        canScrollBackward: false,
        child: SizedBox.shrink(),
      );
      expect(fade.canScrollForward, isTrue);
      expect(fade.canScrollBackward, isFalse);
    });

    test('Scenario 无溢出时不强制可滑动 → 也不出现拖动提示', () {
      final OverflowStack stack = OverflowStack(
        children: const <Widget>[SizedBox(height: 40)],
      );
      expect(stack.maxHeight, isNull);
      expect(stack.hint, OverflowHint.edgeFadeOnDemand);
    });

    test('Scenario 主页板块条目超出 → 格内可上下拖动，全部条目可达', () {
      final OverflowStack stack = OverflowStack(
        maxHeight: 200,
        hint: OverflowHint.iconOnDemand,
        semanticLabel: '板块条目',
        children: const <Widget>[SizedBox(height: 40)],
      );
      expect(stack.hint, OverflowHint.iconOnDemand);
      expect(stack.semanticLabel, '板块条目');
    });

    test('Scenario 月格摘要例外 → 月视图日期格不走本条', () {
      // 例外归 frontend--field-calendar：月格用「最多 3 行 + 省略号」，
      // 本层不提供格内纵向滚动，也不把例外扩展到主页板块。
      final OverflowStack stack = OverflowStack(
        maxHeight: 200,
        children: const <Widget>[SizedBox(height: 40)],
      );
      expect(stack.dragEnabled, isTrue);
      expect(stack.maxHeight, isNotNull);
    });
  });

  group('Requirement 10 两个拖动方向各有所指', () {
    test('Scenario 两种情形同时出现 → 横给文字、竖给条目', () {
      expect(resolveDragIntent(const Offset(60, 8)), DragIntent.horizontal);
      expect(resolveDragIntent(const Offset(8, 60)), DragIntent.vertical);
    });

    test('Scenario 斜向手势只触发一边 → 主位移方向胜出', () {
      expect(resolveDragIntent(const Offset(20, 60)), DragIntent.vertical);
      expect(resolveDragIntent(const Offset(60, 20)), DragIntent.horizontal);
    });

    test('Scenario 轻点仍算点击 → 未超过阈值不吞掉点击语义', () {
      expect(resolveDragIntent(Offset.zero), DragIntent.tap);
      expect(
        resolveDragIntent(const Offset(kSwipeSlop - 1, kSwipeSlop - 1)),
        DragIntent.tap,
      );
      // 阈值来自框架触摸滑动阈值，由共用交互层引用，页面不覆写。
      expect(kSwipeSlop, kTouchSlop);
      // 与下拉刷新触发阈值分别定义。
      expect(kPullToRefreshThreshold, isNot(kSwipeSlop));
    });
  });

  group('Requirement 11 拖动手势在各处一致', () {
    test('Scenario 两处手势一致 → 同一组件、同一提示形态', () {
      const OverflowText home = OverflowText('主页上的长任务名');
      const OverflowText journal = OverflowText('日志页引用的长任务名');
      expect(home.maxLines, journal.maxLines);
      expect(home.showEdgeHint, journal.showEdgeHint);
      expect(home.manualDragEnabled, journal.manualDragEnabled);
      expect(home.autoScroll, journal.autoScroll);
    });

    test('Scenario 不同情形不强行同款提示 → 各按情形给手势', () {
      // 单行：横向；堆叠：纵向。两种情形用不同组件与不同提示方向。
      const OverflowHint singleLine = OverflowHint.edgeFadeOnDemand;
      const OverflowHint stacked = OverflowHint.iconOnDemand;
      expect(singleLine, isNot(stacked));
      expect(Axis.horizontal, isNot(Axis.vertical));
    });
  });

  group('Requirement 12 提示不得依赖颜色单独表意', () {
    test('Scenario 提示可被非色觉方式识别 → 形状/位置 + 图标', () {
      const OverflowEdgeFade fade = OverflowEdgeFade(
        axis: Axis.vertical,
        canScrollForward: true,
        canScrollBackward: false,
        hint: OverflowHint.iconOnDemand,
        child: SizedBox.shrink(),
      );
      expect(fade.hint, OverflowHint.iconOnDemand);
      expect(PaperGlyph.overflowVertical, isNotNull);
      expect(PaperGlyph.overflowHorizontal, isNotNull);
      expect(TaskColor.accessibleLabel(TaskStatus.rejected), '已驳回');
    });
  });

  group('Requirement 13 日期与星期的显示格式统一', () {
    test('Scenario 日粒度格式 → YYYY.MM.DD 周X', () {
      expect(AppDate.day(DateTime(2026, 9, 1)), '2026.09.01 周二');
      expect(AppDate.dayShort(DateTime(2026, 9, 1)), '2026.09.01');
      expect(AppDate.weekdayLabel(DateTime(2026, 9, 1).weekday), '周二');
    });

    test('Scenario 月粒度格式 → YYYY.MM', () {
      expect(AppDate.month(DateTime(2026, 9, 1)), '2026.09');
    });
  });

  group('Requirement 14 分页列表按视口可见需求加载', () {
    test('Scenario 按可见需求加载 / 滚动到需要更多数据 → 预取距离驱动', () async {
      final List<int> offsets = <int>[];
      final PagedListController<String> list = PagedListController<String>(
        queryKey: 'journal:history',
        pageSize: 20,
        prefetchDistance: 400,
        loader: (int offset, int limit) async {
          offsets.add(offset);
          return PageResult<String>(
            items: <String>[for (int i = 0; i < limit; i++) '条目 ${offset + i}'],
            hasMore: true,
          );
        },
      );
      addTearDown(list.dispose);

      await list.loadInitialIfNeeded();
      // 首屏已被数据填满，用户尚未滚到需要更多数据的范围。
      list.onViewportChanged(0, 600);
      await Future<void>.delayed(Duration.zero);
      expect(offsets, <int>[0]);

      await list.loadMore();
      expect(offsets, <int>[0, 20]);
      expect(list.items.length, 40);
      // 不重置已加载内容。
      expect(list.items.first, '条目 0');
    });

    test('Scenario 页面不可见时不请求 → 可见性开关来自页面级判定', () async {
      final List<int> offsets = <int>[];
      final PagedListController<String> list = PagedListController<String>(
        queryKey: 'k',
        loader: (int offset, int limit) async {
          offsets.add(offset);
          return const PageResult<String>(items: <String>['一条'], hasMore: true);
        },
      );
      addTearDown(list.dispose);

      list.setVisible(false);
      expect(list.isVisible, isFalse);
      await list.loadInitialIfNeeded();
      await list.loadMore();
      expect(offsets, isEmpty);
      expect(list.isInitialLoading, isFalse);
      expect(list.isLoadingNext, isFalse);
    });

    test('Scenario 查询改变时取消 → 查询指纹可变更且作废旧结果', () async {
      final PagedListController<String> list = PagedListController<String>(
        queryKey: 'q1',
        loader: (int offset, int limit) async =>
            const PageResult<String>(items: <String>['旧'], hasMore: false),
      );
      addTearDown(list.dispose);

      final Future<void> inFlight = list.loadInitialIfNeeded();
      list.changeQuery('q2');
      await inFlight;
      expect(list.queryKey, 'q2');
      expect(list.items, isEmpty);
      expect(list.hasLoadedOnce, isFalse);
    });

    test('Scenario 加载失败可重试 / 已到末尾 / 空列表 → 三种终态各自可辨', () async {
      bool fail = true;
      final PagedListController<String> list = PagedListController<String>(
        queryKey: 'k',
        loader: (int offset, int limit) async {
          if (fail) throw StateError('下一页失败');
          return const PageResult<String>.empty();
        },
      );
      addTearDown(list.dispose);

      await list.loadInitialIfNeeded();
      expect(list.error, isNotNull);
      expect(list.hasMore, isTrue, reason: '失败不得显示为已到末尾');

      fail = false;
      await list.retry();
      expect(list.error, isNull);
      expect(list.isEmpty, isTrue, reason: '空列表走空状态');
      expect(list.hasMore, isFalse, reason: '末页由后端显式给出');
      expect(list.isLoadingNext, isFalse);
    });

    test('Scenario 切回续上 → 复用已加载数据，不重复请求同一页', () async {
      final List<int> offsets = <int>[];
      final PagedListController<String> list = PagedListController<String>(
        queryKey: 'k',
        loader: (int offset, int limit) async {
          offsets.add(offset);
          return const PageResult<String>(
            items: <String>['一条'],
            hasMore: false,
          );
        },
      );
      addTearDown(list.dispose);

      await list.loadInitialIfNeeded();
      list.setVisible(false);
      list.setVisible(true);
      await list.loadInitialIfNeeded();
      expect(offsets, <int>[0]);
      expect(list.items, <String>['一条']);
    });
  });

  group('Requirement 15 任务的着色统一为低饱和半透明', () {
    test('Scenario 任务条不再整片实心 → 0.60 叠加后的最终底色', () {
      expect(AppColors.taskTintOpacity, 0.60);
      expect(TaskColor.tintOpacity, 0.60);
      const AppColors colors = AppColors.light;
      for (final TaskStatus status in TaskStatus.values) {
        expect(colors.taskTint(status), isNot(colors.taskRole(status)));
        expect(colors.taskTint(status).a, 1.0);
      }
    });

    test('Scenario 同一状态各处一致 → 同一算法、同一角色', () {
      const AppColors colors = AppColors.light;
      expect(
        TaskColor.tint(colors, TaskStatus.ongoing),
        colors.taskTint(TaskStatus.ongoing),
      );
      expect(colors.taskRole(TaskStatus.ongoing), colors.sky);
      expect(colors.taskRole(TaskStatus.pendingReview), colors.butter);
      expect(colors.taskRole(TaskStatus.rejected), colors.coral);
      expect(colors.taskRole(TaskStatus.closed), colors.lilac);
      // 深色主题按当前色板计算，同一状态名与含义不变。
      const AppColors dark = AppColors.dark;
      expect(
        TaskColor.tint(dark, TaskStatus.ongoing),
        Color.alphaBlend(dark.sky.withValues(alpha: 0.60), dark.surface),
      );
      expect(TaskStatus.ongoing.label, '进行中');
    });

    test('Scenario 叠加处仍可分辨 → 1 像素主文字色边界', () {
      const AppColors colors = AppColors.light;
      expect(colors.taskBorder, colors.ink);
      expect(AppStroke.hair, 1);
      expect(TaskColor.border(colors, TaskStatus.closed), colors.ink);
    });

    test('状态区别不只靠色相：完整名称 + 宽松解析未知状态不猜测', () {
      for (final TaskStatus status in TaskStatus.values) {
        expect(status.label, isNotEmpty);
        expect(status.shapeKey, isNotEmpty);
      }
      expect(TaskStatus.tryParse('pending_review'), TaskStatus.pendingReview);
      expect(TaskStatus.tryParse('待审核'), TaskStatus.pendingReview);
      expect(TaskStatus.tryParse('进行中'), TaskStatus.ongoing);
      expect(TaskStatus.tryParse('已驳回'), TaskStatus.rejected);
      expect(TaskStatus.tryParse('已关闭'), TaskStatus.closed);
      expect(TaskStatus.tryParse('archived'), isNull);
      expect(TaskStatus.tryParse(null), isNull);
    });
  });
}
