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
  Future<chopper.Response<ApiResponseLoginResult>> apiAdminAuthLoginPost({
    required LoginRequest? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseLoginResult,
      () => ApiResponseLoginResult.fromJsonFactory,
    );

    return _apiAdminAuthLoginPost(body: body);
  }

  ///
  @POST(path: '/api/admin/auth/login', optionalBody: true)
  Future<chopper.Response<ApiResponseLoginResult>> _apiAdminAuthLoginPost({
    @Body() required LoginRequest? body,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  Future<chopper.Response<ApiResponseCurrentUser>> apiAdminAuthMeGet({
    String? authorization,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseCurrentUser,
      () => ApiResponseCurrentUser.fromJsonFactory,
    );

    return _apiAdminAuthMeGet(authorization: authorization?.toString());
  }

  ///
  ///@param Authorization
  @GET(path: '/api/admin/auth/me')
  Future<chopper.Response<ApiResponseCurrentUser>> _apiAdminAuthMeGet({
    @Header('Authorization') String? authorization,
    @chopper.Tag()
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
  });

  ///
  Future<chopper.Response<ApiResponseLoginResult>> apiAuthLoginPost({
    required LoginRequest? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseLoginResult,
      () => ApiResponseLoginResult.fromJsonFactory,
    );

    return _apiAuthLoginPost(body: body);
  }

  ///
  @POST(path: '/api/auth/login', optionalBody: true)
  Future<chopper.Response<ApiResponseLoginResult>> _apiAuthLoginPost({
    @Body() required LoginRequest? body,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  Future<chopper.Response<ApiResponseVoid>> apiAuthLogoutPost({
    String? authorization,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseVoid,
      () => ApiResponseVoid.fromJsonFactory,
    );

    return _apiAuthLogoutPost(authorization: authorization?.toString());
  }

  ///
  ///@param Authorization
  @POST(path: '/api/auth/logout', optionalBody: true)
  Future<chopper.Response<ApiResponseVoid>> _apiAuthLogoutPost({
    @Header('Authorization') String? authorization,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  Future<chopper.Response<ApiResponseCurrentUser>> apiAuthMeGet({
    String? authorization,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseCurrentUser,
      () => ApiResponseCurrentUser.fromJsonFactory,
    );

    return _apiAuthMeGet(authorization: authorization?.toString());
  }

  ///
  ///@param Authorization
  @GET(path: '/api/auth/me')
  Future<chopper.Response<ApiResponseCurrentUser>> _apiAuthMeGet({
    @Header('Authorization') String? authorization,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  ///@param state
  ///@param page
  ///@param size
  Future<chopper.Response<ApiResponsePageResultGoalView>> apiGoalsGet({
    String? authorization,
    enums.ApiGoalsGetState? state,
    int? page,
    int? size,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponsePageResultGoalView,
      () => ApiResponsePageResultGoalView.fromJsonFactory,
    );

    return _apiGoalsGet(
      authorization: authorization?.toString(),
      state: state?.value?.toString(),
      page: page,
      size: size,
    );
  }

  ///
  ///@param Authorization
  ///@param state
  ///@param page
  ///@param size
  @GET(path: '/api/goals')
  Future<chopper.Response<ApiResponsePageResultGoalView>> _apiGoalsGet({
    @Header('Authorization') String? authorization,
    @Query('state') String? state,
    @Query('page') int? page,
    @Query('size') int? size,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  Future<chopper.Response<ApiResponseGoalView>> apiGoalsPost({
    String? authorization,
    required GoalWrite? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseGoalView,
      () => ApiResponseGoalView.fromJsonFactory,
    );

    return _apiGoalsPost(authorization: authorization?.toString(), body: body);
  }

  ///
  ///@param Authorization
  @POST(path: '/api/goals', optionalBody: true)
  Future<chopper.Response<ApiResponseGoalView>> _apiGoalsPost({
    @Header('Authorization') String? authorization,
    @Body() required GoalWrite? body,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  Future<chopper.Response<ApiResponseLong>> apiGoalsCountGet({
    String? authorization,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseLong,
      () => ApiResponseLong.fromJsonFactory,
    );

    return _apiGoalsCountGet(authorization: authorization?.toString());
  }

  ///
  ///@param Authorization
  @GET(path: '/api/goals/count')
  Future<chopper.Response<ApiResponseLong>> _apiGoalsCountGet({
    @Header('Authorization') String? authorization,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  Future<chopper.Response<ApiResponseGoalHomeView>> apiGoalsHomeGet({
    String? authorization,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseGoalHomeView,
      () => ApiResponseGoalHomeView.fromJsonFactory,
    );

    return _apiGoalsHomeGet(authorization: authorization?.toString());
  }

  ///
  ///@param Authorization
  @GET(path: '/api/goals/home')
  Future<chopper.Response<ApiResponseGoalHomeView>> _apiGoalsHomeGet({
    @Header('Authorization') String? authorization,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  Future<chopper.Response<ApiResponseGoalHomeView>> apiGoalsHomePut({
    String? authorization,
    required GoalHomeWrite? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseGoalHomeView,
      () => ApiResponseGoalHomeView.fromJsonFactory,
    );

    return _apiGoalsHomePut(
      authorization: authorization?.toString(),
      body: body,
    );
  }

  ///
  ///@param Authorization
  @PUT(path: '/api/goals/home', optionalBody: true)
  Future<chopper.Response<ApiResponseGoalHomeView>> _apiGoalsHomePut({
    @Header('Authorization') String? authorization,
    @Body() required GoalHomeWrite? body,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  ///@param id
  ///@param revision
  Future<chopper.Response<ApiResponseVoid>> apiGoalsIdDelete({
    String? authorization,
    required int? id,
    required int? revision,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseVoid,
      () => ApiResponseVoid.fromJsonFactory,
    );

    return _apiGoalsIdDelete(
      authorization: authorization?.toString(),
      id: id,
      revision: revision,
    );
  }

  ///
  ///@param Authorization
  ///@param id
  ///@param revision
  @DELETE(path: '/api/goals/{id}')
  Future<chopper.Response<ApiResponseVoid>> _apiGoalsIdDelete({
    @Header('Authorization') String? authorization,
    @Path('id') required int? id,
    @Query('revision') required int? revision,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  ///@param id
  Future<chopper.Response<ApiResponseGoalView>> apiGoalsIdGet({
    String? authorization,
    required int? id,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseGoalView,
      () => ApiResponseGoalView.fromJsonFactory,
    );

    return _apiGoalsIdGet(authorization: authorization?.toString(), id: id);
  }

  ///
  ///@param Authorization
  ///@param id
  @GET(path: '/api/goals/{id}')
  Future<chopper.Response<ApiResponseGoalView>> _apiGoalsIdGet({
    @Header('Authorization') String? authorization,
    @Path('id') required int? id,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  ///@param id
  Future<chopper.Response<ApiResponseGoalView>> apiGoalsIdPut({
    String? authorization,
    required int? id,
    required GoalWrite? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseGoalView,
      () => ApiResponseGoalView.fromJsonFactory,
    );

    return _apiGoalsIdPut(
      authorization: authorization?.toString(),
      id: id,
      body: body,
    );
  }

  ///
  ///@param Authorization
  ///@param id
  @PUT(path: '/api/goals/{id}', optionalBody: true)
  Future<chopper.Response<ApiResponseGoalView>> _apiGoalsIdPut({
    @Header('Authorization') String? authorization,
    @Path('id') required int? id,
    @Body() required GoalWrite? body,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  ///@param id
  ///@param revision
  Future<chopper.Response<ApiResponseGoalView>> apiGoalsIdArchivePost({
    String? authorization,
    required int? id,
    required int? revision,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseGoalView,
      () => ApiResponseGoalView.fromJsonFactory,
    );

    return _apiGoalsIdArchivePost(
      authorization: authorization?.toString(),
      id: id,
      revision: revision,
    );
  }

  ///
  ///@param Authorization
  ///@param id
  ///@param revision
  @POST(path: '/api/goals/{id}/archive', optionalBody: true)
  Future<chopper.Response<ApiResponseGoalView>> _apiGoalsIdArchivePost({
    @Header('Authorization') String? authorization,
    @Path('id') required int? id,
    @Query('revision') required int? revision,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  ///@param creatorId
  ///@param start
  ///@param end
  ///@param page
  ///@param size
  Future<chopper.Response<ApiResponsePageResultJournalView>> apiJournalsGet({
    String? authorization,
    required int? creatorId,
    required String? start,
    required String? end,
    int? page,
    int? size,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponsePageResultJournalView,
      () => ApiResponsePageResultJournalView.fromJsonFactory,
    );

    return _apiJournalsGet(
      authorization: authorization?.toString(),
      creatorId: creatorId,
      start: start,
      end: end,
      page: page,
      size: size,
    );
  }

  ///
  ///@param Authorization
  ///@param creatorId
  ///@param start
  ///@param end
  ///@param page
  ///@param size
  @GET(path: '/api/journals')
  Future<chopper.Response<ApiResponsePageResultJournalView>> _apiJournalsGet({
    @Header('Authorization') String? authorization,
    @Query('creatorId') required int? creatorId,
    @Query('start') required String? start,
    @Query('end') required String? end,
    @Query('page') int? page,
    @Query('size') int? size,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  Future<chopper.Response<ApiResponseJournalSaveResult>> apiJournalsDailyPut({
    String? authorization,
    required JournalWrite? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseJournalSaveResult,
      () => ApiResponseJournalSaveResult.fromJsonFactory,
    );

    return _apiJournalsDailyPut(
      authorization: authorization?.toString(),
      body: body,
    );
  }

  ///
  ///@param Authorization
  @PUT(path: '/api/journals/daily', optionalBody: true)
  Future<chopper.Response<ApiResponseJournalSaveResult>> _apiJournalsDailyPut({
    @Header('Authorization') String? authorization,
    @Body() required JournalWrite? body,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  ///@param start
  ///@param end
  Future<chopper.Response<ApiResponseListJournalDayCount>>
  apiJournalsGreenWallGet({
    String? authorization,
    required String? start,
    required String? end,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseListJournalDayCount,
      () => ApiResponseListJournalDayCount.fromJsonFactory,
    );

    return _apiJournalsGreenWallGet(
      authorization: authorization?.toString(),
      start: start,
      end: end,
    );
  }

  ///
  ///@param Authorization
  ///@param start
  ///@param end
  @GET(path: '/api/journals/green-wall')
  Future<chopper.Response<ApiResponseListJournalDayCount>>
  _apiJournalsGreenWallGet({
    @Header('Authorization') String? authorization,
    @Query('start') required String? start,
    @Query('end') required String? end,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  ///@param creatorId
  ///@param page
  ///@param size
  Future<chopper.Response<ApiResponsePageResultJournalView>>
  apiJournalsRecentGet({
    String? authorization,
    required int? creatorId,
    int? page,
    int? size,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponsePageResultJournalView,
      () => ApiResponsePageResultJournalView.fromJsonFactory,
    );

    return _apiJournalsRecentGet(
      authorization: authorization?.toString(),
      creatorId: creatorId,
      page: page,
      size: size,
    );
  }

  ///
  ///@param Authorization
  ///@param creatorId
  ///@param page
  ///@param size
  @GET(path: '/api/journals/recent')
  Future<chopper.Response<ApiResponsePageResultJournalView>>
  _apiJournalsRecentGet({
    @Header('Authorization') String? authorization,
    @Query('creatorId') required int? creatorId,
    @Query('page') int? page,
    @Query('size') int? size,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  ///@param id
  Future<chopper.Response<ApiResponseJournalView>> apiJournalsIdGet({
    String? authorization,
    required int? id,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseJournalView,
      () => ApiResponseJournalView.fromJsonFactory,
    );

    return _apiJournalsIdGet(authorization: authorization?.toString(), id: id);
  }

  ///
  ///@param Authorization
  ///@param id
  @GET(path: '/api/journals/{id}')
  Future<chopper.Response<ApiResponseJournalView>> _apiJournalsIdGet({
    @Header('Authorization') String? authorization,
    @Path('id') required int? id,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  ///@param id
  Future<chopper.Response<ApiResponseJournalSaveResult>> apiJournalsIdPut({
    String? authorization,
    required int? id,
    required GoalWrite? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseJournalSaveResult,
      () => ApiResponseJournalSaveResult.fromJsonFactory,
    );

    return _apiJournalsIdPut(
      authorization: authorization?.toString(),
      id: id,
      body: body,
    );
  }

  ///
  ///@param Authorization
  ///@param id
  @PUT(path: '/api/journals/{id}', optionalBody: true)
  Future<chopper.Response<ApiResponseJournalSaveResult>> _apiJournalsIdPut({
    @Header('Authorization') String? authorization,
    @Path('id') required int? id,
    @Body() required GoalWrite? body,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  ///@param holderId
  ///@param date
  Future<chopper.Response<ApiResponseReportView>> apiReportsGet({
    String? authorization,
    required int? holderId,
    required String? date,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseReportView,
      () => ApiResponseReportView.fromJsonFactory,
    );

    return _apiReportsGet(
      authorization: authorization?.toString(),
      holderId: holderId,
      date: date,
    );
  }

  ///
  ///@param Authorization
  ///@param holderId
  ///@param date
  @GET(path: '/api/reports')
  Future<chopper.Response<ApiResponseReportView>> _apiReportsGet({
    @Header('Authorization') String? authorization,
    @Query('holderId') required int? holderId,
    @Query('date') required String? date,
    @chopper.Tag()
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
class ApiResponseCurrentUser {
  const ApiResponseCurrentUser({this.data, this.error, this.success});

  factory ApiResponseCurrentUser.fromJson(Map<String, dynamic> json) =>
      _$ApiResponseCurrentUserFromJson(json);

  static const toJsonFactory = _$ApiResponseCurrentUserToJson;
  Map<String, dynamic> toJson() => _$ApiResponseCurrentUserToJson(this);

  @JsonKey(name: 'data')
  final CurrentUser? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponseCurrentUserFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseCurrentUser &&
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

extension $ApiResponseCurrentUserExtension on ApiResponseCurrentUser {
  ApiResponseCurrentUser copyWith({
    CurrentUser? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponseCurrentUser(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseCurrentUser copyWithWrapped({
    Wrapped<CurrentUser?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponseCurrentUser(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponseGoalHomeView {
  const ApiResponseGoalHomeView({this.data, this.error, this.success});

  factory ApiResponseGoalHomeView.fromJson(Map<String, dynamic> json) =>
      _$ApiResponseGoalHomeViewFromJson(json);

  static const toJsonFactory = _$ApiResponseGoalHomeViewToJson;
  Map<String, dynamic> toJson() => _$ApiResponseGoalHomeViewToJson(this);

  @JsonKey(name: 'data')
  final GoalHomeView? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponseGoalHomeViewFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseGoalHomeView &&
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

extension $ApiResponseGoalHomeViewExtension on ApiResponseGoalHomeView {
  ApiResponseGoalHomeView copyWith({
    GoalHomeView? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponseGoalHomeView(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseGoalHomeView copyWithWrapped({
    Wrapped<GoalHomeView?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponseGoalHomeView(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponseGoalView {
  const ApiResponseGoalView({this.data, this.error, this.success});

  factory ApiResponseGoalView.fromJson(Map<String, dynamic> json) =>
      _$ApiResponseGoalViewFromJson(json);

  static const toJsonFactory = _$ApiResponseGoalViewToJson;
  Map<String, dynamic> toJson() => _$ApiResponseGoalViewToJson(this);

  @JsonKey(name: 'data')
  final GoalView? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponseGoalViewFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseGoalView &&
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

extension $ApiResponseGoalViewExtension on ApiResponseGoalView {
  ApiResponseGoalView copyWith({
    GoalView? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponseGoalView(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseGoalView copyWithWrapped({
    Wrapped<GoalView?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponseGoalView(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponseJournalSaveResult {
  const ApiResponseJournalSaveResult({this.data, this.error, this.success});

  factory ApiResponseJournalSaveResult.fromJson(Map<String, dynamic> json) =>
      _$ApiResponseJournalSaveResultFromJson(json);

  static const toJsonFactory = _$ApiResponseJournalSaveResultToJson;
  Map<String, dynamic> toJson() => _$ApiResponseJournalSaveResultToJson(this);

  @JsonKey(name: 'data')
  final JournalSaveResult? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponseJournalSaveResultFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseJournalSaveResult &&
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

extension $ApiResponseJournalSaveResultExtension
    on ApiResponseJournalSaveResult {
  ApiResponseJournalSaveResult copyWith({
    JournalSaveResult? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponseJournalSaveResult(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseJournalSaveResult copyWithWrapped({
    Wrapped<JournalSaveResult?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponseJournalSaveResult(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponseJournalView {
  const ApiResponseJournalView({this.data, this.error, this.success});

  factory ApiResponseJournalView.fromJson(Map<String, dynamic> json) =>
      _$ApiResponseJournalViewFromJson(json);

  static const toJsonFactory = _$ApiResponseJournalViewToJson;
  Map<String, dynamic> toJson() => _$ApiResponseJournalViewToJson(this);

  @JsonKey(name: 'data')
  final JournalView? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponseJournalViewFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseJournalView &&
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

extension $ApiResponseJournalViewExtension on ApiResponseJournalView {
  ApiResponseJournalView copyWith({
    JournalView? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponseJournalView(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseJournalView copyWithWrapped({
    Wrapped<JournalView?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponseJournalView(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponseListJournalDayCount {
  const ApiResponseListJournalDayCount({this.data, this.error, this.success});

  factory ApiResponseListJournalDayCount.fromJson(Map<String, dynamic> json) =>
      _$ApiResponseListJournalDayCountFromJson(json);

  static const toJsonFactory = _$ApiResponseListJournalDayCountToJson;
  Map<String, dynamic> toJson() => _$ApiResponseListJournalDayCountToJson(this);

  @JsonKey(name: 'data', defaultValue: <JournalDayCount>[])
  final List<JournalDayCount>? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponseListJournalDayCountFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseListJournalDayCount &&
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

extension $ApiResponseListJournalDayCountExtension
    on ApiResponseListJournalDayCount {
  ApiResponseListJournalDayCount copyWith({
    List<JournalDayCount>? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponseListJournalDayCount(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseListJournalDayCount copyWithWrapped({
    Wrapped<List<JournalDayCount>?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponseListJournalDayCount(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponseLoginResult {
  const ApiResponseLoginResult({this.data, this.error, this.success});

  factory ApiResponseLoginResult.fromJson(Map<String, dynamic> json) =>
      _$ApiResponseLoginResultFromJson(json);

  static const toJsonFactory = _$ApiResponseLoginResultToJson;
  Map<String, dynamic> toJson() => _$ApiResponseLoginResultToJson(this);

  @JsonKey(name: 'data')
  final LoginResult? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponseLoginResultFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseLoginResult &&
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

extension $ApiResponseLoginResultExtension on ApiResponseLoginResult {
  ApiResponseLoginResult copyWith({
    LoginResult? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponseLoginResult(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseLoginResult copyWithWrapped({
    Wrapped<LoginResult?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponseLoginResult(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponseLong {
  const ApiResponseLong({this.data, this.error, this.success});

  factory ApiResponseLong.fromJson(Map<String, dynamic> json) =>
      _$ApiResponseLongFromJson(json);

  static const toJsonFactory = _$ApiResponseLongToJson;
  Map<String, dynamic> toJson() => _$ApiResponseLongToJson(this);

  @JsonKey(name: 'data')
  final int? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponseLongFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseLong &&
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

extension $ApiResponseLongExtension on ApiResponseLong {
  ApiResponseLong copyWith({int? data, ApiError? error, bool? success}) {
    return ApiResponseLong(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseLong copyWithWrapped({
    Wrapped<int?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponseLong(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponsePageResultGoalView {
  const ApiResponsePageResultGoalView({this.data, this.error, this.success});

  factory ApiResponsePageResultGoalView.fromJson(Map<String, dynamic> json) =>
      _$ApiResponsePageResultGoalViewFromJson(json);

  static const toJsonFactory = _$ApiResponsePageResultGoalViewToJson;
  Map<String, dynamic> toJson() => _$ApiResponsePageResultGoalViewToJson(this);

  @JsonKey(name: 'data')
  final PageResultGoalView? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponsePageResultGoalViewFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponsePageResultGoalView &&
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

extension $ApiResponsePageResultGoalViewExtension
    on ApiResponsePageResultGoalView {
  ApiResponsePageResultGoalView copyWith({
    PageResultGoalView? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponsePageResultGoalView(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponsePageResultGoalView copyWithWrapped({
    Wrapped<PageResultGoalView?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponsePageResultGoalView(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponsePageResultJournalView {
  const ApiResponsePageResultJournalView({this.data, this.error, this.success});

  factory ApiResponsePageResultJournalView.fromJson(
    Map<String, dynamic> json,
  ) => _$ApiResponsePageResultJournalViewFromJson(json);

  static const toJsonFactory = _$ApiResponsePageResultJournalViewToJson;
  Map<String, dynamic> toJson() =>
      _$ApiResponsePageResultJournalViewToJson(this);

  @JsonKey(name: 'data')
  final PageResultJournalView? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponsePageResultJournalViewFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponsePageResultJournalView &&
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

extension $ApiResponsePageResultJournalViewExtension
    on ApiResponsePageResultJournalView {
  ApiResponsePageResultJournalView copyWith({
    PageResultJournalView? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponsePageResultJournalView(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponsePageResultJournalView copyWithWrapped({
    Wrapped<PageResultJournalView?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponsePageResultJournalView(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponseReportView {
  const ApiResponseReportView({this.data, this.error, this.success});

  factory ApiResponseReportView.fromJson(Map<String, dynamic> json) =>
      _$ApiResponseReportViewFromJson(json);

  static const toJsonFactory = _$ApiResponseReportViewToJson;
  Map<String, dynamic> toJson() => _$ApiResponseReportViewToJson(this);

  @JsonKey(name: 'data')
  final ReportView? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponseReportViewFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseReportView &&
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

extension $ApiResponseReportViewExtension on ApiResponseReportView {
  ApiResponseReportView copyWith({
    ReportView? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponseReportView(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseReportView copyWithWrapped({
    Wrapped<ReportView?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponseReportView(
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
class CurrentUser {
  const CurrentUser({this.id, this.name, this.role});

  factory CurrentUser.fromJson(Map<String, dynamic> json) =>
      _$CurrentUserFromJson(json);

  static const toJsonFactory = _$CurrentUserToJson;
  Map<String, dynamic> toJson() => _$CurrentUserToJson(this);

  @JsonKey(name: 'id')
  final int? id;
  @JsonKey(name: 'name')
  final String? name;
  @JsonKey(
    name: 'role',
    toJson: currentUserRoleNullableToJson,
    fromJson: currentUserRoleNullableFromJson,
  )
  final enums.CurrentUserRole? role;
  static const fromJsonFactory = _$CurrentUserFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is CurrentUser &&
            (identical(other.id, id) ||
                const DeepCollectionEquality().equals(other.id, id)) &&
            (identical(other.name, name) ||
                const DeepCollectionEquality().equals(other.name, name)) &&
            (identical(other.role, role) ||
                const DeepCollectionEquality().equals(other.role, role)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(id) ^
      const DeepCollectionEquality().hash(name) ^
      const DeepCollectionEquality().hash(role) ^
      runtimeType.hashCode;
}

extension $CurrentUserExtension on CurrentUser {
  CurrentUser copyWith({int? id, String? name, enums.CurrentUserRole? role}) {
    return CurrentUser(
      id: id ?? this.id,
      name: name ?? this.name,
      role: role ?? this.role,
    );
  }

  CurrentUser copyWithWrapped({
    Wrapped<int?>? id,
    Wrapped<String?>? name,
    Wrapped<enums.CurrentUserRole?>? role,
  }) {
    return CurrentUser(
      id: (id != null ? id.value : this.id),
      name: (name != null ? name.value : this.name),
      role: (role != null ? role.value : this.role),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class GenerationResult {
  const GenerationResult({this.code, this.report, this.status, this.success});

  factory GenerationResult.fromJson(Map<String, dynamic> json) =>
      _$GenerationResultFromJson(json);

  static const toJsonFactory = _$GenerationResultToJson;
  Map<String, dynamic> toJson() => _$GenerationResultToJson(this);

  @JsonKey(name: 'code')
  final String? code;
  @JsonKey(name: 'report')
  final ReportView? report;
  @JsonKey(name: 'status')
  final int? status;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$GenerationResultFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is GenerationResult &&
            (identical(other.code, code) ||
                const DeepCollectionEquality().equals(other.code, code)) &&
            (identical(other.report, report) ||
                const DeepCollectionEquality().equals(other.report, report)) &&
            (identical(other.status, status) ||
                const DeepCollectionEquality().equals(other.status, status)) &&
            (identical(other.success, success) ||
                const DeepCollectionEquality().equals(other.success, success)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(code) ^
      const DeepCollectionEquality().hash(report) ^
      const DeepCollectionEquality().hash(status) ^
      const DeepCollectionEquality().hash(success) ^
      runtimeType.hashCode;
}

extension $GenerationResultExtension on GenerationResult {
  GenerationResult copyWith({
    String? code,
    ReportView? report,
    int? status,
    bool? success,
  }) {
    return GenerationResult(
      code: code ?? this.code,
      report: report ?? this.report,
      status: status ?? this.status,
      success: success ?? this.success,
    );
  }

  GenerationResult copyWithWrapped({
    Wrapped<String?>? code,
    Wrapped<ReportView?>? report,
    Wrapped<int?>? status,
    Wrapped<bool?>? success,
  }) {
    return GenerationResult(
      code: (code != null ? code.value : this.code),
      report: (report != null ? report.value : this.report),
      status: (status != null ? status.value : this.status),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class GoalHomeView {
  const GoalHomeView({this.goals, this.revision});

  factory GoalHomeView.fromJson(Map<String, dynamic> json) =>
      _$GoalHomeViewFromJson(json);

  static const toJsonFactory = _$GoalHomeViewToJson;
  Map<String, dynamic> toJson() => _$GoalHomeViewToJson(this);

  @JsonKey(name: 'goals', defaultValue: <GoalView>[])
  final List<GoalView>? goals;
  @JsonKey(name: 'revision')
  final int? revision;
  static const fromJsonFactory = _$GoalHomeViewFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is GoalHomeView &&
            (identical(other.goals, goals) ||
                const DeepCollectionEquality().equals(other.goals, goals)) &&
            (identical(other.revision, revision) ||
                const DeepCollectionEquality().equals(
                  other.revision,
                  revision,
                )));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(goals) ^
      const DeepCollectionEquality().hash(revision) ^
      runtimeType.hashCode;
}

extension $GoalHomeViewExtension on GoalHomeView {
  GoalHomeView copyWith({List<GoalView>? goals, int? revision}) {
    return GoalHomeView(
      goals: goals ?? this.goals,
      revision: revision ?? this.revision,
    );
  }

  GoalHomeView copyWithWrapped({
    Wrapped<List<GoalView>?>? goals,
    Wrapped<int?>? revision,
  }) {
    return GoalHomeView(
      goals: (goals != null ? goals.value : this.goals),
      revision: (revision != null ? revision.value : this.revision),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class GoalHomeWrite {
  const GoalHomeWrite({required this.goalIds, required this.revision});

  factory GoalHomeWrite.fromJson(Map<String, dynamic> json) =>
      _$GoalHomeWriteFromJson(json);

  static const toJsonFactory = _$GoalHomeWriteToJson;
  Map<String, dynamic> toJson() => _$GoalHomeWriteToJson(this);

  @JsonKey(name: 'goalIds', defaultValue: <int>[])
  final List<int> goalIds;
  @JsonKey(name: 'revision')
  final int revision;
  static const fromJsonFactory = _$GoalHomeWriteFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is GoalHomeWrite &&
            (identical(other.goalIds, goalIds) ||
                const DeepCollectionEquality().equals(
                  other.goalIds,
                  goalIds,
                )) &&
            (identical(other.revision, revision) ||
                const DeepCollectionEquality().equals(
                  other.revision,
                  revision,
                )));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(goalIds) ^
      const DeepCollectionEquality().hash(revision) ^
      runtimeType.hashCode;
}

extension $GoalHomeWriteExtension on GoalHomeWrite {
  GoalHomeWrite copyWith({List<int>? goalIds, int? revision}) {
    return GoalHomeWrite(
      goalIds: goalIds ?? this.goalIds,
      revision: revision ?? this.revision,
    );
  }

  GoalHomeWrite copyWithWrapped({
    Wrapped<List<int>>? goalIds,
    Wrapped<int>? revision,
  }) {
    return GoalHomeWrite(
      goalIds: (goalIds != null ? goalIds.value : this.goalIds),
      revision: (revision != null ? revision.value : this.revision),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class GoalView {
  const GoalView({
    this.content,
    this.creatorId,
    this.editedAt,
    this.id,
    this.state,
  });

  factory GoalView.fromJson(Map<String, dynamic> json) =>
      _$GoalViewFromJson(json);

  static const toJsonFactory = _$GoalViewToJson;
  Map<String, dynamic> toJson() => _$GoalViewToJson(this);

  @JsonKey(name: 'content')
  final String? content;
  @JsonKey(name: 'creatorId')
  final int? creatorId;
  @JsonKey(name: 'editedAt')
  final DateTime? editedAt;
  @JsonKey(name: 'id')
  final int? id;
  @JsonKey(
    name: 'state',
    toJson: goalViewStateNullableToJson,
    fromJson: goalViewStateNullableFromJson,
  )
  final enums.GoalViewState? state;
  static const fromJsonFactory = _$GoalViewFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is GoalView &&
            (identical(other.content, content) ||
                const DeepCollectionEquality().equals(
                  other.content,
                  content,
                )) &&
            (identical(other.creatorId, creatorId) ||
                const DeepCollectionEquality().equals(
                  other.creatorId,
                  creatorId,
                )) &&
            (identical(other.editedAt, editedAt) ||
                const DeepCollectionEquality().equals(
                  other.editedAt,
                  editedAt,
                )) &&
            (identical(other.id, id) ||
                const DeepCollectionEquality().equals(other.id, id)) &&
            (identical(other.state, state) ||
                const DeepCollectionEquality().equals(other.state, state)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(content) ^
      const DeepCollectionEquality().hash(creatorId) ^
      const DeepCollectionEquality().hash(editedAt) ^
      const DeepCollectionEquality().hash(id) ^
      const DeepCollectionEquality().hash(state) ^
      runtimeType.hashCode;
}

extension $GoalViewExtension on GoalView {
  GoalView copyWith({
    String? content,
    int? creatorId,
    DateTime? editedAt,
    int? id,
    enums.GoalViewState? state,
  }) {
    return GoalView(
      content: content ?? this.content,
      creatorId: creatorId ?? this.creatorId,
      editedAt: editedAt ?? this.editedAt,
      id: id ?? this.id,
      state: state ?? this.state,
    );
  }

  GoalView copyWithWrapped({
    Wrapped<String?>? content,
    Wrapped<int?>? creatorId,
    Wrapped<DateTime?>? editedAt,
    Wrapped<int?>? id,
    Wrapped<enums.GoalViewState?>? state,
  }) {
    return GoalView(
      content: (content != null ? content.value : this.content),
      creatorId: (creatorId != null ? creatorId.value : this.creatorId),
      editedAt: (editedAt != null ? editedAt.value : this.editedAt),
      id: (id != null ? id.value : this.id),
      state: (state != null ? state.value : this.state),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class GoalWrite {
  const GoalWrite({required this.content});

  factory GoalWrite.fromJson(Map<String, dynamic> json) =>
      _$GoalWriteFromJson(json);

  static const toJsonFactory = _$GoalWriteToJson;
  Map<String, dynamic> toJson() => _$GoalWriteToJson(this);

  @JsonKey(name: 'content')
  final String content;
  static const fromJsonFactory = _$GoalWriteFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is GoalWrite &&
            (identical(other.content, content) ||
                const DeepCollectionEquality().equals(other.content, content)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(content) ^ runtimeType.hashCode;
}

extension $GoalWriteExtension on GoalWrite {
  GoalWrite copyWith({String? content}) {
    return GoalWrite(content: content ?? this.content);
  }

  GoalWrite copyWithWrapped({Wrapped<String>? content}) {
    return GoalWrite(content: (content != null ? content.value : this.content));
  }
}

@JsonSerializable(explicitToJson: true)
class JournalDayCount {
  const JournalDayCount({this.count, this.date});

  factory JournalDayCount.fromJson(Map<String, dynamic> json) =>
      _$JournalDayCountFromJson(json);

  static const toJsonFactory = _$JournalDayCountToJson;
  Map<String, dynamic> toJson() => _$JournalDayCountToJson(this);

  @JsonKey(name: 'count')
  final int? count;
  @JsonKey(name: 'date', toJson: _dateToJson)
  final DateTime? date;
  static const fromJsonFactory = _$JournalDayCountFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is JournalDayCount &&
            (identical(other.count, count) ||
                const DeepCollectionEquality().equals(other.count, count)) &&
            (identical(other.date, date) ||
                const DeepCollectionEquality().equals(other.date, date)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(count) ^
      const DeepCollectionEquality().hash(date) ^
      runtimeType.hashCode;
}

extension $JournalDayCountExtension on JournalDayCount {
  JournalDayCount copyWith({int? count, DateTime? date}) {
    return JournalDayCount(count: count ?? this.count, date: date ?? this.date);
  }

  JournalDayCount copyWithWrapped({
    Wrapped<int?>? count,
    Wrapped<DateTime?>? date,
  }) {
    return JournalDayCount(
      count: (count != null ? count.value : this.count),
      date: (date != null ? date.value : this.date),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class JournalSaveResult {
  const JournalSaveResult({this.generation, this.journal, this.saved});

  factory JournalSaveResult.fromJson(Map<String, dynamic> json) =>
      _$JournalSaveResultFromJson(json);

  static const toJsonFactory = _$JournalSaveResultToJson;
  Map<String, dynamic> toJson() => _$JournalSaveResultToJson(this);

  @JsonKey(name: 'generation')
  final GenerationResult? generation;
  @JsonKey(name: 'journal')
  final JournalView? journal;
  @JsonKey(name: 'saved')
  final bool? saved;
  static const fromJsonFactory = _$JournalSaveResultFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is JournalSaveResult &&
            (identical(other.generation, generation) ||
                const DeepCollectionEquality().equals(
                  other.generation,
                  generation,
                )) &&
            (identical(other.journal, journal) ||
                const DeepCollectionEquality().equals(
                  other.journal,
                  journal,
                )) &&
            (identical(other.saved, saved) ||
                const DeepCollectionEquality().equals(other.saved, saved)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(generation) ^
      const DeepCollectionEquality().hash(journal) ^
      const DeepCollectionEquality().hash(saved) ^
      runtimeType.hashCode;
}

extension $JournalSaveResultExtension on JournalSaveResult {
  JournalSaveResult copyWith({
    GenerationResult? generation,
    JournalView? journal,
    bool? saved,
  }) {
    return JournalSaveResult(
      generation: generation ?? this.generation,
      journal: journal ?? this.journal,
      saved: saved ?? this.saved,
    );
  }

  JournalSaveResult copyWithWrapped({
    Wrapped<GenerationResult?>? generation,
    Wrapped<JournalView?>? journal,
    Wrapped<bool?>? saved,
  }) {
    return JournalSaveResult(
      generation: (generation != null ? generation.value : this.generation),
      journal: (journal != null ? journal.value : this.journal),
      saved: (saved != null ? saved.value : this.saved),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class JournalView {
  const JournalView({this.content, this.creatorId, this.date, this.id});

  factory JournalView.fromJson(Map<String, dynamic> json) =>
      _$JournalViewFromJson(json);

  static const toJsonFactory = _$JournalViewToJson;
  Map<String, dynamic> toJson() => _$JournalViewToJson(this);

  @JsonKey(name: 'content')
  final String? content;
  @JsonKey(name: 'creatorId')
  final int? creatorId;
  @JsonKey(name: 'date', toJson: _dateToJson)
  final DateTime? date;
  @JsonKey(name: 'id')
  final int? id;
  static const fromJsonFactory = _$JournalViewFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is JournalView &&
            (identical(other.content, content) ||
                const DeepCollectionEquality().equals(
                  other.content,
                  content,
                )) &&
            (identical(other.creatorId, creatorId) ||
                const DeepCollectionEquality().equals(
                  other.creatorId,
                  creatorId,
                )) &&
            (identical(other.date, date) ||
                const DeepCollectionEquality().equals(other.date, date)) &&
            (identical(other.id, id) ||
                const DeepCollectionEquality().equals(other.id, id)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(content) ^
      const DeepCollectionEquality().hash(creatorId) ^
      const DeepCollectionEquality().hash(date) ^
      const DeepCollectionEquality().hash(id) ^
      runtimeType.hashCode;
}

extension $JournalViewExtension on JournalView {
  JournalView copyWith({
    String? content,
    int? creatorId,
    DateTime? date,
    int? id,
  }) {
    return JournalView(
      content: content ?? this.content,
      creatorId: creatorId ?? this.creatorId,
      date: date ?? this.date,
      id: id ?? this.id,
    );
  }

  JournalView copyWithWrapped({
    Wrapped<String?>? content,
    Wrapped<int?>? creatorId,
    Wrapped<DateTime?>? date,
    Wrapped<int?>? id,
  }) {
    return JournalView(
      content: (content != null ? content.value : this.content),
      creatorId: (creatorId != null ? creatorId.value : this.creatorId),
      date: (date != null ? date.value : this.date),
      id: (id != null ? id.value : this.id),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class JournalWrite {
  const JournalWrite({
    required this.content,
    required this.creatorId,
    required this.date,
  });

  factory JournalWrite.fromJson(Map<String, dynamic> json) =>
      _$JournalWriteFromJson(json);

  static const toJsonFactory = _$JournalWriteToJson;
  Map<String, dynamic> toJson() => _$JournalWriteToJson(this);

  @JsonKey(name: 'content')
  final String content;
  @JsonKey(name: 'creatorId')
  final int creatorId;
  @JsonKey(name: 'date', toJson: _dateToJson)
  final DateTime date;
  static const fromJsonFactory = _$JournalWriteFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is JournalWrite &&
            (identical(other.content, content) ||
                const DeepCollectionEquality().equals(
                  other.content,
                  content,
                )) &&
            (identical(other.creatorId, creatorId) ||
                const DeepCollectionEquality().equals(
                  other.creatorId,
                  creatorId,
                )) &&
            (identical(other.date, date) ||
                const DeepCollectionEquality().equals(other.date, date)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(content) ^
      const DeepCollectionEquality().hash(creatorId) ^
      const DeepCollectionEquality().hash(date) ^
      runtimeType.hashCode;
}

extension $JournalWriteExtension on JournalWrite {
  JournalWrite copyWith({String? content, int? creatorId, DateTime? date}) {
    return JournalWrite(
      content: content ?? this.content,
      creatorId: creatorId ?? this.creatorId,
      date: date ?? this.date,
    );
  }

  JournalWrite copyWithWrapped({
    Wrapped<String>? content,
    Wrapped<int>? creatorId,
    Wrapped<DateTime>? date,
  }) {
    return JournalWrite(
      content: (content != null ? content.value : this.content),
      creatorId: (creatorId != null ? creatorId.value : this.creatorId),
      date: (date != null ? date.value : this.date),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class LoginRequest {
  const LoginRequest({required this.password, required this.userId});

  factory LoginRequest.fromJson(Map<String, dynamic> json) =>
      _$LoginRequestFromJson(json);

  static const toJsonFactory = _$LoginRequestToJson;
  Map<String, dynamic> toJson() => _$LoginRequestToJson(this);

  @JsonKey(name: 'password', defaultValue: <String>[])
  final List<String> password;
  @JsonKey(name: 'userId')
  final int userId;
  static const fromJsonFactory = _$LoginRequestFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is LoginRequest &&
            (identical(other.password, password) ||
                const DeepCollectionEquality().equals(
                  other.password,
                  password,
                )) &&
            (identical(other.userId, userId) ||
                const DeepCollectionEquality().equals(other.userId, userId)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(password) ^
      const DeepCollectionEquality().hash(userId) ^
      runtimeType.hashCode;
}

extension $LoginRequestExtension on LoginRequest {
  LoginRequest copyWith({List<String>? password, int? userId}) {
    return LoginRequest(
      password: password ?? this.password,
      userId: userId ?? this.userId,
    );
  }

  LoginRequest copyWithWrapped({
    Wrapped<List<String>>? password,
    Wrapped<int>? userId,
  }) {
    return LoginRequest(
      password: (password != null ? password.value : this.password),
      userId: (userId != null ? userId.value : this.userId),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class LoginResult {
  const LoginResult({this.expiresAt, this.role, this.token, this.userId});

  factory LoginResult.fromJson(Map<String, dynamic> json) =>
      _$LoginResultFromJson(json);

  static const toJsonFactory = _$LoginResultToJson;
  Map<String, dynamic> toJson() => _$LoginResultToJson(this);

  @JsonKey(name: 'expiresAt')
  final DateTime? expiresAt;
  @JsonKey(
    name: 'role',
    toJson: loginResultRoleNullableToJson,
    fromJson: loginResultRoleNullableFromJson,
  )
  final enums.LoginResultRole? role;
  @JsonKey(name: 'token')
  final String? token;
  @JsonKey(name: 'userId')
  final int? userId;
  static const fromJsonFactory = _$LoginResultFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is LoginResult &&
            (identical(other.expiresAt, expiresAt) ||
                const DeepCollectionEquality().equals(
                  other.expiresAt,
                  expiresAt,
                )) &&
            (identical(other.role, role) ||
                const DeepCollectionEquality().equals(other.role, role)) &&
            (identical(other.token, token) ||
                const DeepCollectionEquality().equals(other.token, token)) &&
            (identical(other.userId, userId) ||
                const DeepCollectionEquality().equals(other.userId, userId)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(expiresAt) ^
      const DeepCollectionEquality().hash(role) ^
      const DeepCollectionEquality().hash(token) ^
      const DeepCollectionEquality().hash(userId) ^
      runtimeType.hashCode;
}

extension $LoginResultExtension on LoginResult {
  LoginResult copyWith({
    DateTime? expiresAt,
    enums.LoginResultRole? role,
    String? token,
    int? userId,
  }) {
    return LoginResult(
      expiresAt: expiresAt ?? this.expiresAt,
      role: role ?? this.role,
      token: token ?? this.token,
      userId: userId ?? this.userId,
    );
  }

  LoginResult copyWithWrapped({
    Wrapped<DateTime?>? expiresAt,
    Wrapped<enums.LoginResultRole?>? role,
    Wrapped<String?>? token,
    Wrapped<int?>? userId,
  }) {
    return LoginResult(
      expiresAt: (expiresAt != null ? expiresAt.value : this.expiresAt),
      role: (role != null ? role.value : this.role),
      token: (token != null ? token.value : this.token),
      userId: (userId != null ? userId.value : this.userId),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class PageResultGoalView {
  const PageResultGoalView({
    this.items,
    this.last,
    this.page,
    this.size,
    this.total,
  });

  factory PageResultGoalView.fromJson(Map<String, dynamic> json) =>
      _$PageResultGoalViewFromJson(json);

  static const toJsonFactory = _$PageResultGoalViewToJson;
  Map<String, dynamic> toJson() => _$PageResultGoalViewToJson(this);

  @JsonKey(name: 'items', defaultValue: <GoalView>[])
  final List<GoalView>? items;
  @JsonKey(name: 'last')
  final bool? last;
  @JsonKey(name: 'page')
  final int? page;
  @JsonKey(name: 'size')
  final int? size;
  @JsonKey(name: 'total')
  final int? total;
  static const fromJsonFactory = _$PageResultGoalViewFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is PageResultGoalView &&
            (identical(other.items, items) ||
                const DeepCollectionEquality().equals(other.items, items)) &&
            (identical(other.last, last) ||
                const DeepCollectionEquality().equals(other.last, last)) &&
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
      const DeepCollectionEquality().hash(items) ^
      const DeepCollectionEquality().hash(last) ^
      const DeepCollectionEquality().hash(page) ^
      const DeepCollectionEquality().hash(size) ^
      const DeepCollectionEquality().hash(total) ^
      runtimeType.hashCode;
}

extension $PageResultGoalViewExtension on PageResultGoalView {
  PageResultGoalView copyWith({
    List<GoalView>? items,
    bool? last,
    int? page,
    int? size,
    int? total,
  }) {
    return PageResultGoalView(
      items: items ?? this.items,
      last: last ?? this.last,
      page: page ?? this.page,
      size: size ?? this.size,
      total: total ?? this.total,
    );
  }

  PageResultGoalView copyWithWrapped({
    Wrapped<List<GoalView>?>? items,
    Wrapped<bool?>? last,
    Wrapped<int?>? page,
    Wrapped<int?>? size,
    Wrapped<int?>? total,
  }) {
    return PageResultGoalView(
      items: (items != null ? items.value : this.items),
      last: (last != null ? last.value : this.last),
      page: (page != null ? page.value : this.page),
      size: (size != null ? size.value : this.size),
      total: (total != null ? total.value : this.total),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class PageResultJournalView {
  const PageResultJournalView({
    this.items,
    this.last,
    this.page,
    this.size,
    this.total,
  });

  factory PageResultJournalView.fromJson(Map<String, dynamic> json) =>
      _$PageResultJournalViewFromJson(json);

  static const toJsonFactory = _$PageResultJournalViewToJson;
  Map<String, dynamic> toJson() => _$PageResultJournalViewToJson(this);

  @JsonKey(name: 'items', defaultValue: <JournalView>[])
  final List<JournalView>? items;
  @JsonKey(name: 'last')
  final bool? last;
  @JsonKey(name: 'page')
  final int? page;
  @JsonKey(name: 'size')
  final int? size;
  @JsonKey(name: 'total')
  final int? total;
  static const fromJsonFactory = _$PageResultJournalViewFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is PageResultJournalView &&
            (identical(other.items, items) ||
                const DeepCollectionEquality().equals(other.items, items)) &&
            (identical(other.last, last) ||
                const DeepCollectionEquality().equals(other.last, last)) &&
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
      const DeepCollectionEquality().hash(items) ^
      const DeepCollectionEquality().hash(last) ^
      const DeepCollectionEquality().hash(page) ^
      const DeepCollectionEquality().hash(size) ^
      const DeepCollectionEquality().hash(total) ^
      runtimeType.hashCode;
}

extension $PageResultJournalViewExtension on PageResultJournalView {
  PageResultJournalView copyWith({
    List<JournalView>? items,
    bool? last,
    int? page,
    int? size,
    int? total,
  }) {
    return PageResultJournalView(
      items: items ?? this.items,
      last: last ?? this.last,
      page: page ?? this.page,
      size: size ?? this.size,
      total: total ?? this.total,
    );
  }

  PageResultJournalView copyWithWrapped({
    Wrapped<List<JournalView>?>? items,
    Wrapped<bool?>? last,
    Wrapped<int?>? page,
    Wrapped<int?>? size,
    Wrapped<int?>? total,
  }) {
    return PageResultJournalView(
      items: (items != null ? items.value : this.items),
      last: (last != null ? last.value : this.last),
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
class ReportView {
  const ReportView({
    this.content,
    this.date,
    this.holderId,
    this.id,
    this.latestGenerationCode,
    this.present,
  });

  factory ReportView.fromJson(Map<String, dynamic> json) =>
      _$ReportViewFromJson(json);

  static const toJsonFactory = _$ReportViewToJson;
  Map<String, dynamic> toJson() => _$ReportViewToJson(this);

  @JsonKey(name: 'content')
  final ReportContent? content;
  @JsonKey(name: 'date', toJson: _dateToJson)
  final DateTime? date;
  @JsonKey(name: 'holderId')
  final int? holderId;
  @JsonKey(name: 'id')
  final int? id;
  @JsonKey(name: 'latestGenerationCode')
  final String? latestGenerationCode;
  @JsonKey(name: 'present')
  final bool? present;
  static const fromJsonFactory = _$ReportViewFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ReportView &&
            (identical(other.content, content) ||
                const DeepCollectionEquality().equals(
                  other.content,
                  content,
                )) &&
            (identical(other.date, date) ||
                const DeepCollectionEquality().equals(other.date, date)) &&
            (identical(other.holderId, holderId) ||
                const DeepCollectionEquality().equals(
                  other.holderId,
                  holderId,
                )) &&
            (identical(other.id, id) ||
                const DeepCollectionEquality().equals(other.id, id)) &&
            (identical(other.latestGenerationCode, latestGenerationCode) ||
                const DeepCollectionEquality().equals(
                  other.latestGenerationCode,
                  latestGenerationCode,
                )) &&
            (identical(other.present, present) ||
                const DeepCollectionEquality().equals(other.present, present)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(content) ^
      const DeepCollectionEquality().hash(date) ^
      const DeepCollectionEquality().hash(holderId) ^
      const DeepCollectionEquality().hash(id) ^
      const DeepCollectionEquality().hash(latestGenerationCode) ^
      const DeepCollectionEquality().hash(present) ^
      runtimeType.hashCode;
}

extension $ReportViewExtension on ReportView {
  ReportView copyWith({
    ReportContent? content,
    DateTime? date,
    int? holderId,
    int? id,
    String? latestGenerationCode,
    bool? present,
  }) {
    return ReportView(
      content: content ?? this.content,
      date: date ?? this.date,
      holderId: holderId ?? this.holderId,
      id: id ?? this.id,
      latestGenerationCode: latestGenerationCode ?? this.latestGenerationCode,
      present: present ?? this.present,
    );
  }

  ReportView copyWithWrapped({
    Wrapped<ReportContent?>? content,
    Wrapped<DateTime?>? date,
    Wrapped<int?>? holderId,
    Wrapped<int?>? id,
    Wrapped<String?>? latestGenerationCode,
    Wrapped<bool?>? present,
  }) {
    return ReportView(
      content: (content != null ? content.value : this.content),
      date: (date != null ? date.value : this.date),
      holderId: (holderId != null ? holderId.value : this.holderId),
      id: (id != null ? id.value : this.id),
      latestGenerationCode: (latestGenerationCode != null
          ? latestGenerationCode.value
          : this.latestGenerationCode),
      present: (present != null ? present.value : this.present),
    );
  }
}

String? currentUserRoleNullableToJson(enums.CurrentUserRole? currentUserRole) {
  return currentUserRole?.value;
}

String? currentUserRoleToJson(enums.CurrentUserRole currentUserRole) {
  return currentUserRole.value;
}

enums.CurrentUserRole currentUserRoleFromJson(
  Object? currentUserRole, [
  enums.CurrentUserRole? defaultValue,
]) {
  return enums.CurrentUserRole.values.firstWhereOrNull(
        (e) => e.value == currentUserRole,
      ) ??
      defaultValue ??
      enums.CurrentUserRole.swaggerGeneratedUnknown;
}

enums.CurrentUserRole? currentUserRoleNullableFromJson(
  Object? currentUserRole, [
  enums.CurrentUserRole? defaultValue,
]) {
  if (currentUserRole == null) {
    return null;
  }
  return enums.CurrentUserRole.values.firstWhereOrNull(
        (e) => e.value == currentUserRole,
      ) ??
      defaultValue;
}

String currentUserRoleExplodedListToJson(
  List<enums.CurrentUserRole>? currentUserRole,
) {
  return currentUserRole?.map((e) => e.value!).join(',') ?? '';
}

List<String> currentUserRoleListToJson(
  List<enums.CurrentUserRole>? currentUserRole,
) {
  if (currentUserRole == null) {
    return [];
  }

  return currentUserRole.map((e) => e.value!).toList();
}

List<enums.CurrentUserRole> currentUserRoleListFromJson(
  List? currentUserRole, [
  List<enums.CurrentUserRole>? defaultValue,
]) {
  if (currentUserRole == null) {
    return defaultValue ?? [];
  }

  return currentUserRole
      .map((e) => currentUserRoleFromJson(e.toString()))
      .toList();
}

List<enums.CurrentUserRole>? currentUserRoleNullableListFromJson(
  List? currentUserRole, [
  List<enums.CurrentUserRole>? defaultValue,
]) {
  if (currentUserRole == null) {
    return defaultValue;
  }

  return currentUserRole
      .map((e) => currentUserRoleFromJson(e.toString()))
      .toList();
}

String? goalViewStateNullableToJson(enums.GoalViewState? goalViewState) {
  return goalViewState?.value;
}

String? goalViewStateToJson(enums.GoalViewState goalViewState) {
  return goalViewState.value;
}

enums.GoalViewState goalViewStateFromJson(
  Object? goalViewState, [
  enums.GoalViewState? defaultValue,
]) {
  return enums.GoalViewState.values.firstWhereOrNull(
        (e) => e.value == goalViewState,
      ) ??
      defaultValue ??
      enums.GoalViewState.swaggerGeneratedUnknown;
}

enums.GoalViewState? goalViewStateNullableFromJson(
  Object? goalViewState, [
  enums.GoalViewState? defaultValue,
]) {
  if (goalViewState == null) {
    return null;
  }
  return enums.GoalViewState.values.firstWhereOrNull(
        (e) => e.value == goalViewState,
      ) ??
      defaultValue;
}

String goalViewStateExplodedListToJson(
  List<enums.GoalViewState>? goalViewState,
) {
  return goalViewState?.map((e) => e.value!).join(',') ?? '';
}

List<String> goalViewStateListToJson(List<enums.GoalViewState>? goalViewState) {
  if (goalViewState == null) {
    return [];
  }

  return goalViewState.map((e) => e.value!).toList();
}

List<enums.GoalViewState> goalViewStateListFromJson(
  List? goalViewState, [
  List<enums.GoalViewState>? defaultValue,
]) {
  if (goalViewState == null) {
    return defaultValue ?? [];
  }

  return goalViewState.map((e) => goalViewStateFromJson(e.toString())).toList();
}

List<enums.GoalViewState>? goalViewStateNullableListFromJson(
  List? goalViewState, [
  List<enums.GoalViewState>? defaultValue,
]) {
  if (goalViewState == null) {
    return defaultValue;
  }

  return goalViewState.map((e) => goalViewStateFromJson(e.toString())).toList();
}

String? loginResultRoleNullableToJson(enums.LoginResultRole? loginResultRole) {
  return loginResultRole?.value;
}

String? loginResultRoleToJson(enums.LoginResultRole loginResultRole) {
  return loginResultRole.value;
}

enums.LoginResultRole loginResultRoleFromJson(
  Object? loginResultRole, [
  enums.LoginResultRole? defaultValue,
]) {
  return enums.LoginResultRole.values.firstWhereOrNull(
        (e) => e.value == loginResultRole,
      ) ??
      defaultValue ??
      enums.LoginResultRole.swaggerGeneratedUnknown;
}

enums.LoginResultRole? loginResultRoleNullableFromJson(
  Object? loginResultRole, [
  enums.LoginResultRole? defaultValue,
]) {
  if (loginResultRole == null) {
    return null;
  }
  return enums.LoginResultRole.values.firstWhereOrNull(
        (e) => e.value == loginResultRole,
      ) ??
      defaultValue;
}

String loginResultRoleExplodedListToJson(
  List<enums.LoginResultRole>? loginResultRole,
) {
  return loginResultRole?.map((e) => e.value!).join(',') ?? '';
}

List<String> loginResultRoleListToJson(
  List<enums.LoginResultRole>? loginResultRole,
) {
  if (loginResultRole == null) {
    return [];
  }

  return loginResultRole.map((e) => e.value!).toList();
}

List<enums.LoginResultRole> loginResultRoleListFromJson(
  List? loginResultRole, [
  List<enums.LoginResultRole>? defaultValue,
]) {
  if (loginResultRole == null) {
    return defaultValue ?? [];
  }

  return loginResultRole
      .map((e) => loginResultRoleFromJson(e.toString()))
      .toList();
}

List<enums.LoginResultRole>? loginResultRoleNullableListFromJson(
  List? loginResultRole, [
  List<enums.LoginResultRole>? defaultValue,
]) {
  if (loginResultRole == null) {
    return defaultValue;
  }

  return loginResultRole
      .map((e) => loginResultRoleFromJson(e.toString()))
      .toList();
}

String? apiGoalsGetStateNullableToJson(
  enums.ApiGoalsGetState? apiGoalsGetState,
) {
  return apiGoalsGetState?.value;
}

String? apiGoalsGetStateToJson(enums.ApiGoalsGetState apiGoalsGetState) {
  return apiGoalsGetState.value;
}

enums.ApiGoalsGetState apiGoalsGetStateFromJson(
  Object? apiGoalsGetState, [
  enums.ApiGoalsGetState? defaultValue,
]) {
  return enums.ApiGoalsGetState.values.firstWhereOrNull(
        (e) => e.value == apiGoalsGetState,
      ) ??
      defaultValue ??
      enums.ApiGoalsGetState.swaggerGeneratedUnknown;
}

enums.ApiGoalsGetState? apiGoalsGetStateNullableFromJson(
  Object? apiGoalsGetState, [
  enums.ApiGoalsGetState? defaultValue,
]) {
  if (apiGoalsGetState == null) {
    return null;
  }
  return enums.ApiGoalsGetState.values.firstWhereOrNull(
        (e) => e.value == apiGoalsGetState,
      ) ??
      defaultValue;
}

String apiGoalsGetStateExplodedListToJson(
  List<enums.ApiGoalsGetState>? apiGoalsGetState,
) {
  return apiGoalsGetState?.map((e) => e.value!).join(',') ?? '';
}

List<String> apiGoalsGetStateListToJson(
  List<enums.ApiGoalsGetState>? apiGoalsGetState,
) {
  if (apiGoalsGetState == null) {
    return [];
  }

  return apiGoalsGetState.map((e) => e.value!).toList();
}

List<enums.ApiGoalsGetState> apiGoalsGetStateListFromJson(
  List? apiGoalsGetState, [
  List<enums.ApiGoalsGetState>? defaultValue,
]) {
  if (apiGoalsGetState == null) {
    return defaultValue ?? [];
  }

  return apiGoalsGetState
      .map((e) => apiGoalsGetStateFromJson(e.toString()))
      .toList();
}

List<enums.ApiGoalsGetState>? apiGoalsGetStateNullableListFromJson(
  List? apiGoalsGetState, [
  List<enums.ApiGoalsGetState>? defaultValue,
]) {
  if (apiGoalsGetState == null) {
    return defaultValue;
  }

  return apiGoalsGetState
      .map((e) => apiGoalsGetStateFromJson(e.toString()))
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
