import 'package:pandora_actions/core/api/generated/openapi.swagger.dart' as gen;
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/ui/task_status.dart';

import '../../../api/field_api.dart';
import '../../../api/field_api_mapping.dart';
import '../ai_analysis_models.dart';
import '../ai_analysis_repository.dart';
import '../ai_copy.dart';
import '../ai_month.dart';

/// AI 分析页的真实读取适配器。
///
/// * 报告：`GET /api/ai/reports?date=YYYY-MM-DD`（本人，不传 holderId）
/// * 任务客观数据：`GET /api/tasks/assigned/candidates` 分页读取本人有效关联
///   且可查看的任务（`backend--task-user`），**不**读取当前用户可见的全部任务，
///   也不使用未按本人收窄的全公司完成率聚合；
/// * 日志客观数据：`GET /api/journals` 读取本人当月记录
///
/// 生成重试端点与 `canRetry` 的生成客户端尚未导出；本适配器先显式返回不可用，
/// 不猜测 raw HTTP。客户端导出后再在此接线。
///
/// 任务接口没有月份参数：页面按所选自然月在前端归属，切换月份不重新读取。
/// 缺席（ABSENT）是读取成功，不抛 404；生成失败来自 lastAttempt，不会被
/// 说成本次结果，也不会覆盖旧报告日期。共享层返回普通 JSON，本适配器逐层
/// 用生成 DTO 的 `fromJson` 转换并验证数组形状。
class AiAnalysisApiRepository implements AiAnalysisRepository {
  const AiAnalysisApiRepository(this.api);

  final FieldApi api;

  @override
  Future<AiAnalysisSnapshot> load({required DateTime now}) async {
    final DateTime businessToday = FieldApiMapping.businessToday(now);
    final Future<({AiReport? report, AiGenerationFailure? failure})>
    reportFuture = _readReport(businessToday);
    final Future<List<AiTaskRecord>> tasksFuture = _readTasks();
    final Future<List<AiJournalRecord>> journalsFuture = _readJournals(
      businessToday,
    );
    final List<Object?> results = await Future.wait<Object?>(<Future<Object?>>[
      reportFuture,
      tasksFuture,
      journalsFuture,
    ]);
    final ({AiReport? report, AiGenerationFailure? failure}) report =
        results[0]! as ({AiReport? report, AiGenerationFailure? failure});
    final List<AiTaskRecord> tasks = results[1]! as List<AiTaskRecord>;
    final List<AiJournalRecord> journals = results[2]! as List<AiJournalRecord>;
    return AiAnalysisSnapshot(
      tasks: tasks,
      journals: journals,
      report: report.report,
      generationFailure: report.failure,
      // `canRetry` 属于报告读取结果的新派生字段；生成客户端导出前不猜测
      // raw JSON 或手写请求，先按不可重试处理，避免显示未经服务端确认的入口。
      canRetry: false,
    );
  }

  @override
  Future<AiRetryResult> retry({required DateTime now}) async {
    // 重试端点与 `canRetry` 的生成客户端尚未导出。这里显式失败，不猜测路径、
    // 不手写 HTTP、不修改生成器，也不返回伪造成功；客户端就绪后在此接线。
    throw AppFailure.backendUnavailable(
      message: AiCopy.serviceUnavailableMessage,
      developerDetail: 'AI 报告重试客户端尚未生成，暂未接入。',
    );
  }

  Future<({AiReport? report, AiGenerationFailure? failure})> _readReport(
    DateTime day,
  ) async {
    final Object? raw = await api.invoke(
      (client, authorization) => client.apiAiReportsGet(
        authorization: authorization,
        date: FieldApiMapping.isoDate(day),
      ),
    );
    final gen.ReportReadResult data =
        FieldApiMapping.decode<gen.ReportReadResult>(
          raw,
          gen.ReportReadResult.fromJson,
          'ai/reports',
        );
    final String? status = data.status;
    if (status != 'ABSENT' && status != 'AVAILABLE') {
      throw AppFailure.malformedResponse(
        developerDetail: 'AI 报告状态未知：status=$status。',
      );
    }
    final AiDay reportDay = data.reportDate == null
        ? _dayOf(day)
        : _dayOf(data.reportDate!);
    AiReport? report;
    if (status == 'AVAILABLE') {
      if (data.report == null) {
        throw AppFailure.malformedResponse(
          developerDetail: 'AI 报告状态为 AVAILABLE 但缺少内容。',
        );
      }
      report = AiReport(
        reportDate: reportDay,
        portrait: data.report!.portrait,
        recentAdvice: data.report!.recentAdvice,
        careerAdvice: data.report!.careerAdvice,
      );
    }
    final gen.GenerationAttempt? attempt = data.lastAttempt;
    final AiGenerationFailure? failure = attempt?.outcome == 'FAILED'
        ? AiGenerationFailure(
            message:
                FieldApiMapping.cleanText(attempt?.reason) ??
                '本次报告生成失败，日志原文已保存。',
            code: attempt?.outcome,
            failedAt: attempt?.at == null ? reportDay : _dayOf(attempt!.at!),
          )
        : null;
    return (report: report, failure: failure);
  }

  Future<List<AiTaskRecord>> _readTasks() async {
    final List<AiTaskRecord> records = <AiTaskRecord>[];
    // 服务端以「任务 id + 用户 id」为逻辑唯一键；客户端仍按任务 id 兜底去重，
    // 使同一任务的重复关联不会重复进入任务统计。
    final Set<String> seenTaskIds = <String>{};
    for (int page = 0; page < 100; page++) {
      final Object? raw = await api.invoke(
        (client, authorization) => client.apiTasksAssignedCandidatesGet(
          authorization: authorization,
          page: page,
          size: 100,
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
      for (final gen.TaskSummaryResponse task in items) {
        final String id = FieldApiMapping.idOf(
          task.id,
          'tasks/assigned/candidates[].id',
        );
        if (!seenTaskIds.add(id)) continue;

        final TaskStatus? status = FieldApiMapping.taskStatus(task.status);
        if (status == null) {
          throw AppFailure.malformedResponse(
            developerDetail: 'AI 客观数据遇到未知任务状态 ${task.status?.value}。',
          );
        }
        records.add(
          AiTaskRecord(
            id: id,
            title: task.name ?? '',
            status: status,
            startAt: _businessInstant(task.startTime),
            dueAt: _businessInstant(task.endTime),
          ),
        );
      }
      if (FieldApiMapping.lastOf(
        data['last'],
        'tasks/assigned/candidates.last',
      )) {
        return records;
      }
    }
    throw AppFailure.backendUnavailable(message: '本人任务较多，暂时无法完整读取 AI 客观数据。');
  }

  Future<List<AiJournalRecord>> _readJournals(DateTime today) async {
    final int creatorId = FieldApiMapping.requireUserId(api);
    final DateTime first = DateTime(today.year, today.month, 1);
    final List<AiJournalRecord> records = <AiJournalRecord>[];
    for (int page = 0; page < 100; page++) {
      final Object? raw = await api.invoke(
        (client, authorization) => client.apiJournalsGet(
          authorization: authorization,
          creatorId: creatorId,
          start: FieldApiMapping.isoDate(first),
          end: FieldApiMapping.isoDate(today),
          page: page,
          size: 100,
        ),
      );
      final Map<String, dynamic> data = FieldApiMapping.mapOf(raw, 'journals');
      final List<gen.JournalView> items =
          FieldApiMapping.decodeItems<gen.JournalView>(
            data,
            gen.JournalView.fromJson,
            'journals',
          );
      for (final gen.JournalView journal in items) {
        final DateTime? date = journal.date;
        if (date == null) {
          throw AppFailure.malformedResponse(
            developerDetail: 'AI 客观数据中的日志缺少日期。',
          );
        }
        records.add(
          AiJournalRecord(
            id: FieldApiMapping.idOf(journal.id, 'journals[].id'),
            date: AiDay(date.year, date.month, date.day),
          ),
        );
      }
      if (FieldApiMapping.lastOf(data['last'], 'journals.last')) return records;
    }
    throw AppFailure.backendUnavailable(message: '本月日志较多，暂时无法完整读取 AI 客观数据。');
  }

  AiDay _dayOf(DateTime value) => AiDay(value.year, value.month, value.day);

  /// 后端 `LocalDateTime` 是东八区墙上时间；客观数据的月份归属需要真实
  /// 时刻，因此按固定 +08:00 还原为 UTC，供现有东八区月份判定使用。
  DateTime? _businessInstant(DateTime? wall) {
    if (wall == null) return null;
    final DateTime asUtcWall = DateTime.utc(
      wall.year,
      wall.month,
      wall.day,
      wall.hour,
      wall.minute,
      wall.second,
      wall.millisecond,
      wall.microsecond,
    );
    return asUtcWall.subtract(const Duration(hours: 8));
  }
}
