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
  Future<chopper.Response<ApiResponseInsightView>> apiAiAnalyzePost() {
    generatedMapping.putIfAbsent(
      ApiResponseInsightView,
      () => ApiResponseInsightView.fromJsonFactory,
    );

    return _apiAiAnalyzePost();
  }

  ///
  @POST(path: '/api/ai/analyze', optionalBody: true)
  Future<chopper.Response<ApiResponseInsightView>> _apiAiAnalyzePost({
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'analyze',
      consumes: [],
      produces: [],
      security: [],
      tags: ["ai-controller"],
      deprecated: false,
    ),
  });

  ///
  ///@param userId
  Future<chopper.Response<ApiResponseInsightView>> apiAiInsightGet({
    int? userId,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseInsightView,
      () => ApiResponseInsightView.fromJsonFactory,
    );

    return _apiAiInsightGet(userId: userId);
  }

  ///
  ///@param userId
  @GET(path: '/api/ai/insight')
  Future<chopper.Response<ApiResponseInsightView>> _apiAiInsightGet({
    @Query('userId') int? userId,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'insight',
      consumes: [],
      produces: [],
      security: [],
      tags: ["ai-controller"],
      deprecated: false,
    ),
  });

  ///
  Future<chopper.Response<ApiResponseLoginResponse>> apiAuthLoginPost({
    required LoginRequest? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseLoginResponse,
      () => ApiResponseLoginResponse.fromJsonFactory,
    );

    return _apiAuthLoginPost(body: body);
  }

  ///
  @POST(path: '/api/auth/login', optionalBody: true)
  Future<chopper.Response<ApiResponseLoginResponse>> _apiAuthLoginPost({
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
  Future<chopper.Response<ApiResponseCurrentUser>> apiAuthMeGet() {
    generatedMapping.putIfAbsent(
      ApiResponseCurrentUser,
      () => ApiResponseCurrentUser.fromJsonFactory,
    );

    return _apiAuthMeGet();
  }

  ///
  @GET(path: '/api/auth/me')
  Future<chopper.Response<ApiResponseCurrentUser>> _apiAuthMeGet({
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
  ///@param userId
  ///@param date
  Future<chopper.Response<ApiResponseJournalView>> apiJournalsGet({
    int? userId,
    String? date,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseJournalView,
      () => ApiResponseJournalView.fromJsonFactory,
    );

    return _apiJournalsGet(userId: userId, date: date);
  }

  ///
  ///@param userId
  ///@param date
  @GET(path: '/api/journals')
  Future<chopper.Response<ApiResponseJournalView>> _apiJournalsGet({
    @Query('userId') int? userId,
    @Query('date') String? date,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'byDate',
      consumes: [],
      produces: [],
      security: [],
      tags: ["journal-controller"],
      deprecated: false,
    ),
  });

  ///
  Future<chopper.Response<ApiResponseJournalView>> apiJournalsPost({
    required SaveJournalRequest? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseJournalView,
      () => ApiResponseJournalView.fromJsonFactory,
    );

    return _apiJournalsPost(body: body);
  }

  ///
  @POST(path: '/api/journals', optionalBody: true)
  Future<chopper.Response<ApiResponseJournalView>> _apiJournalsPost({
    @Body() required SaveJournalRequest? body,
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
  ///@param userId
  Future<chopper.Response<ApiResponseListJournalSummary>>
  apiJournalsHistoryGet({int? userId}) {
    generatedMapping.putIfAbsent(
      ApiResponseListJournalSummary,
      () => ApiResponseListJournalSummary.fromJsonFactory,
    );

    return _apiJournalsHistoryGet(userId: userId);
  }

  ///
  ///@param userId
  @GET(path: '/api/journals/history')
  Future<chopper.Response<ApiResponseListJournalSummary>>
  _apiJournalsHistoryGet({
    @Query('userId') int? userId,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'history',
      consumes: [],
      produces: [],
      security: [],
      tags: ["journal-controller"],
      deprecated: false,
    ),
  });

  ///
  Future<chopper.Response<ApiResponseListTaskView>> apiJournalsTasksGet() {
    generatedMapping.putIfAbsent(
      ApiResponseListTaskView,
      () => ApiResponseListTaskView.fromJsonFactory,
    );

    return _apiJournalsTasksGet();
  }

  ///
  @GET(path: '/api/journals/tasks')
  Future<chopper.Response<ApiResponseListTaskView>> _apiJournalsTasksGet({
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'tasks',
      consumes: [],
      produces: [],
      security: [],
      tags: ["journal-controller"],
      deprecated: false,
    ),
  });

  ///
  Future<chopper.Response<ApiResponseAdminStats>> apiMetaAdminStatsGet() {
    generatedMapping.putIfAbsent(
      ApiResponseAdminStats,
      () => ApiResponseAdminStats.fromJsonFactory,
    );

    return _apiMetaAdminStatsGet();
  }

  ///
  @GET(path: '/api/meta/admin-stats')
  Future<chopper.Response<ApiResponseAdminStats>> _apiMetaAdminStatsGet({
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'adminStats',
      consumes: [],
      produces: [],
      security: [],
      tags: ["meta-controller"],
      deprecated: false,
    ),
  });

  ///
  Future<chopper.Response<ApiResponseListJobTitleItem>> apiMetaJobTitlesGet() {
    generatedMapping.putIfAbsent(
      ApiResponseListJobTitleItem,
      () => ApiResponseListJobTitleItem.fromJsonFactory,
    );

    return _apiMetaJobTitlesGet();
  }

  ///
  @GET(path: '/api/meta/job-titles')
  Future<chopper.Response<ApiResponseListJobTitleItem>> _apiMetaJobTitlesGet({
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'jobTitles',
      consumes: [],
      produces: [],
      security: [],
      tags: ["meta-controller"],
      deprecated: false,
    ),
  });

  ///
  Future<chopper.Response<ApiResponseListLabeled>> apiMetaPositionsGet() {
    generatedMapping.putIfAbsent(
      ApiResponseListLabeled,
      () => ApiResponseListLabeled.fromJsonFactory,
    );

    return _apiMetaPositionsGet();
  }

  ///
  @GET(path: '/api/meta/positions')
  Future<chopper.Response<ApiResponseListLabeled>> _apiMetaPositionsGet({
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'positions',
      consumes: [],
      produces: [],
      security: [],
      tags: ["meta-controller"],
      deprecated: false,
    ),
  });

  ///
  Future<chopper.Response<ApiResponseListString>> apiMetaTaskPrioritiesGet() {
    generatedMapping.putIfAbsent(
      ApiResponseListString,
      () => ApiResponseListString.fromJsonFactory,
    );

    return _apiMetaTaskPrioritiesGet();
  }

  ///
  @GET(path: '/api/meta/task-priorities')
  Future<chopper.Response<ApiResponseListString>> _apiMetaTaskPrioritiesGet({
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'taskPriorities',
      consumes: [],
      produces: [],
      security: [],
      tags: ["meta-controller"],
      deprecated: false,
    ),
  });

  ///
  Future<chopper.Response<ApiResponseListString>> apiMetaTaskStatusesGet() {
    generatedMapping.putIfAbsent(
      ApiResponseListString,
      () => ApiResponseListString.fromJsonFactory,
    );

    return _apiMetaTaskStatusesGet();
  }

  ///
  @GET(path: '/api/meta/task-statuses')
  Future<chopper.Response<ApiResponseListString>> _apiMetaTaskStatusesGet({
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'taskStatuses',
      consumes: [],
      produces: [],
      security: [],
      tags: ["meta-controller"],
      deprecated: false,
    ),
  });

  ///
  Future<chopper.Response<ApiResponseListDepartmentView>>
  apiOrgDepartmentsGet() {
    generatedMapping.putIfAbsent(
      ApiResponseListDepartmentView,
      () => ApiResponseListDepartmentView.fromJsonFactory,
    );

    return _apiOrgDepartmentsGet();
  }

  ///
  @GET(path: '/api/org/departments')
  Future<chopper.Response<ApiResponseListDepartmentView>>
  _apiOrgDepartmentsGet({
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'departments',
      consumes: [],
      produces: [],
      security: [],
      tags: ["org-controller"],
      deprecated: false,
    ),
  });

  ///
  Future<chopper.Response<ApiResponseDepartmentView>> apiOrgDepartmentsPost({
    required SaveDepartmentRequest? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseDepartmentView,
      () => ApiResponseDepartmentView.fromJsonFactory,
    );

    return _apiOrgDepartmentsPost(body: body);
  }

  ///
  @POST(path: '/api/org/departments', optionalBody: true)
  Future<chopper.Response<ApiResponseDepartmentView>> _apiOrgDepartmentsPost({
    @Body() required SaveDepartmentRequest? body,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'createDepartment',
      consumes: [],
      produces: [],
      security: [],
      tags: ["org-controller"],
      deprecated: false,
    ),
  });

  ///
  ///@param id
  Future<chopper.Response<ApiResponseVoid>> apiOrgDepartmentsIdDelete({
    required int? id,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseVoid,
      () => ApiResponseVoid.fromJsonFactory,
    );

    return _apiOrgDepartmentsIdDelete(id: id);
  }

  ///
  ///@param id
  @DELETE(path: '/api/org/departments/{id}')
  Future<chopper.Response<ApiResponseVoid>> _apiOrgDepartmentsIdDelete({
    @Path('id') required int? id,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'disableDepartment',
      consumes: [],
      produces: [],
      security: [],
      tags: ["org-controller"],
      deprecated: false,
    ),
  });

  ///
  ///@param id
  Future<chopper.Response<ApiResponseDepartmentView>> apiOrgDepartmentsIdPut({
    required int? id,
    required SaveDepartmentRequest? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseDepartmentView,
      () => ApiResponseDepartmentView.fromJsonFactory,
    );

    return _apiOrgDepartmentsIdPut(id: id, body: body);
  }

  ///
  ///@param id
  @PUT(path: '/api/org/departments/{id}', optionalBody: true)
  Future<chopper.Response<ApiResponseDepartmentView>> _apiOrgDepartmentsIdPut({
    @Path('id') required int? id,
    @Body() required SaveDepartmentRequest? body,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'updateDepartment',
      consumes: [],
      produces: [],
      security: [],
      tags: ["org-controller"],
      deprecated: false,
    ),
  });

  ///
  ///@param id
  Future<chopper.Response<ApiResponseDepartmentView>>
  apiOrgDepartmentsIdMembersPost({
    required int? id,
    required MemberRequest? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseDepartmentView,
      () => ApiResponseDepartmentView.fromJsonFactory,
    );

    return _apiOrgDepartmentsIdMembersPost(id: id, body: body);
  }

  ///
  ///@param id
  @POST(path: '/api/org/departments/{id}/members', optionalBody: true)
  Future<chopper.Response<ApiResponseDepartmentView>>
  _apiOrgDepartmentsIdMembersPost({
    @Path('id') required int? id,
    @Body() required MemberRequest? body,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'addDepartmentMember',
      consumes: [],
      produces: [],
      security: [],
      tags: ["org-controller"],
      deprecated: false,
    ),
  });

  ///
  ///@param id
  ///@param userId
  Future<chopper.Response<ApiResponseDepartmentView>>
  apiOrgDepartmentsIdMembersUserIdDelete({
    required int? id,
    required int? userId,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseDepartmentView,
      () => ApiResponseDepartmentView.fromJsonFactory,
    );

    return _apiOrgDepartmentsIdMembersUserIdDelete(id: id, userId: userId);
  }

  ///
  ///@param id
  ///@param userId
  @DELETE(path: '/api/org/departments/{id}/members/{userId}')
  Future<chopper.Response<ApiResponseDepartmentView>>
  _apiOrgDepartmentsIdMembersUserIdDelete({
    @Path('id') required int? id,
    @Path('userId') required int? userId,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'removeDepartmentMember',
      consumes: [],
      produces: [],
      security: [],
      tags: ["org-controller"],
      deprecated: false,
    ),
  });

  ///
  Future<chopper.Response<ApiResponseListTeamView>> apiOrgTeamsGet() {
    generatedMapping.putIfAbsent(
      ApiResponseListTeamView,
      () => ApiResponseListTeamView.fromJsonFactory,
    );

    return _apiOrgTeamsGet();
  }

  ///
  @GET(path: '/api/org/teams')
  Future<chopper.Response<ApiResponseListTeamView>> _apiOrgTeamsGet({
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'teams',
      consumes: [],
      produces: [],
      security: [],
      tags: ["org-controller"],
      deprecated: false,
    ),
  });

  ///
  Future<chopper.Response<ApiResponseTeamView>> apiOrgTeamsPost({
    required SaveTeamRequest? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseTeamView,
      () => ApiResponseTeamView.fromJsonFactory,
    );

    return _apiOrgTeamsPost(body: body);
  }

  ///
  @POST(path: '/api/org/teams', optionalBody: true)
  Future<chopper.Response<ApiResponseTeamView>> _apiOrgTeamsPost({
    @Body() required SaveTeamRequest? body,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'createTeam',
      consumes: [],
      produces: [],
      security: [],
      tags: ["org-controller"],
      deprecated: false,
    ),
  });

  ///
  ///@param id
  Future<chopper.Response<ApiResponseVoid>> apiOrgTeamsIdDelete({
    required int? id,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseVoid,
      () => ApiResponseVoid.fromJsonFactory,
    );

    return _apiOrgTeamsIdDelete(id: id);
  }

  ///
  ///@param id
  @DELETE(path: '/api/org/teams/{id}')
  Future<chopper.Response<ApiResponseVoid>> _apiOrgTeamsIdDelete({
    @Path('id') required int? id,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'disableTeam',
      consumes: [],
      produces: [],
      security: [],
      tags: ["org-controller"],
      deprecated: false,
    ),
  });

  ///
  ///@param id
  Future<chopper.Response<ApiResponseTeamView>> apiOrgTeamsIdPut({
    required int? id,
    required SaveTeamRequest? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseTeamView,
      () => ApiResponseTeamView.fromJsonFactory,
    );

    return _apiOrgTeamsIdPut(id: id, body: body);
  }

  ///
  ///@param id
  @PUT(path: '/api/org/teams/{id}', optionalBody: true)
  Future<chopper.Response<ApiResponseTeamView>> _apiOrgTeamsIdPut({
    @Path('id') required int? id,
    @Body() required SaveTeamRequest? body,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'updateTeam',
      consumes: [],
      produces: [],
      security: [],
      tags: ["org-controller"],
      deprecated: false,
    ),
  });

  ///
  ///@param id
  Future<chopper.Response<ApiResponseTeamView>> apiOrgTeamsIdMembersPost({
    required int? id,
    required MemberRequest? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseTeamView,
      () => ApiResponseTeamView.fromJsonFactory,
    );

    return _apiOrgTeamsIdMembersPost(id: id, body: body);
  }

  ///
  ///@param id
  @POST(path: '/api/org/teams/{id}/members', optionalBody: true)
  Future<chopper.Response<ApiResponseTeamView>> _apiOrgTeamsIdMembersPost({
    @Path('id') required int? id,
    @Body() required MemberRequest? body,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'addTeamMember',
      consumes: [],
      produces: [],
      security: [],
      tags: ["org-controller"],
      deprecated: false,
    ),
  });

  ///
  ///@param id
  ///@param userId
  Future<chopper.Response<ApiResponseTeamView>>
  apiOrgTeamsIdMembersUserIdDelete({required int? id, required int? userId}) {
    generatedMapping.putIfAbsent(
      ApiResponseTeamView,
      () => ApiResponseTeamView.fromJsonFactory,
    );

    return _apiOrgTeamsIdMembersUserIdDelete(id: id, userId: userId);
  }

  ///
  ///@param id
  ///@param userId
  @DELETE(path: '/api/org/teams/{id}/members/{userId}')
  Future<chopper.Response<ApiResponseTeamView>>
  _apiOrgTeamsIdMembersUserIdDelete({
    @Path('id') required int? id,
    @Path('userId') required int? userId,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'removeTeamMember',
      consumes: [],
      produces: [],
      security: [],
      tags: ["org-controller"],
      deprecated: false,
    ),
  });

  ///
  Future<chopper.Response<ApiResponseOrgNode>> apiOrgTreeGet() {
    generatedMapping.putIfAbsent(
      ApiResponseOrgNode,
      () => ApiResponseOrgNode.fromJsonFactory,
    );

    return _apiOrgTreeGet();
  }

  ///
  @GET(path: '/api/org/tree')
  Future<chopper.Response<ApiResponseOrgNode>> _apiOrgTreeGet({
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'tree',
      consumes: [],
      produces: [],
      security: [],
      tags: ["org-controller"],
      deprecated: false,
    ),
  });

  ///
  Future<chopper.Response<ApiResponseProfileView>> apiProfileGet() {
    generatedMapping.putIfAbsent(
      ApiResponseProfileView,
      () => ApiResponseProfileView.fromJsonFactory,
    );

    return _apiProfileGet();
  }

  ///
  @GET(path: '/api/profile')
  Future<chopper.Response<ApiResponseProfileView>> _apiProfileGet({
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'profile',
      consumes: [],
      produces: [],
      security: [],
      tags: ["profile-controller"],
      deprecated: false,
    ),
  });

  ///
  Future<chopper.Response<ApiResponseProfileView>> apiProfilePut({
    required UpdateProfileRequest? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseProfileView,
      () => ApiResponseProfileView.fromJsonFactory,
    );

    return _apiProfilePut(body: body);
  }

  ///
  @PUT(path: '/api/profile', optionalBody: true)
  Future<chopper.Response<ApiResponseProfileView>> _apiProfilePut({
    @Body() required UpdateProfileRequest? body,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'update_2',
      consumes: [],
      produces: [],
      security: [],
      tags: ["profile-controller"],
      deprecated: false,
    ),
  });

  ///
  Future<chopper.Response<ApiResponseProfileStats>> apiProfileStatsGet() {
    generatedMapping.putIfAbsent(
      ApiResponseProfileStats,
      () => ApiResponseProfileStats.fromJsonFactory,
    );

    return _apiProfileStatsGet();
  }

  ///
  @GET(path: '/api/profile/stats')
  Future<chopper.Response<ApiResponseProfileStats>> _apiProfileStatsGet({
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'stats',
      consumes: [],
      produces: [],
      security: [],
      tags: ["profile-controller"],
      deprecated: false,
    ),
  });

  ///
  Future<chopper.Response<ApiResponseListTaskView>> apiTasksGet() {
    generatedMapping.putIfAbsent(
      ApiResponseListTaskView,
      () => ApiResponseListTaskView.fromJsonFactory,
    );

    return _apiTasksGet();
  }

  ///
  @GET(path: '/api/tasks')
  Future<chopper.Response<ApiResponseListTaskView>> _apiTasksGet({
    @chopper.Tag()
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
  });

  ///
  Future<chopper.Response<ApiResponseTaskView>> apiTasksPost({
    required CreateTaskRequest? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseTaskView,
      () => ApiResponseTaskView.fromJsonFactory,
    );

    return _apiTasksPost(body: body);
  }

  ///
  @POST(path: '/api/tasks', optionalBody: true)
  Future<chopper.Response<ApiResponseTaskView>> _apiTasksPost({
    @Body() required CreateTaskRequest? body,
    @chopper.Tag()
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
  });

  ///
  ///@param year
  ///@param month
  Future<chopper.Response<ApiResponseCalendarMonth>> apiTasksCalendarGet({
    required int? year,
    required int? month,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseCalendarMonth,
      () => ApiResponseCalendarMonth.fromJsonFactory,
    );

    return _apiTasksCalendarGet(year: year, month: month);
  }

  ///
  ///@param year
  ///@param month
  @GET(path: '/api/tasks/calendar')
  Future<chopper.Response<ApiResponseCalendarMonth>> _apiTasksCalendarGet({
    @Query('year') required int? year,
    @Query('month') required int? month,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'calendar',
      consumes: [],
      produces: [],
      security: [],
      tags: ["task-controller"],
      deprecated: false,
    ),
  });

  ///
  Future<chopper.Response<ApiResponseHomePanels>> apiTasksHomeGet() {
    generatedMapping.putIfAbsent(
      ApiResponseHomePanels,
      () => ApiResponseHomePanels.fromJsonFactory,
    );

    return _apiTasksHomeGet();
  }

  ///
  @GET(path: '/api/tasks/home')
  Future<chopper.Response<ApiResponseHomePanels>> _apiTasksHomeGet({
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'home',
      consumes: [],
      produces: [],
      security: [],
      tags: ["task-controller"],
      deprecated: false,
    ),
  });

  ///
  ///@param id
  Future<chopper.Response<ApiResponseVoid>> apiTasksIdDelete({
    required int? id,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseVoid,
      () => ApiResponseVoid.fromJsonFactory,
    );

    return _apiTasksIdDelete(id: id);
  }

  ///
  ///@param id
  @DELETE(path: '/api/tasks/{id}')
  Future<chopper.Response<ApiResponseVoid>> _apiTasksIdDelete({
    @Path('id') required int? id,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'disable_1',
      consumes: [],
      produces: [],
      security: [],
      tags: ["task-controller"],
      deprecated: false,
    ),
  });

  ///
  ///@param id
  Future<chopper.Response<ApiResponseTaskView>> apiTasksIdGet({
    required int? id,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseTaskView,
      () => ApiResponseTaskView.fromJsonFactory,
    );

    return _apiTasksIdGet(id: id);
  }

  ///
  ///@param id
  @GET(path: '/api/tasks/{id}')
  Future<chopper.Response<ApiResponseTaskView>> _apiTasksIdGet({
    @Path('id') required int? id,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'get_1',
      consumes: [],
      produces: [],
      security: [],
      tags: ["task-controller"],
      deprecated: false,
    ),
  });

  ///
  ///@param id
  Future<chopper.Response<ApiResponseTaskView>> apiTasksIdPut({
    required int? id,
    required UpdateTaskRequest? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseTaskView,
      () => ApiResponseTaskView.fromJsonFactory,
    );

    return _apiTasksIdPut(id: id, body: body);
  }

  ///
  ///@param id
  @PUT(path: '/api/tasks/{id}', optionalBody: true)
  Future<chopper.Response<ApiResponseTaskView>> _apiTasksIdPut({
    @Path('id') required int? id,
    @Body() required UpdateTaskRequest? body,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'update_1',
      consumes: [],
      produces: [],
      security: [],
      tags: ["task-controller"],
      deprecated: false,
    ),
  });

  ///
  ///@param id
  Future<chopper.Response<ApiResponseListJournalEntryView>>
  apiTasksIdEntriesGet({required int? id}) {
    generatedMapping.putIfAbsent(
      ApiResponseListJournalEntryView,
      () => ApiResponseListJournalEntryView.fromJsonFactory,
    );

    return _apiTasksIdEntriesGet(id: id);
  }

  ///
  ///@param id
  @GET(path: '/api/tasks/{id}/entries')
  Future<chopper.Response<ApiResponseListJournalEntryView>>
  _apiTasksIdEntriesGet({
    @Path('id') required int? id,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'entries',
      consumes: [],
      produces: [],
      security: [],
      tags: ["task-controller"],
      deprecated: false,
    ),
  });

  ///
  ///@param id
  Future<chopper.Response<ApiResponseTaskView>> apiTasksIdFinishPost({
    required int? id,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseTaskView,
      () => ApiResponseTaskView.fromJsonFactory,
    );

    return _apiTasksIdFinishPost(id: id);
  }

  ///
  ///@param id
  @POST(path: '/api/tasks/{id}/finish', optionalBody: true)
  Future<chopper.Response<ApiResponseTaskView>> _apiTasksIdFinishPost({
    @Path('id') required int? id,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'finish',
      consumes: [],
      produces: [],
      security: [],
      tags: ["task-controller"],
      deprecated: false,
    ),
  });

  ///
  ///@param id
  Future<chopper.Response<ApiResponseTaskView>> apiTasksIdReopenPost({
    required int? id,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseTaskView,
      () => ApiResponseTaskView.fromJsonFactory,
    );

    return _apiTasksIdReopenPost(id: id);
  }

  ///
  ///@param id
  @POST(path: '/api/tasks/{id}/reopen', optionalBody: true)
  Future<chopper.Response<ApiResponseTaskView>> _apiTasksIdReopenPost({
    @Path('id') required int? id,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'reopen',
      consumes: [],
      produces: [],
      security: [],
      tags: ["task-controller"],
      deprecated: false,
    ),
  });

  ///
  ///@param includeDisabled
  Future<chopper.Response<ApiResponseListUserSummary>> apiUsersGet({
    bool? includeDisabled,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseListUserSummary,
      () => ApiResponseListUserSummary.fromJsonFactory,
    );

    return _apiUsersGet(includeDisabled: includeDisabled);
  }

  ///
  ///@param includeDisabled
  @GET(path: '/api/users')
  Future<chopper.Response<ApiResponseListUserSummary>> _apiUsersGet({
    @Query('includeDisabled') bool? includeDisabled,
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
  Future<chopper.Response<ApiResponseUserSummary>> apiUsersPost({
    required CreateUserRequest? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseUserSummary,
      () => ApiResponseUserSummary.fromJsonFactory,
    );

    return _apiUsersPost(body: body);
  }

  ///
  @POST(path: '/api/users', optionalBody: true)
  Future<chopper.Response<ApiResponseUserSummary>> _apiUsersPost({
    @Body() required CreateUserRequest? body,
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
  ///@param id
  Future<chopper.Response<ApiResponseVoid>> apiUsersIdDelete({
    required int? id,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseVoid,
      () => ApiResponseVoid.fromJsonFactory,
    );

    return _apiUsersIdDelete(id: id);
  }

  ///
  ///@param id
  @DELETE(path: '/api/users/{id}')
  Future<chopper.Response<ApiResponseVoid>> _apiUsersIdDelete({
    @Path('id') required int? id,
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
  ///@param id
  Future<chopper.Response<ApiResponseUserSummary>> apiUsersIdGet({
    required int? id,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseUserSummary,
      () => ApiResponseUserSummary.fromJsonFactory,
    );

    return _apiUsersIdGet(id: id);
  }

  ///
  ///@param id
  @GET(path: '/api/users/{id}')
  Future<chopper.Response<ApiResponseUserSummary>> _apiUsersIdGet({
    @Path('id') required int? id,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'get',
      consumes: [],
      produces: [],
      security: [],
      tags: ["user-controller"],
      deprecated: false,
    ),
  });

  ///
  ///@param id
  Future<chopper.Response<ApiResponseUserSummary>> apiUsersIdPut({
    required int? id,
    required UpdateUserRequest? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseUserSummary,
      () => ApiResponseUserSummary.fromJsonFactory,
    );

    return _apiUsersIdPut(id: id, body: body);
  }

  ///
  ///@param id
  @PUT(path: '/api/users/{id}', optionalBody: true)
  Future<chopper.Response<ApiResponseUserSummary>> _apiUsersIdPut({
    @Path('id') required int? id,
    @Body() required UpdateUserRequest? body,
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
  ///@param id
  Future<chopper.Response<ApiResponseVoid>> apiUsersIdEnablePost({
    required int? id,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseVoid,
      () => ApiResponseVoid.fromJsonFactory,
    );

    return _apiUsersIdEnablePost(id: id);
  }

  ///
  ///@param id
  @POST(path: '/api/users/{id}/enable', optionalBody: true)
  Future<chopper.Response<ApiResponseVoid>> _apiUsersIdEnablePost({
    @Path('id') required int? id,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'enable',
      consumes: [],
      produces: [],
      security: [],
      tags: ["user-controller"],
      deprecated: false,
    ),
  });
}

@JsonSerializable(explicitToJson: true)
class AdminStats {
  const AdminStats({
    this.departmentCount,
    this.taskClosed,
    this.taskInProgress,
    this.taskTotal,
    this.teamCount,
    this.userActive,
  });

  factory AdminStats.fromJson(Map<String, dynamic> json) =>
      _$AdminStatsFromJson(json);

  static const toJsonFactory = _$AdminStatsToJson;
  Map<String, dynamic> toJson() => _$AdminStatsToJson(this);

  @JsonKey(name: 'departmentCount')
  final int? departmentCount;
  @JsonKey(name: 'taskClosed')
  final int? taskClosed;
  @JsonKey(name: 'taskInProgress')
  final int? taskInProgress;
  @JsonKey(name: 'taskTotal')
  final int? taskTotal;
  @JsonKey(name: 'teamCount')
  final int? teamCount;
  @JsonKey(name: 'userActive')
  final int? userActive;
  static const fromJsonFactory = _$AdminStatsFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is AdminStats &&
            (identical(other.departmentCount, departmentCount) ||
                const DeepCollectionEquality().equals(
                  other.departmentCount,
                  departmentCount,
                )) &&
            (identical(other.taskClosed, taskClosed) ||
                const DeepCollectionEquality().equals(
                  other.taskClosed,
                  taskClosed,
                )) &&
            (identical(other.taskInProgress, taskInProgress) ||
                const DeepCollectionEquality().equals(
                  other.taskInProgress,
                  taskInProgress,
                )) &&
            (identical(other.taskTotal, taskTotal) ||
                const DeepCollectionEquality().equals(
                  other.taskTotal,
                  taskTotal,
                )) &&
            (identical(other.teamCount, teamCount) ||
                const DeepCollectionEquality().equals(
                  other.teamCount,
                  teamCount,
                )) &&
            (identical(other.userActive, userActive) ||
                const DeepCollectionEquality().equals(
                  other.userActive,
                  userActive,
                )));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(departmentCount) ^
      const DeepCollectionEquality().hash(taskClosed) ^
      const DeepCollectionEquality().hash(taskInProgress) ^
      const DeepCollectionEquality().hash(taskTotal) ^
      const DeepCollectionEquality().hash(teamCount) ^
      const DeepCollectionEquality().hash(userActive) ^
      runtimeType.hashCode;
}

extension $AdminStatsExtension on AdminStats {
  AdminStats copyWith({
    int? departmentCount,
    int? taskClosed,
    int? taskInProgress,
    int? taskTotal,
    int? teamCount,
    int? userActive,
  }) {
    return AdminStats(
      departmentCount: departmentCount ?? this.departmentCount,
      taskClosed: taskClosed ?? this.taskClosed,
      taskInProgress: taskInProgress ?? this.taskInProgress,
      taskTotal: taskTotal ?? this.taskTotal,
      teamCount: teamCount ?? this.teamCount,
      userActive: userActive ?? this.userActive,
    );
  }

  AdminStats copyWithWrapped({
    Wrapped<int?>? departmentCount,
    Wrapped<int?>? taskClosed,
    Wrapped<int?>? taskInProgress,
    Wrapped<int?>? taskTotal,
    Wrapped<int?>? teamCount,
    Wrapped<int?>? userActive,
  }) {
    return AdminStats(
      departmentCount: (departmentCount != null
          ? departmentCount.value
          : this.departmentCount),
      taskClosed: (taskClosed != null ? taskClosed.value : this.taskClosed),
      taskInProgress: (taskInProgress != null
          ? taskInProgress.value
          : this.taskInProgress),
      taskTotal: (taskTotal != null ? taskTotal.value : this.taskTotal),
      teamCount: (teamCount != null ? teamCount.value : this.teamCount),
      userActive: (userActive != null ? userActive.value : this.userActive),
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
class ApiResponseAdminStats {
  const ApiResponseAdminStats({this.data, this.error, this.success});

  factory ApiResponseAdminStats.fromJson(Map<String, dynamic> json) =>
      _$ApiResponseAdminStatsFromJson(json);

  static const toJsonFactory = _$ApiResponseAdminStatsToJson;
  Map<String, dynamic> toJson() => _$ApiResponseAdminStatsToJson(this);

  @JsonKey(name: 'data')
  final AdminStats? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponseAdminStatsFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseAdminStats &&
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

extension $ApiResponseAdminStatsExtension on ApiResponseAdminStats {
  ApiResponseAdminStats copyWith({
    AdminStats? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponseAdminStats(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseAdminStats copyWithWrapped({
    Wrapped<AdminStats?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponseAdminStats(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponseCalendarMonth {
  const ApiResponseCalendarMonth({this.data, this.error, this.success});

  factory ApiResponseCalendarMonth.fromJson(Map<String, dynamic> json) =>
      _$ApiResponseCalendarMonthFromJson(json);

  static const toJsonFactory = _$ApiResponseCalendarMonthToJson;
  Map<String, dynamic> toJson() => _$ApiResponseCalendarMonthToJson(this);

  @JsonKey(name: 'data')
  final CalendarMonth? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponseCalendarMonthFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseCalendarMonth &&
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

extension $ApiResponseCalendarMonthExtension on ApiResponseCalendarMonth {
  ApiResponseCalendarMonth copyWith({
    CalendarMonth? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponseCalendarMonth(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseCalendarMonth copyWithWrapped({
    Wrapped<CalendarMonth?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponseCalendarMonth(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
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
class ApiResponseDepartmentView {
  const ApiResponseDepartmentView({this.data, this.error, this.success});

  factory ApiResponseDepartmentView.fromJson(Map<String, dynamic> json) =>
      _$ApiResponseDepartmentViewFromJson(json);

  static const toJsonFactory = _$ApiResponseDepartmentViewToJson;
  Map<String, dynamic> toJson() => _$ApiResponseDepartmentViewToJson(this);

  @JsonKey(name: 'data')
  final DepartmentView? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponseDepartmentViewFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseDepartmentView &&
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

extension $ApiResponseDepartmentViewExtension on ApiResponseDepartmentView {
  ApiResponseDepartmentView copyWith({
    DepartmentView? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponseDepartmentView(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseDepartmentView copyWithWrapped({
    Wrapped<DepartmentView?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponseDepartmentView(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponseHomePanels {
  const ApiResponseHomePanels({this.data, this.error, this.success});

  factory ApiResponseHomePanels.fromJson(Map<String, dynamic> json) =>
      _$ApiResponseHomePanelsFromJson(json);

  static const toJsonFactory = _$ApiResponseHomePanelsToJson;
  Map<String, dynamic> toJson() => _$ApiResponseHomePanelsToJson(this);

  @JsonKey(name: 'data')
  final HomePanels? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponseHomePanelsFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseHomePanels &&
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

extension $ApiResponseHomePanelsExtension on ApiResponseHomePanels {
  ApiResponseHomePanels copyWith({
    HomePanels? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponseHomePanels(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseHomePanels copyWithWrapped({
    Wrapped<HomePanels?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponseHomePanels(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponseInsightView {
  const ApiResponseInsightView({this.data, this.error, this.success});

  factory ApiResponseInsightView.fromJson(Map<String, dynamic> json) =>
      _$ApiResponseInsightViewFromJson(json);

  static const toJsonFactory = _$ApiResponseInsightViewToJson;
  Map<String, dynamic> toJson() => _$ApiResponseInsightViewToJson(this);

  @JsonKey(name: 'data')
  final InsightView? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponseInsightViewFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseInsightView &&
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

extension $ApiResponseInsightViewExtension on ApiResponseInsightView {
  ApiResponseInsightView copyWith({
    InsightView? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponseInsightView(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseInsightView copyWithWrapped({
    Wrapped<InsightView?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponseInsightView(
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
class ApiResponseListDepartmentView {
  const ApiResponseListDepartmentView({this.data, this.error, this.success});

  factory ApiResponseListDepartmentView.fromJson(Map<String, dynamic> json) =>
      _$ApiResponseListDepartmentViewFromJson(json);

  static const toJsonFactory = _$ApiResponseListDepartmentViewToJson;
  Map<String, dynamic> toJson() => _$ApiResponseListDepartmentViewToJson(this);

  @JsonKey(name: 'data', defaultValue: <DepartmentView>[])
  final List<DepartmentView>? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponseListDepartmentViewFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseListDepartmentView &&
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

extension $ApiResponseListDepartmentViewExtension
    on ApiResponseListDepartmentView {
  ApiResponseListDepartmentView copyWith({
    List<DepartmentView>? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponseListDepartmentView(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseListDepartmentView copyWithWrapped({
    Wrapped<List<DepartmentView>?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponseListDepartmentView(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponseListJobTitleItem {
  const ApiResponseListJobTitleItem({this.data, this.error, this.success});

  factory ApiResponseListJobTitleItem.fromJson(Map<String, dynamic> json) =>
      _$ApiResponseListJobTitleItemFromJson(json);

  static const toJsonFactory = _$ApiResponseListJobTitleItemToJson;
  Map<String, dynamic> toJson() => _$ApiResponseListJobTitleItemToJson(this);

  @JsonKey(name: 'data', defaultValue: <JobTitleItem>[])
  final List<JobTitleItem>? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponseListJobTitleItemFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseListJobTitleItem &&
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

extension $ApiResponseListJobTitleItemExtension on ApiResponseListJobTitleItem {
  ApiResponseListJobTitleItem copyWith({
    List<JobTitleItem>? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponseListJobTitleItem(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseListJobTitleItem copyWithWrapped({
    Wrapped<List<JobTitleItem>?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponseListJobTitleItem(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponseListJournalEntryView {
  const ApiResponseListJournalEntryView({this.data, this.error, this.success});

  factory ApiResponseListJournalEntryView.fromJson(Map<String, dynamic> json) =>
      _$ApiResponseListJournalEntryViewFromJson(json);

  static const toJsonFactory = _$ApiResponseListJournalEntryViewToJson;
  Map<String, dynamic> toJson() =>
      _$ApiResponseListJournalEntryViewToJson(this);

  @JsonKey(name: 'data', defaultValue: <JournalEntryView>[])
  final List<JournalEntryView>? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponseListJournalEntryViewFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseListJournalEntryView &&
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

extension $ApiResponseListJournalEntryViewExtension
    on ApiResponseListJournalEntryView {
  ApiResponseListJournalEntryView copyWith({
    List<JournalEntryView>? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponseListJournalEntryView(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseListJournalEntryView copyWithWrapped({
    Wrapped<List<JournalEntryView>?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponseListJournalEntryView(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponseListJournalSummary {
  const ApiResponseListJournalSummary({this.data, this.error, this.success});

  factory ApiResponseListJournalSummary.fromJson(Map<String, dynamic> json) =>
      _$ApiResponseListJournalSummaryFromJson(json);

  static const toJsonFactory = _$ApiResponseListJournalSummaryToJson;
  Map<String, dynamic> toJson() => _$ApiResponseListJournalSummaryToJson(this);

  @JsonKey(name: 'data', defaultValue: <JournalSummary>[])
  final List<JournalSummary>? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponseListJournalSummaryFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseListJournalSummary &&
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

extension $ApiResponseListJournalSummaryExtension
    on ApiResponseListJournalSummary {
  ApiResponseListJournalSummary copyWith({
    List<JournalSummary>? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponseListJournalSummary(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseListJournalSummary copyWithWrapped({
    Wrapped<List<JournalSummary>?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponseListJournalSummary(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponseListLabeled {
  const ApiResponseListLabeled({this.data, this.error, this.success});

  factory ApiResponseListLabeled.fromJson(Map<String, dynamic> json) =>
      _$ApiResponseListLabeledFromJson(json);

  static const toJsonFactory = _$ApiResponseListLabeledToJson;
  Map<String, dynamic> toJson() => _$ApiResponseListLabeledToJson(this);

  @JsonKey(name: 'data', defaultValue: <Labeled>[])
  final List<Labeled>? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponseListLabeledFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseListLabeled &&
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

extension $ApiResponseListLabeledExtension on ApiResponseListLabeled {
  ApiResponseListLabeled copyWith({
    List<Labeled>? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponseListLabeled(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseListLabeled copyWithWrapped({
    Wrapped<List<Labeled>?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponseListLabeled(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponseListString {
  const ApiResponseListString({this.data, this.error, this.success});

  factory ApiResponseListString.fromJson(Map<String, dynamic> json) =>
      _$ApiResponseListStringFromJson(json);

  static const toJsonFactory = _$ApiResponseListStringToJson;
  Map<String, dynamic> toJson() => _$ApiResponseListStringToJson(this);

  @JsonKey(name: 'data', defaultValue: <String>[])
  final List<String>? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponseListStringFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseListString &&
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

extension $ApiResponseListStringExtension on ApiResponseListString {
  ApiResponseListString copyWith({
    List<String>? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponseListString(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseListString copyWithWrapped({
    Wrapped<List<String>?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponseListString(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponseListTaskView {
  const ApiResponseListTaskView({this.data, this.error, this.success});

  factory ApiResponseListTaskView.fromJson(Map<String, dynamic> json) =>
      _$ApiResponseListTaskViewFromJson(json);

  static const toJsonFactory = _$ApiResponseListTaskViewToJson;
  Map<String, dynamic> toJson() => _$ApiResponseListTaskViewToJson(this);

  @JsonKey(name: 'data', defaultValue: <TaskView>[])
  final List<TaskView>? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponseListTaskViewFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseListTaskView &&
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

extension $ApiResponseListTaskViewExtension on ApiResponseListTaskView {
  ApiResponseListTaskView copyWith({
    List<TaskView>? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponseListTaskView(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseListTaskView copyWithWrapped({
    Wrapped<List<TaskView>?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponseListTaskView(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponseListTeamView {
  const ApiResponseListTeamView({this.data, this.error, this.success});

  factory ApiResponseListTeamView.fromJson(Map<String, dynamic> json) =>
      _$ApiResponseListTeamViewFromJson(json);

  static const toJsonFactory = _$ApiResponseListTeamViewToJson;
  Map<String, dynamic> toJson() => _$ApiResponseListTeamViewToJson(this);

  @JsonKey(name: 'data', defaultValue: <TeamView>[])
  final List<TeamView>? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponseListTeamViewFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseListTeamView &&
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

extension $ApiResponseListTeamViewExtension on ApiResponseListTeamView {
  ApiResponseListTeamView copyWith({
    List<TeamView>? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponseListTeamView(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseListTeamView copyWithWrapped({
    Wrapped<List<TeamView>?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponseListTeamView(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponseListUserSummary {
  const ApiResponseListUserSummary({this.data, this.error, this.success});

  factory ApiResponseListUserSummary.fromJson(Map<String, dynamic> json) =>
      _$ApiResponseListUserSummaryFromJson(json);

  static const toJsonFactory = _$ApiResponseListUserSummaryToJson;
  Map<String, dynamic> toJson() => _$ApiResponseListUserSummaryToJson(this);

  @JsonKey(name: 'data', defaultValue: <UserSummary>[])
  final List<UserSummary>? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponseListUserSummaryFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseListUserSummary &&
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

extension $ApiResponseListUserSummaryExtension on ApiResponseListUserSummary {
  ApiResponseListUserSummary copyWith({
    List<UserSummary>? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponseListUserSummary(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseListUserSummary copyWithWrapped({
    Wrapped<List<UserSummary>?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponseListUserSummary(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponseLoginResponse {
  const ApiResponseLoginResponse({this.data, this.error, this.success});

  factory ApiResponseLoginResponse.fromJson(Map<String, dynamic> json) =>
      _$ApiResponseLoginResponseFromJson(json);

  static const toJsonFactory = _$ApiResponseLoginResponseToJson;
  Map<String, dynamic> toJson() => _$ApiResponseLoginResponseToJson(this);

  @JsonKey(name: 'data')
  final LoginResponse? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponseLoginResponseFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseLoginResponse &&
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

extension $ApiResponseLoginResponseExtension on ApiResponseLoginResponse {
  ApiResponseLoginResponse copyWith({
    LoginResponse? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponseLoginResponse(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseLoginResponse copyWithWrapped({
    Wrapped<LoginResponse?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponseLoginResponse(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponseOrgNode {
  const ApiResponseOrgNode({this.data, this.error, this.success});

  factory ApiResponseOrgNode.fromJson(Map<String, dynamic> json) =>
      _$ApiResponseOrgNodeFromJson(json);

  static const toJsonFactory = _$ApiResponseOrgNodeToJson;
  Map<String, dynamic> toJson() => _$ApiResponseOrgNodeToJson(this);

  @JsonKey(name: 'data')
  final OrgNode? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponseOrgNodeFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseOrgNode &&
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

extension $ApiResponseOrgNodeExtension on ApiResponseOrgNode {
  ApiResponseOrgNode copyWith({OrgNode? data, ApiError? error, bool? success}) {
    return ApiResponseOrgNode(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseOrgNode copyWithWrapped({
    Wrapped<OrgNode?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponseOrgNode(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponseProfileStats {
  const ApiResponseProfileStats({this.data, this.error, this.success});

  factory ApiResponseProfileStats.fromJson(Map<String, dynamic> json) =>
      _$ApiResponseProfileStatsFromJson(json);

  static const toJsonFactory = _$ApiResponseProfileStatsToJson;
  Map<String, dynamic> toJson() => _$ApiResponseProfileStatsToJson(this);

  @JsonKey(name: 'data')
  final ProfileStats? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponseProfileStatsFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseProfileStats &&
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

extension $ApiResponseProfileStatsExtension on ApiResponseProfileStats {
  ApiResponseProfileStats copyWith({
    ProfileStats? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponseProfileStats(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseProfileStats copyWithWrapped({
    Wrapped<ProfileStats?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponseProfileStats(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponseProfileView {
  const ApiResponseProfileView({this.data, this.error, this.success});

  factory ApiResponseProfileView.fromJson(Map<String, dynamic> json) =>
      _$ApiResponseProfileViewFromJson(json);

  static const toJsonFactory = _$ApiResponseProfileViewToJson;
  Map<String, dynamic> toJson() => _$ApiResponseProfileViewToJson(this);

  @JsonKey(name: 'data')
  final ProfileView? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponseProfileViewFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseProfileView &&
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

extension $ApiResponseProfileViewExtension on ApiResponseProfileView {
  ApiResponseProfileView copyWith({
    ProfileView? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponseProfileView(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseProfileView copyWithWrapped({
    Wrapped<ProfileView?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponseProfileView(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponseTaskView {
  const ApiResponseTaskView({this.data, this.error, this.success});

  factory ApiResponseTaskView.fromJson(Map<String, dynamic> json) =>
      _$ApiResponseTaskViewFromJson(json);

  static const toJsonFactory = _$ApiResponseTaskViewToJson;
  Map<String, dynamic> toJson() => _$ApiResponseTaskViewToJson(this);

  @JsonKey(name: 'data')
  final TaskView? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponseTaskViewFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseTaskView &&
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

extension $ApiResponseTaskViewExtension on ApiResponseTaskView {
  ApiResponseTaskView copyWith({
    TaskView? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponseTaskView(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseTaskView copyWithWrapped({
    Wrapped<TaskView?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponseTaskView(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponseTeamView {
  const ApiResponseTeamView({this.data, this.error, this.success});

  factory ApiResponseTeamView.fromJson(Map<String, dynamic> json) =>
      _$ApiResponseTeamViewFromJson(json);

  static const toJsonFactory = _$ApiResponseTeamViewToJson;
  Map<String, dynamic> toJson() => _$ApiResponseTeamViewToJson(this);

  @JsonKey(name: 'data')
  final TeamView? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponseTeamViewFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseTeamView &&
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

extension $ApiResponseTeamViewExtension on ApiResponseTeamView {
  ApiResponseTeamView copyWith({
    TeamView? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponseTeamView(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseTeamView copyWithWrapped({
    Wrapped<TeamView?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponseTeamView(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponseUserSummary {
  const ApiResponseUserSummary({this.data, this.error, this.success});

  factory ApiResponseUserSummary.fromJson(Map<String, dynamic> json) =>
      _$ApiResponseUserSummaryFromJson(json);

  static const toJsonFactory = _$ApiResponseUserSummaryToJson;
  Map<String, dynamic> toJson() => _$ApiResponseUserSummaryToJson(this);

  @JsonKey(name: 'data')
  final UserSummary? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponseUserSummaryFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseUserSummary &&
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

extension $ApiResponseUserSummaryExtension on ApiResponseUserSummary {
  ApiResponseUserSummary copyWith({
    UserSummary? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponseUserSummary(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseUserSummary copyWithWrapped({
    Wrapped<UserSummary?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponseUserSummary(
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
class CalendarDay {
  const CalendarDay({this.date, this.tasks});

  factory CalendarDay.fromJson(Map<String, dynamic> json) =>
      _$CalendarDayFromJson(json);

  static const toJsonFactory = _$CalendarDayToJson;
  Map<String, dynamic> toJson() => _$CalendarDayToJson(this);

  @JsonKey(name: 'date')
  final String? date;
  @JsonKey(name: 'tasks', defaultValue: <TaskView>[])
  final List<TaskView>? tasks;
  static const fromJsonFactory = _$CalendarDayFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is CalendarDay &&
            (identical(other.date, date) ||
                const DeepCollectionEquality().equals(other.date, date)) &&
            (identical(other.tasks, tasks) ||
                const DeepCollectionEquality().equals(other.tasks, tasks)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(date) ^
      const DeepCollectionEquality().hash(tasks) ^
      runtimeType.hashCode;
}

extension $CalendarDayExtension on CalendarDay {
  CalendarDay copyWith({String? date, List<TaskView>? tasks}) {
    return CalendarDay(date: date ?? this.date, tasks: tasks ?? this.tasks);
  }

  CalendarDay copyWithWrapped({
    Wrapped<String?>? date,
    Wrapped<List<TaskView>?>? tasks,
  }) {
    return CalendarDay(
      date: (date != null ? date.value : this.date),
      tasks: (tasks != null ? tasks.value : this.tasks),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class CalendarMonth {
  const CalendarMonth({this.days, this.month, this.year});

  factory CalendarMonth.fromJson(Map<String, dynamic> json) =>
      _$CalendarMonthFromJson(json);

  static const toJsonFactory = _$CalendarMonthToJson;
  Map<String, dynamic> toJson() => _$CalendarMonthToJson(this);

  @JsonKey(name: 'days', defaultValue: <CalendarDay>[])
  final List<CalendarDay>? days;
  @JsonKey(name: 'month')
  final int? month;
  @JsonKey(name: 'year')
  final int? year;
  static const fromJsonFactory = _$CalendarMonthFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is CalendarMonth &&
            (identical(other.days, days) ||
                const DeepCollectionEquality().equals(other.days, days)) &&
            (identical(other.month, month) ||
                const DeepCollectionEquality().equals(other.month, month)) &&
            (identical(other.year, year) ||
                const DeepCollectionEquality().equals(other.year, year)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(days) ^
      const DeepCollectionEquality().hash(month) ^
      const DeepCollectionEquality().hash(year) ^
      runtimeType.hashCode;
}

extension $CalendarMonthExtension on CalendarMonth {
  CalendarMonth copyWith({List<CalendarDay>? days, int? month, int? year}) {
    return CalendarMonth(
      days: days ?? this.days,
      month: month ?? this.month,
      year: year ?? this.year,
    );
  }

  CalendarMonth copyWithWrapped({
    Wrapped<List<CalendarDay>?>? days,
    Wrapped<int?>? month,
    Wrapped<int?>? year,
  }) {
    return CalendarMonth(
      days: (days != null ? days.value : this.days),
      month: (month != null ? month.value : this.month),
      year: (year != null ? year.value : this.year),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class CreateTaskRequest {
  const CreateTaskRequest({
    this.assigneeIds,
    this.detail,
    this.endTime,
    required this.name,
    required this.priority,
    this.startTime,
  });

  factory CreateTaskRequest.fromJson(Map<String, dynamic> json) =>
      _$CreateTaskRequestFromJson(json);

  static const toJsonFactory = _$CreateTaskRequestToJson;
  Map<String, dynamic> toJson() => _$CreateTaskRequestToJson(this);

  @JsonKey(name: 'assigneeIds', defaultValue: <int>[])
  final List<int>? assigneeIds;
  @JsonKey(name: 'detail')
  final String? detail;
  @JsonKey(name: 'endTime')
  final DateTime? endTime;
  @JsonKey(name: 'name')
  final String name;
  @JsonKey(name: 'priority')
  final String priority;
  @JsonKey(name: 'startTime')
  final DateTime? startTime;
  static const fromJsonFactory = _$CreateTaskRequestFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is CreateTaskRequest &&
            (identical(other.assigneeIds, assigneeIds) ||
                const DeepCollectionEquality().equals(
                  other.assigneeIds,
                  assigneeIds,
                )) &&
            (identical(other.detail, detail) ||
                const DeepCollectionEquality().equals(other.detail, detail)) &&
            (identical(other.endTime, endTime) ||
                const DeepCollectionEquality().equals(
                  other.endTime,
                  endTime,
                )) &&
            (identical(other.name, name) ||
                const DeepCollectionEquality().equals(other.name, name)) &&
            (identical(other.priority, priority) ||
                const DeepCollectionEquality().equals(
                  other.priority,
                  priority,
                )) &&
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
      const DeepCollectionEquality().hash(assigneeIds) ^
      const DeepCollectionEquality().hash(detail) ^
      const DeepCollectionEquality().hash(endTime) ^
      const DeepCollectionEquality().hash(name) ^
      const DeepCollectionEquality().hash(priority) ^
      const DeepCollectionEquality().hash(startTime) ^
      runtimeType.hashCode;
}

extension $CreateTaskRequestExtension on CreateTaskRequest {
  CreateTaskRequest copyWith({
    List<int>? assigneeIds,
    String? detail,
    DateTime? endTime,
    String? name,
    String? priority,
    DateTime? startTime,
  }) {
    return CreateTaskRequest(
      assigneeIds: assigneeIds ?? this.assigneeIds,
      detail: detail ?? this.detail,
      endTime: endTime ?? this.endTime,
      name: name ?? this.name,
      priority: priority ?? this.priority,
      startTime: startTime ?? this.startTime,
    );
  }

  CreateTaskRequest copyWithWrapped({
    Wrapped<List<int>?>? assigneeIds,
    Wrapped<String?>? detail,
    Wrapped<DateTime?>? endTime,
    Wrapped<String>? name,
    Wrapped<String>? priority,
    Wrapped<DateTime?>? startTime,
  }) {
    return CreateTaskRequest(
      assigneeIds: (assigneeIds != null ? assigneeIds.value : this.assigneeIds),
      detail: (detail != null ? detail.value : this.detail),
      endTime: (endTime != null ? endTime.value : this.endTime),
      name: (name != null ? name.value : this.name),
      priority: (priority != null ? priority.value : this.priority),
      startTime: (startTime != null ? startTime.value : this.startTime),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class CreateUserRequest {
  const CreateUserRequest({
    this.age,
    this.avatarUrl,
    this.departmentIds,
    this.jobTitle,
    this.mbti,
    required this.name,
    required this.password,
    required this.position,
    this.teamIds,
    required this.username,
  });

  factory CreateUserRequest.fromJson(Map<String, dynamic> json) =>
      _$CreateUserRequestFromJson(json);

  static const toJsonFactory = _$CreateUserRequestToJson;
  Map<String, dynamic> toJson() => _$CreateUserRequestToJson(this);

  @JsonKey(name: 'age')
  final int? age;
  @JsonKey(name: 'avatarUrl')
  final String? avatarUrl;
  @JsonKey(name: 'departmentIds', defaultValue: <int>[])
  final List<int>? departmentIds;
  @JsonKey(name: 'jobTitle')
  final String? jobTitle;
  @JsonKey(name: 'mbti')
  final String? mbti;
  @JsonKey(name: 'name')
  final String name;
  @JsonKey(name: 'password')
  final String password;
  @JsonKey(name: 'position')
  final String position;
  @JsonKey(name: 'teamIds', defaultValue: <int>[])
  final List<int>? teamIds;
  @JsonKey(name: 'username')
  final String username;
  static const fromJsonFactory = _$CreateUserRequestFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is CreateUserRequest &&
            (identical(other.age, age) ||
                const DeepCollectionEquality().equals(other.age, age)) &&
            (identical(other.avatarUrl, avatarUrl) ||
                const DeepCollectionEquality().equals(
                  other.avatarUrl,
                  avatarUrl,
                )) &&
            (identical(other.departmentIds, departmentIds) ||
                const DeepCollectionEquality().equals(
                  other.departmentIds,
                  departmentIds,
                )) &&
            (identical(other.jobTitle, jobTitle) ||
                const DeepCollectionEquality().equals(
                  other.jobTitle,
                  jobTitle,
                )) &&
            (identical(other.mbti, mbti) ||
                const DeepCollectionEquality().equals(other.mbti, mbti)) &&
            (identical(other.name, name) ||
                const DeepCollectionEquality().equals(other.name, name)) &&
            (identical(other.password, password) ||
                const DeepCollectionEquality().equals(
                  other.password,
                  password,
                )) &&
            (identical(other.position, position) ||
                const DeepCollectionEquality().equals(
                  other.position,
                  position,
                )) &&
            (identical(other.teamIds, teamIds) ||
                const DeepCollectionEquality().equals(
                  other.teamIds,
                  teamIds,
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
      const DeepCollectionEquality().hash(avatarUrl) ^
      const DeepCollectionEquality().hash(departmentIds) ^
      const DeepCollectionEquality().hash(jobTitle) ^
      const DeepCollectionEquality().hash(mbti) ^
      const DeepCollectionEquality().hash(name) ^
      const DeepCollectionEquality().hash(password) ^
      const DeepCollectionEquality().hash(position) ^
      const DeepCollectionEquality().hash(teamIds) ^
      const DeepCollectionEquality().hash(username) ^
      runtimeType.hashCode;
}

extension $CreateUserRequestExtension on CreateUserRequest {
  CreateUserRequest copyWith({
    int? age,
    String? avatarUrl,
    List<int>? departmentIds,
    String? jobTitle,
    String? mbti,
    String? name,
    String? password,
    String? position,
    List<int>? teamIds,
    String? username,
  }) {
    return CreateUserRequest(
      age: age ?? this.age,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      departmentIds: departmentIds ?? this.departmentIds,
      jobTitle: jobTitle ?? this.jobTitle,
      mbti: mbti ?? this.mbti,
      name: name ?? this.name,
      password: password ?? this.password,
      position: position ?? this.position,
      teamIds: teamIds ?? this.teamIds,
      username: username ?? this.username,
    );
  }

  CreateUserRequest copyWithWrapped({
    Wrapped<int?>? age,
    Wrapped<String?>? avatarUrl,
    Wrapped<List<int>?>? departmentIds,
    Wrapped<String?>? jobTitle,
    Wrapped<String?>? mbti,
    Wrapped<String>? name,
    Wrapped<String>? password,
    Wrapped<String>? position,
    Wrapped<List<int>?>? teamIds,
    Wrapped<String>? username,
  }) {
    return CreateUserRequest(
      age: (age != null ? age.value : this.age),
      avatarUrl: (avatarUrl != null ? avatarUrl.value : this.avatarUrl),
      departmentIds: (departmentIds != null
          ? departmentIds.value
          : this.departmentIds),
      jobTitle: (jobTitle != null ? jobTitle.value : this.jobTitle),
      mbti: (mbti != null ? mbti.value : this.mbti),
      name: (name != null ? name.value : this.name),
      password: (password != null ? password.value : this.password),
      position: (position != null ? position.value : this.position),
      teamIds: (teamIds != null ? teamIds.value : this.teamIds),
      username: (username != null ? username.value : this.username),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class CurrentUser {
  const CurrentUser({
    this.age,
    this.avatarUrl,
    this.departments,
    this.id,
    this.jobTitle,
    this.mbti,
    this.name,
    this.position,
    this.teams,
    this.username,
  });

  factory CurrentUser.fromJson(Map<String, dynamic> json) =>
      _$CurrentUserFromJson(json);

  static const toJsonFactory = _$CurrentUserToJson;
  Map<String, dynamic> toJson() => _$CurrentUserToJson(this);

  @JsonKey(name: 'age')
  final int? age;
  @JsonKey(name: 'avatarUrl')
  final String? avatarUrl;
  @JsonKey(name: 'departments', defaultValue: <String>[])
  final List<String>? departments;
  @JsonKey(name: 'id')
  final int? id;
  @JsonKey(name: 'jobTitle')
  final String? jobTitle;
  @JsonKey(name: 'mbti')
  final String? mbti;
  @JsonKey(name: 'name')
  final String? name;
  @JsonKey(name: 'position')
  final String? position;
  @JsonKey(name: 'teams', defaultValue: <String>[])
  final List<String>? teams;
  @JsonKey(name: 'username')
  final String? username;
  static const fromJsonFactory = _$CurrentUserFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is CurrentUser &&
            (identical(other.age, age) ||
                const DeepCollectionEquality().equals(other.age, age)) &&
            (identical(other.avatarUrl, avatarUrl) ||
                const DeepCollectionEquality().equals(
                  other.avatarUrl,
                  avatarUrl,
                )) &&
            (identical(other.departments, departments) ||
                const DeepCollectionEquality().equals(
                  other.departments,
                  departments,
                )) &&
            (identical(other.id, id) ||
                const DeepCollectionEquality().equals(other.id, id)) &&
            (identical(other.jobTitle, jobTitle) ||
                const DeepCollectionEquality().equals(
                  other.jobTitle,
                  jobTitle,
                )) &&
            (identical(other.mbti, mbti) ||
                const DeepCollectionEquality().equals(other.mbti, mbti)) &&
            (identical(other.name, name) ||
                const DeepCollectionEquality().equals(other.name, name)) &&
            (identical(other.position, position) ||
                const DeepCollectionEquality().equals(
                  other.position,
                  position,
                )) &&
            (identical(other.teams, teams) ||
                const DeepCollectionEquality().equals(other.teams, teams)) &&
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
      const DeepCollectionEquality().hash(avatarUrl) ^
      const DeepCollectionEquality().hash(departments) ^
      const DeepCollectionEquality().hash(id) ^
      const DeepCollectionEquality().hash(jobTitle) ^
      const DeepCollectionEquality().hash(mbti) ^
      const DeepCollectionEquality().hash(name) ^
      const DeepCollectionEquality().hash(position) ^
      const DeepCollectionEquality().hash(teams) ^
      const DeepCollectionEquality().hash(username) ^
      runtimeType.hashCode;
}

extension $CurrentUserExtension on CurrentUser {
  CurrentUser copyWith({
    int? age,
    String? avatarUrl,
    List<String>? departments,
    int? id,
    String? jobTitle,
    String? mbti,
    String? name,
    String? position,
    List<String>? teams,
    String? username,
  }) {
    return CurrentUser(
      age: age ?? this.age,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      departments: departments ?? this.departments,
      id: id ?? this.id,
      jobTitle: jobTitle ?? this.jobTitle,
      mbti: mbti ?? this.mbti,
      name: name ?? this.name,
      position: position ?? this.position,
      teams: teams ?? this.teams,
      username: username ?? this.username,
    );
  }

  CurrentUser copyWithWrapped({
    Wrapped<int?>? age,
    Wrapped<String?>? avatarUrl,
    Wrapped<List<String>?>? departments,
    Wrapped<int?>? id,
    Wrapped<String?>? jobTitle,
    Wrapped<String?>? mbti,
    Wrapped<String?>? name,
    Wrapped<String?>? position,
    Wrapped<List<String>?>? teams,
    Wrapped<String?>? username,
  }) {
    return CurrentUser(
      age: (age != null ? age.value : this.age),
      avatarUrl: (avatarUrl != null ? avatarUrl.value : this.avatarUrl),
      departments: (departments != null ? departments.value : this.departments),
      id: (id != null ? id.value : this.id),
      jobTitle: (jobTitle != null ? jobTitle.value : this.jobTitle),
      mbti: (mbti != null ? mbti.value : this.mbti),
      name: (name != null ? name.value : this.name),
      position: (position != null ? position.value : this.position),
      teams: (teams != null ? teams.value : this.teams),
      username: (username != null ? username.value : this.username),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class DayCount {
  const DayCount({this.count, this.date});

  factory DayCount.fromJson(Map<String, dynamic> json) =>
      _$DayCountFromJson(json);

  static const toJsonFactory = _$DayCountToJson;
  Map<String, dynamic> toJson() => _$DayCountToJson(this);

  @JsonKey(name: 'count')
  final int? count;
  @JsonKey(name: 'date')
  final String? date;
  static const fromJsonFactory = _$DayCountFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is DayCount &&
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

extension $DayCountExtension on DayCount {
  DayCount copyWith({int? count, String? date}) {
    return DayCount(count: count ?? this.count, date: date ?? this.date);
  }

  DayCount copyWithWrapped({Wrapped<int?>? count, Wrapped<String?>? date}) {
    return DayCount(
      count: (count != null ? count.value : this.count),
      date: (date != null ? date.value : this.date),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class DepartmentView {
  const DepartmentView({
    this.id,
    this.leaderId,
    this.leaderName,
    this.members,
    this.name,
  });

  factory DepartmentView.fromJson(Map<String, dynamic> json) =>
      _$DepartmentViewFromJson(json);

  static const toJsonFactory = _$DepartmentViewToJson;
  Map<String, dynamic> toJson() => _$DepartmentViewToJson(this);

  @JsonKey(name: 'id')
  final int? id;
  @JsonKey(name: 'leaderId')
  final int? leaderId;
  @JsonKey(name: 'leaderName')
  final String? leaderName;
  @JsonKey(name: 'members', defaultValue: <NamedRef>[])
  final List<NamedRef>? members;
  @JsonKey(name: 'name')
  final String? name;
  static const fromJsonFactory = _$DepartmentViewFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is DepartmentView &&
            (identical(other.id, id) ||
                const DeepCollectionEquality().equals(other.id, id)) &&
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
            (identical(other.members, members) ||
                const DeepCollectionEquality().equals(
                  other.members,
                  members,
                )) &&
            (identical(other.name, name) ||
                const DeepCollectionEquality().equals(other.name, name)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(id) ^
      const DeepCollectionEquality().hash(leaderId) ^
      const DeepCollectionEquality().hash(leaderName) ^
      const DeepCollectionEquality().hash(members) ^
      const DeepCollectionEquality().hash(name) ^
      runtimeType.hashCode;
}

extension $DepartmentViewExtension on DepartmentView {
  DepartmentView copyWith({
    int? id,
    int? leaderId,
    String? leaderName,
    List<NamedRef>? members,
    String? name,
  }) {
    return DepartmentView(
      id: id ?? this.id,
      leaderId: leaderId ?? this.leaderId,
      leaderName: leaderName ?? this.leaderName,
      members: members ?? this.members,
      name: name ?? this.name,
    );
  }

  DepartmentView copyWithWrapped({
    Wrapped<int?>? id,
    Wrapped<int?>? leaderId,
    Wrapped<String?>? leaderName,
    Wrapped<List<NamedRef>?>? members,
    Wrapped<String?>? name,
  }) {
    return DepartmentView(
      id: (id != null ? id.value : this.id),
      leaderId: (leaderId != null ? leaderId.value : this.leaderId),
      leaderName: (leaderName != null ? leaderName.value : this.leaderName),
      members: (members != null ? members.value : this.members),
      name: (name != null ? name.value : this.name),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class HeatCell {
  const HeatCell({this.count, this.date});

  factory HeatCell.fromJson(Map<String, dynamic> json) =>
      _$HeatCellFromJson(json);

  static const toJsonFactory = _$HeatCellToJson;
  Map<String, dynamic> toJson() => _$HeatCellToJson(this);

  @JsonKey(name: 'count')
  final int? count;
  @JsonKey(name: 'date')
  final String? date;
  static const fromJsonFactory = _$HeatCellFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is HeatCell &&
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

extension $HeatCellExtension on HeatCell {
  HeatCell copyWith({int? count, String? date}) {
    return HeatCell(count: count ?? this.count, date: date ?? this.date);
  }

  HeatCell copyWithWrapped({Wrapped<int?>? count, Wrapped<String?>? date}) {
    return HeatCell(
      count: (count != null ? count.value : this.count),
      date: (date != null ? date.value : this.date),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class HomePanels {
  const HomePanels({
    this.createdHigh,
    this.createdLow,
    this.dispatchedHigh,
    this.dispatchedLow,
  });

  factory HomePanels.fromJson(Map<String, dynamic> json) =>
      _$HomePanelsFromJson(json);

  static const toJsonFactory = _$HomePanelsToJson;
  Map<String, dynamic> toJson() => _$HomePanelsToJson(this);

  @JsonKey(name: 'createdHigh', defaultValue: <TaskView>[])
  final List<TaskView>? createdHigh;
  @JsonKey(name: 'createdLow', defaultValue: <TaskView>[])
  final List<TaskView>? createdLow;
  @JsonKey(name: 'dispatchedHigh', defaultValue: <TaskView>[])
  final List<TaskView>? dispatchedHigh;
  @JsonKey(name: 'dispatchedLow', defaultValue: <TaskView>[])
  final List<TaskView>? dispatchedLow;
  static const fromJsonFactory = _$HomePanelsFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is HomePanels &&
            (identical(other.createdHigh, createdHigh) ||
                const DeepCollectionEquality().equals(
                  other.createdHigh,
                  createdHigh,
                )) &&
            (identical(other.createdLow, createdLow) ||
                const DeepCollectionEquality().equals(
                  other.createdLow,
                  createdLow,
                )) &&
            (identical(other.dispatchedHigh, dispatchedHigh) ||
                const DeepCollectionEquality().equals(
                  other.dispatchedHigh,
                  dispatchedHigh,
                )) &&
            (identical(other.dispatchedLow, dispatchedLow) ||
                const DeepCollectionEquality().equals(
                  other.dispatchedLow,
                  dispatchedLow,
                )));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(createdHigh) ^
      const DeepCollectionEquality().hash(createdLow) ^
      const DeepCollectionEquality().hash(dispatchedHigh) ^
      const DeepCollectionEquality().hash(dispatchedLow) ^
      runtimeType.hashCode;
}

extension $HomePanelsExtension on HomePanels {
  HomePanels copyWith({
    List<TaskView>? createdHigh,
    List<TaskView>? createdLow,
    List<TaskView>? dispatchedHigh,
    List<TaskView>? dispatchedLow,
  }) {
    return HomePanels(
      createdHigh: createdHigh ?? this.createdHigh,
      createdLow: createdLow ?? this.createdLow,
      dispatchedHigh: dispatchedHigh ?? this.dispatchedHigh,
      dispatchedLow: dispatchedLow ?? this.dispatchedLow,
    );
  }

  HomePanels copyWithWrapped({
    Wrapped<List<TaskView>?>? createdHigh,
    Wrapped<List<TaskView>?>? createdLow,
    Wrapped<List<TaskView>?>? dispatchedHigh,
    Wrapped<List<TaskView>?>? dispatchedLow,
  }) {
    return HomePanels(
      createdHigh: (createdHigh != null ? createdHigh.value : this.createdHigh),
      createdLow: (createdLow != null ? createdLow.value : this.createdLow),
      dispatchedHigh: (dispatchedHigh != null
          ? dispatchedHigh.value
          : this.dispatchedHigh),
      dispatchedLow: (dispatchedLow != null
          ? dispatchedLow.value
          : this.dispatchedLow),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class InsightView {
  const InsightView({
    this.objective,
    this.report,
    this.reportUnavailableReason,
  });

  factory InsightView.fromJson(Map<String, dynamic> json) =>
      _$InsightViewFromJson(json);

  static const toJsonFactory = _$InsightViewToJson;
  Map<String, dynamic> toJson() => _$InsightViewToJson(this);

  @JsonKey(name: 'objective')
  final ObjectiveData? objective;
  @JsonKey(name: 'report')
  final ReportView? report;
  @JsonKey(name: 'reportUnavailableReason')
  final String? reportUnavailableReason;
  static const fromJsonFactory = _$InsightViewFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is InsightView &&
            (identical(other.objective, objective) ||
                const DeepCollectionEquality().equals(
                  other.objective,
                  objective,
                )) &&
            (identical(other.report, report) ||
                const DeepCollectionEquality().equals(other.report, report)) &&
            (identical(
                  other.reportUnavailableReason,
                  reportUnavailableReason,
                ) ||
                const DeepCollectionEquality().equals(
                  other.reportUnavailableReason,
                  reportUnavailableReason,
                )));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(objective) ^
      const DeepCollectionEquality().hash(report) ^
      const DeepCollectionEquality().hash(reportUnavailableReason) ^
      runtimeType.hashCode;
}

extension $InsightViewExtension on InsightView {
  InsightView copyWith({
    ObjectiveData? objective,
    ReportView? report,
    String? reportUnavailableReason,
  }) {
    return InsightView(
      objective: objective ?? this.objective,
      report: report ?? this.report,
      reportUnavailableReason:
          reportUnavailableReason ?? this.reportUnavailableReason,
    );
  }

  InsightView copyWithWrapped({
    Wrapped<ObjectiveData?>? objective,
    Wrapped<ReportView?>? report,
    Wrapped<String?>? reportUnavailableReason,
  }) {
    return InsightView(
      objective: (objective != null ? objective.value : this.objective),
      report: (report != null ? report.value : this.report),
      reportUnavailableReason: (reportUnavailableReason != null
          ? reportUnavailableReason.value
          : this.reportUnavailableReason),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class JobTitleItem {
  const JobTitleItem({this.label, this.level, this.track});

  factory JobTitleItem.fromJson(Map<String, dynamic> json) =>
      _$JobTitleItemFromJson(json);

  static const toJsonFactory = _$JobTitleItemToJson;
  Map<String, dynamic> toJson() => _$JobTitleItemToJson(this);

  @JsonKey(name: 'label')
  final String? label;
  @JsonKey(name: 'level')
  final int? level;
  @JsonKey(name: 'track')
  final String? track;
  static const fromJsonFactory = _$JobTitleItemFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is JobTitleItem &&
            (identical(other.label, label) ||
                const DeepCollectionEquality().equals(other.label, label)) &&
            (identical(other.level, level) ||
                const DeepCollectionEquality().equals(other.level, level)) &&
            (identical(other.track, track) ||
                const DeepCollectionEquality().equals(other.track, track)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(label) ^
      const DeepCollectionEquality().hash(level) ^
      const DeepCollectionEquality().hash(track) ^
      runtimeType.hashCode;
}

extension $JobTitleItemExtension on JobTitleItem {
  JobTitleItem copyWith({String? label, int? level, String? track}) {
    return JobTitleItem(
      label: label ?? this.label,
      level: level ?? this.level,
      track: track ?? this.track,
    );
  }

  JobTitleItem copyWithWrapped({
    Wrapped<String?>? label,
    Wrapped<int?>? level,
    Wrapped<String?>? track,
  }) {
    return JobTitleItem(
      label: (label != null ? label.value : this.label),
      level: (level != null ? level.value : this.level),
      track: (track != null ? track.value : this.track),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class JournalEntryView {
  const JournalEntryView({
    this.content,
    this.createdAt,
    this.id,
    this.taskId,
    this.taskName,
  });

  factory JournalEntryView.fromJson(Map<String, dynamic> json) =>
      _$JournalEntryViewFromJson(json);

  static const toJsonFactory = _$JournalEntryViewToJson;
  Map<String, dynamic> toJson() => _$JournalEntryViewToJson(this);

  @JsonKey(name: 'content')
  final String? content;
  @JsonKey(name: 'createdAt')
  final DateTime? createdAt;
  @JsonKey(name: 'id')
  final int? id;
  @JsonKey(name: 'taskId')
  final int? taskId;
  @JsonKey(name: 'taskName')
  final String? taskName;
  static const fromJsonFactory = _$JournalEntryViewFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is JournalEntryView &&
            (identical(other.content, content) ||
                const DeepCollectionEquality().equals(
                  other.content,
                  content,
                )) &&
            (identical(other.createdAt, createdAt) ||
                const DeepCollectionEquality().equals(
                  other.createdAt,
                  createdAt,
                )) &&
            (identical(other.id, id) ||
                const DeepCollectionEquality().equals(other.id, id)) &&
            (identical(other.taskId, taskId) ||
                const DeepCollectionEquality().equals(other.taskId, taskId)) &&
            (identical(other.taskName, taskName) ||
                const DeepCollectionEquality().equals(
                  other.taskName,
                  taskName,
                )));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(content) ^
      const DeepCollectionEquality().hash(createdAt) ^
      const DeepCollectionEquality().hash(id) ^
      const DeepCollectionEquality().hash(taskId) ^
      const DeepCollectionEquality().hash(taskName) ^
      runtimeType.hashCode;
}

extension $JournalEntryViewExtension on JournalEntryView {
  JournalEntryView copyWith({
    String? content,
    DateTime? createdAt,
    int? id,
    int? taskId,
    String? taskName,
  }) {
    return JournalEntryView(
      content: content ?? this.content,
      createdAt: createdAt ?? this.createdAt,
      id: id ?? this.id,
      taskId: taskId ?? this.taskId,
      taskName: taskName ?? this.taskName,
    );
  }

  JournalEntryView copyWithWrapped({
    Wrapped<String?>? content,
    Wrapped<DateTime?>? createdAt,
    Wrapped<int?>? id,
    Wrapped<int?>? taskId,
    Wrapped<String?>? taskName,
  }) {
    return JournalEntryView(
      content: (content != null ? content.value : this.content),
      createdAt: (createdAt != null ? createdAt.value : this.createdAt),
      id: (id != null ? id.value : this.id),
      taskId: (taskId != null ? taskId.value : this.taskId),
      taskName: (taskName != null ? taskName.value : this.taskName),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class JournalSummary {
  const JournalSummary({this.entryCount, this.excerpt, this.id, this.logDate});

  factory JournalSummary.fromJson(Map<String, dynamic> json) =>
      _$JournalSummaryFromJson(json);

  static const toJsonFactory = _$JournalSummaryToJson;
  Map<String, dynamic> toJson() => _$JournalSummaryToJson(this);

  @JsonKey(name: 'entryCount')
  final int? entryCount;
  @JsonKey(name: 'excerpt')
  final String? excerpt;
  @JsonKey(name: 'id')
  final int? id;
  @JsonKey(name: 'logDate', toJson: _dateToJson)
  final DateTime? logDate;
  static const fromJsonFactory = _$JournalSummaryFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is JournalSummary &&
            (identical(other.entryCount, entryCount) ||
                const DeepCollectionEquality().equals(
                  other.entryCount,
                  entryCount,
                )) &&
            (identical(other.excerpt, excerpt) ||
                const DeepCollectionEquality().equals(
                  other.excerpt,
                  excerpt,
                )) &&
            (identical(other.id, id) ||
                const DeepCollectionEquality().equals(other.id, id)) &&
            (identical(other.logDate, logDate) ||
                const DeepCollectionEquality().equals(other.logDate, logDate)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(entryCount) ^
      const DeepCollectionEquality().hash(excerpt) ^
      const DeepCollectionEquality().hash(id) ^
      const DeepCollectionEquality().hash(logDate) ^
      runtimeType.hashCode;
}

extension $JournalSummaryExtension on JournalSummary {
  JournalSummary copyWith({
    int? entryCount,
    String? excerpt,
    int? id,
    DateTime? logDate,
  }) {
    return JournalSummary(
      entryCount: entryCount ?? this.entryCount,
      excerpt: excerpt ?? this.excerpt,
      id: id ?? this.id,
      logDate: logDate ?? this.logDate,
    );
  }

  JournalSummary copyWithWrapped({
    Wrapped<int?>? entryCount,
    Wrapped<String?>? excerpt,
    Wrapped<int?>? id,
    Wrapped<DateTime?>? logDate,
  }) {
    return JournalSummary(
      entryCount: (entryCount != null ? entryCount.value : this.entryCount),
      excerpt: (excerpt != null ? excerpt.value : this.excerpt),
      id: (id != null ? id.value : this.id),
      logDate: (logDate != null ? logDate.value : this.logDate),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class JournalView {
  const JournalView({
    this.contentPlan,
    this.contentToday,
    this.entries,
    this.id,
    this.logDate,
    this.referencedTasks,
    this.updatedAt,
  });

  factory JournalView.fromJson(Map<String, dynamic> json) =>
      _$JournalViewFromJson(json);

  static const toJsonFactory = _$JournalViewToJson;
  Map<String, dynamic> toJson() => _$JournalViewToJson(this);

  @JsonKey(name: 'contentPlan')
  final String? contentPlan;
  @JsonKey(name: 'contentToday')
  final String? contentToday;
  @JsonKey(name: 'entries', defaultValue: <JournalEntryView>[])
  final List<JournalEntryView>? entries;
  @JsonKey(name: 'id')
  final int? id;
  @JsonKey(name: 'logDate', toJson: _dateToJson)
  final DateTime? logDate;
  @JsonKey(name: 'referencedTasks', defaultValue: <NamedRef>[])
  final List<NamedRef>? referencedTasks;
  @JsonKey(name: 'updatedAt')
  final DateTime? updatedAt;
  static const fromJsonFactory = _$JournalViewFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is JournalView &&
            (identical(other.contentPlan, contentPlan) ||
                const DeepCollectionEquality().equals(
                  other.contentPlan,
                  contentPlan,
                )) &&
            (identical(other.contentToday, contentToday) ||
                const DeepCollectionEquality().equals(
                  other.contentToday,
                  contentToday,
                )) &&
            (identical(other.entries, entries) ||
                const DeepCollectionEquality().equals(
                  other.entries,
                  entries,
                )) &&
            (identical(other.id, id) ||
                const DeepCollectionEquality().equals(other.id, id)) &&
            (identical(other.logDate, logDate) ||
                const DeepCollectionEquality().equals(
                  other.logDate,
                  logDate,
                )) &&
            (identical(other.referencedTasks, referencedTasks) ||
                const DeepCollectionEquality().equals(
                  other.referencedTasks,
                  referencedTasks,
                )) &&
            (identical(other.updatedAt, updatedAt) ||
                const DeepCollectionEquality().equals(
                  other.updatedAt,
                  updatedAt,
                )));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(contentPlan) ^
      const DeepCollectionEquality().hash(contentToday) ^
      const DeepCollectionEquality().hash(entries) ^
      const DeepCollectionEquality().hash(id) ^
      const DeepCollectionEquality().hash(logDate) ^
      const DeepCollectionEquality().hash(referencedTasks) ^
      const DeepCollectionEquality().hash(updatedAt) ^
      runtimeType.hashCode;
}

extension $JournalViewExtension on JournalView {
  JournalView copyWith({
    String? contentPlan,
    String? contentToday,
    List<JournalEntryView>? entries,
    int? id,
    DateTime? logDate,
    List<NamedRef>? referencedTasks,
    DateTime? updatedAt,
  }) {
    return JournalView(
      contentPlan: contentPlan ?? this.contentPlan,
      contentToday: contentToday ?? this.contentToday,
      entries: entries ?? this.entries,
      id: id ?? this.id,
      logDate: logDate ?? this.logDate,
      referencedTasks: referencedTasks ?? this.referencedTasks,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  JournalView copyWithWrapped({
    Wrapped<String?>? contentPlan,
    Wrapped<String?>? contentToday,
    Wrapped<List<JournalEntryView>?>? entries,
    Wrapped<int?>? id,
    Wrapped<DateTime?>? logDate,
    Wrapped<List<NamedRef>?>? referencedTasks,
    Wrapped<DateTime?>? updatedAt,
  }) {
    return JournalView(
      contentPlan: (contentPlan != null ? contentPlan.value : this.contentPlan),
      contentToday: (contentToday != null
          ? contentToday.value
          : this.contentToday),
      entries: (entries != null ? entries.value : this.entries),
      id: (id != null ? id.value : this.id),
      logDate: (logDate != null ? logDate.value : this.logDate),
      referencedTasks: (referencedTasks != null
          ? referencedTasks.value
          : this.referencedTasks),
      updatedAt: (updatedAt != null ? updatedAt.value : this.updatedAt),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class Labeled {
  const Labeled({this.label, this.level});

  factory Labeled.fromJson(Map<String, dynamic> json) =>
      _$LabeledFromJson(json);

  static const toJsonFactory = _$LabeledToJson;
  Map<String, dynamic> toJson() => _$LabeledToJson(this);

  @JsonKey(name: 'label')
  final String? label;
  @JsonKey(name: 'level')
  final int? level;
  static const fromJsonFactory = _$LabeledFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is Labeled &&
            (identical(other.label, label) ||
                const DeepCollectionEquality().equals(other.label, label)) &&
            (identical(other.level, level) ||
                const DeepCollectionEquality().equals(other.level, level)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(label) ^
      const DeepCollectionEquality().hash(level) ^
      runtimeType.hashCode;
}

extension $LabeledExtension on Labeled {
  Labeled copyWith({String? label, int? level}) {
    return Labeled(label: label ?? this.label, level: level ?? this.level);
  }

  Labeled copyWithWrapped({Wrapped<String?>? label, Wrapped<int?>? level}) {
    return Labeled(
      label: (label != null ? label.value : this.label),
      level: (level != null ? level.value : this.level),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class LoginRequest {
  const LoginRequest({required this.password, required this.username});

  factory LoginRequest.fromJson(Map<String, dynamic> json) =>
      _$LoginRequestFromJson(json);

  static const toJsonFactory = _$LoginRequestToJson;
  Map<String, dynamic> toJson() => _$LoginRequestToJson(this);

  @JsonKey(name: 'password')
  final String password;
  @JsonKey(name: 'username')
  final String username;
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
      const DeepCollectionEquality().hash(password) ^
      const DeepCollectionEquality().hash(username) ^
      runtimeType.hashCode;
}

extension $LoginRequestExtension on LoginRequest {
  LoginRequest copyWith({String? password, String? username}) {
    return LoginRequest(
      password: password ?? this.password,
      username: username ?? this.username,
    );
  }

  LoginRequest copyWithWrapped({
    Wrapped<String>? password,
    Wrapped<String>? username,
  }) {
    return LoginRequest(
      password: (password != null ? password.value : this.password),
      username: (username != null ? username.value : this.username),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class LoginResponse {
  const LoginResponse({this.token, this.user});

  factory LoginResponse.fromJson(Map<String, dynamic> json) =>
      _$LoginResponseFromJson(json);

  static const toJsonFactory = _$LoginResponseToJson;
  Map<String, dynamic> toJson() => _$LoginResponseToJson(this);

  @JsonKey(name: 'token')
  final String? token;
  @JsonKey(name: 'user')
  final CurrentUser? user;
  static const fromJsonFactory = _$LoginResponseFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is LoginResponse &&
            (identical(other.token, token) ||
                const DeepCollectionEquality().equals(other.token, token)) &&
            (identical(other.user, user) ||
                const DeepCollectionEquality().equals(other.user, user)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(token) ^
      const DeepCollectionEquality().hash(user) ^
      runtimeType.hashCode;
}

extension $LoginResponseExtension on LoginResponse {
  LoginResponse copyWith({String? token, CurrentUser? user}) {
    return LoginResponse(token: token ?? this.token, user: user ?? this.user);
  }

  LoginResponse copyWithWrapped({
    Wrapped<String?>? token,
    Wrapped<CurrentUser?>? user,
  }) {
    return LoginResponse(
      token: (token != null ? token.value : this.token),
      user: (user != null ? user.value : this.user),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class MemberRequest {
  const MemberRequest({this.userId});

  factory MemberRequest.fromJson(Map<String, dynamic> json) =>
      _$MemberRequestFromJson(json);

  static const toJsonFactory = _$MemberRequestToJson;
  Map<String, dynamic> toJson() => _$MemberRequestToJson(this);

  @JsonKey(name: 'userId')
  final int? userId;
  static const fromJsonFactory = _$MemberRequestFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is MemberRequest &&
            (identical(other.userId, userId) ||
                const DeepCollectionEquality().equals(other.userId, userId)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(userId) ^ runtimeType.hashCode;
}

extension $MemberRequestExtension on MemberRequest {
  MemberRequest copyWith({int? userId}) {
    return MemberRequest(userId: userId ?? this.userId);
  }

  MemberRequest copyWithWrapped({Wrapped<int?>? userId}) {
    return MemberRequest(userId: (userId != null ? userId.value : this.userId));
  }
}

@JsonSerializable(explicitToJson: true)
class NamedRef {
  const NamedRef({this.id, this.name});

  factory NamedRef.fromJson(Map<String, dynamic> json) =>
      _$NamedRefFromJson(json);

  static const toJsonFactory = _$NamedRefToJson;
  Map<String, dynamic> toJson() => _$NamedRefToJson(this);

  @JsonKey(name: 'id')
  final int? id;
  @JsonKey(name: 'name')
  final String? name;
  static const fromJsonFactory = _$NamedRefFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is NamedRef &&
            (identical(other.id, id) ||
                const DeepCollectionEquality().equals(other.id, id)) &&
            (identical(other.name, name) ||
                const DeepCollectionEquality().equals(other.name, name)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(id) ^
      const DeepCollectionEquality().hash(name) ^
      runtimeType.hashCode;
}

extension $NamedRefExtension on NamedRef {
  NamedRef copyWith({int? id, String? name}) {
    return NamedRef(id: id ?? this.id, name: name ?? this.name);
  }

  NamedRef copyWithWrapped({Wrapped<int?>? id, Wrapped<String?>? name}) {
    return NamedRef(
      id: (id != null ? id.value : this.id),
      name: (name != null ? name.value : this.name),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ObjectiveData {
  const ObjectiveData({
    this.closedRatio,
    this.entryCount,
    this.journalCount,
    this.taskClosed,
    this.taskInProgress,
    this.taskSeries,
    this.taskTotal,
  });

  factory ObjectiveData.fromJson(Map<String, dynamic> json) =>
      _$ObjectiveDataFromJson(json);

  static const toJsonFactory = _$ObjectiveDataToJson;
  Map<String, dynamic> toJson() => _$ObjectiveDataToJson(this);

  @JsonKey(name: 'closedRatio')
  final double? closedRatio;
  @JsonKey(name: 'entryCount')
  final int? entryCount;
  @JsonKey(name: 'journalCount')
  final int? journalCount;
  @JsonKey(name: 'taskClosed')
  final int? taskClosed;
  @JsonKey(name: 'taskInProgress')
  final int? taskInProgress;
  @JsonKey(name: 'taskSeries', defaultValue: <DayCount>[])
  final List<DayCount>? taskSeries;
  @JsonKey(name: 'taskTotal')
  final int? taskTotal;
  static const fromJsonFactory = _$ObjectiveDataFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ObjectiveData &&
            (identical(other.closedRatio, closedRatio) ||
                const DeepCollectionEquality().equals(
                  other.closedRatio,
                  closedRatio,
                )) &&
            (identical(other.entryCount, entryCount) ||
                const DeepCollectionEquality().equals(
                  other.entryCount,
                  entryCount,
                )) &&
            (identical(other.journalCount, journalCount) ||
                const DeepCollectionEquality().equals(
                  other.journalCount,
                  journalCount,
                )) &&
            (identical(other.taskClosed, taskClosed) ||
                const DeepCollectionEquality().equals(
                  other.taskClosed,
                  taskClosed,
                )) &&
            (identical(other.taskInProgress, taskInProgress) ||
                const DeepCollectionEquality().equals(
                  other.taskInProgress,
                  taskInProgress,
                )) &&
            (identical(other.taskSeries, taskSeries) ||
                const DeepCollectionEquality().equals(
                  other.taskSeries,
                  taskSeries,
                )) &&
            (identical(other.taskTotal, taskTotal) ||
                const DeepCollectionEquality().equals(
                  other.taskTotal,
                  taskTotal,
                )));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(closedRatio) ^
      const DeepCollectionEquality().hash(entryCount) ^
      const DeepCollectionEquality().hash(journalCount) ^
      const DeepCollectionEquality().hash(taskClosed) ^
      const DeepCollectionEquality().hash(taskInProgress) ^
      const DeepCollectionEquality().hash(taskSeries) ^
      const DeepCollectionEquality().hash(taskTotal) ^
      runtimeType.hashCode;
}

extension $ObjectiveDataExtension on ObjectiveData {
  ObjectiveData copyWith({
    double? closedRatio,
    int? entryCount,
    int? journalCount,
    int? taskClosed,
    int? taskInProgress,
    List<DayCount>? taskSeries,
    int? taskTotal,
  }) {
    return ObjectiveData(
      closedRatio: closedRatio ?? this.closedRatio,
      entryCount: entryCount ?? this.entryCount,
      journalCount: journalCount ?? this.journalCount,
      taskClosed: taskClosed ?? this.taskClosed,
      taskInProgress: taskInProgress ?? this.taskInProgress,
      taskSeries: taskSeries ?? this.taskSeries,
      taskTotal: taskTotal ?? this.taskTotal,
    );
  }

  ObjectiveData copyWithWrapped({
    Wrapped<double?>? closedRatio,
    Wrapped<int?>? entryCount,
    Wrapped<int?>? journalCount,
    Wrapped<int?>? taskClosed,
    Wrapped<int?>? taskInProgress,
    Wrapped<List<DayCount>?>? taskSeries,
    Wrapped<int?>? taskTotal,
  }) {
    return ObjectiveData(
      closedRatio: (closedRatio != null ? closedRatio.value : this.closedRatio),
      entryCount: (entryCount != null ? entryCount.value : this.entryCount),
      journalCount: (journalCount != null
          ? journalCount.value
          : this.journalCount),
      taskClosed: (taskClosed != null ? taskClosed.value : this.taskClosed),
      taskInProgress: (taskInProgress != null
          ? taskInProgress.value
          : this.taskInProgress),
      taskSeries: (taskSeries != null ? taskSeries.value : this.taskSeries),
      taskTotal: (taskTotal != null ? taskTotal.value : this.taskTotal),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class OrgNode {
  const OrgNode({this.children, this.id, this.label, this.subtitle, this.type});

  factory OrgNode.fromJson(Map<String, dynamic> json) =>
      _$OrgNodeFromJson(json);

  static const toJsonFactory = _$OrgNodeToJson;
  Map<String, dynamic> toJson() => _$OrgNodeToJson(this);

  @JsonKey(name: 'children', defaultValue: <OrgNode>[])
  final List<OrgNode>? children;
  @JsonKey(name: 'id')
  final int? id;
  @JsonKey(name: 'label')
  final String? label;
  @JsonKey(name: 'subtitle')
  final String? subtitle;
  @JsonKey(name: 'type')
  final String? type;
  static const fromJsonFactory = _$OrgNodeFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is OrgNode &&
            (identical(other.children, children) ||
                const DeepCollectionEquality().equals(
                  other.children,
                  children,
                )) &&
            (identical(other.id, id) ||
                const DeepCollectionEquality().equals(other.id, id)) &&
            (identical(other.label, label) ||
                const DeepCollectionEquality().equals(other.label, label)) &&
            (identical(other.subtitle, subtitle) ||
                const DeepCollectionEquality().equals(
                  other.subtitle,
                  subtitle,
                )) &&
            (identical(other.type, type) ||
                const DeepCollectionEquality().equals(other.type, type)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(children) ^
      const DeepCollectionEquality().hash(id) ^
      const DeepCollectionEquality().hash(label) ^
      const DeepCollectionEquality().hash(subtitle) ^
      const DeepCollectionEquality().hash(type) ^
      runtimeType.hashCode;
}

extension $OrgNodeExtension on OrgNode {
  OrgNode copyWith({
    List<OrgNode>? children,
    int? id,
    String? label,
    String? subtitle,
    String? type,
  }) {
    return OrgNode(
      children: children ?? this.children,
      id: id ?? this.id,
      label: label ?? this.label,
      subtitle: subtitle ?? this.subtitle,
      type: type ?? this.type,
    );
  }

  OrgNode copyWithWrapped({
    Wrapped<List<OrgNode>?>? children,
    Wrapped<int?>? id,
    Wrapped<String?>? label,
    Wrapped<String?>? subtitle,
    Wrapped<String?>? type,
  }) {
    return OrgNode(
      children: (children != null ? children.value : this.children),
      id: (id != null ? id.value : this.id),
      label: (label != null ? label.value : this.label),
      subtitle: (subtitle != null ? subtitle.value : this.subtitle),
      type: (type != null ? type.value : this.type),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ProfileStats {
  const ProfileStats({
    this.entryCount,
    this.heatmap,
    this.journalCount,
    this.workTaskCount,
  });

  factory ProfileStats.fromJson(Map<String, dynamic> json) =>
      _$ProfileStatsFromJson(json);

  static const toJsonFactory = _$ProfileStatsToJson;
  Map<String, dynamic> toJson() => _$ProfileStatsToJson(this);

  @JsonKey(name: 'entryCount')
  final int? entryCount;
  @JsonKey(name: 'heatmap', defaultValue: <HeatCell>[])
  final List<HeatCell>? heatmap;
  @JsonKey(name: 'journalCount')
  final int? journalCount;
  @JsonKey(name: 'workTaskCount')
  final int? workTaskCount;
  static const fromJsonFactory = _$ProfileStatsFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ProfileStats &&
            (identical(other.entryCount, entryCount) ||
                const DeepCollectionEquality().equals(
                  other.entryCount,
                  entryCount,
                )) &&
            (identical(other.heatmap, heatmap) ||
                const DeepCollectionEquality().equals(
                  other.heatmap,
                  heatmap,
                )) &&
            (identical(other.journalCount, journalCount) ||
                const DeepCollectionEquality().equals(
                  other.journalCount,
                  journalCount,
                )) &&
            (identical(other.workTaskCount, workTaskCount) ||
                const DeepCollectionEquality().equals(
                  other.workTaskCount,
                  workTaskCount,
                )));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(entryCount) ^
      const DeepCollectionEquality().hash(heatmap) ^
      const DeepCollectionEquality().hash(journalCount) ^
      const DeepCollectionEquality().hash(workTaskCount) ^
      runtimeType.hashCode;
}

extension $ProfileStatsExtension on ProfileStats {
  ProfileStats copyWith({
    int? entryCount,
    List<HeatCell>? heatmap,
    int? journalCount,
    int? workTaskCount,
  }) {
    return ProfileStats(
      entryCount: entryCount ?? this.entryCount,
      heatmap: heatmap ?? this.heatmap,
      journalCount: journalCount ?? this.journalCount,
      workTaskCount: workTaskCount ?? this.workTaskCount,
    );
  }

  ProfileStats copyWithWrapped({
    Wrapped<int?>? entryCount,
    Wrapped<List<HeatCell>?>? heatmap,
    Wrapped<int?>? journalCount,
    Wrapped<int?>? workTaskCount,
  }) {
    return ProfileStats(
      entryCount: (entryCount != null ? entryCount.value : this.entryCount),
      heatmap: (heatmap != null ? heatmap.value : this.heatmap),
      journalCount: (journalCount != null
          ? journalCount.value
          : this.journalCount),
      workTaskCount: (workTaskCount != null
          ? workTaskCount.value
          : this.workTaskCount),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ProfileView {
  const ProfileView({
    this.age,
    this.avatarUrl,
    this.departments,
    this.id,
    this.jobTitle,
    this.mbti,
    this.name,
    this.position,
    this.teams,
    this.username,
  });

  factory ProfileView.fromJson(Map<String, dynamic> json) =>
      _$ProfileViewFromJson(json);

  static const toJsonFactory = _$ProfileViewToJson;
  Map<String, dynamic> toJson() => _$ProfileViewToJson(this);

  @JsonKey(name: 'age')
  final int? age;
  @JsonKey(name: 'avatarUrl')
  final String? avatarUrl;
  @JsonKey(name: 'departments', defaultValue: <NamedRef>[])
  final List<NamedRef>? departments;
  @JsonKey(name: 'id')
  final int? id;
  @JsonKey(name: 'jobTitle')
  final String? jobTitle;
  @JsonKey(name: 'mbti')
  final String? mbti;
  @JsonKey(name: 'name')
  final String? name;
  @JsonKey(name: 'position')
  final String? position;
  @JsonKey(name: 'teams', defaultValue: <NamedRef>[])
  final List<NamedRef>? teams;
  @JsonKey(name: 'username')
  final String? username;
  static const fromJsonFactory = _$ProfileViewFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ProfileView &&
            (identical(other.age, age) ||
                const DeepCollectionEquality().equals(other.age, age)) &&
            (identical(other.avatarUrl, avatarUrl) ||
                const DeepCollectionEquality().equals(
                  other.avatarUrl,
                  avatarUrl,
                )) &&
            (identical(other.departments, departments) ||
                const DeepCollectionEquality().equals(
                  other.departments,
                  departments,
                )) &&
            (identical(other.id, id) ||
                const DeepCollectionEquality().equals(other.id, id)) &&
            (identical(other.jobTitle, jobTitle) ||
                const DeepCollectionEquality().equals(
                  other.jobTitle,
                  jobTitle,
                )) &&
            (identical(other.mbti, mbti) ||
                const DeepCollectionEquality().equals(other.mbti, mbti)) &&
            (identical(other.name, name) ||
                const DeepCollectionEquality().equals(other.name, name)) &&
            (identical(other.position, position) ||
                const DeepCollectionEquality().equals(
                  other.position,
                  position,
                )) &&
            (identical(other.teams, teams) ||
                const DeepCollectionEquality().equals(other.teams, teams)) &&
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
      const DeepCollectionEquality().hash(avatarUrl) ^
      const DeepCollectionEquality().hash(departments) ^
      const DeepCollectionEquality().hash(id) ^
      const DeepCollectionEquality().hash(jobTitle) ^
      const DeepCollectionEquality().hash(mbti) ^
      const DeepCollectionEquality().hash(name) ^
      const DeepCollectionEquality().hash(position) ^
      const DeepCollectionEquality().hash(teams) ^
      const DeepCollectionEquality().hash(username) ^
      runtimeType.hashCode;
}

extension $ProfileViewExtension on ProfileView {
  ProfileView copyWith({
    int? age,
    String? avatarUrl,
    List<NamedRef>? departments,
    int? id,
    String? jobTitle,
    String? mbti,
    String? name,
    String? position,
    List<NamedRef>? teams,
    String? username,
  }) {
    return ProfileView(
      age: age ?? this.age,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      departments: departments ?? this.departments,
      id: id ?? this.id,
      jobTitle: jobTitle ?? this.jobTitle,
      mbti: mbti ?? this.mbti,
      name: name ?? this.name,
      position: position ?? this.position,
      teams: teams ?? this.teams,
      username: username ?? this.username,
    );
  }

  ProfileView copyWithWrapped({
    Wrapped<int?>? age,
    Wrapped<String?>? avatarUrl,
    Wrapped<List<NamedRef>?>? departments,
    Wrapped<int?>? id,
    Wrapped<String?>? jobTitle,
    Wrapped<String?>? mbti,
    Wrapped<String?>? name,
    Wrapped<String?>? position,
    Wrapped<List<NamedRef>?>? teams,
    Wrapped<String?>? username,
  }) {
    return ProfileView(
      age: (age != null ? age.value : this.age),
      avatarUrl: (avatarUrl != null ? avatarUrl.value : this.avatarUrl),
      departments: (departments != null ? departments.value : this.departments),
      id: (id != null ? id.value : this.id),
      jobTitle: (jobTitle != null ? jobTitle.value : this.jobTitle),
      mbti: (mbti != null ? mbti.value : this.mbti),
      name: (name != null ? name.value : this.name),
      position: (position != null ? position.value : this.position),
      teams: (teams != null ? teams.value : this.teams),
      username: (username != null ? username.value : this.username),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ReportView {
  const ReportView({
    this.careerAdvice,
    this.id,
    this.portrait,
    this.recentAdvice,
    this.reportDate,
  });

  factory ReportView.fromJson(Map<String, dynamic> json) =>
      _$ReportViewFromJson(json);

  static const toJsonFactory = _$ReportViewToJson;
  Map<String, dynamic> toJson() => _$ReportViewToJson(this);

  @JsonKey(name: 'careerAdvice')
  final String? careerAdvice;
  @JsonKey(name: 'id')
  final int? id;
  @JsonKey(name: 'portrait')
  final String? portrait;
  @JsonKey(name: 'recentAdvice')
  final String? recentAdvice;
  @JsonKey(name: 'reportDate', toJson: _dateToJson)
  final DateTime? reportDate;
  static const fromJsonFactory = _$ReportViewFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ReportView &&
            (identical(other.careerAdvice, careerAdvice) ||
                const DeepCollectionEquality().equals(
                  other.careerAdvice,
                  careerAdvice,
                )) &&
            (identical(other.id, id) ||
                const DeepCollectionEquality().equals(other.id, id)) &&
            (identical(other.portrait, portrait) ||
                const DeepCollectionEquality().equals(
                  other.portrait,
                  portrait,
                )) &&
            (identical(other.recentAdvice, recentAdvice) ||
                const DeepCollectionEquality().equals(
                  other.recentAdvice,
                  recentAdvice,
                )) &&
            (identical(other.reportDate, reportDate) ||
                const DeepCollectionEquality().equals(
                  other.reportDate,
                  reportDate,
                )));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(careerAdvice) ^
      const DeepCollectionEquality().hash(id) ^
      const DeepCollectionEquality().hash(portrait) ^
      const DeepCollectionEquality().hash(recentAdvice) ^
      const DeepCollectionEquality().hash(reportDate) ^
      runtimeType.hashCode;
}

extension $ReportViewExtension on ReportView {
  ReportView copyWith({
    String? careerAdvice,
    int? id,
    String? portrait,
    String? recentAdvice,
    DateTime? reportDate,
  }) {
    return ReportView(
      careerAdvice: careerAdvice ?? this.careerAdvice,
      id: id ?? this.id,
      portrait: portrait ?? this.portrait,
      recentAdvice: recentAdvice ?? this.recentAdvice,
      reportDate: reportDate ?? this.reportDate,
    );
  }

  ReportView copyWithWrapped({
    Wrapped<String?>? careerAdvice,
    Wrapped<int?>? id,
    Wrapped<String?>? portrait,
    Wrapped<String?>? recentAdvice,
    Wrapped<DateTime?>? reportDate,
  }) {
    return ReportView(
      careerAdvice: (careerAdvice != null
          ? careerAdvice.value
          : this.careerAdvice),
      id: (id != null ? id.value : this.id),
      portrait: (portrait != null ? portrait.value : this.portrait),
      recentAdvice: (recentAdvice != null
          ? recentAdvice.value
          : this.recentAdvice),
      reportDate: (reportDate != null ? reportDate.value : this.reportDate),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class SaveDepartmentRequest {
  const SaveDepartmentRequest({this.leaderId, required this.name});

  factory SaveDepartmentRequest.fromJson(Map<String, dynamic> json) =>
      _$SaveDepartmentRequestFromJson(json);

  static const toJsonFactory = _$SaveDepartmentRequestToJson;
  Map<String, dynamic> toJson() => _$SaveDepartmentRequestToJson(this);

  @JsonKey(name: 'leaderId')
  final int? leaderId;
  @JsonKey(name: 'name')
  final String name;
  static const fromJsonFactory = _$SaveDepartmentRequestFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is SaveDepartmentRequest &&
            (identical(other.leaderId, leaderId) ||
                const DeepCollectionEquality().equals(
                  other.leaderId,
                  leaderId,
                )) &&
            (identical(other.name, name) ||
                const DeepCollectionEquality().equals(other.name, name)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(leaderId) ^
      const DeepCollectionEquality().hash(name) ^
      runtimeType.hashCode;
}

extension $SaveDepartmentRequestExtension on SaveDepartmentRequest {
  SaveDepartmentRequest copyWith({int? leaderId, String? name}) {
    return SaveDepartmentRequest(
      leaderId: leaderId ?? this.leaderId,
      name: name ?? this.name,
    );
  }

  SaveDepartmentRequest copyWithWrapped({
    Wrapped<int?>? leaderId,
    Wrapped<String>? name,
  }) {
    return SaveDepartmentRequest(
      leaderId: (leaderId != null ? leaderId.value : this.leaderId),
      name: (name != null ? name.value : this.name),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class SaveJournalRequest {
  const SaveJournalRequest({
    this.contentPlan,
    this.contentToday,
    required this.logDate,
    this.taskIds,
  });

  factory SaveJournalRequest.fromJson(Map<String, dynamic> json) =>
      _$SaveJournalRequestFromJson(json);

  static const toJsonFactory = _$SaveJournalRequestToJson;
  Map<String, dynamic> toJson() => _$SaveJournalRequestToJson(this);

  @JsonKey(name: 'contentPlan')
  final String? contentPlan;
  @JsonKey(name: 'contentToday')
  final String? contentToday;
  @JsonKey(name: 'logDate', toJson: _dateToJson)
  final DateTime logDate;
  @JsonKey(name: 'taskIds', defaultValue: <int>[])
  final List<int>? taskIds;
  static const fromJsonFactory = _$SaveJournalRequestFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is SaveJournalRequest &&
            (identical(other.contentPlan, contentPlan) ||
                const DeepCollectionEquality().equals(
                  other.contentPlan,
                  contentPlan,
                )) &&
            (identical(other.contentToday, contentToday) ||
                const DeepCollectionEquality().equals(
                  other.contentToday,
                  contentToday,
                )) &&
            (identical(other.logDate, logDate) ||
                const DeepCollectionEquality().equals(
                  other.logDate,
                  logDate,
                )) &&
            (identical(other.taskIds, taskIds) ||
                const DeepCollectionEquality().equals(other.taskIds, taskIds)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(contentPlan) ^
      const DeepCollectionEquality().hash(contentToday) ^
      const DeepCollectionEquality().hash(logDate) ^
      const DeepCollectionEquality().hash(taskIds) ^
      runtimeType.hashCode;
}

extension $SaveJournalRequestExtension on SaveJournalRequest {
  SaveJournalRequest copyWith({
    String? contentPlan,
    String? contentToday,
    DateTime? logDate,
    List<int>? taskIds,
  }) {
    return SaveJournalRequest(
      contentPlan: contentPlan ?? this.contentPlan,
      contentToday: contentToday ?? this.contentToday,
      logDate: logDate ?? this.logDate,
      taskIds: taskIds ?? this.taskIds,
    );
  }

  SaveJournalRequest copyWithWrapped({
    Wrapped<String?>? contentPlan,
    Wrapped<String?>? contentToday,
    Wrapped<DateTime>? logDate,
    Wrapped<List<int>?>? taskIds,
  }) {
    return SaveJournalRequest(
      contentPlan: (contentPlan != null ? contentPlan.value : this.contentPlan),
      contentToday: (contentToday != null
          ? contentToday.value
          : this.contentToday),
      logDate: (logDate != null ? logDate.value : this.logDate),
      taskIds: (taskIds != null ? taskIds.value : this.taskIds),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class SaveTeamRequest {
  const SaveTeamRequest({this.leaderId, required this.name});

  factory SaveTeamRequest.fromJson(Map<String, dynamic> json) =>
      _$SaveTeamRequestFromJson(json);

  static const toJsonFactory = _$SaveTeamRequestToJson;
  Map<String, dynamic> toJson() => _$SaveTeamRequestToJson(this);

  @JsonKey(name: 'leaderId')
  final int? leaderId;
  @JsonKey(name: 'name')
  final String name;
  static const fromJsonFactory = _$SaveTeamRequestFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is SaveTeamRequest &&
            (identical(other.leaderId, leaderId) ||
                const DeepCollectionEquality().equals(
                  other.leaderId,
                  leaderId,
                )) &&
            (identical(other.name, name) ||
                const DeepCollectionEquality().equals(other.name, name)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(leaderId) ^
      const DeepCollectionEquality().hash(name) ^
      runtimeType.hashCode;
}

extension $SaveTeamRequestExtension on SaveTeamRequest {
  SaveTeamRequest copyWith({int? leaderId, String? name}) {
    return SaveTeamRequest(
      leaderId: leaderId ?? this.leaderId,
      name: name ?? this.name,
    );
  }

  SaveTeamRequest copyWithWrapped({
    Wrapped<int?>? leaderId,
    Wrapped<String>? name,
  }) {
    return SaveTeamRequest(
      leaderId: (leaderId != null ? leaderId.value : this.leaderId),
      name: (name != null ? name.value : this.name),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class TaskView {
  const TaskView({
    this.assignees,
    this.creatorId,
    this.creatorName,
    this.detail,
    this.endTime,
    this.entries,
    this.entryCount,
    this.finishedAt,
    this.id,
    this.name,
    this.priority,
    this.source,
    this.startTime,
    this.status,
  });

  factory TaskView.fromJson(Map<String, dynamic> json) =>
      _$TaskViewFromJson(json);

  static const toJsonFactory = _$TaskViewToJson;
  Map<String, dynamic> toJson() => _$TaskViewToJson(this);

  @JsonKey(name: 'assignees', defaultValue: <NamedRef>[])
  final List<NamedRef>? assignees;
  @JsonKey(name: 'creatorId')
  final int? creatorId;
  @JsonKey(name: 'creatorName')
  final String? creatorName;
  @JsonKey(name: 'detail')
  final String? detail;
  @JsonKey(name: 'endTime')
  final DateTime? endTime;
  @JsonKey(name: 'entries', defaultValue: <JournalEntryView>[])
  final List<JournalEntryView>? entries;
  @JsonKey(name: 'entryCount')
  final int? entryCount;
  @JsonKey(name: 'finishedAt')
  final DateTime? finishedAt;
  @JsonKey(name: 'id')
  final int? id;
  @JsonKey(name: 'name')
  final String? name;
  @JsonKey(name: 'priority')
  final String? priority;
  @JsonKey(name: 'source')
  final String? source;
  @JsonKey(name: 'startTime')
  final DateTime? startTime;
  @JsonKey(name: 'status')
  final String? status;
  static const fromJsonFactory = _$TaskViewFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is TaskView &&
            (identical(other.assignees, assignees) ||
                const DeepCollectionEquality().equals(
                  other.assignees,
                  assignees,
                )) &&
            (identical(other.creatorId, creatorId) ||
                const DeepCollectionEquality().equals(
                  other.creatorId,
                  creatorId,
                )) &&
            (identical(other.creatorName, creatorName) ||
                const DeepCollectionEquality().equals(
                  other.creatorName,
                  creatorName,
                )) &&
            (identical(other.detail, detail) ||
                const DeepCollectionEquality().equals(other.detail, detail)) &&
            (identical(other.endTime, endTime) ||
                const DeepCollectionEquality().equals(
                  other.endTime,
                  endTime,
                )) &&
            (identical(other.entries, entries) ||
                const DeepCollectionEquality().equals(
                  other.entries,
                  entries,
                )) &&
            (identical(other.entryCount, entryCount) ||
                const DeepCollectionEquality().equals(
                  other.entryCount,
                  entryCount,
                )) &&
            (identical(other.finishedAt, finishedAt) ||
                const DeepCollectionEquality().equals(
                  other.finishedAt,
                  finishedAt,
                )) &&
            (identical(other.id, id) ||
                const DeepCollectionEquality().equals(other.id, id)) &&
            (identical(other.name, name) ||
                const DeepCollectionEquality().equals(other.name, name)) &&
            (identical(other.priority, priority) ||
                const DeepCollectionEquality().equals(
                  other.priority,
                  priority,
                )) &&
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
      const DeepCollectionEquality().hash(assignees) ^
      const DeepCollectionEquality().hash(creatorId) ^
      const DeepCollectionEquality().hash(creatorName) ^
      const DeepCollectionEquality().hash(detail) ^
      const DeepCollectionEquality().hash(endTime) ^
      const DeepCollectionEquality().hash(entries) ^
      const DeepCollectionEquality().hash(entryCount) ^
      const DeepCollectionEquality().hash(finishedAt) ^
      const DeepCollectionEquality().hash(id) ^
      const DeepCollectionEquality().hash(name) ^
      const DeepCollectionEquality().hash(priority) ^
      const DeepCollectionEquality().hash(source) ^
      const DeepCollectionEquality().hash(startTime) ^
      const DeepCollectionEquality().hash(status) ^
      runtimeType.hashCode;
}

extension $TaskViewExtension on TaskView {
  TaskView copyWith({
    List<NamedRef>? assignees,
    int? creatorId,
    String? creatorName,
    String? detail,
    DateTime? endTime,
    List<JournalEntryView>? entries,
    int? entryCount,
    DateTime? finishedAt,
    int? id,
    String? name,
    String? priority,
    String? source,
    DateTime? startTime,
    String? status,
  }) {
    return TaskView(
      assignees: assignees ?? this.assignees,
      creatorId: creatorId ?? this.creatorId,
      creatorName: creatorName ?? this.creatorName,
      detail: detail ?? this.detail,
      endTime: endTime ?? this.endTime,
      entries: entries ?? this.entries,
      entryCount: entryCount ?? this.entryCount,
      finishedAt: finishedAt ?? this.finishedAt,
      id: id ?? this.id,
      name: name ?? this.name,
      priority: priority ?? this.priority,
      source: source ?? this.source,
      startTime: startTime ?? this.startTime,
      status: status ?? this.status,
    );
  }

  TaskView copyWithWrapped({
    Wrapped<List<NamedRef>?>? assignees,
    Wrapped<int?>? creatorId,
    Wrapped<String?>? creatorName,
    Wrapped<String?>? detail,
    Wrapped<DateTime?>? endTime,
    Wrapped<List<JournalEntryView>?>? entries,
    Wrapped<int?>? entryCount,
    Wrapped<DateTime?>? finishedAt,
    Wrapped<int?>? id,
    Wrapped<String?>? name,
    Wrapped<String?>? priority,
    Wrapped<String?>? source,
    Wrapped<DateTime?>? startTime,
    Wrapped<String?>? status,
  }) {
    return TaskView(
      assignees: (assignees != null ? assignees.value : this.assignees),
      creatorId: (creatorId != null ? creatorId.value : this.creatorId),
      creatorName: (creatorName != null ? creatorName.value : this.creatorName),
      detail: (detail != null ? detail.value : this.detail),
      endTime: (endTime != null ? endTime.value : this.endTime),
      entries: (entries != null ? entries.value : this.entries),
      entryCount: (entryCount != null ? entryCount.value : this.entryCount),
      finishedAt: (finishedAt != null ? finishedAt.value : this.finishedAt),
      id: (id != null ? id.value : this.id),
      name: (name != null ? name.value : this.name),
      priority: (priority != null ? priority.value : this.priority),
      source: (source != null ? source.value : this.source),
      startTime: (startTime != null ? startTime.value : this.startTime),
      status: (status != null ? status.value : this.status),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class TeamView {
  const TeamView({
    this.derivedDepartmentId,
    this.derivedDepartmentName,
    this.id,
    this.leaderId,
    this.leaderName,
    this.members,
    this.name,
  });

  factory TeamView.fromJson(Map<String, dynamic> json) =>
      _$TeamViewFromJson(json);

  static const toJsonFactory = _$TeamViewToJson;
  Map<String, dynamic> toJson() => _$TeamViewToJson(this);

  @JsonKey(name: 'derivedDepartmentId')
  final int? derivedDepartmentId;
  @JsonKey(name: 'derivedDepartmentName')
  final String? derivedDepartmentName;
  @JsonKey(name: 'id')
  final int? id;
  @JsonKey(name: 'leaderId')
  final int? leaderId;
  @JsonKey(name: 'leaderName')
  final String? leaderName;
  @JsonKey(name: 'members', defaultValue: <NamedRef>[])
  final List<NamedRef>? members;
  @JsonKey(name: 'name')
  final String? name;
  static const fromJsonFactory = _$TeamViewFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is TeamView &&
            (identical(other.derivedDepartmentId, derivedDepartmentId) ||
                const DeepCollectionEquality().equals(
                  other.derivedDepartmentId,
                  derivedDepartmentId,
                )) &&
            (identical(other.derivedDepartmentName, derivedDepartmentName) ||
                const DeepCollectionEquality().equals(
                  other.derivedDepartmentName,
                  derivedDepartmentName,
                )) &&
            (identical(other.id, id) ||
                const DeepCollectionEquality().equals(other.id, id)) &&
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
            (identical(other.members, members) ||
                const DeepCollectionEquality().equals(
                  other.members,
                  members,
                )) &&
            (identical(other.name, name) ||
                const DeepCollectionEquality().equals(other.name, name)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(derivedDepartmentId) ^
      const DeepCollectionEquality().hash(derivedDepartmentName) ^
      const DeepCollectionEquality().hash(id) ^
      const DeepCollectionEquality().hash(leaderId) ^
      const DeepCollectionEquality().hash(leaderName) ^
      const DeepCollectionEquality().hash(members) ^
      const DeepCollectionEquality().hash(name) ^
      runtimeType.hashCode;
}

extension $TeamViewExtension on TeamView {
  TeamView copyWith({
    int? derivedDepartmentId,
    String? derivedDepartmentName,
    int? id,
    int? leaderId,
    String? leaderName,
    List<NamedRef>? members,
    String? name,
  }) {
    return TeamView(
      derivedDepartmentId: derivedDepartmentId ?? this.derivedDepartmentId,
      derivedDepartmentName:
          derivedDepartmentName ?? this.derivedDepartmentName,
      id: id ?? this.id,
      leaderId: leaderId ?? this.leaderId,
      leaderName: leaderName ?? this.leaderName,
      members: members ?? this.members,
      name: name ?? this.name,
    );
  }

  TeamView copyWithWrapped({
    Wrapped<int?>? derivedDepartmentId,
    Wrapped<String?>? derivedDepartmentName,
    Wrapped<int?>? id,
    Wrapped<int?>? leaderId,
    Wrapped<String?>? leaderName,
    Wrapped<List<NamedRef>?>? members,
    Wrapped<String?>? name,
  }) {
    return TeamView(
      derivedDepartmentId: (derivedDepartmentId != null
          ? derivedDepartmentId.value
          : this.derivedDepartmentId),
      derivedDepartmentName: (derivedDepartmentName != null
          ? derivedDepartmentName.value
          : this.derivedDepartmentName),
      id: (id != null ? id.value : this.id),
      leaderId: (leaderId != null ? leaderId.value : this.leaderId),
      leaderName: (leaderName != null ? leaderName.value : this.leaderName),
      members: (members != null ? members.value : this.members),
      name: (name != null ? name.value : this.name),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class UpdateProfileRequest {
  const UpdateProfileRequest({this.age, this.avatarUrl, this.mbti, this.name});

  factory UpdateProfileRequest.fromJson(Map<String, dynamic> json) =>
      _$UpdateProfileRequestFromJson(json);

  static const toJsonFactory = _$UpdateProfileRequestToJson;
  Map<String, dynamic> toJson() => _$UpdateProfileRequestToJson(this);

  @JsonKey(name: 'age')
  final int? age;
  @JsonKey(name: 'avatarUrl')
  final String? avatarUrl;
  @JsonKey(name: 'mbti')
  final String? mbti;
  @JsonKey(name: 'name')
  final String? name;
  static const fromJsonFactory = _$UpdateProfileRequestFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is UpdateProfileRequest &&
            (identical(other.age, age) ||
                const DeepCollectionEquality().equals(other.age, age)) &&
            (identical(other.avatarUrl, avatarUrl) ||
                const DeepCollectionEquality().equals(
                  other.avatarUrl,
                  avatarUrl,
                )) &&
            (identical(other.mbti, mbti) ||
                const DeepCollectionEquality().equals(other.mbti, mbti)) &&
            (identical(other.name, name) ||
                const DeepCollectionEquality().equals(other.name, name)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(age) ^
      const DeepCollectionEquality().hash(avatarUrl) ^
      const DeepCollectionEquality().hash(mbti) ^
      const DeepCollectionEquality().hash(name) ^
      runtimeType.hashCode;
}

extension $UpdateProfileRequestExtension on UpdateProfileRequest {
  UpdateProfileRequest copyWith({
    int? age,
    String? avatarUrl,
    String? mbti,
    String? name,
  }) {
    return UpdateProfileRequest(
      age: age ?? this.age,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      mbti: mbti ?? this.mbti,
      name: name ?? this.name,
    );
  }

  UpdateProfileRequest copyWithWrapped({
    Wrapped<int?>? age,
    Wrapped<String?>? avatarUrl,
    Wrapped<String?>? mbti,
    Wrapped<String?>? name,
  }) {
    return UpdateProfileRequest(
      age: (age != null ? age.value : this.age),
      avatarUrl: (avatarUrl != null ? avatarUrl.value : this.avatarUrl),
      mbti: (mbti != null ? mbti.value : this.mbti),
      name: (name != null ? name.value : this.name),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class UpdateTaskRequest {
  const UpdateTaskRequest({
    this.assigneeIds,
    this.detail,
    this.endTime,
    this.name,
    this.priority,
    this.startTime,
  });

  factory UpdateTaskRequest.fromJson(Map<String, dynamic> json) =>
      _$UpdateTaskRequestFromJson(json);

  static const toJsonFactory = _$UpdateTaskRequestToJson;
  Map<String, dynamic> toJson() => _$UpdateTaskRequestToJson(this);

  @JsonKey(name: 'assigneeIds', defaultValue: <int>[])
  final List<int>? assigneeIds;
  @JsonKey(name: 'detail')
  final String? detail;
  @JsonKey(name: 'endTime')
  final DateTime? endTime;
  @JsonKey(name: 'name')
  final String? name;
  @JsonKey(name: 'priority')
  final String? priority;
  @JsonKey(name: 'startTime')
  final DateTime? startTime;
  static const fromJsonFactory = _$UpdateTaskRequestFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is UpdateTaskRequest &&
            (identical(other.assigneeIds, assigneeIds) ||
                const DeepCollectionEquality().equals(
                  other.assigneeIds,
                  assigneeIds,
                )) &&
            (identical(other.detail, detail) ||
                const DeepCollectionEquality().equals(other.detail, detail)) &&
            (identical(other.endTime, endTime) ||
                const DeepCollectionEquality().equals(
                  other.endTime,
                  endTime,
                )) &&
            (identical(other.name, name) ||
                const DeepCollectionEquality().equals(other.name, name)) &&
            (identical(other.priority, priority) ||
                const DeepCollectionEquality().equals(
                  other.priority,
                  priority,
                )) &&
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
      const DeepCollectionEquality().hash(assigneeIds) ^
      const DeepCollectionEquality().hash(detail) ^
      const DeepCollectionEquality().hash(endTime) ^
      const DeepCollectionEquality().hash(name) ^
      const DeepCollectionEquality().hash(priority) ^
      const DeepCollectionEquality().hash(startTime) ^
      runtimeType.hashCode;
}

extension $UpdateTaskRequestExtension on UpdateTaskRequest {
  UpdateTaskRequest copyWith({
    List<int>? assigneeIds,
    String? detail,
    DateTime? endTime,
    String? name,
    String? priority,
    DateTime? startTime,
  }) {
    return UpdateTaskRequest(
      assigneeIds: assigneeIds ?? this.assigneeIds,
      detail: detail ?? this.detail,
      endTime: endTime ?? this.endTime,
      name: name ?? this.name,
      priority: priority ?? this.priority,
      startTime: startTime ?? this.startTime,
    );
  }

  UpdateTaskRequest copyWithWrapped({
    Wrapped<List<int>?>? assigneeIds,
    Wrapped<String?>? detail,
    Wrapped<DateTime?>? endTime,
    Wrapped<String?>? name,
    Wrapped<String?>? priority,
    Wrapped<DateTime?>? startTime,
  }) {
    return UpdateTaskRequest(
      assigneeIds: (assigneeIds != null ? assigneeIds.value : this.assigneeIds),
      detail: (detail != null ? detail.value : this.detail),
      endTime: (endTime != null ? endTime.value : this.endTime),
      name: (name != null ? name.value : this.name),
      priority: (priority != null ? priority.value : this.priority),
      startTime: (startTime != null ? startTime.value : this.startTime),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class UpdateUserRequest {
  const UpdateUserRequest({
    this.age,
    this.avatarUrl,
    this.departmentIds,
    this.jobTitle,
    this.mbti,
    this.name,
    this.password,
    this.position,
    this.teamIds,
  });

  factory UpdateUserRequest.fromJson(Map<String, dynamic> json) =>
      _$UpdateUserRequestFromJson(json);

  static const toJsonFactory = _$UpdateUserRequestToJson;
  Map<String, dynamic> toJson() => _$UpdateUserRequestToJson(this);

  @JsonKey(name: 'age')
  final int? age;
  @JsonKey(name: 'avatarUrl')
  final String? avatarUrl;
  @JsonKey(name: 'departmentIds', defaultValue: <int>[])
  final List<int>? departmentIds;
  @JsonKey(name: 'jobTitle')
  final String? jobTitle;
  @JsonKey(name: 'mbti')
  final String? mbti;
  @JsonKey(name: 'name')
  final String? name;
  @JsonKey(name: 'password')
  final String? password;
  @JsonKey(name: 'position')
  final String? position;
  @JsonKey(name: 'teamIds', defaultValue: <int>[])
  final List<int>? teamIds;
  static const fromJsonFactory = _$UpdateUserRequestFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is UpdateUserRequest &&
            (identical(other.age, age) ||
                const DeepCollectionEquality().equals(other.age, age)) &&
            (identical(other.avatarUrl, avatarUrl) ||
                const DeepCollectionEquality().equals(
                  other.avatarUrl,
                  avatarUrl,
                )) &&
            (identical(other.departmentIds, departmentIds) ||
                const DeepCollectionEquality().equals(
                  other.departmentIds,
                  departmentIds,
                )) &&
            (identical(other.jobTitle, jobTitle) ||
                const DeepCollectionEquality().equals(
                  other.jobTitle,
                  jobTitle,
                )) &&
            (identical(other.mbti, mbti) ||
                const DeepCollectionEquality().equals(other.mbti, mbti)) &&
            (identical(other.name, name) ||
                const DeepCollectionEquality().equals(other.name, name)) &&
            (identical(other.password, password) ||
                const DeepCollectionEquality().equals(
                  other.password,
                  password,
                )) &&
            (identical(other.position, position) ||
                const DeepCollectionEquality().equals(
                  other.position,
                  position,
                )) &&
            (identical(other.teamIds, teamIds) ||
                const DeepCollectionEquality().equals(other.teamIds, teamIds)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(age) ^
      const DeepCollectionEquality().hash(avatarUrl) ^
      const DeepCollectionEquality().hash(departmentIds) ^
      const DeepCollectionEquality().hash(jobTitle) ^
      const DeepCollectionEquality().hash(mbti) ^
      const DeepCollectionEquality().hash(name) ^
      const DeepCollectionEquality().hash(password) ^
      const DeepCollectionEquality().hash(position) ^
      const DeepCollectionEquality().hash(teamIds) ^
      runtimeType.hashCode;
}

extension $UpdateUserRequestExtension on UpdateUserRequest {
  UpdateUserRequest copyWith({
    int? age,
    String? avatarUrl,
    List<int>? departmentIds,
    String? jobTitle,
    String? mbti,
    String? name,
    String? password,
    String? position,
    List<int>? teamIds,
  }) {
    return UpdateUserRequest(
      age: age ?? this.age,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      departmentIds: departmentIds ?? this.departmentIds,
      jobTitle: jobTitle ?? this.jobTitle,
      mbti: mbti ?? this.mbti,
      name: name ?? this.name,
      password: password ?? this.password,
      position: position ?? this.position,
      teamIds: teamIds ?? this.teamIds,
    );
  }

  UpdateUserRequest copyWithWrapped({
    Wrapped<int?>? age,
    Wrapped<String?>? avatarUrl,
    Wrapped<List<int>?>? departmentIds,
    Wrapped<String?>? jobTitle,
    Wrapped<String?>? mbti,
    Wrapped<String?>? name,
    Wrapped<String?>? password,
    Wrapped<String?>? position,
    Wrapped<List<int>?>? teamIds,
  }) {
    return UpdateUserRequest(
      age: (age != null ? age.value : this.age),
      avatarUrl: (avatarUrl != null ? avatarUrl.value : this.avatarUrl),
      departmentIds: (departmentIds != null
          ? departmentIds.value
          : this.departmentIds),
      jobTitle: (jobTitle != null ? jobTitle.value : this.jobTitle),
      mbti: (mbti != null ? mbti.value : this.mbti),
      name: (name != null ? name.value : this.name),
      password: (password != null ? password.value : this.password),
      position: (position != null ? position.value : this.position),
      teamIds: (teamIds != null ? teamIds.value : this.teamIds),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class UserSummary {
  const UserSummary({
    this.age,
    this.avatarUrl,
    this.departments,
    this.id,
    this.jobTitle,
    this.mbti,
    this.name,
    this.position,
    this.recordStatus,
    this.teams,
    this.username,
  });

  factory UserSummary.fromJson(Map<String, dynamic> json) =>
      _$UserSummaryFromJson(json);

  static const toJsonFactory = _$UserSummaryToJson;
  Map<String, dynamic> toJson() => _$UserSummaryToJson(this);

  @JsonKey(name: 'age')
  final int? age;
  @JsonKey(name: 'avatarUrl')
  final String? avatarUrl;
  @JsonKey(name: 'departments', defaultValue: <NamedRef>[])
  final List<NamedRef>? departments;
  @JsonKey(name: 'id')
  final int? id;
  @JsonKey(name: 'jobTitle')
  final String? jobTitle;
  @JsonKey(name: 'mbti')
  final String? mbti;
  @JsonKey(name: 'name')
  final String? name;
  @JsonKey(name: 'position')
  final String? position;
  @JsonKey(name: 'recordStatus')
  final String? recordStatus;
  @JsonKey(name: 'teams', defaultValue: <NamedRef>[])
  final List<NamedRef>? teams;
  @JsonKey(name: 'username')
  final String? username;
  static const fromJsonFactory = _$UserSummaryFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is UserSummary &&
            (identical(other.age, age) ||
                const DeepCollectionEquality().equals(other.age, age)) &&
            (identical(other.avatarUrl, avatarUrl) ||
                const DeepCollectionEquality().equals(
                  other.avatarUrl,
                  avatarUrl,
                )) &&
            (identical(other.departments, departments) ||
                const DeepCollectionEquality().equals(
                  other.departments,
                  departments,
                )) &&
            (identical(other.id, id) ||
                const DeepCollectionEquality().equals(other.id, id)) &&
            (identical(other.jobTitle, jobTitle) ||
                const DeepCollectionEquality().equals(
                  other.jobTitle,
                  jobTitle,
                )) &&
            (identical(other.mbti, mbti) ||
                const DeepCollectionEquality().equals(other.mbti, mbti)) &&
            (identical(other.name, name) ||
                const DeepCollectionEquality().equals(other.name, name)) &&
            (identical(other.position, position) ||
                const DeepCollectionEquality().equals(
                  other.position,
                  position,
                )) &&
            (identical(other.recordStatus, recordStatus) ||
                const DeepCollectionEquality().equals(
                  other.recordStatus,
                  recordStatus,
                )) &&
            (identical(other.teams, teams) ||
                const DeepCollectionEquality().equals(other.teams, teams)) &&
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
      const DeepCollectionEquality().hash(avatarUrl) ^
      const DeepCollectionEquality().hash(departments) ^
      const DeepCollectionEquality().hash(id) ^
      const DeepCollectionEquality().hash(jobTitle) ^
      const DeepCollectionEquality().hash(mbti) ^
      const DeepCollectionEquality().hash(name) ^
      const DeepCollectionEquality().hash(position) ^
      const DeepCollectionEquality().hash(recordStatus) ^
      const DeepCollectionEquality().hash(teams) ^
      const DeepCollectionEquality().hash(username) ^
      runtimeType.hashCode;
}

extension $UserSummaryExtension on UserSummary {
  UserSummary copyWith({
    int? age,
    String? avatarUrl,
    List<NamedRef>? departments,
    int? id,
    String? jobTitle,
    String? mbti,
    String? name,
    String? position,
    String? recordStatus,
    List<NamedRef>? teams,
    String? username,
  }) {
    return UserSummary(
      age: age ?? this.age,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      departments: departments ?? this.departments,
      id: id ?? this.id,
      jobTitle: jobTitle ?? this.jobTitle,
      mbti: mbti ?? this.mbti,
      name: name ?? this.name,
      position: position ?? this.position,
      recordStatus: recordStatus ?? this.recordStatus,
      teams: teams ?? this.teams,
      username: username ?? this.username,
    );
  }

  UserSummary copyWithWrapped({
    Wrapped<int?>? age,
    Wrapped<String?>? avatarUrl,
    Wrapped<List<NamedRef>?>? departments,
    Wrapped<int?>? id,
    Wrapped<String?>? jobTitle,
    Wrapped<String?>? mbti,
    Wrapped<String?>? name,
    Wrapped<String?>? position,
    Wrapped<String?>? recordStatus,
    Wrapped<List<NamedRef>?>? teams,
    Wrapped<String?>? username,
  }) {
    return UserSummary(
      age: (age != null ? age.value : this.age),
      avatarUrl: (avatarUrl != null ? avatarUrl.value : this.avatarUrl),
      departments: (departments != null ? departments.value : this.departments),
      id: (id != null ? id.value : this.id),
      jobTitle: (jobTitle != null ? jobTitle.value : this.jobTitle),
      mbti: (mbti != null ? mbti.value : this.mbti),
      name: (name != null ? name.value : this.name),
      position: (position != null ? position.value : this.position),
      recordStatus: (recordStatus != null
          ? recordStatus.value
          : this.recordStatus),
      teams: (teams != null ? teams.value : this.teams),
      username: (username != null ? username.value : this.username),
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
