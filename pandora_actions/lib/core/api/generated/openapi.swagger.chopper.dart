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
  Future<Response<ApiResponsePageResultDepartmentSummary>> _apiDepartmentsGet({
    String? authorization,
    String? name,
    int? page,
    int? size,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '分页读取部门集合',
      operationId: 'departmentList',
      consumes: [],
      produces: [],
      security: [],
      tags: ["部门"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/departments');
    final Map<String, dynamic> $params = <String, dynamic>{
      'name': name,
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
      ApiResponsePageResultDepartmentSummary,
      ApiResponsePageResultDepartmentSummary
    >($request);
  }

  @override
  Future<Response<ApiResponseDepartmentDetail>> _apiDepartmentsPost({
    String? authorization,
    required CreateDepartmentRequest? body,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '创建部门',
      operationId: 'departmentCreate',
      consumes: [],
      produces: [],
      security: [],
      tags: ["部门"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/departments');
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
    return client
        .send<ApiResponseDepartmentDetail, ApiResponseDepartmentDetail>(
          $request,
        );
  }

  @override
  Future<Response<ApiResponseCountResult>> _apiDepartmentsCountGet({
    String? authorization,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '读取部门数',
      operationId: 'departmentCount',
      consumes: [],
      produces: [],
      security: [],
      tags: ["部门"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/departments/count');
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
    return client.send<ApiResponseCountResult, ApiResponseCountResult>(
      $request,
    );
  }

  @override
  Future<Response<ApiResponseVoid>> _apiDepartmentsDeptIdDelete({
    String? authorization,
    required int? deptId,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '逻辑删除部门',
      operationId: 'departmentDelete',
      consumes: [],
      produces: [],
      security: [],
      tags: ["部门"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/departments/${deptId}');
    final Map<String, String> $headers = {
      if (authorization != null) 'Authorization': authorization,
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
  Future<Response<ApiResponseDepartmentDetail>> _apiDepartmentsDeptIdGet({
    String? authorization,
    required int? deptId,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '读取单个部门详情',
      operationId: 'departmentDetail',
      consumes: [],
      produces: [],
      security: [],
      tags: ["部门"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/departments/${deptId}');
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
    return client
        .send<ApiResponseDepartmentDetail, ApiResponseDepartmentDetail>(
          $request,
        );
  }

  @override
  Future<Response<ApiResponseDepartmentDetail>> _apiDepartmentsDeptIdPut({
    String? authorization,
    required int? deptId,
    required UpdateDepartmentRequest? body,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '修改部门',
      operationId: 'departmentUpdate',
      consumes: [],
      produces: [],
      security: [],
      tags: ["部门"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/departments/${deptId}');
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
        .send<ApiResponseDepartmentDetail, ApiResponseDepartmentDetail>(
          $request,
        );
  }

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
      operationId: 'create',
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
      operationId: 'edit',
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
  Future<Response<ApiResponsePageResultTeamSummary>> _apiTeamsGet({
    String? authorization,
    String? name,
    int? page,
    int? size,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '分页读取团队集合',
      operationId: 'teamList',
      consumes: [],
      produces: [],
      security: [],
      tags: ["团队"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/teams');
    final Map<String, dynamic> $params = <String, dynamic>{
      'name': name,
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
      ApiResponsePageResultTeamSummary,
      ApiResponsePageResultTeamSummary
    >($request);
  }

  @override
  Future<Response<ApiResponseTeamDetail>> _apiTeamsPost({
    String? authorization,
    required CreateTeamRequest? body,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '创建团队',
      operationId: 'teamCreate',
      consumes: [],
      produces: [],
      security: [],
      tags: ["团队"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/teams');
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
    return client.send<ApiResponseTeamDetail, ApiResponseTeamDetail>($request);
  }

  @override
  Future<Response<ApiResponseCountResult>> _apiTeamsCountGet({
    String? authorization,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '读取团队数',
      operationId: 'teamCount',
      consumes: [],
      produces: [],
      security: [],
      tags: ["团队"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/teams/count');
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
    return client.send<ApiResponseCountResult, ApiResponseCountResult>(
      $request,
    );
  }

  @override
  Future<Response<ApiResponseVoid>> _apiTeamsTeamIdDelete({
    String? authorization,
    required int? teamId,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '逻辑删除团队',
      operationId: 'teamDelete',
      consumes: [],
      produces: [],
      security: [],
      tags: ["团队"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/teams/${teamId}');
    final Map<String, String> $headers = {
      if (authorization != null) 'Authorization': authorization,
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
  Future<Response<ApiResponseTeamDetail>> _apiTeamsTeamIdGet({
    String? authorization,
    required int? teamId,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '读取单个团队详情',
      operationId: 'teamDetail',
      consumes: [],
      produces: [],
      security: [],
      tags: ["团队"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/teams/${teamId}');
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
    return client.send<ApiResponseTeamDetail, ApiResponseTeamDetail>($request);
  }

  @override
  Future<Response<ApiResponseTeamDetail>> _apiTeamsTeamIdPut({
    String? authorization,
    required int? teamId,
    required UpdateTeamRequest? body,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '修改团队',
      operationId: 'teamUpdate',
      consumes: [],
      produces: [],
      security: [],
      tags: ["团队"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/teams/${teamId}');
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
    return client.send<ApiResponseTeamDetail, ApiResponseTeamDetail>($request);
  }

  @override
  Future<Response<ApiResponseVoid>> _apiUserDepartmentsDelete({
    String? authorization,
    int? userId,
    int? deptId,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '移除用户—部门关系',
      operationId: 'userDepartmentRemove',
      consumes: [],
      produces: [],
      security: [],
      tags: ["用户—部门关系"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/user-departments');
    final Map<String, dynamic> $params = <String, dynamic>{
      'userId': userId,
      'deptId': deptId,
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
  Future<Response<ApiResponseListUserDepartmentEntry>> _apiUserDepartmentsGet({
    String? authorization,
    int? userId,
    int? deptId,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '按任一端读取用户—部门关系集合',
      operationId: 'userDepartmentRead',
      consumes: [],
      produces: [],
      security: [],
      tags: ["用户—部门关系"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/user-departments');
    final Map<String, dynamic> $params = <String, dynamic>{
      'userId': userId,
      'deptId': deptId,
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
      ApiResponseListUserDepartmentEntry,
      ApiResponseListUserDepartmentEntry
    >($request);
  }

  @override
  Future<Response<ApiResponseUserDepartmentEntry>> _apiUserDepartmentsPost({
    String? authorization,
    required CreateUserDepartmentRequest? body,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '新增用户—部门关系',
      operationId: 'userDepartmentAdd',
      consumes: [],
      produces: [],
      security: [],
      tags: ["用户—部门关系"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/user-departments');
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
    return client
        .send<ApiResponseUserDepartmentEntry, ApiResponseUserDepartmentEntry>(
          $request,
        );
  }
}
