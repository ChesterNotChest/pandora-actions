// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format width=80

part of 'openapi.swagger.dart';

// **************************************************************************
// ChopperGenerator
// **************************************************************************

// coverage:ignore-file
// ignore_for_file: type=lint
final class _$Openapi extends Openapi {
  _$Openapi([ChopperClient? client]) {
    if (client == null) return;
    this.client = client;
  }

  @override
  final Type definitionType = Openapi;

  @override
  Future<Response<ApiResponsePageResultGoalView>> _apiGoalsGet({
    String? authorization,
    String? state,
    int? page,
    int? size,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'page',
      consumes: [],
      produces: [],
      security: [],
      tags: ["goal-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/goals');
    final Map<String, dynamic> $params = <String, dynamic>{
      'state': state,
      'page': page,
      'size': size,
    };
    final Map<String, String> $headers = {
      if (authorization != null) 'Authorization': authorization,
    };
    final Request $request = Request(
      'GET',
      $url,
      client.baseUrl,
      parameters: $params,
      headers: $headers,
      tag: swaggerMetaData,
    );
    return client
        .send<ApiResponsePageResultGoalView, ApiResponsePageResultGoalView>(
          $request,
        );
  }

  @override
  Future<Response<ApiResponseGoalView>> _apiGoalsPost({
    String? authorization,
    required GoalWrite? body,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'create_1',
      consumes: [],
      produces: [],
      security: [],
      tags: ["goal-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/goals');
    final Map<String, String> $headers = {
      if (authorization != null) 'Authorization': authorization,
    };
    final $body = body;
    final Request $request = Request(
      'POST',
      $url,
      client.baseUrl,
      body: $body,
      headers: $headers,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseGoalView, ApiResponseGoalView>($request);
  }

  @override
  Future<Response<ApiResponseLong>> _apiGoalsCountGet({
    String? authorization,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'count',
      consumes: [],
      produces: [],
      security: [],
      tags: ["goal-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/goals/count');
    final Map<String, String> $headers = {
      if (authorization != null) 'Authorization': authorization,
    };
    final Request $request = Request(
      'GET',
      $url,
      client.baseUrl,
      headers: $headers,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseLong, ApiResponseLong>($request);
  }

  @override
  Future<Response<ApiResponseGoalHomeView>> _apiGoalsHomeGet({
    String? authorization,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'home',
      consumes: [],
      produces: [],
      security: [],
      tags: ["goal-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/goals/home');
    final Map<String, String> $headers = {
      if (authorization != null) 'Authorization': authorization,
    };
    final Request $request = Request(
      'GET',
      $url,
      client.baseUrl,
      headers: $headers,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseGoalHomeView, ApiResponseGoalHomeView>(
      $request,
    );
  }

  @override
  Future<Response<ApiResponseGoalHomeView>> _apiGoalsHomePut({
    String? authorization,
    required GoalHomeWrite? body,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'configure',
      consumes: [],
      produces: [],
      security: [],
      tags: ["goal-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/goals/home');
    final Map<String, String> $headers = {
      if (authorization != null) 'Authorization': authorization,
    };
    final $body = body;
    final Request $request = Request(
      'PUT',
      $url,
      client.baseUrl,
      body: $body,
      headers: $headers,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseGoalHomeView, ApiResponseGoalHomeView>(
      $request,
    );
  }

  @override
  Future<Response<ApiResponseVoid>> _apiGoalsIdDelete({
    String? authorization,
    required int? id,
    required int? revision,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'disable',
      consumes: [],
      produces: [],
      security: [],
      tags: ["goal-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/goals/${id}');
    final Map<String, dynamic> $params = <String, dynamic>{
      'revision': revision,
    };
    final Map<String, String> $headers = {
      if (authorization != null) 'Authorization': authorization,
    };
    final Request $request = Request(
      'DELETE',
      $url,
      client.baseUrl,
      parameters: $params,
      headers: $headers,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseVoid, ApiResponseVoid>($request);
  }

  @override
  Future<Response<ApiResponseGoalView>> _apiGoalsIdGet({
    String? authorization,
    required int? id,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'get_1',
      consumes: [],
      produces: [],
      security: [],
      tags: ["goal-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/goals/${id}');
    final Map<String, String> $headers = {
      if (authorization != null) 'Authorization': authorization,
    };
    final Request $request = Request(
      'GET',
      $url,
      client.baseUrl,
      headers: $headers,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseGoalView, ApiResponseGoalView>($request);
  }

  @override
  Future<Response<ApiResponseGoalView>> _apiGoalsIdPut({
    String? authorization,
    required int? id,
    required GoalWrite? body,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'edit_1',
      consumes: [],
      produces: [],
      security: [],
      tags: ["goal-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/goals/${id}');
    final Map<String, String> $headers = {
      if (authorization != null) 'Authorization': authorization,
    };
    final $body = body;
    final Request $request = Request(
      'PUT',
      $url,
      client.baseUrl,
      body: $body,
      headers: $headers,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseGoalView, ApiResponseGoalView>($request);
  }

  @override
  Future<Response<ApiResponseGoalView>> _apiGoalsIdArchivePost({
    String? authorization,
    required int? id,
    required int? revision,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'archive',
      consumes: [],
      produces: [],
      security: [],
      tags: ["goal-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/goals/${id}/archive');
    final Map<String, dynamic> $params = <String, dynamic>{
      'revision': revision,
    };
    final Map<String, String> $headers = {
      if (authorization != null) 'Authorization': authorization,
    };
    final Request $request = Request(
      'POST',
      $url,
      client.baseUrl,
      parameters: $params,
      headers: $headers,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseGoalView, ApiResponseGoalView>($request);
  }

  @override
  Future<Response<ApiResponsePageResultJournalView>> _apiJournalsGet({
    String? authorization,
    required int? creatorId,
    required String? start,
    required String? end,
    int? page,
    int? size,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'page_1',
      consumes: [],
      produces: [],
      security: [],
      tags: ["journal-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/journals');
    final Map<String, dynamic> $params = <String, dynamic>{
      'creatorId': creatorId,
      'start': start,
      'end': end,
      'page': page,
      'size': size,
    };
    final Map<String, String> $headers = {
      if (authorization != null) 'Authorization': authorization,
    };
    final Request $request = Request(
      'GET',
      $url,
      client.baseUrl,
      parameters: $params,
      headers: $headers,
      tag: swaggerMetaData,
    );
    return client.send<
      ApiResponsePageResultJournalView,
      ApiResponsePageResultJournalView
    >($request);
  }

  @override
  Future<Response<ApiResponseJournalSaveResult>> _apiJournalsDailyPut({
    String? authorization,
    required JournalWrite? body,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'save',
      consumes: [],
      produces: [],
      security: [],
      tags: ["journal-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/journals/daily');
    final Map<String, String> $headers = {
      if (authorization != null) 'Authorization': authorization,
    };
    final $body = body;
    final Request $request = Request(
      'PUT',
      $url,
      client.baseUrl,
      body: $body,
      headers: $headers,
      tag: swaggerMetaData,
    );
    return client
        .send<ApiResponseJournalSaveResult, ApiResponseJournalSaveResult>(
          $request,
        );
  }

  @override
  Future<Response<ApiResponseListJournalDayCount>> _apiJournalsGreenWallGet({
    String? authorization,
    required String? start,
    required String? end,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'greenWall',
      consumes: [],
      produces: [],
      security: [],
      tags: ["journal-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/journals/green-wall');
    final Map<String, dynamic> $params = <String, dynamic>{
      'start': start,
      'end': end,
    };
    final Map<String, String> $headers = {
      if (authorization != null) 'Authorization': authorization,
    };
    final Request $request = Request(
      'GET',
      $url,
      client.baseUrl,
      parameters: $params,
      headers: $headers,
      tag: swaggerMetaData,
    );
    return client
        .send<ApiResponseListJournalDayCount, ApiResponseListJournalDayCount>(
          $request,
        );
  }

  @override
  Future<Response<ApiResponsePageResultJournalView>> _apiJournalsRecentGet({
    String? authorization,
    required int? creatorId,
    int? page,
    int? size,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'recent',
      consumes: [],
      produces: [],
      security: [],
      tags: ["journal-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/journals/recent');
    final Map<String, dynamic> $params = <String, dynamic>{
      'creatorId': creatorId,
      'page': page,
      'size': size,
    };
    final Map<String, String> $headers = {
      if (authorization != null) 'Authorization': authorization,
    };
    final Request $request = Request(
      'GET',
      $url,
      client.baseUrl,
      parameters: $params,
      headers: $headers,
      tag: swaggerMetaData,
    );
    return client.send<
      ApiResponsePageResultJournalView,
      ApiResponsePageResultJournalView
    >($request);
  }

  @override
  Future<Response<ApiResponseJournalView>> _apiJournalsIdGet({
    String? authorization,
    required int? id,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'get',
      consumes: [],
      produces: [],
      security: [],
      tags: ["journal-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/journals/${id}');
    final Map<String, String> $headers = {
      if (authorization != null) 'Authorization': authorization,
    };
    final Request $request = Request(
      'GET',
      $url,
      client.baseUrl,
      headers: $headers,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseJournalView, ApiResponseJournalView>(
      $request,
    );
  }

  @override
  Future<Response<ApiResponseJournalSaveResult>> _apiJournalsIdPut({
    String? authorization,
    required int? id,
    required GoalWrite? body,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'rewrite',
      consumes: [],
      produces: [],
      security: [],
      tags: ["journal-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/journals/${id}');
    final Map<String, String> $headers = {
      if (authorization != null) 'Authorization': authorization,
    };
    final $body = body;
    final Request $request = Request(
      'PUT',
      $url,
      client.baseUrl,
      body: $body,
      headers: $headers,
      tag: swaggerMetaData,
    );
    return client
        .send<ApiResponseJournalSaveResult, ApiResponseJournalSaveResult>(
          $request,
        );
  }

  @override
  Future<Response<ApiResponsePageResponseTaskSummaryResponse>> _apiTasksGet({
    String? xActorUserId,
    List<String>? status,
    int? page,
    int? size,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'list',
      consumes: [],
      produces: [],
      security: [],
      tags: ["task-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/tasks');
    final Map<String, dynamic> $params = <String, dynamic>{
      'status': status,
      'page': page,
      'size': size,
    };
    final Map<String, String> $headers = {
      if (xActorUserId != null) 'X-Actor-User-Id': xActorUserId,
    };
    final Request $request = Request(
      'GET',
      $url,
      client.baseUrl,
      parameters: $params,
      headers: $headers,
      tag: swaggerMetaData,
    );
    return client.send<
      ApiResponsePageResponseTaskSummaryResponse,
      ApiResponsePageResponseTaskSummaryResponse
    >($request);
  }

  @override
  Future<Response<ApiResponseTaskSubmissionResponse>> _apiTasksPost({
    String? xActorUserId,
    required TaskCreateRequest? body,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'create',
      consumes: [],
      produces: [],
      security: [],
      tags: ["task-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/tasks');
    final Map<String, String> $headers = {
      if (xActorUserId != null) 'X-Actor-User-Id': xActorUserId,
    };
    final $body = body;
    final Request $request = Request(
      'POST',
      $url,
      client.baseUrl,
      body: $body,
      headers: $headers,
      tag: swaggerMetaData,
    );
    return client.send<
      ApiResponseTaskSubmissionResponse,
      ApiResponseTaskSubmissionResponse
    >($request);
  }

  @override
  Future<Response<ApiResponsePageResponseTaskSummaryResponse>>
  _apiTasksAssignedCandidatesGet({
    String? xActorUserId,
    int? page,
    int? size,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'candidates',
      consumes: [],
      produces: [],
      security: [],
      tags: ["task-user-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/tasks/assigned/candidates');
    final Map<String, dynamic> $params = <String, dynamic>{
      'page': page,
      'size': size,
    };
    final Map<String, String> $headers = {
      if (xActorUserId != null) 'X-Actor-User-Id': xActorUserId,
    };
    final Request $request = Request(
      'GET',
      $url,
      client.baseUrl,
      parameters: $params,
      headers: $headers,
      tag: swaggerMetaData,
    );
    return client.send<
      ApiResponsePageResponseTaskSummaryResponse,
      ApiResponsePageResponseTaskSummaryResponse
    >($request);
  }

  @override
  Future<Response<ApiResponseListTaskSummaryResponse>>
  _apiTasksAssignedHomeGet({
    String? xActorUserId,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'home_1',
      consumes: [],
      produces: [],
      security: [],
      tags: ["task-user-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/tasks/assigned/home');
    final Map<String, String> $headers = {
      if (xActorUserId != null) 'X-Actor-User-Id': xActorUserId,
    };
    final Request $request = Request(
      'GET',
      $url,
      client.baseUrl,
      headers: $headers,
      tag: swaggerMetaData,
    );
    return client.send<
      ApiResponseListTaskSummaryResponse,
      ApiResponseListTaskSummaryResponse
    >($request);
  }

  @override
  Future<Response<ApiResponseListPersonalTopTaskResponse>>
  _apiTasksAssignedPersonalTopGet({
    String? xActorUserId,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'personalTop',
      consumes: [],
      produces: [],
      security: [],
      tags: ["task-user-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/tasks/assigned/personal-top');
    final Map<String, String> $headers = {
      if (xActorUserId != null) 'X-Actor-User-Id': xActorUserId,
    };
    final Request $request = Request(
      'GET',
      $url,
      client.baseUrl,
      headers: $headers,
      tag: swaggerMetaData,
    );
    return client.send<
      ApiResponseListPersonalTopTaskResponse,
      ApiResponseListPersonalTopTaskResponse
    >($request);
  }

  @override
  Future<Response<ApiResponseListPersonalTopTaskResponse>>
  _apiTasksAssignedPersonalTopPut({
    String? xActorUserId,
    required PersonalTopTasksRequest? body,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'replacePersonalTop',
      consumes: [],
      produces: [],
      security: [],
      tags: ["task-user-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/tasks/assigned/personal-top');
    final Map<String, String> $headers = {
      if (xActorUserId != null) 'X-Actor-User-Id': xActorUserId,
    };
    final $body = body;
    final Request $request = Request(
      'PUT',
      $url,
      client.baseUrl,
      body: $body,
      headers: $headers,
      tag: swaggerMetaData,
    );
    return client.send<
      ApiResponseListPersonalTopTaskResponse,
      ApiResponseListPersonalTopTaskResponse
    >($request);
  }

  @override
  Future<Response<ApiResponseCompletionRateResponse>>
  _apiTasksCompletionRateGet({
    String? month,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'completionRate',
      consumes: [],
      produces: [],
      security: [],
      tags: ["task-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/tasks/completion-rate');
    final Map<String, dynamic> $params = <String, dynamic>{'month': month};
    final Request $request = Request(
      'GET',
      $url,
      client.baseUrl,
      parameters: $params,
      tag: swaggerMetaData,
    );
    return client.send<
      ApiResponseCompletionRateResponse,
      ApiResponseCompletionRateResponse
    >($request);
  }

  @override
  Future<Response<ApiResponseTaskDetailResponse>> _apiTasksTaskIdGet({
    String? xActorUserId,
    required int? taskId,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'detail',
      consumes: [],
      produces: [],
      security: [],
      tags: ["task-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/tasks/${taskId}');
    final Map<String, String> $headers = {
      if (xActorUserId != null) 'X-Actor-User-Id': xActorUserId,
    };
    final Request $request = Request(
      'GET',
      $url,
      client.baseUrl,
      headers: $headers,
      tag: swaggerMetaData,
    );
    return client
        .send<ApiResponseTaskDetailResponse, ApiResponseTaskDetailResponse>(
          $request,
        );
  }

  @override
  Future<Response<ApiResponseTaskDetailResponse>> _apiTasksTaskIdPut({
    String? xActorUserId,
    required int? taskId,
    required TaskEditRequest? body,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'edit',
      consumes: [],
      produces: [],
      security: [],
      tags: ["task-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/tasks/${taskId}');
    final Map<String, String> $headers = {
      if (xActorUserId != null) 'X-Actor-User-Id': xActorUserId,
    };
    final $body = body;
    final Request $request = Request(
      'PUT',
      $url,
      client.baseUrl,
      body: $body,
      headers: $headers,
      tag: swaggerMetaData,
    );
    return client
        .send<ApiResponseTaskDetailResponse, ApiResponseTaskDetailResponse>(
          $request,
        );
  }

  @override
  Future<Response<ApiResponseListLong>> _apiTasksTaskIdAssigneesGet({
    String? xActorUserId,
    required int? taskId,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'assignees',
      consumes: [],
      produces: [],
      security: [],
      tags: ["task-user-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/tasks/${taskId}/assignees');
    final Map<String, String> $headers = {
      if (xActorUserId != null) 'X-Actor-User-Id': xActorUserId,
    };
    final Request $request = Request(
      'GET',
      $url,
      client.baseUrl,
      headers: $headers,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseListLong, ApiResponseListLong>($request);
  }

  @override
  Future<Response<ApiResponseTaskDetailResponse>> _apiTasksTaskIdAssigneesPut({
    String? xActorUserId,
    required int? taskId,
    required TaskAssigneesRequest? body,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'replaceAssignees',
      consumes: [],
      produces: [],
      security: [],
      tags: ["task-user-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/tasks/${taskId}/assignees');
    final Map<String, String> $headers = {
      if (xActorUserId != null) 'X-Actor-User-Id': xActorUserId,
    };
    final $body = body;
    final Request $request = Request(
      'PUT',
      $url,
      client.baseUrl,
      body: $body,
      headers: $headers,
      tag: swaggerMetaData,
    );
    return client
        .send<ApiResponseTaskDetailResponse, ApiResponseTaskDetailResponse>(
          $request,
        );
  }

  @override
  Future<Response<ApiResponseTaskSubmissionResponse>>
  _apiTasksTaskIdResubmitPost({
    String? xActorUserId,
    required int? taskId,
    required TaskEditRequest? body,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'resubmit',
      consumes: [],
      produces: [],
      security: [],
      tags: ["task-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/tasks/${taskId}/resubmit');
    final Map<String, String> $headers = {
      if (xActorUserId != null) 'X-Actor-User-Id': xActorUserId,
    };
    final $body = body;
    final Request $request = Request(
      'POST',
      $url,
      client.baseUrl,
      body: $body,
      headers: $headers,
      tag: swaggerMetaData,
    );
    return client.send<
      ApiResponseTaskSubmissionResponse,
      ApiResponseTaskSubmissionResponse
    >($request);
  }

  @override
  Future<Response<ApiResponseTaskDetailResponse>> _apiTasksTaskIdReviewPost({
    String? xActorUserId,
    required int? taskId,
    required TaskReviewRequest? body,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'review',
      consumes: [],
      produces: [],
      security: [],
      tags: ["task-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/tasks/${taskId}/review');
    final Map<String, String> $headers = {
      if (xActorUserId != null) 'X-Actor-User-Id': xActorUserId,
    };
    final $body = body;
    final Request $request = Request(
      'POST',
      $url,
      client.baseUrl,
      body: $body,
      headers: $headers,
      tag: swaggerMetaData,
    );
    return client
        .send<ApiResponseTaskDetailResponse, ApiResponseTaskDetailResponse>(
          $request,
        );
  }

  @override
  Future<Response<ApiResponseTaskDetailResponse>> _apiTasksTaskIdTerminatePost({
    String? xActorUserId,
    required int? taskId,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'terminate',
      consumes: [],
      produces: [],
      security: [],
      tags: ["task-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/tasks/${taskId}/terminate');
    final Map<String, String> $headers = {
      if (xActorUserId != null) 'X-Actor-User-Id': xActorUserId,
    };
    final Request $request = Request(
      'POST',
      $url,
      client.baseUrl,
      headers: $headers,
      tag: swaggerMetaData,
    );
    return client
        .send<ApiResponseTaskDetailResponse, ApiResponseTaskDetailResponse>(
          $request,
        );
  }

  @override
  Future<Response<ApiResponsePageResponseUserTeamRelationResponse>>
  _apiTeamsTeamIdMembersGet({
    String? xActorUserId,
    required int? teamId,
    int? page,
    int? size,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'members',
      consumes: [],
      produces: [],
      security: [],
      tags: ["user-team-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/teams/${teamId}/members');
    final Map<String, dynamic> $params = <String, dynamic>{
      'page': page,
      'size': size,
    };
    final Map<String, String> $headers = {
      if (xActorUserId != null) 'X-Actor-User-Id': xActorUserId,
    };
    final Request $request = Request(
      'GET',
      $url,
      client.baseUrl,
      parameters: $params,
      headers: $headers,
      tag: swaggerMetaData,
    );
    return client.send<
      ApiResponsePageResponseUserTeamRelationResponse,
      ApiResponsePageResponseUserTeamRelationResponse
    >($request);
  }

  @override
  Future<Response<ApiResponseUserTeamRelationResponse>>
  _apiTeamsTeamIdMembersPost({
    String? xActorUserId,
    required int? teamId,
    required UserTeamMemberRequest? body,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'addMember',
      consumes: [],
      produces: [],
      security: [],
      tags: ["user-team-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/teams/${teamId}/members');
    final Map<String, String> $headers = {
      if (xActorUserId != null) 'X-Actor-User-Id': xActorUserId,
    };
    final $body = body;
    final Request $request = Request(
      'POST',
      $url,
      client.baseUrl,
      body: $body,
      headers: $headers,
      tag: swaggerMetaData,
    );
    return client.send<
      ApiResponseUserTeamRelationResponse,
      ApiResponseUserTeamRelationResponse
    >($request);
  }

  @override
  Future<Response<ApiResponseVoid>> _apiTeamsTeamIdMembersUserIdDelete({
    String? xActorUserId,
    required int? teamId,
    required int? userId,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'removeMember',
      consumes: [],
      produces: [],
      security: [],
      tags: ["user-team-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/teams/${teamId}/members/${userId}');
    final Map<String, String> $headers = {
      if (xActorUserId != null) 'X-Actor-User-Id': xActorUserId,
    };
    final Request $request = Request(
      'DELETE',
      $url,
      client.baseUrl,
      headers: $headers,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseVoid, ApiResponseVoid>($request);
  }

  @override
  Future<Response<ApiResponsePageResponseUserTeamRelationResponse>>
  _apiUsersUserIdTeamsGet({
    String? xActorUserId,
    required int? userId,
    int? page,
    int? size,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'teams',
      consumes: [],
      produces: [],
      security: [],
      tags: ["user-team-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/users/${userId}/teams');
    final Map<String, dynamic> $params = <String, dynamic>{
      'page': page,
      'size': size,
    };
    final Map<String, String> $headers = {
      if (xActorUserId != null) 'X-Actor-User-Id': xActorUserId,
    };
    final Request $request = Request(
      'GET',
      $url,
      client.baseUrl,
      parameters: $params,
      headers: $headers,
      tag: swaggerMetaData,
    );
    return client.send<
      ApiResponsePageResponseUserTeamRelationResponse,
      ApiResponsePageResponseUserTeamRelationResponse
    >($request);
  }
}
