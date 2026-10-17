// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element_parameter

import 'package:json_annotation/json_annotation.dart';
import 'package:json_annotation/json_annotation.dart' as json;
import 'package:collection/collection.dart';

import 'dart:convert';

import 'package:chopper/chopper.dart';

import 'client_mapping.dart';

import 'dart:async';

import 'package:http/http.dart' as http;
import 'package:http/http.dart' show MultipartFile;
import 'package:chopper/chopper.dart' as chopper;

import 'openapi.enums.swagger.dart' as enums;
import 'openapi.metadata.swagger.dart';
export 'openapi.enums.swagger.dart';

part 'openapi.swagger.chopper.dart';
part 'openapi.swagger.g.dart';

// **************************************************************************
// SwaggerChopperGenerator
// **************************************************************************

@ChopperApi()
abstract class Openapi extends ChopperService {
  static Openapi create({
    ChopperClient? client,
    http.Client? httpClient,
    Authenticator? authenticator,
    ErrorConverter? errorConverter,
    Converter? converter,
    Uri? baseUrl,
    List<Interceptor>? interceptors,
  }) {
    if (client != null) {
      return _$Openapi(client);
    }

    final newClient = ChopperClient(
      services: [_$Openapi()],
      converter: converter ?? $JsonSerializableConverter(),
      interceptors: interceptors ?? [],
      client: httpClient,
      authenticator: authenticator,
      errorConverter: errorConverter,
      baseUrl: baseUrl,
    );
    return _$Openapi(newClient);
  }

  ///
  ///@param X-Actor-User-Id
  ///@param status
  ///@param page
  ///@param size
  Future<chopper.Response<ApiResponsePageResponseTaskSummaryResponse>>
  apiTasksGet({
    String? xActorUserId,
    List<String>? status,
    int? page,
    int? size,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponsePageResponseTaskSummaryResponse,
      () => ApiResponsePageResponseTaskSummaryResponse.fromJsonFactory,
    );

    return _apiTasksGet(
      xActorUserId: xActorUserId?.toString(),
      status: status,
      page: page,
      size: size,
    );
  }

  ///
  ///@param X-Actor-User-Id
  ///@param status
  ///@param page
  ///@param size
  @GET(path: '/api/tasks')
  Future<chopper.Response<ApiResponsePageResponseTaskSummaryResponse>>
  _apiTasksGet({
    @Header('X-Actor-User-Id') String? xActorUserId,
    @Query('status') List<String>? status,
    @Query('page') int? page,
    @Query('size') int? size,
    @chopper.Tag()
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
  });

  ///
  ///@param X-Actor-User-Id
  Future<chopper.Response<ApiResponseTaskSubmissionResponse>> apiTasksPost({
    String? xActorUserId,
    required TaskCreateRequest? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseTaskSubmissionResponse,
      () => ApiResponseTaskSubmissionResponse.fromJsonFactory,
    );

    return _apiTasksPost(xActorUserId: xActorUserId?.toString(), body: body);
  }

  ///
  ///@param X-Actor-User-Id
  @POST(path: '/api/tasks', optionalBody: true)
  Future<chopper.Response<ApiResponseTaskSubmissionResponse>> _apiTasksPost({
    @Header('X-Actor-User-Id') String? xActorUserId,
    @Body() required TaskCreateRequest? body,
    @chopper.Tag()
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
  });

  ///
  ///@param month
  Future<chopper.Response<ApiResponseCompletionRateResponse>>
  apiTasksCompletionRateGet({String? month}) {
    generatedMapping.putIfAbsent(
      ApiResponseCompletionRateResponse,
      () => ApiResponseCompletionRateResponse.fromJsonFactory,
    );

    return _apiTasksCompletionRateGet(month: month);
  }

  ///
  ///@param month
  @GET(path: '/api/tasks/completion-rate')
  Future<chopper.Response<ApiResponseCompletionRateResponse>>
  _apiTasksCompletionRateGet({
    @Query('month') String? month,
    @chopper.Tag()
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
  });

  ///
  ///@param X-Actor-User-Id
  ///@param taskId
  Future<chopper.Response<ApiResponseTaskDetailResponse>> apiTasksTaskIdGet({
    String? xActorUserId,
    required int? taskId,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseTaskDetailResponse,
      () => ApiResponseTaskDetailResponse.fromJsonFactory,
    );

    return _apiTasksTaskIdGet(
      xActorUserId: xActorUserId?.toString(),
      taskId: taskId,
    );
  }

  ///
  ///@param X-Actor-User-Id
  ///@param taskId
  @GET(path: '/api/tasks/{taskId}')
  Future<chopper.Response<ApiResponseTaskDetailResponse>> _apiTasksTaskIdGet({
    @Header('X-Actor-User-Id') String? xActorUserId,
    @Path('taskId') required int? taskId,
    @chopper.Tag()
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
  });

  ///
  ///@param X-Actor-User-Id
  ///@param taskId
  Future<chopper.Response<ApiResponseTaskDetailResponse>> apiTasksTaskIdPut({
    String? xActorUserId,
    required int? taskId,
    required TaskEditRequest? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseTaskDetailResponse,
      () => ApiResponseTaskDetailResponse.fromJsonFactory,
    );

    return _apiTasksTaskIdPut(
      xActorUserId: xActorUserId?.toString(),
      taskId: taskId,
      body: body,
    );
  }

  ///
  ///@param X-Actor-User-Id
  ///@param taskId
  @PUT(path: '/api/tasks/{taskId}', optionalBody: true)
  Future<chopper.Response<ApiResponseTaskDetailResponse>> _apiTasksTaskIdPut({
    @Header('X-Actor-User-Id') String? xActorUserId,
    @Path('taskId') required int? taskId,
    @Body() required TaskEditRequest? body,
    @chopper.Tag()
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
  });

  ///
  ///@param X-Actor-User-Id
  ///@param taskId
  Future<chopper.Response<ApiResponseTaskSubmissionResponse>>
  apiTasksTaskIdResubmitPost({
    String? xActorUserId,
    required int? taskId,
    required TaskEditRequest? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseTaskSubmissionResponse,
      () => ApiResponseTaskSubmissionResponse.fromJsonFactory,
    );

    return _apiTasksTaskIdResubmitPost(
      xActorUserId: xActorUserId?.toString(),
      taskId: taskId,
      body: body,
    );
  }

  ///
  ///@param X-Actor-User-Id
  ///@param taskId
  @POST(path: '/api/tasks/{taskId}/resubmit', optionalBody: true)
  Future<chopper.Response<ApiResponseTaskSubmissionResponse>>
  _apiTasksTaskIdResubmitPost({
    @Header('X-Actor-User-Id') String? xActorUserId,
    @Path('taskId') required int? taskId,
    @Body() required TaskEditRequest? body,
    @chopper.Tag()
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
  });

  ///
  ///@param X-Actor-User-Id
  ///@param taskId
  Future<chopper.Response<ApiResponseTaskDetailResponse>>
  apiTasksTaskIdReviewPost({
    String? xActorUserId,
    required int? taskId,
    required TaskReviewRequest? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseTaskDetailResponse,
      () => ApiResponseTaskDetailResponse.fromJsonFactory,
    );

    return _apiTasksTaskIdReviewPost(
      xActorUserId: xActorUserId?.toString(),
      taskId: taskId,
      body: body,
    );
  }

  ///
  ///@param X-Actor-User-Id
  ///@param taskId
  @POST(path: '/api/tasks/{taskId}/review', optionalBody: true)
  Future<chopper.Response<ApiResponseTaskDetailResponse>>
  _apiTasksTaskIdReviewPost({
    @Header('X-Actor-User-Id') String? xActorUserId,
    @Path('taskId') required int? taskId,
    @Body() required TaskReviewRequest? body,
    @chopper.Tag()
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
  });

  ///
  ///@param X-Actor-User-Id
  ///@param taskId
  Future<chopper.Response<ApiResponseTaskDetailResponse>>
  apiTasksTaskIdTerminatePost({String? xActorUserId, required int? taskId}) {
    generatedMapping.putIfAbsent(
      ApiResponseTaskDetailResponse,
      () => ApiResponseTaskDetailResponse.fromJsonFactory,
    );

    return _apiTasksTaskIdTerminatePost(
      xActorUserId: xActorUserId?.toString(),
      taskId: taskId,
    );
  }

  ///
  ///@param X-Actor-User-Id
  ///@param taskId
  @POST(path: '/api/tasks/{taskId}/terminate', optionalBody: true)
  Future<chopper.Response<ApiResponseTaskDetailResponse>>
  _apiTasksTaskIdTerminatePost({
    @Header('X-Actor-User-Id') String? xActorUserId,
    @Path('taskId') required int? taskId,
    @chopper.Tag()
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
  });
}

@JsonSerializable(explicitToJson: true)
class ApiError {
  const ApiError({this.code, this.fields, this.message});

  factory ApiError.fromJson(Map<String, dynamic> json) =>
      _$ApiErrorFromJson(json);

  static const toJsonFactory = _$ApiErrorToJson;
  Map<String, dynamic> toJson() => _$ApiErrorToJson(this);

  @JsonKey(name: 'code')
  final String? code;
  @JsonKey(name: 'fields')
  final Map<String, dynamic>? fields;
  @JsonKey(name: 'message')
  final String? message;
  static const fromJsonFactory = _$ApiErrorFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiError &&
            (identical(other.code, code) ||
                const DeepCollectionEquality().equals(other.code, code)) &&
            (identical(other.fields, fields) ||
                const DeepCollectionEquality().equals(other.fields, fields)) &&
            (identical(other.message, message) ||
                const DeepCollectionEquality().equals(other.message, message)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(code) ^
      const DeepCollectionEquality().hash(fields) ^
      const DeepCollectionEquality().hash(message) ^
      runtimeType.hashCode;
}

extension $ApiErrorExtension on ApiError {
  ApiError copyWith({
    String? code,
    Map<String, dynamic>? fields,
    String? message,
  }) {
    return ApiError(
      code: code ?? this.code,
      fields: fields ?? this.fields,
      message: message ?? this.message,
    );
  }

  ApiError copyWithWrapped({
    Wrapped<String?>? code,
    Wrapped<Map<String, dynamic>?>? fields,
    Wrapped<String?>? message,
  }) {
    return ApiError(
      code: (code != null ? code.value : this.code),
      fields: (fields != null ? fields.value : this.fields),
      message: (message != null ? message.value : this.message),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponseCompletionRateResponse {
  const ApiResponseCompletionRateResponse({
    this.data,
    this.error,
    this.success,
  });

  factory ApiResponseCompletionRateResponse.fromJson(
    Map<String, dynamic> json,
  ) => _$ApiResponseCompletionRateResponseFromJson(json);

  static const toJsonFactory = _$ApiResponseCompletionRateResponseToJson;
  Map<String, dynamic> toJson() =>
      _$ApiResponseCompletionRateResponseToJson(this);

  @JsonKey(name: 'data')
  final CompletionRateResponse? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponseCompletionRateResponseFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseCompletionRateResponse &&
            (identical(other.data, data) ||
                const DeepCollectionEquality().equals(other.data, data)) &&
            (identical(other.error, error) ||
                const DeepCollectionEquality().equals(other.error, error)) &&
            (identical(other.success, success) ||
                const DeepCollectionEquality().equals(other.success, success)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(data) ^
      const DeepCollectionEquality().hash(error) ^
      const DeepCollectionEquality().hash(success) ^
      runtimeType.hashCode;
}

extension $ApiResponseCompletionRateResponseExtension
    on ApiResponseCompletionRateResponse {
  ApiResponseCompletionRateResponse copyWith({
    CompletionRateResponse? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponseCompletionRateResponse(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseCompletionRateResponse copyWithWrapped({
    Wrapped<CompletionRateResponse?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponseCompletionRateResponse(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponsePageResponseTaskSummaryResponse {
  const ApiResponsePageResponseTaskSummaryResponse({
    this.data,
    this.error,
    this.success,
  });

  factory ApiResponsePageResponseTaskSummaryResponse.fromJson(
    Map<String, dynamic> json,
  ) => _$ApiResponsePageResponseTaskSummaryResponseFromJson(json);

  static const toJsonFactory =
      _$ApiResponsePageResponseTaskSummaryResponseToJson;
  Map<String, dynamic> toJson() =>
      _$ApiResponsePageResponseTaskSummaryResponseToJson(this);

  @JsonKey(name: 'data')
  final PageResponseTaskSummaryResponse? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory =
      _$ApiResponsePageResponseTaskSummaryResponseFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponsePageResponseTaskSummaryResponse &&
            (identical(other.data, data) ||
                const DeepCollectionEquality().equals(other.data, data)) &&
            (identical(other.error, error) ||
                const DeepCollectionEquality().equals(other.error, error)) &&
            (identical(other.success, success) ||
                const DeepCollectionEquality().equals(other.success, success)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(data) ^
      const DeepCollectionEquality().hash(error) ^
      const DeepCollectionEquality().hash(success) ^
      runtimeType.hashCode;
}

extension $ApiResponsePageResponseTaskSummaryResponseExtension
    on ApiResponsePageResponseTaskSummaryResponse {
  ApiResponsePageResponseTaskSummaryResponse copyWith({
    PageResponseTaskSummaryResponse? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponsePageResponseTaskSummaryResponse(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponsePageResponseTaskSummaryResponse copyWithWrapped({
    Wrapped<PageResponseTaskSummaryResponse?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponsePageResponseTaskSummaryResponse(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponseTaskDetailResponse {
  const ApiResponseTaskDetailResponse({this.data, this.error, this.success});

  factory ApiResponseTaskDetailResponse.fromJson(Map<String, dynamic> json) =>
      _$ApiResponseTaskDetailResponseFromJson(json);

  static const toJsonFactory = _$ApiResponseTaskDetailResponseToJson;
  Map<String, dynamic> toJson() => _$ApiResponseTaskDetailResponseToJson(this);

  @JsonKey(name: 'data')
  final TaskDetailResponse? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponseTaskDetailResponseFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseTaskDetailResponse &&
            (identical(other.data, data) ||
                const DeepCollectionEquality().equals(other.data, data)) &&
            (identical(other.error, error) ||
                const DeepCollectionEquality().equals(other.error, error)) &&
            (identical(other.success, success) ||
                const DeepCollectionEquality().equals(other.success, success)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(data) ^
      const DeepCollectionEquality().hash(error) ^
      const DeepCollectionEquality().hash(success) ^
      runtimeType.hashCode;
}

extension $ApiResponseTaskDetailResponseExtension
    on ApiResponseTaskDetailResponse {
  ApiResponseTaskDetailResponse copyWith({
    TaskDetailResponse? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponseTaskDetailResponse(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseTaskDetailResponse copyWithWrapped({
    Wrapped<TaskDetailResponse?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponseTaskDetailResponse(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponseTaskSubmissionResponse {
  const ApiResponseTaskSubmissionResponse({
    this.data,
    this.error,
    this.success,
  });

  factory ApiResponseTaskSubmissionResponse.fromJson(
    Map<String, dynamic> json,
  ) => _$ApiResponseTaskSubmissionResponseFromJson(json);

  static const toJsonFactory = _$ApiResponseTaskSubmissionResponseToJson;
  Map<String, dynamic> toJson() =>
      _$ApiResponseTaskSubmissionResponseToJson(this);

  @JsonKey(name: 'data')
  final TaskSubmissionResponse? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponseTaskSubmissionResponseFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseTaskSubmissionResponse &&
            (identical(other.data, data) ||
                const DeepCollectionEquality().equals(other.data, data)) &&
            (identical(other.error, error) ||
                const DeepCollectionEquality().equals(other.error, error)) &&
            (identical(other.success, success) ||
                const DeepCollectionEquality().equals(other.success, success)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(data) ^
      const DeepCollectionEquality().hash(error) ^
      const DeepCollectionEquality().hash(success) ^
      runtimeType.hashCode;
}

extension $ApiResponseTaskSubmissionResponseExtension
    on ApiResponseTaskSubmissionResponse {
  ApiResponseTaskSubmissionResponse copyWith({
    TaskSubmissionResponse? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponseTaskSubmissionResponse(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseTaskSubmissionResponse copyWithWrapped({
    Wrapped<TaskSubmissionResponse?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponseTaskSubmissionResponse(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class CompletionRateResponse {
  const CompletionRateResponse({
    this.applicable,
    this.completed,
    this.executable,
    this.month,
    this.ratePercent,
  });

  factory CompletionRateResponse.fromJson(Map<String, dynamic> json) =>
      _$CompletionRateResponseFromJson(json);

  static const toJsonFactory = _$CompletionRateResponseToJson;
  Map<String, dynamic> toJson() => _$CompletionRateResponseToJson(this);

  @JsonKey(name: 'applicable')
  final bool? applicable;
  @JsonKey(name: 'completed')
  final int? completed;
  @JsonKey(name: 'executable')
  final int? executable;
  @JsonKey(name: 'month')
  final String? month;
  @JsonKey(name: 'ratePercent')
  final double? ratePercent;
  static const fromJsonFactory = _$CompletionRateResponseFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is CompletionRateResponse &&
            (identical(other.applicable, applicable) ||
                const DeepCollectionEquality().equals(
                  other.applicable,
                  applicable,
                )) &&
            (identical(other.completed, completed) ||
                const DeepCollectionEquality().equals(
                  other.completed,
                  completed,
                )) &&
            (identical(other.executable, executable) ||
                const DeepCollectionEquality().equals(
                  other.executable,
                  executable,
                )) &&
            (identical(other.month, month) ||
                const DeepCollectionEquality().equals(other.month, month)) &&
            (identical(other.ratePercent, ratePercent) ||
                const DeepCollectionEquality().equals(
                  other.ratePercent,
                  ratePercent,
                )));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(applicable) ^
      const DeepCollectionEquality().hash(completed) ^
      const DeepCollectionEquality().hash(executable) ^
      const DeepCollectionEquality().hash(month) ^
      const DeepCollectionEquality().hash(ratePercent) ^
      runtimeType.hashCode;
}

extension $CompletionRateResponseExtension on CompletionRateResponse {
  CompletionRateResponse copyWith({
    bool? applicable,
    int? completed,
    int? executable,
    String? month,
    double? ratePercent,
  }) {
    return CompletionRateResponse(
      applicable: applicable ?? this.applicable,
      completed: completed ?? this.completed,
      executable: executable ?? this.executable,
      month: month ?? this.month,
      ratePercent: ratePercent ?? this.ratePercent,
    );
  }

  CompletionRateResponse copyWithWrapped({
    Wrapped<bool?>? applicable,
    Wrapped<int?>? completed,
    Wrapped<int?>? executable,
    Wrapped<String?>? month,
    Wrapped<double?>? ratePercent,
  }) {
    return CompletionRateResponse(
      applicable: (applicable != null ? applicable.value : this.applicable),
      completed: (completed != null ? completed.value : this.completed),
      executable: (executable != null ? executable.value : this.executable),
      month: (month != null ? month.value : this.month),
      ratePercent: (ratePercent != null ? ratePercent.value : this.ratePercent),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class PageResponseTaskSummaryResponse {
  const PageResponseTaskSummaryResponse({
    this.hasNext,
    this.items,
    this.page,
    this.size,
    this.total,
  });

  factory PageResponseTaskSummaryResponse.fromJson(Map<String, dynamic> json) =>
      _$PageResponseTaskSummaryResponseFromJson(json);

  static const toJsonFactory = _$PageResponseTaskSummaryResponseToJson;
  Map<String, dynamic> toJson() =>
      _$PageResponseTaskSummaryResponseToJson(this);

  @JsonKey(name: 'hasNext')
  final bool? hasNext;
  @JsonKey(name: 'items', defaultValue: <TaskSummaryResponse>[])
  final List<TaskSummaryResponse>? items;
  @JsonKey(name: 'page')
  final int? page;
  @JsonKey(name: 'size')
  final int? size;
  @JsonKey(name: 'total')
  final int? total;
  static const fromJsonFactory = _$PageResponseTaskSummaryResponseFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is PageResponseTaskSummaryResponse &&
            (identical(other.hasNext, hasNext) ||
                const DeepCollectionEquality().equals(
                  other.hasNext,
                  hasNext,
                )) &&
            (identical(other.items, items) ||
                const DeepCollectionEquality().equals(other.items, items)) &&
            (identical(other.page, page) ||
                const DeepCollectionEquality().equals(other.page, page)) &&
            (identical(other.size, size) ||
                const DeepCollectionEquality().equals(other.size, size)) &&
            (identical(other.total, total) ||
                const DeepCollectionEquality().equals(other.total, total)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(hasNext) ^
      const DeepCollectionEquality().hash(items) ^
      const DeepCollectionEquality().hash(page) ^
      const DeepCollectionEquality().hash(size) ^
      const DeepCollectionEquality().hash(total) ^
      runtimeType.hashCode;
}

extension $PageResponseTaskSummaryResponseExtension
    on PageResponseTaskSummaryResponse {
  PageResponseTaskSummaryResponse copyWith({
    bool? hasNext,
    List<TaskSummaryResponse>? items,
    int? page,
    int? size,
    int? total,
  }) {
    return PageResponseTaskSummaryResponse(
      hasNext: hasNext ?? this.hasNext,
      items: items ?? this.items,
      page: page ?? this.page,
      size: size ?? this.size,
      total: total ?? this.total,
    );
  }

  PageResponseTaskSummaryResponse copyWithWrapped({
    Wrapped<bool?>? hasNext,
    Wrapped<List<TaskSummaryResponse>?>? items,
    Wrapped<int?>? page,
    Wrapped<int?>? size,
    Wrapped<int?>? total,
  }) {
    return PageResponseTaskSummaryResponse(
      hasNext: (hasNext != null ? hasNext.value : this.hasNext),
      items: (items != null ? items.value : this.items),
      page: (page != null ? page.value : this.page),
      size: (size != null ? size.value : this.size),
      total: (total != null ? total.value : this.total),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class TaskCreateRequest {
  const TaskCreateRequest({
    this.detail,
    required this.endTime,
    required this.name,
    required this.startTime,
  });

  factory TaskCreateRequest.fromJson(Map<String, dynamic> json) =>
      _$TaskCreateRequestFromJson(json);

  static const toJsonFactory = _$TaskCreateRequestToJson;
  Map<String, dynamic> toJson() => _$TaskCreateRequestToJson(this);

  @JsonKey(name: 'detail')
  final String? detail;
  @JsonKey(name: 'endTime')
  final DateTime endTime;
  @JsonKey(name: 'name')
  final String name;
  @JsonKey(name: 'startTime')
  final DateTime startTime;
  static const fromJsonFactory = _$TaskCreateRequestFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is TaskCreateRequest &&
            (identical(other.detail, detail) ||
                const DeepCollectionEquality().equals(other.detail, detail)) &&
            (identical(other.endTime, endTime) ||
                const DeepCollectionEquality().equals(
                  other.endTime,
                  endTime,
                )) &&
            (identical(other.name, name) ||
                const DeepCollectionEquality().equals(other.name, name)) &&
            (identical(other.startTime, startTime) ||
                const DeepCollectionEquality().equals(
                  other.startTime,
                  startTime,
                )));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(detail) ^
      const DeepCollectionEquality().hash(endTime) ^
      const DeepCollectionEquality().hash(name) ^
      const DeepCollectionEquality().hash(startTime) ^
      runtimeType.hashCode;
}

extension $TaskCreateRequestExtension on TaskCreateRequest {
  TaskCreateRequest copyWith({
    String? detail,
    DateTime? endTime,
    String? name,
    DateTime? startTime,
  }) {
    return TaskCreateRequest(
      detail: detail ?? this.detail,
      endTime: endTime ?? this.endTime,
      name: name ?? this.name,
      startTime: startTime ?? this.startTime,
    );
  }

  TaskCreateRequest copyWithWrapped({
    Wrapped<String?>? detail,
    Wrapped<DateTime>? endTime,
    Wrapped<String>? name,
    Wrapped<DateTime>? startTime,
  }) {
    return TaskCreateRequest(
      detail: (detail != null ? detail.value : this.detail),
      endTime: (endTime != null ? endTime.value : this.endTime),
      name: (name != null ? name.value : this.name),
      startTime: (startTime != null ? startTime.value : this.startTime),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class TaskDetailResponse {
  const TaskDetailResponse({
    this.completedTime,
    this.createdTime,
    this.creatorId,
    this.detail,
    this.endTime,
    this.id,
    this.name,
    this.source,
    this.startTime,
    this.status,
  });

  factory TaskDetailResponse.fromJson(Map<String, dynamic> json) =>
      _$TaskDetailResponseFromJson(json);

  static const toJsonFactory = _$TaskDetailResponseToJson;
  Map<String, dynamic> toJson() => _$TaskDetailResponseToJson(this);

  @JsonKey(name: 'completedTime')
  final DateTime? completedTime;
  @JsonKey(name: 'createdTime')
  final DateTime? createdTime;
  @JsonKey(name: 'creatorId')
  final int? creatorId;
  @JsonKey(name: 'detail')
  final String? detail;
  @JsonKey(name: 'endTime')
  final DateTime? endTime;
  @JsonKey(name: 'id')
  final int? id;
  @JsonKey(name: 'name')
  final String? name;
  @JsonKey(
    name: 'source',
    toJson: taskDetailResponseSourceNullableToJson,
    fromJson: taskDetailResponseSourceNullableFromJson,
  )
  final enums.TaskDetailResponseSource? source;
  @JsonKey(name: 'startTime')
  final DateTime? startTime;
  @JsonKey(
    name: 'status',
    toJson: taskDetailResponseStatusNullableToJson,
    fromJson: taskDetailResponseStatusNullableFromJson,
  )
  final enums.TaskDetailResponseStatus? status;
  static const fromJsonFactory = _$TaskDetailResponseFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is TaskDetailResponse &&
            (identical(other.completedTime, completedTime) ||
                const DeepCollectionEquality().equals(
                  other.completedTime,
                  completedTime,
                )) &&
            (identical(other.createdTime, createdTime) ||
                const DeepCollectionEquality().equals(
                  other.createdTime,
                  createdTime,
                )) &&
            (identical(other.creatorId, creatorId) ||
                const DeepCollectionEquality().equals(
                  other.creatorId,
                  creatorId,
                )) &&
            (identical(other.detail, detail) ||
                const DeepCollectionEquality().equals(other.detail, detail)) &&
            (identical(other.endTime, endTime) ||
                const DeepCollectionEquality().equals(
                  other.endTime,
                  endTime,
                )) &&
            (identical(other.id, id) ||
                const DeepCollectionEquality().equals(other.id, id)) &&
            (identical(other.name, name) ||
                const DeepCollectionEquality().equals(other.name, name)) &&
            (identical(other.source, source) ||
                const DeepCollectionEquality().equals(other.source, source)) &&
            (identical(other.startTime, startTime) ||
                const DeepCollectionEquality().equals(
                  other.startTime,
                  startTime,
                )) &&
            (identical(other.status, status) ||
                const DeepCollectionEquality().equals(other.status, status)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(completedTime) ^
      const DeepCollectionEquality().hash(createdTime) ^
      const DeepCollectionEquality().hash(creatorId) ^
      const DeepCollectionEquality().hash(detail) ^
      const DeepCollectionEquality().hash(endTime) ^
      const DeepCollectionEquality().hash(id) ^
      const DeepCollectionEquality().hash(name) ^
      const DeepCollectionEquality().hash(source) ^
      const DeepCollectionEquality().hash(startTime) ^
      const DeepCollectionEquality().hash(status) ^
      runtimeType.hashCode;
}

extension $TaskDetailResponseExtension on TaskDetailResponse {
  TaskDetailResponse copyWith({
    DateTime? completedTime,
    DateTime? createdTime,
    int? creatorId,
    String? detail,
    DateTime? endTime,
    int? id,
    String? name,
    enums.TaskDetailResponseSource? source,
    DateTime? startTime,
    enums.TaskDetailResponseStatus? status,
  }) {
    return TaskDetailResponse(
      completedTime: completedTime ?? this.completedTime,
      createdTime: createdTime ?? this.createdTime,
      creatorId: creatorId ?? this.creatorId,
      detail: detail ?? this.detail,
      endTime: endTime ?? this.endTime,
      id: id ?? this.id,
      name: name ?? this.name,
      source: source ?? this.source,
      startTime: startTime ?? this.startTime,
      status: status ?? this.status,
    );
  }

  TaskDetailResponse copyWithWrapped({
    Wrapped<DateTime?>? completedTime,
    Wrapped<DateTime?>? createdTime,
    Wrapped<int?>? creatorId,
    Wrapped<String?>? detail,
    Wrapped<DateTime?>? endTime,
    Wrapped<int?>? id,
    Wrapped<String?>? name,
    Wrapped<enums.TaskDetailResponseSource?>? source,
    Wrapped<DateTime?>? startTime,
    Wrapped<enums.TaskDetailResponseStatus?>? status,
  }) {
    return TaskDetailResponse(
      completedTime: (completedTime != null
          ? completedTime.value
          : this.completedTime),
      createdTime: (createdTime != null ? createdTime.value : this.createdTime),
      creatorId: (creatorId != null ? creatorId.value : this.creatorId),
      detail: (detail != null ? detail.value : this.detail),
      endTime: (endTime != null ? endTime.value : this.endTime),
      id: (id != null ? id.value : this.id),
      name: (name != null ? name.value : this.name),
      source: (source != null ? source.value : this.source),
      startTime: (startTime != null ? startTime.value : this.startTime),
      status: (status != null ? status.value : this.status),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class TaskEditRequest {
  const TaskEditRequest({
    this.detail,
    required this.endTime,
    required this.name,
    required this.startTime,
  });

  factory TaskEditRequest.fromJson(Map<String, dynamic> json) =>
      _$TaskEditRequestFromJson(json);

  static const toJsonFactory = _$TaskEditRequestToJson;
  Map<String, dynamic> toJson() => _$TaskEditRequestToJson(this);

  @JsonKey(name: 'detail')
  final String? detail;
  @JsonKey(name: 'endTime')
  final DateTime endTime;
  @JsonKey(name: 'name')
  final String name;
  @JsonKey(name: 'startTime')
  final DateTime startTime;
  static const fromJsonFactory = _$TaskEditRequestFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is TaskEditRequest &&
            (identical(other.detail, detail) ||
                const DeepCollectionEquality().equals(other.detail, detail)) &&
            (identical(other.endTime, endTime) ||
                const DeepCollectionEquality().equals(
                  other.endTime,
                  endTime,
                )) &&
            (identical(other.name, name) ||
                const DeepCollectionEquality().equals(other.name, name)) &&
            (identical(other.startTime, startTime) ||
                const DeepCollectionEquality().equals(
                  other.startTime,
                  startTime,
                )));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(detail) ^
      const DeepCollectionEquality().hash(endTime) ^
      const DeepCollectionEquality().hash(name) ^
      const DeepCollectionEquality().hash(startTime) ^
      runtimeType.hashCode;
}

extension $TaskEditRequestExtension on TaskEditRequest {
  TaskEditRequest copyWith({
    String? detail,
    DateTime? endTime,
    String? name,
    DateTime? startTime,
  }) {
    return TaskEditRequest(
      detail: detail ?? this.detail,
      endTime: endTime ?? this.endTime,
      name: name ?? this.name,
      startTime: startTime ?? this.startTime,
    );
  }

  TaskEditRequest copyWithWrapped({
    Wrapped<String?>? detail,
    Wrapped<DateTime>? endTime,
    Wrapped<String>? name,
    Wrapped<DateTime>? startTime,
  }) {
    return TaskEditRequest(
      detail: (detail != null ? detail.value : this.detail),
      endTime: (endTime != null ? endTime.value : this.endTime),
      name: (name != null ? name.value : this.name),
      startTime: (startTime != null ? startTime.value : this.startTime),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class TaskReviewRequest {
  const TaskReviewRequest({required this.decision});

  factory TaskReviewRequest.fromJson(Map<String, dynamic> json) =>
      _$TaskReviewRequestFromJson(json);

  static const toJsonFactory = _$TaskReviewRequestToJson;
  Map<String, dynamic> toJson() => _$TaskReviewRequestToJson(this);

  @JsonKey(
    name: 'decision',
    toJson: taskReviewRequestDecisionToJson,
    fromJson: taskReviewRequestDecisionFromJson,
  )
  final enums.TaskReviewRequestDecision decision;
  static const fromJsonFactory = _$TaskReviewRequestFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is TaskReviewRequest &&
            (identical(other.decision, decision) ||
                const DeepCollectionEquality().equals(
                  other.decision,
                  decision,
                )));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(decision) ^ runtimeType.hashCode;
}

extension $TaskReviewRequestExtension on TaskReviewRequest {
  TaskReviewRequest copyWith({enums.TaskReviewRequestDecision? decision}) {
    return TaskReviewRequest(decision: decision ?? this.decision);
  }

  TaskReviewRequest copyWithWrapped({
    Wrapped<enums.TaskReviewRequestDecision>? decision,
  }) {
    return TaskReviewRequest(
      decision: (decision != null ? decision.value : this.decision),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class TaskSubmissionResponse {
  const TaskSubmissionResponse({this.notice, this.task});

  factory TaskSubmissionResponse.fromJson(Map<String, dynamic> json) =>
      _$TaskSubmissionResponseFromJson(json);

  static const toJsonFactory = _$TaskSubmissionResponseToJson;
  Map<String, dynamic> toJson() => _$TaskSubmissionResponseToJson(this);

  @JsonKey(name: 'notice')
  final String? notice;
  @JsonKey(name: 'task')
  final TaskDetailResponse? task;
  static const fromJsonFactory = _$TaskSubmissionResponseFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is TaskSubmissionResponse &&
            (identical(other.notice, notice) ||
                const DeepCollectionEquality().equals(other.notice, notice)) &&
            (identical(other.task, task) ||
                const DeepCollectionEquality().equals(other.task, task)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(notice) ^
      const DeepCollectionEquality().hash(task) ^
      runtimeType.hashCode;
}

extension $TaskSubmissionResponseExtension on TaskSubmissionResponse {
  TaskSubmissionResponse copyWith({String? notice, TaskDetailResponse? task}) {
    return TaskSubmissionResponse(
      notice: notice ?? this.notice,
      task: task ?? this.task,
    );
  }

  TaskSubmissionResponse copyWithWrapped({
    Wrapped<String?>? notice,
    Wrapped<TaskDetailResponse?>? task,
  }) {
    return TaskSubmissionResponse(
      notice: (notice != null ? notice.value : this.notice),
      task: (task != null ? task.value : this.task),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class TaskSummaryResponse {
  const TaskSummaryResponse({
    this.creatorId,
    this.endTime,
    this.id,
    this.name,
    this.source,
    this.startTime,
    this.status,
  });

  factory TaskSummaryResponse.fromJson(Map<String, dynamic> json) =>
      _$TaskSummaryResponseFromJson(json);

  static const toJsonFactory = _$TaskSummaryResponseToJson;
  Map<String, dynamic> toJson() => _$TaskSummaryResponseToJson(this);

  @JsonKey(name: 'creatorId')
  final int? creatorId;
  @JsonKey(name: 'endTime')
  final DateTime? endTime;
  @JsonKey(name: 'id')
  final int? id;
  @JsonKey(name: 'name')
  final String? name;
  @JsonKey(
    name: 'source',
    toJson: taskSummaryResponseSourceNullableToJson,
    fromJson: taskSummaryResponseSourceNullableFromJson,
  )
  final enums.TaskSummaryResponseSource? source;
  @JsonKey(name: 'startTime')
  final DateTime? startTime;
  @JsonKey(
    name: 'status',
    toJson: taskSummaryResponseStatusNullableToJson,
    fromJson: taskSummaryResponseStatusNullableFromJson,
  )
  final enums.TaskSummaryResponseStatus? status;
  static const fromJsonFactory = _$TaskSummaryResponseFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is TaskSummaryResponse &&
            (identical(other.creatorId, creatorId) ||
                const DeepCollectionEquality().equals(
                  other.creatorId,
                  creatorId,
                )) &&
            (identical(other.endTime, endTime) ||
                const DeepCollectionEquality().equals(
                  other.endTime,
                  endTime,
                )) &&
            (identical(other.id, id) ||
                const DeepCollectionEquality().equals(other.id, id)) &&
            (identical(other.name, name) ||
                const DeepCollectionEquality().equals(other.name, name)) &&
            (identical(other.source, source) ||
                const DeepCollectionEquality().equals(other.source, source)) &&
            (identical(other.startTime, startTime) ||
                const DeepCollectionEquality().equals(
                  other.startTime,
                  startTime,
                )) &&
            (identical(other.status, status) ||
                const DeepCollectionEquality().equals(other.status, status)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(creatorId) ^
      const DeepCollectionEquality().hash(endTime) ^
      const DeepCollectionEquality().hash(id) ^
      const DeepCollectionEquality().hash(name) ^
      const DeepCollectionEquality().hash(source) ^
      const DeepCollectionEquality().hash(startTime) ^
      const DeepCollectionEquality().hash(status) ^
      runtimeType.hashCode;
}

extension $TaskSummaryResponseExtension on TaskSummaryResponse {
  TaskSummaryResponse copyWith({
    int? creatorId,
    DateTime? endTime,
    int? id,
    String? name,
    enums.TaskSummaryResponseSource? source,
    DateTime? startTime,
    enums.TaskSummaryResponseStatus? status,
  }) {
    return TaskSummaryResponse(
      creatorId: creatorId ?? this.creatorId,
      endTime: endTime ?? this.endTime,
      id: id ?? this.id,
      name: name ?? this.name,
      source: source ?? this.source,
      startTime: startTime ?? this.startTime,
      status: status ?? this.status,
    );
  }

  TaskSummaryResponse copyWithWrapped({
    Wrapped<int?>? creatorId,
    Wrapped<DateTime?>? endTime,
    Wrapped<int?>? id,
    Wrapped<String?>? name,
    Wrapped<enums.TaskSummaryResponseSource?>? source,
    Wrapped<DateTime?>? startTime,
    Wrapped<enums.TaskSummaryResponseStatus?>? status,
  }) {
    return TaskSummaryResponse(
      creatorId: (creatorId != null ? creatorId.value : this.creatorId),
      endTime: (endTime != null ? endTime.value : this.endTime),
      id: (id != null ? id.value : this.id),
      name: (name != null ? name.value : this.name),
      source: (source != null ? source.value : this.source),
      startTime: (startTime != null ? startTime.value : this.startTime),
      status: (status != null ? status.value : this.status),
    );
  }
}

String? taskDetailResponseSourceNullableToJson(
  enums.TaskDetailResponseSource? taskDetailResponseSource,
) {
  return taskDetailResponseSource?.value;
}

String? taskDetailResponseSourceToJson(
  enums.TaskDetailResponseSource taskDetailResponseSource,
) {
  return taskDetailResponseSource.value;
}

enums.TaskDetailResponseSource taskDetailResponseSourceFromJson(
  Object? taskDetailResponseSource, [
  enums.TaskDetailResponseSource? defaultValue,
]) {
  return enums.TaskDetailResponseSource.values.firstWhereOrNull(
        (e) => e.value == taskDetailResponseSource,
      ) ??
      defaultValue ??
      enums.TaskDetailResponseSource.swaggerGeneratedUnknown;
}

enums.TaskDetailResponseSource? taskDetailResponseSourceNullableFromJson(
  Object? taskDetailResponseSource, [
  enums.TaskDetailResponseSource? defaultValue,
]) {
  if (taskDetailResponseSource == null) {
    return null;
  }
  return enums.TaskDetailResponseSource.values.firstWhereOrNull(
        (e) => e.value == taskDetailResponseSource,
      ) ??
      defaultValue;
}

String taskDetailResponseSourceExplodedListToJson(
  List<enums.TaskDetailResponseSource>? taskDetailResponseSource,
) {
  return taskDetailResponseSource?.map((e) => e.value!).join(',') ?? '';
}

List<String> taskDetailResponseSourceListToJson(
  List<enums.TaskDetailResponseSource>? taskDetailResponseSource,
) {
  if (taskDetailResponseSource == null) {
    return [];
  }

  return taskDetailResponseSource.map((e) => e.value!).toList();
}

List<enums.TaskDetailResponseSource> taskDetailResponseSourceListFromJson(
  List? taskDetailResponseSource, [
  List<enums.TaskDetailResponseSource>? defaultValue,
]) {
  if (taskDetailResponseSource == null) {
    return defaultValue ?? [];
  }

  return taskDetailResponseSource
      .map((e) => taskDetailResponseSourceFromJson(e.toString()))
      .toList();
}

List<enums.TaskDetailResponseSource>?
taskDetailResponseSourceNullableListFromJson(
  List? taskDetailResponseSource, [
  List<enums.TaskDetailResponseSource>? defaultValue,
]) {
  if (taskDetailResponseSource == null) {
    return defaultValue;
  }

  return taskDetailResponseSource
      .map((e) => taskDetailResponseSourceFromJson(e.toString()))
      .toList();
}

String? taskDetailResponseStatusNullableToJson(
  enums.TaskDetailResponseStatus? taskDetailResponseStatus,
) {
  return taskDetailResponseStatus?.value;
}

String? taskDetailResponseStatusToJson(
  enums.TaskDetailResponseStatus taskDetailResponseStatus,
) {
  return taskDetailResponseStatus.value;
}

enums.TaskDetailResponseStatus taskDetailResponseStatusFromJson(
  Object? taskDetailResponseStatus, [
  enums.TaskDetailResponseStatus? defaultValue,
]) {
  return enums.TaskDetailResponseStatus.values.firstWhereOrNull(
        (e) => e.value == taskDetailResponseStatus,
      ) ??
      defaultValue ??
      enums.TaskDetailResponseStatus.swaggerGeneratedUnknown;
}

enums.TaskDetailResponseStatus? taskDetailResponseStatusNullableFromJson(
  Object? taskDetailResponseStatus, [
  enums.TaskDetailResponseStatus? defaultValue,
]) {
  if (taskDetailResponseStatus == null) {
    return null;
  }
  return enums.TaskDetailResponseStatus.values.firstWhereOrNull(
        (e) => e.value == taskDetailResponseStatus,
      ) ??
      defaultValue;
}

String taskDetailResponseStatusExplodedListToJson(
  List<enums.TaskDetailResponseStatus>? taskDetailResponseStatus,
) {
  return taskDetailResponseStatus?.map((e) => e.value!).join(',') ?? '';
}

List<String> taskDetailResponseStatusListToJson(
  List<enums.TaskDetailResponseStatus>? taskDetailResponseStatus,
) {
  if (taskDetailResponseStatus == null) {
    return [];
  }

  return taskDetailResponseStatus.map((e) => e.value!).toList();
}

List<enums.TaskDetailResponseStatus> taskDetailResponseStatusListFromJson(
  List? taskDetailResponseStatus, [
  List<enums.TaskDetailResponseStatus>? defaultValue,
]) {
  if (taskDetailResponseStatus == null) {
    return defaultValue ?? [];
  }

  return taskDetailResponseStatus
      .map((e) => taskDetailResponseStatusFromJson(e.toString()))
      .toList();
}

List<enums.TaskDetailResponseStatus>?
taskDetailResponseStatusNullableListFromJson(
  List? taskDetailResponseStatus, [
  List<enums.TaskDetailResponseStatus>? defaultValue,
]) {
  if (taskDetailResponseStatus == null) {
    return defaultValue;
  }

  return taskDetailResponseStatus
      .map((e) => taskDetailResponseStatusFromJson(e.toString()))
      .toList();
}

String? taskReviewRequestDecisionNullableToJson(
  enums.TaskReviewRequestDecision? taskReviewRequestDecision,
) {
  return taskReviewRequestDecision?.value;
}

String? taskReviewRequestDecisionToJson(
  enums.TaskReviewRequestDecision taskReviewRequestDecision,
) {
  return taskReviewRequestDecision.value;
}

enums.TaskReviewRequestDecision taskReviewRequestDecisionFromJson(
  Object? taskReviewRequestDecision, [
  enums.TaskReviewRequestDecision? defaultValue,
]) {
  return enums.TaskReviewRequestDecision.values.firstWhereOrNull(
        (e) => e.value == taskReviewRequestDecision,
      ) ??
      defaultValue ??
      enums.TaskReviewRequestDecision.swaggerGeneratedUnknown;
}

enums.TaskReviewRequestDecision? taskReviewRequestDecisionNullableFromJson(
  Object? taskReviewRequestDecision, [
  enums.TaskReviewRequestDecision? defaultValue,
]) {
  if (taskReviewRequestDecision == null) {
    return null;
  }
  return enums.TaskReviewRequestDecision.values.firstWhereOrNull(
        (e) => e.value == taskReviewRequestDecision,
      ) ??
      defaultValue;
}

String taskReviewRequestDecisionExplodedListToJson(
  List<enums.TaskReviewRequestDecision>? taskReviewRequestDecision,
) {
  return taskReviewRequestDecision?.map((e) => e.value!).join(',') ?? '';
}

List<String> taskReviewRequestDecisionListToJson(
  List<enums.TaskReviewRequestDecision>? taskReviewRequestDecision,
) {
  if (taskReviewRequestDecision == null) {
    return [];
  }

  return taskReviewRequestDecision.map((e) => e.value!).toList();
}

List<enums.TaskReviewRequestDecision> taskReviewRequestDecisionListFromJson(
  List? taskReviewRequestDecision, [
  List<enums.TaskReviewRequestDecision>? defaultValue,
]) {
  if (taskReviewRequestDecision == null) {
    return defaultValue ?? [];
  }

  return taskReviewRequestDecision
      .map((e) => taskReviewRequestDecisionFromJson(e.toString()))
      .toList();
}

List<enums.TaskReviewRequestDecision>?
taskReviewRequestDecisionNullableListFromJson(
  List? taskReviewRequestDecision, [
  List<enums.TaskReviewRequestDecision>? defaultValue,
]) {
  if (taskReviewRequestDecision == null) {
    return defaultValue;
  }

  return taskReviewRequestDecision
      .map((e) => taskReviewRequestDecisionFromJson(e.toString()))
      .toList();
}

String? taskSummaryResponseSourceNullableToJson(
  enums.TaskSummaryResponseSource? taskSummaryResponseSource,
) {
  return taskSummaryResponseSource?.value;
}

String? taskSummaryResponseSourceToJson(
  enums.TaskSummaryResponseSource taskSummaryResponseSource,
) {
  return taskSummaryResponseSource.value;
}

enums.TaskSummaryResponseSource taskSummaryResponseSourceFromJson(
  Object? taskSummaryResponseSource, [
  enums.TaskSummaryResponseSource? defaultValue,
]) {
  return enums.TaskSummaryResponseSource.values.firstWhereOrNull(
        (e) => e.value == taskSummaryResponseSource,
      ) ??
      defaultValue ??
      enums.TaskSummaryResponseSource.swaggerGeneratedUnknown;
}

enums.TaskSummaryResponseSource? taskSummaryResponseSourceNullableFromJson(
  Object? taskSummaryResponseSource, [
  enums.TaskSummaryResponseSource? defaultValue,
]) {
  if (taskSummaryResponseSource == null) {
    return null;
  }
  return enums.TaskSummaryResponseSource.values.firstWhereOrNull(
        (e) => e.value == taskSummaryResponseSource,
      ) ??
      defaultValue;
}

String taskSummaryResponseSourceExplodedListToJson(
  List<enums.TaskSummaryResponseSource>? taskSummaryResponseSource,
) {
  return taskSummaryResponseSource?.map((e) => e.value!).join(',') ?? '';
}

List<String> taskSummaryResponseSourceListToJson(
  List<enums.TaskSummaryResponseSource>? taskSummaryResponseSource,
) {
  if (taskSummaryResponseSource == null) {
    return [];
  }

  return taskSummaryResponseSource.map((e) => e.value!).toList();
}

List<enums.TaskSummaryResponseSource> taskSummaryResponseSourceListFromJson(
  List? taskSummaryResponseSource, [
  List<enums.TaskSummaryResponseSource>? defaultValue,
]) {
  if (taskSummaryResponseSource == null) {
    return defaultValue ?? [];
  }

  return taskSummaryResponseSource
      .map((e) => taskSummaryResponseSourceFromJson(e.toString()))
      .toList();
}

List<enums.TaskSummaryResponseSource>?
taskSummaryResponseSourceNullableListFromJson(
  List? taskSummaryResponseSource, [
  List<enums.TaskSummaryResponseSource>? defaultValue,
]) {
  if (taskSummaryResponseSource == null) {
    return defaultValue;
  }

  return taskSummaryResponseSource
      .map((e) => taskSummaryResponseSourceFromJson(e.toString()))
      .toList();
}

String? taskSummaryResponseStatusNullableToJson(
  enums.TaskSummaryResponseStatus? taskSummaryResponseStatus,
) {
  return taskSummaryResponseStatus?.value;
}

String? taskSummaryResponseStatusToJson(
  enums.TaskSummaryResponseStatus taskSummaryResponseStatus,
) {
  return taskSummaryResponseStatus.value;
}

enums.TaskSummaryResponseStatus taskSummaryResponseStatusFromJson(
  Object? taskSummaryResponseStatus, [
  enums.TaskSummaryResponseStatus? defaultValue,
]) {
  return enums.TaskSummaryResponseStatus.values.firstWhereOrNull(
        (e) => e.value == taskSummaryResponseStatus,
      ) ??
      defaultValue ??
      enums.TaskSummaryResponseStatus.swaggerGeneratedUnknown;
}

enums.TaskSummaryResponseStatus? taskSummaryResponseStatusNullableFromJson(
  Object? taskSummaryResponseStatus, [
  enums.TaskSummaryResponseStatus? defaultValue,
]) {
  if (taskSummaryResponseStatus == null) {
    return null;
  }
  return enums.TaskSummaryResponseStatus.values.firstWhereOrNull(
        (e) => e.value == taskSummaryResponseStatus,
      ) ??
      defaultValue;
}

String taskSummaryResponseStatusExplodedListToJson(
  List<enums.TaskSummaryResponseStatus>? taskSummaryResponseStatus,
) {
  return taskSummaryResponseStatus?.map((e) => e.value!).join(',') ?? '';
}

List<String> taskSummaryResponseStatusListToJson(
  List<enums.TaskSummaryResponseStatus>? taskSummaryResponseStatus,
) {
  if (taskSummaryResponseStatus == null) {
    return [];
  }

  return taskSummaryResponseStatus.map((e) => e.value!).toList();
}

List<enums.TaskSummaryResponseStatus> taskSummaryResponseStatusListFromJson(
  List? taskSummaryResponseStatus, [
  List<enums.TaskSummaryResponseStatus>? defaultValue,
]) {
  if (taskSummaryResponseStatus == null) {
    return defaultValue ?? [];
  }

  return taskSummaryResponseStatus
      .map((e) => taskSummaryResponseStatusFromJson(e.toString()))
      .toList();
}

List<enums.TaskSummaryResponseStatus>?
taskSummaryResponseStatusNullableListFromJson(
  List? taskSummaryResponseStatus, [
  List<enums.TaskSummaryResponseStatus>? defaultValue,
]) {
  if (taskSummaryResponseStatus == null) {
    return defaultValue;
  }

  return taskSummaryResponseStatus
      .map((e) => taskSummaryResponseStatusFromJson(e.toString()))
      .toList();
}

typedef $JsonFactory<T> = T Function(Map<String, dynamic> json);

class $CustomJsonDecoder {
  $CustomJsonDecoder(this.factories);

  final Map<Type, $JsonFactory> factories;

  dynamic decode<T>(dynamic entity) {
    if (entity is Iterable) {
      return _decodeList<T>(entity);
    }

    if (entity is T) {
      return entity;
    }

    if (isTypeOf<T, Map>()) {
      return entity;
    }

    if (isTypeOf<T, Iterable>()) {
      return entity;
    }

    if (entity is Map<String, dynamic>) {
      return _decodeMap<T>(entity);
    }

    return entity;
  }

  T _decodeMap<T>(Map<String, dynamic> values) {
    final jsonFactory = factories[T];
    if (jsonFactory == null || jsonFactory is! $JsonFactory<T>) {
      return throw "Could not find factory for type $T. Is '$T: $T.fromJsonFactory' included in the CustomJsonDecoder instance creation in bootstrapper.dart?";
    }

    return jsonFactory(values);
  }

  List<T> _decodeList<T>(Iterable values) =>
      values.where((v) => v != null).map<T>((v) => decode<T>(v) as T).toList();
}

class $JsonSerializableConverter extends chopper.JsonConverter {
  @override
  FutureOr<chopper.Response<ResultType>> convertResponse<ResultType, Item>(
    chopper.Response response,
  ) async {
    if (response.bodyString.isEmpty) {
      // In rare cases, when let's say 204 (no content) is returned -
      // we cannot decode the missing json with the result type specified
      return chopper.Response(response.base, null, error: response.error);
    }

    if (ResultType == String) {
      return response.copyWith();
    }

    if (ResultType == DateTime) {
      return response.copyWith(
        body: DateTime.parse(
          (response.body as String).replaceAll('"', ''),
        ) as ResultType,
      );
    }

    final jsonRes = await super.convertResponse(response);
    return jsonRes.copyWith<ResultType>(
      body: $jsonDecoder.decode<Item>(jsonRes.body) as ResultType,
    );
  }
}

final $jsonDecoder = $CustomJsonDecoder(generatedMapping);

// ignore: unused_element
String? _dateToJson(DateTime? date) {
  if (date == null) {
    return null;
  }

  final year = date.year.toString();
  final month = date.month < 10 ? '0${date.month}' : date.month.toString();
  final day = date.day < 10 ? '0${date.day}' : date.day.toString();

  return '$year-$month-$day';
}

class Wrapped<T> {
  final T value;
  const Wrapped.value(this.value);
}
