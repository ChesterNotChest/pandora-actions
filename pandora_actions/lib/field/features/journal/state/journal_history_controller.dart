import 'package:flutter/foundation.dart';

import 'package:pandora_actions/core/ui/paper_ui.dart';

import '../domain/journal_entry.dart';
import '../domain/journal_failure.dart';
import '../domain/journal_page.dart';
import '../domain/journal_repository.dart';

/// 历史列表的呈现阶段（页面据此选择加载 / 空 / 失败 / 权限 / 内容）。
enum JournalHistoryPhase {
  /// 正在读取首批。
  loading,

  /// 已有内容（可能同时还在加载下一页）。
  ready,

  /// 查询成功但没有历史日志。
  empty,

  /// 读取失败（保留已加载内容，由列表尾部提供重试）。
  failed,

  /// 没有查看权限。
  denied,
}

/// 历史列表查询指纹：同一指纹 = 同一查询条件 → 切回时复用已加载数据。
@immutable
class JournalHistoryQuery {
  const JournalHistoryQuery();

  @override
  bool operator ==(Object other) => other is JournalHistoryQuery;

  @override
  int get hashCode => 0;
}

const JournalHistoryQuery _historyQuery = JournalHistoryQuery();

/// 历史日志列表控制器。
///
/// 分页本身复用 `frontend--design-language` 的 `PagedListController`（页大小、
/// 视口判定、取消、复用、失败重试、显式刷新重建首批都由那一份实现定义），
/// 本类只做三件事：
/// * 把 [JournalRepository] 的历史摘要读取接到分页合同上；
/// * 把「页面是否可见」传达给分页控制器（不可见不请求、不呈现加载态）；
/// * 对页面暴露与规格一一对应的阶段与失败文字。
class JournalHistoryController extends ChangeNotifier {
  JournalHistoryController({required this.repository, this.pageSize = 20}) {
    _paged = PagedListController<JournalSummary>(
      loader: _loadPage,
      queryKey: _historyQuery,
      pageSize: pageSize,
    );
    _paged.addListener(_onPagedChanged);
  }

  /// 日志读写端口（与日志页、只读全文共享同一实例）。
  final JournalRepository repository;

  /// 页大小。
  final int pageSize;

  late final PagedListController<JournalSummary> _paged;

  bool _loadedOnce = false;
  bool _disposed = false;

  List<JournalSummary> get items => _paged.items;

  bool get hasMore => _paged.hasMore;

  bool get isLoadingNext => _paged.isLoadingNext;

  bool get isInitialLoading => _paged.isInitialLoading;

  bool get isEmpty => _paged.isEmpty;

  /// 是否已经成功读取过至少一页（用于区分「空结果」与「还没读过」）。
  bool get hasLoadedOnce => _loadedOnce;

  bool get isVisible => _paged.isVisible;

  int get loadedPages => _paged.loadedPages;

  /// 原始错误对象（`JournalFailure` 或未识别错误）。
  Object? get error => _paged.error;

  /// 失败说明文字（未识别的错误也不静默）。
  String? get failureMessage {
    final Object? failure = _paged.error;
    if (failure == null) return null;
    return journalErrorMessage(failure);
  }

  /// 页面呈现阶段。
  JournalHistoryPhase get phase {
    final Object? failure = _paged.error;
    if (failure != null && _paged.items.isEmpty) {
      if (failure is JournalFailure && failure.isPermissionDenied) {
        return JournalHistoryPhase.denied;
      }
      return JournalHistoryPhase.failed;
    }
    if (!_loadedOnce && failure == null) return JournalHistoryPhase.loading;
    if (_loadedOnce && _paged.items.isEmpty) return JournalHistoryPhase.empty;
    return JournalHistoryPhase.ready;
  }

  /// 页面可见性：不可见时不发起分页请求，也不呈现加载动画。
  void setVisible(bool visible) {
    if (_disposed) return;
    _paged.setVisible(visible);
  }

  /// 首屏读取（只在第一次真正读取；已加载则复用，不重复请求同一页）。
  Future<void> loadInitialIfNeeded() async {
    if (_disposed) return;
    await _paged.loadInitialIfNeeded();
  }

  /// 视口需求驱动：滚动到已加载末尾附近才加载下一页。
  void onViewportChanged(double scrolledPixels, double viewportExtent) {
    if (_disposed) return;
    _paged.onViewportChanged(scrolledPixels, viewportExtent);
  }

  /// 直接加载下一页（供列表尾部与测试调用；重入由分页实现去重）。
  Future<void> loadMore() async {
    if (_disposed) return;
    await _paged.loadMore();
  }

  /// 失败重试：保留已加载内容，不显示为已到末尾。
  Future<void> retry() async {
    if (_disposed) return;
    await _paged.retry();
  }

  /// 显式刷新：首批重建、作废旧后续页，不混合新旧分页。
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

  Future<PageResult<JournalSummary>> _loadPage(int offset, int limit) async {
    final JournalPage<JournalSummary> page = await repository
        .listJournalHistory(offset: offset, limit: limit);
    _loadedOnce = true;
    return PageResult<JournalSummary>(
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
