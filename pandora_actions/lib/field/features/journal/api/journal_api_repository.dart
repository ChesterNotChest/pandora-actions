import 'package:pandora_actions/core/api/generated/openapi.swagger.dart' as gen;
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/time/business_time.dart';
import 'package:pandora_actions/core/ui/task_status.dart';

import '../../../api/field_api.dart';
import '../../../api/field_api_mapping.dart';
import '../../../api/field_api_raw.dart';
import '../domain/journal_draft.dart';
import '../domain/journal_entry.dart';
import '../domain/journal_failure.dart';
import '../domain/journal_page.dart';
import '../domain/journal_repository.dart';
import '../domain/journal_subordinate.dart';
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
class JournalApiRepository
    implements
        JournalRepository,
        JournalRewriteRepository,
        JournalDateRepository,
        JournalMonthRepository,
        JournalMonthForPersonRepository {
  JournalApiRepository(
    this.api, {
    DateTime Function()? clock,
    BusinessTime? time,
  }) : _clock = clock ?? DateTime.now,
       time = time ?? BusinessTime.fromEnvironment();

  final FieldApi api;
  final DateTime Function() _clock;

  /// 统一业务时区编解码。
  final BusinessTime time;

  /// 历史查询下界。后端日期范围是必填项，没有“无起点”读取；使用 MySQL
  /// DATE 支持的最早日期，而不是把“全部历史”猜成最近一年。
  static const String historyStart = '1000-01-01';

  DateTime get _today => time.dateOfInstant(_clock());

  int get _creatorId => FieldApiMapping.requireUserId(api);

  @override
  Future<JournalEntry?> loadTodayJournal() => loadJournalForDate(_today);

  @override
  Future<List<JournalSummary>> loadJournalMonth(DateTime month) =>
      _loadMonth(month, creatorId: _creatorId, developerLabel: '本人日志月历');

  /// 目标人员日志月历：显式使用目标 `creatorId`，绝不回退到本人。
  @override
  Future<List<JournalSummary>> loadJournalMonthForPerson(
    DateTime month,
    String creatorId,
  ) async {
    final int? id = int.tryParse(creatorId);
    if (id == null || id <= 0) {
      throw AppFailure.malformedResponse(
        developerDetail: '目标人员 id 不是正整数，不能读取日志月历。',
      );
    }
    return _loadMonth(month, creatorId: id, developerLabel: '目标人员日志月历');
  }

  Future<List<JournalSummary>> _loadMonth(
    DateTime month, {
    required int creatorId,
    required String developerLabel,
  }) async {
    try {
      final result = await _page(
        creatorId: creatorId,
        start: time.dateToApi(DateTime.utc(month.year, month.month)),
        end: time.dateToApi(DateTime.utc(month.year, month.month + 1, 0)),
        page: 0,
        size: 100,
      );
      // 每人每天至多一条，整月最多 31 条；不可静默丢弃异常分页结果。
      if (!FieldApiMapping.lastOf(result.last, 'journals.month.last')) {
        throw AppFailure.malformedResponse(
          developerDetail: '$developerLabel响应超过单月容量。',
        );
      }
      return [
        for (final item in result.items ?? <gen.JournalView>[]) _summary(item),
      ];
    } catch (error) {
      throw _failure(error);
    }
  }

  @override
  Future<JournalEntry?> loadJournalForDate(DateTime businessDate) async {
    try {
      final String date = time.dateToApi(businessDate);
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
        end: time.dateToApi(_today),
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
  Future<JournalPage<SubordinateJournalSummary>> listSubordinateJournals({
    required int offset,
    required int limit,
    String? creatorKeyword,
    DateTime? start,
    DateTime? end,
  }) async {
    try {
      final int pageIndex = FieldApiMapping.pageOfOffset(offset, limit);
      final Object? raw = await api.invoke(
        (client, authorization) => client.apiJournalsSubordinatesGet(
          authorization: authorization,
          creatorKeyword: creatorKeyword,
          start: start == null ? null : time.dateToApi(start),
          end: end == null ? null : time.dateToApi(end),
          page: pageIndex,
          size: limit,
        ),
      );
      final Map<String, dynamic> data = FieldApiMapping.mapOf(
        raw,
        'journals/subordinates',
      );
      final List<gen.JournalScopeView> items =
          FieldApiMapping.decodeItems<gen.JournalScopeView>(
            data,
            gen.JournalScopeView.fromJson,
            'journals/subordinates',
          );
      return JournalPage<SubordinateJournalSummary>(
        items: <SubordinateJournalSummary>[
          for (final gen.JournalScopeView item in items) _subordinate(item),
        ],
        hasMore: !FieldApiMapping.lastOf(
          data['last'],
          'journals/subordinates.last',
        ),
        total: FieldApiMapping.intOrNull(data['total']),
      );
    } catch (error) {
      throw _failure(error);
    }
  }

  @override
  Future<JournalSaveResult> saveTodayJournal(
    JournalDraft draft, {
    List<int>? initialTagIds,
  }) => saveJournalForDate(_today, draft, initialTagIds: initialTagIds);

  @override
  Future<JournalSaveResult> saveJournalForDate(
    DateTime date,
    JournalDraft draft, {
    List<int>? initialTagIds,
  }) async {
    try {
      final Object? raw;
      if (initialTagIds == null || initialTagIds.isEmpty) {
        // 旧/更新调用省略初始标签：继续使用生成客户端，不携带该字段。
        raw = await api.invoke(
          (client, authorization) => client.apiJournalsDailyPut(
            authorization: authorization,
            body: gen.JournalWrite(
              creatorId: _creatorId,
              date: date,
              content: JournalContentCodec.encode(draft),
            ),
          ),
        );
      } else {
        // 生成客户端尚未包含 initialTagIds；契约已定，先走共享 invoke 的
        // 临时真实 PUT，不手改生成文件，也不先存日志再调用普通标签接口。
        raw = await api.rawPutJson('/api/journals/daily', <String, dynamic>{
          'creatorId': _creatorId,
          'date': time.dateToApi(date),
          'content': JournalContentCodec.encode(draft),
          'initialTagIds': initialTagIds,
        });
      }
      return _saveResult(raw);
    } catch (error) {
      throw _failure(error);
    }
  }

  @override
  Future<JournalSaveResult> rewriteJournal(
    String id,
    JournalDraft draft,
  ) async {
    try {
      final Object? raw = await api.invoke(
        (client, authorization) => client.apiJournalsIdPut(
          authorization: authorization,
          id: int.parse(id),
          body: gen.GoalWrite(content: JournalContentCodec.encode(draft)),
        ),
      );
      return _saveResult(raw);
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
      isOwn: raw.creatorId == _creatorId,
      id: FieldApiMapping.idOf(raw.id, 'journal.id'),
      businessDate: time.parseDate(date, field: 'journals[].date'),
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
      tags: FieldApiMapping.tagLabels(raw.tags),
      id: FieldApiMapping.idOf(raw.id, 'journal.id'),
      businessDate: time.parseDate(date, field: 'journals[].date'),
      preview: preview,
    );
  }

  /// 下级日志条目：姓名与职位由服务端给出，缺失时留空而不是编造。
  SubordinateJournalSummary _subordinate(gen.JournalScopeView raw) {
    final DateTime? date = raw.date;
    if (date == null) {
      throw AppFailure.malformedResponse(
        developerDetail: '日志 ${raw.id} 缺少业务日期。',
      );
    }
    final JournalDraft decoded = JournalContentCodec.decode(raw.content ?? '');
    return SubordinateJournalSummary(
      tags: FieldApiMapping.tagLabels(raw.tags),
      id: FieldApiMapping.idOf(raw.id, 'journals/subordinates[].id'),
      businessDate: time.parseDate(date, field: 'journals/subordinates[].date'),
      creatorName: raw.creatorName ?? '',
      positionName: raw.positionName ?? '',
      preview: decoded.body,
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
          : time.dateOfApiInstant(task.startTime!, field: 'tasks[].startTime'),
      endDate: task.endTime == null
          ? null
          : time.dateOfApiInstant(task.endTime!, field: 'tasks[].endTime'),
    );
  }

  JournalSaveResult _saveResult(Object? raw) {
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
    return _buildSaveResult(parsed);
  }

  JournalSaveResult _buildSaveResult(gen.JournalSaveResult parsed) {
    final gen.JournalView journal = parsed.journal!;
    final gen.GenerationResult? generation = parsed.generation;
    final JournalReportState state;
    final String? message;
    if (generation == null || generation.accepted == null) {
      state = JournalReportState.notRequested;
      message = null;
    } else if (generation.accepted == true &&
        generation.state == 'IN_PROGRESS') {
      // 投递成功不等于已生成；只提示报告生成中。
      state = JournalReportState.generating;
      message = '日志原文已保存，AI 报告正在生成，稍后可在 AI 页查看。';
    } else if (generation.accepted == false || generation.state == 'FAILED') {
      // 原文仍已保存；只报告生成任务未开始。
      state = JournalReportState.failed;
      message = _generationSubmitFailureMessage(generation.code);
    } else {
      // 保存入口不返回报告内容；未知/未完成状态不冒充已生成。
      state = JournalReportState.notRequested;
      message = null;
    }
    return JournalSaveResult(
      entry: _entry(journal).copyWithReport(state: state, message: message),
      reportState: state,
      reportMessage: message,
    );
  }

  String _generationSubmitFailureMessage(String? code) {
    switch (code) {
      case 'INTERNAL_ERROR':
        return '日志原文已保存，但 AI 报告生成未开始；可稍后在 AI 页查看或重试。';
      default:
        return '日志原文已保存，但 AI 报告生成未开始。';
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
        case 'initialTagIds':
          fieldMessages[JournalField.initialTags] = entry.value;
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
    isOwn: isOwn,
    id: id,
    businessDate: businessDate,
    body: body,
    references: references,
    reportState: state,
    reportMessage: message,
  );
}
