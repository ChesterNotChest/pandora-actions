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

  ///分页读取部门集合
  ///@param Authorization
  ///@param name
  ///@param page 页码从 0 起，默认 0
  ///@param size 每页条数，默认 20，范围 1–100
  Future<chopper.Response<ApiResponsePageResultDepartmentSummary>>
  apiDepartmentsGet({
    String? authorization,
    String? name,
    int? page,
    int? size,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponsePageResultDepartmentSummary,
      () => ApiResponsePageResultDepartmentSummary.fromJsonFactory,
    );

    return _apiDepartmentsGet(
      authorization: authorization?.toString(),
      name: name,
      page: page,
      size: size,
    );
  }

  ///分页读取部门集合
  ///@param Authorization
  ///@param name
  ///@param page 页码从 0 起，默认 0
  ///@param size 每页条数，默认 20，范围 1–100
  @GET(path: '/api/departments')
  Future<chopper.Response<ApiResponsePageResultDepartmentSummary>>
  _apiDepartmentsGet({
    @Header('Authorization') String? authorization,
    @Query('name') String? name,
    @Query('page') int? page,
    @Query('size') int? size,
    @chopper.Tag()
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
  });

  ///创建部门
  ///@param Authorization
  Future<chopper.Response<ApiResponseDepartmentDetail>> apiDepartmentsPost({
    String? authorization,
    required CreateDepartmentRequest? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseDepartmentDetail,
      () => ApiResponseDepartmentDetail.fromJsonFactory,
    );

    return _apiDepartmentsPost(
      authorization: authorization?.toString(),
      body: body,
    );
  }

  ///创建部门
  ///@param Authorization
  @POST(path: '/api/departments', optionalBody: true)
  Future<chopper.Response<ApiResponseDepartmentDetail>> _apiDepartmentsPost({
    @Header('Authorization') String? authorization,
    @Body() required CreateDepartmentRequest? body,
    @chopper.Tag()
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
  });

  ///读取部门数
  ///@param Authorization
  Future<chopper.Response<ApiResponseCountResult>> apiDepartmentsCountGet({
    String? authorization,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseCountResult,
      () => ApiResponseCountResult.fromJsonFactory,
    );

    return _apiDepartmentsCountGet(authorization: authorization?.toString());
  }

  ///读取部门数
  ///@param Authorization
  @GET(path: '/api/departments/count')
  Future<chopper.Response<ApiResponseCountResult>> _apiDepartmentsCountGet({
    @Header('Authorization') String? authorization,
    @chopper.Tag()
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
  });

  ///逻辑删除部门
  ///@param Authorization
  ///@param deptId
  Future<chopper.Response<ApiResponseVoid>> apiDepartmentsDeptIdDelete({
    String? authorization,
    required int? deptId,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseVoid,
      () => ApiResponseVoid.fromJsonFactory,
    );

    return _apiDepartmentsDeptIdDelete(
      authorization: authorization?.toString(),
      deptId: deptId,
    );
  }

  ///逻辑删除部门
  ///@param Authorization
  ///@param deptId
  @DELETE(path: '/api/departments/{deptId}')
  Future<chopper.Response<ApiResponseVoid>> _apiDepartmentsDeptIdDelete({
    @Header('Authorization') String? authorization,
    @Path('deptId') required int? deptId,
    @chopper.Tag()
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
  });

  ///读取单个部门详情
  ///@param Authorization
  ///@param deptId
  Future<chopper.Response<ApiResponseDepartmentDetail>>
  apiDepartmentsDeptIdGet({String? authorization, required int? deptId}) {
    generatedMapping.putIfAbsent(
      ApiResponseDepartmentDetail,
      () => ApiResponseDepartmentDetail.fromJsonFactory,
    );

    return _apiDepartmentsDeptIdGet(
      authorization: authorization?.toString(),
      deptId: deptId,
    );
  }

  ///读取单个部门详情
  ///@param Authorization
  ///@param deptId
  @GET(path: '/api/departments/{deptId}')
  Future<chopper.Response<ApiResponseDepartmentDetail>>
  _apiDepartmentsDeptIdGet({
    @Header('Authorization') String? authorization,
    @Path('deptId') required int? deptId,
    @chopper.Tag()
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
  });

  ///修改部门
  ///@param Authorization
  ///@param deptId
  Future<chopper.Response<ApiResponseDepartmentDetail>>
  apiDepartmentsDeptIdPut({
    String? authorization,
    required int? deptId,
    required UpdateDepartmentRequest? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseDepartmentDetail,
      () => ApiResponseDepartmentDetail.fromJsonFactory,
    );

    return _apiDepartmentsDeptIdPut(
      authorization: authorization?.toString(),
      deptId: deptId,
      body: body,
    );
  }

  ///修改部门
  ///@param Authorization
  ///@param deptId
  @PUT(path: '/api/departments/{deptId}', optionalBody: true)
  Future<chopper.Response<ApiResponseDepartmentDetail>>
  _apiDepartmentsDeptIdPut({
    @Header('Authorization') String? authorization,
    @Path('deptId') required int? deptId,
    @Body() required UpdateDepartmentRequest? body,
    @chopper.Tag()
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

  ///分页读取团队集合
  ///@param Authorization
  ///@param name
  ///@param page 页码从 0 起，默认 0
  ///@param size 每页条数，默认 20，范围 1–100
  Future<chopper.Response<ApiResponsePageResultTeamSummary>> apiTeamsGet({
    String? authorization,
    String? name,
    int? page,
    int? size,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponsePageResultTeamSummary,
      () => ApiResponsePageResultTeamSummary.fromJsonFactory,
    );

    return _apiTeamsGet(
      authorization: authorization?.toString(),
      name: name,
      page: page,
      size: size,
    );
  }

  ///分页读取团队集合
  ///@param Authorization
  ///@param name
  ///@param page 页码从 0 起，默认 0
  ///@param size 每页条数，默认 20，范围 1–100
  @GET(path: '/api/teams')
  Future<chopper.Response<ApiResponsePageResultTeamSummary>> _apiTeamsGet({
    @Header('Authorization') String? authorization,
    @Query('name') String? name,
    @Query('page') int? page,
    @Query('size') int? size,
    @chopper.Tag()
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
  });

  ///创建团队
  ///@param Authorization
  Future<chopper.Response<ApiResponseTeamDetail>> apiTeamsPost({
    String? authorization,
    required CreateTeamRequest? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseTeamDetail,
      () => ApiResponseTeamDetail.fromJsonFactory,
    );

    return _apiTeamsPost(authorization: authorization?.toString(), body: body);
  }

  ///创建团队
  ///@param Authorization
  @POST(path: '/api/teams', optionalBody: true)
  Future<chopper.Response<ApiResponseTeamDetail>> _apiTeamsPost({
    @Header('Authorization') String? authorization,
    @Body() required CreateTeamRequest? body,
    @chopper.Tag()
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
  });

  ///读取团队数
  ///@param Authorization
  Future<chopper.Response<ApiResponseCountResult>> apiTeamsCountGet({
    String? authorization,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseCountResult,
      () => ApiResponseCountResult.fromJsonFactory,
    );

    return _apiTeamsCountGet(authorization: authorization?.toString());
  }

  ///读取团队数
  ///@param Authorization
  @GET(path: '/api/teams/count')
  Future<chopper.Response<ApiResponseCountResult>> _apiTeamsCountGet({
    @Header('Authorization') String? authorization,
    @chopper.Tag()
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
  });

  ///逻辑删除团队
  ///@param Authorization
  ///@param teamId
  Future<chopper.Response<ApiResponseVoid>> apiTeamsTeamIdDelete({
    String? authorization,
    required int? teamId,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseVoid,
      () => ApiResponseVoid.fromJsonFactory,
    );

    return _apiTeamsTeamIdDelete(
      authorization: authorization?.toString(),
      teamId: teamId,
    );
  }

  ///逻辑删除团队
  ///@param Authorization
  ///@param teamId
  @DELETE(path: '/api/teams/{teamId}')
  Future<chopper.Response<ApiResponseVoid>> _apiTeamsTeamIdDelete({
    @Header('Authorization') String? authorization,
    @Path('teamId') required int? teamId,
    @chopper.Tag()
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
  });

  ///读取单个团队详情
  ///@param Authorization
  ///@param teamId
  Future<chopper.Response<ApiResponseTeamDetail>> apiTeamsTeamIdGet({
    String? authorization,
    required int? teamId,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseTeamDetail,
      () => ApiResponseTeamDetail.fromJsonFactory,
    );

    return _apiTeamsTeamIdGet(
      authorization: authorization?.toString(),
      teamId: teamId,
    );
  }

  ///读取单个团队详情
  ///@param Authorization
  ///@param teamId
  @GET(path: '/api/teams/{teamId}')
  Future<chopper.Response<ApiResponseTeamDetail>> _apiTeamsTeamIdGet({
    @Header('Authorization') String? authorization,
    @Path('teamId') required int? teamId,
    @chopper.Tag()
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
  });

  ///修改团队
  ///@param Authorization
  ///@param teamId
  Future<chopper.Response<ApiResponseTeamDetail>> apiTeamsTeamIdPut({
    String? authorization,
    required int? teamId,
    required UpdateTeamRequest? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseTeamDetail,
      () => ApiResponseTeamDetail.fromJsonFactory,
    );

    return _apiTeamsTeamIdPut(
      authorization: authorization?.toString(),
      teamId: teamId,
      body: body,
    );
  }

  ///修改团队
  ///@param Authorization
  ///@param teamId
  @PUT(path: '/api/teams/{teamId}', optionalBody: true)
  Future<chopper.Response<ApiResponseTeamDetail>> _apiTeamsTeamIdPut({
    @Header('Authorization') String? authorization,
    @Path('teamId') required int? teamId,
    @Body() required UpdateTeamRequest? body,
    @chopper.Tag()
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
  });

  ///移除用户—部门关系
  ///@param Authorization
  ///@param userId
  ///@param deptId
  Future<chopper.Response<ApiResponseVoid>> apiUserDepartmentsDelete({
    String? authorization,
    int? userId,
    int? deptId,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseVoid,
      () => ApiResponseVoid.fromJsonFactory,
    );

    return _apiUserDepartmentsDelete(
      authorization: authorization?.toString(),
      userId: userId,
      deptId: deptId,
    );
  }

  ///移除用户—部门关系
  ///@param Authorization
  ///@param userId
  ///@param deptId
  @DELETE(path: '/api/user-departments')
  Future<chopper.Response<ApiResponseVoid>> _apiUserDepartmentsDelete({
    @Header('Authorization') String? authorization,
    @Query('userId') int? userId,
    @Query('deptId') int? deptId,
    @chopper.Tag()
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
  });

  ///按任一端读取用户—部门关系集合
  ///@param Authorization
  ///@param userId
  ///@param deptId
  Future<chopper.Response<ApiResponseListUserDepartmentEntry>>
  apiUserDepartmentsGet({String? authorization, int? userId, int? deptId}) {
    generatedMapping.putIfAbsent(
      ApiResponseListUserDepartmentEntry,
      () => ApiResponseListUserDepartmentEntry.fromJsonFactory,
    );

    return _apiUserDepartmentsGet(
      authorization: authorization?.toString(),
      userId: userId,
      deptId: deptId,
    );
  }

  ///按任一端读取用户—部门关系集合
  ///@param Authorization
  ///@param userId
  ///@param deptId
  @GET(path: '/api/user-departments')
  Future<chopper.Response<ApiResponseListUserDepartmentEntry>>
  _apiUserDepartmentsGet({
    @Header('Authorization') String? authorization,
    @Query('userId') int? userId,
    @Query('deptId') int? deptId,
    @chopper.Tag()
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
  });

  ///新增用户—部门关系
  ///@param Authorization
  Future<chopper.Response<ApiResponseUserDepartmentEntry>>
  apiUserDepartmentsPost({
    String? authorization,
    required CreateUserDepartmentRequest? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseUserDepartmentEntry,
      () => ApiResponseUserDepartmentEntry.fromJsonFactory,
    );

    return _apiUserDepartmentsPost(
      authorization: authorization?.toString(),
      body: body,
    );
  }

  ///新增用户—部门关系
  ///@param Authorization
  @POST(path: '/api/user-departments', optionalBody: true)
  Future<chopper.Response<ApiResponseUserDepartmentEntry>>
  _apiUserDepartmentsPost({
    @Header('Authorization') String? authorization,
    @Body() required CreateUserDepartmentRequest? body,
    @chopper.Tag()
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
class PageResultDepartmentSummary {
  const PageResultDepartmentSummary({
    this.items,
    this.last,
    this.page,
    this.size,
    this.total,
  });

  factory PageResultDepartmentSummary.fromJson(Map<String, dynamic> json) =>
      _$PageResultDepartmentSummaryFromJson(json);

  static const toJsonFactory = _$PageResultDepartmentSummaryToJson;
  Map<String, dynamic> toJson() => _$PageResultDepartmentSummaryToJson(this);

  @JsonKey(name: 'items', defaultValue: <DepartmentSummary>[])
  final List<DepartmentSummary>? items;
  @JsonKey(name: 'last')
  final bool? last;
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

extension $PageResultDepartmentSummaryExtension on PageResultDepartmentSummary {
  PageResultDepartmentSummary copyWith({
    List<DepartmentSummary>? items,
    bool? last,
    int? page,
    int? size,
    int? total,
  }) {
    return PageResultDepartmentSummary(
      items: items ?? this.items,
      last: last ?? this.last,
      page: page ?? this.page,
      size: size ?? this.size,
      total: total ?? this.total,
    );
  }

  PageResultDepartmentSummary copyWithWrapped({
    Wrapped<List<DepartmentSummary>?>? items,
    Wrapped<bool?>? last,
    Wrapped<int?>? page,
    Wrapped<int?>? size,
    Wrapped<int?>? total,
  }) {
    return PageResultDepartmentSummary(
      items: (items != null ? items.value : this.items),
      last: (last != null ? last.value : this.last),
      page: (page != null ? page.value : this.page),
      size: (size != null ? size.value : this.size),
      total: (total != null ? total.value : this.total),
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
class PageResultTeamSummary {
  const PageResultTeamSummary({
    this.items,
    this.last,
    this.page,
    this.size,
    this.total,
  });

  factory PageResultTeamSummary.fromJson(Map<String, dynamic> json) =>
      _$PageResultTeamSummaryFromJson(json);

  static const toJsonFactory = _$PageResultTeamSummaryToJson;
  Map<String, dynamic> toJson() => _$PageResultTeamSummaryToJson(this);

  @JsonKey(name: 'items', defaultValue: <TeamSummary>[])
  final List<TeamSummary>? items;
  @JsonKey(name: 'last')
  final bool? last;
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

extension $PageResultTeamSummaryExtension on PageResultTeamSummary {
  PageResultTeamSummary copyWith({
    List<TeamSummary>? items,
    bool? last,
    int? page,
    int? size,
    int? total,
  }) {
    return PageResultTeamSummary(
      items: items ?? this.items,
      last: last ?? this.last,
      page: page ?? this.page,
      size: size ?? this.size,
      total: total ?? this.total,
    );
  }

  PageResultTeamSummary copyWithWrapped({
    Wrapped<List<TeamSummary>?>? items,
    Wrapped<bool?>? last,
    Wrapped<int?>? page,
    Wrapped<int?>? size,
    Wrapped<int?>? total,
  }) {
    return PageResultTeamSummary(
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
  const UpdateTeamRequest({this.leaderId, required this.teamName});

  factory UpdateTeamRequest.fromJson(Map<String, dynamic> json) =>
      _$UpdateTeamRequestFromJson(json);

  static const toJsonFactory = _$UpdateTeamRequestToJson;
  Map<String, dynamic> toJson() => _$UpdateTeamRequestToJson(this);

  @JsonKey(name: 'leaderId')
  final int? leaderId;
  @JsonKey(name: 'teamName')
  final String teamName;
  static const fromJsonFactory = _$UpdateTeamRequestFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is UpdateTeamRequest &&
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
      const DeepCollectionEquality().hash(leaderId) ^
      const DeepCollectionEquality().hash(teamName) ^
      runtimeType.hashCode;
}

extension $UpdateTeamRequestExtension on UpdateTeamRequest {
  UpdateTeamRequest copyWith({int? leaderId, String? teamName}) {
    return UpdateTeamRequest(
      leaderId: leaderId ?? this.leaderId,
      teamName: teamName ?? this.teamName,
    );
  }

  UpdateTeamRequest copyWithWrapped({
    Wrapped<int?>? leaderId,
    Wrapped<String>? teamName,
  }) {
    return UpdateTeamRequest(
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
