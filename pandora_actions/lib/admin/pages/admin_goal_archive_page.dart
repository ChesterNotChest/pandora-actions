import 'package:flutter/material.dart';

import '../features/goal_archive/goal_archive_controller.dart';
import '../features/goal_archive/goal_archive_repository.dart';
import '../features/goal_archive/goal_archive_view.dart';

/// 管理端归档目标页（只读）。
///
/// 规格：`openspec/specs/frontend--admin-goal-archive/spec.md`。
/// - 只展示状态为「已归档」的目标；进行中目标不出现在本页；
/// - 不提供编辑、删除或恢复为进行中的任何入口，也不发起状态写入；
/// - 查询按 `backend--role-permission` 中 `goal` 的**查看**准则判定，
///   不以增改权限为前提；管理端准入与目标查看是两项独立判定。
///
/// 接线（详见 `.cache/frontend-implementation/contracts/frontend--admin-goal-archive.md`）：
/// - 应用内路径 `/goals/archive`，仅由目标管理页（`/goals`）进入，**不新增侧栏项**；
/// - [`repository`] 为应用层端口，可选注入；默认实现是「未连接真实数据源」的显式失败，
///   不返回空集合、不显示假数据、不假装成功；
/// - [`onBack`] 由路由/外壳 owner 注入（深链无栈时指向目标管理页）；未注入时按栈可回退则返回，
///   返回只做导航，不重建目标管理页，从而保留其位置与未保存状态。
class AdminGoalArchivePage extends StatefulWidget {
  const AdminGoalArchivePage({
    super.key,
    this.repository = const UnavailableGoalArchiveRepository(),
    this.onBack,
    this.pageSize = 20,
    this.isVisible = true,
  });

  /// 归档目标读取端口（应用层，非 API DTO）。
  final GoalArchiveRepository repository;

  /// 返回目标管理页的动作；为空时使用可回退栈。
  final VoidCallback? onBack;

  /// 每页条数。
  final int pageSize;

  /// 页面可见性：不可见时不请求数据、不呈现常驻加载态，并作废在途结果。
  final bool isVisible;

  @override
  State<AdminGoalArchivePage> createState() => _AdminGoalArchivePageState();
}

class _AdminGoalArchivePageState extends State<AdminGoalArchivePage> {
  late GoalArchiveController _controller;

  @override
  void initState() {
    super.initState();
    _controller = _createController();
    if (!widget.isVisible) _controller.setVisible(false);
  }

  GoalArchiveController _createController() {
    return GoalArchiveController(
      repository: widget.repository,
      pageSize: widget.pageSize,
    );
  }

  @override
  void didUpdateWidget(AdminGoalArchivePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.repository != widget.repository ||
        oldWidget.pageSize != widget.pageSize) {
      _controller.dispose();
      _controller = _createController();
      _controller.setVisible(widget.isVisible);
      return;
    }
    if (oldWidget.isVisible != widget.isVisible) {
      _controller.setVisible(widget.isVisible);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GoalArchiveView(controller: _controller, onBack: widget.onBack);
  }
}
