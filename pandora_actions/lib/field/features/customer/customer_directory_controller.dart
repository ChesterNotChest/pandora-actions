import 'dart:async';

import 'package:flutter/foundation.dart';

import 'customer_models.dart';
import 'customer_repository.dart';

/// Dedicated controller for the alphabet-grouped customer directory.
///
/// Rows are addressed by their global offset inside the filtered, ordered
/// directory. Pages are fetched on demand and validated before they can be
/// merged into the local cache.
final class CustomerDirectoryController extends ChangeNotifier {
  CustomerDirectoryController(this.repository, {this.isAccessDenied});

  final CustomerRepository repository;
  final bool Function(Object failure)? isAccessDenied;

  static const int pageSize = 20;
  static const String allKeys = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ#';

  bool _disposed = false;
  int _generation = 0;
  bool _hasSnapshot = false;
  bool _loadingInitial = false;
  bool _accessDenied = false;
  bool _recovering = false;
  bool _manualRefreshRequired = false;
  String _keyword = '';
  String? _keywordError;
  String? _customerType;
  String? get customerType => _customerType;
  List<CustomerDirectorySection> _sections = const [];
  int _total = 0;
  final Map<int, List<CustomerView>> _pages = <int, List<CustomerView>>{};
  final Map<int, Completer<bool>> _pageRequests = <int, Completer<bool>>{};
  final Map<int, Object> _pageFailures = <int, Object>{};
  int _nextJumpId = 0;
  int? _latestJumpId;
  Object? _error;
  int? _errorPage;
  String? _currentGroupKey;
  String? _anchorGroupKey;
  String? _pendingErrorJumpGroup;
  int? _pendingScrollOffset;
  int _pendingScrollSerial = 0;

  String get keyword => _keyword;
  String? get keywordError => _keywordError;
  List<CustomerDirectorySection> get sections => _sections;
  int get total => _total;
  bool get hasSnapshot => _hasSnapshot;
  bool get loadingInitial => _loadingInitial;
  bool get accessDenied => _accessDenied;
  bool get recovering => _recovering;
  bool get manualRefreshRequired => _manualRefreshRequired;
  Object? get error => _error;
  int? get errorPage => _errorPage;
  String? get currentGroupKey => _currentGroupKey;
  String? get anchorGroupKey => _anchorGroupKey;
  int? get pendingScrollOffset => _pendingScrollOffset;
  int get pendingScrollSerial => _pendingScrollSerial;
  bool get isBusy => _loadingInitial;

  bool isEnabled(String key) => sectionFor(key) != null;

  CustomerDirectorySection? sectionFor(String key) {
    for (final section in _sections) {
      if (section.key == key) return section;
    }
    return null;
  }

  bool isPageLoading(int page) => _pageRequests.containsKey(page);

  Set<int> get failedPages => Set<int>.unmodifiable(_pageFailures.keys);

  List<CustomerView>? pageItems(int page) => _pages[page];

  CustomerView? itemAt(int offset) {
    if (offset < 0 || offset >= _total) return null;
    final page = offset ~/ pageSize;
    final items = _pages[page];
    if (items == null) return null;
    final index = offset % pageSize;
    if (index < 0 || index >= items.length) return null;
    return items[index];
  }

  Future<void> loadInitial() {
    if (_disposed || _loadingInitial || _hasSnapshot) return Future.value();
    return _loadFirst(clearKeyword: false);
  }

  /// 切换客户类型筛选（null=全部，PERSONAL，ENTERPRISE），保留关键词。
  Future<void> selectCustomerType(String? type) async {
    if (_disposed || _customerType == type) return;
    _customerType = type;
    await _loadFirst(clearKeyword: false);
  }

  Future<void> search(String input) async {
    if (_disposed) return;
    final trimmed = input.trim();
    final validation = CustomerFieldLimits.validationError(
      trimmed,
      CustomerFieldLimits.keyword,
    );
    _keywordError = validation;
    if (validation != null) {
      notifyListeners();
      return;
    }
    _keyword = trimmed;
    await _loadFirst(clearKeyword: true);
  }

  /// Refresh the directory after a successful mutation, preferring [anchor].
  ///
  /// The previous keyword is preserved. Pages are discarded so stale rows can
  /// never be merged with the new snapshot.
  Future<void> refreshAfterChange({String? anchor}) => _loadFirst(
    clearKeyword: false,
    anchor: anchor,
    keepKeyword: true,
    preserveAnchor: anchor == null,
  );

  Future<void> manualRefresh() async {
    if (_disposed) return;
    _manualRefreshRequired = false;
    await _loadFirst(clearKeyword: false, preserveAnchor: true);
  }

  Future<void> _loadFirst({
    required bool clearKeyword,
    bool keepKeyword = true,
    String? anchor,
    bool preserveAnchor = false,
  }) async {
    if (_disposed) return;
    final String? targetAnchor =
        anchor ?? (preserveAnchor ? _anchorGroupKey : null);
    if (clearKeyword) {
      _keywordError = null;
    }
    if (!keepKeyword && clearKeyword) _keyword = '';
    _pendingErrorJumpGroup = null;
    _pendingScrollOffset = null;
    _error = null;
    _errorPage = null;
    _accessDenied = false;
    _manualRefreshRequired = false;
    _recovering = false;
    _pages.clear();
    _pageFailures.clear();
    _sections = const [];
    _total = 0;
    _hasSnapshot = false;
    _anchorGroupKey = targetAnchor;
    if (clearKeyword) _currentGroupKey = null;
    _bumpGeneration();
    _loadingInitial = true;
    notifyListeners();
    final generation = _generation;
    final ok = await _fetchPage(0, generation: generation, replace: true);
    if (_disposed || generation != _generation) return;
    _loadingInitial = false;
    if (!ok) {
      notifyListeners();
      return;
    }
    await _afterFirstPageLoaded(targetAnchor, generation);
  }

  Future<void> _afterFirstPageLoaded(
    String? targetAnchor,
    int generation,
  ) async {
    if (_sections.isEmpty) {
      _anchorGroupKey = null;
      _currentGroupKey = null;
      final jumpId = ++_nextJumpId;
      _latestJumpId = jumpId;
      _issueScroll(0);
      notifyListeners();
      return;
    }
    if (targetAnchor != null && sectionFor(targetAnchor) != null) {
      final section = sectionFor(targetAnchor)!;
      final jumpId = ++_nextJumpId;
      _latestJumpId = jumpId;
      _anchorGroupKey = section.key;
      _currentGroupKey = section.key;
      await _jumpToSection(section, generation, jumpId);
      return;
    }
    final first = _sections.first;
    final jumpId = ++_nextJumpId;
    _latestJumpId = jumpId;
    _anchorGroupKey = first.key;
    _currentGroupKey = first.key;
    _issueScroll(first.firstOffset);
    notifyListeners();
  }

  Future<void> retry() async {
    if (_disposed) return;
    final jumpKey = _pendingErrorJumpGroup;
    final page = _errorPage ?? 0;
    final hadSnapshot = _hasSnapshot;
    final generation = _generation;
    _error = null;
    _errorPage = null;
    _pendingErrorJumpGroup = null;
    notifyListeners();
    if (jumpKey != null) {
      final section = sectionFor(jumpKey);
      if (section != null) {
        final jumpId = ++_nextJumpId;
        _latestJumpId = jumpId;
        await _jumpToSection(section, generation, jumpId);
        if (_disposed || generation != _generation) return;
        _refreshFailureError();
        notifyListeners();
        return;
      }
    }
    final ok = await _fetchPage(page, generation: generation, replace: true);
    if (_disposed || generation != _generation) return;
    if (ok && page == 0 && !hadSnapshot) {
      await _afterFirstPageLoaded(_anchorGroupKey, generation);
      return;
    }
    _refreshFailureError();
    notifyListeners();
  }

  Future<void> jumpToGroup(String key) async {
    if (_disposed || _accessDenied || _manualRefreshRequired) return;
    final section = sectionFor(key);
    if (section == null || section.count <= 0) return;
    final jumpId = ++_nextJumpId;
    _latestJumpId = jumpId;
    _pendingErrorJumpGroup = null;
    _anchorGroupKey = key;
    _currentGroupKey = key;
    notifyListeners();
    await _jumpToSection(section, _generation, jumpId);
  }

  bool _isCurrentJump(int generation, int jumpId) =>
      !_disposed && generation == _generation && _latestJumpId == jumpId;

  Future<void> _jumpToSection(
    CustomerDirectorySection section,
    int generation,
    int jumpId,
  ) async {
    final page = section.firstOffset ~/ pageSize;
    if (_pages.containsKey(page)) {
      if (!_isCurrentJump(generation, jumpId)) return;
      final current = sectionFor(section.key);
      if (current == null) return;
      _pendingErrorJumpGroup = null;
      _issueScroll(current.firstOffset);
      notifyListeners();
      return;
    }
    final ok = await _fetchPage(page, generation: generation);
    if (!_isCurrentJump(generation, jumpId)) return;
    if (!ok) {
      if (_error != null && _errorPage == page && !_accessDenied) {
        _pendingErrorJumpGroup = section.key;
      }
      notifyListeners();
      return;
    }
    final current = sectionFor(section.key);
    if (current == null) return;
    _pendingErrorJumpGroup = null;
    _issueScroll(current.firstOffset);
    notifyListeners();
  }

  /// Request pages covering the currently visible global row range.
  void loadVisibleOffsets(int firstOffset, int lastOffset) {
    if (_disposed ||
        !_hasSnapshot ||
        _total == 0 ||
        _accessDenied ||
        _manualRefreshRequired) {
      return;
    }
    final start = firstOffset.clamp(0, _total - 1);
    final end = lastOffset.clamp(0, _total - 1);
    if (end < start) return;
    final firstPage = start ~/ pageSize;
    final lastPage = end ~/ pageSize;
    for (var page = firstPage; page <= lastPage; page++) {
      if (_pages.containsKey(page) ||
          _pageRequests.containsKey(page) ||
          _pageFailures.containsKey(page)) {
        continue;
      }
      unawaited(_loadBackgroundPage(page, _generation));
    }
  }

  Future<void> _loadBackgroundPage(int page, int generation) async {
    await _fetchPage(page, generation: generation);
    if (_disposed || generation != _generation) return;
    notifyListeners();
  }

  void updateVisibleOffset(int offset) {
    if (!_hasSnapshot || _sections.isEmpty || _accessDenied) return;
    if (offset < 0) return;
    CustomerDirectorySection? active;
    for (final section in _sections) {
      if (section.firstOffset <= offset) {
        active = section;
      } else {
        break;
      }
    }
    active ??= _sections.first;
    if (active.key != _currentGroupKey) {
      _currentGroupKey = active.key;
      if (!_recovering && !_manualRefreshRequired) {
        _anchorGroupKey = active.key;
      }
      notifyListeners();
    }
  }

  Future<bool> _fetchPage(
    int page, {
    required int generation,
    bool replace = false,
  }) async {
    if (_disposed || generation != _generation) return false;
    if (!replace && _pages.containsKey(page)) return true;
    final pending = _pageRequests[page];
    if (pending != null) {
      // Callers waiting on the same page must observe its real outcome instead
      // of assuming success and issuing a premature scroll.
      final shared = await pending.future;
      return !_disposed && generation == _generation && shared;
    }
    final completer = Completer<bool>();
    _pageRequests[page] = completer;
    var outcome = false;
    try {
      final result = await repository.listCustomerDirectory(
        keyword: _keyword,
        page: page,
        size: pageSize,
        customerType: _customerType,
      );
      if (_disposed || generation != _generation) return false;
      if (_conflicts(page, result)) {
        await _recoverFromConflict(_currentGroupKey ?? _anchorGroupKey);
        return false;
      }
      if (!_hasSnapshot) {
        _sections = List.unmodifiable(result.sections);
        _total = result.result.total;
        _hasSnapshot = true;
      }
      _pages[page] = List.unmodifiable(result.result.items);
      _pageFailures.remove(page);
      _refreshFailureError();
      outcome = true;
      return true;
    } catch (failure) {
      if (_disposed || generation != _generation) return false;
      _handleFailure(failure, page);
      return false;
    } finally {
      if (identical(_pageRequests[page], completer)) {
        _pageRequests.remove(page);
      }
      if (!completer.isCompleted) {
        completer.complete(
          _disposed || generation != _generation ? false : outcome,
        );
      }
    }
  }

  bool _conflicts(int page, CustomerDirectoryPage result) {
    if (result.result.page != page) return true;
    if (_hasSnapshot) {
      if (result.result.total != _total) return true;
      if (!_sameSections(_sections, result.sections)) return true;
    }
    final ids = <int>{};
    for (final item in result.result.items) {
      if (!ids.add(item.id)) return true;
    }
    for (final entry in _pages.entries) {
      if (entry.key == page) continue;
      for (final existing in entry.value) {
        if (ids.contains(existing.id)) return true;
      }
    }
    return false;
  }

  static bool _sameSections(
    List<CustomerDirectorySection> a,
    List<CustomerDirectorySection> b,
  ) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].key != b[i].key ||
          a[i].count != b[i].count ||
          a[i].firstOffset != b[i].firstOffset) {
        return false;
      }
    }
    return true;
  }

  Future<void> _recoverFromConflict(String? anchor) async {
    if (_disposed) return;
    if (_recovering) {
      _bumpGeneration();
      _pages.clear();
      _pageFailures.clear();
      _sections = const [];
      _total = 0;
      _hasSnapshot = false;
      _loadingInitial = false;
      _recovering = false;
      _manualRefreshRequired = true;
      _error = null;
      _errorPage = null;
      _pendingErrorJumpGroup = null;
      _pendingScrollOffset = null;
      _currentGroupKey = null;
      notifyListeners();
      return;
    }
    _recovering = true;
    _anchorGroupKey = anchor;
    _pendingErrorJumpGroup = null;
    _pendingScrollOffset = null;
    _error = null;
    _errorPage = null;
    _pages.clear();
    _pageFailures.clear();
    _sections = const [];
    _total = 0;
    _hasSnapshot = false;
    _manualRefreshRequired = false;
    _bumpGeneration();
    _loadingInitial = true;
    notifyListeners();
    final generation = _generation;
    final ok = await _fetchPage(0, generation: generation, replace: true);
    if (_disposed || generation != _generation) return;
    _loadingInitial = false;
    if (!ok) {
      _recovering = false;
      notifyListeners();
      return;
    }
    await _afterFirstPageLoaded(anchor, generation);
    if (!_disposed && generation == _generation) {
      _recovering = false;
      notifyListeners();
    }
  }

  void _handleFailure(Object failure, int page) {
    _loadingInitial = false;
    _recovering = false;
    if (isAccessDenied?.call(failure) == true) {
      _bumpGeneration();
      _pages.clear();
      _pageFailures.clear();
      _sections = const [];
      _total = 0;
      _hasSnapshot = false;
      _accessDenied = true;
      _error = failure;
      _errorPage = null;
      _manualRefreshRequired = false;
      _pendingErrorJumpGroup = null;
      _pendingScrollOffset = null;
      _currentGroupKey = null;
      _anchorGroupKey = null;
      _customerType = null;
      notifyListeners();
      return;
    }
    _pageFailures[page] = failure;
    _error = failure;
    _errorPage = page;
    notifyListeners();
  }

  /// Keep the visible error bound to a page that is still failed. Retries
  /// clear [error] before requesting the target, so other failed pages must
  /// become actionable again instead of silently staying blank.
  void _refreshFailureError() {
    if (_pageFailures.isEmpty) {
      _error = null;
      _errorPage = null;
      return;
    }
    if (_errorPage == null || !_pageFailures.containsKey(_errorPage)) {
      _errorPage = _pageFailures.keys.first;
    }
    _error = _pageFailures[_errorPage];
  }

  void clearForSession() {
    if (_disposed) return;
    _bumpGeneration();
    _pages.clear();
    _pageFailures.clear();
    _sections = const [];
    _total = 0;
    _hasSnapshot = false;
    _loadingInitial = false;
    _accessDenied = false;
    _recovering = false;
    _manualRefreshRequired = false;
    _keyword = '';
    _keywordError = null;
    _customerType = null;
    _error = null;
    _errorPage = null;
    _currentGroupKey = null;
    _anchorGroupKey = null;
    _pendingErrorJumpGroup = null;
    _pendingScrollOffset = null;
    _pendingScrollSerial++;
    notifyListeners();
  }

  void _issueScroll(int offset) {
    _pendingScrollOffset = offset;
    _pendingScrollSerial++;
  }

  void _bumpGeneration() {
    _generation++;
    for (final pending in _pageRequests.values) {
      if (!pending.isCompleted) pending.complete(false);
    }
    _pageRequests.clear();
  }

  @override
  void dispose() {
    _disposed = true;
    _bumpGeneration();
    super.dispose();
  }
}
