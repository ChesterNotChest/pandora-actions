import 'package:pandora_actions/core/api/generated/openapi.swagger.dart' as gen;
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/time/business_time.dart';
import 'package:pandora_actions/core/ui/task_status.dart';

import '../../../api/field_api.dart';
import '../../../api/field_api_mapping.dart';
import '../ai_analysis_models.dart';
import '../ai_analysis_repository.dart';
import '../ai_month.dart';

/// 报告读取/重试共用的映射结果。
typedef _ReportRead = ({
  AiReport? report,
  AiGenerationFailure? failure,
  AiGenerationState state,
  bool canRetry,
});

/// AI 分析页的真实读取适配器。
///
/// * 报告：`GET /api/ai/reports?date=YYYY-MM-DD`（本人，不传 holderId）
/// * 任务客观数据：`GET /api/tasks/assigned/candidates` 分页读取本人有效关联
///   且可查看的任务（`backend--task-user`），**不**读取当前用户可见的全部任务，
///   也不使用未按本人收窄的全公司完成率聚合；
/// * 日志客观数据：`GET /api/journals` 读取本人当月记录
/// * 受限重试：`POST /api/ai/reports/retry`（仅认证头，无 body/holder/date/target）
///
/// 读取结果中的 `lastAttempt.outcome` 与 `canRetry` 按服务端值映射；报告归属日期
/// 用服务端 `reportDate`，`generatedAt` 只是落库时间戳，不改写日期概念。
/// 重试入队后的 `IN_PROGRESS` 不会被说成已生成。
///
/// 任务接口没有月份参数：页面按所选自然月在前端归属，切换月份不重新读取。
/// 缺席（ABSENT）是读取成功，不抛 404；生成失败来自 lastAttempt，不会被
/// 说成本次结果，也不会覆盖旧报告日期。共享层返回普通 JSON，本适配器逐层
/// 用生成 DTO 的 `fromJson` 转换并验证数组形状。
class AiAnalysisApiRepository implements AiAnalysisRepository {
  AiAnalysisApiRepository(this.api, {BusinessTime? time})
    : time = time ?? BusinessTime.fromEnvironment();

  final FieldApi api;

  /// 统一业务时区编解码。
  final BusinessTime time;

  @override
  Future<AiAnalysisSnapshot> load({required DateTime now}) async {
    final DateTime businessToday = time.dateOfInstant(now);
    final Future<_ReportRead> reportFuture = _readReport(businessToday);
    final Future<List<AiTaskRecord>> tasksFuture = _readTasks();
    final Future<List<AiJournalRecord>> journalsFuture = _readJournals(
      businessToday,
    );
    final List<Object?> results = await Future.wait<Object?>(<Future<Object?>>[
      reportFuture,
      tasksFuture,
      journalsFuture,
    ]);
    final _ReportRead report = results[0]! as _ReportRead;
    final List<AiTaskRecord> tasks = results[1]! as List<AiTaskRecord>;
    final List<AiJournalRecord> journals = results[2]! as List<AiJournalRecord>;
    return AiAnalysisSnapshot(
      tasks: tasks,
      journals: journals,
      report: report.report,
      generationFailure: report.failure,
      generationState: report.state,
      canRetry: report.canRetry,
    );
  }

  @override
  Future<AiRetryResult> retry({required DateTime now}) async {
    // 生成客户端已导出：POST 无 body、holder、date 或 target 参数，
    // 目标由服务端按认证身份与东八区今天推导。
    final Object? raw = await api.invoke(
      (client, authorization) =>
          client.apiAiReportsRetryPost(authorization: authorization),
    );
    final gen.ReportReadResult data =
        FieldApiMapping.decode<gen.ReportReadResult>(
          raw,
          gen.ReportReadResult.fromJson,
          'ai/reports/retry',
        );
    final _ReportRead mapped = _mapReport(data);
    return AiRetryResult(
      report: mapped.report,
      generationFailure: mapped.failure,
      generationState: mapped.state,
      canRetry: mapped.canRetry,
    );
  }

  Future<_ReportRead> _readReport(DateTime day) async {
    final Object? raw = await api.invoke(
      (client, authorization) => client.apiAiReportsGet(
        authorization: authorization,
        date: time.dateToApi(day),
      ),
    );
    final gen.ReportReadResult data =
        FieldApiMapping.decode<gen.ReportReadResult>(
          raw,
          gen.ReportReadResult.fromJson,
          'ai/reports',
        );
    return _mapReport(data);
  }

  _ReportRead _mapReport(gen.ReportReadResult data) {
    final String? status = data.status;
    if (status != 'ABSENT' && status != 'AVAILABLE') {
      throw AppFailure.malformedResponse(
        developerDetail: 'AI 报告状态未知：status=$status。',
      );
    }
    // reportDate 是报告归属的业务日期（缺席时是查询日期）；
    // generatedAt 只是最近成功落库时间戳，跨午夜时可能已是次日，不能拿来
    // 改写报告归属日期。
    AiReport? report;
    if (status == 'AVAILABLE') {
      if (data.report == null || data.reportDate == null) {
        throw AppFailure.malformedResponse(
          developerDetail: 'AI 报告状态为 AVAILABLE 但缺少内容或 reportDate。',
        );
      }
      report = AiReport(
        reportDate: _dayOfDate(data.reportDate!),
        portrait: data.report!.portrait,
        recentAdvice: data.report!.recentAdvice,
        careerAdvice: data.report!.careerAdvice,
      );
    }
    final gen.GenerationAttempt? attempt = data.lastAttempt;
    final AiGenerationState state = _generationState(attempt?.outcome);
    final AiGenerationFailure? failure = state == AiGenerationState.failed
        ? AiGenerationFailure(
            message:
                FieldApiMapping.cleanText(attempt?.reason) ??
                '本次报告生成失败，日志原文已保存。',
            code: attempt?.outcome,
            // failedAt 只采用尝试自身时间；没有就不猜查询日。
            failedAt: attempt?.at == null
                ? null
                : _dayOfInstant(time.parseInstant(attempt!.at!)),
          )
        : null;
    return (
      report: report,
      failure: failure,
      state: state,
      canRetry: data.canRetry ?? false,
    );
  }

  AiGenerationState _generationState(String? outcome) {
    switch (outcome) {
      case null:
        return AiGenerationState.absent;
      case 'IN_PROGRESS':
        return AiGenerationState.inProgress;
      case 'SUCCEEDED':
        return AiGenerationState.succeeded;
      case 'FAILED':
        return AiGenerationState.failed;
      case 'NO_CONTENT':
        return AiGenerationState.noContent;
      default:
        throw AppFailure.malformedResponse(
          developerDetail: 'AI 生成尝试状态未知：outcome=$outcome。',
        );
    }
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
            startAt: _wall(task.startTime),
            dueAt: _wall(task.endTime),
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
    final DateTime first = DateTime.utc(today.year, today.month, 1);
    final List<AiJournalRecord> records = <AiJournalRecord>[];
    for (int page = 0; page < 100; page++) {
      final Object? raw = await api.invoke(
        (client, authorization) => client.apiJournalsGet(
          authorization: authorization,
          creatorId: creatorId,
          start: time.dateToApi(first),
          end: time.dateToApi(today),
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

  AiDay _dayOfDate(DateTime value) {
    final DateTime date = time.parseDate(value, field: 'reportDate');
    return AiDay(date.year, date.month, date.day);
  }

  AiDay _dayOfInstant(DateTime wall) => AiDay.fromWall(wall);

  /// API 时刻 → 业务墙钟；客观数据的月份归属直接使用墙钟组件。
  DateTime? _wall(DateTime? instant) {
    if (instant == null) return null;
    return time.parseInstant(instant);
  }
}
