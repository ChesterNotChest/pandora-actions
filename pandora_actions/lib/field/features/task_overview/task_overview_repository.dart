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
/// [mine] 是页面默认口径：只包含「我创建」与「我有效关联」的任务。它仍落在服务端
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

/// 事件类型：任务相对查看者的来源。
///
/// 数据表没有独立的「事件类型」列，取值由「创建者是不是我」派生：我创建的是
/// 个人事件，他人创建并关联给我的是公司事件。服务端以 `eventType` 参数执行同一
/// 判定，因此列表筛选与摘要 `source` 不会出现两套口径。
enum OverviewEventType {
  all('全部类型', null),
  personal('个人事件', 'PERSONAL'),
  company('公司事件', 'COMPANY');

  const OverviewEventType(this.label, this.wire);
  final String label;

  /// 服务端查询参数取值；`null` 表示不限事件类型。
  final String? wire;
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
  });
  final String id;
  final String name;
  final TaskStatus status;
  final DateTime deadline;
  final TaskDetailView? detail;
  final String? detailError;

  /// 进度备注：任务详情正文；没有正文时为空串。
  String get progressNote => detail?.detail ?? '';

  /// 负责人（关联人）名称；未读取成功时为空列表。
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
  Future<OverviewPage> loadPage(
    int page, {
    Set<TaskStatus>? statuses,
    String? keyword,
    OverviewScope scope = OverviewScope.mine,
    OverviewEventType eventType = OverviewEventType.all,
    OverviewPeriod period = OverviewPeriod.all,
  });
}

class UnavailableTaskOverviewRepository implements TaskOverviewRepository {
  const UnavailableTaskOverviewRepository();
  @override
  Future<OverviewPage> loadPage(
    int page, {
    Set<TaskStatus>? statuses,
    String? keyword,
    OverviewScope scope = OverviewScope.mine,
    OverviewEventType eventType = OverviewEventType.all,
    OverviewPeriod period = OverviewPeriod.all,
  }) =>
      Future.error(AppFailure.backendUnavailable(message: '任务总表暂时无法连接，请稍后重试。'));
}
