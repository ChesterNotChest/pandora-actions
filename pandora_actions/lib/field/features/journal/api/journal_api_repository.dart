import 'package:pandora_actions/core/api/backend_api.dart';
import 'package:pandora_actions/core/api/generated/openapi.swagger.dart' as gen;
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/ui/task_status.dart';

import '../../../api/field_api.dart';
import '../../../api/field_api_mapping.dart';
import '../domain/journal_draft.dart';
import '../domain/journal_entry.dart';
import '../domain/journal_failure.dart';
import '../domain/journal_page.dart';
import '../domain/journal_repository.dart';
import '../domain/journal_task_ref.dart';
import 'journal_content_codec.dart';

/// 个人日志对现有后端 controller 的真实适配器。
///
/// 端点：
/// * 当天/历史读取 `GET /api/journals`（0 基页码）
/// * 全文 `GET /api/journals/{id}`
/// * 保存/重写 `PUT /api/journals/daily`、`PUT /api/journals/{id}`
/// * 引用候选 `GET /api/tasks/assigned/candidates`（只读候选；选定结果由
///   [JournalContentCodec] 写入同一篇原文，不伪造服务端关系）
///
/// 共享 `BackendApi.invoke` 返回普通 JSON；这里逐层调用生成 DTO 的
/// `fromJson`，任何形状错误都让读取失败而不是过滤成空。
class JournalApiRepository implements JournalRepository {
  JournalApiRepository(this.api, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final FieldApi api;
  final DateTime Function() _clock;

  /// 历史查询下界。后端日期范围是必填项，没有“无起点”读取；使用 MySQL
  /// DATE 支持的最早日期，而不是把“全部历史”猜成最近一年。
  static const String historyStart = '1000-01-01';

  DateTime get _today => FieldApiMapping.businessToday(_clock());

  int get _creatorId => FieldApiMapping.requireUserId(api);

  @override
  Future<JournalEntry?> loadTodayJournal() async {
    try {
      final DateTime today = _today;
      final String date = FieldApiMapping.isoDate(today);
      final gen.PageResultJournalView page = await _page(
        creatorId: _creatorId,
        start: date,
        end: date,
        page: 0,
        size: 1,
      );
      final List<gen.JournalView> items =
          page.items ?? const <gen.JournalView>[];
      return items.isEmpty ? null : _entry(items.first);
    } catch (error) {
      throw _failure(error);
    }
  }

  @override
  Future<JournalEntry> loadJournal(String journalId) async {
    try {
      final int? id = int.tryParse(journalId);
      if (id == null || id <= 0) {
        throw const JournalFailure(JournalFailureKind.notFound, '这条日志不存在。');
      }
      final Object? raw = await api.invoke(
        (client, authorization) =>
            client.apiJournalsIdGet(authorization: authorization, id: id),
      );
      return _entry(
        FieldApiMapping.decode<gen.JournalView>(
          raw,
          gen.JournalView.fromJson,
          'journals/{id}',
        ),
      );
    } catch (error) {
      throw _failure(error);
    }
  }

  @override
  Future<JournalPage<JournalSummary>> listJournalHistory({
    required int offset,
    required int limit,
  }) async {
    try {
      final int pageIndex = FieldApiMapping.pageOfOffset(offset, limit);
      final gen.PageResultJournalView page = await _page(
        creatorId: _creatorId,
        start: historyStart,
        end: FieldApiMapping.isoDate(_today),
        page: pageIndex,
        size: limit,
      );
      final List<gen.JournalView> items =
          page.items ?? const <gen.JournalView>[];
      return JournalPage<JournalSummary>(
        items: <JournalSummary>[
          for (final gen.JournalView item in items) _summary(item),
        ],
        hasMore: !FieldApiMapping.lastOf(page.last, 'journals.last'),
        total: page.total,
      );
    } catch (error) {
      throw _failure(error);
    }
  }

  @override
  Future<JournalSaveResult> saveTodayJournal(JournalDraft draft) async {
    try {
      final Object? raw = await api.invoke(
        (client, authorization) => client.apiJournalsDailyPut(
          authorization: authorization,
          body: gen.JournalWrite(
            creatorId: _creatorId,
            date: _today,
            content: JournalContentCodec.encode(draft),
          ),
        ),
      );
      return _saveResult(raw, failure: null);
    } on AppFailure catch (failure) {
      // 共享层已把非空失败 data 放进 cause 的 BackendFailurePayload。
      // 原文已保存 + 报告失败属于服务端明确声明的部分成功，必须按
      // data.saved/journal/generation 识别，不能靠重读正文猜。
      final Map<String, dynamic>? data = _failureData(failure);
      if (data != null) {
        final JournalSaveResult? partial = _partialSaveResult(
          data,
          failure: failure,
        );
        if (partial != null) return partial;
      }
      throw _failure(failure);
    } catch (error) {
      throw _failure(error);
    }
  }

  @override
  Future<JournalPage<JournalTaskRef>> listReferenceableTasks({
    required int offset,
    required int limit,
  }) async {
    try {
      final int pageIndex = FieldApiMapping.pageOfOffset(offset, limit);
      final Object? raw = await api.invoke(
        (client, authorization) => client.apiTasksAssignedCandidatesGet(
          authorization: authorization,
          page: pageIndex,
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
      return JournalPage<JournalTaskRef>(
        items: <JournalTaskRef>[
          for (final gen.TaskSummaryResponse task in items) _taskRef(task),
        ],
        hasMore: !FieldApiMapping.lastOf(
          data['last'],
          'tasks/assigned/candidates.last',
        ),
        total: FieldApiMapping.intOrNull(data['total']),
      );
    } catch (error) {
      throw _failure(error);
    }
  }

  Future<gen.PageResultJournalView> _page({
    required int creatorId,
    required String start,
    required String end,
    required int page,
    required int size,
  }) async {
    final Object? raw = await api.invoke(
      (client, authorization) => client.apiJournalsGet(
        authorization: authorization,
        creatorId: creatorId,
        start: start,
        end: end,
        page: page,
        size: size,
      ),
    );
    final Map<String, dynamic> data = FieldApiMapping.mapOf(raw, 'journals');
    final List<gen.JournalView> items =
        FieldApiMapping.decodeItems<gen.JournalView>(
          data,
          gen.JournalView.fromJson,
          'journals',
        );
    return gen.PageResultJournalView(
      items: items,
      page: FieldApiMapping.intOrNull(data['page']),
      size: FieldApiMapping.intOrNull(data['size']),
      total: FieldApiMapping.intOrNull(data['total']),
      last: FieldApiMapping.lastOf(data['last'], 'journals.last'),
    );
  }

  JournalEntry _entry(gen.JournalView raw) {
    final DateTime? date = raw.date;
    if (date == null) {
      throw AppFailure.malformedResponse(
        developerDetail: '日志 ${raw.id} 缺少业务日期。',
      );
    }
    final JournalDraft decoded = JournalContentCodec.decode(raw.content ?? '');
    return JournalEntry(
      id: FieldApiMapping.idOf(raw.id, 'journal.id'),
      businessDate: FieldApiMapping.businessDateOf(date),
      body: decoded.body,
      references: decoded.references,
    );
  }

  JournalSummary _summary(gen.JournalView raw) {
    final DateTime? date = raw.date;
    if (date == null) {
      throw AppFailure.malformedResponse(
        developerDetail: '日志 ${raw.id} 缺少业务日期。',
      );
    }
    final JournalDraft decoded = JournalContentCodec.decode(raw.content ?? '');
    final String preview = decoded.body;
    return JournalSummary(
      id: FieldApiMapping.idOf(raw.id, 'journal.id'),
      businessDate: FieldApiMapping.businessDateOf(date),
      preview: preview,
    );
  }

  JournalTaskRef _taskRef(gen.TaskSummaryResponse task) {
    final TaskStatus? status = FieldApiMapping.taskStatus(task.status);
    return JournalTaskRef(
      taskId: FieldApiMapping.idOf(task.id, 'tasks[].id'),
      title: task.name ?? '',
      status: status,
      unknownStatusLabel: task.status?.value,
      startDate: task.startTime == null
          ? null
          : FieldApiMapping.businessDateOf(task.startTime!),
      endDate: task.endTime == null
          ? null
          : FieldApiMapping.businessDateOf(task.endTime!),
    );
  }

  JournalSaveResult _saveResult(Object? raw, {required AppFailure? failure}) {
    final Map<String, dynamic> data = FieldApiMapping.mapOf(
      raw,
      'journals/daily.data',
    );
    final gen.JournalSaveResult parsed =
        FieldApiMapping.decode<gen.JournalSaveResult>(
          data,
          gen.JournalSaveResult.fromJson,
          'journals/daily',
        );
    if (parsed.saved != true || parsed.journal == null) {
      throw AppFailure.malformedResponse(
        developerDetail: '日志保存响应缺少 saved=true 或 journal。',
      );
    }
    return _buildSaveResult(
      parsed,
      failureCode: failure?.code,
      failureMessage: failure?.fieldUserMessage,
    );
  }

  JournalSaveResult? _partialSaveResult(
    Map<String, dynamic> data, {
    required AppFailure failure,
  }) {
    try {
      final gen.JournalSaveResult parsed =
          FieldApiMapping.decode<gen.JournalSaveResult>(
            data,
            gen.JournalSaveResult.fromJson,
            'journals/daily 部分成功',
          );
      if (parsed.saved != true || parsed.journal == null) return null;
      return _buildSaveResult(
        parsed,
        failureCode: failure.code,
        failureMessage: failure.fieldUserMessage,
      );
    } on Object {
      // data 形状不可识别：保留原始失败，不把它误报成保存成功。
      return null;
    }
  }

  JournalSaveResult _buildSaveResult(
    gen.JournalSaveResult parsed, {
    required String? failureCode,
    required String? failureMessage,
  }) {
    final gen.JournalView journal = parsed.journal!;
    final gen.GenerationResult? generation = parsed.generation;
    final bool reportSucceeded = generation?.success == true;
    final JournalReportState state = reportSucceeded
        ? JournalReportState.ready
        : JournalReportState.failed;
    final String? message = reportSucceeded
        ? null
        : _generationFailureMessage(
            failureCode ?? generation?.code,
            failureMessage,
          );
    return JournalSaveResult(
      entry: _entry(journal).copyWithReport(state: state, message: message),
      reportState: state,
      reportMessage: message,
    );
  }

  Map<String, dynamic>? _failureData(AppFailure failure) {
    final Object? cause = failure.cause;
    if (cause is BackendFailurePayload && cause.data is Map) {
      return FieldApiMapping.mapOf(cause.data, 'journals/daily 失败 data');
    }
    return null;
  }

  String _generationFailureMessage(String? code, String? backendMessage) {
    switch (code) {
      case 'AI_UPSTREAM_FAILED':
        return '日志原文已保存，但 AI 报告生成失败，请稍后在 AI 页查看。';
      case 'STATE_CONFLICT':
        return '日志原文已保存，但报告生成结果已过期，未覆盖新报告。';
      default:
        return FieldApiMapping.cleanText(backendMessage) ??
            '日志原文已保存，但本次 AI 报告未能生成。';
    }
  }

  JournalFailure _failure(Object error) {
    if (error is JournalFailure) return error;
    final AppFailure failure = FieldApiMapping.failure(error);
    final JournalFailureKind kind = switch (failure.kind) {
      FailureKind.unauthorized => JournalFailureKind.permissionDenied,
      FailureKind.forbidden => JournalFailureKind.permissionDenied,
      FailureKind.notFound => JournalFailureKind.notFound,
      FailureKind.conflict => JournalFailureKind.dayChanged,
      FailureKind.validation => JournalFailureKind.validationFailed,
      _ => JournalFailureKind.unexpected,
    };
    final Map<String, String> messages = failure.fields.isNotEmpty
        ? failure.fields
        : <String, String>{
            if (failure.fieldName != null)
              failure.fieldName!: failure.fieldUserMessage,
          };
    final Map<JournalField, String> fieldMessages = <JournalField, String>{};
    for (final MapEntry<String, String> entry in messages.entries) {
      switch (entry.key) {
        case 'content':
        case 'body':
          fieldMessages[JournalField.body] = entry.value;
      }
    }
    return JournalFailure(
      kind,
      failure.fieldUserMessage,
      fieldMessages: fieldMessages,
    );
  }
}

extension on JournalEntry {
  /// 保留正文、引用与服务端 id，仅替换报告状态。
  JournalEntry copyWithReport({
    required JournalReportState state,
    String? message,
  }) => JournalEntry(
    id: id,
    businessDate: businessDate,
    body: body,
    references: references,
    reportState: state,
    reportMessage: message,
  );
}
