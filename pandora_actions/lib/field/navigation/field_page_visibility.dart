import 'package:flutter/widgets.dart';

/// 顶层页面可见性控制器：把「这一页现在是否在可见范围」传达给页面自身。
///
/// 为什么需要它：`StatefulShellRoute` 会把未选中的栏留在树里（这正是保活的
/// 意义——草稿、滚动位置、已加载数据都不能因为切栏而丢），但它**不会**因此
/// 停止页面里已经排队的读取。若页面在 `initState` 里就发起请求，切栏之后那次
/// 请求仍会跑完、仍可能被写成「加载中」。
///
/// 因此外壳做两件事：
///
/// * 未访问过的栏**不构建**（连 `initState` 都不发生），见 `FieldShell`；
/// * 已经构建过的栏在离开可见范围时，通过本控制器把在途读取**作废**。
///
/// 页面侧只需要三行语义（见 `FieldPageScope` 的文档），不必自己判断
/// `Offstage`、`TickerMode` 或路由层级。
class FieldPageVisibilityController {
  /// 当前是否可见。**首次呈现即为当前值**，页面不必等待第一次回调。
  final ValueNotifier<bool> visible;

  /// 可见性代数。每次「不可见 → 可见」递增一次。
  ///
  /// 用途是丢弃过期响应：发起读取时记住当时的值 `token`，
  /// 回包时若 `token != generation.value`，说明这次读取已被作废，直接丢弃。
  final ValueNotifier<int> generation;

  String? _invalidationReason;

  FieldPageVisibilityController({bool visible = true})
    : visible = ValueNotifier<bool>(visible),
      generation = ValueNotifier<int>(0);

  bool get isVisible => visible.value;

  /// 因何被作废：`'hidden'`（离开可见范围）或 `'disposed'`（外壳销毁）。
  ///
  /// 页面据此把「进行中」按真实原因结束，而不是留下常驻加载态。
  String? get invalidationReason => _invalidationReason;

  /// 该次读取是否仍然有效。
  bool isCurrent(int token) => token == generation.value;

  /// 由外壳在栏/面进入可见范围时调用。
  void markVisible() {
    if (visible.value && _invalidationReason == null) return;
    visible.value = true;
    _invalidationReason = null;
    generation.value++;
  }

  /// 由外壳在栏/面离开可见范围时调用。
  void markHidden() {
    if (visible.value) visible.value = false;
    invalidate('hidden');
  }

  /// 作废在途加载并递增代数：迟到的响应不得回写页面。
  ///
  /// 重复调用是幂等的（代数不会再涨），避免页面因多次通知而反复丢弃新结果。
  void invalidate([String reason = 'hidden']) {
    if (_invalidationReason != null) return;
    _invalidationReason = reason;
    generation.value++;
  }

  /// 只释放资源，不改可见性语义（外壳销毁时用）。
  void dispose() {
    visible.dispose();
    generation.dispose();
  }
}

/// 把 [FieldPageVisibilityController] 放进树上，让页面按需读取。
///
/// 外壳为**每个**保活的顶层栏各建一个 scope；页面自己写测试时也可以用
/// [FieldPageScope] 包一层，得到可独立断言可见性行为的替身。
class FieldPageVisibilityScope extends InheritedWidget {
  const FieldPageVisibilityScope({
    super.key,
    required this.controller,
    required this.isVisible,
    required super.child,
  });

  final FieldPageVisibilityController controller;

  /// 与 [controller] 的当前值一致；作为继承依赖参与 `updateShouldNotify`，
  /// 使不可见→可见的切换能真正通知到读取方。
  final bool isVisible;

  /// 没有 scope 时返回 `null`（外壳之外的独立控件测试）。
  static FieldPageVisibilityController? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<FieldPageVisibilityScope>()
      ?.controller;

  /// 没有 scope 时返回一个惰性控制器（可见、代数为 0），**绝不抛异常**：
  /// 页面在没有外壳的测试里仍应可用，真实约束由 `FieldShell` 提供。
  static FieldPageVisibilityController of(BuildContext context) =>
      maybeOf(context) ?? FieldPageVisibilityController();

  /// 页面起请求前的守卫：不可见时不得发起只有可见时才需要的读取。
  static bool isPageVisible(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<FieldPageVisibilityScope>()
          ?.isVisible ??
      true;

  @override
  bool updateShouldNotify(FieldPageVisibilityScope oldWidget) =>
      oldWidget.isVisible != isVisible || oldWidget.controller != controller;
}

/// 页面用来声明「这段内容受顶层可见性约束」的作用域。
///
/// 典型用法（页面 owner 只需这三行语义）：
///
/// ```dart
/// // 1) 起请求前
/// if (!FieldPageVisibilityScope.isPageVisible(context)) return;
/// // 2) 起请求时记住代数
/// final token = FieldPageVisibilityScope.of(context).generation.value;
/// // 3) 回包时丢弃过期响应
/// if (!controller.isCurrent(token)) return;
/// // 4) 加载中被切走：controller.invalidate() 已由外壳调用，
/// //    页面按 invalidationReason == 'hidden' 结束「进行中」。
/// ```
class FieldPageScope extends StatelessWidget {
  const FieldPageScope({
    super.key,
    required this.controller,
    required this.isVisible,
    required this.child,
  });

  final FieldPageVisibilityController controller;
  final bool isVisible;
  final Widget child;

  @override
  Widget build(BuildContext context) => FieldPageVisibilityScope(
    controller: controller,
    isVisible: isVisible,
    child: child,
  );
}
