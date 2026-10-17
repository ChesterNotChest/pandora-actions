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
}
