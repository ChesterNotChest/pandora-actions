import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/ui/task_status.dart';

import '../annotations/annotation_repository.dart';
import '../task_detail/task_detail_models.dart';

/// 活动时间按任务起止区间与所选业务日期区间相交查询。
enum OverviewPeriod {
  all('不限时间'),
  today('今天'),
  thisWeek('本周'),
  thisMonth('本月');

  const OverviewPeriod(this.label);
  final String label;
}

/// 任务列表的读取范围。
///
/// [mine] 是页面默认口径：只包含「我当前负责」与「我有效关联」的任务。它仍落在服务端
/// 授权集合之内，只是收窄，不扩大任何人的查看范围。审核下级创建的任务需要看原
/// 授权集合，因此待审核入口以 [visible] 打开同一个页面，而不是另立队列。
enum OverviewScope {
  mine('我的任务', mineOnly: true),
  visible('全部可见', mineOnly: false);

  const OverviewScope(this.label, {required this.mineOnly});
  final String label;

  /// 是否只读取我的任务；映射到服务端既有 `mineOnly` 参数。
  final bool mineOnly;

  static OverviewScope? tryParse(String? raw) =>
      switch (raw?.trim().toLowerCase()) {
        'mine' || '我的' || '我的任务' => mine,
        'visible' || 'all' || '全部' || '全部可见' => visible,
        _ => null,
      };
}

class OverviewTask {
  final List<TagLabel> tags;
  const OverviewTask({
    this.tags = const [],
    required this.id,
    required this.name,
    required this.status,
    required this.deadline,
    this.detail,
    this.detailError,
    this.pinned = false,
  });
  final String id;
  final String name;
  final TaskStatus status;
  final DateTime deadline;
  final TaskDetailView? detail;
  final String? detailError;
  final bool pinned;

  /// 进度备注：任务详情正文；没有正文时为空串。
  String get progressNote => detail?.detail ?? '';

  TaskPerson? get responsible => detail?.responsible;

  /// 普通关联人；与当前负责人分别表达。
  List<TaskPerson> get assignees => detail?.assignees ?? const <TaskPerson>[];
}

class OverviewPage {
  const OverviewPage({
    required this.items,
    required this.total,
    required this.last,
  });
  final List<OverviewTask> items;
  final int total;
  final bool last;
}

abstract interface class TaskOverviewRepository {
  Future<void> setPinned(String taskId, bool pinned);

  Future<OverviewPage> loadPage(
    int page, {
    Set<TaskStatus>? statuses,
    String? keyword,
    OverviewScope scope = OverviewScope.mine,
    OverviewPeriod period = OverviewPeriod.all,
    int? creatorId,
    int? responsibleUserId,
  });
}

class UnavailableTaskOverviewRepository implements TaskOverviewRepository {
  const UnavailableTaskOverviewRepository();
  @override
  Future<void> setPinned(String taskId, bool pinned) =>
      Future.error(AppFailure.backendUnavailable(message: '任务置顶暂时无法连接，请稍后重试。'));
  @override
  Future<OverviewPage> loadPage(
    int page, {
    Set<TaskStatus>? statuses,
    String? keyword,
    OverviewScope scope = OverviewScope.mine,
    OverviewPeriod period = OverviewPeriod.all,
    int? creatorId,
    int? responsibleUserId,
  }) =>
      Future.error(AppFailure.backendUnavailable(message: '任务总表暂时无法连接，请稍后重试。'));
}
