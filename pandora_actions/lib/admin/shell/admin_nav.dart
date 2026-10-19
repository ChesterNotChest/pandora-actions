import 'package:flutter/material.dart';

import 'admin_routes.dart';

/// 导航分组：每组对应一条业务闭环，而不是按页面类型罗列。
///
/// 需求方对分组的措辞是「按闭环来组织即可」，此处为实现取值：
/// 概览（登录后总览）→ 组织与人事（组织 → 人 → 岗位）→
/// 目标与任务（目标设定 → 任务执行）→ 系统与运行时（运行时信息）。
///
/// 分组名与条目名不重复：分组是闭环名，条目才是页面名
/// （例如分组「系统与运行时」下的条目是「系统信息」）。
enum AdminNavGroup {
  overview('概览'),
  organization('组织与人事'),
  operation('目标与任务'),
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
/// 六个条目固定为 首页 / 人员管理 / 组织架构 / 目标管理 / 任务管理 / 系统信息：
/// - 「目标管理」是目标管理页入口（含公司十大目标展示配置与目标池）；
/// - 「任务管理」只承载任务增删改查、筛选、状态与权限，不再包含公司十大任务配置；
/// - 归档目标页**不是**导航项，只由目标管理页进入；
/// - 导航可见性不承担授权：条目对所有已准入职位一致可见，
///   业务动作仍按 `backend--role-permission` 由服务端判定。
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

  static const AdminNavItem tasks = AdminNavItem(
    id: 'tasks',
    path: AdminRoutes.tasks,
    label: '任务管理',
    description: '任务增删改查、筛选、状态与权限',
    group: AdminNavGroup.operation,
    icon: Icons.assignment_outlined,
    matchesSubPaths: true,
  );

  static const AdminNavItem system = AdminNavItem(
    id: 'system',
    path: AdminRoutes.system,
    label: '系统信息',
    description: '运行平台、构建模式与渲染器',
    group: AdminNavGroup.system,
    icon: Icons.info_outline,
    matchesSubPaths: true,
  );

  /// 导航条目全集，顺序即展示顺序。
  static const List<AdminNavItem> items = <AdminNavItem>[
    home,
    personnel,
    organization,
    goals,
    tasks,
    system,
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
        AdminNavGroup.overview: <AdminNavItem>[home],
        AdminNavGroup.organization: <AdminNavItem>[personnel, organization],
        AdminNavGroup.operation: <AdminNavItem>[goals, tasks],
        AdminNavGroup.system: <AdminNavItem>[system],
      };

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
