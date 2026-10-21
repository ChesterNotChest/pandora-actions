import 'dart:async';

import 'package:flutter/material.dart';

import 'paged_list.dart';
import 'paper_feedback.dart';

/// 直接接入视口判定的分页列表。
///
/// 只有滚动到「已加载数据的末尾附近」才请求下一页：
/// - 首屏填满而用户尚未滚动到需要更多数据的位置 → **不**发起下一页请求；
/// - 已到末页 → 不再请求，也不重复呈现加载中；
/// - 加载失败 → 底部给出失败与重试，已加载内容保持；
/// - 页面不可见（`isVisible == false`）→ 不请求、不呈现加载动画。
class PagedListView<T> extends StatefulWidget {
  const PagedListView({
    super.key,
    required this.controller,
    required this.itemBuilder,
    this.padding,
    this.separatorBuilder,
    this.emptyBuilder,
    this.footer,
    this.physics,
    this.isVisible = true,
    this.prefetchDistance,
    this.shrinkWrap = false,
    this.header,
  });

  final PagedListController<T> controller;

  final Widget Function(BuildContext context, T item, int index) itemBuilder;

  final EdgeInsetsGeometry? padding;
  final Widget Function(BuildContext context, int index)? separatorBuilder;
  final WidgetBuilder? emptyBuilder;

  /// 自定义底部；默认使用 [PaperListFooter]。
  final Widget? footer;

  final ScrollPhysics? physics;

  /// 页面可见性 —— 与 `frontend--field-navigation` 的可见性判定保持一致。
  final bool isVisible;

  /// 覆盖控制器的预取距离。
  final double? prefetchDistance;

  final bool shrinkWrap;
  final Widget? header;

  @override
  State<PagedListView<T>> createState() => _PagedListViewState<T>();
}

class _PagedListViewState<T> extends State<PagedListView<T>> {
  final ScrollController _scroll = ScrollController();

  /// 最近一次做过视口评估的滚动位置。
  ///
  /// 位置没变说明这次只是布局/尺寸变化引起的重复通知 —— 不再重复评估，
  /// 否则「追加一页 → 触发通知 → 又追加一页」会无限连锁。
  double? _lastEvaluatedPixels;

  double get _prefetch =>
      widget.prefetchDistance ?? widget.controller.prefetchDistance;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onControllerChanged);
    widget.controller.setVisible(widget.isVisible);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(widget.controller.loadInitialIfNeeded());
      _evaluateViewport();
    });
  }

  @override
  void didUpdateWidget(PagedListView<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onControllerChanged);
      widget.controller.addListener(_onControllerChanged);
      widget.controller.setVisible(widget.isVisible);
      _lastEvaluatedPixels = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        unawaited(widget.controller.loadInitialIfNeeded());
      });
    } else if (oldWidget.isVisible != widget.isVisible) {
      widget.controller.setVisible(widget.isVisible);
      if (widget.isVisible) {
        // 切回：从已加载状态继续，不从第一页重来。
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          unawaited(widget.controller.loadInitialIfNeeded());
          _evaluateViewport();
        });
      }
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChanged);
    _scroll.dispose();
    super.dispose();
  }

  void _onControllerChanged() {
    if (mounted) setState(() {});
  }

  /// 用户滚动（`ScrollNotification`）才视为「滚动到需要更多数据的范围」。
  bool _onScrollNotification(ScrollNotification notification) {
    if (notification.depth != 0) return false;
    // 追加一页后内容长度变化，覆盖结论作废，需要按新位置重判一次。
    _evaluateViewport(force: notification is ScrollEndNotification);
    return false;
  }

  /// 评估是否需要下一页。
  ///
  /// 两道闸门，缺一不可：
  /// 1. **未覆盖**：已加载数据还铺不满可见范围 → 补一页；铺满了就停
  ///    （首屏填满即停，不连锁追加）。
  /// 2. **用户滚动到末尾附近**：`remaining <= prefetchDistance` 才继续追加。
  ///
  /// 位置没变化、且已判定覆盖时直接返回 —— 这是「不无限连锁追加」的关键：
  /// 布局/尺寸变化引起的重复通知不会再触发加载。
  void _evaluateViewport({bool force = false}) {
    if (!mounted || !_scroll.hasClients) return;
    if (!widget.isVisible) return;

    final PagedListController<T> list = widget.controller;
    if (list.isBusy) return;

    final ScrollPosition position = _scroll.position;
    final double pixels = position.pixels;

    if (_lastEvaluatedPixels == pixels && list.viewportCovered && !force) {
      return;
    }
    _lastEvaluatedPixels = pixels;

    if (!list.hasMore) return;

    // 1) 覆盖判定：铺不满就补一页；铺得满就只记结论。
    final bool covered = list.onViewportChanged(
      pixels,
      position.viewportDimension,
    );
    if (!covered) {
      unawaited(list.loadMore());
      return;
    }

    // 2) 用户已滚到已加载末尾附近才继续追加。
    final double remaining =
        position.maxScrollExtent - pixels - position.viewportDimension;
    if (remaining <= _prefetch) {
      unawaited(list.loadMore());
    }
  }

  @override
  Widget build(BuildContext context) {
    final PagedListController<T> list = widget.controller;

    if (list.isInitialLoading && list.items.isEmpty) {
      return const AsyncRegion(
        phase: AsyncPhase.loading,
        loadingLabel: '正在读取列表',
      );
    }

    if (list.items.isEmpty) {
      if (list.error != null) {
        return AsyncRegion(
          phase: AsyncPhase.failed,
          errorMessage: list.error.toString(),
          onRetry: () => unawaited(list.retry()),
        );
      }
      if (list.hasLoadedOnce) {
        final Widget? empty = widget.emptyBuilder?.call(context);
        return AsyncRegion(phase: AsyncPhase.empty, emptyAction: empty);
      }
    }

    final int count = list.items.length;
    final bool needsFooter =
        list.isLoadingNext || list.error != null || !list.hasMore;

    final int headerOffset = widget.header == null ? 0 : 1;
    final int total = count + (needsFooter ? 1 : 0) + headerOffset;

    // 只看用户滚动通知：布局/尺寸变化（ScrollMetricsNotification）不再触发加载，
    // 否则「追加一页 → 布局变化 → 又追加一页」会无限连锁。
    return NotificationListener<ScrollNotification>(
      onNotification: _onScrollNotification,
      child: ListView.separated(
        controller: _scroll,
        padding: widget.padding,
        physics: widget.physics,
        shrinkWrap: widget.shrinkWrap,
        itemCount: total,
        separatorBuilder: (BuildContext context, int index) {
          if (index >= headerOffset + count - 1) return const SizedBox.shrink();
          return widget.separatorBuilder?.call(context, index) ??
              const SizedBox(height: 0);
        },
        itemBuilder: (BuildContext context, int index) {
          if (widget.header != null && index == 0) return widget.header!;
          final int itemIndex = index - headerOffset;
          if (itemIndex < count) {
            return widget.itemBuilder(
              context,
              list.items[itemIndex],
              itemIndex,
            );
          }
          return widget.footer ??
              PaperListFooter(
                isLoading: list.isLoadingNext,
                error: list.error,
                hasMore: list.hasMore,
                onRetry: () => unawaited(list.retry()),
              );
        },
      ),
    );
  }
}
