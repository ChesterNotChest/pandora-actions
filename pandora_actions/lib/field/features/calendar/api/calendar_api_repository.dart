import 'package:pandora_actions/core/api/generated/openapi.swagger.dart' as gen;
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/ui/task_status.dart';

import '../../../api/field_api.dart';
import '../../../api/field_api_mapping.dart';
import '../calendar_models.dart';
import '../calendar_repository.dart';

/// 视图页对 `GET /api/tasks` 的真实读取适配器。
///
/// 由服务端按日期交集过滤后分页，不扫描全部可见任务；日视图只对当前页补全
/// 任务详情与人员姓名，月、周不逐条读取详情。
class CalendarApiRepository implements FieldCalendarRepository {
  const CalendarApiRepository(this.api);

  final FieldApi api;

  static const int maxBackendPages = 100;

  @override
  Future<CalendarTaskPage> readTasks(CalendarQuery query) async {
    try {
      if (query.limit <= 0 || query.offset < 0) {
        throw AppFailure.malformedResponse(
          developerDetail:
              '非法日历分页：offset=${query.offset}, limit=${query.limit}。',
        );
      }
      final tasks = <CalendarTask>[];
      final size = query.limit.clamp(1, 100);
      var cursor = query.offset;
      var last = false;
      var pages = 0;
      int? total;
      // 生成客户端把 DateTime 查询参数序列化为 UTC ISO；后端 /api/tasks
      // 按 LocalDateTime 解析并忽略时区后缀。这里用 UTC 承载同一组业务墙钟
      // 分量，避免东八区日期被换算到前一天。
      final rangeStart = DateTime.utc(
        query.start.year,
        query.start.month,
        query.start.day,
      );
      final rangeEnd = DateTime.utc(
        query.end.year,
        query.end.month,
        query.end.day + 1,
      ).subtract(const Duration(microseconds: 1));
      while (tasks.length < query.limit && !last) {
        if (pages++ >= maxBackendPages) {
          throw AppFailure.backendUnavailable(
            message: '任务较多，暂时无法完整读取视图。',
            developerDetail: '任务集合超过 $maxBackendPages 页仍未满足分页请求。',
          );
        }
        final raw = await api.invoke(
          (client, authorization) => client.apiTasksGet(
            authorization: authorization,
            page: cursor ~/ size,
            size: size,
            rangeStart: rangeStart,
            rangeEnd: rangeEnd,
          ),
        );
        final data = FieldApiMapping.mapOf(raw, 'tasks');
        final items = FieldApiMapping.decodeItems<gen.TaskSummaryResponse>(
          data,
          gen.TaskSummaryResponse.fromJson,
          'tasks',
        );
        final skip = cursor % size;
        final selected = items
            .skip(skip)
            .take(query.limit - tasks.length)
            .toList();
        tasks.addAll(selected.map(_task));
        cursor += selected.length;
        last = FieldApiMapping.lastOf(data['last'], 'tasks.last');
        total = (data['total'] as num?)?.toInt();
        if (selected.isEmpty && !last) {
          throw AppFailure.malformedResponse(developerDetail: '日历任务返回空页但未结束。');
        }
      }
      List<CalendarTask> page = tasks;
      // 月、周只消费任务摘要；日视图仅补全当前页，避免为整月逐条读取详情。
      if (FieldApiMapping.isoDate(query.start) ==
          FieldApiMapping.isoDate(query.end)) {
        page = await _readPeople(page);
      }
      return CalendarTaskPage(
        tasks: List<CalendarTask>.unmodifiable(page),
        hasMore: total != null ? cursor < total : !last,
        total: total,
      );
    } catch (error) {
      throw _failure(error);
    }
  }

  Future<List<CalendarTask>> _readPeople(List<CalendarTask> tasks) async {
    // 只在本次读取内合并相同用户请求；刷新能看到新姓名，且不跨会话保留资料。
    final Map<int, Future<String?>> names = <int, Future<String?>>{};
    Future<String?> nameOf(int id) => names.putIfAbsent(id, () async {
      try {
        final Object? raw = await api.invoke(
          (client, authorization) => client.apiUsersUserIdGet(
            authorization: authorization,
            userId: id,
          ),
        );
        final gen.Detail user = FieldApiMapping.decode<gen.Detail>(
          raw,
          gen.Detail.fromJson,
          'users/{userId}',
        );
        if (user.userId != id) {
          throw AppFailure.malformedResponse(
            developerDetail: '人员详情返回了不同的 userId。',
          );
        }
        return FieldApiMapping.cleanText(user.realName) ??
            FieldApiMapping.cleanText(user.username);
      } on AppFailure catch (error) {
        if (error.kind == FailureKind.unauthorized) rethrow;
        return null;
      } catch (_) {
        return null;
      }
    });

    // 单个日期可能任务很多，限制同时读取的任务详情数量。
    final List<CalendarTask> result = <CalendarTask>[];
    for (int start = 0; start < tasks.length; start += 4) {
      final int end = (start + 4).clamp(0, tasks.length);
      result.addAll(
        await Future.wait(
          tasks.sublist(start, end).map((task) async {
            String? creatorName;
            final List<String> assigneeNames = <String>[];
            bool loaded = false;
            bool failed = false;
            String? creatorId = task.creatorId;
            try {
              final int id = int.parse(task.id);
              final Object? raw = await api.invoke(
                (client, authorization) => client.apiTasksTaskIdGet(
                  authorization: authorization,
                  taskId: id,
                ),
              );
              final Map<String, dynamic> data = FieldApiMapping.mapOf(
                raw,
                'tasks/{id}',
              );
              // 保留生成契约的名单语义；读取失败则不标记 peopleLoaded。
              if (data['assigneeIds'] is! List) {
                throw AppFailure.malformedResponse(
                  developerDetail: '任务详情缺少明确的 assigneeIds 名单。',
                );
              }
              final gen.TaskDetailResponse detail =
                  FieldApiMapping.decode<gen.TaskDetailResponse>(
                    raw,
                    gen.TaskDetailResponse.fromJson,
                    'tasks/{id}',
                  );
              if (detail.id != id ||
                  detail.creatorId == null ||
                  detail.assigneeIds == null) {
                throw AppFailure.malformedResponse(
                  developerDetail: '任务详情的标识或人员关系不完整。',
                );
              }
              creatorId = '${detail.creatorId}';
              final List<int> ids = detail.assigneeIds!.toSet().toList();
              // 分批查询，不能让一个大关联人集合产生无界并发。
              final Set<int> people = <int>{detail.creatorId!, ...ids};
              final Map<int, String?> resolved = <int, String?>{};
              final List<int> unique = people.toList();
              for (int offset = 0; offset < unique.length; offset += 4) {
                final List<int> batch = unique.sublist(
                  offset,
                  (offset + 4).clamp(0, unique.length),
                );
                final List<String?> values = await Future.wait(
                  batch.map(nameOf),
                );
                for (int index = 0; index < batch.length; index++) {
                  resolved[batch[index]] = values[index];
                }
              }
              creatorName = resolved[detail.creatorId];
              for (final int id in ids) {
                final String? name = resolved[id];
                if (name != null) assigneeNames.add(name);
              }
              loaded = true;
              failed = resolved.values.any((name) => name == null);
            } on AppFailure catch (error) {
              if (error.kind == FailureKind.unauthorized) rethrow;
              failed = true;
            } catch (_) {
              failed = true;
            }
            return CalendarTask(
              id: task.id,
              title: task.title,
              start: task.start,
              end: task.end,
              status: task.status,
              rawStatus: task.rawStatus,
              createdAt: task.createdAt,
              creatorId: creatorId,
              creatorName: creatorName,
              assigneeNames: assigneeNames,
              peopleLoaded: loaded,
              peopleReadFailed: failed,
            );
          }),
        ),
      );
    }
    return result;
  }

  CalendarTask _task(gen.TaskSummaryResponse raw) {
    final TaskStatus? parsed = FieldApiMapping.taskStatus(raw.status);
    final String? rawStatus = raw.status?.value;
    final DateTime? start = raw.startTime;
    final DateTime? end = raw.endTime;
    if (start == null || end == null) {
      throw AppFailure.malformedResponse(
        developerDetail: '任务 ${raw.id} 缺少起止时间；视图不能为它猜一个日期。',
      );
    }
    return CalendarTask(
      id: FieldApiMapping.idOf(raw.id, 'tasks[].id'),
      title: raw.name ?? '',
      start: FieldApiMapping.businessDateOf(start),
      end: FieldApiMapping.businessDateOf(end),
      status: parsed,
      rawStatus: rawStatus,
      // 姓名与接收人由日视图当前页继续读取详情和用户资料，不改写 API 契约。
      creatorId: raw.creatorId?.toString(),
    );
  }

  CalendarFailure _failure(Object error) {
    if (error is CalendarFailure) return error;
    if (error is CalendarUnavailable) {
      return CalendarFailure.from(error);
    }
    final AppFailure failure = FieldApiMapping.failure(error);
    final CalendarFailureKind kind = switch (failure.kind) {
      FailureKind.forbidden => CalendarFailureKind.denied,
      FailureKind.unauthorized => CalendarFailureKind.denied,
      FailureKind.timeout => CalendarFailureKind.timeout,
      _ => CalendarFailureKind.unknown,
    };
    return CalendarFailure(kind, failure.fieldUserMessage, code: failure.code);
  }
}
