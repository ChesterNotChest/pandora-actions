import 'package:flutter/widgets.dart';

import 'session.dart';

/// 把 [Session] 沿 widget 树下传。
///
/// 用 `InheritedNotifier` 而不是引入状态管理库：本工程只有这一个全局状态，
/// 为它加一个依赖不划算。会话变化时依赖它的 widget 会自动重建。
///
/// 页面里这样取：
/// ```dart
/// final session = SessionScope.of(context);
/// final res = await session.api.apiTasksHomeGet();
/// ```
class SessionScope extends InheritedNotifier<Session> {
  const SessionScope({
    super.key,
    required Session session,
    required super.child,
  }) : super(notifier: session);

  static Session of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<SessionScope>();
    assert(scope != null, 'SessionScope 未挂载：检查应用根是否包了它');
    return scope!.notifier!;
  }
}
