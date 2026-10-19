import 'package:flutter/material.dart';

import 'admin_long_text.dart';
import 'admin_nav.dart';
import 'admin_session.dart';

/// 左侧导航栏：纸面底色、主文字色、同系列轮廓图标；选中项有柔和黄底与
/// 明确的形状标记（左侧竖条 + 加粗文字），不靠颜色单独表意。
///
/// 导航文字标签始终可见（重要导航不以图标替代）；窄屏只收窄栏宽，
/// 条目文字仍完整展示。
class AdminNavRail extends StatelessWidget {
  const AdminNavRail({
    super.key,
    required this.location,
    required this.onSelect,
    this.narrow = false,
  });

  static const double expandedWidth = 240;
  static const double narrowWidth = 200;

  /// 当前地址，用于高亮。
  final String location;

  /// 选中条目时回调，参数为应用内路径。
  final ValueChanged<String> onSelect;

  /// 窄屏模式（收窄栏宽，不隐藏文字标签）。
  final bool narrow;

  static double widthFor({required bool narrow}) =>
      narrow ? narrowWidth : expandedWidth;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Semantics(
      container: true,
      label: '管理端导航',
      child: Container(
        width: widthFor(narrow: narrow),
        color: scheme.surfaceContainerLow,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    const SizedBox(height: 12),
                    for (final group in AdminNav.groups) ...<Widget>[
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          narrow ? 12 : 16,
                          12,
                          narrow ? 12 : 16,
                          4,
                        ),
                        child: Text(
                          group.label,
                          style: textTheme.labelMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                      for (final item
                          in AdminNav.groupedItems[group] ??
                              const <AdminNavItem>[])
                        AdminNavTile(
                          key: ValueKey<String>('admin-nav-${item.id}'),
                          item: item,
                          selected: item.matches(location),
                          onSelect: onSelect,
                          narrow: narrow,
                        ),
                    ],
                    const SizedBox(height: 12),
                  ],
                ),
              ),
            ),
            Divider(height: 1, color: scheme.outlineVariant),
            AdminSessionFooter(narrow: narrow),
          ],
        ),
      ),
    );
  }
}

/// 单个导航条目：可点击、可键盘聚焦、有无障碍名称与说明。
class AdminNavTile extends StatelessWidget {
  const AdminNavTile({
    super.key,
    required this.item,
    required this.selected,
    required this.onSelect,
    this.narrow = false,
  });

  final AdminNavItem item;
  final bool selected;
  final ValueChanged<String> onSelect;
  final bool narrow;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final background = selected ? scheme.primaryContainer : Colors.transparent;
    final foreground = selected ? scheme.onPrimaryContainer : scheme.onSurface;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: narrow ? 6 : 8, vertical: 2),
      child: Semantics(
        // 每个条目是独立的语义节点：导航项的名称、说明与选中态各自可读，
        // 不与导航栏容器的名称合并。
        container: true,
        button: true,
        selected: selected,
        label: item.label,
        hint: item.description,
        onTap: () => onSelect(item.path),
        child: ExcludeSemantics(
          child: Material(
            color: background,
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => onSelect(item.path),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: narrow ? 10 : 12,
                  vertical: 10,
                ),
                child: Row(
                  children: <Widget>[
                    // 选中标记：形状 + 文字加粗，不只依赖颜色。
                    Container(
                      width: 3,
                      height: 24,
                      decoration: BoxDecoration(
                        color: selected
                            ? scheme.onPrimaryContainer
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(width: 9),
                    Icon(item.icon, size: 24, color: foreground),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        item.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.labelLarge?.copyWith(
                          color: foreground,
                          fontWeight: selected
                              ? FontWeight.w700
                              : FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 导航栏底部：当前管理端会话的真实上下文。
///
/// 未连接适配器时如实显示「后端未连接」，不伪造已登录用户。
/// 显示名可能很长，用 [AdminOverflowText] 保证鼠标与键盘都能读到全文。
class AdminSessionFooter extends StatelessWidget {
  const AdminSessionFooter({super.key, this.narrow = false});

  final bool narrow;

  @override
  Widget build(BuildContext context) {
    final scope = AdminSessionScope.maybeOf(context);
    final port = scope?.session;
    if (port == null) return const SizedBox.shrink();
    return ValueListenableBuilder<AdminSessionSnapshot>(
      valueListenable: port.snapshot,
      builder: (context, snapshot, _) => _buildContent(context, snapshot),
    );
  }

  Widget _buildContent(BuildContext context, AdminSessionSnapshot snapshot) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final principal = snapshot.principal;
    final IconData icon;
    final String text;
    if (snapshot.isAdmitted && principal != null) {
      icon = Icons.person_outline;
      text =
          '${principal.displayName} · ${principal.position?.label ?? '职位未知'}';
    } else if (snapshot.status == AdminAdmissionStatus.unavailable) {
      icon = Icons.cloud_off;
      text = '后端未连接（准入未校验）';
    } else {
      icon = Icons.person_outline;
      text = '未登录管理端';
    }
    return Padding(
      padding: EdgeInsets.fromLTRB(narrow ? 12 : 16, 12, narrow ? 12 : 16, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          Icon(icon, size: 20, color: scheme.onSurfaceVariant),
          const SizedBox(width: 8),
          Expanded(
            child: AdminOverflowText(
              text: text,
              focusOnTap: true,
              style: textTheme.labelMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
