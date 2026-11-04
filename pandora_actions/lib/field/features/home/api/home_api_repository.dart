import 'package:pandora_actions/core/api/generated/openapi.swagger.dart' as gen;
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/time/business_time.dart';
import 'package:pandora_actions/core/ui/task_status.dart';

import '../../../api/field_api.dart';
import '../../../api/field_api_mapping.dart';
import '../home_models.dart';
import '../home_repository.dart';

/// 员工端首页顶部两区对现有后端的真实读取适配器。
///
/// * 公司十大目标：`GET /api/goals/home`；
/// * 公司十大重要事项：沿用 `GET /api/tasks/assigned/upcoming-home`，页面只改
///   可见标题，不新建后端资源。
class HomeApiRepository implements FieldHomeRepository {
  HomeApiRepository(this.api, {BusinessTime? time})
    : time = time ?? BusinessTime.fromEnvironment();

  final FieldApi api;
  final BusinessTime time;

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
          : time.dateOfApiInstant(raw.endTime!, field: 'tasks[].endTime'),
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
    if (error is FieldHomeUnavailable) return FieldHomeFailure.from(error);
    final AppFailure failure = FieldApiMapping.failure(error);
    final HomeFailureKind kind = switch (failure.kind) {
      FailureKind.forbidden ||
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
