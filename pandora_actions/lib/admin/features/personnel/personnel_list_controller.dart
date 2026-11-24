import 'package:flutter/foundation.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import 'personnel_models.dart';
import 'personnel_repository.dart';

/// 人员列表控制器 —— 查询条件、分页、刷新与失败呈现的唯一协调点。
///
/// 分页复用 `core/ui` 的 [PagedListController]（同一套「按视口可见需求加载 /
/// 显式末页 / 过期响应作废」实现），本类只负责：
/// - 把页面查询条件（关键字 + 状态）作为 `queryKey` 交给分页协调；
/// - 把 repository 失败规范化为 [PersonnelFailure] 并区分为页面态（加载/空/失败/权限）；
/// - 提供写入动作的页面级权限事实（[canManageOthers]），服务端仍是最终授权方。
class PersonnelListController extends ChangeNotifier {
  PersonnelListController({
    required this.repository,
    required this.access,
    PersonnelQuery query = const PersonnelQuery(),
    this.pageSize = defaultPageSize,
  }) : _query = PersonnelQuery(
         keyword: query.normalizedKeyword,
         status: query.status,
       ) {
    if (!access.canView) {
      _failure = const PersonnelFailure(PersonnelFailureKind.forbidden);
    }
    _paged = PagedListController<Personnel>(
      loader: _loadPage,
      queryKey: _query,
      pageSize: pageSize,
    )..addListener(_onPagedChanged);
  }

  /// 默认每页条数。
  static const int defaultPageSize = 20;

  /// 注入的数据端口（只读字段）。
  final AdminPersonnelRepository repository;

  /// 页面级权限事实（只读字段；服务端授权不受其影响）。
  final PersonnelAccess access;

  PersonnelQuery _query;
  late final PagedListController<Personnel> _paged;

  PersonnelFailure? _failure;
  int? _total;
  bool _nextPageFailed = false;
  bool _disposed = false;

  /// 分页协调器 —— 供列表视图接入视口驱动加载。
  PagedListController<Personnel> get paged => _paged;

  /// 每页条数。
  final int pageSize;

  /// 当前查询条件。
  PersonnelQuery get query => _query;

  /// 是否允许新增 / 变更 / 停用他人记录。
  bool get canManageOthers => access.canManageOthers;

  List<Personnel>? _roots;
  PersonnelFailure? rootFailure;
  bool _rootLoading = false;
  List<Personnel> get rootPersonnel =>
      _roots ?? items.where((p) => p.isRoot).toList();
  Future<void> refreshRootPersonnel() async {
    final directory = repository;
    if (!access.canView ||
        directory is! PersonnelRootDirectoryRepository ||
        _rootLoading) {
      return;
    }
    _rootLoading = true;
    rootFailure = null;
    try {
      final result = await (directory as PersonnelRootDirectoryRepository)
          .loadRootPersonnel();
      if (!_disposed) {
        _roots = List.unmodifiable(
          result.where((p) => p.isRoot && !p.isDisabled),
        );
      }
    } on PersonnelFailure catch (failure) {
      if (!_disposed) {
        _roots = const [];
        rootFailure = failure;
      }
    } on Object {
      if (!_disposed) {
        _roots = const [];
        rootFailure = const PersonnelFailure(
          PersonnelFailureKind.internalError,
        );
      }
    } finally {
      _rootLoading = false;
      if (!_disposed) _notify();
    }
  }

  /// 已加载的人员（按服务端顺序）。
  List<Personnel> get items => _paged.items;

  /// 服务端给出的符合条件总数（未知时为 `null`，不猜测）。
  int? get total => _total;

  /// 是否还有下一页（末页由服务端显式给出）。
  bool get hasMore => _paged.hasMore;

  /// 是否正在加载下一页。
  bool get isLoadingNext => _paged.isLoadingNext;

  /// 首屏是否正在读取。
  bool get isFirstLoadInFlight =>
      _paged.isInitialLoading && _paged.items.isEmpty;

  /// 是否在已有内容上刷新。
  bool get isRefreshing => _paged.isInitialLoading && _paged.items.isNotEmpty;

  /// 最近一次失败（读取、刷新或下一页）。
  PersonnelFailure? get failure => _failure;

  /// 失败文字（统一文案，不枚举无权对象）。
  String? get errorMessage => _failure?.userMessage;

  /// 是否整页不可用（无内容可显示）。
  bool get hasBlockingFailure => _failure != null && items.isEmpty;

  /// 下一页失败的提示（由列表页脚呈现；刷新失败走整页失败态）。
  String? get nextPageErrorMessage =>
      _nextPageFailed ? _failure?.userMessage : null;

  /// 页面可见性：不可见时不请求、不呈现加载态。
  bool get isVisible => _paged.isVisible;

  /// 统一的异步呈现阶段。
  AsyncPhase get phase {
    if (!access.canView) return AsyncPhase.denied;
    final PersonnelFailure? failure = _failure;
    if (failure != null && items.isEmpty) {
      return failure.isDenied ? AsyncPhase.denied : AsyncPhase.failed;
    }
    if (items.isNotEmpty) return AsyncPhase.ready;
    if (_paged.hasLoadedOnce) return AsyncPhase.empty;
    return AsyncPhase.loading;
  }

  /// 首屏读取：已加载则复用，不重复请求。
  Future<void> loadInitialIfNeeded() async {
    if (!access.canView) return;
    await Future.wait([
      _guard(_paged.loadInitialIfNeeded),
      if (_roots == null) refreshRootPersonnel(),
    ]);
  }

  /// 失败重试：保留已加载内容。
  Future<void> retry() async {
    if (!access.canView) return;
    _failure = null;
    _nextPageFailed = false;
    _notify();
    await _guard(_paged.retry);
  }

  /// 显式刷新：首批重建、作废旧后续页，保留当前查询条件与未提交草稿。
  Future<void> refresh() async {
    if (!access.canView) return;
    _failure = null;
    _nextPageFailed = false;
    _notify();
    await Future.wait([_guard(_paged.refresh), refreshRootPersonnel()]);
  }

  /// 追加下一页；没有下一页或已在加载时不做任何事。
  Future<void> loadMore() async {
    if (!access.canView || !hasMore || isLoadingNext) return;
    await _guard(_paged.loadMore);
  }

  /// 视口需求驱动：只有可见范围接近已加载末尾时才请求下一页。
  void onViewportChanged(double scrolledPixels, double viewportExtent) {
    if (!access.canView) return;
    _paged.onViewportChanged(scrolledPixels, viewportExtent);
  }

  /// 页面可见性变化。
  void setVisible(bool visible) => _paged.setVisible(visible);

  /// 变更查询条件：指纹变化即取消旧请求并重建首批。
  Future<void> applyQuery(PersonnelQuery query) async {
    if (!access.canView) return;
    final PersonnelQuery next = PersonnelQuery(
      keyword: query.normalizedKeyword,
      status: query.status,
    );
    if (next == _query) return;
    _query = next;
    _total = null;
    _failure = null;
    _nextPageFailed = false;
    _paged.changeQuery(next);
    _notify();
    await loadInitialIfNeeded();
  }

  @override
  void dispose() {
    _disposed = true;
    _paged.removeListener(_onPagedChanged);
    _paged.dispose();
    super.dispose();
  }

  Future<PageResult<Personnel>> _loadPage(int offset, int limit) async {
    if (!access.canView) {
      throw const PersonnelFailure(PersonnelFailureKind.forbidden);
    }
    final PersonnelQuery queryAtCall = _query;
    try {
      final PersonnelSlice slice = await repository.listPersonnel(
        query: queryAtCall,
        offset: offset,
        limit: limit,
      );
      if (queryAtCall == _query) {
        _failure = null;
        _nextPageFailed = false;
        if (slice.total != null) _total = slice.total;
      }
      return PageResult<Personnel>(
        items: slice.items,
        hasMore: slice.hasMore,
        total: slice.total,
      );
    } on PersonnelFailure catch (failure) {
      if (queryAtCall == _query) {
        _failure = failure;
        _nextPageFailed = offset > 0;
      }
      rethrow;
    } on Object catch (_) {
      const PersonnelFailure failure = PersonnelFailure(
        PersonnelFailureKind.internalError,
      );
      if (queryAtCall == _query) {
        _failure = failure;
        _nextPageFailed = offset > 0;
      }
      throw failure;
    }
  }

  /// 读取失败不向 UI 抛未处理异常：失败已记录在 [_failure]。
  Future<void> _guard(Future<void> Function() action) async {
    try {
      await action();
    } on Object catch (_) {
      // 已由 _loadPage 规范化并记录。
    }
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  void _onPagedChanged() => _notify();
}
