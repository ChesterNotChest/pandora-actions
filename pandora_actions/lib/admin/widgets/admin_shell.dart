import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/session/session_scope.dart';

/// 管理端外壳：**左侧导航 + 右侧工作区**。
///
/// 见 openspec/specs/admin-console-shell 的「管理端采用左侧导航加右侧工作区」。
///
/// 导航**按业务闭环组织**，不按页面类型罗列 —— 同一份规格的「导航按业务闭环
/// 组织」把怎么分组留给实现，故这里的分组依据是本系统里「一件事从哪走到哪」：
///
/// - **概览**：先看全局。首页展示的统计是全公司的事实，不属于任何一条具体闭环。
/// - **组织建设**：把「人」编成「部门与团队」。闭环是 录入人员 → 创立部门并任命
///   负责人 → 在部门内建团队并任命负责人 → 加入成员。三步都在这一组里走完。
/// - **任务流转**：把「事」从创建推到关闭。闭环是 创建/派发 → 跟踪进度 → 标记完成
///   → 删除。
///
/// 团队与部门同组而不是各成一组，是因为二者本就同属一条闭环 —— 团队归属哪个
/// 部门由该团队负责人的所属部门推导，分开放反而看不出这条关系。
class AdminShell extends StatelessWidget {
  const AdminShell({super.key, required this.child});

  /// 当前路由对应的页面。
  final Widget child;

  /// 侧栏展开的最小宽度。再窄就把分组收成图标 —— 管理端主要跑在桌面浏览器，
  /// 但开发期在窄窗口里开一次也不至于没法用。
  static const double _expandedWidth = 820;

  static const double _sidebarWidth = 236;

  /// 导航的全部条目，按闭环分组。
  static const List<_NavGroup> _groups = <_NavGroup>[
    _NavGroup(
      label: '概览',
      items: <_NavItem>[
        _NavItem(
          path: '/',
          label: '首页',
          icon: Icons.dashboard_outlined,
          selectedIcon: Icons.dashboard,
        ),
      ],
    ),
    _NavGroup(
      label: '组织建设',
      items: <_NavItem>[
        _NavItem(
          path: '/users',
          label: '人员管理',
          icon: Icons.badge_outlined,
          selectedIcon: Icons.badge,
        ),
        _NavItem(
          path: '/org',
          label: '组织架构',
          icon: Icons.account_tree_outlined,
          selectedIcon: Icons.account_tree,
        ),
      ],
    ),
    _NavGroup(
      label: '任务流转',
      items: <_NavItem>[
        _NavItem(
          path: '/tasks',
          label: '任务管理',
          icon: Icons.task_alt_outlined,
          selectedIcon: Icons.task_alt,
        ),
      ],
    ),
  ];

  static Iterable<_NavItem> get _allItems =>
      _groups.expand((g) => g.items);

  /// 当前路径落在哪一条导航上。
  ///
  /// 取最长匹配而不是相等：将来出现 `/tasks/123` 这类详情路由时，导航仍应
  /// 停在「任务管理」上。
  static String _selectedPath(String location) {
    var best = '';
    for (final item in _allItems) {
      if (item.path == '/') continue;
      if (location == item.path || location.startsWith('${item.path}/')) {
        if (item.path.length > best.length) best = item.path;
      }
    }
    return best.isEmpty ? '/' : best;
  }

  @override
  Widget build(BuildContext context) {
    final location = GoRouterState.of(context).uri.path;
    final selected = _selectedPath(location);

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerLowest,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final expanded = constraints.maxWidth >= _expandedWidth;
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: expanded ? _sidebarWidth : 76,
                child: _Sidebar(selected: selected, expanded: expanded),
              ),
              VerticalDivider(
                width: 1,
                thickness: 1,
                color: Theme.of(context).colorScheme.outlineVariant,
              ),
              Expanded(child: child),
            ],
          );
        },
      ),
    );
  }
}

class _NavGroup {
  const _NavGroup({required this.label, required this.items});

  final String label;
  final List<_NavItem> items;
}

class _NavItem {
  const _NavItem({
    required this.path,
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });

  final String path;
  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

/// 左侧导航栏本体：顶部标识、中间分组、底部当前用户。
///
/// 高亮的判据是当前路由，不是页面自己持有的状态 —— 导航与路由不一致
/// （浏览器地址栏写着 /admins/users、侧栏却停在首页）是后台里最恼人的那种错。
class _Sidebar extends StatelessWidget {
  const _Sidebar({required this.selected, required this.expanded});

  final String selected;
  final bool expanded;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Container(
      color: scheme.surfaceContainerLow,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(expanded ? 20 : 0, 20, expanded ? 20 : 0, 12),
            child: expanded
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '潘多拉',
                        style: theme.textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w600),
                      ),
                      Text(
                        '管理后台',
                        style: theme.textTheme.bodySmall
                            ?.copyWith(color: scheme.outline),
                      ),
                    ],
                  )
                : Icon(Icons.workspaces, color: scheme.primary, size: 28),
          ),
          Divider(height: 1, color: scheme.outlineVariant),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: 12),
              children: [
                for (final group in AdminShell._groups) ...[
                  if (expanded)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 6),
                      child: Text(
                        group.label,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.outline,
                          letterSpacing: 1.2,
                        ),
                      ),
                    )
                  else
                    // 收成图标后放不下分组标题，用一条分隔线代之 —— 分组本身
                    // 仍在，只是没有文字可显示。
                    Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 20, vertical: 8),
                      child: Divider(height: 1, color: scheme.outlineVariant),
                    ),
                  for (final item in group.items)
                    _NavTile(
                      item: item,
                      selected: item.path == selected,
                      expanded: expanded,
                    ),
                ],
              ],
            ),
          ),
          Divider(height: 1, color: scheme.outlineVariant),
          _SidebarFooter(expanded: expanded),
        ],
      ),
    );
  }
}

class _NavTile extends StatelessWidget {
  const _NavTile({
    required this.item,
    required this.selected,
    required this.expanded,
  });

  final _NavItem item;
  final bool selected;
  final bool expanded;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    final tile = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      child: Material(
        color: selected ? scheme.secondaryContainer : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => context.go(item.path),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: expanded ? 12 : 0,
              vertical: 10,
            ),
            child: Row(
              mainAxisAlignment:
                  expanded ? MainAxisAlignment.start : MainAxisAlignment.center,
              children: [
                Icon(
                  selected ? item.selectedIcon : item.icon,
                  size: 20,
                  color: selected ? scheme.onSecondaryContainer : scheme.outline,
                ),
                if (expanded) ...[
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      item.label,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: selected
                            ? scheme.onSecondaryContainer
                            : scheme.onSurface,
                        fontWeight:
                            selected ? FontWeight.w600 : FontWeight.normal,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );

    // 收成图标后文字没了，把名字挂到 tooltip 上，否则只剩一个认不出的图形。
    return expanded
        ? tile
        : Tooltip(message: item.label, child: tile);
  }
}

/// 侧栏底部：当前用户与退出登录。
///
/// 这两样放一起，是因为「我是谁」与「换个身份」本来就是同一件事的两面。
class _SidebarFooter extends StatelessWidget {
  const _SidebarFooter({required this.expanded});

  final bool expanded;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final session = SessionScope.of(context);
    final user = session.user;

    final avatar = CircleAvatar(
      radius: 16,
      backgroundColor: scheme.primaryContainer,
      child: Text(
        // 姓名首字。姓名由管理员录入，可能为空，故兜一个 '-'。
        (user?.name?.isNotEmpty ?? false) ? user!.name![0] : '-',
        style: TextStyle(color: scheme.onPrimaryContainer, fontSize: 14),
      ),
    );

    // 收成图标后横排放不下（头像 + 姓名 + 职位 + 退出按钮），竖着摞起来。
    // 这里不省掉退出登录：窄窗口下进得来就得出得去。
    if (!expanded) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            avatar,
            IconButton(
              tooltip: '退出登录',
              icon: const Icon(Icons.logout, size: 18),
              onPressed: () {
                // 会话清空后 redirect 会把页面送回登录页，这里不必自己导航。
                session.logout();
              },
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          avatar,
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  user?.name ?? '未登录',
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium,
                ),
                Text(
                  user?.position ?? '',
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: scheme.outline),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: '退出登录',
            icon: const Icon(Icons.logout, size: 18),
            onPressed: () {
              // 会话清空后 redirect 会把页面送回登录页，这里不必自己导航。
              session.logout();
            },
          ),
        ],
      ),
    );
  }
}
