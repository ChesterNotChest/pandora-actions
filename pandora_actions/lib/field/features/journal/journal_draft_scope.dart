import 'package:flutter/widgets.dart';

import 'domain/journal_draft_store.dart';

/// 把「本机日志草稿保存点」放进树上，供日志相关路由共享同一实例。
///
/// 未插入时，[FieldJournalPage] 使用进程内实现 [InMemoryJournalDraftStore.shared]：
/// 未保存草稿因此能在页面被路由销毁重建后恢复（SPEC「从历史列表返回保留草稿」）。
/// 若应用希望按自己的生命周期管理（例如退出登录时清空），注入自定义实例即可。
class JournalDraftScope extends InheritedWidget {
  const JournalDraftScope({
    super.key,
    required this.store,
    required super.child,
  });

  /// 共享的草稿保存点。
  final JournalDraftStore store;

  /// 取当前 scope 的保存点；没有 scope 时返回 null（不抛异常）。
  static JournalDraftStore? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<JournalDraftScope>()?.store;

  @override
  bool updateShouldNotify(JournalDraftScope oldWidget) =>
      oldWidget.store != store;
}
