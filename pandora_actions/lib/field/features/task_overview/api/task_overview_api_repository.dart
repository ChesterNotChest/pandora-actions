import 'package:pandora_actions/core/api/generated/openapi.swagger.dart' as gen;
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/time/business_time.dart';
import 'package:pandora_actions/core/ui/task_status.dart';

import '../../../api/field_api.dart';
import '../../../api/field_api_mapping.dart';
import '../../task_detail/task_detail_models.dart';
import '../task_overview_repository.dart';

/// 默认只读我的任务；显式选择的范围、状态、关键词与时间由服务端在授权集合上
/// 组合后分页。界面不传「全部可见」以外的扩大条件。
class TaskOverviewApiRepository implements TaskOverviewRepository {
  TaskOverviewApiRepository(this.api, this.time, {this.clock});
  @override
  Future<void> setPinned(String taskId, bool pinned) async {
    final id = int.tryParse(taskId);
    if (id == null || id <= 0) {
      throw AppFailure.malformedResponse(developerDetail: '无效的任务标识');
    }
    try {
      await api.invoke(
        (client, authorization) => client.apiTasksTaskIdPinPut(
          authorization: authorization,
          taskId: id,
          body: gen.TaskPinRequest(pinned: pinned),
        ),
      );
    } catch (error) {
      throw FieldApiMapping.failure(error);
    }
  }

  final DateTime Function()? clock;
  final FieldApi api;
  final BusinessTime time;
  @override
  Future<OverviewPage> loadPage(
    int page, {
    Set<TaskStatus>? statuses,
    String? keyword,
    OverviewScope scope = OverviewScope.mine,
    OverviewPeriod period = OverviewPeriod.all,
    int? creatorId,
    int? responsibleUserId,
  }) async {
    if (statuses != null && statuses.isEmpty) {
      return const OverviewPage(items: [], total: 0, last: true);
    }
    final today = time.today(clock);
    final DateTime? start = switch (period) {
      OverviewPeriod.all => null,
      OverviewPeriod.today => today,
      OverviewPeriod.thisWeek => today.subtract(
        Duration(days: today.weekday - 1),
      ),
      OverviewPeriod.thisMonth => DateTime.utc(today.year, today.month),
    };
    final DateTime? end = switch (period) {
      OverviewPeriod.all => null,
      OverviewPeriod.today => today,
      OverviewPeriod.thisWeek => start!.add(const Duration(days: 6)),
      OverviewPeriod.thisMonth => DateTime.utc(today.year, today.month + 1, 0),
    };
    try {
      final raw = await api.invoke(
        (client, authorization) => client.apiTasksGet(
          authorization: authorization,
          page: page,
          size: 20,
          mineOnly: scope.mineOnly,
          personalOrder: true,
          creatorId: creatorId,
          responsibleUserId: responsibleUserId,
          rangeStart: start == null ? null : time.businessDayStartToApi(start),
          rangeEnd: end == null ? null : time.businessDayEndToApi(end),
          keyword: keyword == null || keyword.trim().isEmpty
              ? null
              : keyword.trim(),
          status:
              statuses == null || statuses.length == TaskStatus.values.length
              ? null
              : [
                  for (final status in TaskStatus.values)
                    if (statuses.contains(status))
                      switch (status) {
                        TaskStatus.pendingReview => 'PENDING_REVIEW',
                        TaskStatus.rejected => 'REJECTED',
                        TaskStatus.ongoing => 'IN_PROGRESS',
                        TaskStatus.closed => 'CLOSED',
                        TaskStatus.toBeClosed => 'TO_BE_CLOSED',
                      },
                ],
        ),
      );
      final data = FieldApiMapping.mapOf(raw, 'tasks');
      final items = FieldApiMapping.decodeItems(
        data,
        gen.TaskSummaryResponse.fromJson,
        'tasks',
      );
      final total = data['total'];
      if (total is! int || total < 0) {
        throw AppFailure.malformedResponse(developerDetail: 'tasks.total 无效');
      }
      final last = FieldApiMapping.lastOf(data['last'], 'tasks.last');
      if (!last && items.isEmpty) {
        throw AppFailure.malformedResponse(developerDetail: '任务非末页为空');
      }
      final result = <OverviewTask>[];
      final names = <int, Future<String?>>{};
      Future<String?> nameOf(int id) => names.putIfAbsent(id, () async {
        try {
          final raw = await api.invoke(
            (client, authorization) => client.apiUsersUserIdGet(
              authorization: authorization,
              userId: id,
            ),
          );
          final person = FieldApiMapping.decode(
            raw,
            gen.Detail.fromJson,
            'user',
          );
          return FieldApiMapping.cleanText(person.realName) ??
              FieldApiMapping.cleanText(person.username);
        } catch (error) {
          final failure = FieldApiMapping.failure(error);
          if (failure.kind == FailureKind.unauthorized) rethrow;
          return null;
        }
      });
      for (var start = 0; start < items.length; start += 4) {
        result.addAll(
          await Future.wait(
            items.skip(start).take(4).map((item) async {
              final id = FieldApiMapping.idOf(item.id, 'task.id');
              final status = FieldApiMapping.taskStatus(item.status);
              if (status == null || item.endTime == null) {
                throw AppFailure.malformedResponse(
                  developerDetail: '任务状态或截止时间无效',
                );
              }
              TaskDetailView? detail;
              String? detailError;
              try {
                final raw = await api.invoke(
                  (client, authorization) => client.apiTasksTaskIdGet(
                    authorization: authorization,
                    taskId: item.id!,
                  ),
                );
                final task = FieldApiMapping.decode(
                  raw,
                  gen.TaskDetailResponse.fromJson,
                  'task',
                );
                final detailStatus = FieldApiMapping.taskStatus(task.status);
                if (task.id != item.id ||
                    task.creatorId == null ||
                    task.responsibleUserId == null ||
                    task.departmentId == null ||
                    task.startTime == null ||
                    task.endTime == null ||
                    detailStatus == null) {
                  throw AppFailure.malformedResponse(
                    developerDetail: '任务详情字段不完整或 ID 不一致',
                  );
                }
                Future<TaskPerson> personOf(int userId) async {
                  final name = await nameOf(userId);
                  if (name == null) detailError = '部分人员姓名读取失败';
                  return TaskPerson(id: '$userId', name: name ?? '姓名不可用');
                }

                final people = <TaskPerson>[];
                // Sequential within each task bounds concurrent user reads too.
                for (final userId in task.assigneeIds ?? <int>[]) {
                  people.add(await personOf(userId));
                }
                detail = TaskDetailView(
                  id: id,
                  name: task.name ?? '',
                  status: detailStatus,
                  detail: task.detail ?? '',
                  startAt: time.dateOfApiInstant(
                    task.startTime!,
                    field: 'task.startTime',
                  ),
                  deadline: time.dateOfApiInstant(
                    task.endTime!,
                    field: 'task.endTime',
                  ),
                  // 总表不展示创建人，也不为其发起额外的用户资料请求。
                  creator: TaskPerson(id: '${task.creatorId}', name: ''),
                  responsible: await personOf(task.responsibleUserId!),
                  departmentId: task.departmentId,
                  assignees: people,
                  viewerRole: TaskViewerRole.other,
                );
              } catch (error) {
                final failure = FieldApiMapping.failure(error);
                // A removed/revoked task must never survive as a cached card.
                if (failure.kind == FailureKind.forbidden ||
                    failure.kind == FailureKind.notFound) {
                  return null;
                }
                if (failure.kind == FailureKind.unauthorized) {
                  throw failure;
                }
                detailError = failure.userMessage;
              }
              final resolvedStatus = detail?.status ?? status;
              // 摘要与详情之间状态可能已经变化（例如另一位审核人刚通过）。
              // 以详情后的最终状态复核所选状态，避免已变化的任务留在旧筛选
              // 结果里；未选状态时（statuses 为 null）不限制。
              if (statuses != null && !statuses.contains(resolvedStatus)) {
                return null;
              }
              return OverviewTask(
                tags: FieldApiMapping.tagLabels(item.tags),
                id: id,
                pinned: item.pinned ?? false,
                name: detail?.name ?? item.name ?? '',
                status: resolvedStatus,
                deadline:
                    detail?.deadline ??
                    time.dateOfApiInstant(item.endTime!, field: 'task.endTime'),
                detail: detail,
                detailError: detailError,
              );
            }),
          ).then((entries) => entries.whereType<OverviewTask>()),
        );
      }
      return OverviewPage(items: result, total: total, last: last);
    } catch (error) {
      throw FieldApiMapping.failure(error);
    }
  }
}
