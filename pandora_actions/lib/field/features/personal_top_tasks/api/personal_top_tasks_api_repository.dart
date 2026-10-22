import 'package:pandora_actions/core/api/generated/openapi.swagger.dart' as gen;
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/ui/task_status.dart';

import '../../../api/field_api.dart';
import '../../../api/field_api_mapping.dart';
import '../personal_top_tasks_models.dart';
import '../personal_top_tasks_repository.dart';

/// 个人十大任务的真实读写适配器。
///
/// 端点：
/// * `GET /api/tasks/assigned/personal-top`
/// * `PUT /api/tasks/assigned/personal-top`
/// * `GET /api/tasks/assigned/candidates`
///
/// 后端写入要求显式 `displayOrder`（1..10），请求体使用 generated DTO；本层
/// 只把页面顺序转为该字段，并把服务端持久化后的名单作为唯一成功结果。
class PersonalTopTasksApiRepository implements PersonalTopTasksRepository {
  const PersonalTopTasksApiRepository(this.api);

  final FieldApi api;

  @override
  Future<PersonalTopTasksSnapshot> readMyTopTasks() async {
    try {
      final Object? raw = await api.invoke(
        (client, authorization) =>
            client.apiTasksAssignedPersonalTopGet(authorization: authorization),
      );
      final List<gen.PersonalTopTaskResponse> entries =
          FieldApiMapping.decodeList<gen.PersonalTopTaskResponse>(
            raw,
            gen.PersonalTopTaskResponse.fromJson,
            'tasks/assigned/personal-top',
          );
      final List<gen.PersonalTopTaskResponse> sorted =
          List<gen.PersonalTopTaskResponse>.of(entries)..sort(
            (gen.PersonalTopTaskResponse a, gen.PersonalTopTaskResponse b) =>
                (a.displayOrder ?? 0).compareTo(b.displayOrder ?? 0),
          );
      return PersonalTopTasksSnapshot(
        entries: <PersonalTopTaskSummary>[
          for (final gen.PersonalTopTaskResponse entry in sorted)
            _summary(_requireTask(entry)),
        ],
      );
    } catch (error) {
      throw _failure(error);
    }
  }

  @override
  Future<PersonalTopTasksCandidatePage> readCandidates({
    required int offset,
    required int limit,
  }) async {
    try {
      final int page = FieldApiMapping.pageOfOffset(offset, limit);
      final Object? raw = await api.invoke(
        (client, authorization) => client.apiTasksAssignedCandidatesGet(
          authorization: authorization,
          page: page,
          size: limit,
        ),
      );
      final Map<String, dynamic> data = FieldApiMapping.mapOf(
        raw,
        'tasks/assigned/candidates',
      );
      final List<gen.TaskSummaryResponse> items =
          FieldApiMapping.decodeItems<gen.TaskSummaryResponse>(
            data,
            gen.TaskSummaryResponse.fromJson,
            'tasks/assigned/candidates',
          );
      final bool last = FieldApiMapping.lastOf(
        data['last'],
        'tasks/assigned/candidates.last',
      );
      return PersonalTopTasksCandidatePage(
        items: <PersonalTopTaskSummary>[
          for (final gen.TaskSummaryResponse task in items) _summary(task),
        ],
        hasMore: !last,
        total: FieldApiMapping.intOrNull(data['total']),
      );
    } catch (error) {
      throw _failure(error);
    }
  }

  @override
  Future<PersonalTopTasksSnapshot> saveMyTopTasks(
    List<String> orderedTaskIds,
  ) async {
    try {
      final List<gen.Entry> entries = <gen.Entry>[];
      for (int index = 0; index < orderedTaskIds.length; index++) {
        final int? taskId = int.tryParse(orderedTaskIds[index]);
        if (taskId == null || taskId <= 0) {
          throw const PersonalTopTasksFailure(
            kind: PersonalTopTasksFailureKind.validation,
            message: '名单中有任务无效，本次保存未生效。',
            code: 'VALIDATION_FAILED',
          );
        }
        entries.add(gen.Entry(displayOrder: index + 1, taskId: taskId));
      }
      final Object? raw = await api.invoke(
        (client, authorization) => client.apiTasksAssignedPersonalTopPut(
          authorization: authorization,
          body: gen.PersonalTopTasksRequest(entries: entries),
        ),
      );
      final List<gen.PersonalTopTaskResponse> saved =
          FieldApiMapping.decodeList<gen.PersonalTopTaskResponse>(
            raw,
            gen.PersonalTopTaskResponse.fromJson,
            'tasks/assigned/personal-top 写入结果',
          );
      final List<gen.PersonalTopTaskResponse> sorted =
          List<gen.PersonalTopTaskResponse>.of(saved)..sort(
            (gen.PersonalTopTaskResponse a, gen.PersonalTopTaskResponse b) =>
                (a.displayOrder ?? 0).compareTo(b.displayOrder ?? 0),
          );
      return PersonalTopTasksSnapshot(
        entries: <PersonalTopTaskSummary>[
          for (final gen.PersonalTopTaskResponse entry in sorted)
            _summary(_requireTask(entry)),
        ],
      );
    } catch (error) {
      throw _failure(error);
    }
  }

  gen.TaskSummaryResponse _requireTask(gen.PersonalTopTaskResponse entry) {
    final gen.TaskSummaryResponse? task = entry.task;
    if (task == null) {
      throw AppFailure.malformedResponse(developerDetail: '个人十大任务条目缺少 task。');
    }
    return task;
  }

  PersonalTopTaskSummary _summary(gen.TaskSummaryResponse raw) {
    final TaskStatus? status = FieldApiMapping.taskStatus(raw.status);
    return PersonalTopTaskSummary(
      tagColorHex: FieldApiMapping.firstTagHex(raw.tags),
      taskId: FieldApiMapping.idOf(raw.id, 'tasks[].id'),
      title: raw.name ?? '',
      status: status,
      statusLabel: raw.status?.value,
    );
  }

  PersonalTopTasksFailure _failure(Object error) {
    if (error is PersonalTopTasksFailure) return error;
    final AppFailure failure = FieldApiMapping.failure(error);
    final PersonalTopTasksFailureKind kind = switch (failure.kind) {
      FailureKind.forbidden => PersonalTopTasksFailureKind.denied,
      FailureKind.unauthorized => PersonalTopTasksFailureKind.denied,
      FailureKind.notFound => PersonalTopTasksFailureKind.notFound,
      FailureKind.conflict => PersonalTopTasksFailureKind.conflict,
      FailureKind.validation => PersonalTopTasksFailureKind.validation,
      _ => PersonalTopTasksFailureKind.unknown,
    };
    return PersonalTopTasksFailure(
      kind: kind,
      message: failure.fieldUserMessage,
      code: failure.code,
    );
  }
}
