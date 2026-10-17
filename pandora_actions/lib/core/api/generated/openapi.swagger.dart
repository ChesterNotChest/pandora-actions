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

  ///分页读取部门集合
  ///@param name
  ///@param page
  ///@param size
  Future<chopper.Response<ApiResponsePageResultDepartmentSummary>>
  apiDepartmentsGet({String? name, int? page, int? size}) {
    generatedMapping.putIfAbsent(
      ApiResponsePageResultDepartmentSummary,
      () => ApiResponsePageResultDepartmentSummary.fromJsonFactory,
    );

    return _apiDepartmentsGet(name: name, page: page, size: size);
  }

  ///分页读取部门集合
  ///@param name
  ///@param page
  ///@param size
  @GET(path: '/api/departments')
  Future<chopper.Response<ApiResponsePageResultDepartmentSummary>>
  _apiDepartmentsGet({
    @Query('name') String? name,
    @Query('page') int? page,
    @Query('size') int? size,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '分页读取部门集合',
      operationId: 'list_1',
      consumes: [],
      produces: [],
      security: [],
      tags: ["部门"],
      deprecated: false,
    ),
  });

  ///创建部门
  Future<chopper.Response<ApiResponseDepartmentDetail>> apiDepartmentsPost({
    required CreateDepartmentRequest? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseDepartmentDetail,
      () => ApiResponseDepartmentDetail.fromJsonFactory,
    );

    return _apiDepartmentsPost(body: body);
  }

  ///创建部门
  @POST(path: '/api/departments', optionalBody: true)
  Future<chopper.Response<ApiResponseDepartmentDetail>> _apiDepartmentsPost({
    @Body() required CreateDepartmentRequest? body,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '创建部门',
      operationId: 'create_1',
      consumes: [],
      produces: [],
      security: [],
      tags: ["部门"],
      deprecated: false,
    ),
  });

  ///读取部门数
  Future<chopper.Response<ApiResponseCountResult>> apiDepartmentsCountGet() {
    generatedMapping.putIfAbsent(
      ApiResponseCountResult,
      () => ApiResponseCountResult.fromJsonFactory,
    );

    return _apiDepartmentsCountGet();
  }

  ///读取部门数
  @GET(path: '/api/departments/count')
  Future<chopper.Response<ApiResponseCountResult>> _apiDepartmentsCountGet({
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '读取部门数',
      operationId: 'count_1',
      consumes: [],
      produces: [],
      security: [],
      tags: ["部门"],
      deprecated: false,
    ),
  });

  ///逻辑删除部门
  ///@param deptId
  Future<chopper.Response<ApiResponseVoid>> apiDepartmentsDeptIdDelete({
    required int? deptId,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseVoid,
      () => ApiResponseVoid.fromJsonFactory,
    );

    return _apiDepartmentsDeptIdDelete(deptId: deptId);
  }

  ///逻辑删除部门
  ///@param deptId
  @DELETE(path: '/api/departments/{deptId}')
  Future<chopper.Response<ApiResponseVoid>> _apiDepartmentsDeptIdDelete({
    @Path('deptId') required int? deptId,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '逻辑删除部门',
      operationId: 'delete_1',
      consumes: [],
      produces: [],
      security: [],
      tags: ["部门"],
      deprecated: false,
    ),
  });

  ///读取单个部门详情
  ///@param deptId
  Future<chopper.Response<ApiResponseDepartmentDetail>>
  apiDepartmentsDeptIdGet({required int? deptId}) {
    generatedMapping.putIfAbsent(
      ApiResponseDepartmentDetail,
      () => ApiResponseDepartmentDetail.fromJsonFactory,
    );

    return _apiDepartmentsDeptIdGet(deptId: deptId);
  }

  ///读取单个部门详情
  ///@param deptId
  @GET(path: '/api/departments/{deptId}')
  Future<chopper.Response<ApiResponseDepartmentDetail>>
  _apiDepartmentsDeptIdGet({
    @Path('deptId') required int? deptId,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '读取单个部门详情',
      operationId: 'detail_1',
      consumes: [],
      produces: [],
      security: [],
      tags: ["部门"],
      deprecated: false,
    ),
  });

  ///修改部门
  ///@param deptId
  Future<chopper.Response<ApiResponseDepartmentDetail>>
  apiDepartmentsDeptIdPut({
    required int? deptId,
    required UpdateDepartmentRequest? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseDepartmentDetail,
      () => ApiResponseDepartmentDetail.fromJsonFactory,
    );

    return _apiDepartmentsDeptIdPut(deptId: deptId, body: body);
  }

  ///修改部门
  ///@param deptId
  @PUT(path: '/api/departments/{deptId}', optionalBody: true)
  Future<chopper.Response<ApiResponseDepartmentDetail>>
  _apiDepartmentsDeptIdPut({
    @Path('deptId') required int? deptId,
    @Body() required UpdateDepartmentRequest? body,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '修改部门',
      operationId: 'update_1',
      consumes: [],
      produces: [],
      security: [],
      tags: ["部门"],
      deprecated: false,
    ),
  });

  ///分页读取团队集合
  ///@param name
  ///@param page
  ///@param size
  Future<chopper.Response<ApiResponsePageResultTeamSummary>> apiTeamsGet({
    String? name,
    int? page,
    int? size,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponsePageResultTeamSummary,
      () => ApiResponsePageResultTeamSummary.fromJsonFactory,
    );

    return _apiTeamsGet(name: name, page: page, size: size);
  }

  ///分页读取团队集合
  ///@param name
  ///@param page
  ///@param size
  @GET(path: '/api/teams')
  Future<chopper.Response<ApiResponsePageResultTeamSummary>> _apiTeamsGet({
    @Query('name') String? name,
    @Query('page') int? page,
    @Query('size') int? size,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '分页读取团队集合',
      operationId: 'list',
      consumes: [],
      produces: [],
      security: [],
      tags: ["团队"],
      deprecated: false,
    ),
  });

  ///创建团队
  Future<chopper.Response<ApiResponseTeamDetail>> apiTeamsPost({
    required CreateTeamRequest? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseTeamDetail,
      () => ApiResponseTeamDetail.fromJsonFactory,
    );

    return _apiTeamsPost(body: body);
  }

  ///创建团队
  @POST(path: '/api/teams', optionalBody: true)
  Future<chopper.Response<ApiResponseTeamDetail>> _apiTeamsPost({
    @Body() required CreateTeamRequest? body,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '创建团队',
      operationId: 'create',
      consumes: [],
      produces: [],
      security: [],
      tags: ["团队"],
      deprecated: false,
    ),
  });

  ///读取团队数
  Future<chopper.Response<ApiResponseCountResult>> apiTeamsCountGet() {
    generatedMapping.putIfAbsent(
      ApiResponseCountResult,
      () => ApiResponseCountResult.fromJsonFactory,
    );

    return _apiTeamsCountGet();
  }

  ///读取团队数
  @GET(path: '/api/teams/count')
  Future<chopper.Response<ApiResponseCountResult>> _apiTeamsCountGet({
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '读取团队数',
      operationId: 'count',
      consumes: [],
      produces: [],
      security: [],
      tags: ["团队"],
      deprecated: false,
    ),
  });

  ///逻辑删除团队
  ///@param teamId
  Future<chopper.Response<ApiResponseVoid>> apiTeamsTeamIdDelete({
    required int? teamId,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseVoid,
      () => ApiResponseVoid.fromJsonFactory,
    );

    return _apiTeamsTeamIdDelete(teamId: teamId);
  }

  ///逻辑删除团队
  ///@param teamId
  @DELETE(path: '/api/teams/{teamId}')
  Future<chopper.Response<ApiResponseVoid>> _apiTeamsTeamIdDelete({
    @Path('teamId') required int? teamId,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '逻辑删除团队',
      operationId: 'delete',
      consumes: [],
      produces: [],
      security: [],
      tags: ["团队"],
      deprecated: false,
    ),
  });

  ///读取单个团队详情
  ///@param teamId
  Future<chopper.Response<ApiResponseTeamDetail>> apiTeamsTeamIdGet({
    required int? teamId,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseTeamDetail,
      () => ApiResponseTeamDetail.fromJsonFactory,
    );

    return _apiTeamsTeamIdGet(teamId: teamId);
  }

  ///读取单个团队详情
  ///@param teamId
  @GET(path: '/api/teams/{teamId}')
  Future<chopper.Response<ApiResponseTeamDetail>> _apiTeamsTeamIdGet({
    @Path('teamId') required int? teamId,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '读取单个团队详情',
      operationId: 'detail',
      consumes: [],
      produces: [],
      security: [],
      tags: ["团队"],
      deprecated: false,
    ),
  });

  ///修改团队
  ///@param teamId
  Future<chopper.Response<ApiResponseTeamDetail>> apiTeamsTeamIdPut({
    required int? teamId,
    required UpdateTeamRequest? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseTeamDetail,
      () => ApiResponseTeamDetail.fromJsonFactory,
    );

    return _apiTeamsTeamIdPut(teamId: teamId, body: body);
  }

  ///修改团队
  ///@param teamId
  @PUT(path: '/api/teams/{teamId}', optionalBody: true)
  Future<chopper.Response<ApiResponseTeamDetail>> _apiTeamsTeamIdPut({
    @Path('teamId') required int? teamId,
    @Body() required UpdateTeamRequest? body,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '修改团队',
      operationId: 'update',
      consumes: [],
      produces: [],
      security: [],
      tags: ["团队"],
      deprecated: false,
    ),
  });

  ///移除用户—部门关系
  ///@param userId
  ///@param deptId
  Future<chopper.Response<ApiResponseVoid>> apiUserDepartmentsDelete({
    int? userId,
    int? deptId,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseVoid,
      () => ApiResponseVoid.fromJsonFactory,
    );

    return _apiUserDepartmentsDelete(userId: userId, deptId: deptId);
  }

  ///移除用户—部门关系
  ///@param userId
  ///@param deptId
  @DELETE(path: '/api/user-departments')
  Future<chopper.Response<ApiResponseVoid>> _apiUserDepartmentsDelete({
    @Query('userId') int? userId,
    @Query('deptId') int? deptId,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '移除用户—部门关系',
      operationId: 'remove',
      consumes: [],
      produces: [],
      security: [],
      tags: ["用户—部门关系"],
      deprecated: false,
    ),
  });

  ///按任一端读取用户—部门关系集合
  ///@param userId
  ///@param deptId
  Future<chopper.Response<ApiResponseListUserDepartmentEntry>>
  apiUserDepartmentsGet({int? userId, int? deptId}) {
    generatedMapping.putIfAbsent(
      ApiResponseListUserDepartmentEntry,
      () => ApiResponseListUserDepartmentEntry.fromJsonFactory,
    );

    return _apiUserDepartmentsGet(userId: userId, deptId: deptId);
  }

  ///按任一端读取用户—部门关系集合
  ///@param userId
  ///@param deptId
  @GET(path: '/api/user-departments')
  Future<chopper.Response<ApiResponseListUserDepartmentEntry>>
  _apiUserDepartmentsGet({
    @Query('userId') int? userId,
    @Query('deptId') int? deptId,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '按任一端读取用户—部门关系集合',
      operationId: 'read',
      consumes: [],
      produces: [],
      security: [],
      tags: ["用户—部门关系"],
      deprecated: false,
    ),
  });

  ///新增用户—部门关系
  Future<chopper.Response<ApiResponseUserDepartmentEntry>>
  apiUserDepartmentsPost({required CreateUserDepartmentRequest? body}) {
    generatedMapping.putIfAbsent(
      ApiResponseUserDepartmentEntry,
      () => ApiResponseUserDepartmentEntry.fromJsonFactory,
    );

    return _apiUserDepartmentsPost(body: body);
  }

  ///新增用户—部门关系
  @POST(path: '/api/user-departments', optionalBody: true)
  Future<chopper.Response<ApiResponseUserDepartmentEntry>>
  _apiUserDepartmentsPost({
    @Body() required CreateUserDepartmentRequest? body,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '新增用户—部门关系',
      operationId: 'add',
      consumes: [],
      produces: [],
      security: [],
      tags: ["用户—部门关系"],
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
class ApiResponseCountResult {
  const ApiResponseCountResult({this.data, this.error, this.success});

  factory ApiResponseCountResult.fromJson(Map<String, dynamic> json) =>
      _$ApiResponseCountResultFromJson(json);

  static const toJsonFactory = _$ApiResponseCountResultToJson;
  Map<String, dynamic> toJson() => _$ApiResponseCountResultToJson(this);

  @JsonKey(name: 'data')
  final CountResult? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponseCountResultFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseCountResult &&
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

extension $ApiResponseCountResultExtension on ApiResponseCountResult {
  ApiResponseCountResult copyWith({
    CountResult? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponseCountResult(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseCountResult copyWithWrapped({
    Wrapped<CountResult?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponseCountResult(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponseDepartmentDetail {
  const ApiResponseDepartmentDetail({this.data, this.error, this.success});

  factory ApiResponseDepartmentDetail.fromJson(Map<String, dynamic> json) =>
      _$ApiResponseDepartmentDetailFromJson(json);

  static const toJsonFactory = _$ApiResponseDepartmentDetailToJson;
  Map<String, dynamic> toJson() => _$ApiResponseDepartmentDetailToJson(this);

  @JsonKey(name: 'data')
  final DepartmentDetail? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponseDepartmentDetailFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseDepartmentDetail &&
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

extension $ApiResponseDepartmentDetailExtension on ApiResponseDepartmentDetail {
  ApiResponseDepartmentDetail copyWith({
    DepartmentDetail? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponseDepartmentDetail(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseDepartmentDetail copyWithWrapped({
    Wrapped<DepartmentDetail?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponseDepartmentDetail(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponseListUserDepartmentEntry {
  const ApiResponseListUserDepartmentEntry({
    this.data,
    this.error,
    this.success,
  });

  factory ApiResponseListUserDepartmentEntry.fromJson(
    Map<String, dynamic> json,
  ) => _$ApiResponseListUserDepartmentEntryFromJson(json);

  static const toJsonFactory = _$ApiResponseListUserDepartmentEntryToJson;
  Map<String, dynamic> toJson() =>
      _$ApiResponseListUserDepartmentEntryToJson(this);

  @JsonKey(name: 'data', defaultValue: <UserDepartmentEntry>[])
  final List<UserDepartmentEntry>? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponseListUserDepartmentEntryFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseListUserDepartmentEntry &&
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

extension $ApiResponseListUserDepartmentEntryExtension
    on ApiResponseListUserDepartmentEntry {
  ApiResponseListUserDepartmentEntry copyWith({
    List<UserDepartmentEntry>? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponseListUserDepartmentEntry(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseListUserDepartmentEntry copyWithWrapped({
    Wrapped<List<UserDepartmentEntry>?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponseListUserDepartmentEntry(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponsePageResultDepartmentSummary {
  const ApiResponsePageResultDepartmentSummary({
    this.data,
    this.error,
    this.success,
  });

  factory ApiResponsePageResultDepartmentSummary.fromJson(
    Map<String, dynamic> json,
  ) => _$ApiResponsePageResultDepartmentSummaryFromJson(json);

  static const toJsonFactory = _$ApiResponsePageResultDepartmentSummaryToJson;
  Map<String, dynamic> toJson() =>
      _$ApiResponsePageResultDepartmentSummaryToJson(this);

  @JsonKey(name: 'data')
  final PageResultDepartmentSummary? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory =
      _$ApiResponsePageResultDepartmentSummaryFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponsePageResultDepartmentSummary &&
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

extension $ApiResponsePageResultDepartmentSummaryExtension
    on ApiResponsePageResultDepartmentSummary {
  ApiResponsePageResultDepartmentSummary copyWith({
    PageResultDepartmentSummary? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponsePageResultDepartmentSummary(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponsePageResultDepartmentSummary copyWithWrapped({
    Wrapped<PageResultDepartmentSummary?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponsePageResultDepartmentSummary(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponsePageResultTeamSummary {
  const ApiResponsePageResultTeamSummary({this.data, this.error, this.success});

  factory ApiResponsePageResultTeamSummary.fromJson(
    Map<String, dynamic> json,
  ) => _$ApiResponsePageResultTeamSummaryFromJson(json);

  static const toJsonFactory = _$ApiResponsePageResultTeamSummaryToJson;
  Map<String, dynamic> toJson() =>
      _$ApiResponsePageResultTeamSummaryToJson(this);

  @JsonKey(name: 'data')
  final PageResultTeamSummary? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponsePageResultTeamSummaryFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponsePageResultTeamSummary &&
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

extension $ApiResponsePageResultTeamSummaryExtension
    on ApiResponsePageResultTeamSummary {
  ApiResponsePageResultTeamSummary copyWith({
    PageResultTeamSummary? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponsePageResultTeamSummary(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponsePageResultTeamSummary copyWithWrapped({
    Wrapped<PageResultTeamSummary?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponsePageResultTeamSummary(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponseTeamDetail {
  const ApiResponseTeamDetail({this.data, this.error, this.success});

  factory ApiResponseTeamDetail.fromJson(Map<String, dynamic> json) =>
      _$ApiResponseTeamDetailFromJson(json);

  static const toJsonFactory = _$ApiResponseTeamDetailToJson;
  Map<String, dynamic> toJson() => _$ApiResponseTeamDetailToJson(this);

  @JsonKey(name: 'data')
  final TeamDetail? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponseTeamDetailFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseTeamDetail &&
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

extension $ApiResponseTeamDetailExtension on ApiResponseTeamDetail {
  ApiResponseTeamDetail copyWith({
    TeamDetail? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponseTeamDetail(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseTeamDetail copyWithWrapped({
    Wrapped<TeamDetail?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponseTeamDetail(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponseUserDepartmentEntry {
  const ApiResponseUserDepartmentEntry({this.data, this.error, this.success});

  factory ApiResponseUserDepartmentEntry.fromJson(Map<String, dynamic> json) =>
      _$ApiResponseUserDepartmentEntryFromJson(json);

  static const toJsonFactory = _$ApiResponseUserDepartmentEntryToJson;
  Map<String, dynamic> toJson() => _$ApiResponseUserDepartmentEntryToJson(this);

  @JsonKey(name: 'data')
  final UserDepartmentEntry? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponseUserDepartmentEntryFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseUserDepartmentEntry &&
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

extension $ApiResponseUserDepartmentEntryExtension
    on ApiResponseUserDepartmentEntry {
  ApiResponseUserDepartmentEntry copyWith({
    UserDepartmentEntry? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponseUserDepartmentEntry(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseUserDepartmentEntry copyWithWrapped({
    Wrapped<UserDepartmentEntry?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponseUserDepartmentEntry(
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
class CountResult {
  const CountResult({this.count});

  factory CountResult.fromJson(Map<String, dynamic> json) =>
      _$CountResultFromJson(json);

  static const toJsonFactory = _$CountResultToJson;
  Map<String, dynamic> toJson() => _$CountResultToJson(this);

  @JsonKey(name: 'count')
  final int? count;
  static const fromJsonFactory = _$CountResultFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is CountResult &&
            (identical(other.count, count) ||
                const DeepCollectionEquality().equals(other.count, count)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(count) ^ runtimeType.hashCode;
}

extension $CountResultExtension on CountResult {
  CountResult copyWith({int? count}) {
    return CountResult(count: count ?? this.count);
  }

  CountResult copyWithWrapped({Wrapped<int?>? count}) {
    return CountResult(count: (count != null ? count.value : this.count));
  }
}

@JsonSerializable(explicitToJson: true)
class CreateDepartmentRequest {
  const CreateDepartmentRequest({required this.deptName, this.leaderId});

  factory CreateDepartmentRequest.fromJson(Map<String, dynamic> json) =>
      _$CreateDepartmentRequestFromJson(json);

  static const toJsonFactory = _$CreateDepartmentRequestToJson;
  Map<String, dynamic> toJson() => _$CreateDepartmentRequestToJson(this);

  @JsonKey(name: 'deptName')
  final String deptName;
  @JsonKey(name: 'leaderId')
  final int? leaderId;
  static const fromJsonFactory = _$CreateDepartmentRequestFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is CreateDepartmentRequest &&
            (identical(other.deptName, deptName) ||
                const DeepCollectionEquality().equals(
                  other.deptName,
                  deptName,
                )) &&
            (identical(other.leaderId, leaderId) ||
                const DeepCollectionEquality().equals(
                  other.leaderId,
                  leaderId,
                )));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(deptName) ^
      const DeepCollectionEquality().hash(leaderId) ^
      runtimeType.hashCode;
}

extension $CreateDepartmentRequestExtension on CreateDepartmentRequest {
  CreateDepartmentRequest copyWith({String? deptName, int? leaderId}) {
    return CreateDepartmentRequest(
      deptName: deptName ?? this.deptName,
      leaderId: leaderId ?? this.leaderId,
    );
  }

  CreateDepartmentRequest copyWithWrapped({
    Wrapped<String>? deptName,
    Wrapped<int?>? leaderId,
  }) {
    return CreateDepartmentRequest(
      deptName: (deptName != null ? deptName.value : this.deptName),
      leaderId: (leaderId != null ? leaderId.value : this.leaderId),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class CreateTeamRequest {
  const CreateTeamRequest({this.deptId, this.leaderId, required this.teamName});

  factory CreateTeamRequest.fromJson(Map<String, dynamic> json) =>
      _$CreateTeamRequestFromJson(json);

  static const toJsonFactory = _$CreateTeamRequestToJson;
  Map<String, dynamic> toJson() => _$CreateTeamRequestToJson(this);

  @JsonKey(name: 'deptId')
  final int? deptId;
  @JsonKey(name: 'leaderId')
  final int? leaderId;
  @JsonKey(name: 'teamName')
  final String teamName;
  static const fromJsonFactory = _$CreateTeamRequestFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is CreateTeamRequest &&
            (identical(other.deptId, deptId) ||
                const DeepCollectionEquality().equals(other.deptId, deptId)) &&
            (identical(other.leaderId, leaderId) ||
                const DeepCollectionEquality().equals(
                  other.leaderId,
                  leaderId,
                )) &&
            (identical(other.teamName, teamName) ||
                const DeepCollectionEquality().equals(
                  other.teamName,
                  teamName,
                )));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(deptId) ^
      const DeepCollectionEquality().hash(leaderId) ^
      const DeepCollectionEquality().hash(teamName) ^
      runtimeType.hashCode;
}

extension $CreateTeamRequestExtension on CreateTeamRequest {
  CreateTeamRequest copyWith({int? deptId, int? leaderId, String? teamName}) {
    return CreateTeamRequest(
      deptId: deptId ?? this.deptId,
      leaderId: leaderId ?? this.leaderId,
      teamName: teamName ?? this.teamName,
    );
  }

  CreateTeamRequest copyWithWrapped({
    Wrapped<int?>? deptId,
    Wrapped<int?>? leaderId,
    Wrapped<String>? teamName,
  }) {
    return CreateTeamRequest(
      deptId: (deptId != null ? deptId.value : this.deptId),
      leaderId: (leaderId != null ? leaderId.value : this.leaderId),
      teamName: (teamName != null ? teamName.value : this.teamName),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class CreateUserDepartmentRequest {
  const CreateUserDepartmentRequest({this.deptId, this.userId});

  factory CreateUserDepartmentRequest.fromJson(Map<String, dynamic> json) =>
      _$CreateUserDepartmentRequestFromJson(json);

  static const toJsonFactory = _$CreateUserDepartmentRequestToJson;
  Map<String, dynamic> toJson() => _$CreateUserDepartmentRequestToJson(this);

  @JsonKey(name: 'deptId')
  final int? deptId;
  @JsonKey(name: 'userId')
  final int? userId;
  static const fromJsonFactory = _$CreateUserDepartmentRequestFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is CreateUserDepartmentRequest &&
            (identical(other.deptId, deptId) ||
                const DeepCollectionEquality().equals(other.deptId, deptId)) &&
            (identical(other.userId, userId) ||
                const DeepCollectionEquality().equals(other.userId, userId)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(deptId) ^
      const DeepCollectionEquality().hash(userId) ^
      runtimeType.hashCode;
}

extension $CreateUserDepartmentRequestExtension on CreateUserDepartmentRequest {
  CreateUserDepartmentRequest copyWith({int? deptId, int? userId}) {
    return CreateUserDepartmentRequest(
      deptId: deptId ?? this.deptId,
      userId: userId ?? this.userId,
    );
  }

  CreateUserDepartmentRequest copyWithWrapped({
    Wrapped<int?>? deptId,
    Wrapped<int?>? userId,
  }) {
    return CreateUserDepartmentRequest(
      deptId: (deptId != null ? deptId.value : this.deptId),
      userId: (userId != null ? userId.value : this.userId),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class DepartmentDetail {
  const DepartmentDetail({
    this.createdAt,
    this.deptId,
    this.deptName,
    this.leaderId,
    this.leaderName,
    this.status,
  });

  factory DepartmentDetail.fromJson(Map<String, dynamic> json) =>
      _$DepartmentDetailFromJson(json);

  static const toJsonFactory = _$DepartmentDetailToJson;
  Map<String, dynamic> toJson() => _$DepartmentDetailToJson(this);

  @JsonKey(name: 'createdAt')
  final DateTime? createdAt;
  @JsonKey(name: 'deptId')
  final int? deptId;
  @JsonKey(name: 'deptName')
  final String? deptName;
  @JsonKey(name: 'leaderId')
  final int? leaderId;
  @JsonKey(name: 'leaderName')
  final String? leaderName;
  @JsonKey(name: 'status')
  final String? status;
  static const fromJsonFactory = _$DepartmentDetailFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is DepartmentDetail &&
            (identical(other.createdAt, createdAt) ||
                const DeepCollectionEquality().equals(
                  other.createdAt,
                  createdAt,
                )) &&
            (identical(other.deptId, deptId) ||
                const DeepCollectionEquality().equals(other.deptId, deptId)) &&
            (identical(other.deptName, deptName) ||
                const DeepCollectionEquality().equals(
                  other.deptName,
                  deptName,
                )) &&
            (identical(other.leaderId, leaderId) ||
                const DeepCollectionEquality().equals(
                  other.leaderId,
                  leaderId,
                )) &&
            (identical(other.leaderName, leaderName) ||
                const DeepCollectionEquality().equals(
                  other.leaderName,
                  leaderName,
                )) &&
            (identical(other.status, status) ||
                const DeepCollectionEquality().equals(other.status, status)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(createdAt) ^
      const DeepCollectionEquality().hash(deptId) ^
      const DeepCollectionEquality().hash(deptName) ^
      const DeepCollectionEquality().hash(leaderId) ^
      const DeepCollectionEquality().hash(leaderName) ^
      const DeepCollectionEquality().hash(status) ^
      runtimeType.hashCode;
}

extension $DepartmentDetailExtension on DepartmentDetail {
  DepartmentDetail copyWith({
    DateTime? createdAt,
    int? deptId,
    String? deptName,
    int? leaderId,
    String? leaderName,
    String? status,
  }) {
    return DepartmentDetail(
      createdAt: createdAt ?? this.createdAt,
      deptId: deptId ?? this.deptId,
      deptName: deptName ?? this.deptName,
      leaderId: leaderId ?? this.leaderId,
      leaderName: leaderName ?? this.leaderName,
      status: status ?? this.status,
    );
  }

  DepartmentDetail copyWithWrapped({
    Wrapped<DateTime?>? createdAt,
    Wrapped<int?>? deptId,
    Wrapped<String?>? deptName,
    Wrapped<int?>? leaderId,
    Wrapped<String?>? leaderName,
    Wrapped<String?>? status,
  }) {
    return DepartmentDetail(
      createdAt: (createdAt != null ? createdAt.value : this.createdAt),
      deptId: (deptId != null ? deptId.value : this.deptId),
      deptName: (deptName != null ? deptName.value : this.deptName),
      leaderId: (leaderId != null ? leaderId.value : this.leaderId),
      leaderName: (leaderName != null ? leaderName.value : this.leaderName),
      status: (status != null ? status.value : this.status),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class DepartmentSummary {
  const DepartmentSummary({this.deptId, this.deptName, this.leaderId});

  factory DepartmentSummary.fromJson(Map<String, dynamic> json) =>
      _$DepartmentSummaryFromJson(json);

  static const toJsonFactory = _$DepartmentSummaryToJson;
  Map<String, dynamic> toJson() => _$DepartmentSummaryToJson(this);

  @JsonKey(name: 'deptId')
  final int? deptId;
  @JsonKey(name: 'deptName')
  final String? deptName;
  @JsonKey(name: 'leaderId')
  final int? leaderId;
  static const fromJsonFactory = _$DepartmentSummaryFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is DepartmentSummary &&
            (identical(other.deptId, deptId) ||
                const DeepCollectionEquality().equals(other.deptId, deptId)) &&
            (identical(other.deptName, deptName) ||
                const DeepCollectionEquality().equals(
                  other.deptName,
                  deptName,
                )) &&
            (identical(other.leaderId, leaderId) ||
                const DeepCollectionEquality().equals(
                  other.leaderId,
                  leaderId,
                )));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(deptId) ^
      const DeepCollectionEquality().hash(deptName) ^
      const DeepCollectionEquality().hash(leaderId) ^
      runtimeType.hashCode;
}

extension $DepartmentSummaryExtension on DepartmentSummary {
  DepartmentSummary copyWith({int? deptId, String? deptName, int? leaderId}) {
    return DepartmentSummary(
      deptId: deptId ?? this.deptId,
      deptName: deptName ?? this.deptName,
      leaderId: leaderId ?? this.leaderId,
    );
  }

  DepartmentSummary copyWithWrapped({
    Wrapped<int?>? deptId,
    Wrapped<String?>? deptName,
    Wrapped<int?>? leaderId,
  }) {
    return DepartmentSummary(
      deptId: (deptId != null ? deptId.value : this.deptId),
      deptName: (deptName != null ? deptName.value : this.deptName),
      leaderId: (leaderId != null ? leaderId.value : this.leaderId),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class PageResultDepartmentSummary {
  const PageResultDepartmentSummary({
    this.hasNext,
    this.items,
    this.page,
    this.size,
    this.total,
  });

  factory PageResultDepartmentSummary.fromJson(Map<String, dynamic> json) =>
      _$PageResultDepartmentSummaryFromJson(json);

  static const toJsonFactory = _$PageResultDepartmentSummaryToJson;
  Map<String, dynamic> toJson() => _$PageResultDepartmentSummaryToJson(this);

  @JsonKey(name: 'hasNext')
  final bool? hasNext;
  @JsonKey(name: 'items', defaultValue: <DepartmentSummary>[])
  final List<DepartmentSummary>? items;
  @JsonKey(name: 'page')
  final int? page;
  @JsonKey(name: 'size')
  final int? size;
  @JsonKey(name: 'total')
  final int? total;
  static const fromJsonFactory = _$PageResultDepartmentSummaryFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is PageResultDepartmentSummary &&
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

extension $PageResultDepartmentSummaryExtension on PageResultDepartmentSummary {
  PageResultDepartmentSummary copyWith({
    bool? hasNext,
    List<DepartmentSummary>? items,
    int? page,
    int? size,
    int? total,
  }) {
    return PageResultDepartmentSummary(
      hasNext: hasNext ?? this.hasNext,
      items: items ?? this.items,
      page: page ?? this.page,
      size: size ?? this.size,
      total: total ?? this.total,
    );
  }

  PageResultDepartmentSummary copyWithWrapped({
    Wrapped<bool?>? hasNext,
    Wrapped<List<DepartmentSummary>?>? items,
    Wrapped<int?>? page,
    Wrapped<int?>? size,
    Wrapped<int?>? total,
  }) {
    return PageResultDepartmentSummary(
      hasNext: (hasNext != null ? hasNext.value : this.hasNext),
      items: (items != null ? items.value : this.items),
      page: (page != null ? page.value : this.page),
      size: (size != null ? size.value : this.size),
      total: (total != null ? total.value : this.total),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class PageResultTeamSummary {
  const PageResultTeamSummary({
    this.hasNext,
    this.items,
    this.page,
    this.size,
    this.total,
  });

  factory PageResultTeamSummary.fromJson(Map<String, dynamic> json) =>
      _$PageResultTeamSummaryFromJson(json);

  static const toJsonFactory = _$PageResultTeamSummaryToJson;
  Map<String, dynamic> toJson() => _$PageResultTeamSummaryToJson(this);

  @JsonKey(name: 'hasNext')
  final bool? hasNext;
  @JsonKey(name: 'items', defaultValue: <TeamSummary>[])
  final List<TeamSummary>? items;
  @JsonKey(name: 'page')
  final int? page;
  @JsonKey(name: 'size')
  final int? size;
  @JsonKey(name: 'total')
  final int? total;
  static const fromJsonFactory = _$PageResultTeamSummaryFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is PageResultTeamSummary &&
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

extension $PageResultTeamSummaryExtension on PageResultTeamSummary {
  PageResultTeamSummary copyWith({
    bool? hasNext,
    List<TeamSummary>? items,
    int? page,
    int? size,
    int? total,
  }) {
    return PageResultTeamSummary(
      hasNext: hasNext ?? this.hasNext,
      items: items ?? this.items,
      page: page ?? this.page,
      size: size ?? this.size,
      total: total ?? this.total,
    );
  }

  PageResultTeamSummary copyWithWrapped({
    Wrapped<bool?>? hasNext,
    Wrapped<List<TeamSummary>?>? items,
    Wrapped<int?>? page,
    Wrapped<int?>? size,
    Wrapped<int?>? total,
  }) {
    return PageResultTeamSummary(
      hasNext: (hasNext != null ? hasNext.value : this.hasNext),
      items: (items != null ? items.value : this.items),
      page: (page != null ? page.value : this.page),
      size: (size != null ? size.value : this.size),
      total: (total != null ? total.value : this.total),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class TeamDetail {
  const TeamDetail({
    this.createdAt,
    this.deptId,
    this.deptName,
    this.leaderId,
    this.leaderName,
    this.status,
    this.teamId,
    this.teamName,
  });

  factory TeamDetail.fromJson(Map<String, dynamic> json) =>
      _$TeamDetailFromJson(json);

  static const toJsonFactory = _$TeamDetailToJson;
  Map<String, dynamic> toJson() => _$TeamDetailToJson(this);

  @JsonKey(name: 'createdAt')
  final DateTime? createdAt;
  @JsonKey(name: 'deptId')
  final int? deptId;
  @JsonKey(name: 'deptName')
  final String? deptName;
  @JsonKey(name: 'leaderId')
  final int? leaderId;
  @JsonKey(name: 'leaderName')
  final String? leaderName;
  @JsonKey(name: 'status')
  final String? status;
  @JsonKey(name: 'teamId')
  final int? teamId;
  @JsonKey(name: 'teamName')
  final String? teamName;
  static const fromJsonFactory = _$TeamDetailFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is TeamDetail &&
            (identical(other.createdAt, createdAt) ||
                const DeepCollectionEquality().equals(
                  other.createdAt,
                  createdAt,
                )) &&
            (identical(other.deptId, deptId) ||
                const DeepCollectionEquality().equals(other.deptId, deptId)) &&
            (identical(other.deptName, deptName) ||
                const DeepCollectionEquality().equals(
                  other.deptName,
                  deptName,
                )) &&
            (identical(other.leaderId, leaderId) ||
                const DeepCollectionEquality().equals(
                  other.leaderId,
                  leaderId,
                )) &&
            (identical(other.leaderName, leaderName) ||
                const DeepCollectionEquality().equals(
                  other.leaderName,
                  leaderName,
                )) &&
            (identical(other.status, status) ||
                const DeepCollectionEquality().equals(other.status, status)) &&
            (identical(other.teamId, teamId) ||
                const DeepCollectionEquality().equals(other.teamId, teamId)) &&
            (identical(other.teamName, teamName) ||
                const DeepCollectionEquality().equals(
                  other.teamName,
                  teamName,
                )));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(createdAt) ^
      const DeepCollectionEquality().hash(deptId) ^
      const DeepCollectionEquality().hash(deptName) ^
      const DeepCollectionEquality().hash(leaderId) ^
      const DeepCollectionEquality().hash(leaderName) ^
      const DeepCollectionEquality().hash(status) ^
      const DeepCollectionEquality().hash(teamId) ^
      const DeepCollectionEquality().hash(teamName) ^
      runtimeType.hashCode;
}

extension $TeamDetailExtension on TeamDetail {
  TeamDetail copyWith({
    DateTime? createdAt,
    int? deptId,
    String? deptName,
    int? leaderId,
    String? leaderName,
    String? status,
    int? teamId,
    String? teamName,
  }) {
    return TeamDetail(
      createdAt: createdAt ?? this.createdAt,
      deptId: deptId ?? this.deptId,
      deptName: deptName ?? this.deptName,
      leaderId: leaderId ?? this.leaderId,
      leaderName: leaderName ?? this.leaderName,
      status: status ?? this.status,
      teamId: teamId ?? this.teamId,
      teamName: teamName ?? this.teamName,
    );
  }

  TeamDetail copyWithWrapped({
    Wrapped<DateTime?>? createdAt,
    Wrapped<int?>? deptId,
    Wrapped<String?>? deptName,
    Wrapped<int?>? leaderId,
    Wrapped<String?>? leaderName,
    Wrapped<String?>? status,
    Wrapped<int?>? teamId,
    Wrapped<String?>? teamName,
  }) {
    return TeamDetail(
      createdAt: (createdAt != null ? createdAt.value : this.createdAt),
      deptId: (deptId != null ? deptId.value : this.deptId),
      deptName: (deptName != null ? deptName.value : this.deptName),
      leaderId: (leaderId != null ? leaderId.value : this.leaderId),
      leaderName: (leaderName != null ? leaderName.value : this.leaderName),
      status: (status != null ? status.value : this.status),
      teamId: (teamId != null ? teamId.value : this.teamId),
      teamName: (teamName != null ? teamName.value : this.teamName),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class TeamSummary {
  const TeamSummary({this.deptId, this.leaderId, this.teamId, this.teamName});

  factory TeamSummary.fromJson(Map<String, dynamic> json) =>
      _$TeamSummaryFromJson(json);

  static const toJsonFactory = _$TeamSummaryToJson;
  Map<String, dynamic> toJson() => _$TeamSummaryToJson(this);

  @JsonKey(name: 'deptId')
  final int? deptId;
  @JsonKey(name: 'leaderId')
  final int? leaderId;
  @JsonKey(name: 'teamId')
  final int? teamId;
  @JsonKey(name: 'teamName')
  final String? teamName;
  static const fromJsonFactory = _$TeamSummaryFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is TeamSummary &&
            (identical(other.deptId, deptId) ||
                const DeepCollectionEquality().equals(other.deptId, deptId)) &&
            (identical(other.leaderId, leaderId) ||
                const DeepCollectionEquality().equals(
                  other.leaderId,
                  leaderId,
                )) &&
            (identical(other.teamId, teamId) ||
                const DeepCollectionEquality().equals(other.teamId, teamId)) &&
            (identical(other.teamName, teamName) ||
                const DeepCollectionEquality().equals(
                  other.teamName,
                  teamName,
                )));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(deptId) ^
      const DeepCollectionEquality().hash(leaderId) ^
      const DeepCollectionEquality().hash(teamId) ^
      const DeepCollectionEquality().hash(teamName) ^
      runtimeType.hashCode;
}

extension $TeamSummaryExtension on TeamSummary {
  TeamSummary copyWith({
    int? deptId,
    int? leaderId,
    int? teamId,
    String? teamName,
  }) {
    return TeamSummary(
      deptId: deptId ?? this.deptId,
      leaderId: leaderId ?? this.leaderId,
      teamId: teamId ?? this.teamId,
      teamName: teamName ?? this.teamName,
    );
  }

  TeamSummary copyWithWrapped({
    Wrapped<int?>? deptId,
    Wrapped<int?>? leaderId,
    Wrapped<int?>? teamId,
    Wrapped<String?>? teamName,
  }) {
    return TeamSummary(
      deptId: (deptId != null ? deptId.value : this.deptId),
      leaderId: (leaderId != null ? leaderId.value : this.leaderId),
      teamId: (teamId != null ? teamId.value : this.teamId),
      teamName: (teamName != null ? teamName.value : this.teamName),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class UpdateDepartmentRequest {
  const UpdateDepartmentRequest({required this.deptName, this.leaderId});

  factory UpdateDepartmentRequest.fromJson(Map<String, dynamic> json) =>
      _$UpdateDepartmentRequestFromJson(json);

  static const toJsonFactory = _$UpdateDepartmentRequestToJson;
  Map<String, dynamic> toJson() => _$UpdateDepartmentRequestToJson(this);

  @JsonKey(name: 'deptName')
  final String deptName;
  @JsonKey(name: 'leaderId')
  final int? leaderId;
  static const fromJsonFactory = _$UpdateDepartmentRequestFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is UpdateDepartmentRequest &&
            (identical(other.deptName, deptName) ||
                const DeepCollectionEquality().equals(
                  other.deptName,
                  deptName,
                )) &&
            (identical(other.leaderId, leaderId) ||
                const DeepCollectionEquality().equals(
                  other.leaderId,
                  leaderId,
                )));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(deptName) ^
      const DeepCollectionEquality().hash(leaderId) ^
      runtimeType.hashCode;
}

extension $UpdateDepartmentRequestExtension on UpdateDepartmentRequest {
  UpdateDepartmentRequest copyWith({String? deptName, int? leaderId}) {
    return UpdateDepartmentRequest(
      deptName: deptName ?? this.deptName,
      leaderId: leaderId ?? this.leaderId,
    );
  }

  UpdateDepartmentRequest copyWithWrapped({
    Wrapped<String>? deptName,
    Wrapped<int?>? leaderId,
  }) {
    return UpdateDepartmentRequest(
      deptName: (deptName != null ? deptName.value : this.deptName),
      leaderId: (leaderId != null ? leaderId.value : this.leaderId),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class UpdateTeamRequest {
  const UpdateTeamRequest({this.deptId, this.leaderId, required this.teamName});

  factory UpdateTeamRequest.fromJson(Map<String, dynamic> json) =>
      _$UpdateTeamRequestFromJson(json);

  static const toJsonFactory = _$UpdateTeamRequestToJson;
  Map<String, dynamic> toJson() => _$UpdateTeamRequestToJson(this);

  @JsonKey(name: 'deptId')
  final int? deptId;
  @JsonKey(name: 'leaderId')
  final int? leaderId;
  @JsonKey(name: 'teamName')
  final String teamName;
  static const fromJsonFactory = _$UpdateTeamRequestFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is UpdateTeamRequest &&
            (identical(other.deptId, deptId) ||
                const DeepCollectionEquality().equals(other.deptId, deptId)) &&
            (identical(other.leaderId, leaderId) ||
                const DeepCollectionEquality().equals(
                  other.leaderId,
                  leaderId,
                )) &&
            (identical(other.teamName, teamName) ||
                const DeepCollectionEquality().equals(
                  other.teamName,
                  teamName,
                )));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(deptId) ^
      const DeepCollectionEquality().hash(leaderId) ^
      const DeepCollectionEquality().hash(teamName) ^
      runtimeType.hashCode;
}

extension $UpdateTeamRequestExtension on UpdateTeamRequest {
  UpdateTeamRequest copyWith({int? deptId, int? leaderId, String? teamName}) {
    return UpdateTeamRequest(
      deptId: deptId ?? this.deptId,
      leaderId: leaderId ?? this.leaderId,
      teamName: teamName ?? this.teamName,
    );
  }

  UpdateTeamRequest copyWithWrapped({
    Wrapped<int?>? deptId,
    Wrapped<int?>? leaderId,
    Wrapped<String>? teamName,
  }) {
    return UpdateTeamRequest(
      deptId: (deptId != null ? deptId.value : this.deptId),
      leaderId: (leaderId != null ? leaderId.value : this.leaderId),
      teamName: (teamName != null ? teamName.value : this.teamName),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class UserDepartmentEntry {
  const UserDepartmentEntry({this.deptId, this.userId});

  factory UserDepartmentEntry.fromJson(Map<String, dynamic> json) =>
      _$UserDepartmentEntryFromJson(json);

  static const toJsonFactory = _$UserDepartmentEntryToJson;
  Map<String, dynamic> toJson() => _$UserDepartmentEntryToJson(this);

  @JsonKey(name: 'deptId')
  final int? deptId;
  @JsonKey(name: 'userId')
  final int? userId;
  static const fromJsonFactory = _$UserDepartmentEntryFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is UserDepartmentEntry &&
            (identical(other.deptId, deptId) ||
                const DeepCollectionEquality().equals(other.deptId, deptId)) &&
            (identical(other.userId, userId) ||
                const DeepCollectionEquality().equals(other.userId, userId)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(deptId) ^
      const DeepCollectionEquality().hash(userId) ^
      runtimeType.hashCode;
}

extension $UserDepartmentEntryExtension on UserDepartmentEntry {
  UserDepartmentEntry copyWith({int? deptId, int? userId}) {
    return UserDepartmentEntry(
      deptId: deptId ?? this.deptId,
      userId: userId ?? this.userId,
    );
  }

  UserDepartmentEntry copyWithWrapped({
    Wrapped<int?>? deptId,
    Wrapped<int?>? userId,
  }) {
    return UserDepartmentEntry(
      deptId: (deptId != null ? deptId.value : this.deptId),
      userId: (userId != null ? userId.value : this.userId),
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
