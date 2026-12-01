import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/time/business_time.dart';
import 'audit_models.dart';
import 'audit_repository.dart';

/// 系统日志页的读取阶段。
///
/// [empty] 只在成功且结果为空时出现；失败与无权限都不冒充空列表。
enum AuditPagePhase { idle, loading, ready, empty, failed, denied }

/// 系统日志页的应用层控制器（可测试，无 UI 依赖）。
///
/// 职责：
/// - 维护筛选草稿与已应用筛选，校验日期成对、顺序和最多 31 个业务日；
/// - 应用新筛选从第 0 页读取；翻页沿用同一筛选；
/// - 用请求代际丢弃迟到响应，旧查询不能覆盖当前筛选、页码与结果；
/// - 区分加载、成功空结果、失败与无权限，失败保留筛选并允许重试；
/// - 服务端 `last` 是末页唯一判据，不以条数猜测。
class AuditController extends ChangeNotifier {
  AuditController({
    required this.repository,
    BusinessTime? businessTime,
    DateTime Function()? clock,
    int pageSize = AuditQuery.defaultPageSize,
  }) : businessTime = businessTime ?? BusinessTime.fromEnvironment(),
       _clock = clock ?? DateTime.now,
       _pageSize = pageSize,
       assert(
         AuditQuery.pageSizeOptions.contains(pageSize),
         'pageSize 必须是 20/50/100',
       ) {
    final AuditFilters defaults = _defaultFilters();
    _draft = defaults;
    _applied = defaults;
  }

  static const int maxRangeDays = 31;
  static const int defaultRangeDays = 7;
  static const List<int> pageSizeOptions = AuditQuery.pageSizeOptions;

  final AdminAuditRepository repository;
  final BusinessTime businessTime;

  final DateTime Function() _clock;

  late AuditFilters _draft;
  late AuditFilters _applied;
  int _pageSize;
  List<AuditEntry> _items = const <AuditEntry>[];
  AuditPagePhase _phase = AuditPagePhase.idle;
  int _page = 0;
  int? _total;
  bool _last = false;
  bool _loading = false;
  AuditFailure? _failure;
  String? _startDateError;
  String? _endDateError;
  int _generation = 0;
  bool _disposed = false;

  // ---------------------------------------------------------------- 只读状态

  AuditFilters get draft => _draft;

  AuditFilters get applied => _applied;

  DateTime? get draftStart => _draft.start;

  DateTime? get draftEnd => _draft.end;

  String get draftKeyword => _draft.keyword;

  AuditAction? get draftAction => _draft.action;

  AuditTargetType? get draftTargetType => _draft.targetType;

  AuditResultFilter get draftResult => _draft.result;

  /// 当前页大小（20/50/100），重置筛选不会改变它。
  int get pageSize => _pageSize;

  List<AuditEntry> get items => _items;

  AuditPagePhase get phase => _phase;

  int get page => _page;

  int? get total => _total;

  bool get last => _last;

  bool get isLoading => _loading;

  AuditFailure? get failure => _failure;

  String? get startDateError => _startDateError;

  String? get endDateError => _endDateError;

  bool get isDenied => _phase == AuditPagePhase.denied;

  bool get isReady =>
      _phase == AuditPagePhase.ready || _phase == AuditPagePhase.empty;

  bool get isEmpty => _phase == AuditPagePhase.empty;

  bool get hasPreviousPage => _page > 0 && isReady && !_loading;

  bool get hasNextPage => !_last && isReady && !_loading;

  /// 最近七个业务日（当前业务日及此前六个）。
  AuditFilters get defaultFilters => _defaultFilters();

  /// 当前业务日历日（用于日期选择器上限）。
  DateTime get today => businessTime.today(_clock);

  // ------------------------------------------------------------------ 动作

  /// 首屏读取：只在还没有任何结论时发一次。
  Future<void> loadInitial() async {
    if (_disposed || _loading) return;
    if (_phase != AuditPagePhase.idle || _items.isNotEmpty) return;
    await _load(page: 0);
  }

  /// 应用当前草稿。校验失败时不发请求，就地保留错误。
  Future<bool> applyFilters() async {
    if (_disposed) return false;
    final AuditFilters? validated = _validated(_draft);
    if (validated == null) {
      _safeNotify();
      return false;
    }
    _draft = validated;
    _applied = validated;
    _page = 0;
    await _load(page: 0);
    return true;
  }

  /// 重置为最近七个业务日、空关键词、全部动作与目标，并从第 0 页读取。
  Future<void> resetFilters() async {
    if (_disposed) return;
    final AuditFilters defaults = _defaultFilters();
    _draft = defaults;
    _applied = defaults;
    _startDateError = null;
    _endDateError = null;
    _page = 0;
    await _load(page: 0);
  }

  /// 失败重试：沿用已应用筛选与当前页；无权限态不提供重试。
  Future<void> retry() async {
    if (_disposed || _phase == AuditPagePhase.denied) return;
    if (_phase != AuditPagePhase.failed) return;
    await _load(page: _page);
  }

  /// 下一页。加载中、末页或非就绪态都不发请求，避免重复请求同一页。
  Future<void> nextPage() async {
    if (_disposed || _loading || !isReady || _last) return;
    await _load(page: _page + 1);
  }

  /// 上一页。第 0 页、加载中或非就绪态都不发请求。
  Future<void> previousPage() async {
    if (_disposed || _loading || !isReady || _page <= 0) return;
    await _load(page: _page - 1);
  }

  void setStartDate(DateTime? date) {
    if (_disposed) return;
    _draft = AuditFilters(
      start: date == null ? null : _dateOnly(date),
      end: _draft.end,
      keyword: _draft.keyword,
      action: _draft.action,
      targetType: _draft.targetType,
      result: _draft.result,
    );
    _startDateError = null;
    _safeNotify();
  }

  void setEndDate(DateTime? date) {
    if (_disposed) return;
    _draft = AuditFilters(
      start: _draft.start,
      end: date == null ? null : _dateOnly(date),
      keyword: _draft.keyword,
      action: _draft.action,
      targetType: _draft.targetType,
      result: _draft.result,
    );
    _endDateError = null;
    _safeNotify();
  }

  void setKeyword(String value) {
    if (_disposed) return;
    _draft = AuditFilters(
      start: _draft.start,
      end: _draft.end,
      keyword: value,
      action: _draft.action,
      targetType: _draft.targetType,
      result: _draft.result,
    );
    _safeNotify();
  }

  void setAction(AuditAction? action) {
    if (_disposed) return;
    _draft = AuditFilters(
      start: _draft.start,
      end: _draft.end,
      keyword: _draft.keyword,
      action: action,
      targetType: _draft.targetType,
      result: _draft.result,
    );
    _safeNotify();
  }

  void setTargetType(AuditTargetType? targetType) {
    if (_disposed) return;
    _draft = AuditFilters(
      start: _draft.start,
      end: _draft.end,
      keyword: _draft.keyword,
      action: _draft.action,
      targetType: targetType,
      result: _draft.result,
    );
    _safeNotify();
  }

  void setResult(AuditResultFilter result) {
    if (_disposed) return;
    _draft = AuditFilters(
      start: _draft.start,
      end: _draft.end,
      keyword: _draft.keyword,
      action: _draft.action,
      targetType: _draft.targetType,
      result: result,
    );
    _safeNotify();
  }

  /// 切换页大小：保留已应用筛选，从第一页重新读取；重置筛选不会调用它。
  Future<void> setPageSize(int size) async {
    if (_disposed || !pageSizeOptions.contains(size) || size == _pageSize) {
      return;
    }
    _pageSize = size;
    _page = 0;
    await _load(page: 0);
  }

  int get totalPages => total == null
      ? 0
      : ((total! + pageSize - 1) ~/ pageSize).clamp(1, 2147483647);

  Future<bool> goToPage(int oneBased) async {
    if (_disposed ||
        _loading ||
        !isReady ||
        oneBased < 1 ||
        oneBased > totalPages) {
      return false;
    }
    if (oneBased - 1 != _page) {
      await _load(page: oneBased - 1);
    }
    return true;
  }

  Future<void> fitPageSize(int size) async {
    size = size.clamp(1, 100);
    if (_disposed) return;
    if (size == _pageSize) {
      if (_phase == AuditPagePhase.idle) await loadInitial();
      return;
    }
    final target = (_page * _pageSize) ~/ size;
    _pageSize = size;
    await _load(page: target);
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    super.dispose();
  }

  // ---------------------------------------------------------------- 内部实现

  AuditFilters _defaultFilters() {
    final DateTime end = businessTime.today(_clock);
    final DateTime start = DateTime.utc(end.year, end.month, end.day - 6);
    return AuditFilters(start: start, end: end);
  }

  /// 校验并规范化草稿；失败时写入字段错误并返回 null。
  AuditFilters? _validated(AuditFilters raw) {
    _startDateError = null;
    _endDateError = null;
    DateTime? start = raw.start;
    DateTime? end = raw.end;
    if (start == null && end == null) {
      final DateTime today = businessTime.today(_clock);
      end = today;
      start = DateTime.utc(today.year, today.month, today.day - 6);
    } else if (start == null) {
      _startDateError = '请选择开始日期';
      return null;
    } else if (end == null) {
      _endDateError = '请选择结束日期';
      return null;
    }
    start = _dateOnly(start);
    end = _dateOnly(end);
    if (end.isBefore(start)) {
      _endDateError = '结束日期不能早于开始日期';
      return null;
    }
    final int days = end.difference(start).inDays + 1;
    if (days > maxRangeDays) {
      _endDateError = '日期区间最多 $maxRangeDays 天';
      return null;
    }
    return AuditFilters(
      start: start,
      end: end,
      keyword: raw.normalizedKeyword,
      action: raw.action,
      targetType: raw.targetType,
      result: raw.result,
    );
  }

  Future<void> _load({required int page}) async {
    final int generation = ++_generation;
    _loading = true;
    _failure = null;
    _phase = AuditPagePhase.loading;
    _items = const <AuditEntry>[];
    _total = null;
    _last = false;
    _page = page;
    _safeNotify();

    try {
      final AuditPage result = await repository.fetch(
        AuditQuery(filters: _applied, page: page, size: _pageSize),
      );
      if (_disposed || generation != _generation) return;
      _items = List<AuditEntry>.unmodifiable(result.items);
      _page = result.page;
      _total = result.total;
      _last = result.last;
      _failure = null;
      _phase = result.items.isEmpty
          ? AuditPagePhase.empty
          : AuditPagePhase.ready;
    } on AuditFailure catch (failure) {
      if (_disposed || generation != _generation) return;
      _items = const <AuditEntry>[];
      _total = null;
      _last = false;
      _failure = failure;
      _phase = failure.kind.isDenied
          ? AuditPagePhase.denied
          : AuditPagePhase.failed;
    } on Object {
      if (_disposed || generation != _generation) return;
      _items = const <AuditEntry>[];
      _total = null;
      _last = false;
      _failure = const AuditFailure(AuditFailureKind.unknown);
      _phase = AuditPagePhase.failed;
    }
    _loading = false;
    _safeNotify();
  }

  static DateTime _dateOnly(DateTime value) =>
      DateTime.utc(value.year, value.month, value.day);

  void _safeNotify() {
    if (_disposed) return;
    notifyListeners();
  }
}
