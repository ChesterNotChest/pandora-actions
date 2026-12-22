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
      summary: '管理端登录',
      operationId: 'adminAuthLogin',
      consumes: [],
      produces: [],
      security: [],
      tags: ["认证"],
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
  Future<Response<ApiResponseSessionInfo>> _apiAdminAuthMeGet({
    String? authorization,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '校验当前管理端会话',
      operationId: 'adminAuthMe',
      consumes: [],
      produces: [],
      security: [],
      tags: ["认证"],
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
    return client.send<ApiResponseSessionInfo, ApiResponseSessionInfo>(
      $request,
    );
  }

  @override
  Future<Response<ApiResponseSetupStatus>> _apiAdminAuthSetupGet({
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '查询管理端首次设置状态',
      operationId: 'adminSetupStatus',
      consumes: [],
      produces: [],
      security: [],
      tags: ["认证"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/admin/auth/setup');
    final Request $request = Request(
      'GET',
      $url,
      client.baseUrl,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseSetupStatus, ApiResponseSetupStatus>(
      $request,
    );
  }

  @override
  Future<Response<ApiResponseVoid>> _apiAdminAuthSetupPost({
    required Registration? body,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '使用部署设置码注册管理员',
      operationId: 'registerAdministrator',
      consumes: [],
      produces: [],
      security: [],
      tags: ["认证"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/admin/auth/setup');
    final $body = body;
    final Request $request = Request(
      'POST',
      $url,
      client.baseUrl,
      body: $body,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseVoid, ApiResponseVoid>($request);
  }

  @override
  Future<Response<ApiResponsePageResultDepartmentSummary>>
  _apiAdminDepartmentsArchiveGet({
    String? authorization,
    int? page,
    int? size,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'departments',
      consumes: [],
      produces: [],
      security: [],
      tags: ["admin-organization-archive-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/admin/departments/archive');
    final Map<String, dynamic> $params = <String, dynamic>{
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
  Future<Response<ApiResponsePageResultTaskHistoryTask>>
  _apiAdminTaskHistoryGet({
    String? authorization,
    String? keyword,
    int? page,
    int? size,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'tasks',
      consumes: [],
      produces: [],
      security: [],
      tags: ["task-history-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/admin/task-history');
    final Map<String, dynamic> $params = <String, dynamic>{
      'keyword': keyword,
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
      ApiResponsePageResultTaskHistoryTask,
      ApiResponsePageResultTaskHistoryTask
    >($request);
  }

  @override
  Future<Response<ApiResponsePageResultTaskHistoryTask>>
  _apiAdminTaskHistoryArchiveGet({
    String? authorization,
    String? keyword,
    int? page,
    int? size,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'archivedTasks',
      consumes: [],
      produces: [],
      security: [],
      tags: ["task-history-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/admin/task-history/archive');
    final Map<String, dynamic> $params = <String, dynamic>{
      'keyword': keyword,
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
      ApiResponsePageResultTaskHistoryTask,
      ApiResponsePageResultTaskHistoryTask
    >($request);
  }

  @override
  Future<Response<ApiResponsePageResultTaskHistoryVersion>>
  _apiAdminTaskHistoryArchiveTaskIdVersionsGet({
    String? authorization,
    required int? taskId,
    int? page,
    int? size,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'archivedVersions',
      consumes: [],
      produces: [],
      security: [],
      tags: ["task-history-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse(
      '/api/admin/task-history/archive/${taskId}/versions',
    );
    final Map<String, dynamic> $params = <String, dynamic>{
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
      ApiResponsePageResultTaskHistoryVersion,
      ApiResponsePageResultTaskHistoryVersion
    >($request);
  }

  @override
  Future<Response<ApiResponseTaskHistoryDetail>>
  _apiAdminTaskHistoryArchiveTaskIdVersionsVersionIdGet({
    String? authorization,
    required int? taskId,
    required int? versionId,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'archivedDetail',
      consumes: [],
      produces: [],
      security: [],
      tags: ["task-history-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse(
      '/api/admin/task-history/archive/${taskId}/versions/${versionId}',
    );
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
        .send<ApiResponseTaskHistoryDetail, ApiResponseTaskHistoryDetail>(
          $request,
        );
  }

  @override
  Future<Response<ApiResponseTaskHistoryDetail>>
  _apiAdminTaskHistoryTaskIdRestorePost({
    String? authorization,
    required int? taskId,
    required TaskHistoryRestoreRequest? body,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'restore',
      consumes: [],
      produces: [],
      security: [],
      tags: ["task-history-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/admin/task-history/${taskId}/restore');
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
        .send<ApiResponseTaskHistoryDetail, ApiResponseTaskHistoryDetail>(
          $request,
        );
  }

  @override
  Future<Response<ApiResponsePageResultTaskHistoryVersion>>
  _apiAdminTaskHistoryTaskIdVersionsGet({
    String? authorization,
    required int? taskId,
    int? page,
    int? size,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'versions',
      consumes: [],
      produces: [],
      security: [],
      tags: ["task-history-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/admin/task-history/${taskId}/versions');
    final Map<String, dynamic> $params = <String, dynamic>{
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
      ApiResponsePageResultTaskHistoryVersion,
      ApiResponsePageResultTaskHistoryVersion
    >($request);
  }

  @override
  Future<Response<ApiResponseTaskHistoryDetail>>
  _apiAdminTaskHistoryTaskIdVersionsVersionIdGet({
    String? authorization,
    required int? taskId,
    required int? versionId,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'detail_4',
      consumes: [],
      produces: [],
      security: [],
      tags: ["task-history-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse(
      '/api/admin/task-history/${taskId}/versions/${versionId}',
    );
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
        .send<ApiResponseTaskHistoryDetail, ApiResponseTaskHistoryDetail>(
          $request,
        );
  }

  @override
  Future<Response<ApiResponsePageResultTaskSummaryResponse>>
  _apiAdminTasksArchiveGet({
    String? authorization,
    List<String>? status,
    String? keyword,
    String? rangeStart,
    String? rangeEnd,
    int? departmentId,
    int? creatorId,
    int? responsibleUserId,
    int? page,
    int? size,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'list_2',
      consumes: [],
      produces: [],
      security: [],
      tags: ["admin-task-archive-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/admin/tasks/archive');
    final Map<String, dynamic> $params = <String, dynamic>{
      'status': status,
      'keyword': keyword,
      'rangeStart': rangeStart,
      'rangeEnd': rangeEnd,
      'departmentId': departmentId,
      'creatorId': creatorId,
      'responsibleUserId': responsibleUserId,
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
      ApiResponsePageResultTaskSummaryResponse,
      ApiResponsePageResultTaskSummaryResponse
    >($request);
  }

  @override
  Future<Response<ApiResponseTaskDetailResponse>>
  _apiAdminTasksArchiveTaskIdGet({
    String? authorization,
    required int? taskId,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'detail_3',
      consumes: [],
      produces: [],
      security: [],
      tags: ["admin-task-archive-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/admin/tasks/archive/${taskId}');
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
        .send<ApiResponseTaskDetailResponse, ApiResponseTaskDetailResponse>(
          $request,
        );
  }

  @override
  Future<Response<ApiResponsePageResultTeamSummary>> _apiAdminTeamsArchiveGet({
    String? authorization,
    int? page,
    int? size,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'teams',
      consumes: [],
      produces: [],
      security: [],
      tags: ["admin-organization-archive-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/admin/teams/archive');
    final Map<String, dynamic> $params = <String, dynamic>{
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
  Future<Response<ApiResponseReportReadResult>> _apiAiReportsGet({
    String? authorization,
    int? holderId,
    String? date,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'read_2',
      consumes: [],
      produces: [],
      security: [],
      tags: ["ai-report-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/ai/reports');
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
    return client
        .send<ApiResponseReportReadResult, ApiResponseReportReadResult>(
          $request,
        );
  }

  @override
  Future<Response<ApiResponseReportReadResult>> _apiAiReportsRetryPost({
    String? authorization,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'retry',
      consumes: [],
      produces: [],
      security: [],
      tags: ["ai-report-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/ai/reports/retry');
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
    return client
        .send<ApiResponseReportReadResult, ApiResponseReportReadResult>(
          $request,
        );
  }

  @override
  Future<Response<ApiResponsePageResultAuditLogItem>> _apiAuditLogsGet({
    String? authorization,
    String? start,
    String? end,
    String? actorKeyword,
    String? action,
    String? targetType,
    bool? success,
    int? page,
    int? size,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '读取系统日志',
      operationId: 'auditLogList',
      consumes: [],
      produces: [],
      security: [],
      tags: ["系统日志"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/audit-logs');
    final Map<String, dynamic> $params = <String, dynamic>{
      'start': start,
      'end': end,
      'actorKeyword': actorKeyword,
      'action': action,
      'targetType': targetType,
      'success': success,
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
      ApiResponsePageResultAuditLogItem,
      ApiResponsePageResultAuditLogItem
    >($request);
  }

  @override
  Future<Response<ApiResponseAuthMetricsResponse>> _apiAuditLogsAuthMetricsGet({
    String? authorization,
    required String? from,
    required String? to,
    String? source,
    String? sourceKey,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '按时间与来源读取认证防护计数',
      operationId: 'auditLogAuthMetrics',
      consumes: [],
      produces: [],
      security: [],
      tags: ["系统日志"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/audit-logs/auth-metrics');
    final Map<String, dynamic> $params = <String, dynamic>{
      'from': from,
      'to': to,
      'source': source,
      'sourceKey': sourceKey,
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
        .send<ApiResponseAuthMetricsResponse, ApiResponseAuthMetricsResponse>(
          $request,
        );
  }

  @override
  Future<Response<ApiResponseAuditStatsResponse>> _apiAuditLogsStatsGet({
    String? authorization,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '最近52周操作结果统计',
      operationId: 'auditLogStats',
      consumes: [],
      produces: [],
      security: [],
      tags: ["系统日志"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/audit-logs/stats');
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
        .send<ApiResponseAuditStatsResponse, ApiResponseAuditStatsResponse>(
          $request,
        );
  }

  @override
  Future<Response<ApiResponseLoginResult>> _apiAuthLoginPost({
    required LoginRequest? body,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '员工端登录',
      operationId: 'authLogin',
      consumes: [],
      produces: [],
      security: [],
      tags: ["认证"],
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
      summary: '退出当前会话',
      operationId: 'authLogout',
      consumes: [],
      produces: [],
      security: [],
      tags: ["认证"],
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
  Future<Response<ApiResponseSessionInfo>> _apiAuthMeGet({
    String? authorization,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '校验当前员工端会话',
      operationId: 'authMe',
      consumes: [],
      produces: [],
      security: [],
      tags: ["认证"],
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
    return client.send<ApiResponseSessionInfo, ApiResponseSessionInfo>(
      $request,
    );
  }

  @override
  Future<Response<ApiResponseLoginResult>> _apiAuthRefreshPost({
    String? authorization,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '刷新员工端访问凭据',
      operationId: 'authRefresh',
      consumes: [],
      produces: [],
      security: [],
      tags: ["认证"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/auth/refresh');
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
    return client.send<ApiResponseLoginResult, ApiResponseLoginResult>(
      $request,
    );
  }

  @override
  Future<Response<ApiResponsePageResultCommentView>> _apiCommentsGet({
    String? authorization,
    required String? targetType,
    required int? targetId,
    int? page,
    int? size,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'page_3',
      consumes: [],
      produces: [],
      security: [],
      tags: ["comment-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/comments');
    final Map<String, dynamic> $params = <String, dynamic>{
      'targetType': targetType,
      'targetId': targetId,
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
      ApiResponsePageResultCommentView,
      ApiResponsePageResultCommentView
    >($request);
  }

  @override
  Future<Response<ApiResponseCommentView>> _apiCommentsPost({
    String? authorization,
    required CommentWrite? body,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'create_5',
      consumes: [],
      produces: [],
      security: [],
      tags: ["comment-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/comments');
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
    return client.send<ApiResponseCommentView, ApiResponseCommentView>(
      $request,
    );
  }

  @override
  Future<Response<ApiResponsePageResultCustomerDetail>> _apiCustomersGet({
    String? authorization,
    String? keyword,
    int? page,
    int? size,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'page_2',
      consumes: [],
      produces: [],
      security: [],
      tags: ["customer-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/customers');
    final Map<String, dynamic> $params = <String, dynamic>{
      'keyword': keyword,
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
      ApiResponsePageResultCustomerDetail,
      ApiResponsePageResultCustomerDetail
    >($request);
  }

  @override
  Future<Response<ApiResponseCustomerDetail>> _apiCustomersPost({
    String? authorization,
    required CustomerCreateRequest? body,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'create_4',
      consumes: [],
      produces: [],
      security: [],
      tags: ["customer-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/customers');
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
    return client.send<ApiResponseCustomerDetail, ApiResponseCustomerDetail>(
      $request,
    );
  }

  @override
  Future<Response<ApiResponseCustomerDirectoryView>> _apiCustomersDirectoryGet({
    String? authorization,
    String? keyword,
    int? page,
    int? size,
    String? customerType,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'directory',
      consumes: [],
      produces: [],
      security: [],
      tags: ["customer-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/customers/directory');
    final Map<String, dynamic> $params = <String, dynamic>{
      'keyword': keyword,
      'page': page,
      'size': size,
      'customerType': customerType,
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
      ApiResponseCustomerDirectoryView,
      ApiResponseCustomerDirectoryView
    >($request);
  }

  @override
  Future<Response<ApiResponseCustomerImportResult>> _apiCustomersImportPost({
    String? authorization,
    required CustomerImportRequest? body,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'commit',
      consumes: [],
      produces: [],
      security: [],
      tags: ["customer-import-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/customers/import');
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
        .send<ApiResponseCustomerImportResult, ApiResponseCustomerImportResult>(
          $request,
        );
  }

  @override
  Future<Response<ApiResponseCustomerImportPreview>>
  _apiCustomersImportPreviewPost({
    String? authorization,
    required CustomerImportRequest? body,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'preview',
      consumes: [],
      produces: [],
      security: [],
      tags: ["customer-import-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/customers/import/preview');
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
    return client.send<
      ApiResponseCustomerImportPreview,
      ApiResponseCustomerImportPreview
    >($request);
  }

  @override
  Future<Response<ApiResponsePageResultCustomerSummary>>
  _apiCustomersTaskCandidatesGet({
    String? authorization,
    required int? taskId,
    String? keyword,
    int? page,
    int? size,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'candidates_1',
      consumes: [],
      produces: [],
      security: [],
      tags: ["customer-task-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/customers/task-candidates');
    final Map<String, dynamic> $params = <String, dynamic>{
      'taskId': taskId,
      'keyword': keyword,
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
      ApiResponsePageResultCustomerSummary,
      ApiResponsePageResultCustomerSummary
    >($request);
  }

  @override
  Future<Response<ApiResponsePageResultCustomerSummary>>
  _apiCustomersTaskCreateCandidatesGet({
    String? authorization,
    String? keyword,
    int? page,
    int? size,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'creationCandidates',
      consumes: [],
      produces: [],
      security: [],
      tags: ["customer-task-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/customers/task-create-candidates');
    final Map<String, dynamic> $params = <String, dynamic>{
      'keyword': keyword,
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
      ApiResponsePageResultCustomerSummary,
      ApiResponsePageResultCustomerSummary
    >($request);
  }

  @override
  Future<Response<ApiResponseCustomerDetail>> _apiCustomersIdGet({
    String? authorization,
    required int? id,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'get_2',
      consumes: [],
      produces: [],
      security: [],
      tags: ["customer-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/customers/${id}');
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
    return client.send<ApiResponseCustomerDetail, ApiResponseCustomerDetail>(
      $request,
    );
  }

  @override
  Future<Response<ApiResponseCustomerDetail>> _apiCustomersIdPatch({
    String? authorization,
    required int? id,
    required CustomerUpdateRequest? body,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'patch',
      consumes: [],
      produces: [],
      security: [],
      tags: ["customer-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/customers/${id}');
    final Map<String, String> $headers = {
      if (authorization != null) 'Authorization': authorization,
    };
    final $body = body;
    final Request $request = Request(
      'PATCH',
      $url,
      client.baseUrl,
      body: $body,
      headers: $headers,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseCustomerDetail, ApiResponseCustomerDetail>(
      $request,
    );
  }

  @override
  Future<Response<ApiResponsePageResultCustomerLiaison>>
  _apiCustomersIdLiaisonsGet({
    String? authorization,
    required int? id,
    int? page,
    int? size,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'liaisonPage',
      consumes: [],
      produces: [],
      security: [],
      tags: ["customer-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/customers/${id}/liaisons');
    final Map<String, dynamic> $params = <String, dynamic>{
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
      ApiResponsePageResultCustomerLiaison,
      ApiResponsePageResultCustomerLiaison
    >($request);
  }

  @override
  Future<Response<ApiResponseCustomerLiaison>> _apiCustomersIdLiaisonsPost({
    String? authorization,
    required int? id,
    required CustomerLiaisonCreateRequest? body,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'createLiaison',
      consumes: [],
      produces: [],
      security: [],
      tags: ["customer-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/customers/${id}/liaisons');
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
    return client.send<ApiResponseCustomerLiaison, ApiResponseCustomerLiaison>(
      $request,
    );
  }

  @override
  Future<Response<ApiResponseCustomerLiaison>>
  _apiCustomersIdLiaisonsLiaisonIdGet({
    String? authorization,
    required int? id,
    required int? liaisonId,
    String? positionSize,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'getLiaison',
      consumes: [],
      produces: [],
      security: [],
      tags: ["customer-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/customers/${id}/liaisons/${liaisonId}');
    final Map<String, dynamic> $params = <String, dynamic>{
      'positionSize': positionSize,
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
    return client.send<ApiResponseCustomerLiaison, ApiResponseCustomerLiaison>(
      $request,
    );
  }

  @override
  Future<Response<ApiResponseCustomerLiaison>>
  _apiCustomersIdLiaisonsLiaisonIdReviewPost({
    String? authorization,
    required int? id,
    required int? liaisonId,
    required CustomerLiaisonReviewRequest? body,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'reviewLiaison',
      consumes: [],
      produces: [],
      security: [],
      tags: ["customer-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse(
      '/api/customers/${id}/liaisons/${liaisonId}/review',
    );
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
    return client.send<ApiResponseCustomerLiaison, ApiResponseCustomerLiaison>(
      $request,
    );
  }

  @override
  Future<Response<ApiResponsePageResultCustomerUserGrantView>>
  _apiCustomersIdUsersGet({
    String? authorization,
    required int? id,
    int? page,
    int? size,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'userPage',
      consumes: [],
      produces: [],
      security: [],
      tags: ["customer-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/customers/${id}/users');
    final Map<String, dynamic> $params = <String, dynamic>{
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
      ApiResponsePageResultCustomerUserGrantView,
      ApiResponsePageResultCustomerUserGrantView
    >($request);
  }

  @override
  Future<Response<ApiResponseCustomerUserGrantView>> _apiCustomersIdUsersPost({
    String? authorization,
    required int? id,
    required CustomerUserCreateRequest? body,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'createUser',
      consumes: [],
      produces: [],
      security: [],
      tags: ["customer-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/customers/${id}/users');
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
    return client.send<
      ApiResponseCustomerUserGrantView,
      ApiResponseCustomerUserGrantView
    >($request);
  }

  @override
  Future<Response<ApiResponseVoid>> _apiCustomersIdUsersUserIdDelete({
    String? authorization,
    required int? id,
    required int? userId,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'removeUser',
      consumes: [],
      produces: [],
      security: [],
      tags: ["customer-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/customers/${id}/users/${userId}');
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
  Future<Response<ApiResponseCustomerUserGrantView>>
  _apiCustomersIdUsersUserIdPut({
    String? authorization,
    required int? id,
    required int? userId,
    required CustomerUserWriteRequest? body,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'updateUser',
      consumes: [],
      produces: [],
      security: [],
      tags: ["customer-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/customers/${id}/users/${userId}');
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
    return client.send<
      ApiResponseCustomerUserGrantView,
      ApiResponseCustomerUserGrantView
    >($request);
  }

  @override
  Future<Response<ApiResponseListDailyItemView>> _apiDailyItemsGet({
    String? authorization,
    required String? startTimeFrom,
    required String? startTimeTo,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '读取每日事项范围',
      operationId: 'dailyItemList',
      consumes: [],
      produces: [],
      security: [],
      tags: ["每日事项"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/daily-items');
    final Map<String, dynamic> $params = <String, dynamic>{
      'start_time_from': startTimeFrom,
      'start_time_to': startTimeTo,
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
        .send<ApiResponseListDailyItemView, ApiResponseListDailyItemView>(
          $request,
        );
  }

  @override
  Future<Response<ApiResponseDailyItemView>> _apiDailyItemsPost({
    String? authorization,
    required DailyItemCreateRequest? body,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '创建每日事项',
      operationId: 'dailyItemCreate',
      consumes: [],
      produces: [],
      security: [],
      tags: ["每日事项"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/daily-items');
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
    return client.send<ApiResponseDailyItemView, ApiResponseDailyItemView>(
      $request,
    );
  }

  @override
  Future<Response<ApiResponseVoid>> _apiDailyItemsIdDelete({
    String? authorization,
    required int? id,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '逻辑删除每日事项',
      operationId: 'dailyItemDelete',
      consumes: [],
      produces: [],
      security: [],
      tags: ["每日事项"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/daily-items/${id}');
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
  Future<Response<ApiResponseDailyItemView>> _apiDailyItemsIdPatch({
    String? authorization,
    required int? id,
    required DailyItemEditRequest? body,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '部分更新每日事项',
      operationId: 'dailyItemUpdate',
      consumes: [],
      produces: [],
      security: [],
      tags: ["每日事项"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/daily-items/${id}');
    final Map<String, String> $headers = {
      if (authorization != null) 'Authorization': authorization,
    };
    final $body = body;
    final Request $request = Request(
      'PATCH',
      $url,
      client.baseUrl,
      body: $body,
      headers: $headers,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseDailyItemView, ApiResponseDailyItemView>(
      $request,
    );
  }

  @override
  Future<Response<ApiResponsePageResultDepartmentListSummary>>
  _apiDepartmentsGet({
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
      ApiResponsePageResultDepartmentListSummary,
      ApiResponsePageResultDepartmentListSummary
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
  Future<Response<ApiResponseVoid>> _apiDepartmentsDeptIdLeaderDelete({
    String? authorization,
    required int? deptId,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '解除部门负责人任命',
      operationId: 'departmentClearLeader',
      consumes: [],
      produces: [],
      security: [],
      tags: ["organization-personnel-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/departments/${deptId}/leader');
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
  Future<Response<ApiResponseVoid>> _apiDepartmentsDeptIdLeaderPut({
    String? authorization,
    required int? deptId,
    required LeaderAppointment? body,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '任命部门负责人',
      operationId: 'departmentAppointLeader',
      consumes: [],
      produces: [],
      security: [],
      tags: ["organization-personnel-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/departments/${deptId}/leader');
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
    return client.send<ApiResponseVoid, ApiResponseVoid>($request);
  }

  @override
  Future<Response<ApiResponseEmployeeContractRecognition>>
  _apiEmployeeContractRecognitionsPost({
    String? authorization,
    required EmployeeContractRecognitionRequest? body,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '用待入职上传凭据识别人员与首份合同候选字段',
      operationId: 'employeeContractOnboardingRecognition',
      consumes: [],
      produces: [],
      security: [],
      tags: ["employee-contract-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/employee-contract-recognitions');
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
    return client.send<
      ApiResponseEmployeeContractRecognition,
      ApiResponseEmployeeContractRecognition
    >($request);
  }

  @override
  Future<Response<ApiResponseEmployeeContractUpload>>
  _apiEmployeeContractUploadsPost({
    String? authorization,
    required MultipartFile file,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '上传待入职员工首份劳动合同 PDF',
      operationId: 'employeeContractOnboardingUpload',
      consumes: [],
      produces: [],
      security: [],
      tags: ["employee-contract-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/employee-contract-uploads');
    final Map<String, String> $headers = {
      if (authorization != null) 'Authorization': authorization,
    };
    final List<PartValue> $parts = <PartValue>[
      PartValueFile<MultipartFile>('file', file),
    ];
    final Request $request = Request(
      'POST',
      $url,
      client.baseUrl,
      parts: $parts,
      multipart: true,
      headers: $headers,
      tag: swaggerMetaData,
    );
    return client.send<
      ApiResponseEmployeeContractUpload,
      ApiResponseEmployeeContractUpload
    >($request);
  }

  @override
  Future<Response<ApiResponseEmployeeContractReminderResponse>>
  _apiEmployeeContractsExpiryRemindersQueryPost({
    String? authorization,
    required EmployeeContractReminderQuery? body,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '按本页人员批量读取 0-30 天到期提醒',
      operationId: 'employeeContractExpiryReminders',
      consumes: [],
      produces: [],
      security: [],
      tags: ["employee-contract-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse(
      '/api/employee-contracts/expiry-reminders/query',
    );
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
    return client.send<
      ApiResponseEmployeeContractReminderResponse,
      ApiResponseEmployeeContractReminderResponse
    >($request);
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
      operationId: 'page_1',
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
      operationId: 'create_3',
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
      operationId: 'edit_2',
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
  Future<Response<ApiResponseListHolidayCalendarDayView>>
  _apiHolidayCalendarGet({
    String? authorization,
    required String? from,
    required String? to,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '左闭右开 [from,to)，最多 366 天；缺失可信覆盖的日期返回 UNKNOWN。仅在主源真实降级到备选源时附加后端检修 diagnostics；前端不消费。',
      summary: '读取节假日日历范围',
      operationId: 'holidayCalendarRange',
      consumes: [],
      produces: [],
      security: [],
      tags: ["节假日日历"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/holiday-calendar');
    final Map<String, dynamic> $params = <String, dynamic>{
      'from': from,
      'to': to,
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
      ApiResponseListHolidayCalendarDayView,
      ApiResponseListHolidayCalendarDayView
    >($request);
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
      operationId: 'page_5',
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
  Future<Response<ApiResponsePageResultJournalScopeView>>
  _apiJournalsSubordinatesGet({
    String? authorization,
    String? start,
    String? end,
    String? creatorKeyword,
    int? page,
    int? size,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'subordinates',
      consumes: [],
      produces: [],
      security: [],
      tags: ["journal-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/journals/subordinates');
    final Map<String, dynamic> $params = <String, dynamic>{
      'start': start,
      'end': end,
      'creatorKeyword': creatorKeyword,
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
      ApiResponsePageResultJournalScopeView,
      ApiResponsePageResultJournalScopeView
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
  Future<Response<ApiResponsePageResultNotificationSummary>>
  _apiNotificationsGet({
    String? authorization,
    int? page,
    int? size,
    String? filter,
    String? category,
    String? ifNoneMatch,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'page_4',
      consumes: [],
      produces: [],
      security: [],
      tags: ["notification-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/notifications');
    final Map<String, dynamic> $params = <String, dynamic>{
      'page': page,
      'size': size,
      'filter': filter,
      'category': category,
    };
    final Map<String, String> $headers = {
      if (authorization != null) 'Authorization': authorization,
      if (ifNoneMatch != null) 'If-None-Match': ifNoneMatch,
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
      ApiResponsePageResultNotificationSummary,
      ApiResponsePageResultNotificationSummary
    >($request);
  }

  @override
  Future<Response<ApiResponseNotificationUnread>>
  _apiNotificationsUnreadCountGet({
    String? authorization,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'unread',
      consumes: [],
      produces: [],
      security: [],
      tags: ["notification-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/notifications/unread-count');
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
        .send<ApiResponseNotificationUnread, ApiResponseNotificationUnread>(
          $request,
        );
  }

  @override
  Future<Response<ApiResponseNotificationUnread>> _apiNotificationsIdDelete({
    String? authorization,
    required int? id,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'delete_1',
      consumes: [],
      produces: [],
      security: [],
      tags: ["notification-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/notifications/${id}');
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
    return client
        .send<ApiResponseNotificationUnread, ApiResponseNotificationUnread>(
          $request,
        );
  }

  @override
  Future<Response<ApiResponseNotificationDetail>> _apiNotificationsIdGet({
    String? authorization,
    required int? id,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'detail_2',
      consumes: [],
      produces: [],
      security: [],
      tags: ["notification-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/notifications/${id}');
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
        .send<ApiResponseNotificationDetail, ApiResponseNotificationDetail>(
          $request,
        );
  }

  @override
  Future<Response<ApiResponseNotificationRead>> _apiNotificationsIdReadPut({
    String? authorization,
    required int? id,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'read',
      consumes: [],
      produces: [],
      security: [],
      tags: ["notification-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/notifications/${id}/read');
    final Map<String, String> $headers = {
      if (authorization != null) 'Authorization': authorization,
    };
    final Request $request = Request(
      'PUT',
      $url,
      client.baseUrl,
      headers: $headers,
      tag: swaggerMetaData,
    );
    return client
        .send<ApiResponseNotificationRead, ApiResponseNotificationRead>(
          $request,
        );
  }

  @override
  Future<Response<ApiResponseNotificationRead>> _apiNotificationsIdUnreadPut({
    String? authorization,
    required int? id,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'markUnread',
      consumes: [],
      produces: [],
      security: [],
      tags: ["notification-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/notifications/${id}/unread');
    final Map<String, String> $headers = {
      if (authorization != null) 'Authorization': authorization,
    };
    final Request $request = Request(
      'PUT',
      $url,
      client.baseUrl,
      headers: $headers,
      tag: swaggerMetaData,
    );
    return client
        .send<ApiResponseNotificationRead, ApiResponseNotificationRead>(
          $request,
        );
  }

  @override
  Future<Response<ApiResponsePersonCalendarOverview>>
  _apiPeoplePersonIdCalendarOverviewGet({
    String? authorization,
    required int? personId,
    String? month,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '目标员工月概览',
      operationId: 'personCalendarOverview',
      consumes: [],
      produces: [],
      security: [],
      tags: ["人员概览"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/people/${personId}/calendar-overview');
    final Map<String, dynamic> $params = <String, dynamic>{'month': month};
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
      ApiResponsePersonCalendarOverview,
      ApiResponsePersonCalendarOverview
    >($request);
  }

  @override
  Future<Response<ApiResponseDetail>> _apiProfileGet({
    String? authorization,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'self',
      consumes: [],
      produces: [],
      security: [],
      tags: ["profile-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/profile');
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
    return client.send<ApiResponseDetail, ApiResponseDetail>($request);
  }

  @override
  Future<Response<ApiResponseDetail>> _apiProfilePut({
    String? authorization,
    required SelfUpdateRequest? body,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'updateSelf',
      consumes: [],
      produces: [],
      security: [],
      tags: ["profile-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/profile');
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
    return client.send<ApiResponseDetail, ApiResponseDetail>($request);
  }

  @override
  Future<Response<ApiResponseAvatarUpload>> _apiProfileAvatarPost({
    String? authorization,
    required MultipartFile file,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'uploadOwn',
      consumes: [],
      produces: [],
      security: [],
      tags: ["avatar-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/profile/avatar');
    final Map<String, String> $headers = {
      if (authorization != null) 'Authorization': authorization,
    };
    final List<PartValue> $parts = <PartValue>[
      PartValueFile<MultipartFile>('file', file),
    ];
    final Request $request = Request(
      'POST',
      $url,
      client.baseUrl,
      parts: $parts,
      multipart: true,
      headers: $headers,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseAvatarUpload, ApiResponseAvatarUpload>(
      $request,
    );
  }

  @override
  Future<Response<ApiResponseVoid>> _apiProfilePasswordPut({
    String? authorization,
    required ChangePasswordRequest? body,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'changePassword',
      consumes: [],
      produces: [],
      security: [],
      tags: ["profile-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/profile/password');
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
    return client.send<ApiResponseVoid, ApiResponseVoid>($request);
  }

  @override
  Future<Response<ApiResponsePageResultTagView>> _apiTagsGet({
    String? authorization,
    int? page,
    int? size,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'page',
      consumes: [],
      produces: [],
      security: [],
      tags: ["tag-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/tags');
    final Map<String, dynamic> $params = <String, dynamic>{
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
        .send<ApiResponsePageResultTagView, ApiResponsePageResultTagView>(
          $request,
        );
  }

  @override
  Future<Response<ApiResponseTagView>> _apiTagsPost({
    String? authorization,
    required TagWrite? body,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'create_2',
      consumes: [],
      produces: [],
      security: [],
      tags: ["tag-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/tags');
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
    return client.send<ApiResponseTagView, ApiResponseTagView>($request);
  }

  @override
  Future<Response<ApiResponseVoid>> _apiTagsTagIdDelete({
    String? authorization,
    required int? tagId,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'delete',
      consumes: [],
      produces: [],
      security: [],
      tags: ["tag-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/tags/${tagId}');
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
  Future<Response<ApiResponseTagView>> _apiTagsTagIdPut({
    String? authorization,
    required int? tagId,
    required TagWrite? body,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'edit_1',
      consumes: [],
      produces: [],
      security: [],
      tags: ["tag-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/tags/${tagId}');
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
    return client.send<ApiResponseTagView, ApiResponseTagView>($request);
  }

  @override
  Future<Response<ApiResponseBoolean>>
  _apiTargetsTargetTypeTargetIdTagEditableGet({
    String? authorization,
    required String? targetType,
    required int? targetId,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'editable',
      consumes: [],
      produces: [],
      security: [],
      tags: ["tag-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse(
      '/api/targets/${targetType}/${targetId}/tag-editable',
    );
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
    return client.send<ApiResponseBoolean, ApiResponseBoolean>($request);
  }

  @override
  Future<Response<ApiResponseListTagView>>
  _apiTargetsTargetTypeTargetIdTagsGet({
    String? authorization,
    required String? targetType,
    required int? targetId,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'selected',
      consumes: [],
      produces: [],
      security: [],
      tags: ["tag-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/targets/${targetType}/${targetId}/tags');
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
    return client.send<ApiResponseListTagView, ApiResponseListTagView>(
      $request,
    );
  }

  @override
  Future<Response<ApiResponseListTagView>>
  _apiTargetsTargetTypeTargetIdTagsOrderPut({
    String? authorization,
    required String? targetType,
    required int? targetId,
    required TagOrderRequest? body,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'reorder',
      consumes: [],
      produces: [],
      security: [],
      tags: ["tag-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse(
      '/api/targets/${targetType}/${targetId}/tags/order',
    );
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
    return client.send<ApiResponseListTagView, ApiResponseListTagView>(
      $request,
    );
  }

  @override
  Future<Response<ApiResponseListTagView>>
  _apiTargetsTargetTypeTargetIdTagsTagIdDelete({
    String? authorization,
    required String? targetType,
    required int? targetId,
    required int? tagId,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'remove',
      consumes: [],
      produces: [],
      security: [],
      tags: ["tag-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse(
      '/api/targets/${targetType}/${targetId}/tags/${tagId}',
    );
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
    return client.send<ApiResponseListTagView, ApiResponseListTagView>(
      $request,
    );
  }

  @override
  Future<Response<ApiResponseListTagView>>
  _apiTargetsTargetTypeTargetIdTagsTagIdPut({
    String? authorization,
    required String? targetType,
    required int? targetId,
    required int? tagId,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'add',
      consumes: [],
      produces: [],
      security: [],
      tags: ["tag-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse(
      '/api/targets/${targetType}/${targetId}/tags/${tagId}',
    );
    final Map<String, String> $headers = {
      if (authorization != null) 'Authorization': authorization,
    };
    final Request $request = Request(
      'PUT',
      $url,
      client.baseUrl,
      headers: $headers,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseListTagView, ApiResponseListTagView>(
      $request,
    );
  }

  @override
  Future<Response<ApiResponsePageResultTaskSummaryResponse>> _apiTasksGet({
    String? authorization,
    String? ifNoneMatch,
    List<String>? status,
    String? keyword,
    String? rangeStart,
    String? rangeEnd,
    bool? associatedOnly,
    int? associatedUserId,
    bool? mineOnly,
    bool? personalOrder,
    int? creatorId,
    int? responsibleUserId,
    int? page,
    int? size,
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
    final Map<String, dynamic> $params = <String, dynamic>{
      'status': status,
      'keyword': keyword,
      'rangeStart': rangeStart,
      'rangeEnd': rangeEnd,
      'associatedOnly': associatedOnly,
      'associatedUserId': associatedUserId,
      'mineOnly': mineOnly,
      'personalOrder': personalOrder,
      'creatorId': creatorId,
      'responsibleUserId': responsibleUserId,
      'page': page,
      'size': size,
    };
    final Map<String, String> $headers = {
      if (authorization != null) 'Authorization': authorization,
      if (ifNoneMatch != null) 'If-None-Match': ifNoneMatch,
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
      ApiResponsePageResultTaskSummaryResponse,
      ApiResponsePageResultTaskSummaryResponse
    >($request);
  }

  @override
  Future<Response<ApiResponseTaskSubmissionResponse>> _apiTasksPost({
    String? authorization,
    required TaskCreateRequest? body,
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
    return client.send<
      ApiResponseTaskSubmissionResponse,
      ApiResponseTaskSubmissionResponse
    >($request);
  }

  @override
  Future<Response<ApiResponsePageResultTaskSummaryResponse>>
  _apiTasksAssignedCandidatesGet({
    String? authorization,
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
      ApiResponsePageResultTaskSummaryResponse,
      ApiResponsePageResultTaskSummaryResponse
    >($request);
  }

  @override
  Future<Response<ApiResponseListTaskSummaryResponse>>
  _apiTasksAssignedHomeGet({
    String? authorization,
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
      if (authorization != null) 'Authorization': authorization,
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
    String? authorization,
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
      if (authorization != null) 'Authorization': authorization,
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
    String? authorization,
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
    return client.send<
      ApiResponseListPersonalTopTaskResponse,
      ApiResponseListPersonalTopTaskResponse
    >($request);
  }

  @override
  Future<Response<ApiResponseListTaskSummaryResponse>>
  _apiTasksAssignedUpcomingHomeGet({
    String? authorization,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'upcomingHome',
      consumes: [],
      produces: [],
      security: [],
      tags: ["task-user-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/tasks/assigned/upcoming-home');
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
    return client.send<
      ApiResponseListTaskSummaryResponse,
      ApiResponseListTaskSummaryResponse
    >($request);
  }

  @override
  Future<Response<ApiResponseCompletionRateResponse>>
  _apiTasksCompletionRateGet({
    String? authorization,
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
      ApiResponseCompletionRateResponse,
      ApiResponseCompletionRateResponse
    >($request);
  }

  @override
  Future<Response<ApiResponseTaskDetailResponse>> _apiTasksTaskIdGet({
    String? authorization,
    required int? taskId,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'detail_1',
      consumes: [],
      produces: [],
      security: [],
      tags: ["task-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/tasks/${taskId}');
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
        .send<ApiResponseTaskDetailResponse, ApiResponseTaskDetailResponse>(
          $request,
        );
  }

  @override
  Future<Response<ApiResponseTaskSubmissionResponse>> _apiTasksTaskIdPut({
    String? authorization,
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
    return client.send<
      ApiResponseTaskSubmissionResponse,
      ApiResponseTaskSubmissionResponse
    >($request);
  }

  @override
  Future<Response<ApiResponseListLong>> _apiTasksTaskIdAssigneesGet({
    String? authorization,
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
      if (authorization != null) 'Authorization': authorization,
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
    String? authorization,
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
        .send<ApiResponseTaskDetailResponse, ApiResponseTaskDetailResponse>(
          $request,
        );
  }

  @override
  Future<Response<ApiResponsePageResultCustomerDetail>>
  _apiTasksTaskIdCustomersGet({
    String? authorization,
    required int? taskId,
    int? page,
    int? size,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'customers',
      consumes: [],
      produces: [],
      security: [],
      tags: ["customer-task-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/tasks/${taskId}/customers');
    final Map<String, dynamic> $params = <String, dynamic>{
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
      ApiResponsePageResultCustomerDetail,
      ApiResponsePageResultCustomerDetail
    >($request);
  }

  @override
  Future<Response<ApiResponseVoid>> _apiTasksTaskIdCustomersCustomerIdDelete({
    String? authorization,
    required int? taskId,
    required int? customerId,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'unbind',
      consumes: [],
      produces: [],
      security: [],
      tags: ["customer-task-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/tasks/${taskId}/customers/${customerId}');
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
  Future<Response<ApiResponseVoid>> _apiTasksTaskIdCustomersCustomerIdPut({
    String? authorization,
    required int? taskId,
    required int? customerId,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'bind',
      consumes: [],
      produces: [],
      security: [],
      tags: ["customer-task-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/tasks/${taskId}/customers/${customerId}');
    final Map<String, String> $headers = {
      if (authorization != null) 'Authorization': authorization,
    };
    final Request $request = Request(
      'PUT',
      $url,
      client.baseUrl,
      headers: $headers,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseVoid, ApiResponseVoid>($request);
  }

  @override
  Future<Response<ApiResponseTaskDetailResponse>>
  _apiTasksTaskIdHandoverRequestsPost({
    String? authorization,
    required int? taskId,
    required HandoverSubmission? body,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'requestHandover',
      consumes: [],
      produces: [],
      security: [],
      tags: ["task-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/tasks/${taskId}/handover-requests');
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
        .send<ApiResponseTaskDetailResponse, ApiResponseTaskDetailResponse>(
          $request,
        );
  }

  @override
  Future<Response<ApiResponseTaskDetailResponse>>
  _apiTasksTaskIdHandoverRequestsRequestIdReviewPost({
    String? authorization,
    required int? taskId,
    required int? requestId,
    required HandoverReview? body,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'reviewHandover',
      consumes: [],
      produces: [],
      security: [],
      tags: ["task-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse(
      '/api/tasks/${taskId}/handover-requests/${requestId}/review',
    );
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
        .send<ApiResponseTaskDetailResponse, ApiResponseTaskDetailResponse>(
          $request,
        );
  }

  @override
  Future<Response<ApiResponseBoolean>> _apiTasksTaskIdPinPut({
    String? authorization,
    required int? taskId,
    required TaskPinRequest? body,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'setPin',
      consumes: [],
      produces: [],
      security: [],
      tags: ["task-pin-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/tasks/${taskId}/pin');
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
    return client.send<ApiResponseBoolean, ApiResponseBoolean>($request);
  }

  @override
  Future<Response<ApiResponseTaskSubmissionResponse>>
  _apiTasksTaskIdResubmitPost({
    String? authorization,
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
    return client.send<
      ApiResponseTaskSubmissionResponse,
      ApiResponseTaskSubmissionResponse
    >($request);
  }

  @override
  Future<Response<ApiResponseTaskDetailResponse>> _apiTasksTaskIdReviewPost({
    String? authorization,
    required int? taskId,
    required TaskReviewRequest? body,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: 'PENDING_REVIEW 接受进入 IN_PROGRESS，驳回进入 REJECTED；TO_BE_CLOSED 接受进入 CLOSED 并记录完成时间，驳回恢复 IN_PROGRESS。仅当前唯一审核人可执行。',
      summary: '审核任务或关闭申请',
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
        .send<ApiResponseTaskDetailResponse, ApiResponseTaskDetailResponse>(
          $request,
        );
  }

  @override
  Future<Response<ApiResponseTaskDetailResponse>> _apiTasksTaskIdTerminatePost({
    String? authorization,
    required int? taskId,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '仅当前负责人可将 IN_PROGRESS 转为 TO_BE_CLOSED；实际操作者就是当前审核人时直接完成。',
      summary: '申请验收任务',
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
      if (authorization != null) 'Authorization': authorization,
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
  Future<Response<ApiResponseVoid>> _apiTeamsTeamIdLeaderDelete({
    String? authorization,
    required int? teamId,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '解除团队负责人任命',
      operationId: 'teamClearLeader',
      consumes: [],
      produces: [],
      security: [],
      tags: ["organization-personnel-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/teams/${teamId}/leader');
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
  Future<Response<ApiResponseVoid>> _apiTeamsTeamIdLeaderPut({
    String? authorization,
    required int? teamId,
    required LeaderAppointment? body,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '任命团队负责人',
      operationId: 'teamAppointLeader',
      consumes: [],
      produces: [],
      security: [],
      tags: ["organization-personnel-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/teams/${teamId}/leader');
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
    return client.send<ApiResponseVoid, ApiResponseVoid>($request);
  }

  @override
  Future<Response<ApiResponsePageResultSummary>> _apiUsersGet({
    String? authorization,
    int? page,
    int? size,
    String? status,
    String? keyword,
    int? departmentId,
    int? teamId,
    bool? pool,
    String? realName,
    String? username,
    String? phone,
    List<String>? positions,
    List<String>? statuses,
    String? sortBy,
    String? sortDirection,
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
      'page': page,
      'size': size,
      'status': status,
      'keyword': keyword,
      'departmentId': departmentId,
      'teamId': teamId,
      'pool': pool,
      'realName': realName,
      'username': username,
      'phone': phone,
      'positions': positions,
      'statuses': statuses,
      'sortBy': sortBy,
      'sortDirection': sortDirection,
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
        .send<ApiResponsePageResultSummary, ApiResponsePageResultSummary>(
          $request,
        );
  }

  @override
  Future<Response<ApiResponseInitialPasswordDelivered>> _apiUsersPost({
    String? authorization,
    required CreateRequest? body,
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
    return client.send<
      ApiResponseInitialPasswordDelivered,
      ApiResponseInitialPasswordDelivered
    >($request);
  }

  @override
  Future<Response<ApiResponseActiveCount>> _apiUsersActiveCountGet({
    String? authorization,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'activeCount',
      consumes: [],
      produces: [],
      security: [],
      tags: ["user-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/users/active-count');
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
    return client.send<ApiResponseActiveCount, ApiResponseActiveCount>(
      $request,
    );
  }

  @override
  Future<Response<ApiResponseDetail>> _apiUsersUserIdGet({
    String? authorization,
    required int? userId,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'detail',
      consumes: [],
      produces: [],
      security: [],
      tags: ["user-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/users/${userId}');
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
    return client.send<ApiResponseDetail, ApiResponseDetail>($request);
  }

  @override
  Future<Response<ApiResponseDetail>> _apiUsersUserIdPut({
    String? authorization,
    required int? userId,
    required UpdateRequest? body,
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
    final Uri $url = Uri.parse('/api/users/${userId}');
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
    return client.send<ApiResponseDetail, ApiResponseDetail>($request);
  }

  @override
  Future<Response<String>> _apiUsersUserIdAvatarGet({
    String? authorization,
    String? ifNoneMatch,
    required int? userId,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'read_1',
      consumes: [],
      produces: [],
      security: [],
      tags: ["avatar-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/users/${userId}/avatar');
    final Map<String, String> $headers = {
      if (authorization != null) 'Authorization': authorization,
      if (ifNoneMatch != null) 'If-None-Match': ifNoneMatch,
    };
    final Request $request = Request(
      'GET',
      $url,
      client.baseUrl,
      headers: $headers,
      tag: swaggerMetaData,
    );
    return client.send<String, String>($request);
  }

  @override
  Future<Response<ApiResponseAffiliation>> _apiUsersUserIdDepartmentDelete({
    String? authorization,
    required int? userId,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '清空组织归属回员工池',
      operationId: 'userClearDepartment',
      consumes: [],
      produces: [],
      security: [],
      tags: ["organization-personnel-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/users/${userId}/department');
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
    return client.send<ApiResponseAffiliation, ApiResponseAffiliation>(
      $request,
    );
  }

  @override
  Future<Response<ApiResponseAffiliation>> _apiUsersUserIdDepartmentPut({
    String? authorization,
    required int? userId,
    required DepartmentAssignment? body,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '分配到部门直属普通成员栈',
      operationId: 'userAssignDepartment',
      consumes: [],
      produces: [],
      security: [],
      tags: ["organization-personnel-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/users/${userId}/department');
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
    return client.send<ApiResponseAffiliation, ApiResponseAffiliation>(
      $request,
    );
  }

  @override
  Future<Response<ApiResponseVoid>> _apiUsersUserIdDisablePost({
    String? authorization,
    required int? userId,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'disable_1',
      consumes: [],
      produces: [],
      security: [],
      tags: ["user-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/users/${userId}/disable');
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
  Future<Response<ApiResponseEmployeeContractRecognition>>
  _apiUsersUserIdEmployeeContractRecognitionsPost({
    String? authorization,
    required int? userId,
    required EmployeeContractRecognitionRequest? body,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '用本次上传凭据识别人员与合同候选字段',
      operationId: 'employeeContractRecognition',
      consumes: [],
      produces: [],
      security: [],
      tags: ["employee-contract-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse(
      '/api/users/${userId}/employee-contract-recognitions',
    );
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
    return client.send<
      ApiResponseEmployeeContractRecognition,
      ApiResponseEmployeeContractRecognition
    >($request);
  }

  @override
  Future<Response<ApiResponseEmployeeContractUpload>>
  _apiUsersUserIdEmployeeContractUploadsPost({
    String? authorization,
    required int? userId,
    required MultipartFile file,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '上传真实 PDF 并取得绑定管理员、员工与对象的提交凭据',
      operationId: 'employeeContractUpload',
      consumes: [],
      produces: [],
      security: [],
      tags: ["employee-contract-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse(
      '/api/users/${userId}/employee-contract-uploads',
    );
    final Map<String, String> $headers = {
      if (authorization != null) 'Authorization': authorization,
    };
    final List<PartValue> $parts = <PartValue>[
      PartValueFile<MultipartFile>('file', file),
    ];
    final Request $request = Request(
      'POST',
      $url,
      client.baseUrl,
      parts: $parts,
      multipart: true,
      headers: $headers,
      tag: swaggerMetaData,
    );
    return client.send<
      ApiResponseEmployeeContractUpload,
      ApiResponseEmployeeContractUpload
    >($request);
  }

  @override
  Future<Response<ApiResponseEmployeeContractPage>>
  _apiUsersUserIdEmployeeContractsGet({
    String? authorization,
    required int? userId,
    int? page,
    int? size,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '分页读取员工全部劳动合同及全局默认合同',
      operationId: 'employeeContractList',
      consumes: [],
      produces: [],
      security: [],
      tags: ["employee-contract-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/users/${userId}/employee-contracts');
    final Map<String, dynamic> $params = <String, dynamic>{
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
        .send<ApiResponseEmployeeContractPage, ApiResponseEmployeeContractPage>(
          $request,
        );
  }

  @override
  Future<Response<ApiResponseEmployeeContractItem>>
  _apiUsersUserIdEmployeeContractsPost({
    String? authorization,
    required int? userId,
    required EmployeeContractCreateRequest? body,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '用本次上传凭据创建合同事实',
      operationId: 'employeeContractCreate',
      consumes: [],
      produces: [],
      security: [],
      tags: ["employee-contract-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/users/${userId}/employee-contracts');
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
        .send<ApiResponseEmployeeContractItem, ApiResponseEmployeeContractItem>(
          $request,
        );
  }

  @override
  Future<Response<ApiResponseEmployeeContractItem>>
  _apiUsersUserIdEmployeeContractsContractIdGet({
    String? authorization,
    required int? userId,
    required int? contractId,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '按员工和合同标识读取单份合同',
      operationId: 'employeeContractDetail',
      consumes: [],
      produces: [],
      security: [],
      tags: ["employee-contract-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse(
      '/api/users/${userId}/employee-contracts/${contractId}',
    );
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
        .send<ApiResponseEmployeeContractItem, ApiResponseEmployeeContractItem>(
          $request,
        );
  }

  @override
  Future<Response<StreamingResponseBody>>
  _apiUsersUserIdEmployeeContractsContractIdAttachmentGet({
    String? authorization,
    required int? userId,
    required int? contractId,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '经认证流式下载所选合同的私有 PDF 附件',
      operationId: 'employeeContractAttachment',
      consumes: [],
      produces: [],
      security: [],
      tags: ["employee-contract-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse(
      '/api/users/${userId}/employee-contracts/${contractId}/attachment',
    );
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
    return client.send<StreamingResponseBody, StreamingResponseBody>($request);
  }

  @override
  Future<Response<ApiResponseEmployeeContractDisableResult>>
  _apiUsersUserIdEmployeeContractsContractIdDisablePost({
    String? authorization,
    required int? userId,
    required int? contractId,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '不可逆停用合同并幂等返回首次停用时刻',
      operationId: 'employeeContractDisable',
      consumes: [],
      produces: [],
      security: [],
      tags: ["employee-contract-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse(
      '/api/users/${userId}/employee-contracts/${contractId}/disable',
    );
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
    return client.send<
      ApiResponseEmployeeContractDisableResult,
      ApiResponseEmployeeContractDisableResult
    >($request);
  }

  @override
  Future<Response<ApiResponseInitialPasswordDelivered>>
  _apiUsersUserIdPasswordResetPost({
    String? authorization,
    required int? userId,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'resetPassword',
      consumes: [],
      produces: [],
      security: [],
      tags: ["user-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/users/${userId}/password-reset');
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
    return client.send<
      ApiResponseInitialPasswordDelivered,
      ApiResponseInitialPasswordDelivered
    >($request);
  }

  @override
  Future<Response<ApiResponseVoid>> _apiUsersUserIdRestorePost({
    String? authorization,
    required int? userId,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '复职并清空组织归属回员工池',
      operationId: 'userRestore',
      consumes: [],
      produces: [],
      security: [],
      tags: ["organization-personnel-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/users/${userId}/restore');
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
  Future<Response<ApiResponseAffiliation>> _apiUsersUserIdTeamDelete({
    String? authorization,
    required int? userId,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '移除团队归属保留部门',
      operationId: 'userClearTeam',
      consumes: [],
      produces: [],
      security: [],
      tags: ["organization-personnel-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/users/${userId}/team');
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
    return client.send<ApiResponseAffiliation, ApiResponseAffiliation>(
      $request,
    );
  }

  @override
  Future<Response<ApiResponseAffiliation>> _apiUsersUserIdTeamPut({
    String? authorization,
    required int? userId,
    required TeamAssignment? body,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '分配到团队普通成员栈',
      operationId: 'userAssignTeam',
      consumes: [],
      produces: [],
      security: [],
      tags: ["organization-personnel-controller"],
      deprecated: false,
    ),
  }) {
    final Uri $url = Uri.parse('/api/users/${userId}/team');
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
    return client.send<ApiResponseAffiliation, ApiResponseAffiliation>(
      $request,
    );
  }
}
