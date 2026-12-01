import 'package:flutter/widgets.dart';

import 'personnel_models.dart';

/// Shared by the personnel route and its active page, including browser exits.
class PersonnelLeaveGuard {
  final routeObserver = RouteObserver<PageRoute<dynamic>>();
  Object? _owner;
  Future<bool> Function()? _confirm;
  PersonnelQuery? query;
  String? selectedUserId;

  bool owns(Object owner) => identical(_owner, owner);

  void clear() {
    query = null;
    selectedUserId = null;
  }

  void register(Object owner, Future<bool> Function() confirm) {
    _owner = owner;
    _confirm = confirm;
  }

  void unregister(Object owner) {
    if (identical(_owner, owner)) {
      _owner = null;
      _confirm = null;
    }
  }

  Future<bool> confirm() => _confirm?.call() ?? Future.value(true);
}

class PersonnelLeaveScope extends InheritedWidget {
  const PersonnelLeaveScope({
    super.key,
    required this.guard,
    required super.child,
  });
  final PersonnelLeaveGuard guard;

  static PersonnelLeaveGuard? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PersonnelLeaveScope>()?.guard;

  @override
  bool updateShouldNotify(PersonnelLeaveScope oldWidget) =>
      guard != oldWidget.guard;
}
