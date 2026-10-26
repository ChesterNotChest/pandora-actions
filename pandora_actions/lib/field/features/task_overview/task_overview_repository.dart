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
    bool associatedOnly = false,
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
    bool associatedOnly = false,
    OverviewPeriod period = OverviewPeriod.all,
  }) =>
      Future.error(AppFailure.backendUnavailable(message: '任务总表暂时无法连接，请稍后重试。'));
}
