import 'package:flutter/material.dart';
import 'package:pandora_actions/core/auth/auth_session_controller.dart';

/// 根 Navigator 原生 route 的会话边界：route 打开期间退出/换账号时关闭 route。
///
/// 根原生 route 位于 `FieldApp` 的 `SessionGate` 之外；仅在 child 里重放门会让
/// 登录页出现在旧 route 内，B 登录后旧 child 还可能复活。这里在会话身份变化时
/// 直接 pop 到根，并由调用方在 child 外再提供 `SessionGate`。
class SessionBoundRoute extends StatefulWidget {
  const SessionBoundRoute({
    super.key,
    required this.controller,
    required this.child,
  });

  final AuthSessionController controller;
  final Widget child;

  @override
  State<SessionBoundRoute> createState() => _SessionBoundRouteState();
}

class _SessionBoundRouteState extends State<SessionBoundRoute> {
  String? _initialUserId;
  bool _scheduled = false;

  String? get _userId => widget.controller.state.session?.user.id;

  @override
  void initState() {
    super.initState();
    _initialUserId = _userId;
    widget.controller.addListener(_onSessionChanged);
  }

  void _onSessionChanged() {
    if (!mounted || _scheduled) return;
    final String? current = _userId;
    if (current != null && current == _initialUserId) return;
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final NavigatorState navigator = Navigator.of(
        context,
        rootNavigator: true,
      );
      if (navigator.canPop()) {
        navigator.popUntil((route) => route.isFirst);
      }
    });
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onSessionChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
