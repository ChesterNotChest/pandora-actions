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
  static const EdgeInsets defaultPadding = EdgeInsets.fromLTRB(48, 24, 36, 24);

  final Widget child;

  /// 可注入的边界 key（外壳需要与自身布局共享时）。
  final GlobalKey? boundsKey;

  final EdgeInsets padding;

  @override
  State<AdminWorkArea> createState() => _AdminWorkAreaState();
}

class _AdminWorkAreaState extends State<AdminWorkArea> {
  /// 浅色工作区引用图的渐变；浅色下保持这三段颜色不变。
  static const List<Color> _lightGradientColors = <Color>[
    Color(0xFFDCEFFA),
    Color(0xFFEFF5F8),
    Color(0xFFFFF7E8),
  ];

  late final GlobalKey _boundsKey =
      widget.boundsKey ?? GlobalKey(debugLabel: 'admin-work-area');

  /// 深色不再沿用浅色渐变，而是由当前深色纸面推导：
  /// - 左上比纸面更暗，保证工作区上沿的固定面包屑文字仍有足够对比度；
  /// - 中部略深于纸面，与导航栏同族又保留可见分界；
  /// - 右下叠一层选中色，作为参考图奶油色的深色对应。
  static List<Color> _gradientColors(ColorScheme scheme) {
    if (scheme.brightness != Brightness.dark) {
      return _lightGradientColors;
    }
    final Color base = scheme.surfaceContainerLowest;
    return <Color>[
      Color.alphaBlend(Colors.black.withValues(alpha: 0.45), base),
      Color.alphaBlend(Colors.black.withValues(alpha: 0.12), base),
      Color.alphaBlend(scheme.primaryContainer.withValues(alpha: 0.18), base),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return AdminWorkAreaScope(
      boundsKey: _boundsKey,
      child: Container(
        key: _boundsKey,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: _gradientColors(scheme),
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
