import 'package:pandora_actions/core/api/generated/openapi.swagger.dart' as gen;
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/ui/task_status.dart';

import '../../../api/field_api.dart';
import '../../../api/field_api_mapping.dart';
import '../calendar_models.dart';
import '../calendar_repository.dart';

/// 视图页对 `GET /api/tasks` 的真实读取适配器。
///
/// 后端任务集合读取只接受状态、页码与页大小，没有日期范围参数。因此本适配
/// 器按契约分页读取当前用户可见任务，再在客户端按 `[startTime, endTime]` 与
/// 查询范围求交。过滤后分页仍严格按 offset/limit 返回，`hasMore` 来自过滤后
/// 的真实条数，不靠“本页是否满页”猜。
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
      final List<CalendarTask> all = await _readAllVisibleTasks();
      final List<CalendarTask> filtered = all
          .where((CalendarTask task) => task.intersects(query.start, query.end))
          .toList(growable: false);
      final int end = (query.offset + query.limit).clamp(0, filtered.length);
      final List<CalendarTask> page = query.offset >= filtered.length
          ? const <CalendarTask>[]
          : filtered.sublist(query.offset, end);
      return CalendarTaskPage(
        tasks: List<CalendarTask>.unmodifiable(page),
        hasMore: end < filtered.length,
        total: filtered.length,
      );
    } catch (error) {
      throw _failure(error);
    }
  }

  Future<List<CalendarTask>> _readAllVisibleTasks() async {
    final List<CalendarTask> collected = <CalendarTask>[];
    for (int page = 0; page < maxBackendPages; page++) {
      final Object? raw = await api.invoke(
        (client, authorization) => client.apiTasksGet(
          authorization: authorization,
          page: page,
          size: 100,
        ),
      );
      final Map<String, dynamic> data = FieldApiMapping.mapOf(raw, 'tasks');
      final List<gen.TaskSummaryResponse> items =
          FieldApiMapping.decodeItems<gen.TaskSummaryResponse>(
            data,
            gen.TaskSummaryResponse.fromJson,
            'tasks',
          );
      for (final gen.TaskSummaryResponse item in items) {
        collected.add(_task(item));
      }
      if (FieldApiMapping.lastOf(data['last'], 'tasks.last')) {
        return collected;
      }
    }
    throw AppFailure.backendUnavailable(
      message: '任务较多，暂时无法完整读取视图。',
      developerDetail: '任务集合超过 $maxBackendPages 页仍未到达 last=true。',
    );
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
      // 任务列表契约只返回 creatorId，不返回姓名/关联人姓名。
      // 日视图需要的人员层级如实显示缺失，不从 id 编造姓名。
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
