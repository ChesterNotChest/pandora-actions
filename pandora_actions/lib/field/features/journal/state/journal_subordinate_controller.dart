import 'package:flutter/foundation.dart';

import 'package:pandora_actions/core/ui/paper_ui.dart';

import '../domain/journal_failure.dart';
import '../domain/journal_page.dart';
import '../domain/journal_repository.dart';
import '../domain/journal_subordinate.dart';

/// 下级日志列表的呈现阶段（页面据此选择加载 / 空 / 失败 / 权限 / 内容）。
enum JournalSubordinatePhase {
  /// 正在读取首批。
  loading,

  /// 已有内容（可能同时还在加载下一页）。
  ready,

  /// 查询成功但没有可查看的下级日志。
  empty,

  /// 读取失败（保留已加载内容，由列表尾部提供重试）。
  failed,

  /// 没有查看权限。
  denied,
}

/// 下级日志列表控制器。
///
/// 分页、可见性、取消与重试都复用 `PagedListController`（与历史列表同一份实现），
/// 这里只把 [JournalRepository.listSubordinateJournals] 接到分页合同上，并把
/// 「谁也没有可看的日志」与「读取失败」区分开：前者是空态，后者可重试。
class JournalSubordinateController extends ChangeNotifier {
  JournalSubordinateController({required this.repository, this.pageSize = 20}) {
    _paged = PagedListController<SubordinateJournalSummary>(
      loader: _loadPage,
      queryKey: _query,
      pageSize: pageSize,
    );
    _paged.addListener(_onPagedChanged);
  }

  ({String? creatorKeyword, DateTime? start, DateTime? end}) _query = (
    creatorKeyword: null,
    start: null,
    end: null,
  );

  Future<void> setFilters({
    String? creatorKeyword,
    DateTime? start,
    DateTime? end,
  }) async {
    if (_disposed) return;
    final clean = creatorKeyword?.trim();
    final next = (
      creatorKeyword: clean == null || clean.isEmpty ? null : clean,
      start: start,
      end: end,
    );
    if (next == _query) return refresh();
    _query = next;
    _loadedOnce = false;
    _paged.changeQuery(_query);
    await _paged.loadInitialIfNeeded();
  }

  /// 日志读写端口（与日志页、历史列表共享同一实例）。
  final JournalRepository repository;

  /// 页大小。
  final int pageSize;

  late final PagedListController<SubordinateJournalSummary> _paged;

  bool _loadedOnce = false;
  bool _disposed = false;

  List<SubordinateJournalSummary> get items => _paged.items;

  bool get hasMore => _paged.hasMore;

  bool get isLoadingNext => _paged.isLoadingNext;

  bool get isVisible => _paged.isVisible;

  /// 失败说明文字（未识别的错误也不静默）。
  String? get failureMessage {
    final Object? failure = _paged.error;
    if (failure == null) return null;
    return journalErrorMessage(failure);
  }

  /// 页面呈现阶段。
  JournalSubordinatePhase get phase {
    final Object? failure = _paged.error;
    if (failure != null && _paged.items.isEmpty) {
      if (failure is JournalFailure && failure.isPermissionDenied) {
        return JournalSubordinatePhase.denied;
      }
      return JournalSubordinatePhase.failed;
    }
    if (!_loadedOnce && failure == null) {
      return JournalSubordinatePhase.loading;
    }
    if (_loadedOnce && _paged.items.isEmpty) {
      return JournalSubordinatePhase.empty;
    }
    return JournalSubordinatePhase.ready;
  }

  /// 页面可见性：不可见时不发起分页请求，也不呈现加载动画。
  void setVisible(bool visible) {
    if (_disposed) return;
    _paged.setVisible(visible);
  }

  /// 首屏读取（只在第一次真正读取；已加载则复用）。
  Future<void> loadInitialIfNeeded() async {
    if (_disposed) return;
    await _paged.loadInitialIfNeeded();
  }

  /// 视口需求驱动：滚动到已加载末尾附近才加载下一页。
  void onViewportChanged(double scrolledPixels, double viewportExtent) {
    if (_disposed) return;
    _paged.onViewportChanged(scrolledPixels, viewportExtent);
  }

  /// 直接加载下一页（供列表尾部与测试调用）。
  Future<void> loadMore() async {
    if (_disposed) return;
    await _paged.loadMore();
  }

  /// 失败重试：保留已加载内容。
  Future<void> retry() async {
    if (_disposed) return;
    await _paged.retry();
  }

  /// 显式刷新：首批重建、作废旧后续页。
  Future<void> refresh() async {
    if (_disposed) return;
    await _paged.refresh();
  }

  @override
  void dispose() {
    _disposed = true;
    _paged.removeListener(_onPagedChanged);
    _paged.dispose();
    super.dispose();
  }

  Future<PageResult<SubordinateJournalSummary>> _loadPage(
    int offset,
    int limit,
  ) async {
    final query = _query;
    final JournalPage<SubordinateJournalSummary> page = await repository
        .listSubordinateJournals(
          offset: offset,
          limit: limit,
          creatorKeyword: query.creatorKeyword,
          start: query.start,
          end: query.end,
        );
    if (query == _query) _loadedOnce = true;
    return PageResult<SubordinateJournalSummary>(
      items: page.items,
      hasMore: page.hasMore,
      total: page.total,
    );
  }

  void _onPagedChanged() {
    if (_disposed) return;
    notifyListeners();
  }
}
