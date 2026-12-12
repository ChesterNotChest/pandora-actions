import 'package:flutter/foundation.dart';

import 'customer_list_controller.dart';
import 'customer_models.dart';
import 'customer_repository.dart';

/// Owns the customer view and all collections scoped to the current viewer.
final class CustomerDetailController extends ChangeNotifier {
  CustomerDetailController(this.repository, {required this.isAccessDenied});

  final CustomerRepository repository;
  final bool Function(Object) isAccessDenied;
  int _generation = 0;
  bool _disposed = false;
  int? customerId;
  CustomerView? view;
  CustomerInput? draft;
  Object? error;
  bool loading = false;
  bool saving = false;
  bool accessLost = false;
  bool _isFounder = false;

  bool get canManage => _isFounder && view != null && !accessLost;

  /// 当前 scope 代次：每次 [open]（含同一客户换账号）都会递增。
  ///
  /// 供弹窗/异步回调在写入前、返回后与刷新前以原始代次为准做迟到结果隔离。
  int get generation => _generation;

  bool _current(int generation) => !_disposed && generation == _generation;

  /// Invoke on route target or authenticated viewer changes.
  Future<void> open(int id, {required bool isFounder}) async {
    if (_disposed) return;
    final generation = ++_generation;
    customerId = id;
    _isFounder = isFounder;
    view = null;
    draft = null;
    error = null;
    accessLost = false;
    saving = false;
    loading = true;
    notifyListeners();
    try {
      final result = await repository.loadCustomer(id);
      if (_current(generation)) view = result;
    } catch (failure) {
      if (_current(generation)) handleFailure(failure);
    } finally {
      if (_current(generation)) {
        loading = false;
        notifyListeners();
      }
    }
  }

  void beginEdit() {
    final customer = view;
    if (!canManage || customer == null || saving) return;
    draft = (
      name: customer.name,
      customerType: customer.type,
      contactName: customer.contact?.value?.contactName,
      contactPhone: customer.contact?.value?.contactPhone,
      address: customer.address?.value,
      notes: customer.notes?.value,
      membershipExpiresOn: customer.membershipExpiresOn?.value,
      benefitsReturnedAmount: customer.benefitsReturnedAmount?.value,
      activityParticipationCount:
          customer.activityParticipationCount?.value ?? 0,
      noWinCount: customer.noWinCount?.value ?? 0,
    );
    notifyListeners();
  }

  void cancelEdit() {
    if (saving || _disposed) return;
    draft = null;
    error = null;
    notifyListeners();
  }

  Future<bool> save(CustomerInput input) async {
    final id = customerId;
    if (id == null || !canManage || draft == null || saving) return false;
    final generation = _generation;
    draft = input;
    saving = true;
    error = null;
    notifyListeners();
    try {
      final result = await repository.updateCustomer(id, input);
      if (!_current(generation)) return false;
      view = result;
      draft = null;
      return true;
    } catch (failure) {
      if (_current(generation)) handleFailure(failure);
      return false;
    } finally {
      if (_current(generation)) {
        saving = false;
        notifyListeners();
      }
    }
  }

  void handleFailure(Object failure) {
    if (_disposed) return;
    error = failure;
    if (isAccessDenied(failure)) {
      _generation++;
      accessLost = true;
      view = null;
      draft = null;
      loading = false;
      saving = false;
    }
    notifyListeners();
  }

  CustomerPagedController<T> collection<T>(
    Future<CustomerPage<T>> Function(int id, int page, int size) load, {
    CustomerPage<T>? initialPage,
  }) {
    final id = customerId!;
    final generation = _generation;
    return CustomerPagedController((_, page, size) async {
      try {
        final result = await load(id, page, size);
        if (!_current(generation)) throw StateError('Customer scope changed');
        return result;
      } catch (failure) {
        if (_current(generation) && isAccessDenied(failure)) {
          handleFailure(failure);
        }
        rethrow;
      }
    }, initialPage: initialPage);
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    super.dispose();
  }
}
