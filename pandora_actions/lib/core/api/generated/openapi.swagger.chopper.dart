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
  Future<Response<ApiResponseLoginResult>> _apiAdminAuthLoginPost({
    required LoginRequest? body,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'adminLogin',
      consumes: [],
      produces: [],
      security: [],
      tags: ["auth-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/admin/auth/login');
    final $body = body;
    final Request $request = Request(
      'POST',
      $url,
      client.baseUrl,
      body: $body,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseLoginResult, ApiResponseLoginResult>(
      $request,
    );
  }

  @override
  Future<Response<ApiResponseCurrentUser>> _apiAdminAuthMeGet({
    String? authorization,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'adminMe',
      consumes: [],
      produces: [],
      security: [],
      tags: ["auth-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/admin/auth/me');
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
    return client.send<ApiResponseCurrentUser, ApiResponseCurrentUser>(
      $request,
    );
  }

  @override
  Future<Response<ApiResponseLoginResult>> _apiAuthLoginPost({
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
    return client.send<ApiResponseLoginResult, ApiResponseLoginResult>(
      $request,
    );
  }

  @override
  Future<Response<ApiResponseVoid>> _apiAuthLogoutPost({
    String? authorization,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'logout',
      consumes: [],
      produces: [],
      security: [],
      tags: ["auth-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/auth/logout');
    final Map<String, String> $headers = {
      if (authorization != null) 'Authorization': authorization,
    };
    final Request $request = Request(
      'POST',
      $url,
      client.baseUrl,
      headers: $headers,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseVoid, ApiResponseVoid>($request);
  }

  @override
  Future<Response<ApiResponseCurrentUser>> _apiAuthMeGet({
    String? authorization,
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
    return client.send<ApiResponseCurrentUser, ApiResponseCurrentUser>(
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
  Future<Response<ApiResponseReportView>> _apiReportsGet({
    String? authorization,
    required int? holderId,
    required String? date,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'read',
      consumes: [],
      produces: [],
      security: [],
      tags: ["report-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/reports');
    final Map<String, dynamic> $params = <String, dynamic>{
      'holderId': holderId,
      'date': date,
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
    return client.send<ApiResponseReportView, ApiResponseReportView>($request);
  }
}
