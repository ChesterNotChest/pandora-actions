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

import 'openapi.metadata.swagger.dart';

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
  ///@param holderId
  ///@param date
  Future<chopper.Response<ApiResponseReportReadResult>> apiAiReportsGet({
    int? holderId,
    String? date,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseReportReadResult,
      () => ApiResponseReportReadResult.fromJsonFactory,
    );

    return _apiAiReportsGet(holderId: holderId, date: date);
  }

  ///
  ///@param holderId
  ///@param date
  @GET(path: '/api/ai/reports')
  Future<chopper.Response<ApiResponseReportReadResult>> _apiAiReportsGet({
    @Query('holderId') int? holderId,
    @Query('date') String? date,
    @chopper.Tag()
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
  });

  ///
  Future<chopper.Response<ApiResponseDetail>> apiProfileGet() {
    generatedMapping.putIfAbsent(
      ApiResponseDetail,
      () => ApiResponseDetail.fromJsonFactory,
    );

    return _apiProfileGet();
  }

  ///
  @GET(path: '/api/profile')
  Future<chopper.Response<ApiResponseDetail>> _apiProfileGet({
    @chopper.Tag()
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
  });

  ///
  Future<chopper.Response<ApiResponseDetail>> apiProfilePut({
    required SelfUpdateRequest? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseDetail,
      () => ApiResponseDetail.fromJsonFactory,
    );

    return _apiProfilePut(body: body);
  }

  ///
  @PUT(path: '/api/profile', optionalBody: true)
  Future<chopper.Response<ApiResponseDetail>> _apiProfilePut({
    @Body() required SelfUpdateRequest? body,
    @chopper.Tag()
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
  });

  ///
  Future<chopper.Response<ApiResponseVoid>> apiProfilePasswordPut({
    required ChangePasswordRequest? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseVoid,
      () => ApiResponseVoid.fromJsonFactory,
    );

    return _apiProfilePasswordPut(body: body);
  }

  ///
  @PUT(path: '/api/profile/password', optionalBody: true)
  Future<chopper.Response<ApiResponseVoid>> _apiProfilePasswordPut({
    @Body() required ChangePasswordRequest? body,
    @chopper.Tag()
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
  });

  ///
  ///@param page
  ///@param size
  ///@param status
  Future<chopper.Response<ApiResponsePageResultSummary>> apiUsersGet({
    int? page,
    int? size,
    String? status,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponsePageResultSummary,
      () => ApiResponsePageResultSummary.fromJsonFactory,
    );

    return _apiUsersGet(page: page, size: size, status: status);
  }

  ///
  ///@param page
  ///@param size
  ///@param status
  @GET(path: '/api/users')
  Future<chopper.Response<ApiResponsePageResultSummary>> _apiUsersGet({
    @Query('page') int? page,
    @Query('size') int? size,
    @Query('status') String? status,
    @chopper.Tag()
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
  });

  ///
  Future<chopper.Response<ApiResponseInitialPasswordDelivered>> apiUsersPost({
    required CreateRequest? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseInitialPasswordDelivered,
      () => ApiResponseInitialPasswordDelivered.fromJsonFactory,
    );

    return _apiUsersPost(body: body);
  }

  ///
  @POST(path: '/api/users', optionalBody: true)
  Future<chopper.Response<ApiResponseInitialPasswordDelivered>> _apiUsersPost({
    @Body() required CreateRequest? body,
    @chopper.Tag()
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
  });

  ///
  Future<chopper.Response<ApiResponseActiveCount>> apiUsersActiveCountGet() {
    generatedMapping.putIfAbsent(
      ApiResponseActiveCount,
      () => ApiResponseActiveCount.fromJsonFactory,
    );

    return _apiUsersActiveCountGet();
  }

  ///
  @GET(path: '/api/users/active-count')
  Future<chopper.Response<ApiResponseActiveCount>> _apiUsersActiveCountGet({
    @chopper.Tag()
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
  });

  ///
  ///@param userId
  Future<chopper.Response<ApiResponseDetail>> apiUsersUserIdGet({
    required int? userId,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseDetail,
      () => ApiResponseDetail.fromJsonFactory,
    );

    return _apiUsersUserIdGet(userId: userId);
  }

  ///
  ///@param userId
  @GET(path: '/api/users/{userId}')
  Future<chopper.Response<ApiResponseDetail>> _apiUsersUserIdGet({
    @Path('userId') required int? userId,
    @chopper.Tag()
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
  });

  ///
  ///@param userId
  Future<chopper.Response<ApiResponseDetail>> apiUsersUserIdPut({
    required int? userId,
    required UpdateRequest? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseDetail,
      () => ApiResponseDetail.fromJsonFactory,
    );

    return _apiUsersUserIdPut(userId: userId, body: body);
  }

  ///
  ///@param userId
  @PUT(path: '/api/users/{userId}', optionalBody: true)
  Future<chopper.Response<ApiResponseDetail>> _apiUsersUserIdPut({
    @Path('userId') required int? userId,
    @Body() required UpdateRequest? body,
    @chopper.Tag()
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
  });

  ///
  ///@param userId
  Future<chopper.Response<ApiResponseVoid>> apiUsersUserIdDisablePost({
    required int? userId,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseVoid,
      () => ApiResponseVoid.fromJsonFactory,
    );

    return _apiUsersUserIdDisablePost(userId: userId);
  }

  ///
  ///@param userId
  @POST(path: '/api/users/{userId}/disable', optionalBody: true)
  Future<chopper.Response<ApiResponseVoid>> _apiUsersUserIdDisablePost({
    @Path('userId') required int? userId,
    @chopper.Tag()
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
  });

  ///
  ///@param userId
  Future<chopper.Response<ApiResponseInitialPasswordDelivered>>
  apiUsersUserIdPasswordResetPost({required int? userId}) {
    generatedMapping.putIfAbsent(
      ApiResponseInitialPasswordDelivered,
      () => ApiResponseInitialPasswordDelivered.fromJsonFactory,
    );

    return _apiUsersUserIdPasswordResetPost(userId: userId);
  }

  ///
  ///@param userId
  @POST(path: '/api/users/{userId}/password-reset', optionalBody: true)
  Future<chopper.Response<ApiResponseInitialPasswordDelivered>>
  _apiUsersUserIdPasswordResetPost({
    @Path('userId') required int? userId,
    @chopper.Tag()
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
  });
}

@JsonSerializable(explicitToJson: true)
class ActiveCount {
  const ActiveCount({this.activeCount});

  factory ActiveCount.fromJson(Map<String, dynamic> json) =>
      _$ActiveCountFromJson(json);

  static const toJsonFactory = _$ActiveCountToJson;
  Map<String, dynamic> toJson() => _$ActiveCountToJson(this);

  @JsonKey(name: 'activeCount')
  final int? activeCount;
  static const fromJsonFactory = _$ActiveCountFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ActiveCount &&
            (identical(other.activeCount, activeCount) ||
                const DeepCollectionEquality().equals(
                  other.activeCount,
                  activeCount,
                )));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(activeCount) ^ runtimeType.hashCode;
}

extension $ActiveCountExtension on ActiveCount {
  ActiveCount copyWith({int? activeCount}) {
    return ActiveCount(activeCount: activeCount ?? this.activeCount);
  }

  ActiveCount copyWithWrapped({Wrapped<int?>? activeCount}) {
    return ActiveCount(
      activeCount: (activeCount != null ? activeCount.value : this.activeCount),
    );
  }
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
class ApiResponseActiveCount {
  const ApiResponseActiveCount({this.data, this.error, this.success});

  factory ApiResponseActiveCount.fromJson(Map<String, dynamic> json) =>
      _$ApiResponseActiveCountFromJson(json);

  static const toJsonFactory = _$ApiResponseActiveCountToJson;
  Map<String, dynamic> toJson() => _$ApiResponseActiveCountToJson(this);

  @JsonKey(name: 'data')
  final ActiveCount? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponseActiveCountFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseActiveCount &&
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

extension $ApiResponseActiveCountExtension on ApiResponseActiveCount {
  ApiResponseActiveCount copyWith({
    ActiveCount? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponseActiveCount(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseActiveCount copyWithWrapped({
    Wrapped<ActiveCount?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponseActiveCount(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponseDetail {
  const ApiResponseDetail({this.data, this.error, this.success});

  factory ApiResponseDetail.fromJson(Map<String, dynamic> json) =>
      _$ApiResponseDetailFromJson(json);

  static const toJsonFactory = _$ApiResponseDetailToJson;
  Map<String, dynamic> toJson() => _$ApiResponseDetailToJson(this);

  @JsonKey(name: 'data')
  final Detail? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponseDetailFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseDetail &&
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

extension $ApiResponseDetailExtension on ApiResponseDetail {
  ApiResponseDetail copyWith({Detail? data, ApiError? error, bool? success}) {
    return ApiResponseDetail(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseDetail copyWithWrapped({
    Wrapped<Detail?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponseDetail(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponseInitialPasswordDelivered {
  const ApiResponseInitialPasswordDelivered({
    this.data,
    this.error,
    this.success,
  });

  factory ApiResponseInitialPasswordDelivered.fromJson(
    Map<String, dynamic> json,
  ) => _$ApiResponseInitialPasswordDeliveredFromJson(json);

  static const toJsonFactory = _$ApiResponseInitialPasswordDeliveredToJson;
  Map<String, dynamic> toJson() =>
      _$ApiResponseInitialPasswordDeliveredToJson(this);

  @JsonKey(name: 'data')
  final InitialPasswordDelivered? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponseInitialPasswordDeliveredFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseInitialPasswordDelivered &&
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

extension $ApiResponseInitialPasswordDeliveredExtension
    on ApiResponseInitialPasswordDelivered {
  ApiResponseInitialPasswordDelivered copyWith({
    InitialPasswordDelivered? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponseInitialPasswordDelivered(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseInitialPasswordDelivered copyWithWrapped({
    Wrapped<InitialPasswordDelivered?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponseInitialPasswordDelivered(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponsePageResultSummary {
  const ApiResponsePageResultSummary({this.data, this.error, this.success});

  factory ApiResponsePageResultSummary.fromJson(Map<String, dynamic> json) =>
      _$ApiResponsePageResultSummaryFromJson(json);

  static const toJsonFactory = _$ApiResponsePageResultSummaryToJson;
  Map<String, dynamic> toJson() => _$ApiResponsePageResultSummaryToJson(this);

  @JsonKey(name: 'data')
  final PageResultSummary? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponsePageResultSummaryFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponsePageResultSummary &&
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

extension $ApiResponsePageResultSummaryExtension
    on ApiResponsePageResultSummary {
  ApiResponsePageResultSummary copyWith({
    PageResultSummary? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponsePageResultSummary(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponsePageResultSummary copyWithWrapped({
    Wrapped<PageResultSummary?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponsePageResultSummary(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponseReportReadResult {
  const ApiResponseReportReadResult({this.data, this.error, this.success});

  factory ApiResponseReportReadResult.fromJson(Map<String, dynamic> json) =>
      _$ApiResponseReportReadResultFromJson(json);

  static const toJsonFactory = _$ApiResponseReportReadResultToJson;
  Map<String, dynamic> toJson() => _$ApiResponseReportReadResultToJson(this);

  @JsonKey(name: 'data')
  final ReportReadResult? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponseReportReadResultFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseReportReadResult &&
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

extension $ApiResponseReportReadResultExtension on ApiResponseReportReadResult {
  ApiResponseReportReadResult copyWith({
    ReportReadResult? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponseReportReadResult(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseReportReadResult copyWithWrapped({
    Wrapped<ReportReadResult?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponseReportReadResult(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponseVoid {
  const ApiResponseVoid({this.data, this.error, this.success});

  factory ApiResponseVoid.fromJson(Map<String, dynamic> json) =>
      _$ApiResponseVoidFromJson(json);

  static const toJsonFactory = _$ApiResponseVoidToJson;
  Map<String, dynamic> toJson() => _$ApiResponseVoidToJson(this);

  @JsonKey(name: 'data')
  final dynamic data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponseVoidFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseVoid &&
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

extension $ApiResponseVoidExtension on ApiResponseVoid {
  ApiResponseVoid copyWith({dynamic data, ApiError? error, bool? success}) {
    return ApiResponseVoid(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseVoid copyWithWrapped({
    Wrapped<dynamic>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponseVoid(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ChangePasswordRequest {
  const ChangePasswordRequest({this.currentPassword, this.newPassword});

  factory ChangePasswordRequest.fromJson(Map<String, dynamic> json) =>
      _$ChangePasswordRequestFromJson(json);

  static const toJsonFactory = _$ChangePasswordRequestToJson;
  Map<String, dynamic> toJson() => _$ChangePasswordRequestToJson(this);

  @JsonKey(name: 'currentPassword')
  final String? currentPassword;
  @JsonKey(name: 'newPassword')
  final String? newPassword;
  static const fromJsonFactory = _$ChangePasswordRequestFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ChangePasswordRequest &&
            (identical(other.currentPassword, currentPassword) ||
                const DeepCollectionEquality().equals(
                  other.currentPassword,
                  currentPassword,
                )) &&
            (identical(other.newPassword, newPassword) ||
                const DeepCollectionEquality().equals(
                  other.newPassword,
                  newPassword,
                )));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(currentPassword) ^
      const DeepCollectionEquality().hash(newPassword) ^
      runtimeType.hashCode;
}

extension $ChangePasswordRequestExtension on ChangePasswordRequest {
  ChangePasswordRequest copyWith({
    String? currentPassword,
    String? newPassword,
  }) {
    return ChangePasswordRequest(
      currentPassword: currentPassword ?? this.currentPassword,
      newPassword: newPassword ?? this.newPassword,
    );
  }

  ChangePasswordRequest copyWithWrapped({
    Wrapped<String?>? currentPassword,
    Wrapped<String?>? newPassword,
  }) {
    return ChangePasswordRequest(
      currentPassword: (currentPassword != null
          ? currentPassword.value
          : this.currentPassword),
      newPassword: (newPassword != null ? newPassword.value : this.newPassword),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class CreateRequest {
  const CreateRequest({
    this.age,
    this.mbti,
    this.phone,
    this.position,
    this.realName,
    this.username,
  });

  factory CreateRequest.fromJson(Map<String, dynamic> json) =>
      _$CreateRequestFromJson(json);

  static const toJsonFactory = _$CreateRequestToJson;
  Map<String, dynamic> toJson() => _$CreateRequestToJson(this);

  @JsonKey(name: 'age')
  final int? age;
  @JsonKey(name: 'mbti')
  final String? mbti;
  @JsonKey(name: 'phone')
  final String? phone;
  @JsonKey(name: 'position')
  final String? position;
  @JsonKey(name: 'realName')
  final String? realName;
  @JsonKey(name: 'username')
  final String? username;
  static const fromJsonFactory = _$CreateRequestFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is CreateRequest &&
            (identical(other.age, age) ||
                const DeepCollectionEquality().equals(other.age, age)) &&
            (identical(other.mbti, mbti) ||
                const DeepCollectionEquality().equals(other.mbti, mbti)) &&
            (identical(other.phone, phone) ||
                const DeepCollectionEquality().equals(other.phone, phone)) &&
            (identical(other.position, position) ||
                const DeepCollectionEquality().equals(
                  other.position,
                  position,
                )) &&
            (identical(other.realName, realName) ||
                const DeepCollectionEquality().equals(
                  other.realName,
                  realName,
                )) &&
            (identical(other.username, username) ||
                const DeepCollectionEquality().equals(
                  other.username,
                  username,
                )));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(age) ^
      const DeepCollectionEquality().hash(mbti) ^
      const DeepCollectionEquality().hash(phone) ^
      const DeepCollectionEquality().hash(position) ^
      const DeepCollectionEquality().hash(realName) ^
      const DeepCollectionEquality().hash(username) ^
      runtimeType.hashCode;
}

extension $CreateRequestExtension on CreateRequest {
  CreateRequest copyWith({
    int? age,
    String? mbti,
    String? phone,
    String? position,
    String? realName,
    String? username,
  }) {
    return CreateRequest(
      age: age ?? this.age,
      mbti: mbti ?? this.mbti,
      phone: phone ?? this.phone,
      position: position ?? this.position,
      realName: realName ?? this.realName,
      username: username ?? this.username,
    );
  }

  CreateRequest copyWithWrapped({
    Wrapped<int?>? age,
    Wrapped<String?>? mbti,
    Wrapped<String?>? phone,
    Wrapped<String?>? position,
    Wrapped<String?>? realName,
    Wrapped<String?>? username,
  }) {
    return CreateRequest(
      age: (age != null ? age.value : this.age),
      mbti: (mbti != null ? mbti.value : this.mbti),
      phone: (phone != null ? phone.value : this.phone),
      position: (position != null ? position.value : this.position),
      realName: (realName != null ? realName.value : this.realName),
      username: (username != null ? username.value : this.username),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class Detail {
  const Detail({
    this.age,
    this.createdAt,
    this.mbti,
    this.phone,
    this.position,
    this.realName,
    this.status,
    this.updatedAt,
    this.userId,
    this.username,
  });

  factory Detail.fromJson(Map<String, dynamic> json) => _$DetailFromJson(json);

  static const toJsonFactory = _$DetailToJson;
  Map<String, dynamic> toJson() => _$DetailToJson(this);

  @JsonKey(name: 'age')
  final int? age;
  @JsonKey(name: 'createdAt')
  final DateTime? createdAt;
  @JsonKey(name: 'mbti')
  final String? mbti;
  @JsonKey(name: 'phone')
  final String? phone;
  @JsonKey(name: 'position')
  final String? position;
  @JsonKey(name: 'realName')
  final String? realName;
  @JsonKey(name: 'status')
  final String? status;
  @JsonKey(name: 'updatedAt')
  final DateTime? updatedAt;
  @JsonKey(name: 'userId')
  final int? userId;
  @JsonKey(name: 'username')
  final String? username;
  static const fromJsonFactory = _$DetailFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is Detail &&
            (identical(other.age, age) ||
                const DeepCollectionEquality().equals(other.age, age)) &&
            (identical(other.createdAt, createdAt) ||
                const DeepCollectionEquality().equals(
                  other.createdAt,
                  createdAt,
                )) &&
            (identical(other.mbti, mbti) ||
                const DeepCollectionEquality().equals(other.mbti, mbti)) &&
            (identical(other.phone, phone) ||
                const DeepCollectionEquality().equals(other.phone, phone)) &&
            (identical(other.position, position) ||
                const DeepCollectionEquality().equals(
                  other.position,
                  position,
                )) &&
            (identical(other.realName, realName) ||
                const DeepCollectionEquality().equals(
                  other.realName,
                  realName,
                )) &&
            (identical(other.status, status) ||
                const DeepCollectionEquality().equals(other.status, status)) &&
            (identical(other.updatedAt, updatedAt) ||
                const DeepCollectionEquality().equals(
                  other.updatedAt,
                  updatedAt,
                )) &&
            (identical(other.userId, userId) ||
                const DeepCollectionEquality().equals(other.userId, userId)) &&
            (identical(other.username, username) ||
                const DeepCollectionEquality().equals(
                  other.username,
                  username,
                )));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(age) ^
      const DeepCollectionEquality().hash(createdAt) ^
      const DeepCollectionEquality().hash(mbti) ^
      const DeepCollectionEquality().hash(phone) ^
      const DeepCollectionEquality().hash(position) ^
      const DeepCollectionEquality().hash(realName) ^
      const DeepCollectionEquality().hash(status) ^
      const DeepCollectionEquality().hash(updatedAt) ^
      const DeepCollectionEquality().hash(userId) ^
      const DeepCollectionEquality().hash(username) ^
      runtimeType.hashCode;
}

extension $DetailExtension on Detail {
  Detail copyWith({
    int? age,
    DateTime? createdAt,
    String? mbti,
    String? phone,
    String? position,
    String? realName,
    String? status,
    DateTime? updatedAt,
    int? userId,
    String? username,
  }) {
    return Detail(
      age: age ?? this.age,
      createdAt: createdAt ?? this.createdAt,
      mbti: mbti ?? this.mbti,
      phone: phone ?? this.phone,
      position: position ?? this.position,
      realName: realName ?? this.realName,
      status: status ?? this.status,
      updatedAt: updatedAt ?? this.updatedAt,
      userId: userId ?? this.userId,
      username: username ?? this.username,
    );
  }

  Detail copyWithWrapped({
    Wrapped<int?>? age,
    Wrapped<DateTime?>? createdAt,
    Wrapped<String?>? mbti,
    Wrapped<String?>? phone,
    Wrapped<String?>? position,
    Wrapped<String?>? realName,
    Wrapped<String?>? status,
    Wrapped<DateTime?>? updatedAt,
    Wrapped<int?>? userId,
    Wrapped<String?>? username,
  }) {
    return Detail(
      age: (age != null ? age.value : this.age),
      createdAt: (createdAt != null ? createdAt.value : this.createdAt),
      mbti: (mbti != null ? mbti.value : this.mbti),
      phone: (phone != null ? phone.value : this.phone),
      position: (position != null ? position.value : this.position),
      realName: (realName != null ? realName.value : this.realName),
      status: (status != null ? status.value : this.status),
      updatedAt: (updatedAt != null ? updatedAt.value : this.updatedAt),
      userId: (userId != null ? userId.value : this.userId),
      username: (username != null ? username.value : this.username),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class GenerationAttempt {
  const GenerationAttempt({this.at, this.outcome, this.reason});

  factory GenerationAttempt.fromJson(Map<String, dynamic> json) =>
      _$GenerationAttemptFromJson(json);

  static const toJsonFactory = _$GenerationAttemptToJson;
  Map<String, dynamic> toJson() => _$GenerationAttemptToJson(this);

  @JsonKey(name: 'at')
  final DateTime? at;
  @JsonKey(name: 'outcome')
  final String? outcome;
  @JsonKey(name: 'reason')
  final String? reason;
  static const fromJsonFactory = _$GenerationAttemptFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is GenerationAttempt &&
            (identical(other.at, at) ||
                const DeepCollectionEquality().equals(other.at, at)) &&
            (identical(other.outcome, outcome) ||
                const DeepCollectionEquality().equals(
                  other.outcome,
                  outcome,
                )) &&
            (identical(other.reason, reason) ||
                const DeepCollectionEquality().equals(other.reason, reason)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(at) ^
      const DeepCollectionEquality().hash(outcome) ^
      const DeepCollectionEquality().hash(reason) ^
      runtimeType.hashCode;
}

extension $GenerationAttemptExtension on GenerationAttempt {
  GenerationAttempt copyWith({DateTime? at, String? outcome, String? reason}) {
    return GenerationAttempt(
      at: at ?? this.at,
      outcome: outcome ?? this.outcome,
      reason: reason ?? this.reason,
    );
  }

  GenerationAttempt copyWithWrapped({
    Wrapped<DateTime?>? at,
    Wrapped<String?>? outcome,
    Wrapped<String?>? reason,
  }) {
    return GenerationAttempt(
      at: (at != null ? at.value : this.at),
      outcome: (outcome != null ? outcome.value : this.outcome),
      reason: (reason != null ? reason.value : this.reason),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class InitialPasswordDelivered {
  const InitialPasswordDelivered({
    this.initialPassword,
    this.userId,
    this.username,
  });

  factory InitialPasswordDelivered.fromJson(Map<String, dynamic> json) =>
      _$InitialPasswordDeliveredFromJson(json);

  static const toJsonFactory = _$InitialPasswordDeliveredToJson;
  Map<String, dynamic> toJson() => _$InitialPasswordDeliveredToJson(this);

  @JsonKey(name: 'initialPassword')
  final String? initialPassword;
  @JsonKey(name: 'userId')
  final int? userId;
  @JsonKey(name: 'username')
  final String? username;
  static const fromJsonFactory = _$InitialPasswordDeliveredFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is InitialPasswordDelivered &&
            (identical(other.initialPassword, initialPassword) ||
                const DeepCollectionEquality().equals(
                  other.initialPassword,
                  initialPassword,
                )) &&
            (identical(other.userId, userId) ||
                const DeepCollectionEquality().equals(other.userId, userId)) &&
            (identical(other.username, username) ||
                const DeepCollectionEquality().equals(
                  other.username,
                  username,
                )));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(initialPassword) ^
      const DeepCollectionEquality().hash(userId) ^
      const DeepCollectionEquality().hash(username) ^
      runtimeType.hashCode;
}

extension $InitialPasswordDeliveredExtension on InitialPasswordDelivered {
  InitialPasswordDelivered copyWith({
    String? initialPassword,
    int? userId,
    String? username,
  }) {
    return InitialPasswordDelivered(
      initialPassword: initialPassword ?? this.initialPassword,
      userId: userId ?? this.userId,
      username: username ?? this.username,
    );
  }

  InitialPasswordDelivered copyWithWrapped({
    Wrapped<String?>? initialPassword,
    Wrapped<int?>? userId,
    Wrapped<String?>? username,
  }) {
    return InitialPasswordDelivered(
      initialPassword: (initialPassword != null
          ? initialPassword.value
          : this.initialPassword),
      userId: (userId != null ? userId.value : this.userId),
      username: (username != null ? username.value : this.username),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class PageResultSummary {
  const PageResultSummary({
    this.hasMore,
    this.items,
    this.page,
    this.size,
    this.total,
  });

  factory PageResultSummary.fromJson(Map<String, dynamic> json) =>
      _$PageResultSummaryFromJson(json);

  static const toJsonFactory = _$PageResultSummaryToJson;
  Map<String, dynamic> toJson() => _$PageResultSummaryToJson(this);

  @JsonKey(name: 'hasMore')
  final bool? hasMore;
  @JsonKey(name: 'items', defaultValue: <Summary>[])
  final List<Summary>? items;
  @JsonKey(name: 'page')
  final int? page;
  @JsonKey(name: 'size')
  final int? size;
  @JsonKey(name: 'total')
  final int? total;
  static const fromJsonFactory = _$PageResultSummaryFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is PageResultSummary &&
            (identical(other.hasMore, hasMore) ||
                const DeepCollectionEquality().equals(
                  other.hasMore,
                  hasMore,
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
      const DeepCollectionEquality().hash(hasMore) ^
      const DeepCollectionEquality().hash(items) ^
      const DeepCollectionEquality().hash(page) ^
      const DeepCollectionEquality().hash(size) ^
      const DeepCollectionEquality().hash(total) ^
      runtimeType.hashCode;
}

extension $PageResultSummaryExtension on PageResultSummary {
  PageResultSummary copyWith({
    bool? hasMore,
    List<Summary>? items,
    int? page,
    int? size,
    int? total,
  }) {
    return PageResultSummary(
      hasMore: hasMore ?? this.hasMore,
      items: items ?? this.items,
      page: page ?? this.page,
      size: size ?? this.size,
      total: total ?? this.total,
    );
  }

  PageResultSummary copyWithWrapped({
    Wrapped<bool?>? hasMore,
    Wrapped<List<Summary>?>? items,
    Wrapped<int?>? page,
    Wrapped<int?>? size,
    Wrapped<int?>? total,
  }) {
    return PageResultSummary(
      hasMore: (hasMore != null ? hasMore.value : this.hasMore),
      items: (items != null ? items.value : this.items),
      page: (page != null ? page.value : this.page),
      size: (size != null ? size.value : this.size),
      total: (total != null ? total.value : this.total),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ReportContent {
  const ReportContent({this.careerAdvice, this.portrait, this.recentAdvice});

  factory ReportContent.fromJson(Map<String, dynamic> json) =>
      _$ReportContentFromJson(json);

  static const toJsonFactory = _$ReportContentToJson;
  Map<String, dynamic> toJson() => _$ReportContentToJson(this);

  @JsonKey(name: 'careerAdvice')
  final String? careerAdvice;
  @JsonKey(name: 'portrait')
  final String? portrait;
  @JsonKey(name: 'recentAdvice')
  final String? recentAdvice;
  static const fromJsonFactory = _$ReportContentFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ReportContent &&
            (identical(other.careerAdvice, careerAdvice) ||
                const DeepCollectionEquality().equals(
                  other.careerAdvice,
                  careerAdvice,
                )) &&
            (identical(other.portrait, portrait) ||
                const DeepCollectionEquality().equals(
                  other.portrait,
                  portrait,
                )) &&
            (identical(other.recentAdvice, recentAdvice) ||
                const DeepCollectionEquality().equals(
                  other.recentAdvice,
                  recentAdvice,
                )));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(careerAdvice) ^
      const DeepCollectionEquality().hash(portrait) ^
      const DeepCollectionEquality().hash(recentAdvice) ^
      runtimeType.hashCode;
}

extension $ReportContentExtension on ReportContent {
  ReportContent copyWith({
    String? careerAdvice,
    String? portrait,
    String? recentAdvice,
  }) {
    return ReportContent(
      careerAdvice: careerAdvice ?? this.careerAdvice,
      portrait: portrait ?? this.portrait,
      recentAdvice: recentAdvice ?? this.recentAdvice,
    );
  }

  ReportContent copyWithWrapped({
    Wrapped<String?>? careerAdvice,
    Wrapped<String?>? portrait,
    Wrapped<String?>? recentAdvice,
  }) {
    return ReportContent(
      careerAdvice: (careerAdvice != null
          ? careerAdvice.value
          : this.careerAdvice),
      portrait: (portrait != null ? portrait.value : this.portrait),
      recentAdvice: (recentAdvice != null
          ? recentAdvice.value
          : this.recentAdvice),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ReportReadResult {
  const ReportReadResult({
    this.generatedAt,
    this.holderId,
    this.lastAttempt,
    this.report,
    this.reportDate,
    this.status,
  });

  factory ReportReadResult.fromJson(Map<String, dynamic> json) =>
      _$ReportReadResultFromJson(json);

  static const toJsonFactory = _$ReportReadResultToJson;
  Map<String, dynamic> toJson() => _$ReportReadResultToJson(this);

  @JsonKey(name: 'generatedAt')
  final DateTime? generatedAt;
  @JsonKey(name: 'holderId')
  final int? holderId;
  @JsonKey(name: 'lastAttempt')
  final GenerationAttempt? lastAttempt;
  @JsonKey(name: 'report')
  final ReportContent? report;
  @JsonKey(name: 'reportDate', toJson: _dateToJson)
  final DateTime? reportDate;
  @JsonKey(name: 'status')
  final String? status;
  static const fromJsonFactory = _$ReportReadResultFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ReportReadResult &&
            (identical(other.generatedAt, generatedAt) ||
                const DeepCollectionEquality().equals(
                  other.generatedAt,
                  generatedAt,
                )) &&
            (identical(other.holderId, holderId) ||
                const DeepCollectionEquality().equals(
                  other.holderId,
                  holderId,
                )) &&
            (identical(other.lastAttempt, lastAttempt) ||
                const DeepCollectionEquality().equals(
                  other.lastAttempt,
                  lastAttempt,
                )) &&
            (identical(other.report, report) ||
                const DeepCollectionEquality().equals(other.report, report)) &&
            (identical(other.reportDate, reportDate) ||
                const DeepCollectionEquality().equals(
                  other.reportDate,
                  reportDate,
                )) &&
            (identical(other.status, status) ||
                const DeepCollectionEquality().equals(other.status, status)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(generatedAt) ^
      const DeepCollectionEquality().hash(holderId) ^
      const DeepCollectionEquality().hash(lastAttempt) ^
      const DeepCollectionEquality().hash(report) ^
      const DeepCollectionEquality().hash(reportDate) ^
      const DeepCollectionEquality().hash(status) ^
      runtimeType.hashCode;
}

extension $ReportReadResultExtension on ReportReadResult {
  ReportReadResult copyWith({
    DateTime? generatedAt,
    int? holderId,
    GenerationAttempt? lastAttempt,
    ReportContent? report,
    DateTime? reportDate,
    String? status,
  }) {
    return ReportReadResult(
      generatedAt: generatedAt ?? this.generatedAt,
      holderId: holderId ?? this.holderId,
      lastAttempt: lastAttempt ?? this.lastAttempt,
      report: report ?? this.report,
      reportDate: reportDate ?? this.reportDate,
      status: status ?? this.status,
    );
  }

  ReportReadResult copyWithWrapped({
    Wrapped<DateTime?>? generatedAt,
    Wrapped<int?>? holderId,
    Wrapped<GenerationAttempt?>? lastAttempt,
    Wrapped<ReportContent?>? report,
    Wrapped<DateTime?>? reportDate,
    Wrapped<String?>? status,
  }) {
    return ReportReadResult(
      generatedAt: (generatedAt != null ? generatedAt.value : this.generatedAt),
      holderId: (holderId != null ? holderId.value : this.holderId),
      lastAttempt: (lastAttempt != null ? lastAttempt.value : this.lastAttempt),
      report: (report != null ? report.value : this.report),
      reportDate: (reportDate != null ? reportDate.value : this.reportDate),
      status: (status != null ? status.value : this.status),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class SelfUpdateRequest {
  const SelfUpdateRequest({this.age, this.mbti, this.phone, this.realName});

  factory SelfUpdateRequest.fromJson(Map<String, dynamic> json) =>
      _$SelfUpdateRequestFromJson(json);

  static const toJsonFactory = _$SelfUpdateRequestToJson;
  Map<String, dynamic> toJson() => _$SelfUpdateRequestToJson(this);

  @JsonKey(name: 'age')
  final int? age;
  @JsonKey(name: 'mbti')
  final String? mbti;
  @JsonKey(name: 'phone')
  final String? phone;
  @JsonKey(name: 'realName')
  final String? realName;
  static const fromJsonFactory = _$SelfUpdateRequestFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is SelfUpdateRequest &&
            (identical(other.age, age) ||
                const DeepCollectionEquality().equals(other.age, age)) &&
            (identical(other.mbti, mbti) ||
                const DeepCollectionEquality().equals(other.mbti, mbti)) &&
            (identical(other.phone, phone) ||
                const DeepCollectionEquality().equals(other.phone, phone)) &&
            (identical(other.realName, realName) ||
                const DeepCollectionEquality().equals(
                  other.realName,
                  realName,
                )));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(age) ^
      const DeepCollectionEquality().hash(mbti) ^
      const DeepCollectionEquality().hash(phone) ^
      const DeepCollectionEquality().hash(realName) ^
      runtimeType.hashCode;
}

extension $SelfUpdateRequestExtension on SelfUpdateRequest {
  SelfUpdateRequest copyWith({
    int? age,
    String? mbti,
    String? phone,
    String? realName,
  }) {
    return SelfUpdateRequest(
      age: age ?? this.age,
      mbti: mbti ?? this.mbti,
      phone: phone ?? this.phone,
      realName: realName ?? this.realName,
    );
  }

  SelfUpdateRequest copyWithWrapped({
    Wrapped<int?>? age,
    Wrapped<String?>? mbti,
    Wrapped<String?>? phone,
    Wrapped<String?>? realName,
  }) {
    return SelfUpdateRequest(
      age: (age != null ? age.value : this.age),
      mbti: (mbti != null ? mbti.value : this.mbti),
      phone: (phone != null ? phone.value : this.phone),
      realName: (realName != null ? realName.value : this.realName),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class Summary {
  const Summary({
    this.age,
    this.mbti,
    this.phone,
    this.position,
    this.realName,
    this.status,
    this.userId,
    this.username,
  });

  factory Summary.fromJson(Map<String, dynamic> json) =>
      _$SummaryFromJson(json);

  static const toJsonFactory = _$SummaryToJson;
  Map<String, dynamic> toJson() => _$SummaryToJson(this);

  @JsonKey(name: 'age')
  final int? age;
  @JsonKey(name: 'mbti')
  final String? mbti;
  @JsonKey(name: 'phone')
  final String? phone;
  @JsonKey(name: 'position')
  final String? position;
  @JsonKey(name: 'realName')
  final String? realName;
  @JsonKey(name: 'status')
  final String? status;
  @JsonKey(name: 'userId')
  final int? userId;
  @JsonKey(name: 'username')
  final String? username;
  static const fromJsonFactory = _$SummaryFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is Summary &&
            (identical(other.age, age) ||
                const DeepCollectionEquality().equals(other.age, age)) &&
            (identical(other.mbti, mbti) ||
                const DeepCollectionEquality().equals(other.mbti, mbti)) &&
            (identical(other.phone, phone) ||
                const DeepCollectionEquality().equals(other.phone, phone)) &&
            (identical(other.position, position) ||
                const DeepCollectionEquality().equals(
                  other.position,
                  position,
                )) &&
            (identical(other.realName, realName) ||
                const DeepCollectionEquality().equals(
                  other.realName,
                  realName,
                )) &&
            (identical(other.status, status) ||
                const DeepCollectionEquality().equals(other.status, status)) &&
            (identical(other.userId, userId) ||
                const DeepCollectionEquality().equals(other.userId, userId)) &&
            (identical(other.username, username) ||
                const DeepCollectionEquality().equals(
                  other.username,
                  username,
                )));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(age) ^
      const DeepCollectionEquality().hash(mbti) ^
      const DeepCollectionEquality().hash(phone) ^
      const DeepCollectionEquality().hash(position) ^
      const DeepCollectionEquality().hash(realName) ^
      const DeepCollectionEquality().hash(status) ^
      const DeepCollectionEquality().hash(userId) ^
      const DeepCollectionEquality().hash(username) ^
      runtimeType.hashCode;
}

extension $SummaryExtension on Summary {
  Summary copyWith({
    int? age,
    String? mbti,
    String? phone,
    String? position,
    String? realName,
    String? status,
    int? userId,
    String? username,
  }) {
    return Summary(
      age: age ?? this.age,
      mbti: mbti ?? this.mbti,
      phone: phone ?? this.phone,
      position: position ?? this.position,
      realName: realName ?? this.realName,
      status: status ?? this.status,
      userId: userId ?? this.userId,
      username: username ?? this.username,
    );
  }

  Summary copyWithWrapped({
    Wrapped<int?>? age,
    Wrapped<String?>? mbti,
    Wrapped<String?>? phone,
    Wrapped<String?>? position,
    Wrapped<String?>? realName,
    Wrapped<String?>? status,
    Wrapped<int?>? userId,
    Wrapped<String?>? username,
  }) {
    return Summary(
      age: (age != null ? age.value : this.age),
      mbti: (mbti != null ? mbti.value : this.mbti),
      phone: (phone != null ? phone.value : this.phone),
      position: (position != null ? position.value : this.position),
      realName: (realName != null ? realName.value : this.realName),
      status: (status != null ? status.value : this.status),
      userId: (userId != null ? userId.value : this.userId),
      username: (username != null ? username.value : this.username),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class UpdateRequest {
  const UpdateRequest({
    this.age,
    this.mbti,
    this.phone,
    this.position,
    this.realName,
  });

  factory UpdateRequest.fromJson(Map<String, dynamic> json) =>
      _$UpdateRequestFromJson(json);

  static const toJsonFactory = _$UpdateRequestToJson;
  Map<String, dynamic> toJson() => _$UpdateRequestToJson(this);

  @JsonKey(name: 'age')
  final int? age;
  @JsonKey(name: 'mbti')
  final String? mbti;
  @JsonKey(name: 'phone')
  final String? phone;
  @JsonKey(name: 'position')
  final String? position;
  @JsonKey(name: 'realName')
  final String? realName;
  static const fromJsonFactory = _$UpdateRequestFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is UpdateRequest &&
            (identical(other.age, age) ||
                const DeepCollectionEquality().equals(other.age, age)) &&
            (identical(other.mbti, mbti) ||
                const DeepCollectionEquality().equals(other.mbti, mbti)) &&
            (identical(other.phone, phone) ||
                const DeepCollectionEquality().equals(other.phone, phone)) &&
            (identical(other.position, position) ||
                const DeepCollectionEquality().equals(
                  other.position,
                  position,
                )) &&
            (identical(other.realName, realName) ||
                const DeepCollectionEquality().equals(
                  other.realName,
                  realName,
                )));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(age) ^
      const DeepCollectionEquality().hash(mbti) ^
      const DeepCollectionEquality().hash(phone) ^
      const DeepCollectionEquality().hash(position) ^
      const DeepCollectionEquality().hash(realName) ^
      runtimeType.hashCode;
}

extension $UpdateRequestExtension on UpdateRequest {
  UpdateRequest copyWith({
    int? age,
    String? mbti,
    String? phone,
    String? position,
    String? realName,
  }) {
    return UpdateRequest(
      age: age ?? this.age,
      mbti: mbti ?? this.mbti,
      phone: phone ?? this.phone,
      position: position ?? this.position,
      realName: realName ?? this.realName,
    );
  }

  UpdateRequest copyWithWrapped({
    Wrapped<int?>? age,
    Wrapped<String?>? mbti,
    Wrapped<String?>? phone,
    Wrapped<String?>? position,
    Wrapped<String?>? realName,
  }) {
    return UpdateRequest(
      age: (age != null ? age.value : this.age),
      mbti: (mbti != null ? mbti.value : this.mbti),
      phone: (phone != null ? phone.value : this.phone),
      position: (position != null ? position.value : this.position),
      realName: (realName != null ? realName.value : this.realName),
    );
  }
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
