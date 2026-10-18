import 'package:flutter/widgets.dart';
import 'package:pandora_actions/field/navigation/field_branch.dart';
import 'package:pandora_actions/field/navigation/field_page_visibility.dart';

/// 把「每个栏各自的可见性控制器」放进树上。
///
/// 为什么需要它：`StatefulShellRoute.indexedStack` 给了每个栏一个**独立
/// Navigator**（这是保活的正确做法），但栏的 Widget 由 go_router 自己持有，
/// 外壳无法再往每个栏里插一层包装。所以外壳改为**提供**一组控制器，
/// 由各栏的路由构建器用 [FieldBranchPageScope] 读出来包在页面上。
///
/// [activeBranch] 参与 `updateShouldNotify`：栏切换时依赖它的
/// [FieldBranchPageScope] 会重建，从而读到最新的 `isVisible`。
class FieldBranchVisibilityScope extends InheritedWidget {
  const FieldBranchVisibilityScope({
    super.key,
    required this.controllers,
    required this.activeBranch,
    required super.child,
  });

  /// 五个栏各自的可见性控制器；由外壳持有并同步。
  final Map<FieldBranch, FieldPageVisibilityController> controllers;

  /// 当前激活的栏。
  final FieldBranch activeBranch;

  static FieldBranchVisibilityScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<FieldBranchVisibilityScope>();

  /// 该栏的可见性控制器；没有外壳（独立 widget 测试）时返回 `null`。
  static FieldPageVisibilityController? controllerFor(
    BuildContext context,
    FieldBranch branch,
  ) => maybeOf(context)?.controllers[branch];

  @override
  bool updateShouldNotify(FieldBranchVisibilityScope oldWidget) =>
      oldWidget.activeBranch != activeBranch ||
      !identical(oldWidget.controllers, controllers);
}

/// 包住**一个栏的页面**，把该栏的可见性交给页面。
///
/// 由路由构建器使用（每个分支的每一条路由都经过它），因此页面拿到的
/// 可见性永远是「我这个栏此刻是否在可见范围」，与其它栏无关。
///
/// 没有外壳时直接返回 [child]：页面在没有外壳的独立测试里按「可见」处理，
/// 真实约束由 `FieldShell` 提供。
class FieldBranchPageScope extends StatelessWidget {
  const FieldBranchPageScope({
    super.key,
    required this.branch,
    required this.child,
  });

  final FieldBranch branch;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final controller = FieldBranchVisibilityScope.controllerFor(
      context,
      branch,
    );
    if (controller == null) return child;
    return TickerMode(
      enabled: controller.isVisible,
      child: FieldPageScope(
        controller: controller,
        isVisible: controller.isVisible,
        child: child,
      ),
    );
  }
}
