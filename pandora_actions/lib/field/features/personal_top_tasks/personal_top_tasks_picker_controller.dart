import 'package:flutter/foundation.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/personal_top_tasks/personal_top_tasks_models.dart';
import 'package:pandora_actions/field/features/personal_top_tasks/personal_top_tasks_repository.dart';
import 'package:pandora_actions/field/features/personal_top_tasks/personal_top_tasks_selection_rules.dart';

/// 任务选择列表的状态：候选分页 + 本次会话的勾选。
///
/// 两件事分开管：
///
/// * **候选分页**交给公共 [PagedListController]（按视口可见需求加载、失败重试、
///   显式刷新、同查询复用都在它里面），页面用 [PagedListView] 呈现它；
/// * **勾选**是本次会话的本地状态：进入时按当前名单预勾选，跨分页保留，
///   确认时统一回写草稿。十条上限只作用于勾选结果，不截断候选读取。
class PersonalTopTaskPickerController extends ChangeNotifier {
  /// 公开构造：命名参数注入端口与页大小。
  ///
  /// 同 `PersonalTopTasksController`：内部委托给私有定位构造，
  /// 私有字段用 initializing formals 赋值，避免 `prefer_initializing_formals`。
  factory PersonalTopTaskPickerController({
    required PersonalTopTasksRepository repository,
    int pageSize = 20,
  }) {
    return PersonalTopTaskPickerController._(repository, pageSize);
  }

  PersonalTopTaskPickerController._(this._repository, this._pageSize);

  static const String _queryKey = 'field.personal-top-tasks.candidates';

  final PersonalTopTasksRepository _repository;
  final int _pageSize;

  /// 本次会话的勾选顺序。既是「是否勾选」的唯一来源，也是确认时的顺序依据：
  /// 存续条目保持进入时的相对顺序，本次新勾选的按勾选先后追加。
  final List<String> _order = <String>[];

  /// 进入选择列表时的名单条目（用于预勾选与标题兜底）。
  final Map<String, PersonalTopTaskSummary> _baseline =
      <String, PersonalTopTaskSummary>{};

  PagedListController<PersonalTopTaskSummary>? _pagesInstance;
  String? _limitMessage;
  bool _isDisposed = false;

  /// 候选人分页控制器（公共契约；[PagedListView] 直接驱动它）。
  ///
  /// 首次访问时创建：只需要勾选逻辑的调用方（含单元测试）不会因此产生分页对象。
  PagedListController<PersonalTopTaskSummary> get pages =>
      _pagesInstance ??= _createPages();

  List<PersonalTopTaskSummary> get candidates => pages.items;

  bool get hasMore => pages.hasMore;

  bool get isLoadingNext => pages.isLoadingNext;

  bool get isInitialLoading => pages.isInitialLoading;

  bool get isCandidateListEmpty => pages.isEmpty;

  int get loadedPages => pages.loadedPages;

  /// 候选读取失败（首页失败或下一页失败），保留已加载内容。
  Object? get loadError => pages.error;

  /// 已勾选数量（含预勾选与跨分页勾选）。
  int get selectedCount => _order.length;

  bool get canSelectMore => _order.length < kPersonalTopTasksMaxCount;

  /// 第 11 条被拒绝时的明确文字；未发生时为 `null`。
  String? get limitMessage => _limitMessage;

  bool isSelected(String taskId) => _order.contains(taskId);

  PagedListController<PersonalTopTaskSummary> _createPages() {
    return PagedListController<PersonalTopTaskSummary>(
      loader: _loadPage,
      queryKey: _queryKey,
      pageSize: _pageSize,
    )..addListener(_onPagesChanged);
  }

  Future<PageResult<PersonalTopTaskSummary>> _loadPage(
    int offset,
    int limit,
  ) async {
    final PersonalTopTasksCandidatePage page = await _repository.readCandidates(
      offset: offset,
      limit: limit,
    );
    return PageResult<PersonalTopTaskSummary>(
      items: page.items,
      hasMore: page.hasMore,
      total: page.total,
    );
  }

  /// 进入选择列表：当前名单条目全部预先勾选。
  void beginSession(List<PersonalTopTaskSummary> current) {
    _order
      ..clear()
      ..addAll(<String>[
        for (final PersonalTopTaskSummary item in current) item.taskId,
      ]);
    _baseline
      ..clear()
      ..addEntries(<MapEntry<String, PersonalTopTaskSummary>>[
        for (final PersonalTopTaskSummary item in current)
          MapEntry<String, PersonalTopTaskSummary>(item.taskId, item),
      ]);
    _limitMessage = null;
    _notify();
  }

  /// 离开选择列表。
  ///
  /// 只结束本次勾选会话；已加载的候选继续保留，同一查询再次进入时复用，
  /// 不重复请求同一页（`design-language`「分页列表按视口可见需求加载：重新进入复用」）。
  void endSession() {
    _limitMessage = null;
    _notify();
  }

  /// 勾选 / 取消勾选。
  ///
  /// 已勾选时取消；未勾选时在未达上限前追加到本次选择顺序末尾。
  /// 已达十条再勾选：本次勾选**不生效**，并给出明确文字（不只变色）。
  void toggle(String taskId) {
    if (_order.remove(taskId)) {
      _limitMessage = null;
      _notify();
      return;
    }
    if (!canSelectMore) {
      _limitMessage = PersonalTopTasksSelectionRules.limitMessage(
        _titleOf(taskId),
      );
      _notify();
      return;
    }
    _order.add(taskId);
    _limitMessage = null;
    _notify();
  }

  /// 确认选择的结果：只产出草稿要用的条目，不写服务端、不宣称已保存。
  List<PersonalTopTaskSummary> buildConfirmedSelection() {
    final List<PersonalTopTaskSummary> result = <PersonalTopTaskSummary>[];
    for (final String taskId in _order) {
      final PersonalTopTaskSummary? summary = _summaryOf(taskId);
      if (summary != null) {
        result.add(summary);
      }
    }
    return List<PersonalTopTaskSummary>.unmodifiable(result);
  }

  /// 页面离开可见范围 / 选择列表收起：不预取、不呈现加载态。
  ///
  /// 分页对象尚未创建时不做任何事（列表挂载时由 [PagedListView] 自行声明可见性）。
  void setVisible(bool visible) => _pagesInstance?.setVisible(visible);

  String _titleOf(String taskId) => _summaryOf(taskId)?.title ?? taskId;

  PersonalTopTaskSummary? _summaryOf(String taskId) {
    final PersonalTopTaskSummary? fromBaseline = _baseline[taskId];
    if (fromBaseline != null) {
      return fromBaseline;
    }
    for (final PersonalTopTaskSummary item in pages.items) {
      if (item.taskId == taskId) {
        return item;
      }
    }
    return null;
  }

  void _onPagesChanged() => _notify();

  void _notify() {
    if (_isDisposed) {
      return;
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    final PagedListController<PersonalTopTaskSummary>? pages = _pagesInstance;
    if (pages != null) {
      pages.removeListener(_onPagesChanged);
      pages.dispose();
    }
    super.dispose();
  }
}
