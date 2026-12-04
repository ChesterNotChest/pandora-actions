import 'package:flutter/foundation.dart';

import 'customer_models.dart';
import 'customer_repository.dart';

/// One independently paged collection. Call [reset] on target/session changes.
final class CustomerPagedController<T> extends ChangeNotifier {
  CustomerPagedController(
    this.fetch, {
    CustomerPage<T>? initialPage,
    this.isAccessDenied,
  }) {
    _page = initialPage;
    if (initialPage != null) items = List.unmodifiable(initialPage.items);
  }

  final Future<CustomerPage<T>> Function(String keyword, int page, int size)
  fetch;
  final bool Function(Object)? isAccessDenied;
  static const pageSize = 20;
  int _generation = 0;
  bool _disposed = false;
  String keyword = '';
  List<T> items = const [];
  CustomerPage<T>? _page;
  Object? error;
  bool busy = false;
  String? keywordError;

  int get total => _page?.total ?? 0;
  bool get hasMore => _page?.hasMore ?? false;
  bool get hasLoadedPage => _page != null;

  Future<void> search(String input) async {
    if (_disposed) return;
    final trimmed = input.trim();
    keywordError = CustomerFieldLimits.validationError(
      trimmed,
      CustomerFieldLimits.keyword,
    );
    if (keywordError != null) {
      notifyListeners();
      return;
    }
    keyword = trimmed;
    reset();
    await loadNext();
  }

  /// Invalidate pending requests before changing the query scope.
  void reset() {
    if (_disposed) return;
    _generation++;
    busy = false;
    items = const [];
    _page = null;
    error = null;
    keywordError = null;
    notifyListeners();
  }

  Future<void> loadNext() async {
    if (_disposed || busy || (_page != null && !hasMore)) return;
    final generation = _generation;
    busy = true;
    error = null;
    notifyListeners();
    try {
      final result = await fetch(keyword, (_page?.page ?? -1) + 1, pageSize);
      if (_disposed || generation != _generation) return;
      items = List.unmodifiable([...items, ...result.items]);
      _page = result;
    } catch (failure) {
      if (_disposed || generation != _generation) return;
      error = failure;
      if (isAccessDenied?.call(failure) == true) {
        items = const [];
        _page = null;
      }
    } finally {
      if (!_disposed && generation == _generation) {
        busy = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

CustomerPagedController<CustomerView> customerListController(
  CustomerRepository repository, {
  bool Function(Object)? isAccessDenied,
}) => CustomerPagedController(
  (keyword, page, size) =>
      repository.listCustomers(keyword: keyword, page: page, size: size),
  isAccessDenied: isAccessDenied,
);
