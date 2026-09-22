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
  Future<Response<ApiResponseInsightView>> _apiAiAnalyzePost({
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'analyze',
      consumes: [],
      produces: [],
      security: [],
      tags: ["ai-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/ai/analyze');
    final Request $request = Request(
      'POST',
      $url,
      client.baseUrl,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseInsightView, ApiResponseInsightView>(
      $request,
    );
  }

  @override
  Future<Response<ApiResponseInsightView>> _apiAiInsightGet({
    int? userId,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'insight',
      consumes: [],
      produces: [],
      security: [],
      tags: ["ai-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/ai/insight');
    final Map<String, dynamic> $params = <String, dynamic>{'userId': userId};
    final Request $request = Request(
      'GET',
      $url,
      client.baseUrl,
      parameters: $params,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseInsightView, ApiResponseInsightView>(
      $request,
    );
  }

  @override
  Future<Response<ApiResponseLoginResponse>> _apiAuthLoginPost({
    required LoginRequest? body,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'login',
      consumes: [],
      produces: [],
      security: [],
      tags: ["auth-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/auth/login');
    final $body = body;
    final Request $request = Request(
      'POST',
      $url,
      client.baseUrl,
      body: $body,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseLoginResponse, ApiResponseLoginResponse>(
      $request,
    );
  }

  @override
  Future<Response<ApiResponseCurrentUser>> _apiAuthMeGet({
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'me',
      consumes: [],
      produces: [],
      security: [],
      tags: ["auth-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/auth/me');
    final Request $request = Request(
      'GET',
      $url,
      client.baseUrl,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseCurrentUser, ApiResponseCurrentUser>(
      $request,
    );
  }

  @override
  Future<Response<ApiResponseJournalView>> _apiJournalsGet({
    int? userId,
    String? date,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'byDate',
      consumes: [],
      produces: [],
      security: [],
      tags: ["journal-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/journals');
    final Map<String, dynamic> $params = <String, dynamic>{
      'userId': userId,
      'date': date,
    };
    final Request $request = Request(
      'GET',
      $url,
      client.baseUrl,
      parameters: $params,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseJournalView, ApiResponseJournalView>(
      $request,
    );
  }

  @override
  Future<Response<ApiResponseJournalView>> _apiJournalsPost({
    required SaveJournalRequest? body,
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
    final Uri $url = Uri.parse('/api/journals');
    final $body = body;
    final Request $request = Request(
      'POST',
      $url,
      client.baseUrl,
      body: $body,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseJournalView, ApiResponseJournalView>(
      $request,
    );
  }

  @override
  Future<Response<ApiResponseListJournalSummary>> _apiJournalsHistoryGet({
    int? userId,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'history',
      consumes: [],
      produces: [],
      security: [],
      tags: ["journal-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/journals/history');
    final Map<String, dynamic> $params = <String, dynamic>{'userId': userId};
    final Request $request = Request(
      'GET',
      $url,
      client.baseUrl,
      parameters: $params,
      tag: swaggerMetaData,
    );
    return client
        .send<ApiResponseListJournalSummary, ApiResponseListJournalSummary>(
          $request,
        );
  }

  @override
  Future<Response<ApiResponseListTaskView>> _apiJournalsTasksGet({
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'tasks',
      consumes: [],
      produces: [],
      security: [],
      tags: ["journal-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/journals/tasks');
    final Request $request = Request(
      'GET',
      $url,
      client.baseUrl,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseListTaskView, ApiResponseListTaskView>(
      $request,
    );
  }

  @override
  Future<Response<ApiResponseAdminStats>> _apiMetaAdminStatsGet({
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'adminStats',
      consumes: [],
      produces: [],
      security: [],
      tags: ["meta-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/meta/admin-stats');
    final Request $request = Request(
      'GET',
      $url,
      client.baseUrl,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseAdminStats, ApiResponseAdminStats>($request);
  }

  @override
  Future<Response<ApiResponseListJobTitleItem>> _apiMetaJobTitlesGet({
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'jobTitles',
      consumes: [],
      produces: [],
      security: [],
      tags: ["meta-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/meta/job-titles');
    final Request $request = Request(
      'GET',
      $url,
      client.baseUrl,
      tag: swaggerMetaData,
    );
    return client
        .send<ApiResponseListJobTitleItem, ApiResponseListJobTitleItem>(
          $request,
        );
  }

  @override
  Future<Response<ApiResponseListLabeled>> _apiMetaPositionsGet({
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'positions',
      consumes: [],
      produces: [],
      security: [],
      tags: ["meta-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/meta/positions');
    final Request $request = Request(
      'GET',
      $url,
      client.baseUrl,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseListLabeled, ApiResponseListLabeled>(
      $request,
    );
  }

  @override
  Future<Response<ApiResponseListString>> _apiMetaTaskPrioritiesGet({
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'taskPriorities',
      consumes: [],
      produces: [],
      security: [],
      tags: ["meta-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/meta/task-priorities');
    final Request $request = Request(
      'GET',
      $url,
      client.baseUrl,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseListString, ApiResponseListString>($request);
  }

  @override
  Future<Response<ApiResponseListString>> _apiMetaTaskStatusesGet({
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'taskStatuses',
      consumes: [],
      produces: [],
      security: [],
      tags: ["meta-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/meta/task-statuses');
    final Request $request = Request(
      'GET',
      $url,
      client.baseUrl,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseListString, ApiResponseListString>($request);
  }

  @override
  Future<Response<ApiResponseListDepartmentView>> _apiOrgDepartmentsGet({
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'departments',
      consumes: [],
      produces: [],
      security: [],
      tags: ["org-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/org/departments');
    final Request $request = Request(
      'GET',
      $url,
      client.baseUrl,
      tag: swaggerMetaData,
    );
    return client
        .send<ApiResponseListDepartmentView, ApiResponseListDepartmentView>(
          $request,
        );
  }

  @override
  Future<Response<ApiResponseDepartmentView>> _apiOrgDepartmentsPost({
    required SaveDepartmentRequest? body,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'createDepartment',
      consumes: [],
      produces: [],
      security: [],
      tags: ["org-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/org/departments');
    final $body = body;
    final Request $request = Request(
      'POST',
      $url,
      client.baseUrl,
      body: $body,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseDepartmentView, ApiResponseDepartmentView>(
      $request,
    );
  }

  @override
  Future<Response<ApiResponseVoid>> _apiOrgDepartmentsIdDelete({
    required int? id,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'disableDepartment',
      consumes: [],
      produces: [],
      security: [],
      tags: ["org-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/org/departments/${id}');
    final Request $request = Request(
      'DELETE',
      $url,
      client.baseUrl,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseVoid, ApiResponseVoid>($request);
  }

  @override
  Future<Response<ApiResponseDepartmentView>> _apiOrgDepartmentsIdPut({
    required int? id,
    required SaveDepartmentRequest? body,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'updateDepartment',
      consumes: [],
      produces: [],
      security: [],
      tags: ["org-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/org/departments/${id}');
    final $body = body;
    final Request $request = Request(
      'PUT',
      $url,
      client.baseUrl,
      body: $body,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseDepartmentView, ApiResponseDepartmentView>(
      $request,
    );
  }

  @override
  Future<Response<ApiResponseDepartmentView>> _apiOrgDepartmentsIdMembersPost({
    required int? id,
    required MemberRequest? body,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'addDepartmentMember',
      consumes: [],
      produces: [],
      security: [],
      tags: ["org-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/org/departments/${id}/members');
    final $body = body;
    final Request $request = Request(
      'POST',
      $url,
      client.baseUrl,
      body: $body,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseDepartmentView, ApiResponseDepartmentView>(
      $request,
    );
  }

  @override
  Future<Response<ApiResponseDepartmentView>>
  _apiOrgDepartmentsIdMembersUserIdDelete({
    required int? id,
    required int? userId,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'removeDepartmentMember',
      consumes: [],
      produces: [],
      security: [],
      tags: ["org-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/org/departments/${id}/members/${userId}');
    final Request $request = Request(
      'DELETE',
      $url,
      client.baseUrl,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseDepartmentView, ApiResponseDepartmentView>(
      $request,
    );
  }

  @override
  Future<Response<ApiResponseListTeamView>> _apiOrgTeamsGet({
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'teams',
      consumes: [],
      produces: [],
      security: [],
      tags: ["org-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/org/teams');
    final Request $request = Request(
      'GET',
      $url,
      client.baseUrl,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseListTeamView, ApiResponseListTeamView>(
      $request,
    );
  }

  @override
  Future<Response<ApiResponseTeamView>> _apiOrgTeamsPost({
    required SaveTeamRequest? body,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'createTeam',
      consumes: [],
      produces: [],
      security: [],
      tags: ["org-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/org/teams');
    final $body = body;
    final Request $request = Request(
      'POST',
      $url,
      client.baseUrl,
      body: $body,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseTeamView, ApiResponseTeamView>($request);
  }

  @override
  Future<Response<ApiResponseVoid>> _apiOrgTeamsIdDelete({
    required int? id,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'disableTeam',
      consumes: [],
      produces: [],
      security: [],
      tags: ["org-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/org/teams/${id}');
    final Request $request = Request(
      'DELETE',
      $url,
      client.baseUrl,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseVoid, ApiResponseVoid>($request);
  }

  @override
  Future<Response<ApiResponseTeamView>> _apiOrgTeamsIdPut({
    required int? id,
    required SaveTeamRequest? body,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'updateTeam',
      consumes: [],
      produces: [],
      security: [],
      tags: ["org-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/org/teams/${id}');
    final $body = body;
    final Request $request = Request(
      'PUT',
      $url,
      client.baseUrl,
      body: $body,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseTeamView, ApiResponseTeamView>($request);
  }

  @override
  Future<Response<ApiResponseTeamView>> _apiOrgTeamsIdMembersPost({
    required int? id,
    required MemberRequest? body,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'addTeamMember',
      consumes: [],
      produces: [],
      security: [],
      tags: ["org-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/org/teams/${id}/members');
    final $body = body;
    final Request $request = Request(
      'POST',
      $url,
      client.baseUrl,
      body: $body,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseTeamView, ApiResponseTeamView>($request);
  }

  @override
  Future<Response<ApiResponseTeamView>> _apiOrgTeamsIdMembersUserIdDelete({
    required int? id,
    required int? userId,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'removeTeamMember',
      consumes: [],
      produces: [],
      security: [],
      tags: ["org-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/org/teams/${id}/members/${userId}');
    final Request $request = Request(
      'DELETE',
      $url,
      client.baseUrl,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseTeamView, ApiResponseTeamView>($request);
  }

  @override
  Future<Response<ApiResponseOrgNode>> _apiOrgTreeGet({
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'tree',
      consumes: [],
      produces: [],
      security: [],
      tags: ["org-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/org/tree');
    final Request $request = Request(
      'GET',
      $url,
      client.baseUrl,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseOrgNode, ApiResponseOrgNode>($request);
  }

  @override
  Future<Response<ApiResponseProfileView>> _apiProfileGet({
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'profile',
      consumes: [],
      produces: [],
      security: [],
      tags: ["profile-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/profile');
    final Request $request = Request(
      'GET',
      $url,
      client.baseUrl,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseProfileView, ApiResponseProfileView>(
      $request,
    );
  }

  @override
  Future<Response<ApiResponseProfileView>> _apiProfilePut({
    required UpdateProfileRequest? body,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'update_2',
      consumes: [],
      produces: [],
      security: [],
      tags: ["profile-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/profile');
    final $body = body;
    final Request $request = Request(
      'PUT',
      $url,
      client.baseUrl,
      body: $body,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseProfileView, ApiResponseProfileView>(
      $request,
    );
  }

  @override
  Future<Response<ApiResponseProfileStats>> _apiProfileStatsGet({
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'stats',
      consumes: [],
      produces: [],
      security: [],
      tags: ["profile-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/profile/stats');
    final Request $request = Request(
      'GET',
      $url,
      client.baseUrl,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseProfileStats, ApiResponseProfileStats>(
      $request,
    );
  }

  @override
  Future<Response<ApiResponseListTaskView>> _apiTasksGet({
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'list_1',
      consumes: [],
      produces: [],
      security: [],
      tags: ["task-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/tasks');
    final Request $request = Request(
      'GET',
      $url,
      client.baseUrl,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseListTaskView, ApiResponseListTaskView>(
      $request,
    );
  }

  @override
  Future<Response<ApiResponseTaskView>> _apiTasksPost({
    required CreateTaskRequest? body,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'create_1',
      consumes: [],
      produces: [],
      security: [],
      tags: ["task-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/tasks');
    final $body = body;
    final Request $request = Request(
      'POST',
      $url,
      client.baseUrl,
      body: $body,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseTaskView, ApiResponseTaskView>($request);
  }

  @override
  Future<Response<ApiResponseCalendarMonth>> _apiTasksCalendarGet({
    required int? year,
    required int? month,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'calendar',
      consumes: [],
      produces: [],
      security: [],
      tags: ["task-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/tasks/calendar');
    final Map<String, dynamic> $params = <String, dynamic>{
      'year': year,
      'month': month,
    };
    final Request $request = Request(
      'GET',
      $url,
      client.baseUrl,
      parameters: $params,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseCalendarMonth, ApiResponseCalendarMonth>(
      $request,
    );
  }

  @override
  Future<Response<ApiResponseHomePanels>> _apiTasksHomeGet({
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'home',
      consumes: [],
      produces: [],
      security: [],
      tags: ["task-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/tasks/home');
    final Request $request = Request(
      'GET',
      $url,
      client.baseUrl,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseHomePanels, ApiResponseHomePanels>($request);
  }

  @override
  Future<Response<ApiResponseVoid>> _apiTasksIdDelete({
    required int? id,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'disable_1',
      consumes: [],
      produces: [],
      security: [],
      tags: ["task-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/tasks/${id}');
    final Request $request = Request(
      'DELETE',
      $url,
      client.baseUrl,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseVoid, ApiResponseVoid>($request);
  }

  @override
  Future<Response<ApiResponseTaskView>> _apiTasksIdGet({
    required int? id,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'get_1',
      consumes: [],
      produces: [],
      security: [],
      tags: ["task-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/tasks/${id}');
    final Request $request = Request(
      'GET',
      $url,
      client.baseUrl,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseTaskView, ApiResponseTaskView>($request);
  }

  @override
  Future<Response<ApiResponseTaskView>> _apiTasksIdPut({
    required int? id,
    required UpdateTaskRequest? body,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'update_1',
      consumes: [],
      produces: [],
      security: [],
      tags: ["task-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/tasks/${id}');
    final $body = body;
    final Request $request = Request(
      'PUT',
      $url,
      client.baseUrl,
      body: $body,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseTaskView, ApiResponseTaskView>($request);
  }

  @override
  Future<Response<ApiResponseListJournalEntryView>> _apiTasksIdEntriesGet({
    required int? id,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'entries',
      consumes: [],
      produces: [],
      security: [],
      tags: ["task-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/tasks/${id}/entries');
    final Request $request = Request(
      'GET',
      $url,
      client.baseUrl,
      tag: swaggerMetaData,
    );
    return client
        .send<ApiResponseListJournalEntryView, ApiResponseListJournalEntryView>(
          $request,
        );
  }

  @override
  Future<Response<ApiResponseTaskView>> _apiTasksIdFinishPost({
    required int? id,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'finish',
      consumes: [],
      produces: [],
      security: [],
      tags: ["task-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/tasks/${id}/finish');
    final Request $request = Request(
      'POST',
      $url,
      client.baseUrl,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseTaskView, ApiResponseTaskView>($request);
  }

  @override
  Future<Response<ApiResponseTaskView>> _apiTasksIdReopenPost({
    required int? id,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'reopen',
      consumes: [],
      produces: [],
      security: [],
      tags: ["task-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/tasks/${id}/reopen');
    final Request $request = Request(
      'POST',
      $url,
      client.baseUrl,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseTaskView, ApiResponseTaskView>($request);
  }

  @override
  Future<Response<ApiResponseListUserSummary>> _apiUsersGet({
    bool? includeDisabled,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'list',
      consumes: [],
      produces: [],
      security: [],
      tags: ["user-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/users');
    final Map<String, dynamic> $params = <String, dynamic>{
      'includeDisabled': includeDisabled,
    };
    final Request $request = Request(
      'GET',
      $url,
      client.baseUrl,
      parameters: $params,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseListUserSummary, ApiResponseListUserSummary>(
      $request,
    );
  }

  @override
  Future<Response<ApiResponseUserSummary>> _apiUsersPost({
    required CreateUserRequest? body,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'create',
      consumes: [],
      produces: [],
      security: [],
      tags: ["user-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/users');
    final $body = body;
    final Request $request = Request(
      'POST',
      $url,
      client.baseUrl,
      body: $body,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseUserSummary, ApiResponseUserSummary>(
      $request,
    );
  }

  @override
  Future<Response<ApiResponseVoid>> _apiUsersIdDelete({
    required int? id,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'disable',
      consumes: [],
      produces: [],
      security: [],
      tags: ["user-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/users/${id}');
    final Request $request = Request(
      'DELETE',
      $url,
      client.baseUrl,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseVoid, ApiResponseVoid>($request);
  }

  @override
  Future<Response<ApiResponseUserSummary>> _apiUsersIdGet({
    required int? id,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'get',
      consumes: [],
      produces: [],
      security: [],
      tags: ["user-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/users/${id}');
    final Request $request = Request(
      'GET',
      $url,
      client.baseUrl,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseUserSummary, ApiResponseUserSummary>(
      $request,
    );
  }

  @override
  Future<Response<ApiResponseUserSummary>> _apiUsersIdPut({
    required int? id,
    required UpdateUserRequest? body,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'update',
      consumes: [],
      produces: [],
      security: [],
      tags: ["user-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/users/${id}');
    final $body = body;
    final Request $request = Request(
      'PUT',
      $url,
      client.baseUrl,
      body: $body,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseUserSummary, ApiResponseUserSummary>(
      $request,
    );
  }

  @override
  Future<Response<ApiResponseVoid>> _apiUsersIdEnablePost({
    required int? id,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'enable',
      consumes: [],
      produces: [],
      security: [],
      tags: ["user-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/users/${id}/enable');
    final Request $request = Request(
      'POST',
      $url,
      client.baseUrl,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseVoid, ApiResponseVoid>($request);
  }
}
