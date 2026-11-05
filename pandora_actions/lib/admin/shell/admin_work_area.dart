import 'package:flutter/material.dart';

/// 右侧工作区：承载业务页面，并提供浮层可用的工作区边界。
///
/// 边距取 `standard--frontend-visual-style` 的管理端工作区档位 `24`。
/// 业务页面 SHALL NOT 再加一层外层边距；需要内部滚动或分区时在页面内自行处理。
class AdminWorkArea extends StatefulWidget {
  const AdminWorkArea({
    super.key,
    required this.child,
    this.boundsKey,
    this.padding = defaultPadding,
  });

  /// 管理端工作区边距基线。
  static const EdgeInsets defaultPadding = EdgeInsets.fromLTRB(48, 40, 36, 24);

  final Widget child;

  /// 可注入的边界 key（外壳需要与自身布局共享时）。
  final GlobalKey? boundsKey;

  final EdgeInsets padding;

  @override
  State<AdminWorkArea> createState() => _AdminWorkAreaState();
}

class _AdminWorkAreaState extends State<AdminWorkArea> {
  late final GlobalKey _boundsKey =
      widget.boundsKey ?? GlobalKey(debugLabel: 'admin-work-area');

  @override
  Widget build(BuildContext context) {
    return AdminWorkAreaScope(
      boundsKey: _boundsKey,
      child: Container(
        key: _boundsKey,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[
              Color(0xFFDCEFFA),
              Color(0xFFEFF5F8),
              Color(0xFFFFF7E8),
            ],
          ),
        ),
        padding: widget.padding,
        alignment: Alignment.topLeft,
        child: widget.child,
      ),
    );
  }
}

/// 把工作区矩形提供给需要把浮层限制在工作区内的组件。
///
/// 只读长文本浮层用它保证不越出工作区；读不到 scope 时退回浮层自身范围。
class AdminWorkAreaScope extends InheritedWidget {
  const AdminWorkAreaScope({
    super.key,
    required this.boundsKey,
    required super.child,
  });

  /// 工作区根容器的 key；`currentContext` 的 RenderBox 即工作区矩形。
  final GlobalKey boundsKey;

  static AdminWorkAreaScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AdminWorkAreaScope>();

  /// 不建立依赖，事件回调与浮层构建使用。
  static GlobalKey? keyOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AdminWorkAreaScope>()?.boundsKey;

  static Rect? boundsOf(BuildContext context) => rectOfKey(keyOf(context));

  /// 解析 key 对应渲染盒的全局矩形；不可用时返回 null。
  static Rect? rectOfKey(GlobalKey? key) {
    final context = key?.currentContext;
    if (context == null) return null;
    final object = context.findRenderObject();
    if (object is! RenderBox) return null;
    if (!object.attached || !object.hasSize) return null;
    return object.localToGlobal(Offset.zero) & object.size;
  }

  @override
  bool updateShouldNotify(covariant AdminWorkAreaScope oldWidget) =>
      oldWidget.boundsKey != boundsKey;
}
