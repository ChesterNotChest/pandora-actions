import 'dart:async';

import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/editorial_icon.dart';

import 'package:flutter/material.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/core/theme/visual_brightness.dart';

import 'admin_long_text.dart';
import 'admin_nav.dart';
import 'admin_page_dependencies.dart';
import 'admin_password_dialog.dart';
import 'admin_session.dart';

/// 浅色导航使用单色选中条与分组线，深色保留原主题标记。
/// 导航文字标签始终可见（重要导航不以图标替代）；窄屏只收窄栏宽，
/// 条目文字仍完整展示。
class AdminNavRail extends StatelessWidget {
  const AdminNavRail({
    super.key,
    required this.location,
    required this.onSelect,
    this.narrow = false,
  });

  static const double expandedWidth = 232;
  static const double narrowWidth = 200;

  /// 稳定 key：导航底色容器（测试与集成断言定位）。
  static const Key surfaceKey = ValueKey<String>('admin-nav-rail-surface');

  /// 浅色导航引用图的取色；深色由当前主题角色推导，见 [build]。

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
    final colors = AppTheme.colors(context);
    final surface = scheme.surfaceContainerLowest;
    final logoMuted = scheme.onSurfaceVariant;
    // 仅管理员展示“系统日志”；这只是入口可见性，服务端 audt 授权仍为准。
    final snapshot = AdminSessionScope.maybeOf(context)?.session.snapshot.value;
    final bool isAdministrator =
        snapshot?.principal?.position == AdminPosition.administrator;
    final Map<AdminNavGroup, List<AdminNavItem>> grouped =
        AdminNav.visibleGroupedItems(isAdministrator: isAdministrator);
    return Semantics(
      container: true,
      label: '管理端导航',
      child: Container(
        key: surfaceKey,
        width: widthFor(narrow: narrow),
        color: surface,
        foregroundDecoration: colors.isAdminLight
            ? BoxDecoration(
                border: Border(
                  right: BorderSide(color: colors.ink.withValues(alpha: .45)),
                ),
              )
            : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 22, 20, 16),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Row(
                          children: <Widget>[
                            if (!colors.isAdminLight) ...[
                              const Icon(Icons.motion_photos_on, size: 44),
                              const SizedBox(width: 12),
                            ],
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  'Pandora',
                                  style: TextStyle(
                                    fontSize: 24,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 1.2,
                                    color: scheme.onSurface,
                                  ),
                                ),
                                Text(
                                  'ACTIONS / ADMIN',
                                  style: TextStyle(
                                    fontSize: 10,
                                    letterSpacing: 1.4,
                                    color: logoMuted,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (colors.isAdminLight)
                      Divider(
                        height: 1,
                        indent: 24,
                        endIndent: 24,
                        color: colors.rule,
                      ),
                    for (final group in AdminNav.groups)
                      if (grouped[group]!.isNotEmpty) ...<Widget>[
                        Padding(
                          padding: EdgeInsets.fromLTRB(
                            narrow ? 12 : 16,
                            12,
                            narrow ? 12 : 16,
                            4,
                          ),
                          child: Row(
                            children: [
                              Flexible(
                                flex: 2,
                                child: Text(
                                  group.label,
                                  style: textTheme.labelMedium?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                              if (colors.isAdminLight) ...[
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Divider(
                                    height: 1,
                                    color: colors.hairline,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        for (final item
                            in grouped[group] ?? const <AdminNavItem>[])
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
    final bool isDark = scheme.brightness == Brightness.dark;
    final colors = AppTheme.colors(context);
    final (symbol, accent) = switch (item.id) {
      'goals' => (EditorialGlyph.target, colors.blueIcon),
      'customer-import' => (EditorialGlyph.upload, colors.greenIcon),
      'personnel' => (EditorialGlyph.people, colors.violetIcon),
      'organization' => (EditorialGlyph.organization, colors.ochreIcon),
      'task-history' => (EditorialGlyph.history, colors.ochreIcon),
      _ => (EditorialGlyph.document, colors.blueIcon),
    };
    final background = selected
        ? (isDark ? scheme.primaryContainer : scheme.primary)
        : Colors.transparent;
    final foreground = selected
        ? (isDark ? scheme.onPrimaryContainer : scheme.onPrimary)
        : scheme.onSurface;
    final marker = selected
        ? (isDark ? scheme.onPrimaryContainer : Colors.transparent)
        : Colors.transparent;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: narrow ? 8 : 14, vertical: 1),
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
            borderRadius: BorderRadius.circular(isDark ? 12 : 0),
            child: InkWell(
              borderRadius: BorderRadius.circular(isDark ? 12 : 0),
              onTap: () => onSelect(item.path),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: narrow ? 8 : 10,
                  vertical: 5,
                ),
                child: Row(
                  children: <Widget>[
                    // 选中标记：形状 + 文字加粗，不只依赖颜色。
                    Container(
                      width: 3,
                      height: 24,
                      decoration: BoxDecoration(
                        color: marker,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    SizedBox(width: isDark ? 9 : 0),
                    if (colors.isAdminLight)
                      EditorialIcon(
                        symbol,
                        color: selected ? foreground : accent,
                      )
                    else
                      Icon(item.icon, size: 18, color: foreground),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        item.label,
                        maxLines: 2,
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

/// 导航栏底部：当前管理端会话的真实上下文与登出入口。
///
/// 未连接适配器时如实显示「后端未连接」，不伪造已登录用户。
/// 显示名可能很长，用 [AdminOverflowText] 保证鼠标与键盘都能读到全文。
/// 登出对所有已准入职位一视同仁，不读取或判断管理员职位。
class AdminSessionFooter extends StatefulWidget {
  const AdminSessionFooter({super.key, this.narrow = false});

  /// 稳定 key：供测试与集成断言定位（不依赖文案）。
  static const Key logoutButtonKey = ValueKey<String>('admin-session-logout');

  /// 稳定 key：账户区卡片（测试与集成断言定位）。
  static const Key accountCardKey = ValueKey<String>('admin-session-account');
  static const Key brightnessButtonKey = ValueKey<String>(
    'admin-session-brightness',
  );

  final bool narrow;

  @override
  State<AdminSessionFooter> createState() => _AdminSessionFooterState();
}

class _AdminSessionFooterState extends State<AdminSessionFooter> {
  bool _signingOut = false;
  String? _logoutError;

  Future<void> _requestLogout(AdminLogoutPort logout) async {
    if (_signingOut) return;
    final bool confirmed = await showPaperConfirmDialog(
      context,
      title: '退出登录？',
      message: '退出后需要重新登录。',
      confirmLabel: '确认退出',
      cancelLabel: '取消',
      danger: true,
    );
    if (!confirmed || !mounted) return;

    setState(() {
      _signingOut = true;
      _logoutError = null;
    });
    bool completed;
    try {
      completed = await logout.logout();
    } on Object {
      completed = false;
    }
    if (!mounted) return;
    if (completed) {
      // 成功后的登录导航由既有路由守卫按会话快照完成；入口保持退出中直到离开。
      return;
    }
    setState(() {
      _signingOut = false;
      _logoutError = '退出未完成，请重试。';
    });
  }

  @override
  Widget build(BuildContext context) {
    final scope = AdminSessionScope.maybeOf(context);
    final port = scope?.session;
    if (port == null) return const SizedBox.shrink();
    return ValueListenableBuilder<AdminSessionSnapshot>(
      valueListenable: port.snapshot,
      builder: (context, snapshot, _) => _buildContent(context, snapshot, port),
    );
  }

  Widget _buildContent(
    BuildContext context,
    AdminSessionSnapshot snapshot,
    AdminSessionPort port,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final brightness = VisualBrightnessScope.maybeOf(context);
    final textTheme = Theme.of(context).textTheme;
    final bool isDark = scheme.brightness == Brightness.dark;
    final accountSurface = isDark
        ? scheme.surface
        : scheme.surfaceContainerLowest;
    final accountBorder = scheme.outlineVariant;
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
    final AdminLogoutPort? logoutAction =
        snapshot.isAdmitted && port is AdminLogoutPort
        ? port as AdminLogoutPort
        : null;
    final changePassword = snapshot.isAdmitted
        ? AdminPageDependenciesScope.maybeOf(context)?.changeOwnPassword
        : null;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        widget.narrow ? 12 : 16,
        12,
        widget.narrow ? 12 : 16,
        12,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Container(
            key: AdminSessionFooter.accountCardKey,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 18),
            decoration: BoxDecoration(
              color: accountSurface,
              borderRadius: BorderRadius.circular(isDark ? 20 : 0),
              border: isDark ? Border.all(color: accountBorder) : null,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: <Widget>[
                if (!isDark &&
                    principal != null &&
                    principal.displayName.trim().isNotEmpty)
                  Container(
                    width: 30,
                    height: 30,
                    color: scheme.onSurface,
                    alignment: Alignment.center,
                    child: Text(
                      principal.displayName.trim().characters.first,
                      style: textTheme.labelMedium?.copyWith(
                        color: scheme.surface,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  )
                else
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
          ),
          if (changePassword != null) ...<Widget>[
            const SizedBox(height: 10),
            PaperButton(
              label: '修改密码',
              icon: PaperGlyph.lock,
              variant: PaperButtonVariant.secondary,
              expand: true,
              onPressed: _signingOut
                  ? null
                  : () {
                      unawaited(
                        showDialog<void>(
                          context: context,
                          builder: (_) => AdminPasswordDialog(
                            changePassword: changePassword,
                          ),
                        ),
                      );
                    },
            ),
          ],
          if (logoutAction != null) ...<Widget>[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: PaperButton(
                    key: AdminSessionFooter.logoutButtonKey,
                    label: _signingOut ? '正在退出' : '登出',
                    icon: PaperGlyph.logout,
                    variant: PaperButtonVariant.secondary,
                    expand: true,
                    semanticHint: '退出当前管理端登录账号',
                    onPressed: _signingOut
                        ? null
                        : () => unawaited(_requestLogout(logoutAction)),
                  ),
                ),
                if (brightness != null) ...[
                  const SizedBox(width: 4),
                  Tooltip(
                    message: isDark ? '切换到白天模式' : '切换到夜间模式',
                    child: PaperButton(
                      key: AdminSessionFooter.brightnessButtonKey,
                      label: isDark ? '白天' : '夜间',
                      variant: PaperButtonVariant.secondary,
                      semanticHint: isDark ? '切换到白天模式' : '切换到夜间模式',
                      onPressed: brightness.isSaving
                          ? null
                          : () => brightness.toggle(scheme.brightness),
                    ),
                  ),
                ],
              ],
            ),
            if (brightness?.storageWarning != null) ...[
              Text(
                brightness!.storageWarning!,
                style: textTheme.labelMedium?.copyWith(color: scheme.error),
              ),
              PaperButton(
                label: '重试保存',
                onPressed: brightness.isSaving ? null : brightness.save,
              ),
            ],
            if (_logoutError != null) ...<Widget>[
              const SizedBox(height: 6),
              Semantics(
                liveRegion: true,
                child: Text(
                  _logoutError!,
                  style: textTheme.labelMedium?.copyWith(color: scheme.error),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}
