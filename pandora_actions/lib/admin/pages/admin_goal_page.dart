import 'package:flutter/material.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';

import '../features/goal/goal_controller.dart';
import '../features/goal/goal_navigation.dart';
import '../features/goal/goal_repository.dart';
import '../features/goal/widgets/goal_display_config_column.dart';
import '../features/goal/widgets/goal_pool_column.dart';
import '../features/goal/widgets/goal_two_column_layout.dart';

// 供外壳/路由 owner 与集成测试一处引用：页面类 + 端口 + 视图模型 + 路径常量。
export '../features/goal/goal_controller.dart';
export '../features/goal/goal_models.dart';
export '../features/goal/goal_navigation.dart';
export '../features/goal/goal_repository.dart';

/// 管理端目标管理页。
///
/// 一个页面内两个等高列区：公司十大目标展示配置与**目标池**（可见标题就是
/// 「目标池」，只列进行中目标）。页面另提供进入独立归档目标页的入口。
///
/// - 主类可 `const` 构造；[repository] 可选注入，默认是显式失败的未连接实现；
/// - 默认未连接真实后端：两栏各自呈现读取失败与重试，不显示假数据、不假装成功；
/// - 写入动作只对有目标增改放行的职位呈现（管理/创始），且本地拒绝不替代服务端判定。
///
/// 路由由 admin-shell owner 注册为 `/goals`；归档页为 `/goals/archive`。
class AdminGoalPage extends StatefulWidget {
  const AdminGoalPage({super.key, this.repository, this.onOpenArchive});

  /// 应用层端口；null → [UnavailableAdminGoalRepository]（未连接真实后端时显式失败）。
  final AdminGoalRepository? repository;

  /// 打开归档目标页；外壳/路由 owner 可注入，null → go_router `push('/goals/archive')`。
  final VoidCallback? onOpenArchive;

  @override
  State<AdminGoalPage> createState() => _AdminGoalPageState();
}

class _AdminGoalPageState extends State<AdminGoalPage> {
  late AdminGoalController _controller;

  AdminGoalRepository get _repository =>
      widget.repository ?? const UnavailableAdminGoalRepository();

  @override
  void initState() {
    super.initState();
    _controller = AdminGoalController(repository: _repository);
    _controller.load();
  }

  @override
  void didUpdateWidget(AdminGoalPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.repository, widget.repository)) {
      _controller.dispose();
      _controller = AdminGoalController(repository: _repository);
      _controller.load();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.colors(context);
    // 工作区边距与背景由外壳 `AdminWorkArea`（padding 24）统一提供，
    // 页面只铺自己的纸面底色，**不再加第二层外层边距**（与
    // frontend--admin-goal-archive 一致，遵循 admin-shell 的工作区契约）。
    return Material(
      color: colors.paper,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (BuildContext context, Widget? child) {
          return GoalTwoColumnLayout(
            left: GoalDisplayConfigColumn(
              key: const ValueKey<String>('goal-config-column'),
              controller: _controller,
            ),
            right: GoalPoolColumn(
              key: const ValueKey<String>('goal-pool-column'),
              controller: _controller,
              onOpenArchive: () =>
                  openAdminGoalArchive(context, override: widget.onOpenArchive),
            ),
          );
        },
      ),
    );
  }
}
