import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:pandora_actions/core/api/generated/openapi.swagger.dart' as gen;
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/time/business_time.dart';
import 'package:pandora_actions/core/ui/task_status.dart';

import '../../../api/field_api.dart';
import '../../../api/field_api_mapping.dart';
import '../calendar_models.dart';
import '../calendar_repository.dart';

/// 视图页对 `GET /api/tasks` 的真实读取适配器。
///
/// 后端按 `rangeStart`/`rangeEnd` 的**闭区间交集**过滤任务，并在同一集合上
/// 执行权限、逻辑删除、状态、关联、排序、`total` 与分页。本适配器只把上层日粒度的
/// `offset/limit` 映射成后端 0 基 `page/size`，按需读取覆盖窗口的那几页；
/// 不再全量读取可见任务后在客户端按日期过滤。
///
/// 视图只呈现「我参与且已审核通过」的任务，因此每次请求固定带上：
/// - `status=IN_PROGRESS`、`status=TO_BE_CLOSED`、`status=CLOSED`：排除审核中与已驳回；
/// - `associatedOnly=true`：我是有效关联人（包括本人创建）。
class CalendarApiRepository implements FieldCalendarRepository {
  CalendarApiRepository(
    this.api, {
    BusinessTime? time,
    this.personScopeId,
    bool? conditionalReadsEnabled,
  }) : time = time ?? BusinessTime.fromEnvironment(),
       conditionalReadsEnabled = !kIsWeb && (conditionalReadsEnabled ?? true);

  final FieldApi api;

  /// API 时刻与业务日期的统一编解码。
  final BusinessTime time;

  /// Web 始终使用普通 GET；测试可显式模拟平台能力。
  final bool conditionalReadsEnabled;

  /// 目标员工视图：只读取与该人员有有效关联的任务。
  ///
  /// 非空时经生成客户端请求带 `associatedUserId`，且**不得**再带
  /// `associatedOnly=true`（后端将两者视为互斥参数并返回 400）。
  /// 为空时保持本人视图原行为。
  final String? personScopeId;

  /// 后端单页上限；超过时由本适配器拆成连续多页，绝不请求非法 size。
  static const int maxServerPageSize = 100;

  @override
  Future<CalendarTaskPage> readTasks(
    CalendarQuery query, {
    bool conditional = false,
  }) async {
    conditional = conditional && conditionalReadsEnabled;
    try {
      if (query.limit <= 0 || query.offset < 0) {
        throw AppFailure.malformedResponse(
          developerDetail:
              '非法日历分页：offset=${query.offset}, limit=${query.limit}。',
        );
      }

      // 上层日期是业务日历日：起始换算为业务 00:00 对应的 UTC 瞬时，
      // 结束覆盖最后一天完整微秒。后端按显式 UTC 瞬时过滤，闭区间不漏末刻。
      final DateTime startDay = _dayOf(query.start);
      final DateTime endDay = _dayOf(query.end);
      final String rangeStart = time.businessDayStartToApi(startDay);
      final String rangeEnd = time.businessDayEndToApi(endDay);

      final int pageSize = math.min(query.limit, maxServerPageSize);
      final List<gen.TaskSummaryResponse> selected =
          <gen.TaskSummaryResponse>[];
      int? total;
      int page = query.offset ~/ pageSize;
      int skip = query.offset % pageSize;
      int lastPageRemaining = 0;
      bool last = false;
      bool allNotModified = conditional;

      while (selected.length < query.limit && !last) {
        final result = await _readTaskPage(
          page: page,
          size: pageSize,
          rangeStart: rangeStart,
          rangeEnd: rangeEnd,
          conditional: conditional,
        );
        final data = result.data;
        allNotModified = allNotModified && result.notModified;
        final List<gen.TaskSummaryResponse> items =
            FieldApiMapping.decodeItems<gen.TaskSummaryResponse>(
              data,
              gen.TaskSummaryResponse.fromJson,
              'tasks',
            );
        final int? pageTotal = _totalOf(data);
        if (pageTotal != null) total = pageTotal;
        last = FieldApiMapping.lastOf(data['last'], 'tasks.last');

        if (skip >= items.length) {
          lastPageRemaining = 0;
          // offset 落在当前页之外，但服务端又说后面还有页：无法继续对齐，
          // 不靠猜条数把空页当成结果。
          if (!last) {
            throw AppFailure.malformedResponse(
              developerDetail:
                  '任务分页与 offset 不对齐：page=$page, size=$pageSize, '
                  'skip=$skip, items=${items.length}, last=false。',
            );
          }
        } else {
          final int take = math.min(
            items.length - skip,
            query.limit - selected.length,
          );
          selected.addAll(items.sublist(skip, skip + take));
          lastPageRemaining = items.length - skip - take;
        }

        if (selected.length >= query.limit || last) break;
        page += 1;
        skip = 0;
      }

      if (selected.length < query.limit && !last) {
        throw AppFailure.malformedResponse(
          developerDetail:
              '任务分页在 offset=${query.offset}, '
              'limit=${query.limit} 内未返回足够条目且未到末页。',
        );
      }

      // total 是服务端过滤后的总数；窗口末尾仍可能有同页未取条目，
      // 因此不能仅凭“本页是否满”或该页 last 推断窗口之后是否还有数据。
      final bool hasMore = total != null
          ? query.offset + selected.length < total
          : lastPageRemaining > 0 || !last;
      List<CalendarTask> tasks = selected.map(_task).toList(growable: false);
      // 月、周只消费任务摘要；日视图仅补全当前页，避免为整月逐条读取详情。
      if (time.dateToApi(startDay) == time.dateToApi(endDay)) {
        tasks = await _readPeople(tasks);
      }
      return CalendarTaskPage(
        tasks: List<CalendarTask>.unmodifiable(tasks),
        hasMore: hasMore,
        total: total,
        notModified: allNotModified,
      );
    } catch (error) {
      throw _failure(error);
    }
  }

  /// 视图页只读「已审核通过」的任务：状态边界由服务端过滤。
  static const List<String> _viewStatuses = <String>[
    'IN_PROGRESS',
    'TO_BE_CLOSED',
    'CLOSED',
  ];

  Future<({Map<String, dynamic> data, bool notModified})> _readTaskPage({
    required int page,
    required int size,
    required String rangeStart,
    required String rangeEnd,
    required bool conditional,
  }) async {
    final String? personId = personScopeId;
    final int? associatedUserId = personId == null
        ? null
        : int.tryParse(personId);
    if (personId != null &&
        (associatedUserId == null || associatedUserId <= 0)) {
      throw AppFailure.malformedResponse(
        developerDetail: '目标人员 id 不是正整数，不能读取关联任务。',
      );
    }
    final cacheKey = 'tasks:$rangeStart:$rangeEnd:$personId:$page:$size';
    final result = conditional
        ? await api.invokeConditional(
            cacheKey: cacheKey,
            request: (client, authorization, etag) => client.apiTasksGet(
              authorization: authorization,
              ifNoneMatch: etag,
              status: _viewStatuses,
              associatedOnly: associatedUserId == null ? true : null,
              associatedUserId: associatedUserId,
              page: page,
              size: size,
              rangeStart: rangeStart,
              rangeEnd: rangeEnd,
            ),
          )
        : null;
    final Object? raw = conditional
        ? result!.data
        : await api.invokeFull(
            cacheKey: cacheKey,
            request: (client, authorization) => client.apiTasksGet(
              authorization: authorization,
              status: _viewStatuses,
              // 目标视图只带 associatedUserId，互斥的 associatedOnly 保持 null。
              associatedOnly: associatedUserId == null ? true : null,
              associatedUserId: associatedUserId,
              page: page,
              size: size,
              rangeStart: rangeStart,
              rangeEnd: rangeEnd,
            ),
          );
    return (
      data: FieldApiMapping.mapOf(raw, 'tasks'),
      notModified: result?.notModified ?? false,
    );
  }

  DateTime _dayOf(DateTime value) => BusinessTime.dateOnly(value);

  /// `total` 是过滤后集合总数；缺失时保留 null，不拿本页条数推算。
  static int? _totalOf(Map<String, dynamic> page) {
    final Object? raw = page['total'];
    if (raw == null) return null;
    if (raw is! int || raw < 0) {
      throw AppFailure.malformedResponse(
        developerDetail: 'tasks.total 不是非负整数（实际 ${raw.runtimeType}）。',
      );
    }
    return raw;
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
              tagColorHex: task.tagColorHex,
              tagName: task.tagName,
              tags: task.tags,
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
    final ({String colorHex, String? name})? firstTag =
        FieldApiMapping.firstTagColorAndName(raw.tags);
    return CalendarTask(
      tags: FieldApiMapping.tagLabels(raw.tags),
      tagColorHex: firstTag?.colorHex,
      tagName: firstTag?.name,
      id: FieldApiMapping.idOf(raw.id, 'tasks[].id'),
      title: raw.name ?? '',
      // 保留完整业务墙钟（含时分），周时间网格据此按分钟定位；
      // parseInstant 已从绝对时刻换到业务时区，不能再做第二次偏移。
      start: time.parseInstant(start, field: 'tasks[].startTime'),
      end: time.parseInstant(end, field: 'tasks[].endTime'),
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
      FailureKind.network => CalendarFailureKind.network,
      _ => CalendarFailureKind.unknown,
    };
    return CalendarFailure(kind, failure.fieldUserMessage, code: failure.code);
  }
}
