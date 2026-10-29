import 'package:pandora_actions/core/api/generated/openapi.swagger.dart' as gen;
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/ui/task_status.dart';

import '../../../api/field_api.dart';
import '../../../api/field_api_mapping.dart';
import '../../journal/api/journal_content_codec.dart';
import '../../journal/domain/journal_draft.dart';
import '../home_models.dart';
import '../home_repository.dart';

/// 员工端首页对现有后端的真实读取适配器。
///
/// 已连接：
/// * 公司十大目标：`GET /api/goals/home`（口径不变）
/// * 右上即将到期任务：`GET /api/tasks/assigned/upcoming-home`（本人有效关联、
///   仅进行中、今天或未来，服务端已按截止时间升序、id 兜底并在取十条前过滤）
/// * 左下个人十大任务：`GET /api/tasks/assigned/personal-top`（本人保存的手选名单，
///   按展示顺序返回；页面只保留进行中，不补位）
/// * 今天的日志：`GET /api/journals?creatorId=self&start=today&end=today`
///
/// 右上不再读取管理端手选配置；不扫描 `/api/tasks` 全量，也不拿左下关联任务
/// 冒充右上。今天使用与服务端一致的东八区业务日；测试可注入 [clock]。
class HomeApiRepository implements FieldHomeRepository {
  HomeApiRepository(this.api, {FieldHomeClock? clock})
    : clock = clock ?? FieldHomeClock.configured();

  final FieldApi api;

  /// 业务时钟：只用于当日日志查询的 start/end；测试可注入固定日期。
  final FieldHomeClock clock;

  @override
  Future<List<HomeGoalSummary>> loadCompanyGoals() async {
    try {
      final Object? raw = await api.invoke(
        (client, authorization) =>
            client.apiGoalsHomeGet(authorization: authorization),
      );
      final gen.GoalHomeView view = FieldApiMapping.decode<gen.GoalHomeView>(
        raw,
        gen.GoalHomeView.fromJson,
        'goals/home',
      );
      final List<gen.GoalView> goals = view.goals ?? const <gen.GoalView>[];
      return <HomeGoalSummary>[
        for (final gen.GoalView goal in goals)
          HomeGoalSummary(
            id: FieldApiMapping.idOf(goal.id, 'goals[].id'),
            text: goal.content ?? '',
            state: _goalState(goal.state),
          ),
      ];
    } catch (error) {
      throw _failure(error);
    }
  }

  @override
  Future<List<HomeTaskSummary>> loadCompanyTopTasks() async {
    try {
      final Object? raw = await api.invoke(
        (client, authorization) => client.apiTasksAssignedUpcomingHomeGet(
          authorization: authorization,
        ),
      );
      final List<gen.TaskSummaryResponse> items =
          FieldApiMapping.decodeList<gen.TaskSummaryResponse>(
            raw,
            gen.TaskSummaryResponse.fromJson,
            'tasks/assigned/upcoming-home',
          );
      return <HomeTaskSummary>[
        for (final gen.TaskSummaryResponse task in items) _task(task),
      ];
    } catch (error) {
      throw _failure(error);
    }
  }

  @override
  Future<List<HomeTaskSummary>> loadMyRelatedTasks() async {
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
      // 服务端已按 displayOrder 升序返回；这里保持到达顺序，不按任务字段重排。
      return <HomeTaskSummary>[
        for (final gen.PersonalTopTaskResponse entry in entries)
          _task(_requirePersonalTopTask(entry)),
      ];
    } catch (error) {
      throw _failure(error);
    }
  }

  gen.TaskSummaryResponse _requirePersonalTopTask(
    gen.PersonalTopTaskResponse entry,
  ) {
    final gen.TaskSummaryResponse? task = entry.task;
    if (task == null) {
      throw AppFailure.malformedResponse(developerDetail: '个人十大任务条目缺少 task。');
    }
    return task;
  }

  @override
  Future<List<HomeJournalSummary>> loadRecentJournals() async {
    try {
      final int creatorId = FieldApiMapping.requireUserId(api);
      // 只查今天：start/end 同为业务今天，size 1；不取历史补位。
      final String today = clock.time.dateToApi(clock.businessToday());
      final Object? raw = await api.invoke(
        (client, authorization) => client.apiJournalsGet(
          authorization: authorization,
          creatorId: creatorId,
          start: today,
          end: today,
          page: 0,
          size: 1,
        ),
      );
      final Map<String, dynamic> data = FieldApiMapping.mapOf(raw, 'journals');
      final List<gen.JournalView> items =
          FieldApiMapping.decodeItems<gen.JournalView>(
            data,
            gen.JournalView.fromJson,
            'journals',
          );
      return <HomeJournalSummary>[
        for (final gen.JournalView journal in items) _journal(journal),
      ];
    } catch (error) {
      throw _failure(error);
    }
  }

  HomeTaskSummary _task(gen.TaskSummaryResponse raw) {
    final TaskStatus? status = FieldApiMapping.taskStatus(raw.status);
    if (status == null) {
      throw AppFailure.malformedResponse(
        developerDetail:
            '任务 ${raw.id} 的状态 ${raw.status?.value ?? '<null>'} 不在四状态契约内。',
      );
    }
    return HomeTaskSummary(
      tagColorHex: FieldApiMapping.firstTagHex(raw.tags),
      tags: FieldApiMapping.tagLabels(raw.tags),
      id: FieldApiMapping.idOf(raw.id, 'tasks[].id'),
      title: raw.name ?? '',
      status: status,
      dueAt: raw.endTime == null
          ? null
          : clock.time.dateOfApiInstant(raw.endTime!, field: 'tasks[].endTime'),
    );
  }

  HomeJournalSummary _journal(gen.JournalView raw) {
    final DateTime? day = raw.date;
    if (day == null) {
      throw AppFailure.malformedResponse(
        developerDetail: '日志 ${raw.id} 缺少业务日期。',
      );
    }
    final JournalDraft decoded = JournalContentCodec.decode(raw.content ?? '');
    return HomeJournalSummary(
      tags: FieldApiMapping.tagLabels(raw.tags),
      id: FieldApiMapping.idOf(raw.id, 'journals[].id'),
      businessDate: clock.time.parseDate(day, field: 'journals[].date'),
      text: decoded.body,
    );
  }

  HomeGoalState _goalState(gen.GoalViewState? state) {
    switch (state) {
      case gen.GoalViewState.inProgress:
        return HomeGoalState.ongoing;
      case gen.GoalViewState.archived:
        return HomeGoalState.archived;
      case gen.GoalViewState.swaggerGeneratedUnknown:
      case null:
        throw AppFailure.malformedResponse(
          developerDetail: '公司目标状态缺失或未知：${state?.value}。',
        );
    }
  }

  FieldHomeFailure _failure(Object error) {
    if (error is FieldHomeFailure) return error;
    if (error is FieldHomeUnavailable) {
      return FieldHomeFailure.from(error);
    }
    final AppFailure failure = FieldApiMapping.failure(error);
    final HomeFailureKind kind = switch (failure.kind) {
      FailureKind.forbidden => HomeFailureKind.denied,
      FailureKind.unauthorized => HomeFailureKind.denied,
      FailureKind.timeout => HomeFailureKind.timeout,
      _ => HomeFailureKind.unknown,
    };
    return FieldHomeFailure(
      kind,
      failure.fieldUserMessage,
      code: failure.code,
      cause: failure,
    );
  }
}
