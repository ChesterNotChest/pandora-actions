import 'package:flutter/widgets.dart';

import 'domain/journal_repository.dart';

/// 把「本应用使用的日志 repository」放进树上，供日志的多个路由共享同一实例。
///
/// 日志主页面、历史列表与只读全文是三个路由：外壳若希望它们读写**同一个**
/// repository（例如同一个带缓存的适配器），可在 shell 之上插入本 scope。
/// 页面解析顺序是：构造参数 → 本 scope → [UnavailableJournalRepository]（显式失败）。
///
/// 不插入也完全可用：各页面接自己的 `repository` 参数；都没有时真实失败，
/// 不会退化成空数据或示例内容。
class JournalRepositoryScope extends InheritedWidget {
  const JournalRepositoryScope({
    super.key,
    required this.repository,
    required super.child,
  });

  /// 共享的日志 repository 实例。
  final JournalRepository repository;

  /// 取当前 scope 的 repository；没有 scope 时返回 null（不抛异常）。
  static JournalRepository? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<JournalRepositoryScope>()
      ?.repository;

  @override
  bool updateShouldNotify(JournalRepositoryScope oldWidget) =>
      oldWidget.repository != repository;
}
