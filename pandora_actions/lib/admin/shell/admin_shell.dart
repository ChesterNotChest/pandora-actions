import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import 'admin_login_gate.dart';
import 'admin_nav.dart';
import 'admin_nav_rail.dart';
import 'admin_routes.dart';
import 'admin_session.dart';
import 'admin_work_area.dart';

/// 管理端外壳：左侧导航栏 + 右侧工作区。
///
/// - 工作区由 [AdminWorkArea] 承载业务页面，并公布工作区矩形供浮层限位。
/// - 窄屏只收窄导航栏宽（200），不隐藏文字标签、不改为底部导航，
///   也不套用移动端触摸手势。
/// - 外壳不提供任何业务动作，也不替业务页面做权限判断。
class AdminShell extends StatelessWidget {
  const AdminShell({
    super.key,
    required this.location,
    required this.child,
    this.onNavigate,
    this.contentPadding = AdminWorkArea.defaultPadding,
  });

  /// 小于该宽度时收窄导航栏。
  static const double narrowBreakpoint = 960;

  /// 当前地址（应用内路径，不含部署前缀）。
  final String location;

  /// 工作区内容。
  final Widget child;

  /// 选中导航项时的跳转实现；不提供时使用当前 `GoRouter`。
  final ValueChanged<String>? onNavigate;

  final EdgeInsets contentPadding;

  void _handleSelect(BuildContext context, String path) {
    final handler = onNavigate;
    if (handler != null) {
      handler(path);
      return;
    }
    GoRouter.of(context).go(path);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final compact = MediaQuery.sizeOf(context).width < 760;
    final scope = AdminSessionScope.maybeOf(context);
    final snapshot = scope?.session.snapshot.value;
    if (snapshot != null && !snapshot.isAdmitted) {
      // 失败关闭：没有后端准入结论时不渲染受保护的工作区。
      return _AdminWorkspaceBlocked(
        snapshot: snapshot,
        notice: scope?.notifier?.notice,
      );
    }
    return _AdmissionRefresh(
      session: scope?.session,
      location: location,
      child: Scaffold(
        backgroundColor: scheme.surface,
        drawer: compact
            ? Drawer(
                width: AdminNavRail.narrowWidth,
                child: AdminNavRail(
                  location: location,
                  narrow: true,
                  onSelect: (path) {
                    Navigator.of(context).pop();
                    _handleSelect(context, path);
                  },
                ),
              )
            : null,
        body: LayoutBuilder(
          builder: (context, constraints) {
            final narrow = constraints.maxWidth < narrowBreakpoint;
            final Widget workspace = Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                if (!compact)
                  AdminNavRail(
                    location: location,
                    narrow: narrow,
                    onSelect: (path) => _handleSelect(context, path),
                  ),
                Expanded(
                  child: AdminWorkArea(
                    padding: compact
                        ? const EdgeInsets.fromLTRB(16, 16, 16, 16)
                        : contentPadding,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Row(
                          children: [
                            if (compact)
                              Builder(
                                builder: (innerContext) => PaperIconButton(
                                  key: const ValueKey<String>(
                                    'admin-open-navigation',
                                  ),
                                  tooltip: '打开导航',
                                  semanticLabel: '打开导航',
                                  glyph: PaperGlyph.dragHandle,
                                  onPressed: () =>
                                      Scaffold.of(innerContext).openDrawer(),
                                ),
                              ),
                            Expanded(
                              child: Text(
                                '管理后台 / ${location.contains('archive') ? '目标管理 / 已归档目标' : AdminNav.items.where((item) => item.matches(location)).map((item) => item.label).firstOrNull ?? '首页'}',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        if (location != AdminRoutes.home)
                          Row(
                            children: <Widget>[
                              if (location.contains('archive')) ...<Widget>[
                                PaperIconButton(
                                  tooltip: '返回目标管理',
                                  semanticLabel: '返回目标管理',
                                  glyph: PaperGlyph.chevronLeft,
                                  onPressed: () =>
                                      _handleSelect(context, AdminRoutes.goals),
                                ),
                                const SizedBox(width: 12),
                              ],
                              Expanded(
                                child: Text(
                                  location.contains('archive')
                                      ? '已归档目标'
                                      : AdminNav.items
                                                .where(
                                                  (item) =>
                                                      item.matches(location),
                                                )
                                                .map((item) => item.label)
                                                .firstOrNull ??
                                            '首页',
                                  style: TextStyle(
                                    fontSize: 36,
                                    fontWeight: FontWeight.w800,
                                    height: 1.1,
                                    color: scheme.onSurface,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        if (location != AdminRoutes.home)
                          const SizedBox(height: 10),
                        Expanded(child: child),
                        const SizedBox(height: 20),
                        Text(
                          'PANDORA ACTIONS / WORKSPACE',
                          style: TextStyle(
                            fontSize: 10,
                            letterSpacing: 1.5,
                            color: scheme.onSurfaceVariant,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
            // 极小视口或大字号时，保留页面可读的最小空间并允许双向滚动，
            // 不把整个界面压缩到不可读，也不让固定页眉挤占工作区。
            final double scale = MediaQuery.textScalerOf(context).scale(1);
            final double minWidth = compact
                ? math.max(320, 240 * scale)
                : math.max(480, 360 * scale);
            final double minHeight = 300 * math.max(1, scale);
            if (constraints.maxWidth < minWidth ||
                constraints.maxHeight < minHeight) {
              return SingleChildScrollView(
                key: const ValueKey<String>('admin-shell-vertical-scroll'),
                child: SingleChildScrollView(
                  key: const ValueKey<String>('admin-shell-horizontal-scroll'),
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(
                    width: math.max(minWidth, constraints.maxWidth),
                    height: math.max(minHeight, constraints.maxHeight),
                    child: workspace,
                  ),
                ),
              );
            }
            return workspace;
          },
        ),
      ),
    );
  }
}

/// 每次进入业务路由时向服务端复核管理端准入。
///
/// 服务端在 `/api/admin/auth/me` 按用户**当前**职位复核；职位降级后，刷新
/// 结果会驱动 [AdminAccessGuard] 清除管理端登录态并回到登录页。刷新失败不
/// 伪造成新的准入结论，只保留上一次服务端已签发的快照。
class _AdmissionRefresh extends StatefulWidget {
  const _AdmissionRefresh({
    required this.session,
    required this.location,
    required this.child,
  });

  final AdminSessionPort? session;
  final String location;
  final Widget child;

  @override
  State<_AdmissionRefresh> createState() => _AdmissionRefreshState();
}

class _AdmissionRefreshState extends State<_AdmissionRefresh> {
  @override
  void initState() {
    super.initState();
    _refresh();
  }

  @override
  void didUpdateWidget(covariant _AdmissionRefresh oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.location != widget.location) _refresh();
  }

  void _refresh() {
    final session = widget.session;
    if (session == null) return;
    unawaited(_run(session));
  }

  Future<void> _run(AdminSessionPort session) async {
    try {
      await session.refreshAdmission();
    } catch (_) {
      // 刷新失败不伪造成准入；保留现有快照，由页面/外壳按失败关闭处理。
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// 未取得管理端准入时的工作区占位。
///
/// - 显示与登录页**同一份**原因文案（[adminLoginStatusMessage]）：失败关闭不编造另一套说法；
/// - 不含动画（避免无意义的常驻加载态）：恢复完成后由会话变化触发重建；
/// - 非 `checking` 状态时兜底回到管理端登录页：正常路径由路由重定向完成，
///   这里保证「清除管理端登录态后返回登录页」在任何渲染顺序下都成立。
class _AdminWorkspaceBlocked extends StatelessWidget {
  const _AdminWorkspaceBlocked({required this.snapshot, this.notice});

  final AdminSessionSnapshot snapshot;
  final AdminAccessNotice? notice;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final checking = snapshot.status == AdminAdmissionStatus.checking;
    if (!checking) {
      final router = GoRouter.maybeOf(context);
      if (router != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!context.mounted) return;
          router.go(AdminRoutes.login);
        });
        WidgetsBinding.instance.scheduleFrame();
      }
    }
    return Scaffold(
      backgroundColor: scheme.surface,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                checking ? Icons.hourglass_empty : Icons.lock_outline,
                size: 28,
                color: scheme.onSurfaceVariant,
              ),
              const SizedBox(height: 12),
              Text(
                adminLoginStatusMessage(snapshot, notice),
                textAlign: TextAlign.center,
                style: textTheme.bodyMedium,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
