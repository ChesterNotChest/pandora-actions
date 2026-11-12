import 'package:pandora_actions/core/people_lookup/people_lookup_repository.dart';
import 'package:flutter/widgets.dart';

import '../features/task_detail/task_detail_body.dart';
import '../features/task_detail/task_detail_models.dart';
import '../features/task_detail/task_detail_repository.dart';

/// 员工端任务完整详情页（路由 `/task/:id`）。
///
/// 归属 `frontend--field-task-detail`；入口：主页任务项、视图页周与日视图的任务项、
/// 个人十大任务面的标题。同一任务经任一入口进入都呈现同一份详情内容。
///
/// 构造约定（与 `frontend--field-navigation` 对齐）：
///
/// * 默认 `const` 可构造，[repository] 可选注入；
/// * 未注入时使用 [UnavailableTaskDetailRepository]：**显式失败**（当前服务暂不可用），
///   不返回空任务、不显示假成功 —— 真实适配等业务 OpenAPI 派生契约到位后注入；
/// * 页面不读业务数据以外的全局状态，也不猜端点、不序列化。
///
/// 路由接线（导航 owner 的槽位 `FieldPageBuilderWithId`，当前契约为 `Widget Function(String id)`）：
///
/// ```dart
/// taskDetail: (String id) => FieldTaskDetailPage(taskId: id),
/// ```
///
/// `/task/:id` 由导航 owner 压在外壳之上（根 Navigator 的路由）：返回时 `pop`
/// 即回到来源栏、来源日志面与原位（见 `task_detail_return.dart`）。
class FieldTaskDetailPage extends StatelessWidget {
  const FieldTaskDetailPage({
    super.key,
    required this.taskId,
    this.repository,
    this.assigneeDirectory,
    this.source = TaskDetailSource.unknown,
    this.onBack,
    this.initialMoveDay,
  });

  /// 任务标识（`/task/:id` 的路径参数）。必填。
  final String taskId;

  /// 任务详情读写端口；`null` → 未连接适配器（显式失败）。
  final TaskDetailRepository? repository;

  /// 关联人候选读取端口；`null` → 未接入人员目录（显式失败）。
  final PeopleLookupRepository? assigneeDirectory;

  /// 进入详情的来源，决定返回落点；默认未知（由外壳公开状态推断，仍取不到才回首页）。
  final TaskDetailSource source;

  /// 路由 owner 若要接管返回动作，可注入。
  final VoidCallback? onBack;
  final DateTime? initialMoveDay;

  @override
  Widget build(BuildContext context) {
    return TaskDetailBody(
      taskId: taskId,
      repository: repository ?? const UnavailableTaskDetailRepository(),
      assigneeDirectory:
          assigneeDirectory ?? const UnavailablePeopleLookupRepository(),
      source: source,
      onBack: onBack,
      initialMoveDay: initialMoveDay,
    );
  }
}

/// 导航契约（`field_page_slots.dart` 文档第 3.3 节）里登记的类名 `TaskDetailPage`
/// 与参数名 `id` 的兼容入口。
///
/// 它**不是第二份实现**：只把参数转交给 [FieldTaskDetailPage]，两者行为完全一致。
/// 接线用哪个都可以，推荐使用本页 owner 的主类名 [FieldTaskDetailPage]。
class TaskDetailPage extends StatelessWidget {
  const TaskDetailPage({
    super.key,
    required this.id,
    this.repository,
    this.assigneeDirectory,
    this.source = TaskDetailSource.unknown,
    this.onBack,
  });

  /// 任务标识（等价于 [FieldTaskDetailPage.taskId]）。
  final String id;

  final TaskDetailRepository? repository;

  final PeopleLookupRepository? assigneeDirectory;

  final TaskDetailSource source;

  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return FieldTaskDetailPage(
      taskId: id,
      repository: repository,
      assigneeDirectory: assigneeDirectory,
      source: source,
      onBack: onBack,
    );
  }
}
