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
/// * 公司十大目标：`GET /api/goals/home`
/// * 本人关联任务前十：`GET /api/tasks/assigned/home`
/// * 本人近十个自然日日志：`GET /api/journals/recent`
///
/// 公司十大任务读取独立配置的 displayed 视图，不复用本人关联任务。
class HomeApiRepository implements FieldHomeRepository {
  const HomeApiRepository(this.api);

  final FieldApi api;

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
  Future<List<HomeCompanyTaskEntry>> loadCompanyTopTasks() async {
    try {
      final raw = await api.invoke(
        (client, authorization) =>
            client.apiTasksCompanyTopDisplayedGet(authorization: authorization),
      );
      final data = FieldApiMapping.mapOf(raw, 'tasks/company-top/displayed');
      final entries = data['entries'];
      if (entries is! List) {
        throw AppFailure.malformedResponse(
          developerDetail: '公司任务配置缺少 entries。',
        );
      }
      return [
        for (final rawEntry in entries)
          HomeCompanyTaskEntry(
            task: _task(
              gen.TaskSummaryResponse.fromJson(
                FieldApiMapping.mapOf(
                  FieldApiMapping.mapOf(rawEntry, 'entry')['task'],
                  'entry.task',
                ),
              ),
            ),
            showInHome:
                FieldApiMapping.mapOf(rawEntry, 'entry')['displayed'] == true,
          ),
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
            client.apiTasksAssignedHomeGet(authorization: authorization),
      );
      final List<gen.TaskSummaryResponse> items =
          FieldApiMapping.decodeList<gen.TaskSummaryResponse>(
            raw,
            gen.TaskSummaryResponse.fromJson,
            'tasks/assigned/home',
          );
      return <HomeTaskSummary>[
        for (final gen.TaskSummaryResponse task in items) _task(task),
      ];
    } catch (error) {
      throw _failure(error);
    }
  }

  @override
  Future<List<HomeJournalSummary>> loadRecentJournals() async {
    try {
      final int creatorId = FieldApiMapping.requireUserId(api);
      final Object? raw = await api.invoke(
        (client, authorization) => client.apiJournalsRecentGet(
          authorization: authorization,
          creatorId: creatorId,
          page: 0,
          size: 10,
        ),
      );
      final Map<String, dynamic> data = FieldApiMapping.mapOf(
        raw,
        'journals/recent',
      );
      final List<gen.JournalView> items =
          FieldApiMapping.decodeItems<gen.JournalView>(
            data,
            gen.JournalView.fromJson,
            'journals/recent',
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
      id: FieldApiMapping.idOf(raw.id, 'tasks[].id'),
      title: raw.name ?? '',
      status: status,
      dueAt: raw.endTime == null
          ? null
          : FieldApiMapping.businessDateOf(raw.endTime!),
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
    final String preview = decoded.workedText.isNotEmpty
        ? decoded.workedText
        : decoded.planText;
    return HomeJournalSummary(
      id: FieldApiMapping.idOf(raw.id, 'journals[].id'),
      businessDate: FieldApiMapping.businessDateOf(day),
      text: preview,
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
