import 'package:pandora_actions/core/api/generated/openapi.swagger.dart' as gen;
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/ui/task_status.dart';

import '../../../api/field_api.dart';
import '../../../api/field_api_mapping.dart';
import '../calendar_models.dart';
import '../calendar_repository.dart';

/// 视图页对 `GET /api/tasks` 的真实读取适配器。
///
/// 由服务端按日期交集过滤后分页，不扫描全部可见任务。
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
      int? total;
      final rangeEnd = DateTime(
        query.end.year,
        query.end.month,
        query.end.day + 1,
      ).subtract(const Duration(microseconds: 1));
      while (tasks.length < query.limit && !last) {
        final raw = await api.invoke(
          (client, authorization) => client.apiTasksGet(
            authorization: authorization,
            page: cursor ~/ size,
            size: size,
            rangeStart: DateTime(
              query.start.year,
              query.start.month,
              query.start.day,
            ),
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
      return CalendarTaskPage(
        tasks: List<CalendarTask>.unmodifiable(tasks),
        hasMore: total != null ? cursor < total : !last,
        total: total,
      );
    } catch (error) {
      throw _failure(error);
    }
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
