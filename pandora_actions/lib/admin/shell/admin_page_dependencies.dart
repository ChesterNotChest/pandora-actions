import 'package:flutter/widgets.dart';

import '../features/customer_import/customer_import.dart';
import '../features/goal/goal_repository.dart';
import '../features/goal_archive/goal_archive_repository.dart';
import '../features/home/admin_home_repository.dart';
import '../features/audit/audit_repository.dart';
import '../features/organization/organization_repository.dart';
import '../features/personnel/employee_contract_repository.dart';
import '../features/personnel/personnel_repository.dart';
import '../features/task_history/task_history_repository.dart';
import 'admin_setup_gate.dart';

/// 管理端页面在运行时使用的真实应用层端口集合。
///
/// 由入口在 [RuntimeScope] 下创建一次，页面构建器只读地取用；没有该作用域
/// （独立 widget 测试或运行时未注入）时，页面保留各自的显式失败默认实现。
@immutable
class AdminPageDependencies {
  const AdminPageDependencies({
    required this.home,
    required this.organization,
    required this.personnel,
    required this.goals,
    required this.goalArchive,
    required this.audit,
    this.customerImport = const UnavailableCustomerImportGateway(),
    this.taskHistory = const UnavailableTaskHistoryRepository(),
    this.contracts = const UnavailableEmployeeContractRepository(),
    this.changeOwnPassword,
    this.setup,
  });

  final AdminHomeRepository home;
  final OrganizationRepository organization;
  final AdminPersonnelRepository personnel;
  final AdminGoalRepository goals;
  final GoalArchiveRepository goalArchive;
  final AdminAuditRepository audit;
  final CustomerImportGateway customerImport;
  final TaskHistoryRepository taskHistory;

  /// 员工劳动合同端口；未注入时页面保留显式失败默认实现。
  final EmployeeContractRepository contracts;
  final Future<void> Function(String currentPassword, String newPassword)?
  changeOwnPassword;
  final AdminSetupPort? setup;

  /// 释放由本对象拥有的运行时资源；测试替身默认无操作。
  void dispose() {
    audit.close();
  }
}

/// 把真实端口注入管理端组件树。
class AdminPageDependenciesScope extends InheritedWidget {
  const AdminPageDependenciesScope({
    super.key,
    required this.dependencies,
    required super.child,
  });

  final AdminPageDependencies dependencies;

  static AdminPageDependencies? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<AdminPageDependenciesScope>()
      ?.dependencies;

  @override
  bool updateShouldNotify(AdminPageDependenciesScope oldWidget) =>
      !identical(oldWidget.dependencies, dependencies);
}
