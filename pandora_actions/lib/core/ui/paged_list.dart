import 'dart:async';

import 'package:flutter/foundation.dart';

/// 一页结果。
///
/// [hasMore] 由后端**显式**给出：末页不以条数猜，也不以「本次返回不足一页」推断。
@immutable
class PageResult<T> {
  const PageResult({required this.items, required this.hasMore, this.total});

  /// 空页。
  const PageResult.empty()
    : items = const <Never>[],
      hasMore = false,
      total = 0;

  final List<T> items;
  final bool hasMore;
  final int? total;
}

/// 读取一页：`offset` 为已加载条数，`limit` 为页大小。
typedef PageLoader<T> = Future<PageResult<T>> Function(int offset, int limit);

/// 分页列表控制器 —— 按**视口内可见数据的需求**加载下一页。
///
/// 契约（`frontend--design-language` 分页列表按视口可见需求加载）：
/// - 只有已加载数据不足以覆盖可见范围，或用户滚动到需要后续数据的范围时才请求下一页；
/// - 页面不在可见范围时**不**预取、**不**呈现加载态；
/// - 查询条件改变或页面在加载中离开可见范围 → 未完成的加载被取消/作废，结果不写入；
/// - 同一查询条件重新进入 → 复用已加载数据，不重复请求同一页；
/// - 下一页失败 → 呈现失败与重试入口，已加载内容保持，**不**显示为已到末尾；
/// - 已到末尾 → 不再请求，也不重复呈现加载中；
/// - 空列表 → 空状态，不呈现加载中，也不填充占位条目；
/// - 显式刷新 → 以当前查询首批重建，作废旧轮次后续页，不混合新旧分页。
class PagedListController<T> extends ChangeNotifier {
  PagedListController({
    required this._loader,
    required this._queryKey,
    this.pageSize = 20,
    this.prefetchDistance = 400,
  });

  final PageLoader<T> _loader;

  /// 查询条件指纹：变化即取消并重建。
  Object _queryKey;

  /// 页大小。
  final int pageSize;

  /// 距已加载末尾多少像素内才请求下一页（视口可见需求的一部分）。
  final double prefetchDistance;

  final List<T> _items = <T>[];
  bool _hasMore = true;
  bool _isLoadingNext = false;
  bool _isInitialLoading = false;
  bool _initialLoaded = false;
  Object? _error;
  bool _isVisible = true;
  int _loadedPages = 0;

  /// 世代号：每次刷新/查询变化 +1，旧世代的响应一律丢弃。
  int _epoch = 0;

  /// 是否还有下一页（`PageResult.hasMore` 显式给出，不以条数猜）。
  ///
  /// 已加载数据是否足以覆盖可见范围。
  ///
  /// 初始为 `false`（尚未判定）。只有「可见范围覆盖不了已加载数据」或
  /// 「用户滚到已加载末尾附近」时才继续加载 —— 首屏填满即停，不无限连锁追加。
  bool _viewportCovered = false;

  List<T> get items => List<T>.unmodifiable(_items);

  bool get hasMore => _hasMore;

  bool get isLoadingNext => _isLoadingNext;

  bool get isInitialLoading => _isInitialLoading;

  bool get isEmpty => _initialLoaded && _items.isEmpty;

  Object? get error => _error;

  bool get isVisible => _isVisible;

  int get loadedPages => _loadedPages;

  Object get queryKey => _queryKey;

  /// 是否已经成功取过首批（重新进入时据此复用，不重取）。
  bool get hasLoadedOnce => _initialLoaded;

  /// 页面可见性。不可见时取消在途加载，且不发新请求。
  void setVisible(bool visible) {
    if (_isVisible == visible) return;
    _isVisible = visible;
    if (!visible) {
      // 未完成的加载作废，其结果不写入当前列表。
      _epoch += 1;
      if (_isLoadingNext || _isInitialLoading) {
        _isLoadingNext = false;
        _isInitialLoading = false;
      }
    }
    notifyListeners();
  }

  /// 首屏仅一次：已加载过就复用，不重复请求同一页。
  Future<void> loadInitialIfNeeded() async {
    if (_initialLoaded || _isInitialLoading || _isLoadingNext) return;
    if (!_isVisible) return;
    await _loadPage(initial: true);
  }

  /// 视口需求驱动；返回是否已经覆盖住可见范围。
  ///
  /// 覆盖 = 已加载条目的估算总高 ≥ 当前滚动位置 + 视口高度。
  /// 调用方据此决定「首屏还没铺满就再补一页」还是「等用户滚到末尾附近再追加」。
  bool onViewportChanged(double scrolledPixels, double viewportExtent) {
    final double loadedExtent = _items.length * _estimatedItemExtent;
    _viewportCovered = loadedExtent - scrolledPixels > viewportExtent;
    return _viewportCovered;
  }

  /// 当前是否已判定「已加载数据覆盖得住可见范围」。
  bool get viewportCovered => _viewportCovered;

  /// 估算的单条高度；仅用于「已加载数据是否覆盖可见范围」的初判，
  /// 真正的追加判定在 [PagedListView] 里以真实滚动位置完成。
  double get estimatedItemExtent => _estimatedItemExtent;
  static const double _estimatedItemExtent = 56;

  bool get _shouldLoadMore =>
      _isVisible && _hasMore && !_isLoadingNext && !_isInitialLoading;

  /// 是否已有在途请求（首屏或下一页）。
  bool get isBusy => _isLoadingNext || _isInitialLoading;

  /// 直接请求下一页（滚动到需要更多数据、或测试直接调用）。
  Future<void> loadMore() async {
    if (!_shouldLoadMore) return;
    if (!_initialLoaded) {
      await _loadPage(initial: true);
      return;
    }
    await _loadPage(initial: false);
  }

  /// 失败重试：保留已加载内容。
  Future<void> retry() async {
    if (_isLoadingNext || _isInitialLoading) return;
    if (!_isVisible) return;
    _error = null;
    notifyListeners();
    await _loadPage(initial: !_initialLoaded);
  }

  /// 显式刷新：首批重建，作废旧轮次后续页。
  ///
  /// 不保留原已加载页数，也不预先重取那些页面 —— 仅按视口可见需求继续加载；
  /// 不把新首批拼接到旧分页，也不一次拉取全部历史。
  ///
  /// 若已有在途请求（首屏或下一页），先**等它结束**再重启：
  /// 否则旧轮次的响应会与新一轮交错，出现「旧页混进新分页」。
  Future<void> refresh() async {
    if (!_isVisible) return;
    if (isBusy) {
      // 等在途请求落地（其结果会因世代递增被丢弃），再开始新一轮。
      await _settleInFlight();
    }
    if (!_isVisible) return;
    _epoch += 1;
    _items.clear();
    _loadedPages = 0;
    _hasMore = true;
    _error = null;
    _initialLoaded = false;
    _isLoadingNext = false;
    _isInitialLoading = false;
    // 内容变了：覆盖判定作废，由列表在下一帧按真实视口重新评估。
    _viewportCovered = false;
    notifyListeners();
    await _loadPage(initial: true);
  }

  /// 等待在途请求结束（不取消它，只等它落地并让世代比较把它作废）。
  Future<void> _settleInFlight() async {
    int guard = 0;
    while (isBusy && guard < 1000) {
      guard += 1;
      await Future<void>.delayed(Duration.zero);
    }
  }

  /// 查询条件改变：取消在途加载并清空，等待重新加载。
  void changeQuery(Object queryKey) {
    if (_queryKey == queryKey) return;
    _queryKey = queryKey;
    _epoch += 1;
    _items.clear();
    _loadedPages = 0;
    _hasMore = true;
    _error = null;
    _initialLoaded = false;
    _isLoadingNext = false;
    _isInitialLoading = false;
    _viewportCovered = false;
    notifyListeners();
  }

  Future<void> _loadPage({required bool initial}) async {
    if (!_isVisible) return;
    final int epoch = _epoch;
    final int offset = initial ? 0 : _items.length;

    if (initial) {
      _isInitialLoading = true;
    } else {
      _isLoadingNext = true;
    }
    _error = null;
    notifyListeners();

    try {
      final PageResult<T> result = await _loader(offset, pageSize);
      if (epoch != _epoch) return; // 旧世代：不写入当前列表。

      if (initial) {
        _items
          ..clear()
          ..addAll(result.items);
      } else {
        _items.addAll(result.items);
      }
      _loadedPages += 1;
      // 末页由后端显式给出，不以条数猜。
      _hasMore = result.hasMore;
      _initialLoaded = true;
      // 内容变了：旧的覆盖结论作废，由列表按真实视口重新评估。
      _viewportCovered = false;
      _error = null;
    } catch (e) {
      if (epoch != _epoch) return;
      _error = e;
      // 失败不改变 hasMore：不显示为已到末尾。
    } finally {
      if (epoch == _epoch) {
        _isInitialLoading = false;
        _isLoadingNext = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _epoch += 1;
    super.dispose();
  }
}
