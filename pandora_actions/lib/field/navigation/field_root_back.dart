import 'dart:async';

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';

import 'field_routes.dart';

/// 员工端统一返回栈兜底。
///
/// 规则只有一份，供页眉返回、系统返回与根覆盖层共享：
/// 1. 当前路由栈确实还有可弹页面时，只弹当前页面，来源页状态原样保留；
/// 2. 已登录业务页面栈已空且不在首页时，先回 APP 首页；
/// 3. 首页首次返回复用底部轻提示“再次使用返回键将退回桌面”，2 秒内再次
///    返回退出 Android APP；超过 2 秒再次返回则重新提示。
///
/// 开屏不在业务路由栈内，返回兜底只切到首页路由，不会重新进入开屏。
class FieldRootBack {
  const FieldRootBack._();

  /// 当前（或最近一层）Navigator 是否还有可弹页面。
  static bool canPopNormally(BuildContext context) {
    final NavigatorState? navigator = Navigator.maybeOf(context);
    if (navigator != null && navigator.canPop()) return true;
    final GoRouter? router = GoRouter.maybeOf(context);
    return router?.canPop() ?? false;
  }

  /// 页眉等显式返回动作：优先正常逐层弹出，缺栈时统一回首页。
  static void goBack(BuildContext context) {
    final NavigatorState? navigator = Navigator.maybeOf(context);
    if (navigator != null && navigator.canPop()) {
      navigator.pop();
      return;
    }
    final GoRouter? router = GoRouter.maybeOf(context);
    if (router == null) return; // 独立控件测试：留在当前页，不退出应用。
    if (router.canPop()) {
      router.pop();
      return;
    }
    router.go(FieldRoutes.home);
  }
}

/// 根级路由的统一返回守卫。
///
/// 每个根 Navigator 路由只挂**一个** [PopScope]，避免页内再挂第二个导致
/// 一次系统返回触发两次回调（重复弹窗或再入循环）。`blocked` 与
/// `onBlocked` 供有未保存草稿的页面接入：先由页面确认，确认后再走同一个
/// 返回出口。
class FieldRootBackGuard extends StatefulWidget {
  const FieldRootBackGuard({
    super.key,
    required this.child,
    this.blocked = false,
    this.onBlocked,
    this.onRootBack,
  });

  final Widget child;

  /// 页面当前是否拦截本次返回（例如有未保存草稿）。
  final bool blocked;

  /// 被页面拦截时执行的动作（通常弹出草稿确认）。
  final VoidCallback? onBlocked;

  /// 根栈为空时由页面自身处理的返回（例如任务详情先确认草稿/通知来源回调）。
  ///
  /// 未提供时使用统一兜底：非首页回首页，首页双击返回退出。
  final VoidCallback? onRootBack;

  @override
  State<FieldRootBackGuard> createState() => _FieldRootBackGuardState();
}

class _FieldRootBackGuardState extends State<FieldRootBackGuard> {
  static const Duration _exitWindowDuration = Duration(seconds: 2);
  static const String _exitHint = '再次使用返回键将退回桌面';

  Timer? _exitWindowTimer;

  void _clearExitWindow() {
    _exitWindowTimer?.cancel();
    _exitWindowTimer = null;
  }

  void _exitApp() {
    _clearExitWindow();
    ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      unawaited(SystemNavigator.pop());
    }
  }

  void _handleRootBack() {
    final GoRouter? router = GoRouter.maybeOf(context);
    if (router == null) return;
    if (router.state.uri.path != FieldRoutes.home) {
      _clearExitWindow();
      router.go(FieldRoutes.home);
      return;
    }
    if (_exitWindowTimer != null) {
      _exitApp();
      return;
    }
    _exitWindowTimer = Timer(_exitWindowDuration, () {
      _exitWindowTimer = null;
    });
    final ScaffoldMessengerState? messenger = ScaffoldMessenger.maybeOf(
      context,
    );
    if (messenger != null) {
      final AppColors colors = AppTheme.colors(context);
      final AppTextStyles text = AppTheme.text(context);
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          width: 224,
          elevation: 0,
          backgroundColor: colors.ink.withValues(alpha: 0.08),
          shape: RoundedRectangleBorder(borderRadius: AppRadius.pillOf(32)),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpace.sm,
            vertical: AppSpace.xs,
          ),
          duration: _exitWindowDuration,
          content: Text(
            _exitHint,
            textAlign: TextAlign.center,
            style: text.dense.copyWith(
              fontSize: 12,
              height: 1.25,
              color: colors.inkMuted,
            ),
          ),
        ),
      );
    }
  }

  @override
  void dispose() {
    _clearExitWindow();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool isFirstRoute = ModalRoute.of(context)?.isFirst ?? true;
    final bool canPop = !isFirstRoute && !widget.blocked;
    return PopScope<Object?>(
      canPop: canPop,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (didPop) return;
        if (widget.blocked) {
          widget.onBlocked?.call();
          return;
        }
        final VoidCallback? rootBack = widget.onRootBack;
        if (rootBack != null) {
          rootBack();
          return;
        }
        _handleRootBack();
      },
      child: widget.child,
    );
  }
}
