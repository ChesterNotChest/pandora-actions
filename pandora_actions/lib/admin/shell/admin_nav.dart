import 'package:flutter/material.dart';

import 'admin_routes.dart';

/// 导航分组：每组对应一条业务闭环，而不是按页面类型罗列。
///
/// 需求方对分组的措辞是「按闭环来组织即可」，此处为实现取值：
/// 概览（登录后总览）→ 组织与人事（组织 → 人 → 岗位）→
/// 目标（目标设定与归档）→ 系统与运行时（运行时信息）。
///
/// 分组名与条目名不重复：分组是闭环名，条目才是页面名
/// 分组名称描述导航条目的业务领域。
enum AdminNavGroup {
  overview('概览'),
  organization('组织与人事'),
  operation('目标'),
  system('系统与运行时');

  const AdminNavGroup(this.label);

  /// 分组在导航中的展示名。
  final String label;
}

/// 一个管理端导航条目。
@immutable
class AdminNavItem {
  const AdminNavItem({
    required this.id,
    required this.path,
    required this.label,
    required this.description,
    required this.group,
    required this.icon,
    this.matchesSubPaths = false,
    this.requiresAdministrator = false,
  });

  /// 稳定标识，用于测试与 key。
  final String id;

  /// 应用内路径，不带部署前缀 `/admins`。
  final String path;

  /// 导航文字标签。重要导航始终显示文字，不以图标替代。
  final String label;

  /// 无障碍说明（也用于悬停提示语义）。
  final String description;

  final AdminNavGroup group;

  /// 同一系列的手绘轮廓图标（Material outlined）。
  final IconData icon;

  /// 是否把该路径下的子路由也算作选中（例如 /goals/archive 命中目标管理）。
  final bool matchesSubPaths;

  /// 是否只在管理员会话下展示。
  ///
  /// 这只控制导航入口可见性，**不代替授权**：非管理员直接访问路由时，页面
  /// 仍以服务端 `FORBIDDEN` 为准并呈现无权限态。创始人不是管理员，不能因
  /// 同为最高层级而自动获得本入口。
  final bool requiresAdministrator;

  /// 当前地址是否应高亮本条目。
  bool matches(String location) {
    if (location == path) return true;
    if (!matchesSubPaths) return false;
    return location.startsWith('$path/');
  }

  @override
  bool operator ==(Object other) =>
      other is AdminNavItem && other.id == id && other.path == path;

  @override
  int get hashCode => Object.hash(id, path);

  @override
  String toString() => 'AdminNavItem($id, $path, $label)';
}

/// 当前地址对应的导航上下文（用于导航高亮与子路由说明）。
@immutable
class AdminRouteContext {
  const AdminRouteContext({required this.navItem, this.subLabel});

  const AdminRouteContext.unmatched() : navItem = null, subLabel = null;

  /// 命中的导航条目；未命中为 null。
  final AdminNavItem? navItem;

  /// 子路由标签，例如归档目标页的「归档目标」。
  final String? subLabel;

  /// 可展示的上下文名。
  String get label => subLabel ?? navItem?.label ?? '';

  bool get isMatched => navItem != null;
}

/// 管理端导航注册表。
///
/// 条目为首页 / 人员管理 / 组织架构 / 目标管理 / 系统日志：
/// - 「目标管理」是目标管理页入口（含公司十大目标展示配置与目标池）；
/// - Web 不提供任务管理，导航与分组文案不得继续暗示任务闭环；
/// - 归档目标页**不是**导航项，只由目标管理页进入；
/// - “系统日志”只在管理员会话下展示；导航可见性不承担授权，业务动作仍由服务端判定。
class AdminNav {
  const AdminNav._();

  static const AdminNavItem home = AdminNavItem(
    id: 'home',
    path: AdminRoutes.home,
    label: '首页',
    description: '管理端首页与统计信息',
    group: AdminNavGroup.overview,
    icon: Icons.dashboard_outlined,
  );

  static const AdminNavItem customerImport = AdminNavItem(
    id: 'customer-import',
    path: AdminRoutes.customerImport,
    label: '客户导入',
    description: '从 Excel 预览并批量导入客户',
    group: AdminNavGroup.overview,
    icon: Icons.upload_file_outlined,
  );

  static const AdminNavItem personnel = AdminNavItem(
    id: 'personnel',
    path: AdminRoutes.personnel,
    label: '人员管理',
    description: '人员列表、增删与密码重置',
    group: AdminNavGroup.organization,
    icon: Icons.badge_outlined,
    matchesSubPaths: true,
  );

  static const AdminNavItem organization = AdminNavItem(
    id: 'organization',
    path: AdminRoutes.organization,
    label: '组织架构',
    description: '部门与团队的主从维护',
    group: AdminNavGroup.organization,
    icon: Icons.account_tree_outlined,
    matchesSubPaths: true,
  );

  static const AdminNavItem goals = AdminNavItem(
    id: 'goals',
    path: AdminRoutes.goals,
    label: '目标管理',
    description: '公司十大目标展示配置、目标池与归档目标',
    group: AdminNavGroup.operation,
    icon: Icons.flag_outlined,
    matchesSubPaths: true,
  );

  /// 系统日志：技术上是已提交业务写操作的操作审计，UI 名称为“系统日志”。
  ///
  /// 入口只对管理员展示；服务端 `mng:view:audt` 仍是唯一授权判据。
  static const AdminNavItem audit = AdminNavItem(
    id: 'audit',
    path: AdminRoutes.audit,
    label: '系统日志',
    description: '查看系统内已提交的业务操作记录',
    group: AdminNavGroup.system,
    icon: Icons.receipt_long_outlined,
    requiresAdministrator: true,
  );

  static const AdminNavItem taskHistory = AdminNavItem(
    id: 'task-history',
    path: AdminRoutes.taskHistory,
    label: '任务历史',
    description: '查看任务版本与恢复历史内容',
    group: AdminNavGroup.system,
    icon: Icons.history_outlined,
    requiresAdministrator: true,
  );

  /// 导航条目全集，顺序即展示顺序。
  static const List<AdminNavItem> items = <AdminNavItem>[
    home,
    customerImport,
    personnel,
    organization,
    goals,
    audit,
    taskHistory,
  ];

  /// 分组顺序。
  static const List<AdminNavGroup> groups = <AdminNavGroup>[
    AdminNavGroup.overview,
    AdminNavGroup.organization,
    AdminNavGroup.operation,
    AdminNavGroup.system,
  ];

  /// 分组到条目的映射（与 [items] 一致）。
  static const Map<AdminNavGroup, List<AdminNavItem>> groupedItems =
      <AdminNavGroup, List<AdminNavItem>>{
        AdminNavGroup.overview: <AdminNavItem>[home, customerImport],
        AdminNavGroup.organization: <AdminNavItem>[personnel, organization],
        AdminNavGroup.operation: <AdminNavItem>[goals],
        AdminNavGroup.system: <AdminNavItem>[audit, taskHistory],
      };

  /// 指定会话事实下可见的导航条目。
  ///
  /// 管理员判定只取既有会话职位事实，不把创始人或其它高层级职位自动当成
  /// 管理员，也不把导航可见性当成服务端授权。
  static List<AdminNavItem> visibleItems({required bool isAdministrator}) =>
      List<AdminNavItem>.unmodifiable(
        items.where(
          (AdminNavItem item) => !item.requiresAdministrator || isAdministrator,
        ),
      );

  /// 指定会话事实下按分组展示的导航条目。
  static Map<AdminNavGroup, List<AdminNavItem>> visibleGroupedItems({
    required bool isAdministrator,
  }) {
    return <AdminNavGroup, List<AdminNavItem>>{
      for (final AdminNavGroup group in groups)
        group: List<AdminNavItem>.unmodifiable(
          (groupedItems[group] ?? const <AdminNavItem>[]).where(
            (AdminNavItem item) =>
                !item.requiresAdministrator || isAdministrator,
          ),
        ),
    };
  }

  /// 当前地址应高亮的条目。
  static AdminNavItem? selectedFor(String location) {
    for (final item in items) {
      if (item.matches(location)) return item;
    }
    return null;
  }

  /// 当前地址的导航上下文（含子路由标签）。
  static AdminRouteContext contextFor(String location) {
    final item = selectedFor(location);
    if (item == null) return const AdminRouteContext.unmatched();
    return AdminRouteContext(
      navItem: item,
      subLabel: AdminRoutes.subRouteLabels[location],
    );
  }

  /// 该路径是否是导航条目路径。
  static bool isNavPath(String path) {
    for (final item in items) {
      if (item.path == path) return true;
    }
    return false;
  }
}
