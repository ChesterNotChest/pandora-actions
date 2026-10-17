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
  Future<Response<ApiResponseReportReadResult>> _apiAiReportsGet({
    int? holderId,
    String? date,
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'read',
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
    final Request $request = Request(
      'GET',
      $url,
      client.baseUrl,
      parameters: $params,
      tag: swaggerMetaData,
    );
    return client
        .send<ApiResponseReportReadResult, ApiResponseReportReadResult>(
          $request,
        );
  }

  @override
  Future<Response<ApiResponseDetail>> _apiProfileGet({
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
    final Request $request = Request(
      'GET',
      $url,
      client.baseUrl,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseDetail, ApiResponseDetail>($request);
  }

  @override
  Future<Response<ApiResponseDetail>> _apiProfilePut({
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
    final $body = body;
    final Request $request = Request(
      'PUT',
      $url,
      client.baseUrl,
      body: $body,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseDetail, ApiResponseDetail>($request);
  }

  @override
  Future<Response<ApiResponseVoid>> _apiProfilePasswordPut({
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
    final $body = body;
    final Request $request = Request(
      'PUT',
      $url,
      client.baseUrl,
      body: $body,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseVoid, ApiResponseVoid>($request);
  }

  @override
  Future<Response<ApiResponsePageResultSummary>> _apiUsersGet({
    int? page,
    int? size,
    String? status,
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
    };
    final Request $request = Request(
      'GET',
      $url,
      client.baseUrl,
      parameters: $params,
      tag: swaggerMetaData,
    );
    return client
        .send<ApiResponsePageResultSummary, ApiResponsePageResultSummary>(
          $request,
        );
  }

  @override
  Future<Response<ApiResponseInitialPasswordDelivered>> _apiUsersPost({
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
    final $body = body;
    final Request $request = Request(
      'POST',
      $url,
      client.baseUrl,
      body: $body,
      tag: swaggerMetaData,
    );
    return client.send<
      ApiResponseInitialPasswordDelivered,
      ApiResponseInitialPasswordDelivered
    >($request);
  }

  @override
  Future<Response<ApiResponseActiveCount>> _apiUsersActiveCountGet({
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
    final Request $request = Request(
      'GET',
      $url,
      client.baseUrl,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseActiveCount, ApiResponseActiveCount>(
      $request,
    );
  }

  @override
  Future<Response<ApiResponseDetail>> _apiUsersUserIdGet({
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
    final Request $request = Request(
      'GET',
      $url,
      client.baseUrl,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseDetail, ApiResponseDetail>($request);
  }

  @override
  Future<Response<ApiResponseDetail>> _apiUsersUserIdPut({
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
    final $body = body;
    final Request $request = Request(
      'PUT',
      $url,
      client.baseUrl,
      body: $body,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseDetail, ApiResponseDetail>($request);
  }

  @override
  Future<Response<ApiResponseVoid>> _apiUsersUserIdDisablePost({
    required int? userId,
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
    final Uri $url = Uri.parse('/api/users/${userId}/disable');
    final Request $request = Request(
      'POST',
      $url,
      client.baseUrl,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseVoid, ApiResponseVoid>($request);
  }

  @override
  Future<Response<ApiResponseInitialPasswordDelivered>>
  _apiUsersUserIdPasswordResetPost({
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
    final Request $request = Request(
      'POST',
      $url,
      client.baseUrl,
      tag: swaggerMetaData,
    );
    return client.send<
      ApiResponseInitialPasswordDelivered,
      ApiResponseInitialPasswordDelivered
    >($request);
  }
}
