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

  ///管理端登录
  Future<chopper.Response<ApiResponseLoginResult>> apiAdminAuthLoginPost({
    required LoginRequest? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseLoginResult,
      () => ApiResponseLoginResult.fromJsonFactory,
    );

    return _apiAdminAuthLoginPost(body: body);
  }

  ///管理端登录
  @POST(path: '/api/admin/auth/login', optionalBody: true)
  Future<chopper.Response<ApiResponseLoginResult>> _apiAdminAuthLoginPost({
    @Body() required LoginRequest? body,
    @chopper.Tag()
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
  });

  ///校验当前管理端会话
  ///@param Authorization
  Future<chopper.Response<ApiResponseSessionInfo>> apiAdminAuthMeGet({
    String? authorization,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseSessionInfo,
      () => ApiResponseSessionInfo.fromJsonFactory,
    );

    return _apiAdminAuthMeGet(authorization: authorization?.toString());
  }

  ///校验当前管理端会话
  ///@param Authorization
  @GET(path: '/api/admin/auth/me')
  Future<chopper.Response<ApiResponseSessionInfo>> _apiAdminAuthMeGet({
    @Header('Authorization') String? authorization,
    @chopper.Tag()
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
  });

  ///查询管理端首次设置状态
  Future<chopper.Response<ApiResponseSetupStatus>> apiAdminAuthSetupGet() {
    generatedMapping.putIfAbsent(
      ApiResponseSetupStatus,
      () => ApiResponseSetupStatus.fromJsonFactory,
    );

    return _apiAdminAuthSetupGet();
  }

  ///查询管理端首次设置状态
  @GET(path: '/api/admin/auth/setup')
  Future<chopper.Response<ApiResponseSetupStatus>> _apiAdminAuthSetupGet({
    @chopper.Tag()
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
  });

  ///使用部署设置码注册管理员
  Future<chopper.Response<ApiResponseVoid>> apiAdminAuthSetupPost({
    required Registration? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseVoid,
      () => ApiResponseVoid.fromJsonFactory,
    );

    return _apiAdminAuthSetupPost(body: body);
  }

  ///使用部署设置码注册管理员
  @POST(path: '/api/admin/auth/setup', optionalBody: true)
  Future<chopper.Response<ApiResponseVoid>> _apiAdminAuthSetupPost({
    @Body() required Registration? body,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  ///@param page
  ///@param size
  Future<chopper.Response<ApiResponsePageResultDepartmentSummary>>
  apiAdminDepartmentsArchiveGet({String? authorization, int? page, int? size}) {
    generatedMapping.putIfAbsent(
      ApiResponsePageResultDepartmentSummary,
      () => ApiResponsePageResultDepartmentSummary.fromJsonFactory,
    );

    return _apiAdminDepartmentsArchiveGet(
      authorization: authorization?.toString(),
      page: page,
      size: size,
    );
  }

  ///
  ///@param Authorization
  ///@param page
  ///@param size
  @GET(path: '/api/admin/departments/archive')
  Future<chopper.Response<ApiResponsePageResultDepartmentSummary>>
  _apiAdminDepartmentsArchiveGet({
    @Header('Authorization') String? authorization,
    @Query('page') int? page,
    @Query('size') int? size,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  ///@param keyword
  ///@param page
  ///@param size
  Future<chopper.Response<ApiResponsePageResultTaskHistoryTask>>
  apiAdminTaskHistoryGet({
    String? authorization,
    String? keyword,
    int? page,
    int? size,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponsePageResultTaskHistoryTask,
      () => ApiResponsePageResultTaskHistoryTask.fromJsonFactory,
    );

    return _apiAdminTaskHistoryGet(
      authorization: authorization?.toString(),
      keyword: keyword,
      page: page,
      size: size,
    );
  }

  ///
  ///@param Authorization
  ///@param keyword
  ///@param page
  ///@param size
  @GET(path: '/api/admin/task-history')
  Future<chopper.Response<ApiResponsePageResultTaskHistoryTask>>
  _apiAdminTaskHistoryGet({
    @Header('Authorization') String? authorization,
    @Query('keyword') String? keyword,
    @Query('page') int? page,
    @Query('size') int? size,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  ///@param keyword
  ///@param page
  ///@param size
  Future<chopper.Response<ApiResponsePageResultTaskHistoryTask>>
  apiAdminTaskHistoryArchiveGet({
    String? authorization,
    String? keyword,
    int? page,
    int? size,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponsePageResultTaskHistoryTask,
      () => ApiResponsePageResultTaskHistoryTask.fromJsonFactory,
    );

    return _apiAdminTaskHistoryArchiveGet(
      authorization: authorization?.toString(),
      keyword: keyword,
      page: page,
      size: size,
    );
  }

  ///
  ///@param Authorization
  ///@param keyword
  ///@param page
  ///@param size
  @GET(path: '/api/admin/task-history/archive')
  Future<chopper.Response<ApiResponsePageResultTaskHistoryTask>>
  _apiAdminTaskHistoryArchiveGet({
    @Header('Authorization') String? authorization,
    @Query('keyword') String? keyword,
    @Query('page') int? page,
    @Query('size') int? size,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  ///@param taskId
  ///@param page
  ///@param size
  Future<chopper.Response<ApiResponsePageResultTaskHistoryVersion>>
  apiAdminTaskHistoryArchiveTaskIdVersionsGet({
    String? authorization,
    required int? taskId,
    int? page,
    int? size,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponsePageResultTaskHistoryVersion,
      () => ApiResponsePageResultTaskHistoryVersion.fromJsonFactory,
    );

    return _apiAdminTaskHistoryArchiveTaskIdVersionsGet(
      authorization: authorization?.toString(),
      taskId: taskId,
      page: page,
      size: size,
    );
  }

  ///
  ///@param Authorization
  ///@param taskId
  ///@param page
  ///@param size
  @GET(path: '/api/admin/task-history/archive/{taskId}/versions')
  Future<chopper.Response<ApiResponsePageResultTaskHistoryVersion>>
  _apiAdminTaskHistoryArchiveTaskIdVersionsGet({
    @Header('Authorization') String? authorization,
    @Path('taskId') required int? taskId,
    @Query('page') int? page,
    @Query('size') int? size,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  ///@param taskId
  ///@param versionId
  Future<chopper.Response<ApiResponseTaskHistoryDetail>>
  apiAdminTaskHistoryArchiveTaskIdVersionsVersionIdGet({
    String? authorization,
    required int? taskId,
    required int? versionId,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseTaskHistoryDetail,
      () => ApiResponseTaskHistoryDetail.fromJsonFactory,
    );

    return _apiAdminTaskHistoryArchiveTaskIdVersionsVersionIdGet(
      authorization: authorization?.toString(),
      taskId: taskId,
      versionId: versionId,
    );
  }

  ///
  ///@param Authorization
  ///@param taskId
  ///@param versionId
  @GET(path: '/api/admin/task-history/archive/{taskId}/versions/{versionId}')
  Future<chopper.Response<ApiResponseTaskHistoryDetail>>
  _apiAdminTaskHistoryArchiveTaskIdVersionsVersionIdGet({
    @Header('Authorization') String? authorization,
    @Path('taskId') required int? taskId,
    @Path('versionId') required int? versionId,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  ///@param taskId
  Future<chopper.Response<ApiResponseTaskHistoryDetail>>
  apiAdminTaskHistoryTaskIdRestorePost({
    String? authorization,
    required int? taskId,
    required TaskHistoryRestoreRequest? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseTaskHistoryDetail,
      () => ApiResponseTaskHistoryDetail.fromJsonFactory,
    );

    return _apiAdminTaskHistoryTaskIdRestorePost(
      authorization: authorization?.toString(),
      taskId: taskId,
      body: body,
    );
  }

  ///
  ///@param Authorization
  ///@param taskId
  @POST(path: '/api/admin/task-history/{taskId}/restore', optionalBody: true)
  Future<chopper.Response<ApiResponseTaskHistoryDetail>>
  _apiAdminTaskHistoryTaskIdRestorePost({
    @Header('Authorization') String? authorization,
    @Path('taskId') required int? taskId,
    @Body() required TaskHistoryRestoreRequest? body,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  ///@param taskId
  ///@param page
  ///@param size
  Future<chopper.Response<ApiResponsePageResultTaskHistoryVersion>>
  apiAdminTaskHistoryTaskIdVersionsGet({
    String? authorization,
    required int? taskId,
    int? page,
    int? size,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponsePageResultTaskHistoryVersion,
      () => ApiResponsePageResultTaskHistoryVersion.fromJsonFactory,
    );

    return _apiAdminTaskHistoryTaskIdVersionsGet(
      authorization: authorization?.toString(),
      taskId: taskId,
      page: page,
      size: size,
    );
  }

  ///
  ///@param Authorization
  ///@param taskId
  ///@param page
  ///@param size
  @GET(path: '/api/admin/task-history/{taskId}/versions')
  Future<chopper.Response<ApiResponsePageResultTaskHistoryVersion>>
  _apiAdminTaskHistoryTaskIdVersionsGet({
    @Header('Authorization') String? authorization,
    @Path('taskId') required int? taskId,
    @Query('page') int? page,
    @Query('size') int? size,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  ///@param taskId
  ///@param versionId
  Future<chopper.Response<ApiResponseTaskHistoryDetail>>
  apiAdminTaskHistoryTaskIdVersionsVersionIdGet({
    String? authorization,
    required int? taskId,
    required int? versionId,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseTaskHistoryDetail,
      () => ApiResponseTaskHistoryDetail.fromJsonFactory,
    );

    return _apiAdminTaskHistoryTaskIdVersionsVersionIdGet(
      authorization: authorization?.toString(),
      taskId: taskId,
      versionId: versionId,
    );
  }

  ///
  ///@param Authorization
  ///@param taskId
  ///@param versionId
  @GET(path: '/api/admin/task-history/{taskId}/versions/{versionId}')
  Future<chopper.Response<ApiResponseTaskHistoryDetail>>
  _apiAdminTaskHistoryTaskIdVersionsVersionIdGet({
    @Header('Authorization') String? authorization,
    @Path('taskId') required int? taskId,
    @Path('versionId') required int? versionId,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  ///@param status
  ///@param keyword
  ///@param rangeStart
  ///@param rangeEnd
  ///@param departmentId
  ///@param creatorId
  ///@param responsibleUserId
  ///@param page
  ///@param size
  Future<chopper.Response<ApiResponsePageResultTaskSummaryResponse>>
  apiAdminTasksArchiveGet({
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
  }) {
    generatedMapping.putIfAbsent(
      ApiResponsePageResultTaskSummaryResponse,
      () => ApiResponsePageResultTaskSummaryResponse.fromJsonFactory,
    );

    return _apiAdminTasksArchiveGet(
      authorization: authorization?.toString(),
      status: status,
      keyword: keyword,
      rangeStart: rangeStart,
      rangeEnd: rangeEnd,
      departmentId: departmentId,
      creatorId: creatorId,
      responsibleUserId: responsibleUserId,
      page: page,
      size: size,
    );
  }

  ///
  ///@param Authorization
  ///@param status
  ///@param keyword
  ///@param rangeStart
  ///@param rangeEnd
  ///@param departmentId
  ///@param creatorId
  ///@param responsibleUserId
  ///@param page
  ///@param size
  @GET(path: '/api/admin/tasks/archive')
  Future<chopper.Response<ApiResponsePageResultTaskSummaryResponse>>
  _apiAdminTasksArchiveGet({
    @Header('Authorization') String? authorization,
    @Query('status') List<String>? status,
    @Query('keyword') String? keyword,
    @Query('rangeStart') String? rangeStart,
    @Query('rangeEnd') String? rangeEnd,
    @Query('departmentId') int? departmentId,
    @Query('creatorId') int? creatorId,
    @Query('responsibleUserId') int? responsibleUserId,
    @Query('page') int? page,
    @Query('size') int? size,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  ///@param taskId
  Future<chopper.Response<ApiResponseTaskDetailResponse>>
  apiAdminTasksArchiveTaskIdGet({String? authorization, required int? taskId}) {
    generatedMapping.putIfAbsent(
      ApiResponseTaskDetailResponse,
      () => ApiResponseTaskDetailResponse.fromJsonFactory,
    );

    return _apiAdminTasksArchiveTaskIdGet(
      authorization: authorization?.toString(),
      taskId: taskId,
    );
  }

  ///
  ///@param Authorization
  ///@param taskId
  @GET(path: '/api/admin/tasks/archive/{taskId}')
  Future<chopper.Response<ApiResponseTaskDetailResponse>>
  _apiAdminTasksArchiveTaskIdGet({
    @Header('Authorization') String? authorization,
    @Path('taskId') required int? taskId,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  ///@param page
  ///@param size
  Future<chopper.Response<ApiResponsePageResultTeamSummary>>
  apiAdminTeamsArchiveGet({String? authorization, int? page, int? size}) {
    generatedMapping.putIfAbsent(
      ApiResponsePageResultTeamSummary,
      () => ApiResponsePageResultTeamSummary.fromJsonFactory,
    );

    return _apiAdminTeamsArchiveGet(
      authorization: authorization?.toString(),
      page: page,
      size: size,
    );
  }

  ///
  ///@param Authorization
  ///@param page
  ///@param size
  @GET(path: '/api/admin/teams/archive')
  Future<chopper.Response<ApiResponsePageResultTeamSummary>>
  _apiAdminTeamsArchiveGet({
    @Header('Authorization') String? authorization,
    @Query('page') int? page,
    @Query('size') int? size,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  ///@param holderId
  ///@param date
  Future<chopper.Response<ApiResponseReportReadResult>> apiAiReportsGet({
    String? authorization,
    int? holderId,
    String? date,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseReportReadResult,
      () => ApiResponseReportReadResult.fromJsonFactory,
    );

    return _apiAiReportsGet(
      authorization: authorization?.toString(),
      holderId: holderId,
      date: date,
    );
  }

  ///
  ///@param Authorization
  ///@param holderId
  ///@param date
  @GET(path: '/api/ai/reports')
  Future<chopper.Response<ApiResponseReportReadResult>> _apiAiReportsGet({
    @Header('Authorization') String? authorization,
    @Query('holderId') int? holderId,
    @Query('date') String? date,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  Future<chopper.Response<ApiResponseReportReadResult>> apiAiReportsRetryPost({
    String? authorization,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseReportReadResult,
      () => ApiResponseReportReadResult.fromJsonFactory,
    );

    return _apiAiReportsRetryPost(authorization: authorization?.toString());
  }

  ///
  ///@param Authorization
  @POST(path: '/api/ai/reports/retry', optionalBody: true)
  Future<chopper.Response<ApiResponseReportReadResult>> _apiAiReportsRetryPost({
    @Header('Authorization') String? authorization,
    @chopper.Tag()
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
  });

  ///读取系统日志
  ///@param Authorization
  ///@param start 业务日期起点 YYYY-MM-DD；与 end 成对
  ///@param end 业务日期终点 YYYY-MM-DD；与 start 成对
  ///@param actorKeyword 操作者姓名快照关键词
  ///@param action 固定动作码
  ///@param targetType 目标类型
  ///@param success 结果筛选；true 只看成功，false 只看失败，缺省全部
  ///@param page 页码从 0 起，默认 0
  ///@param size 每页条数，默认 20，范围 1–100
  Future<chopper.Response<ApiResponsePageResultAuditLogItem>> apiAuditLogsGet({
    String? authorization,
    String? start,
    String? end,
    String? actorKeyword,
    String? action,
    String? targetType,
    bool? success,
    int? page,
    int? size,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponsePageResultAuditLogItem,
      () => ApiResponsePageResultAuditLogItem.fromJsonFactory,
    );

    return _apiAuditLogsGet(
      authorization: authorization?.toString(),
      start: start,
      end: end,
      actorKeyword: actorKeyword,
      action: action,
      targetType: targetType,
      success: success,
      page: page,
      size: size,
    );
  }

  ///读取系统日志
  ///@param Authorization
  ///@param start 业务日期起点 YYYY-MM-DD；与 end 成对
  ///@param end 业务日期终点 YYYY-MM-DD；与 start 成对
  ///@param actorKeyword 操作者姓名快照关键词
  ///@param action 固定动作码
  ///@param targetType 目标类型
  ///@param success 结果筛选；true 只看成功，false 只看失败，缺省全部
  ///@param page 页码从 0 起，默认 0
  ///@param size 每页条数，默认 20，范围 1–100
  @GET(path: '/api/audit-logs')
  Future<chopper.Response<ApiResponsePageResultAuditLogItem>> _apiAuditLogsGet({
    @Header('Authorization') String? authorization,
    @Query('start') String? start,
    @Query('end') String? end,
    @Query('actorKeyword') String? actorKeyword,
    @Query('action') String? action,
    @Query('targetType') String? targetType,
    @Query('success') bool? success,
    @Query('page') int? page,
    @Query('size') int? size,
    @chopper.Tag()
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
  });

  ///按时间与来源读取认证防护计数
  ///@param Authorization
  ///@param from 起始时刻，带 Z/偏移的 ISO-8601；包含
  ///@param to 结束时刻，带 Z/偏移的 ISO-8601；不包含
  ///@param source 原始来源精确过滤；与 sourceKey 互斥，缺省汇总全部
  ///@param sourceKey 日志中的稳定来源键 h:<sha256>；与 source 互斥
  Future<chopper.Response<ApiResponseAuthMetricsResponse>>
  apiAuditLogsAuthMetricsGet({
    String? authorization,
    required String? from,
    required String? to,
    String? source,
    String? sourceKey,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseAuthMetricsResponse,
      () => ApiResponseAuthMetricsResponse.fromJsonFactory,
    );

    return _apiAuditLogsAuthMetricsGet(
      authorization: authorization?.toString(),
      from: from,
      to: to,
      source: source,
      sourceKey: sourceKey,
    );
  }

  ///按时间与来源读取认证防护计数
  ///@param Authorization
  ///@param from 起始时刻，带 Z/偏移的 ISO-8601；包含
  ///@param to 结束时刻，带 Z/偏移的 ISO-8601；不包含
  ///@param source 原始来源精确过滤；与 sourceKey 互斥，缺省汇总全部
  ///@param sourceKey 日志中的稳定来源键 h:<sha256>；与 source 互斥
  @GET(path: '/api/audit-logs/auth-metrics')
  Future<chopper.Response<ApiResponseAuthMetricsResponse>>
  _apiAuditLogsAuthMetricsGet({
    @Header('Authorization') String? authorization,
    @Query('from') required String? from,
    @Query('to') required String? to,
    @Query('source') String? source,
    @Query('sourceKey') String? sourceKey,
    @chopper.Tag()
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
  });

  ///最近52周操作结果统计
  ///@param Authorization
  Future<chopper.Response<ApiResponseAuditStatsResponse>> apiAuditLogsStatsGet({
    String? authorization,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseAuditStatsResponse,
      () => ApiResponseAuditStatsResponse.fromJsonFactory,
    );

    return _apiAuditLogsStatsGet(authorization: authorization?.toString());
  }

  ///最近52周操作结果统计
  ///@param Authorization
  @GET(path: '/api/audit-logs/stats')
  Future<chopper.Response<ApiResponseAuditStatsResponse>>
  _apiAuditLogsStatsGet({
    @Header('Authorization') String? authorization,
    @chopper.Tag()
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
  });

  ///员工端登录
  Future<chopper.Response<ApiResponseLoginResult>> apiAuthLoginPost({
    required LoginRequest? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseLoginResult,
      () => ApiResponseLoginResult.fromJsonFactory,
    );

    return _apiAuthLoginPost(body: body);
  }

  ///员工端登录
  @POST(path: '/api/auth/login', optionalBody: true)
  Future<chopper.Response<ApiResponseLoginResult>> _apiAuthLoginPost({
    @Body() required LoginRequest? body,
    @chopper.Tag()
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
  });

  ///退出当前会话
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

  ///退出当前会话
  ///@param Authorization
  @POST(path: '/api/auth/logout', optionalBody: true)
  Future<chopper.Response<ApiResponseVoid>> _apiAuthLogoutPost({
    @Header('Authorization') String? authorization,
    @chopper.Tag()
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
  });

  ///校验当前员工端会话
  ///@param Authorization
  Future<chopper.Response<ApiResponseSessionInfo>> apiAuthMeGet({
    String? authorization,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseSessionInfo,
      () => ApiResponseSessionInfo.fromJsonFactory,
    );

    return _apiAuthMeGet(authorization: authorization?.toString());
  }

  ///校验当前员工端会话
  ///@param Authorization
  @GET(path: '/api/auth/me')
  Future<chopper.Response<ApiResponseSessionInfo>> _apiAuthMeGet({
    @Header('Authorization') String? authorization,
    @chopper.Tag()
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
  });

  ///刷新员工端访问凭据
  ///@param Authorization
  Future<chopper.Response<ApiResponseLoginResult>> apiAuthRefreshPost({
    String? authorization,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseLoginResult,
      () => ApiResponseLoginResult.fromJsonFactory,
    );

    return _apiAuthRefreshPost(authorization: authorization?.toString());
  }

  ///刷新员工端访问凭据
  ///@param Authorization
  @POST(path: '/api/auth/refresh', optionalBody: true)
  Future<chopper.Response<ApiResponseLoginResult>> _apiAuthRefreshPost({
    @Header('Authorization') String? authorization,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  ///@param targetType
  ///@param targetId
  ///@param page
  ///@param size
  Future<chopper.Response<ApiResponsePageResultCommentView>> apiCommentsGet({
    String? authorization,
    required enums.ApiCommentsGetTargetType? targetType,
    required int? targetId,
    int? page,
    int? size,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponsePageResultCommentView,
      () => ApiResponsePageResultCommentView.fromJsonFactory,
    );

    return _apiCommentsGet(
      authorization: authorization?.toString(),
      targetType: targetType?.value?.toString(),
      targetId: targetId,
      page: page,
      size: size,
    );
  }

  ///
  ///@param Authorization
  ///@param targetType
  ///@param targetId
  ///@param page
  ///@param size
  @GET(path: '/api/comments')
  Future<chopper.Response<ApiResponsePageResultCommentView>> _apiCommentsGet({
    @Header('Authorization') String? authorization,
    @Query('targetType') required String? targetType,
    @Query('targetId') required int? targetId,
    @Query('page') int? page,
    @Query('size') int? size,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  Future<chopper.Response<ApiResponseCommentView>> apiCommentsPost({
    String? authorization,
    required CommentWrite? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseCommentView,
      () => ApiResponseCommentView.fromJsonFactory,
    );

    return _apiCommentsPost(
      authorization: authorization?.toString(),
      body: body,
    );
  }

  ///
  ///@param Authorization
  @POST(path: '/api/comments', optionalBody: true)
  Future<chopper.Response<ApiResponseCommentView>> _apiCommentsPost({
    @Header('Authorization') String? authorization,
    @Body() required CommentWrite? body,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  ///@param keyword
  ///@param page
  ///@param size
  Future<chopper.Response<ApiResponsePageResultCustomerDetail>>
  apiCustomersGet({
    String? authorization,
    String? keyword,
    int? page,
    int? size,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponsePageResultCustomerDetail,
      () => ApiResponsePageResultCustomerDetail.fromJsonFactory,
    );

    return _apiCustomersGet(
      authorization: authorization?.toString(),
      keyword: keyword,
      page: page,
      size: size,
    );
  }

  ///
  ///@param Authorization
  ///@param keyword
  ///@param page
  ///@param size
  @GET(path: '/api/customers')
  Future<chopper.Response<ApiResponsePageResultCustomerDetail>>
  _apiCustomersGet({
    @Header('Authorization') String? authorization,
    @Query('keyword') String? keyword,
    @Query('page') int? page,
    @Query('size') int? size,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  Future<chopper.Response<ApiResponseCustomerDetail>> apiCustomersPost({
    String? authorization,
    required CustomerCreateRequest? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseCustomerDetail,
      () => ApiResponseCustomerDetail.fromJsonFactory,
    );

    return _apiCustomersPost(
      authorization: authorization?.toString(),
      body: body,
    );
  }

  ///
  ///@param Authorization
  @POST(path: '/api/customers', optionalBody: true)
  Future<chopper.Response<ApiResponseCustomerDetail>> _apiCustomersPost({
    @Header('Authorization') String? authorization,
    @Body() required CustomerCreateRequest? body,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  ///@param keyword
  ///@param page
  ///@param size
  ///@param customerType
  Future<chopper.Response<ApiResponseCustomerDirectoryView>>
  apiCustomersDirectoryGet({
    String? authorization,
    String? keyword,
    int? page,
    int? size,
    enums.ApiCustomersDirectoryGetCustomerType? customerType,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseCustomerDirectoryView,
      () => ApiResponseCustomerDirectoryView.fromJsonFactory,
    );

    return _apiCustomersDirectoryGet(
      authorization: authorization?.toString(),
      keyword: keyword,
      page: page,
      size: size,
      customerType: customerType?.value?.toString(),
    );
  }

  ///
  ///@param Authorization
  ///@param keyword
  ///@param page
  ///@param size
  ///@param customerType
  @GET(path: '/api/customers/directory')
  Future<chopper.Response<ApiResponseCustomerDirectoryView>>
  _apiCustomersDirectoryGet({
    @Header('Authorization') String? authorization,
    @Query('keyword') String? keyword,
    @Query('page') int? page,
    @Query('size') int? size,
    @Query('customerType') String? customerType,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  Future<chopper.Response<ApiResponseCustomerImportResult>>
  apiCustomersImportPost({
    String? authorization,
    required CustomerImportRequest? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseCustomerImportResult,
      () => ApiResponseCustomerImportResult.fromJsonFactory,
    );

    return _apiCustomersImportPost(
      authorization: authorization?.toString(),
      body: body,
    );
  }

  ///
  ///@param Authorization
  @POST(path: '/api/customers/import', optionalBody: true)
  Future<chopper.Response<ApiResponseCustomerImportResult>>
  _apiCustomersImportPost({
    @Header('Authorization') String? authorization,
    @Body() required CustomerImportRequest? body,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  Future<chopper.Response<ApiResponseCustomerImportPreview>>
  apiCustomersImportPreviewPost({
    String? authorization,
    required CustomerImportRequest? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseCustomerImportPreview,
      () => ApiResponseCustomerImportPreview.fromJsonFactory,
    );

    return _apiCustomersImportPreviewPost(
      authorization: authorization?.toString(),
      body: body,
    );
  }

  ///
  ///@param Authorization
  @POST(path: '/api/customers/import/preview', optionalBody: true)
  Future<chopper.Response<ApiResponseCustomerImportPreview>>
  _apiCustomersImportPreviewPost({
    @Header('Authorization') String? authorization,
    @Body() required CustomerImportRequest? body,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  ///@param taskId
  ///@param keyword
  ///@param page
  ///@param size
  Future<chopper.Response<ApiResponsePageResultCustomerSummary>>
  apiCustomersTaskCandidatesGet({
    String? authorization,
    required int? taskId,
    String? keyword,
    int? page,
    int? size,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponsePageResultCustomerSummary,
      () => ApiResponsePageResultCustomerSummary.fromJsonFactory,
    );

    return _apiCustomersTaskCandidatesGet(
      authorization: authorization?.toString(),
      taskId: taskId,
      keyword: keyword,
      page: page,
      size: size,
    );
  }

  ///
  ///@param Authorization
  ///@param taskId
  ///@param keyword
  ///@param page
  ///@param size
  @GET(path: '/api/customers/task-candidates')
  Future<chopper.Response<ApiResponsePageResultCustomerSummary>>
  _apiCustomersTaskCandidatesGet({
    @Header('Authorization') String? authorization,
    @Query('taskId') required int? taskId,
    @Query('keyword') String? keyword,
    @Query('page') int? page,
    @Query('size') int? size,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  ///@param keyword
  ///@param page
  ///@param size
  Future<chopper.Response<ApiResponsePageResultCustomerSummary>>
  apiCustomersTaskCreateCandidatesGet({
    String? authorization,
    String? keyword,
    int? page,
    int? size,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponsePageResultCustomerSummary,
      () => ApiResponsePageResultCustomerSummary.fromJsonFactory,
    );

    return _apiCustomersTaskCreateCandidatesGet(
      authorization: authorization?.toString(),
      keyword: keyword,
      page: page,
      size: size,
    );
  }

  ///
  ///@param Authorization
  ///@param keyword
  ///@param page
  ///@param size
  @GET(path: '/api/customers/task-create-candidates')
  Future<chopper.Response<ApiResponsePageResultCustomerSummary>>
  _apiCustomersTaskCreateCandidatesGet({
    @Header('Authorization') String? authorization,
    @Query('keyword') String? keyword,
    @Query('page') int? page,
    @Query('size') int? size,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  ///@param id
  Future<chopper.Response<ApiResponseCustomerDetail>> apiCustomersIdGet({
    String? authorization,
    required int? id,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseCustomerDetail,
      () => ApiResponseCustomerDetail.fromJsonFactory,
    );

    return _apiCustomersIdGet(authorization: authorization?.toString(), id: id);
  }

  ///
  ///@param Authorization
  ///@param id
  @GET(path: '/api/customers/{id}')
  Future<chopper.Response<ApiResponseCustomerDetail>> _apiCustomersIdGet({
    @Header('Authorization') String? authorization,
    @Path('id') required int? id,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  ///@param id
  Future<chopper.Response<ApiResponseCustomerDetail>> apiCustomersIdPatch({
    String? authorization,
    required int? id,
    required CustomerUpdateRequest? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseCustomerDetail,
      () => ApiResponseCustomerDetail.fromJsonFactory,
    );

    return _apiCustomersIdPatch(
      authorization: authorization?.toString(),
      id: id,
      body: body,
    );
  }

  ///
  ///@param Authorization
  ///@param id
  @PATCH(path: '/api/customers/{id}', optionalBody: true)
  Future<chopper.Response<ApiResponseCustomerDetail>> _apiCustomersIdPatch({
    @Header('Authorization') String? authorization,
    @Path('id') required int? id,
    @Body() required CustomerUpdateRequest? body,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  ///@param id
  ///@param page
  ///@param size
  Future<chopper.Response<ApiResponsePageResultCustomerLiaison>>
  apiCustomersIdLiaisonsGet({
    String? authorization,
    required int? id,
    int? page,
    int? size,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponsePageResultCustomerLiaison,
      () => ApiResponsePageResultCustomerLiaison.fromJsonFactory,
    );

    return _apiCustomersIdLiaisonsGet(
      authorization: authorization?.toString(),
      id: id,
      page: page,
      size: size,
    );
  }

  ///
  ///@param Authorization
  ///@param id
  ///@param page
  ///@param size
  @GET(path: '/api/customers/{id}/liaisons')
  Future<chopper.Response<ApiResponsePageResultCustomerLiaison>>
  _apiCustomersIdLiaisonsGet({
    @Header('Authorization') String? authorization,
    @Path('id') required int? id,
    @Query('page') int? page,
    @Query('size') int? size,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  ///@param id
  Future<chopper.Response<ApiResponseCustomerLiaison>>
  apiCustomersIdLiaisonsPost({
    String? authorization,
    required int? id,
    required CustomerLiaisonCreateRequest? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseCustomerLiaison,
      () => ApiResponseCustomerLiaison.fromJsonFactory,
    );

    return _apiCustomersIdLiaisonsPost(
      authorization: authorization?.toString(),
      id: id,
      body: body,
    );
  }

  ///
  ///@param Authorization
  ///@param id
  @POST(path: '/api/customers/{id}/liaisons', optionalBody: true)
  Future<chopper.Response<ApiResponseCustomerLiaison>>
  _apiCustomersIdLiaisonsPost({
    @Header('Authorization') String? authorization,
    @Path('id') required int? id,
    @Body() required CustomerLiaisonCreateRequest? body,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  ///@param id
  ///@param liaisonId
  ///@param positionSize
  Future<chopper.Response<ApiResponseCustomerLiaison>>
  apiCustomersIdLiaisonsLiaisonIdGet({
    String? authorization,
    required int? id,
    required int? liaisonId,
    String? positionSize,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseCustomerLiaison,
      () => ApiResponseCustomerLiaison.fromJsonFactory,
    );

    return _apiCustomersIdLiaisonsLiaisonIdGet(
      authorization: authorization?.toString(),
      id: id,
      liaisonId: liaisonId,
      positionSize: positionSize,
    );
  }

  ///
  ///@param Authorization
  ///@param id
  ///@param liaisonId
  ///@param positionSize
  @GET(path: '/api/customers/{id}/liaisons/{liaisonId}')
  Future<chopper.Response<ApiResponseCustomerLiaison>>
  _apiCustomersIdLiaisonsLiaisonIdGet({
    @Header('Authorization') String? authorization,
    @Path('id') required int? id,
    @Path('liaisonId') required int? liaisonId,
    @Query('positionSize') String? positionSize,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  ///@param id
  ///@param liaisonId
  Future<chopper.Response<ApiResponseCustomerLiaison>>
  apiCustomersIdLiaisonsLiaisonIdReviewPost({
    String? authorization,
    required int? id,
    required int? liaisonId,
    required CustomerLiaisonReviewRequest? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseCustomerLiaison,
      () => ApiResponseCustomerLiaison.fromJsonFactory,
    );

    return _apiCustomersIdLiaisonsLiaisonIdReviewPost(
      authorization: authorization?.toString(),
      id: id,
      liaisonId: liaisonId,
      body: body,
    );
  }

  ///
  ///@param Authorization
  ///@param id
  ///@param liaisonId
  @POST(
    path: '/api/customers/{id}/liaisons/{liaisonId}/review',
    optionalBody: true,
  )
  Future<chopper.Response<ApiResponseCustomerLiaison>>
  _apiCustomersIdLiaisonsLiaisonIdReviewPost({
    @Header('Authorization') String? authorization,
    @Path('id') required int? id,
    @Path('liaisonId') required int? liaisonId,
    @Body() required CustomerLiaisonReviewRequest? body,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  ///@param id
  ///@param page
  ///@param size
  Future<chopper.Response<ApiResponsePageResultCustomerUserGrantView>>
  apiCustomersIdUsersGet({
    String? authorization,
    required int? id,
    int? page,
    int? size,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponsePageResultCustomerUserGrantView,
      () => ApiResponsePageResultCustomerUserGrantView.fromJsonFactory,
    );

    return _apiCustomersIdUsersGet(
      authorization: authorization?.toString(),
      id: id,
      page: page,
      size: size,
    );
  }

  ///
  ///@param Authorization
  ///@param id
  ///@param page
  ///@param size
  @GET(path: '/api/customers/{id}/users')
  Future<chopper.Response<ApiResponsePageResultCustomerUserGrantView>>
  _apiCustomersIdUsersGet({
    @Header('Authorization') String? authorization,
    @Path('id') required int? id,
    @Query('page') int? page,
    @Query('size') int? size,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  ///@param id
  Future<chopper.Response<ApiResponseCustomerUserGrantView>>
  apiCustomersIdUsersPost({
    String? authorization,
    required int? id,
    required CustomerUserCreateRequest? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseCustomerUserGrantView,
      () => ApiResponseCustomerUserGrantView.fromJsonFactory,
    );

    return _apiCustomersIdUsersPost(
      authorization: authorization?.toString(),
      id: id,
      body: body,
    );
  }

  ///
  ///@param Authorization
  ///@param id
  @POST(path: '/api/customers/{id}/users', optionalBody: true)
  Future<chopper.Response<ApiResponseCustomerUserGrantView>>
  _apiCustomersIdUsersPost({
    @Header('Authorization') String? authorization,
    @Path('id') required int? id,
    @Body() required CustomerUserCreateRequest? body,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  ///@param id
  ///@param userId
  Future<chopper.Response<ApiResponseVoid>> apiCustomersIdUsersUserIdDelete({
    String? authorization,
    required int? id,
    required int? userId,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseVoid,
      () => ApiResponseVoid.fromJsonFactory,
    );

    return _apiCustomersIdUsersUserIdDelete(
      authorization: authorization?.toString(),
      id: id,
      userId: userId,
    );
  }

  ///
  ///@param Authorization
  ///@param id
  ///@param userId
  @DELETE(path: '/api/customers/{id}/users/{userId}')
  Future<chopper.Response<ApiResponseVoid>> _apiCustomersIdUsersUserIdDelete({
    @Header('Authorization') String? authorization,
    @Path('id') required int? id,
    @Path('userId') required int? userId,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  ///@param id
  ///@param userId
  Future<chopper.Response<ApiResponseCustomerUserGrantView>>
  apiCustomersIdUsersUserIdPut({
    String? authorization,
    required int? id,
    required int? userId,
    required CustomerUserWriteRequest? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseCustomerUserGrantView,
      () => ApiResponseCustomerUserGrantView.fromJsonFactory,
    );

    return _apiCustomersIdUsersUserIdPut(
      authorization: authorization?.toString(),
      id: id,
      userId: userId,
      body: body,
    );
  }

  ///
  ///@param Authorization
  ///@param id
  ///@param userId
  @PUT(path: '/api/customers/{id}/users/{userId}', optionalBody: true)
  Future<chopper.Response<ApiResponseCustomerUserGrantView>>
  _apiCustomersIdUsersUserIdPut({
    @Header('Authorization') String? authorization,
    @Path('id') required int? id,
    @Path('userId') required int? userId,
    @Body() required CustomerUserWriteRequest? body,
    @chopper.Tag()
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
  });

  ///读取每日事项范围
  ///@param Authorization
  ///@param start_time_from
  ///@param start_time_to
  Future<chopper.Response<ApiResponseListDailyItemView>> apiDailyItemsGet({
    String? authorization,
    required String? startTimeFrom,
    required String? startTimeTo,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseListDailyItemView,
      () => ApiResponseListDailyItemView.fromJsonFactory,
    );

    return _apiDailyItemsGet(
      authorization: authorization?.toString(),
      startTimeFrom: startTimeFrom,
      startTimeTo: startTimeTo,
    );
  }

  ///读取每日事项范围
  ///@param Authorization
  ///@param start_time_from
  ///@param start_time_to
  @GET(path: '/api/daily-items')
  Future<chopper.Response<ApiResponseListDailyItemView>> _apiDailyItemsGet({
    @Header('Authorization') String? authorization,
    @Query('start_time_from') required String? startTimeFrom,
    @Query('start_time_to') required String? startTimeTo,
    @chopper.Tag()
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
  });

  ///创建每日事项
  ///@param Authorization
  Future<chopper.Response<ApiResponseDailyItemView>> apiDailyItemsPost({
    String? authorization,
    required DailyItemCreateRequest? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseDailyItemView,
      () => ApiResponseDailyItemView.fromJsonFactory,
    );

    return _apiDailyItemsPost(
      authorization: authorization?.toString(),
      body: body,
    );
  }

  ///创建每日事项
  ///@param Authorization
  @POST(path: '/api/daily-items', optionalBody: true)
  Future<chopper.Response<ApiResponseDailyItemView>> _apiDailyItemsPost({
    @Header('Authorization') String? authorization,
    @Body() required DailyItemCreateRequest? body,
    @chopper.Tag()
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
  });

  ///逻辑删除每日事项
  ///@param Authorization
  ///@param id
  Future<chopper.Response<ApiResponseVoid>> apiDailyItemsIdDelete({
    String? authorization,
    required int? id,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseVoid,
      () => ApiResponseVoid.fromJsonFactory,
    );

    return _apiDailyItemsIdDelete(
      authorization: authorization?.toString(),
      id: id,
    );
  }

  ///逻辑删除每日事项
  ///@param Authorization
  ///@param id
  @DELETE(path: '/api/daily-items/{id}')
  Future<chopper.Response<ApiResponseVoid>> _apiDailyItemsIdDelete({
    @Header('Authorization') String? authorization,
    @Path('id') required int? id,
    @chopper.Tag()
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
  });

  ///部分更新每日事项
  ///@param Authorization
  ///@param id
  Future<chopper.Response<ApiResponseDailyItemView>> apiDailyItemsIdPatch({
    String? authorization,
    required int? id,
    required DailyItemEditRequest? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseDailyItemView,
      () => ApiResponseDailyItemView.fromJsonFactory,
    );

    return _apiDailyItemsIdPatch(
      authorization: authorization?.toString(),
      id: id,
      body: body,
    );
  }

  ///部分更新每日事项
  ///@param Authorization
  ///@param id
  @PATCH(path: '/api/daily-items/{id}', optionalBody: true)
  Future<chopper.Response<ApiResponseDailyItemView>> _apiDailyItemsIdPatch({
    @Header('Authorization') String? authorization,
    @Path('id') required int? id,
    @Body() required DailyItemEditRequest? body,
    @chopper.Tag()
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
  });

  ///分页读取部门集合
  ///@param Authorization
  ///@param name
  ///@param page 页码从 0 起，默认 0
  ///@param size 每页条数，默认 20，范围 1–100
  Future<chopper.Response<ApiResponsePageResultDepartmentListSummary>>
  apiDepartmentsGet({
    String? authorization,
    String? name,
    int? page,
    int? size,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponsePageResultDepartmentListSummary,
      () => ApiResponsePageResultDepartmentListSummary.fromJsonFactory,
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
  Future<chopper.Response<ApiResponsePageResultDepartmentListSummary>>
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

  ///解除部门负责人任命
  ///@param Authorization
  ///@param deptId
  Future<chopper.Response<ApiResponseVoid>> apiDepartmentsDeptIdLeaderDelete({
    String? authorization,
    required int? deptId,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseVoid,
      () => ApiResponseVoid.fromJsonFactory,
    );

    return _apiDepartmentsDeptIdLeaderDelete(
      authorization: authorization?.toString(),
      deptId: deptId,
    );
  }

  ///解除部门负责人任命
  ///@param Authorization
  ///@param deptId
  @DELETE(path: '/api/departments/{deptId}/leader')
  Future<chopper.Response<ApiResponseVoid>> _apiDepartmentsDeptIdLeaderDelete({
    @Header('Authorization') String? authorization,
    @Path('deptId') required int? deptId,
    @chopper.Tag()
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
  });

  ///任命部门负责人
  ///@param Authorization
  ///@param deptId
  Future<chopper.Response<ApiResponseVoid>> apiDepartmentsDeptIdLeaderPut({
    String? authorization,
    required int? deptId,
    required LeaderAppointment? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseVoid,
      () => ApiResponseVoid.fromJsonFactory,
    );

    return _apiDepartmentsDeptIdLeaderPut(
      authorization: authorization?.toString(),
      deptId: deptId,
      body: body,
    );
  }

  ///任命部门负责人
  ///@param Authorization
  ///@param deptId
  @PUT(path: '/api/departments/{deptId}/leader', optionalBody: true)
  Future<chopper.Response<ApiResponseVoid>> _apiDepartmentsDeptIdLeaderPut({
    @Header('Authorization') String? authorization,
    @Path('deptId') required int? deptId,
    @Body() required LeaderAppointment? body,
    @chopper.Tag()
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
  });

  ///用待入职上传凭据识别人员与首份合同候选字段
  ///@param Authorization
  Future<chopper.Response<ApiResponseEmployeeContractRecognition>>
  apiEmployeeContractRecognitionsPost({
    String? authorization,
    required EmployeeContractRecognitionRequest? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseEmployeeContractRecognition,
      () => ApiResponseEmployeeContractRecognition.fromJsonFactory,
    );

    return _apiEmployeeContractRecognitionsPost(
      authorization: authorization?.toString(),
      body: body,
    );
  }

  ///用待入职上传凭据识别人员与首份合同候选字段
  ///@param Authorization
  @POST(path: '/api/employee-contract-recognitions', optionalBody: true)
  Future<chopper.Response<ApiResponseEmployeeContractRecognition>>
  _apiEmployeeContractRecognitionsPost({
    @Header('Authorization') String? authorization,
    @Body() required EmployeeContractRecognitionRequest? body,
    @chopper.Tag()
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
  });

  ///上传待入职员工首份劳动合同 PDF
  ///@param Authorization
  Future<chopper.Response<ApiResponseEmployeeContractUpload>>
  apiEmployeeContractUploadsPost({
    String? authorization,
    required MultipartFile file,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseEmployeeContractUpload,
      () => ApiResponseEmployeeContractUpload.fromJsonFactory,
    );

    return _apiEmployeeContractUploadsPost(
      authorization: authorization?.toString(),
      file: file,
    );
  }

  ///上传待入职员工首份劳动合同 PDF
  ///@param Authorization
  @POST(path: '/api/employee-contract-uploads', optionalBody: true)
  @Multipart()
  Future<chopper.Response<ApiResponseEmployeeContractUpload>>
  _apiEmployeeContractUploadsPost({
    @Header('Authorization') String? authorization,
    @PartFile() required MultipartFile file,
    @chopper.Tag()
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
  });

  ///按本页人员批量读取 0-30 天到期提醒
  ///@param Authorization
  Future<chopper.Response<ApiResponseEmployeeContractReminderResponse>>
  apiEmployeeContractsExpiryRemindersQueryPost({
    String? authorization,
    required EmployeeContractReminderQuery? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseEmployeeContractReminderResponse,
      () => ApiResponseEmployeeContractReminderResponse.fromJsonFactory,
    );

    return _apiEmployeeContractsExpiryRemindersQueryPost(
      authorization: authorization?.toString(),
      body: body,
    );
  }

  ///按本页人员批量读取 0-30 天到期提醒
  ///@param Authorization
  @POST(
    path: '/api/employee-contracts/expiry-reminders/query',
    optionalBody: true,
  )
  Future<chopper.Response<ApiResponseEmployeeContractReminderResponse>>
  _apiEmployeeContractsExpiryRemindersQueryPost({
    @Header('Authorization') String? authorization,
    @Body() required EmployeeContractReminderQuery? body,
    @chopper.Tag()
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
      operationId: 'page_1',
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
      operationId: 'create_3',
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
      operationId: 'edit_2',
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

  ///读取节假日日历范围
  ///@param Authorization
  ///@param from 起始日期 YYYY-MM-DD，包含
  ///@param to 结束日期 YYYY-MM-DD，不包含
  Future<chopper.Response<ApiResponseListHolidayCalendarDayView>>
  apiHolidayCalendarGet({
    String? authorization,
    required String? from,
    required String? to,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseListHolidayCalendarDayView,
      () => ApiResponseListHolidayCalendarDayView.fromJsonFactory,
    );

    return _apiHolidayCalendarGet(
      authorization: authorization?.toString(),
      from: from,
      to: to,
    );
  }

  ///读取节假日日历范围
  ///@param Authorization
  ///@param from 起始日期 YYYY-MM-DD，包含
  ///@param to 结束日期 YYYY-MM-DD，不包含
  @GET(path: '/api/holiday-calendar')
  Future<chopper.Response<ApiResponseListHolidayCalendarDayView>>
  _apiHolidayCalendarGet({
    @Header('Authorization') String? authorization,
    @Query('from') required String? from,
    @Query('to') required String? to,
    @chopper.Tag()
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
      operationId: 'page_5',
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
  ///@param start
  ///@param end
  ///@param creatorKeyword
  ///@param page
  ///@param size
  Future<chopper.Response<ApiResponsePageResultJournalScopeView>>
  apiJournalsSubordinatesGet({
    String? authorization,
    String? start,
    String? end,
    String? creatorKeyword,
    int? page,
    int? size,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponsePageResultJournalScopeView,
      () => ApiResponsePageResultJournalScopeView.fromJsonFactory,
    );

    return _apiJournalsSubordinatesGet(
      authorization: authorization?.toString(),
      start: start,
      end: end,
      creatorKeyword: creatorKeyword,
      page: page,
      size: size,
    );
  }

  ///
  ///@param Authorization
  ///@param start
  ///@param end
  ///@param creatorKeyword
  ///@param page
  ///@param size
  @GET(path: '/api/journals/subordinates')
  Future<chopper.Response<ApiResponsePageResultJournalScopeView>>
  _apiJournalsSubordinatesGet({
    @Header('Authorization') String? authorization,
    @Query('start') String? start,
    @Query('end') String? end,
    @Query('creatorKeyword') String? creatorKeyword,
    @Query('page') int? page,
    @Query('size') int? size,
    @chopper.Tag()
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
  ///@param page
  ///@param size
  ///@param filter
  ///@param category
  ///@param If-None-Match
  Future<chopper.Response<ApiResponsePageResultNotificationSummary>>
  apiNotificationsGet({
    String? authorization,
    int? page,
    int? size,
    enums.ApiNotificationsGetFilter? filter,
    enums.ApiNotificationsGetCategory? category,
    String? ifNoneMatch,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponsePageResultNotificationSummary,
      () => ApiResponsePageResultNotificationSummary.fromJsonFactory,
    );

    return _apiNotificationsGet(
      authorization: authorization?.toString(),
      page: page,
      size: size,
      filter: filter?.value?.toString(),
      category: category?.value?.toString(),
      ifNoneMatch: ifNoneMatch?.toString(),
    );
  }

  ///
  ///@param Authorization
  ///@param page
  ///@param size
  ///@param filter
  ///@param category
  ///@param If-None-Match
  @GET(path: '/api/notifications')
  Future<chopper.Response<ApiResponsePageResultNotificationSummary>>
  _apiNotificationsGet({
    @Header('Authorization') String? authorization,
    @Query('page') int? page,
    @Query('size') int? size,
    @Query('filter') String? filter,
    @Query('category') String? category,
    @Header('If-None-Match') String? ifNoneMatch,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  Future<chopper.Response<ApiResponseNotificationUnread>>
  apiNotificationsUnreadCountGet({String? authorization}) {
    generatedMapping.putIfAbsent(
      ApiResponseNotificationUnread,
      () => ApiResponseNotificationUnread.fromJsonFactory,
    );

    return _apiNotificationsUnreadCountGet(
      authorization: authorization?.toString(),
    );
  }

  ///
  ///@param Authorization
  @GET(path: '/api/notifications/unread-count')
  Future<chopper.Response<ApiResponseNotificationUnread>>
  _apiNotificationsUnreadCountGet({
    @Header('Authorization') String? authorization,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  ///@param id
  Future<chopper.Response<ApiResponseNotificationUnread>>
  apiNotificationsIdDelete({String? authorization, required int? id}) {
    generatedMapping.putIfAbsent(
      ApiResponseNotificationUnread,
      () => ApiResponseNotificationUnread.fromJsonFactory,
    );

    return _apiNotificationsIdDelete(
      authorization: authorization?.toString(),
      id: id,
    );
  }

  ///
  ///@param Authorization
  ///@param id
  @DELETE(path: '/api/notifications/{id}')
  Future<chopper.Response<ApiResponseNotificationUnread>>
  _apiNotificationsIdDelete({
    @Header('Authorization') String? authorization,
    @Path('id') required int? id,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  ///@param id
  Future<chopper.Response<ApiResponseNotificationDetail>>
  apiNotificationsIdGet({String? authorization, required int? id}) {
    generatedMapping.putIfAbsent(
      ApiResponseNotificationDetail,
      () => ApiResponseNotificationDetail.fromJsonFactory,
    );

    return _apiNotificationsIdGet(
      authorization: authorization?.toString(),
      id: id,
    );
  }

  ///
  ///@param Authorization
  ///@param id
  @GET(path: '/api/notifications/{id}')
  Future<chopper.Response<ApiResponseNotificationDetail>>
  _apiNotificationsIdGet({
    @Header('Authorization') String? authorization,
    @Path('id') required int? id,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  ///@param id
  Future<chopper.Response<ApiResponseNotificationRead>>
  apiNotificationsIdReadPut({String? authorization, required int? id}) {
    generatedMapping.putIfAbsent(
      ApiResponseNotificationRead,
      () => ApiResponseNotificationRead.fromJsonFactory,
    );

    return _apiNotificationsIdReadPut(
      authorization: authorization?.toString(),
      id: id,
    );
  }

  ///
  ///@param Authorization
  ///@param id
  @PUT(path: '/api/notifications/{id}/read', optionalBody: true)
  Future<chopper.Response<ApiResponseNotificationRead>>
  _apiNotificationsIdReadPut({
    @Header('Authorization') String? authorization,
    @Path('id') required int? id,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  ///@param id
  Future<chopper.Response<ApiResponseNotificationRead>>
  apiNotificationsIdUnreadPut({String? authorization, required int? id}) {
    generatedMapping.putIfAbsent(
      ApiResponseNotificationRead,
      () => ApiResponseNotificationRead.fromJsonFactory,
    );

    return _apiNotificationsIdUnreadPut(
      authorization: authorization?.toString(),
      id: id,
    );
  }

  ///
  ///@param Authorization
  ///@param id
  @PUT(path: '/api/notifications/{id}/unread', optionalBody: true)
  Future<chopper.Response<ApiResponseNotificationRead>>
  _apiNotificationsIdUnreadPut({
    @Header('Authorization') String? authorization,
    @Path('id') required int? id,
    @chopper.Tag()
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
  });

  ///目标员工月概览
  ///@param Authorization
  ///@param personId
  ///@param month 业务月 YYYY-MM；缺省当前业务月
  Future<chopper.Response<ApiResponsePersonCalendarOverview>>
  apiPeoplePersonIdCalendarOverviewGet({
    String? authorization,
    required int? personId,
    String? month,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponsePersonCalendarOverview,
      () => ApiResponsePersonCalendarOverview.fromJsonFactory,
    );

    return _apiPeoplePersonIdCalendarOverviewGet(
      authorization: authorization?.toString(),
      personId: personId,
      month: month,
    );
  }

  ///目标员工月概览
  ///@param Authorization
  ///@param personId
  ///@param month 业务月 YYYY-MM；缺省当前业务月
  @GET(path: '/api/people/{personId}/calendar-overview')
  Future<chopper.Response<ApiResponsePersonCalendarOverview>>
  _apiPeoplePersonIdCalendarOverviewGet({
    @Header('Authorization') String? authorization,
    @Path('personId') required int? personId,
    @Query('month') String? month,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  Future<chopper.Response<ApiResponseDetail>> apiProfileGet({
    String? authorization,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseDetail,
      () => ApiResponseDetail.fromJsonFactory,
    );

    return _apiProfileGet(authorization: authorization?.toString());
  }

  ///
  ///@param Authorization
  @GET(path: '/api/profile')
  Future<chopper.Response<ApiResponseDetail>> _apiProfileGet({
    @Header('Authorization') String? authorization,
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
  ///@param Authorization
  Future<chopper.Response<ApiResponseDetail>> apiProfilePut({
    String? authorization,
    required SelfUpdateRequest? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseDetail,
      () => ApiResponseDetail.fromJsonFactory,
    );

    return _apiProfilePut(authorization: authorization?.toString(), body: body);
  }

  ///
  ///@param Authorization
  @PUT(path: '/api/profile', optionalBody: true)
  Future<chopper.Response<ApiResponseDetail>> _apiProfilePut({
    @Header('Authorization') String? authorization,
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
  ///@param Authorization
  Future<chopper.Response<ApiResponseAvatarUpload>> apiProfileAvatarPost({
    String? authorization,
    required MultipartFile file,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseAvatarUpload,
      () => ApiResponseAvatarUpload.fromJsonFactory,
    );

    return _apiProfileAvatarPost(
      authorization: authorization?.toString(),
      file: file,
    );
  }

  ///
  ///@param Authorization
  @POST(path: '/api/profile/avatar', optionalBody: true)
  @Multipart()
  Future<chopper.Response<ApiResponseAvatarUpload>> _apiProfileAvatarPost({
    @Header('Authorization') String? authorization,
    @PartFile() required MultipartFile file,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  Future<chopper.Response<ApiResponseVoid>> apiProfilePasswordPut({
    String? authorization,
    required ChangePasswordRequest? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseVoid,
      () => ApiResponseVoid.fromJsonFactory,
    );

    return _apiProfilePasswordPut(
      authorization: authorization?.toString(),
      body: body,
    );
  }

  ///
  ///@param Authorization
  @PUT(path: '/api/profile/password', optionalBody: true)
  Future<chopper.Response<ApiResponseVoid>> _apiProfilePasswordPut({
    @Header('Authorization') String? authorization,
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
  ///@param Authorization
  ///@param page
  ///@param size
  Future<chopper.Response<ApiResponsePageResultTagView>> apiTagsGet({
    String? authorization,
    int? page,
    int? size,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponsePageResultTagView,
      () => ApiResponsePageResultTagView.fromJsonFactory,
    );

    return _apiTagsGet(
      authorization: authorization?.toString(),
      page: page,
      size: size,
    );
  }

  ///
  ///@param Authorization
  ///@param page
  ///@param size
  @GET(path: '/api/tags')
  Future<chopper.Response<ApiResponsePageResultTagView>> _apiTagsGet({
    @Header('Authorization') String? authorization,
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
      tags: ["tag-controller"],
      deprecated: false,
    ),
  });

  ///
  ///@param Authorization
  Future<chopper.Response<ApiResponseTagView>> apiTagsPost({
    String? authorization,
    required TagWrite? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseTagView,
      () => ApiResponseTagView.fromJsonFactory,
    );

    return _apiTagsPost(authorization: authorization?.toString(), body: body);
  }

  ///
  ///@param Authorization
  @POST(path: '/api/tags', optionalBody: true)
  Future<chopper.Response<ApiResponseTagView>> _apiTagsPost({
    @Header('Authorization') String? authorization,
    @Body() required TagWrite? body,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  ///@param tagId
  Future<chopper.Response<ApiResponseVoid>> apiTagsTagIdDelete({
    String? authorization,
    required int? tagId,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseVoid,
      () => ApiResponseVoid.fromJsonFactory,
    );

    return _apiTagsTagIdDelete(
      authorization: authorization?.toString(),
      tagId: tagId,
    );
  }

  ///
  ///@param Authorization
  ///@param tagId
  @DELETE(path: '/api/tags/{tagId}')
  Future<chopper.Response<ApiResponseVoid>> _apiTagsTagIdDelete({
    @Header('Authorization') String? authorization,
    @Path('tagId') required int? tagId,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  ///@param tagId
  Future<chopper.Response<ApiResponseTagView>> apiTagsTagIdPut({
    String? authorization,
    required int? tagId,
    required TagWrite? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseTagView,
      () => ApiResponseTagView.fromJsonFactory,
    );

    return _apiTagsTagIdPut(
      authorization: authorization?.toString(),
      tagId: tagId,
      body: body,
    );
  }

  ///
  ///@param Authorization
  ///@param tagId
  @PUT(path: '/api/tags/{tagId}', optionalBody: true)
  Future<chopper.Response<ApiResponseTagView>> _apiTagsTagIdPut({
    @Header('Authorization') String? authorization,
    @Path('tagId') required int? tagId,
    @Body() required TagWrite? body,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  ///@param targetType
  ///@param targetId
  Future<chopper.Response<ApiResponseBoolean>>
  apiTargetsTargetTypeTargetIdTagEditableGet({
    String? authorization,
    required enums.ApiTargetsTargetTypeTargetIdTagEditableGetTargetType?
    targetType,
    required int? targetId,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseBoolean,
      () => ApiResponseBoolean.fromJsonFactory,
    );

    return _apiTargetsTargetTypeTargetIdTagEditableGet(
      authorization: authorization?.toString(),
      targetType: targetType?.value?.toString(),
      targetId: targetId,
    );
  }

  ///
  ///@param Authorization
  ///@param targetType
  ///@param targetId
  @GET(path: '/api/targets/{targetType}/{targetId}/tag-editable')
  Future<chopper.Response<ApiResponseBoolean>>
  _apiTargetsTargetTypeTargetIdTagEditableGet({
    @Header('Authorization') String? authorization,
    @Path('targetType') required String? targetType,
    @Path('targetId') required int? targetId,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  ///@param targetType
  ///@param targetId
  Future<chopper.Response<ApiResponseListTagView>>
  apiTargetsTargetTypeTargetIdTagsGet({
    String? authorization,
    required enums.ApiTargetsTargetTypeTargetIdTagsGetTargetType? targetType,
    required int? targetId,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseListTagView,
      () => ApiResponseListTagView.fromJsonFactory,
    );

    return _apiTargetsTargetTypeTargetIdTagsGet(
      authorization: authorization?.toString(),
      targetType: targetType?.value?.toString(),
      targetId: targetId,
    );
  }

  ///
  ///@param Authorization
  ///@param targetType
  ///@param targetId
  @GET(path: '/api/targets/{targetType}/{targetId}/tags')
  Future<chopper.Response<ApiResponseListTagView>>
  _apiTargetsTargetTypeTargetIdTagsGet({
    @Header('Authorization') String? authorization,
    @Path('targetType') required String? targetType,
    @Path('targetId') required int? targetId,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  ///@param targetType
  ///@param targetId
  Future<chopper.Response<ApiResponseListTagView>>
  apiTargetsTargetTypeTargetIdTagsOrderPut({
    String? authorization,
    required enums.ApiTargetsTargetTypeTargetIdTagsOrderPutTargetType?
    targetType,
    required int? targetId,
    required TagOrderRequest? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseListTagView,
      () => ApiResponseListTagView.fromJsonFactory,
    );

    return _apiTargetsTargetTypeTargetIdTagsOrderPut(
      authorization: authorization?.toString(),
      targetType: targetType?.value?.toString(),
      targetId: targetId,
      body: body,
    );
  }

  ///
  ///@param Authorization
  ///@param targetType
  ///@param targetId
  @PUT(
    path: '/api/targets/{targetType}/{targetId}/tags/order',
    optionalBody: true,
  )
  Future<chopper.Response<ApiResponseListTagView>>
  _apiTargetsTargetTypeTargetIdTagsOrderPut({
    @Header('Authorization') String? authorization,
    @Path('targetType') required String? targetType,
    @Path('targetId') required int? targetId,
    @Body() required TagOrderRequest? body,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  ///@param targetType
  ///@param targetId
  ///@param tagId
  Future<chopper.Response<ApiResponseListTagView>>
  apiTargetsTargetTypeTargetIdTagsTagIdDelete({
    String? authorization,
    required enums.ApiTargetsTargetTypeTargetIdTagsTagIdDeleteTargetType?
    targetType,
    required int? targetId,
    required int? tagId,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseListTagView,
      () => ApiResponseListTagView.fromJsonFactory,
    );

    return _apiTargetsTargetTypeTargetIdTagsTagIdDelete(
      authorization: authorization?.toString(),
      targetType: targetType?.value?.toString(),
      targetId: targetId,
      tagId: tagId,
    );
  }

  ///
  ///@param Authorization
  ///@param targetType
  ///@param targetId
  ///@param tagId
  @DELETE(path: '/api/targets/{targetType}/{targetId}/tags/{tagId}')
  Future<chopper.Response<ApiResponseListTagView>>
  _apiTargetsTargetTypeTargetIdTagsTagIdDelete({
    @Header('Authorization') String? authorization,
    @Path('targetType') required String? targetType,
    @Path('targetId') required int? targetId,
    @Path('tagId') required int? tagId,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  ///@param targetType
  ///@param targetId
  ///@param tagId
  Future<chopper.Response<ApiResponseListTagView>>
  apiTargetsTargetTypeTargetIdTagsTagIdPut({
    String? authorization,
    required enums.ApiTargetsTargetTypeTargetIdTagsTagIdPutTargetType?
    targetType,
    required int? targetId,
    required int? tagId,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseListTagView,
      () => ApiResponseListTagView.fromJsonFactory,
    );

    return _apiTargetsTargetTypeTargetIdTagsTagIdPut(
      authorization: authorization?.toString(),
      targetType: targetType?.value?.toString(),
      targetId: targetId,
      tagId: tagId,
    );
  }

  ///
  ///@param Authorization
  ///@param targetType
  ///@param targetId
  ///@param tagId
  @PUT(
    path: '/api/targets/{targetType}/{targetId}/tags/{tagId}',
    optionalBody: true,
  )
  Future<chopper.Response<ApiResponseListTagView>>
  _apiTargetsTargetTypeTargetIdTagsTagIdPut({
    @Header('Authorization') String? authorization,
    @Path('targetType') required String? targetType,
    @Path('targetId') required int? targetId,
    @Path('tagId') required int? tagId,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  ///@param If-None-Match
  ///@param status
  ///@param keyword
  ///@param rangeStart
  ///@param rangeEnd
  ///@param associatedOnly
  ///@param associatedUserId
  ///@param mineOnly
  ///@param personalOrder
  ///@param creatorId
  ///@param responsibleUserId
  ///@param page
  ///@param size
  Future<chopper.Response<ApiResponsePageResultTaskSummaryResponse>>
  apiTasksGet({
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
  }) {
    generatedMapping.putIfAbsent(
      ApiResponsePageResultTaskSummaryResponse,
      () => ApiResponsePageResultTaskSummaryResponse.fromJsonFactory,
    );

    return _apiTasksGet(
      authorization: authorization?.toString(),
      ifNoneMatch: ifNoneMatch?.toString(),
      status: status,
      keyword: keyword,
      rangeStart: rangeStart,
      rangeEnd: rangeEnd,
      associatedOnly: associatedOnly,
      associatedUserId: associatedUserId,
      mineOnly: mineOnly,
      personalOrder: personalOrder,
      creatorId: creatorId,
      responsibleUserId: responsibleUserId,
      page: page,
      size: size,
    );
  }

  ///
  ///@param Authorization
  ///@param If-None-Match
  ///@param status
  ///@param keyword
  ///@param rangeStart
  ///@param rangeEnd
  ///@param associatedOnly
  ///@param associatedUserId
  ///@param mineOnly
  ///@param personalOrder
  ///@param creatorId
  ///@param responsibleUserId
  ///@param page
  ///@param size
  @GET(path: '/api/tasks')
  Future<chopper.Response<ApiResponsePageResultTaskSummaryResponse>>
  _apiTasksGet({
    @Header('Authorization') String? authorization,
    @Header('If-None-Match') String? ifNoneMatch,
    @Query('status') List<String>? status,
    @Query('keyword') String? keyword,
    @Query('rangeStart') String? rangeStart,
    @Query('rangeEnd') String? rangeEnd,
    @Query('associatedOnly') bool? associatedOnly,
    @Query('associatedUserId') int? associatedUserId,
    @Query('mineOnly') bool? mineOnly,
    @Query('personalOrder') bool? personalOrder,
    @Query('creatorId') int? creatorId,
    @Query('responsibleUserId') int? responsibleUserId,
    @Query('page') int? page,
    @Query('size') int? size,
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
  ///@param Authorization
  Future<chopper.Response<ApiResponseTaskSubmissionResponse>> apiTasksPost({
    String? authorization,
    required TaskCreateRequest? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseTaskSubmissionResponse,
      () => ApiResponseTaskSubmissionResponse.fromJsonFactory,
    );

    return _apiTasksPost(authorization: authorization?.toString(), body: body);
  }

  ///
  ///@param Authorization
  @POST(path: '/api/tasks', optionalBody: true)
  Future<chopper.Response<ApiResponseTaskSubmissionResponse>> _apiTasksPost({
    @Header('Authorization') String? authorization,
    @Body() required TaskCreateRequest? body,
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
  ///@param Authorization
  ///@param page
  ///@param size
  Future<chopper.Response<ApiResponsePageResultTaskSummaryResponse>>
  apiTasksAssignedCandidatesGet({String? authorization, int? page, int? size}) {
    generatedMapping.putIfAbsent(
      ApiResponsePageResultTaskSummaryResponse,
      () => ApiResponsePageResultTaskSummaryResponse.fromJsonFactory,
    );

    return _apiTasksAssignedCandidatesGet(
      authorization: authorization?.toString(),
      page: page,
      size: size,
    );
  }

  ///
  ///@param Authorization
  ///@param page
  ///@param size
  @GET(path: '/api/tasks/assigned/candidates')
  Future<chopper.Response<ApiResponsePageResultTaskSummaryResponse>>
  _apiTasksAssignedCandidatesGet({
    @Header('Authorization') String? authorization,
    @Query('page') int? page,
    @Query('size') int? size,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  Future<chopper.Response<ApiResponseListTaskSummaryResponse>>
  apiTasksAssignedHomeGet({String? authorization}) {
    generatedMapping.putIfAbsent(
      ApiResponseListTaskSummaryResponse,
      () => ApiResponseListTaskSummaryResponse.fromJsonFactory,
    );

    return _apiTasksAssignedHomeGet(authorization: authorization?.toString());
  }

  ///
  ///@param Authorization
  @GET(path: '/api/tasks/assigned/home')
  Future<chopper.Response<ApiResponseListTaskSummaryResponse>>
  _apiTasksAssignedHomeGet({
    @Header('Authorization') String? authorization,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  Future<chopper.Response<ApiResponseListPersonalTopTaskResponse>>
  apiTasksAssignedPersonalTopGet({String? authorization}) {
    generatedMapping.putIfAbsent(
      ApiResponseListPersonalTopTaskResponse,
      () => ApiResponseListPersonalTopTaskResponse.fromJsonFactory,
    );

    return _apiTasksAssignedPersonalTopGet(
      authorization: authorization?.toString(),
    );
  }

  ///
  ///@param Authorization
  @GET(path: '/api/tasks/assigned/personal-top')
  Future<chopper.Response<ApiResponseListPersonalTopTaskResponse>>
  _apiTasksAssignedPersonalTopGet({
    @Header('Authorization') String? authorization,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  Future<chopper.Response<ApiResponseListPersonalTopTaskResponse>>
  apiTasksAssignedPersonalTopPut({
    String? authorization,
    required PersonalTopTasksRequest? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseListPersonalTopTaskResponse,
      () => ApiResponseListPersonalTopTaskResponse.fromJsonFactory,
    );

    return _apiTasksAssignedPersonalTopPut(
      authorization: authorization?.toString(),
      body: body,
    );
  }

  ///
  ///@param Authorization
  @PUT(path: '/api/tasks/assigned/personal-top', optionalBody: true)
  Future<chopper.Response<ApiResponseListPersonalTopTaskResponse>>
  _apiTasksAssignedPersonalTopPut({
    @Header('Authorization') String? authorization,
    @Body() required PersonalTopTasksRequest? body,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  Future<chopper.Response<ApiResponseListTaskSummaryResponse>>
  apiTasksAssignedUpcomingHomeGet({String? authorization}) {
    generatedMapping.putIfAbsent(
      ApiResponseListTaskSummaryResponse,
      () => ApiResponseListTaskSummaryResponse.fromJsonFactory,
    );

    return _apiTasksAssignedUpcomingHomeGet(
      authorization: authorization?.toString(),
    );
  }

  ///
  ///@param Authorization
  @GET(path: '/api/tasks/assigned/upcoming-home')
  Future<chopper.Response<ApiResponseListTaskSummaryResponse>>
  _apiTasksAssignedUpcomingHomeGet({
    @Header('Authorization') String? authorization,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  ///@param month
  Future<chopper.Response<ApiResponseCompletionRateResponse>>
  apiTasksCompletionRateGet({String? authorization, String? month}) {
    generatedMapping.putIfAbsent(
      ApiResponseCompletionRateResponse,
      () => ApiResponseCompletionRateResponse.fromJsonFactory,
    );

    return _apiTasksCompletionRateGet(
      authorization: authorization?.toString(),
      month: month,
    );
  }

  ///
  ///@param Authorization
  ///@param month
  @GET(path: '/api/tasks/completion-rate')
  Future<chopper.Response<ApiResponseCompletionRateResponse>>
  _apiTasksCompletionRateGet({
    @Header('Authorization') String? authorization,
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
  ///@param Authorization
  ///@param taskId
  Future<chopper.Response<ApiResponseTaskDetailResponse>> apiTasksTaskIdGet({
    String? authorization,
    required int? taskId,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseTaskDetailResponse,
      () => ApiResponseTaskDetailResponse.fromJsonFactory,
    );

    return _apiTasksTaskIdGet(
      authorization: authorization?.toString(),
      taskId: taskId,
    );
  }

  ///
  ///@param Authorization
  ///@param taskId
  @GET(path: '/api/tasks/{taskId}')
  Future<chopper.Response<ApiResponseTaskDetailResponse>> _apiTasksTaskIdGet({
    @Header('Authorization') String? authorization,
    @Path('taskId') required int? taskId,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  ///@param taskId
  Future<chopper.Response<ApiResponseTaskSubmissionResponse>>
  apiTasksTaskIdPut({
    String? authorization,
    required int? taskId,
    required TaskEditRequest? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseTaskSubmissionResponse,
      () => ApiResponseTaskSubmissionResponse.fromJsonFactory,
    );

    return _apiTasksTaskIdPut(
      authorization: authorization?.toString(),
      taskId: taskId,
      body: body,
    );
  }

  ///
  ///@param Authorization
  ///@param taskId
  @PUT(path: '/api/tasks/{taskId}', optionalBody: true)
  Future<chopper.Response<ApiResponseTaskSubmissionResponse>>
  _apiTasksTaskIdPut({
    @Header('Authorization') String? authorization,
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
  ///@param Authorization
  ///@param taskId
  Future<chopper.Response<ApiResponseListLong>> apiTasksTaskIdAssigneesGet({
    String? authorization,
    required int? taskId,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseListLong,
      () => ApiResponseListLong.fromJsonFactory,
    );

    return _apiTasksTaskIdAssigneesGet(
      authorization: authorization?.toString(),
      taskId: taskId,
    );
  }

  ///
  ///@param Authorization
  ///@param taskId
  @GET(path: '/api/tasks/{taskId}/assignees')
  Future<chopper.Response<ApiResponseListLong>> _apiTasksTaskIdAssigneesGet({
    @Header('Authorization') String? authorization,
    @Path('taskId') required int? taskId,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  ///@param taskId
  Future<chopper.Response<ApiResponseTaskDetailResponse>>
  apiTasksTaskIdAssigneesPut({
    String? authorization,
    required int? taskId,
    required TaskAssigneesRequest? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseTaskDetailResponse,
      () => ApiResponseTaskDetailResponse.fromJsonFactory,
    );

    return _apiTasksTaskIdAssigneesPut(
      authorization: authorization?.toString(),
      taskId: taskId,
      body: body,
    );
  }

  ///
  ///@param Authorization
  ///@param taskId
  @PUT(path: '/api/tasks/{taskId}/assignees', optionalBody: true)
  Future<chopper.Response<ApiResponseTaskDetailResponse>>
  _apiTasksTaskIdAssigneesPut({
    @Header('Authorization') String? authorization,
    @Path('taskId') required int? taskId,
    @Body() required TaskAssigneesRequest? body,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  ///@param taskId
  ///@param page
  ///@param size
  Future<chopper.Response<ApiResponsePageResultCustomerDetail>>
  apiTasksTaskIdCustomersGet({
    String? authorization,
    required int? taskId,
    int? page,
    int? size,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponsePageResultCustomerDetail,
      () => ApiResponsePageResultCustomerDetail.fromJsonFactory,
    );

    return _apiTasksTaskIdCustomersGet(
      authorization: authorization?.toString(),
      taskId: taskId,
      page: page,
      size: size,
    );
  }

  ///
  ///@param Authorization
  ///@param taskId
  ///@param page
  ///@param size
  @GET(path: '/api/tasks/{taskId}/customers')
  Future<chopper.Response<ApiResponsePageResultCustomerDetail>>
  _apiTasksTaskIdCustomersGet({
    @Header('Authorization') String? authorization,
    @Path('taskId') required int? taskId,
    @Query('page') int? page,
    @Query('size') int? size,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  ///@param taskId
  ///@param customerId
  Future<chopper.Response<ApiResponseVoid>>
  apiTasksTaskIdCustomersCustomerIdDelete({
    String? authorization,
    required int? taskId,
    required int? customerId,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseVoid,
      () => ApiResponseVoid.fromJsonFactory,
    );

    return _apiTasksTaskIdCustomersCustomerIdDelete(
      authorization: authorization?.toString(),
      taskId: taskId,
      customerId: customerId,
    );
  }

  ///
  ///@param Authorization
  ///@param taskId
  ///@param customerId
  @DELETE(path: '/api/tasks/{taskId}/customers/{customerId}')
  Future<chopper.Response<ApiResponseVoid>>
  _apiTasksTaskIdCustomersCustomerIdDelete({
    @Header('Authorization') String? authorization,
    @Path('taskId') required int? taskId,
    @Path('customerId') required int? customerId,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  ///@param taskId
  ///@param customerId
  Future<chopper.Response<ApiResponseVoid>>
  apiTasksTaskIdCustomersCustomerIdPut({
    String? authorization,
    required int? taskId,
    required int? customerId,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseVoid,
      () => ApiResponseVoid.fromJsonFactory,
    );

    return _apiTasksTaskIdCustomersCustomerIdPut(
      authorization: authorization?.toString(),
      taskId: taskId,
      customerId: customerId,
    );
  }

  ///
  ///@param Authorization
  ///@param taskId
  ///@param customerId
  @PUT(path: '/api/tasks/{taskId}/customers/{customerId}', optionalBody: true)
  Future<chopper.Response<ApiResponseVoid>>
  _apiTasksTaskIdCustomersCustomerIdPut({
    @Header('Authorization') String? authorization,
    @Path('taskId') required int? taskId,
    @Path('customerId') required int? customerId,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  ///@param taskId
  Future<chopper.Response<ApiResponseTaskDetailResponse>>
  apiTasksTaskIdHandoverRequestsPost({
    String? authorization,
    required int? taskId,
    required HandoverSubmission? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseTaskDetailResponse,
      () => ApiResponseTaskDetailResponse.fromJsonFactory,
    );

    return _apiTasksTaskIdHandoverRequestsPost(
      authorization: authorization?.toString(),
      taskId: taskId,
      body: body,
    );
  }

  ///
  ///@param Authorization
  ///@param taskId
  @POST(path: '/api/tasks/{taskId}/handover-requests', optionalBody: true)
  Future<chopper.Response<ApiResponseTaskDetailResponse>>
  _apiTasksTaskIdHandoverRequestsPost({
    @Header('Authorization') String? authorization,
    @Path('taskId') required int? taskId,
    @Body() required HandoverSubmission? body,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  ///@param taskId
  ///@param requestId
  Future<chopper.Response<ApiResponseTaskDetailResponse>>
  apiTasksTaskIdHandoverRequestsRequestIdReviewPost({
    String? authorization,
    required int? taskId,
    required int? requestId,
    required HandoverReview? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseTaskDetailResponse,
      () => ApiResponseTaskDetailResponse.fromJsonFactory,
    );

    return _apiTasksTaskIdHandoverRequestsRequestIdReviewPost(
      authorization: authorization?.toString(),
      taskId: taskId,
      requestId: requestId,
      body: body,
    );
  }

  ///
  ///@param Authorization
  ///@param taskId
  ///@param requestId
  @POST(
    path: '/api/tasks/{taskId}/handover-requests/{requestId}/review',
    optionalBody: true,
  )
  Future<chopper.Response<ApiResponseTaskDetailResponse>>
  _apiTasksTaskIdHandoverRequestsRequestIdReviewPost({
    @Header('Authorization') String? authorization,
    @Path('taskId') required int? taskId,
    @Path('requestId') required int? requestId,
    @Body() required HandoverReview? body,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  ///@param taskId
  Future<chopper.Response<ApiResponseBoolean>> apiTasksTaskIdPinPut({
    String? authorization,
    required int? taskId,
    required TaskPinRequest? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseBoolean,
      () => ApiResponseBoolean.fromJsonFactory,
    );

    return _apiTasksTaskIdPinPut(
      authorization: authorization?.toString(),
      taskId: taskId,
      body: body,
    );
  }

  ///
  ///@param Authorization
  ///@param taskId
  @PUT(path: '/api/tasks/{taskId}/pin', optionalBody: true)
  Future<chopper.Response<ApiResponseBoolean>> _apiTasksTaskIdPinPut({
    @Header('Authorization') String? authorization,
    @Path('taskId') required int? taskId,
    @Body() required TaskPinRequest? body,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  ///@param taskId
  Future<chopper.Response<ApiResponseTaskSubmissionResponse>>
  apiTasksTaskIdResubmitPost({
    String? authorization,
    required int? taskId,
    required TaskEditRequest? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseTaskSubmissionResponse,
      () => ApiResponseTaskSubmissionResponse.fromJsonFactory,
    );

    return _apiTasksTaskIdResubmitPost(
      authorization: authorization?.toString(),
      taskId: taskId,
      body: body,
    );
  }

  ///
  ///@param Authorization
  ///@param taskId
  @POST(path: '/api/tasks/{taskId}/resubmit', optionalBody: true)
  Future<chopper.Response<ApiResponseTaskSubmissionResponse>>
  _apiTasksTaskIdResubmitPost({
    @Header('Authorization') String? authorization,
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

  ///审核任务或关闭申请
  ///@param Authorization
  ///@param taskId
  Future<chopper.Response<ApiResponseTaskDetailResponse>>
  apiTasksTaskIdReviewPost({
    String? authorization,
    required int? taskId,
    required TaskReviewRequest? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseTaskDetailResponse,
      () => ApiResponseTaskDetailResponse.fromJsonFactory,
    );

    return _apiTasksTaskIdReviewPost(
      authorization: authorization?.toString(),
      taskId: taskId,
      body: body,
    );
  }

  ///审核任务或关闭申请
  ///@param Authorization
  ///@param taskId
  @POST(path: '/api/tasks/{taskId}/review', optionalBody: true)
  Future<chopper.Response<ApiResponseTaskDetailResponse>>
  _apiTasksTaskIdReviewPost({
    @Header('Authorization') String? authorization,
    @Path('taskId') required int? taskId,
    @Body() required TaskReviewRequest? body,
    @chopper.Tag()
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
  });

  ///申请验收任务
  ///@param Authorization
  ///@param taskId
  Future<chopper.Response<ApiResponseTaskDetailResponse>>
  apiTasksTaskIdTerminatePost({String? authorization, required int? taskId}) {
    generatedMapping.putIfAbsent(
      ApiResponseTaskDetailResponse,
      () => ApiResponseTaskDetailResponse.fromJsonFactory,
    );

    return _apiTasksTaskIdTerminatePost(
      authorization: authorization?.toString(),
      taskId: taskId,
    );
  }

  ///申请验收任务
  ///@param Authorization
  ///@param taskId
  @POST(path: '/api/tasks/{taskId}/terminate', optionalBody: true)
  Future<chopper.Response<ApiResponseTaskDetailResponse>>
  _apiTasksTaskIdTerminatePost({
    @Header('Authorization') String? authorization,
    @Path('taskId') required int? taskId,
    @chopper.Tag()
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

  ///解除团队负责人任命
  ///@param Authorization
  ///@param teamId
  Future<chopper.Response<ApiResponseVoid>> apiTeamsTeamIdLeaderDelete({
    String? authorization,
    required int? teamId,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseVoid,
      () => ApiResponseVoid.fromJsonFactory,
    );

    return _apiTeamsTeamIdLeaderDelete(
      authorization: authorization?.toString(),
      teamId: teamId,
    );
  }

  ///解除团队负责人任命
  ///@param Authorization
  ///@param teamId
  @DELETE(path: '/api/teams/{teamId}/leader')
  Future<chopper.Response<ApiResponseVoid>> _apiTeamsTeamIdLeaderDelete({
    @Header('Authorization') String? authorization,
    @Path('teamId') required int? teamId,
    @chopper.Tag()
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
  });

  ///任命团队负责人
  ///@param Authorization
  ///@param teamId
  Future<chopper.Response<ApiResponseVoid>> apiTeamsTeamIdLeaderPut({
    String? authorization,
    required int? teamId,
    required LeaderAppointment? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseVoid,
      () => ApiResponseVoid.fromJsonFactory,
    );

    return _apiTeamsTeamIdLeaderPut(
      authorization: authorization?.toString(),
      teamId: teamId,
      body: body,
    );
  }

  ///任命团队负责人
  ///@param Authorization
  ///@param teamId
  @PUT(path: '/api/teams/{teamId}/leader', optionalBody: true)
  Future<chopper.Response<ApiResponseVoid>> _apiTeamsTeamIdLeaderPut({
    @Header('Authorization') String? authorization,
    @Path('teamId') required int? teamId,
    @Body() required LeaderAppointment? body,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  ///@param page
  ///@param size
  ///@param status 在职状态：ENABLED、DISABLED 或 ALL；缺省 ENABLED
  ///@param keyword 内容关键词：姓名/登录名/电话号码的不区分大小写字面子串；缺省或空白不限制
  ///@param departmentId
  ///@param teamId
  ///@param pool
  ///@param realName
  ///@param username
  ///@param phone
  ///@param positions
  ///@param statuses
  ///@param sortBy
  ///@param sortDirection
  Future<chopper.Response<ApiResponsePageResultSummary>> apiUsersGet({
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
  }) {
    generatedMapping.putIfAbsent(
      ApiResponsePageResultSummary,
      () => ApiResponsePageResultSummary.fromJsonFactory,
    );

    return _apiUsersGet(
      authorization: authorization?.toString(),
      page: page,
      size: size,
      status: status,
      keyword: keyword,
      departmentId: departmentId,
      teamId: teamId,
      pool: pool,
      realName: realName,
      username: username,
      phone: phone,
      positions: positions,
      statuses: statuses,
      sortBy: sortBy,
      sortDirection: sortDirection,
    );
  }

  ///
  ///@param Authorization
  ///@param page
  ///@param size
  ///@param status 在职状态：ENABLED、DISABLED 或 ALL；缺省 ENABLED
  ///@param keyword 内容关键词：姓名/登录名/电话号码的不区分大小写字面子串；缺省或空白不限制
  ///@param departmentId
  ///@param teamId
  ///@param pool
  ///@param realName
  ///@param username
  ///@param phone
  ///@param positions
  ///@param statuses
  ///@param sortBy
  ///@param sortDirection
  @GET(path: '/api/users')
  Future<chopper.Response<ApiResponsePageResultSummary>> _apiUsersGet({
    @Header('Authorization') String? authorization,
    @Query('page') int? page,
    @Query('size') int? size,
    @Query('status') String? status,
    @Query('keyword') String? keyword,
    @Query('departmentId') int? departmentId,
    @Query('teamId') int? teamId,
    @Query('pool') bool? pool,
    @Query('realName') String? realName,
    @Query('username') String? username,
    @Query('phone') String? phone,
    @Query('positions') List<String>? positions,
    @Query('statuses') List<String>? statuses,
    @Query('sortBy') String? sortBy,
    @Query('sortDirection') String? sortDirection,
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
  ///@param Authorization
  Future<chopper.Response<ApiResponseInitialPasswordDelivered>> apiUsersPost({
    String? authorization,
    required CreateRequest? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseInitialPasswordDelivered,
      () => ApiResponseInitialPasswordDelivered.fromJsonFactory,
    );

    return _apiUsersPost(authorization: authorization?.toString(), body: body);
  }

  ///
  ///@param Authorization
  @POST(path: '/api/users', optionalBody: true)
  Future<chopper.Response<ApiResponseInitialPasswordDelivered>> _apiUsersPost({
    @Header('Authorization') String? authorization,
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
  ///@param Authorization
  Future<chopper.Response<ApiResponseActiveCount>> apiUsersActiveCountGet({
    String? authorization,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseActiveCount,
      () => ApiResponseActiveCount.fromJsonFactory,
    );

    return _apiUsersActiveCountGet(authorization: authorization?.toString());
  }

  ///
  ///@param Authorization
  @GET(path: '/api/users/active-count')
  Future<chopper.Response<ApiResponseActiveCount>> _apiUsersActiveCountGet({
    @Header('Authorization') String? authorization,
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
  ///@param Authorization
  ///@param userId
  Future<chopper.Response<ApiResponseDetail>> apiUsersUserIdGet({
    String? authorization,
    required int? userId,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseDetail,
      () => ApiResponseDetail.fromJsonFactory,
    );

    return _apiUsersUserIdGet(
      authorization: authorization?.toString(),
      userId: userId,
    );
  }

  ///
  ///@param Authorization
  ///@param userId
  @GET(path: '/api/users/{userId}')
  Future<chopper.Response<ApiResponseDetail>> _apiUsersUserIdGet({
    @Header('Authorization') String? authorization,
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
  ///@param Authorization
  ///@param userId
  Future<chopper.Response<ApiResponseDetail>> apiUsersUserIdPut({
    String? authorization,
    required int? userId,
    required UpdateRequest? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseDetail,
      () => ApiResponseDetail.fromJsonFactory,
    );

    return _apiUsersUserIdPut(
      authorization: authorization?.toString(),
      userId: userId,
      body: body,
    );
  }

  ///
  ///@param Authorization
  ///@param userId
  @PUT(path: '/api/users/{userId}', optionalBody: true)
  Future<chopper.Response<ApiResponseDetail>> _apiUsersUserIdPut({
    @Header('Authorization') String? authorization,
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
  ///@param Authorization
  ///@param If-None-Match
  ///@param userId
  Future<chopper.Response<String>> apiUsersUserIdAvatarGet({
    String? authorization,
    String? ifNoneMatch,
    required int? userId,
  }) {
    return _apiUsersUserIdAvatarGet(
      authorization: authorization?.toString(),
      ifNoneMatch: ifNoneMatch?.toString(),
      userId: userId,
    );
  }

  ///
  ///@param Authorization
  ///@param If-None-Match
  ///@param userId
  @GET(path: '/api/users/{userId}/avatar')
  Future<chopper.Response<String>> _apiUsersUserIdAvatarGet({
    @Header('Authorization') String? authorization,
    @Header('If-None-Match') String? ifNoneMatch,
    @Path('userId') required int? userId,
    @chopper.Tag()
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
  });

  ///清空组织归属回员工池
  ///@param Authorization
  ///@param userId
  Future<chopper.Response<ApiResponseAffiliation>>
  apiUsersUserIdDepartmentDelete({
    String? authorization,
    required int? userId,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseAffiliation,
      () => ApiResponseAffiliation.fromJsonFactory,
    );

    return _apiUsersUserIdDepartmentDelete(
      authorization: authorization?.toString(),
      userId: userId,
    );
  }

  ///清空组织归属回员工池
  ///@param Authorization
  ///@param userId
  @DELETE(path: '/api/users/{userId}/department')
  Future<chopper.Response<ApiResponseAffiliation>>
  _apiUsersUserIdDepartmentDelete({
    @Header('Authorization') String? authorization,
    @Path('userId') required int? userId,
    @chopper.Tag()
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
  });

  ///分配到部门直属普通成员栈
  ///@param Authorization
  ///@param userId
  Future<chopper.Response<ApiResponseAffiliation>> apiUsersUserIdDepartmentPut({
    String? authorization,
    required int? userId,
    required DepartmentAssignment? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseAffiliation,
      () => ApiResponseAffiliation.fromJsonFactory,
    );

    return _apiUsersUserIdDepartmentPut(
      authorization: authorization?.toString(),
      userId: userId,
      body: body,
    );
  }

  ///分配到部门直属普通成员栈
  ///@param Authorization
  ///@param userId
  @PUT(path: '/api/users/{userId}/department', optionalBody: true)
  Future<chopper.Response<ApiResponseAffiliation>>
  _apiUsersUserIdDepartmentPut({
    @Header('Authorization') String? authorization,
    @Path('userId') required int? userId,
    @Body() required DepartmentAssignment? body,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  ///@param userId
  Future<chopper.Response<ApiResponseVoid>> apiUsersUserIdDisablePost({
    String? authorization,
    required int? userId,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseVoid,
      () => ApiResponseVoid.fromJsonFactory,
    );

    return _apiUsersUserIdDisablePost(
      authorization: authorization?.toString(),
      userId: userId,
    );
  }

  ///
  ///@param Authorization
  ///@param userId
  @POST(path: '/api/users/{userId}/disable', optionalBody: true)
  Future<chopper.Response<ApiResponseVoid>> _apiUsersUserIdDisablePost({
    @Header('Authorization') String? authorization,
    @Path('userId') required int? userId,
    @chopper.Tag()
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
  });

  ///用本次上传凭据识别人员与合同候选字段
  ///@param Authorization
  ///@param userId
  Future<chopper.Response<ApiResponseEmployeeContractRecognition>>
  apiUsersUserIdEmployeeContractRecognitionsPost({
    String? authorization,
    required int? userId,
    required EmployeeContractRecognitionRequest? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseEmployeeContractRecognition,
      () => ApiResponseEmployeeContractRecognition.fromJsonFactory,
    );

    return _apiUsersUserIdEmployeeContractRecognitionsPost(
      authorization: authorization?.toString(),
      userId: userId,
      body: body,
    );
  }

  ///用本次上传凭据识别人员与合同候选字段
  ///@param Authorization
  ///@param userId
  @POST(
    path: '/api/users/{userId}/employee-contract-recognitions',
    optionalBody: true,
  )
  Future<chopper.Response<ApiResponseEmployeeContractRecognition>>
  _apiUsersUserIdEmployeeContractRecognitionsPost({
    @Header('Authorization') String? authorization,
    @Path('userId') required int? userId,
    @Body() required EmployeeContractRecognitionRequest? body,
    @chopper.Tag()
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
  });

  ///上传真实 PDF 并取得绑定管理员、员工与对象的提交凭据
  ///@param Authorization
  ///@param userId
  Future<chopper.Response<ApiResponseEmployeeContractUpload>>
  apiUsersUserIdEmployeeContractUploadsPost({
    String? authorization,
    required int? userId,
    required MultipartFile file,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseEmployeeContractUpload,
      () => ApiResponseEmployeeContractUpload.fromJsonFactory,
    );

    return _apiUsersUserIdEmployeeContractUploadsPost(
      authorization: authorization?.toString(),
      userId: userId,
      file: file,
    );
  }

  ///上传真实 PDF 并取得绑定管理员、员工与对象的提交凭据
  ///@param Authorization
  ///@param userId
  @POST(
    path: '/api/users/{userId}/employee-contract-uploads',
    optionalBody: true,
  )
  @Multipart()
  Future<chopper.Response<ApiResponseEmployeeContractUpload>>
  _apiUsersUserIdEmployeeContractUploadsPost({
    @Header('Authorization') String? authorization,
    @Path('userId') required int? userId,
    @PartFile() required MultipartFile file,
    @chopper.Tag()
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
  });

  ///分页读取员工全部劳动合同及全局默认合同
  ///@param Authorization
  ///@param userId
  ///@param page
  ///@param size
  Future<chopper.Response<ApiResponseEmployeeContractPage>>
  apiUsersUserIdEmployeeContractsGet({
    String? authorization,
    required int? userId,
    int? page,
    int? size,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseEmployeeContractPage,
      () => ApiResponseEmployeeContractPage.fromJsonFactory,
    );

    return _apiUsersUserIdEmployeeContractsGet(
      authorization: authorization?.toString(),
      userId: userId,
      page: page,
      size: size,
    );
  }

  ///分页读取员工全部劳动合同及全局默认合同
  ///@param Authorization
  ///@param userId
  ///@param page
  ///@param size
  @GET(path: '/api/users/{userId}/employee-contracts')
  Future<chopper.Response<ApiResponseEmployeeContractPage>>
  _apiUsersUserIdEmployeeContractsGet({
    @Header('Authorization') String? authorization,
    @Path('userId') required int? userId,
    @Query('page') int? page,
    @Query('size') int? size,
    @chopper.Tag()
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
  });

  ///用本次上传凭据创建合同事实
  ///@param Authorization
  ///@param userId
  Future<chopper.Response<ApiResponseEmployeeContractItem>>
  apiUsersUserIdEmployeeContractsPost({
    String? authorization,
    required int? userId,
    required EmployeeContractCreateRequest? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseEmployeeContractItem,
      () => ApiResponseEmployeeContractItem.fromJsonFactory,
    );

    return _apiUsersUserIdEmployeeContractsPost(
      authorization: authorization?.toString(),
      userId: userId,
      body: body,
    );
  }

  ///用本次上传凭据创建合同事实
  ///@param Authorization
  ///@param userId
  @POST(path: '/api/users/{userId}/employee-contracts', optionalBody: true)
  Future<chopper.Response<ApiResponseEmployeeContractItem>>
  _apiUsersUserIdEmployeeContractsPost({
    @Header('Authorization') String? authorization,
    @Path('userId') required int? userId,
    @Body() required EmployeeContractCreateRequest? body,
    @chopper.Tag()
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
  });

  ///按员工和合同标识读取单份合同
  ///@param Authorization
  ///@param userId
  ///@param contractId
  Future<chopper.Response<ApiResponseEmployeeContractItem>>
  apiUsersUserIdEmployeeContractsContractIdGet({
    String? authorization,
    required int? userId,
    required int? contractId,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseEmployeeContractItem,
      () => ApiResponseEmployeeContractItem.fromJsonFactory,
    );

    return _apiUsersUserIdEmployeeContractsContractIdGet(
      authorization: authorization?.toString(),
      userId: userId,
      contractId: contractId,
    );
  }

  ///按员工和合同标识读取单份合同
  ///@param Authorization
  ///@param userId
  ///@param contractId
  @GET(path: '/api/users/{userId}/employee-contracts/{contractId}')
  Future<chopper.Response<ApiResponseEmployeeContractItem>>
  _apiUsersUserIdEmployeeContractsContractIdGet({
    @Header('Authorization') String? authorization,
    @Path('userId') required int? userId,
    @Path('contractId') required int? contractId,
    @chopper.Tag()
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
  });

  ///经认证流式下载所选合同的私有 PDF 附件
  ///@param Authorization
  ///@param userId
  ///@param contractId
  Future<chopper.Response<StreamingResponseBody>>
  apiUsersUserIdEmployeeContractsContractIdAttachmentGet({
    String? authorization,
    required int? userId,
    required int? contractId,
  }) {
    generatedMapping.putIfAbsent(
      StreamingResponseBody,
      () => StreamingResponseBody.fromJsonFactory,
    );

    return _apiUsersUserIdEmployeeContractsContractIdAttachmentGet(
      authorization: authorization?.toString(),
      userId: userId,
      contractId: contractId,
    );
  }

  ///经认证流式下载所选合同的私有 PDF 附件
  ///@param Authorization
  ///@param userId
  ///@param contractId
  @GET(path: '/api/users/{userId}/employee-contracts/{contractId}/attachment')
  Future<chopper.Response<StreamingResponseBody>>
  _apiUsersUserIdEmployeeContractsContractIdAttachmentGet({
    @Header('Authorization') String? authorization,
    @Path('userId') required int? userId,
    @Path('contractId') required int? contractId,
    @chopper.Tag()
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
  });

  ///不可逆停用合同并幂等返回首次停用时刻
  ///@param Authorization
  ///@param userId
  ///@param contractId
  Future<chopper.Response<ApiResponseEmployeeContractDisableResult>>
  apiUsersUserIdEmployeeContractsContractIdDisablePost({
    String? authorization,
    required int? userId,
    required int? contractId,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseEmployeeContractDisableResult,
      () => ApiResponseEmployeeContractDisableResult.fromJsonFactory,
    );

    return _apiUsersUserIdEmployeeContractsContractIdDisablePost(
      authorization: authorization?.toString(),
      userId: userId,
      contractId: contractId,
    );
  }

  ///不可逆停用合同并幂等返回首次停用时刻
  ///@param Authorization
  ///@param userId
  ///@param contractId
  @POST(
    path: '/api/users/{userId}/employee-contracts/{contractId}/disable',
    optionalBody: true,
  )
  Future<chopper.Response<ApiResponseEmployeeContractDisableResult>>
  _apiUsersUserIdEmployeeContractsContractIdDisablePost({
    @Header('Authorization') String? authorization,
    @Path('userId') required int? userId,
    @Path('contractId') required int? contractId,
    @chopper.Tag()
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
  });

  ///
  ///@param Authorization
  ///@param userId
  Future<chopper.Response<ApiResponseInitialPasswordDelivered>>
  apiUsersUserIdPasswordResetPost({
    String? authorization,
    required int? userId,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseInitialPasswordDelivered,
      () => ApiResponseInitialPasswordDelivered.fromJsonFactory,
    );

    return _apiUsersUserIdPasswordResetPost(
      authorization: authorization?.toString(),
      userId: userId,
    );
  }

  ///
  ///@param Authorization
  ///@param userId
  @POST(path: '/api/users/{userId}/password-reset', optionalBody: true)
  Future<chopper.Response<ApiResponseInitialPasswordDelivered>>
  _apiUsersUserIdPasswordResetPost({
    @Header('Authorization') String? authorization,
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

  ///复职并清空组织归属回员工池
  ///@param Authorization
  ///@param userId
  Future<chopper.Response<ApiResponseVoid>> apiUsersUserIdRestorePost({
    String? authorization,
    required int? userId,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseVoid,
      () => ApiResponseVoid.fromJsonFactory,
    );

    return _apiUsersUserIdRestorePost(
      authorization: authorization?.toString(),
      userId: userId,
    );
  }

  ///复职并清空组织归属回员工池
  ///@param Authorization
  ///@param userId
  @POST(path: '/api/users/{userId}/restore', optionalBody: true)
  Future<chopper.Response<ApiResponseVoid>> _apiUsersUserIdRestorePost({
    @Header('Authorization') String? authorization,
    @Path('userId') required int? userId,
    @chopper.Tag()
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
  });

  ///移除团队归属保留部门
  ///@param Authorization
  ///@param userId
  Future<chopper.Response<ApiResponseAffiliation>> apiUsersUserIdTeamDelete({
    String? authorization,
    required int? userId,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseAffiliation,
      () => ApiResponseAffiliation.fromJsonFactory,
    );

    return _apiUsersUserIdTeamDelete(
      authorization: authorization?.toString(),
      userId: userId,
    );
  }

  ///移除团队归属保留部门
  ///@param Authorization
  ///@param userId
  @DELETE(path: '/api/users/{userId}/team')
  Future<chopper.Response<ApiResponseAffiliation>> _apiUsersUserIdTeamDelete({
    @Header('Authorization') String? authorization,
    @Path('userId') required int? userId,
    @chopper.Tag()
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
  });

  ///分配到团队普通成员栈
  ///@param Authorization
  ///@param userId
  Future<chopper.Response<ApiResponseAffiliation>> apiUsersUserIdTeamPut({
    String? authorization,
    required int? userId,
    required TeamAssignment? body,
  }) {
    generatedMapping.putIfAbsent(
      ApiResponseAffiliation,
      () => ApiResponseAffiliation.fromJsonFactory,
    );

    return _apiUsersUserIdTeamPut(
      authorization: authorization?.toString(),
      userId: userId,
      body: body,
    );
  }

  ///分配到团队普通成员栈
  ///@param Authorization
  ///@param userId
  @PUT(path: '/api/users/{userId}/team', optionalBody: true)
  Future<chopper.Response<ApiResponseAffiliation>> _apiUsersUserIdTeamPut({
    @Header('Authorization') String? authorization,
    @Path('userId') required int? userId,
    @Body() required TeamAssignment? body,
    @chopper.Tag()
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
class AffectedRange {
  const AffectedRange({
    required this.endExclusive,
    required this.primaryFailure,
    required this.startInclusive,
  });

  factory AffectedRange.fromJson(Map<String, dynamic> json) =>
      _$AffectedRangeFromJson(json);

  static const toJsonFactory = _$AffectedRangeToJson;
  Map<String, dynamic> toJson() => _$AffectedRangeToJson(this);

  @JsonKey(name: 'endExclusive', toJson: _dateToJson)
  final DateTime endExclusive;
  @JsonKey(name: 'primaryFailure')
  final String primaryFailure;
  @JsonKey(name: 'startInclusive', toJson: _dateToJson)
  final DateTime startInclusive;
  static const fromJsonFactory = _$AffectedRangeFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is AffectedRange &&
            (identical(other.endExclusive, endExclusive) ||
                const DeepCollectionEquality().equals(
                  other.endExclusive,
                  endExclusive,
                )) &&
            (identical(other.primaryFailure, primaryFailure) ||
                const DeepCollectionEquality().equals(
                  other.primaryFailure,
                  primaryFailure,
                )) &&
            (identical(other.startInclusive, startInclusive) ||
                const DeepCollectionEquality().equals(
                  other.startInclusive,
                  startInclusive,
                )));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(endExclusive) ^
      const DeepCollectionEquality().hash(primaryFailure) ^
      const DeepCollectionEquality().hash(startInclusive) ^
      runtimeType.hashCode;
}

extension $AffectedRangeExtension on AffectedRange {
  AffectedRange copyWith({
    DateTime? endExclusive,
    String? primaryFailure,
    DateTime? startInclusive,
  }) {
    return AffectedRange(
      endExclusive: endExclusive ?? this.endExclusive,
      primaryFailure: primaryFailure ?? this.primaryFailure,
      startInclusive: startInclusive ?? this.startInclusive,
    );
  }

  AffectedRange copyWithWrapped({
    Wrapped<DateTime>? endExclusive,
    Wrapped<String>? primaryFailure,
    Wrapped<DateTime>? startInclusive,
  }) {
    return AffectedRange(
      endExclusive: (endExclusive != null
          ? endExclusive.value
          : this.endExclusive),
      primaryFailure: (primaryFailure != null
          ? primaryFailure.value
          : this.primaryFailure),
      startInclusive: (startInclusive != null
          ? startInclusive.value
          : this.startInclusive),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class Affiliation {
  const Affiliation({
    this.departmentId,
    this.position,
    this.teamId,
    this.userId,
  });

  factory Affiliation.fromJson(Map<String, dynamic> json) =>
      _$AffiliationFromJson(json);

  static const toJsonFactory = _$AffiliationToJson;
  Map<String, dynamic> toJson() => _$AffiliationToJson(this);

  @JsonKey(name: 'departmentId')
  final int? departmentId;
  @JsonKey(name: 'position')
  final String? position;
  @JsonKey(name: 'teamId')
  final int? teamId;
  @JsonKey(name: 'userId')
  final int? userId;
  static const fromJsonFactory = _$AffiliationFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is Affiliation &&
            (identical(other.departmentId, departmentId) ||
                const DeepCollectionEquality().equals(
                  other.departmentId,
                  departmentId,
                )) &&
            (identical(other.position, position) ||
                const DeepCollectionEquality().equals(
                  other.position,
                  position,
                )) &&
            (identical(other.teamId, teamId) ||
                const DeepCollectionEquality().equals(other.teamId, teamId)) &&
            (identical(other.userId, userId) ||
                const DeepCollectionEquality().equals(other.userId, userId)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(departmentId) ^
      const DeepCollectionEquality().hash(position) ^
      const DeepCollectionEquality().hash(teamId) ^
      const DeepCollectionEquality().hash(userId) ^
      runtimeType.hashCode;
}

extension $AffiliationExtension on Affiliation {
  Affiliation copyWith({
    int? departmentId,
    String? position,
    int? teamId,
    int? userId,
  }) {
    return Affiliation(
      departmentId: departmentId ?? this.departmentId,
      position: position ?? this.position,
      teamId: teamId ?? this.teamId,
      userId: userId ?? this.userId,
    );
  }

  Affiliation copyWithWrapped({
    Wrapped<int?>? departmentId,
    Wrapped<String?>? position,
    Wrapped<int?>? teamId,
    Wrapped<int?>? userId,
  }) {
    return Affiliation(
      departmentId: (departmentId != null
          ? departmentId.value
          : this.departmentId),
      position: (position != null ? position.value : this.position),
      teamId: (teamId != null ? teamId.value : this.teamId),
      userId: (userId != null ? userId.value : this.userId),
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
class ApiResponseAffiliation {
  const ApiResponseAffiliation({this.data, this.error, this.success});

  factory ApiResponseAffiliation.fromJson(Map<String, dynamic> json) =>
      _$ApiResponseAffiliationFromJson(json);

  static const toJsonFactory = _$ApiResponseAffiliationToJson;
  Map<String, dynamic> toJson() => _$ApiResponseAffiliationToJson(this);

  @JsonKey(name: 'data')
  final Affiliation? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponseAffiliationFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseAffiliation &&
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

extension $ApiResponseAffiliationExtension on ApiResponseAffiliation {
  ApiResponseAffiliation copyWith({
    Affiliation? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponseAffiliation(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseAffiliation copyWithWrapped({
    Wrapped<Affiliation?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponseAffiliation(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponseAuditStatsResponse {
  const ApiResponseAuditStatsResponse({this.data, this.error, this.success});

  factory ApiResponseAuditStatsResponse.fromJson(Map<String, dynamic> json) =>
      _$ApiResponseAuditStatsResponseFromJson(json);

  static const toJsonFactory = _$ApiResponseAuditStatsResponseToJson;
  Map<String, dynamic> toJson() => _$ApiResponseAuditStatsResponseToJson(this);

  @JsonKey(name: 'data')
  final AuditStatsResponse? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponseAuditStatsResponseFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseAuditStatsResponse &&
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

extension $ApiResponseAuditStatsResponseExtension
    on ApiResponseAuditStatsResponse {
  ApiResponseAuditStatsResponse copyWith({
    AuditStatsResponse? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponseAuditStatsResponse(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseAuditStatsResponse copyWithWrapped({
    Wrapped<AuditStatsResponse?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponseAuditStatsResponse(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponseAuthMetricsResponse {
  const ApiResponseAuthMetricsResponse({this.data, this.error, this.success});

  factory ApiResponseAuthMetricsResponse.fromJson(Map<String, dynamic> json) =>
      _$ApiResponseAuthMetricsResponseFromJson(json);

  static const toJsonFactory = _$ApiResponseAuthMetricsResponseToJson;
  Map<String, dynamic> toJson() => _$ApiResponseAuthMetricsResponseToJson(this);

  @JsonKey(name: 'data')
  final AuthMetricsResponse? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponseAuthMetricsResponseFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseAuthMetricsResponse &&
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

extension $ApiResponseAuthMetricsResponseExtension
    on ApiResponseAuthMetricsResponse {
  ApiResponseAuthMetricsResponse copyWith({
    AuthMetricsResponse? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponseAuthMetricsResponse(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseAuthMetricsResponse copyWithWrapped({
    Wrapped<AuthMetricsResponse?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponseAuthMetricsResponse(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponseAvatarUpload {
  const ApiResponseAvatarUpload({this.data, this.error, this.success});

  factory ApiResponseAvatarUpload.fromJson(Map<String, dynamic> json) =>
      _$ApiResponseAvatarUploadFromJson(json);

  static const toJsonFactory = _$ApiResponseAvatarUploadToJson;
  Map<String, dynamic> toJson() => _$ApiResponseAvatarUploadToJson(this);

  @JsonKey(name: 'data')
  final AvatarUpload? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponseAvatarUploadFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseAvatarUpload &&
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

extension $ApiResponseAvatarUploadExtension on ApiResponseAvatarUpload {
  ApiResponseAvatarUpload copyWith({
    AvatarUpload? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponseAvatarUpload(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseAvatarUpload copyWithWrapped({
    Wrapped<AvatarUpload?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponseAvatarUpload(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponseBoolean {
  const ApiResponseBoolean({this.data, this.error, this.success});

  factory ApiResponseBoolean.fromJson(Map<String, dynamic> json) =>
      _$ApiResponseBooleanFromJson(json);

  static const toJsonFactory = _$ApiResponseBooleanToJson;
  Map<String, dynamic> toJson() => _$ApiResponseBooleanToJson(this);

  @JsonKey(name: 'data')
  final bool? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponseBooleanFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseBoolean &&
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

extension $ApiResponseBooleanExtension on ApiResponseBoolean {
  ApiResponseBoolean copyWith({bool? data, ApiError? error, bool? success}) {
    return ApiResponseBoolean(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseBoolean copyWithWrapped({
    Wrapped<bool?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponseBoolean(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponseCommentView {
  const ApiResponseCommentView({this.data, this.error, this.success});

  factory ApiResponseCommentView.fromJson(Map<String, dynamic> json) =>
      _$ApiResponseCommentViewFromJson(json);

  static const toJsonFactory = _$ApiResponseCommentViewToJson;
  Map<String, dynamic> toJson() => _$ApiResponseCommentViewToJson(this);

  @JsonKey(name: 'data')
  final CommentView? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponseCommentViewFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseCommentView &&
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

extension $ApiResponseCommentViewExtension on ApiResponseCommentView {
  ApiResponseCommentView copyWith({
    CommentView? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponseCommentView(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseCommentView copyWithWrapped({
    Wrapped<CommentView?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponseCommentView(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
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
class ApiResponseCustomerDetail {
  const ApiResponseCustomerDetail({this.data, this.error, this.success});

  factory ApiResponseCustomerDetail.fromJson(Map<String, dynamic> json) =>
      _$ApiResponseCustomerDetailFromJson(json);

  static const toJsonFactory = _$ApiResponseCustomerDetailToJson;
  Map<String, dynamic> toJson() => _$ApiResponseCustomerDetailToJson(this);

  @JsonKey(name: 'data')
  final CustomerDetail? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponseCustomerDetailFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseCustomerDetail &&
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

extension $ApiResponseCustomerDetailExtension on ApiResponseCustomerDetail {
  ApiResponseCustomerDetail copyWith({
    CustomerDetail? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponseCustomerDetail(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseCustomerDetail copyWithWrapped({
    Wrapped<CustomerDetail?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponseCustomerDetail(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponseCustomerDirectoryView {
  const ApiResponseCustomerDirectoryView({this.data, this.error, this.success});

  factory ApiResponseCustomerDirectoryView.fromJson(
    Map<String, dynamic> json,
  ) => _$ApiResponseCustomerDirectoryViewFromJson(json);

  static const toJsonFactory = _$ApiResponseCustomerDirectoryViewToJson;
  Map<String, dynamic> toJson() =>
      _$ApiResponseCustomerDirectoryViewToJson(this);

  @JsonKey(name: 'data')
  final CustomerDirectoryView? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponseCustomerDirectoryViewFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseCustomerDirectoryView &&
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

extension $ApiResponseCustomerDirectoryViewExtension
    on ApiResponseCustomerDirectoryView {
  ApiResponseCustomerDirectoryView copyWith({
    CustomerDirectoryView? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponseCustomerDirectoryView(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseCustomerDirectoryView copyWithWrapped({
    Wrapped<CustomerDirectoryView?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponseCustomerDirectoryView(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponseCustomerImportPreview {
  const ApiResponseCustomerImportPreview({this.data, this.error, this.success});

  factory ApiResponseCustomerImportPreview.fromJson(
    Map<String, dynamic> json,
  ) => _$ApiResponseCustomerImportPreviewFromJson(json);

  static const toJsonFactory = _$ApiResponseCustomerImportPreviewToJson;
  Map<String, dynamic> toJson() =>
      _$ApiResponseCustomerImportPreviewToJson(this);

  @JsonKey(name: 'data')
  final CustomerImportPreview? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponseCustomerImportPreviewFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseCustomerImportPreview &&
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

extension $ApiResponseCustomerImportPreviewExtension
    on ApiResponseCustomerImportPreview {
  ApiResponseCustomerImportPreview copyWith({
    CustomerImportPreview? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponseCustomerImportPreview(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseCustomerImportPreview copyWithWrapped({
    Wrapped<CustomerImportPreview?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponseCustomerImportPreview(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponseCustomerImportResult {
  const ApiResponseCustomerImportResult({this.data, this.error, this.success});

  factory ApiResponseCustomerImportResult.fromJson(Map<String, dynamic> json) =>
      _$ApiResponseCustomerImportResultFromJson(json);

  static const toJsonFactory = _$ApiResponseCustomerImportResultToJson;
  Map<String, dynamic> toJson() =>
      _$ApiResponseCustomerImportResultToJson(this);

  @JsonKey(name: 'data')
  final CustomerImportResult? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponseCustomerImportResultFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseCustomerImportResult &&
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

extension $ApiResponseCustomerImportResultExtension
    on ApiResponseCustomerImportResult {
  ApiResponseCustomerImportResult copyWith({
    CustomerImportResult? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponseCustomerImportResult(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseCustomerImportResult copyWithWrapped({
    Wrapped<CustomerImportResult?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponseCustomerImportResult(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponseCustomerLiaison {
  const ApiResponseCustomerLiaison({this.data, this.error, this.success});

  factory ApiResponseCustomerLiaison.fromJson(Map<String, dynamic> json) =>
      _$ApiResponseCustomerLiaisonFromJson(json);

  static const toJsonFactory = _$ApiResponseCustomerLiaisonToJson;
  Map<String, dynamic> toJson() => _$ApiResponseCustomerLiaisonToJson(this);

  @JsonKey(name: 'data')
  final CustomerLiaison? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponseCustomerLiaisonFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseCustomerLiaison &&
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

extension $ApiResponseCustomerLiaisonExtension on ApiResponseCustomerLiaison {
  ApiResponseCustomerLiaison copyWith({
    CustomerLiaison? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponseCustomerLiaison(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseCustomerLiaison copyWithWrapped({
    Wrapped<CustomerLiaison?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponseCustomerLiaison(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponseCustomerUserGrantView {
  const ApiResponseCustomerUserGrantView({this.data, this.error, this.success});

  factory ApiResponseCustomerUserGrantView.fromJson(
    Map<String, dynamic> json,
  ) => _$ApiResponseCustomerUserGrantViewFromJson(json);

  static const toJsonFactory = _$ApiResponseCustomerUserGrantViewToJson;
  Map<String, dynamic> toJson() =>
      _$ApiResponseCustomerUserGrantViewToJson(this);

  @JsonKey(name: 'data')
  final CustomerUserGrantView? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponseCustomerUserGrantViewFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseCustomerUserGrantView &&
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

extension $ApiResponseCustomerUserGrantViewExtension
    on ApiResponseCustomerUserGrantView {
  ApiResponseCustomerUserGrantView copyWith({
    CustomerUserGrantView? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponseCustomerUserGrantView(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseCustomerUserGrantView copyWithWrapped({
    Wrapped<CustomerUserGrantView?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponseCustomerUserGrantView(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponseDailyItemView {
  const ApiResponseDailyItemView({this.data, this.error, this.success});

  factory ApiResponseDailyItemView.fromJson(Map<String, dynamic> json) =>
      _$ApiResponseDailyItemViewFromJson(json);

  static const toJsonFactory = _$ApiResponseDailyItemViewToJson;
  Map<String, dynamic> toJson() => _$ApiResponseDailyItemViewToJson(this);

  @JsonKey(name: 'data')
  final DailyItemView? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponseDailyItemViewFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseDailyItemView &&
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

extension $ApiResponseDailyItemViewExtension on ApiResponseDailyItemView {
  ApiResponseDailyItemView copyWith({
    DailyItemView? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponseDailyItemView(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseDailyItemView copyWithWrapped({
    Wrapped<DailyItemView?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponseDailyItemView(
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
class ApiResponseEmployeeContractDisableResult {
  const ApiResponseEmployeeContractDisableResult({
    this.data,
    this.error,
    this.success,
  });

  factory ApiResponseEmployeeContractDisableResult.fromJson(
    Map<String, dynamic> json,
  ) => _$ApiResponseEmployeeContractDisableResultFromJson(json);

  static const toJsonFactory = _$ApiResponseEmployeeContractDisableResultToJson;
  Map<String, dynamic> toJson() =>
      _$ApiResponseEmployeeContractDisableResultToJson(this);

  @JsonKey(name: 'data')
  final EmployeeContractDisableResult? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory =
      _$ApiResponseEmployeeContractDisableResultFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseEmployeeContractDisableResult &&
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

extension $ApiResponseEmployeeContractDisableResultExtension
    on ApiResponseEmployeeContractDisableResult {
  ApiResponseEmployeeContractDisableResult copyWith({
    EmployeeContractDisableResult? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponseEmployeeContractDisableResult(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseEmployeeContractDisableResult copyWithWrapped({
    Wrapped<EmployeeContractDisableResult?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponseEmployeeContractDisableResult(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponseEmployeeContractItem {
  const ApiResponseEmployeeContractItem({this.data, this.error, this.success});

  factory ApiResponseEmployeeContractItem.fromJson(Map<String, dynamic> json) =>
      _$ApiResponseEmployeeContractItemFromJson(json);

  static const toJsonFactory = _$ApiResponseEmployeeContractItemToJson;
  Map<String, dynamic> toJson() =>
      _$ApiResponseEmployeeContractItemToJson(this);

  @JsonKey(name: 'data')
  final EmployeeContractItem? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponseEmployeeContractItemFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseEmployeeContractItem &&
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

extension $ApiResponseEmployeeContractItemExtension
    on ApiResponseEmployeeContractItem {
  ApiResponseEmployeeContractItem copyWith({
    EmployeeContractItem? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponseEmployeeContractItem(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseEmployeeContractItem copyWithWrapped({
    Wrapped<EmployeeContractItem?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponseEmployeeContractItem(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponseEmployeeContractPage {
  const ApiResponseEmployeeContractPage({this.data, this.error, this.success});

  factory ApiResponseEmployeeContractPage.fromJson(Map<String, dynamic> json) =>
      _$ApiResponseEmployeeContractPageFromJson(json);

  static const toJsonFactory = _$ApiResponseEmployeeContractPageToJson;
  Map<String, dynamic> toJson() =>
      _$ApiResponseEmployeeContractPageToJson(this);

  @JsonKey(name: 'data')
  final EmployeeContractPage? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponseEmployeeContractPageFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseEmployeeContractPage &&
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

extension $ApiResponseEmployeeContractPageExtension
    on ApiResponseEmployeeContractPage {
  ApiResponseEmployeeContractPage copyWith({
    EmployeeContractPage? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponseEmployeeContractPage(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseEmployeeContractPage copyWithWrapped({
    Wrapped<EmployeeContractPage?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponseEmployeeContractPage(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponseEmployeeContractRecognition {
  const ApiResponseEmployeeContractRecognition({
    this.data,
    this.error,
    this.success,
  });

  factory ApiResponseEmployeeContractRecognition.fromJson(
    Map<String, dynamic> json,
  ) => _$ApiResponseEmployeeContractRecognitionFromJson(json);

  static const toJsonFactory = _$ApiResponseEmployeeContractRecognitionToJson;
  Map<String, dynamic> toJson() =>
      _$ApiResponseEmployeeContractRecognitionToJson(this);

  @JsonKey(name: 'data')
  final EmployeeContractRecognition? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory =
      _$ApiResponseEmployeeContractRecognitionFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseEmployeeContractRecognition &&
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

extension $ApiResponseEmployeeContractRecognitionExtension
    on ApiResponseEmployeeContractRecognition {
  ApiResponseEmployeeContractRecognition copyWith({
    EmployeeContractRecognition? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponseEmployeeContractRecognition(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseEmployeeContractRecognition copyWithWrapped({
    Wrapped<EmployeeContractRecognition?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponseEmployeeContractRecognition(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponseEmployeeContractReminderResponse {
  const ApiResponseEmployeeContractReminderResponse({
    this.data,
    this.error,
    this.success,
  });

  factory ApiResponseEmployeeContractReminderResponse.fromJson(
    Map<String, dynamic> json,
  ) => _$ApiResponseEmployeeContractReminderResponseFromJson(json);

  static const toJsonFactory =
      _$ApiResponseEmployeeContractReminderResponseToJson;
  Map<String, dynamic> toJson() =>
      _$ApiResponseEmployeeContractReminderResponseToJson(this);

  @JsonKey(name: 'data')
  final EmployeeContractReminderResponse? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory =
      _$ApiResponseEmployeeContractReminderResponseFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseEmployeeContractReminderResponse &&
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

extension $ApiResponseEmployeeContractReminderResponseExtension
    on ApiResponseEmployeeContractReminderResponse {
  ApiResponseEmployeeContractReminderResponse copyWith({
    EmployeeContractReminderResponse? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponseEmployeeContractReminderResponse(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseEmployeeContractReminderResponse copyWithWrapped({
    Wrapped<EmployeeContractReminderResponse?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponseEmployeeContractReminderResponse(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponseEmployeeContractUpload {
  const ApiResponseEmployeeContractUpload({
    this.data,
    this.error,
    this.success,
  });

  factory ApiResponseEmployeeContractUpload.fromJson(
    Map<String, dynamic> json,
  ) => _$ApiResponseEmployeeContractUploadFromJson(json);

  static const toJsonFactory = _$ApiResponseEmployeeContractUploadToJson;
  Map<String, dynamic> toJson() =>
      _$ApiResponseEmployeeContractUploadToJson(this);

  @JsonKey(name: 'data')
  final EmployeeContractUpload? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponseEmployeeContractUploadFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseEmployeeContractUpload &&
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

extension $ApiResponseEmployeeContractUploadExtension
    on ApiResponseEmployeeContractUpload {
  ApiResponseEmployeeContractUpload copyWith({
    EmployeeContractUpload? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponseEmployeeContractUpload(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseEmployeeContractUpload copyWithWrapped({
    Wrapped<EmployeeContractUpload?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponseEmployeeContractUpload(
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
class ApiResponseListDailyItemView {
  const ApiResponseListDailyItemView({this.data, this.error, this.success});

  factory ApiResponseListDailyItemView.fromJson(Map<String, dynamic> json) =>
      _$ApiResponseListDailyItemViewFromJson(json);

  static const toJsonFactory = _$ApiResponseListDailyItemViewToJson;
  Map<String, dynamic> toJson() => _$ApiResponseListDailyItemViewToJson(this);

  @JsonKey(name: 'data', defaultValue: <DailyItemView>[])
  final List<DailyItemView>? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponseListDailyItemViewFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseListDailyItemView &&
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

extension $ApiResponseListDailyItemViewExtension
    on ApiResponseListDailyItemView {
  ApiResponseListDailyItemView copyWith({
    List<DailyItemView>? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponseListDailyItemView(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseListDailyItemView copyWithWrapped({
    Wrapped<List<DailyItemView>?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponseListDailyItemView(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponseListHolidayCalendarDayView {
  const ApiResponseListHolidayCalendarDayView({
    required this.data,
    this.diagnostics,
    this.error,
    required this.success,
  });

  factory ApiResponseListHolidayCalendarDayView.fromJson(
    Map<String, dynamic> json,
  ) => _$ApiResponseListHolidayCalendarDayViewFromJson(json);

  static const toJsonFactory = _$ApiResponseListHolidayCalendarDayViewToJson;
  Map<String, dynamic> toJson() =>
      _$ApiResponseListHolidayCalendarDayViewToJson(this);

  @JsonKey(name: 'data', defaultValue: <HolidayCalendarDayView>[])
  final List<HolidayCalendarDayView> data;
  @JsonKey(name: 'diagnostics')
  final HolidayCalendarDiagnosticsView? diagnostics;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool success;
  static const fromJsonFactory =
      _$ApiResponseListHolidayCalendarDayViewFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseListHolidayCalendarDayView &&
            (identical(other.data, data) ||
                const DeepCollectionEquality().equals(other.data, data)) &&
            (identical(other.diagnostics, diagnostics) ||
                const DeepCollectionEquality().equals(
                  other.diagnostics,
                  diagnostics,
                )) &&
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
      const DeepCollectionEquality().hash(diagnostics) ^
      const DeepCollectionEquality().hash(error) ^
      const DeepCollectionEquality().hash(success) ^
      runtimeType.hashCode;
}

extension $ApiResponseListHolidayCalendarDayViewExtension
    on ApiResponseListHolidayCalendarDayView {
  ApiResponseListHolidayCalendarDayView copyWith({
    List<HolidayCalendarDayView>? data,
    HolidayCalendarDiagnosticsView? diagnostics,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponseListHolidayCalendarDayView(
      data: data ?? this.data,
      diagnostics: diagnostics ?? this.diagnostics,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseListHolidayCalendarDayView copyWithWrapped({
    Wrapped<List<HolidayCalendarDayView>>? data,
    Wrapped<HolidayCalendarDiagnosticsView?>? diagnostics,
    Wrapped<ApiError?>? error,
    Wrapped<bool>? success,
  }) {
    return ApiResponseListHolidayCalendarDayView(
      data: (data != null ? data.value : this.data),
      diagnostics: (diagnostics != null ? diagnostics.value : this.diagnostics),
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
class ApiResponseListLong {
  const ApiResponseListLong({this.data, this.error, this.success});

  factory ApiResponseListLong.fromJson(Map<String, dynamic> json) =>
      _$ApiResponseListLongFromJson(json);

  static const toJsonFactory = _$ApiResponseListLongToJson;
  Map<String, dynamic> toJson() => _$ApiResponseListLongToJson(this);

  @JsonKey(name: 'data', defaultValue: <int>[])
  final List<int>? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponseListLongFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseListLong &&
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

extension $ApiResponseListLongExtension on ApiResponseListLong {
  ApiResponseListLong copyWith({
    List<int>? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponseListLong(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseListLong copyWithWrapped({
    Wrapped<List<int>?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponseListLong(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponseListPersonalTopTaskResponse {
  const ApiResponseListPersonalTopTaskResponse({
    this.data,
    this.error,
    this.success,
  });

  factory ApiResponseListPersonalTopTaskResponse.fromJson(
    Map<String, dynamic> json,
  ) => _$ApiResponseListPersonalTopTaskResponseFromJson(json);

  static const toJsonFactory = _$ApiResponseListPersonalTopTaskResponseToJson;
  Map<String, dynamic> toJson() =>
      _$ApiResponseListPersonalTopTaskResponseToJson(this);

  @JsonKey(name: 'data', defaultValue: <PersonalTopTaskResponse>[])
  final List<PersonalTopTaskResponse>? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory =
      _$ApiResponseListPersonalTopTaskResponseFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseListPersonalTopTaskResponse &&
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

extension $ApiResponseListPersonalTopTaskResponseExtension
    on ApiResponseListPersonalTopTaskResponse {
  ApiResponseListPersonalTopTaskResponse copyWith({
    List<PersonalTopTaskResponse>? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponseListPersonalTopTaskResponse(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseListPersonalTopTaskResponse copyWithWrapped({
    Wrapped<List<PersonalTopTaskResponse>?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponseListPersonalTopTaskResponse(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponseListTagView {
  const ApiResponseListTagView({this.data, this.error, this.success});

  factory ApiResponseListTagView.fromJson(Map<String, dynamic> json) =>
      _$ApiResponseListTagViewFromJson(json);

  static const toJsonFactory = _$ApiResponseListTagViewToJson;
  Map<String, dynamic> toJson() => _$ApiResponseListTagViewToJson(this);

  @JsonKey(name: 'data', defaultValue: <TagView>[])
  final List<TagView>? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponseListTagViewFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseListTagView &&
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

extension $ApiResponseListTagViewExtension on ApiResponseListTagView {
  ApiResponseListTagView copyWith({
    List<TagView>? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponseListTagView(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseListTagView copyWithWrapped({
    Wrapped<List<TagView>?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponseListTagView(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponseListTaskSummaryResponse {
  const ApiResponseListTaskSummaryResponse({
    this.data,
    this.error,
    this.success,
  });

  factory ApiResponseListTaskSummaryResponse.fromJson(
    Map<String, dynamic> json,
  ) => _$ApiResponseListTaskSummaryResponseFromJson(json);

  static const toJsonFactory = _$ApiResponseListTaskSummaryResponseToJson;
  Map<String, dynamic> toJson() =>
      _$ApiResponseListTaskSummaryResponseToJson(this);

  @JsonKey(name: 'data', defaultValue: <TaskSummaryResponse>[])
  final List<TaskSummaryResponse>? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponseListTaskSummaryResponseFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseListTaskSummaryResponse &&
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

extension $ApiResponseListTaskSummaryResponseExtension
    on ApiResponseListTaskSummaryResponse {
  ApiResponseListTaskSummaryResponse copyWith({
    List<TaskSummaryResponse>? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponseListTaskSummaryResponse(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseListTaskSummaryResponse copyWithWrapped({
    Wrapped<List<TaskSummaryResponse>?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponseListTaskSummaryResponse(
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
class ApiResponseNotificationDetail {
  const ApiResponseNotificationDetail({this.data, this.error, this.success});

  factory ApiResponseNotificationDetail.fromJson(Map<String, dynamic> json) =>
      _$ApiResponseNotificationDetailFromJson(json);

  static const toJsonFactory = _$ApiResponseNotificationDetailToJson;
  Map<String, dynamic> toJson() => _$ApiResponseNotificationDetailToJson(this);

  @JsonKey(name: 'data')
  final NotificationDetail? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponseNotificationDetailFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseNotificationDetail &&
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

extension $ApiResponseNotificationDetailExtension
    on ApiResponseNotificationDetail {
  ApiResponseNotificationDetail copyWith({
    NotificationDetail? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponseNotificationDetail(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseNotificationDetail copyWithWrapped({
    Wrapped<NotificationDetail?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponseNotificationDetail(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponseNotificationRead {
  const ApiResponseNotificationRead({this.data, this.error, this.success});

  factory ApiResponseNotificationRead.fromJson(Map<String, dynamic> json) =>
      _$ApiResponseNotificationReadFromJson(json);

  static const toJsonFactory = _$ApiResponseNotificationReadToJson;
  Map<String, dynamic> toJson() => _$ApiResponseNotificationReadToJson(this);

  @JsonKey(name: 'data')
  final NotificationRead? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponseNotificationReadFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseNotificationRead &&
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

extension $ApiResponseNotificationReadExtension on ApiResponseNotificationRead {
  ApiResponseNotificationRead copyWith({
    NotificationRead? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponseNotificationRead(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseNotificationRead copyWithWrapped({
    Wrapped<NotificationRead?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponseNotificationRead(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponseNotificationUnread {
  const ApiResponseNotificationUnread({this.data, this.error, this.success});

  factory ApiResponseNotificationUnread.fromJson(Map<String, dynamic> json) =>
      _$ApiResponseNotificationUnreadFromJson(json);

  static const toJsonFactory = _$ApiResponseNotificationUnreadToJson;
  Map<String, dynamic> toJson() => _$ApiResponseNotificationUnreadToJson(this);

  @JsonKey(name: 'data')
  final NotificationUnread? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponseNotificationUnreadFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseNotificationUnread &&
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

extension $ApiResponseNotificationUnreadExtension
    on ApiResponseNotificationUnread {
  ApiResponseNotificationUnread copyWith({
    NotificationUnread? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponseNotificationUnread(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseNotificationUnread copyWithWrapped({
    Wrapped<NotificationUnread?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponseNotificationUnread(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponsePageResultAuditLogItem {
  const ApiResponsePageResultAuditLogItem({
    this.data,
    this.error,
    this.success,
  });

  factory ApiResponsePageResultAuditLogItem.fromJson(
    Map<String, dynamic> json,
  ) => _$ApiResponsePageResultAuditLogItemFromJson(json);

  static const toJsonFactory = _$ApiResponsePageResultAuditLogItemToJson;
  Map<String, dynamic> toJson() =>
      _$ApiResponsePageResultAuditLogItemToJson(this);

  @JsonKey(name: 'data')
  final PageResultAuditLogItem? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponsePageResultAuditLogItemFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponsePageResultAuditLogItem &&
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

extension $ApiResponsePageResultAuditLogItemExtension
    on ApiResponsePageResultAuditLogItem {
  ApiResponsePageResultAuditLogItem copyWith({
    PageResultAuditLogItem? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponsePageResultAuditLogItem(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponsePageResultAuditLogItem copyWithWrapped({
    Wrapped<PageResultAuditLogItem?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponsePageResultAuditLogItem(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponsePageResultCommentView {
  const ApiResponsePageResultCommentView({this.data, this.error, this.success});

  factory ApiResponsePageResultCommentView.fromJson(
    Map<String, dynamic> json,
  ) => _$ApiResponsePageResultCommentViewFromJson(json);

  static const toJsonFactory = _$ApiResponsePageResultCommentViewToJson;
  Map<String, dynamic> toJson() =>
      _$ApiResponsePageResultCommentViewToJson(this);

  @JsonKey(name: 'data')
  final PageResultCommentView? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponsePageResultCommentViewFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponsePageResultCommentView &&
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

extension $ApiResponsePageResultCommentViewExtension
    on ApiResponsePageResultCommentView {
  ApiResponsePageResultCommentView copyWith({
    PageResultCommentView? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponsePageResultCommentView(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponsePageResultCommentView copyWithWrapped({
    Wrapped<PageResultCommentView?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponsePageResultCommentView(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponsePageResultCustomerDetail {
  const ApiResponsePageResultCustomerDetail({
    this.data,
    this.error,
    this.success,
  });

  factory ApiResponsePageResultCustomerDetail.fromJson(
    Map<String, dynamic> json,
  ) => _$ApiResponsePageResultCustomerDetailFromJson(json);

  static const toJsonFactory = _$ApiResponsePageResultCustomerDetailToJson;
  Map<String, dynamic> toJson() =>
      _$ApiResponsePageResultCustomerDetailToJson(this);

  @JsonKey(name: 'data')
  final PageResultCustomerDetail? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponsePageResultCustomerDetailFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponsePageResultCustomerDetail &&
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

extension $ApiResponsePageResultCustomerDetailExtension
    on ApiResponsePageResultCustomerDetail {
  ApiResponsePageResultCustomerDetail copyWith({
    PageResultCustomerDetail? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponsePageResultCustomerDetail(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponsePageResultCustomerDetail copyWithWrapped({
    Wrapped<PageResultCustomerDetail?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponsePageResultCustomerDetail(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponsePageResultCustomerLiaison {
  const ApiResponsePageResultCustomerLiaison({
    this.data,
    this.error,
    this.success,
  });

  factory ApiResponsePageResultCustomerLiaison.fromJson(
    Map<String, dynamic> json,
  ) => _$ApiResponsePageResultCustomerLiaisonFromJson(json);

  static const toJsonFactory = _$ApiResponsePageResultCustomerLiaisonToJson;
  Map<String, dynamic> toJson() =>
      _$ApiResponsePageResultCustomerLiaisonToJson(this);

  @JsonKey(name: 'data')
  final PageResultCustomerLiaison? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponsePageResultCustomerLiaisonFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponsePageResultCustomerLiaison &&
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

extension $ApiResponsePageResultCustomerLiaisonExtension
    on ApiResponsePageResultCustomerLiaison {
  ApiResponsePageResultCustomerLiaison copyWith({
    PageResultCustomerLiaison? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponsePageResultCustomerLiaison(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponsePageResultCustomerLiaison copyWithWrapped({
    Wrapped<PageResultCustomerLiaison?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponsePageResultCustomerLiaison(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponsePageResultCustomerSummary {
  const ApiResponsePageResultCustomerSummary({
    this.data,
    this.error,
    this.success,
  });

  factory ApiResponsePageResultCustomerSummary.fromJson(
    Map<String, dynamic> json,
  ) => _$ApiResponsePageResultCustomerSummaryFromJson(json);

  static const toJsonFactory = _$ApiResponsePageResultCustomerSummaryToJson;
  Map<String, dynamic> toJson() =>
      _$ApiResponsePageResultCustomerSummaryToJson(this);

  @JsonKey(name: 'data')
  final PageResultCustomerSummary? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponsePageResultCustomerSummaryFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponsePageResultCustomerSummary &&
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

extension $ApiResponsePageResultCustomerSummaryExtension
    on ApiResponsePageResultCustomerSummary {
  ApiResponsePageResultCustomerSummary copyWith({
    PageResultCustomerSummary? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponsePageResultCustomerSummary(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponsePageResultCustomerSummary copyWithWrapped({
    Wrapped<PageResultCustomerSummary?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponsePageResultCustomerSummary(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponsePageResultCustomerUserGrantView {
  const ApiResponsePageResultCustomerUserGrantView({
    this.data,
    this.error,
    this.success,
  });

  factory ApiResponsePageResultCustomerUserGrantView.fromJson(
    Map<String, dynamic> json,
  ) => _$ApiResponsePageResultCustomerUserGrantViewFromJson(json);

  static const toJsonFactory =
      _$ApiResponsePageResultCustomerUserGrantViewToJson;
  Map<String, dynamic> toJson() =>
      _$ApiResponsePageResultCustomerUserGrantViewToJson(this);

  @JsonKey(name: 'data')
  final PageResultCustomerUserGrantView? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory =
      _$ApiResponsePageResultCustomerUserGrantViewFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponsePageResultCustomerUserGrantView &&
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

extension $ApiResponsePageResultCustomerUserGrantViewExtension
    on ApiResponsePageResultCustomerUserGrantView {
  ApiResponsePageResultCustomerUserGrantView copyWith({
    PageResultCustomerUserGrantView? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponsePageResultCustomerUserGrantView(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponsePageResultCustomerUserGrantView copyWithWrapped({
    Wrapped<PageResultCustomerUserGrantView?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponsePageResultCustomerUserGrantView(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponsePageResultDepartmentListSummary {
  const ApiResponsePageResultDepartmentListSummary({
    this.data,
    this.error,
    this.success,
  });

  factory ApiResponsePageResultDepartmentListSummary.fromJson(
    Map<String, dynamic> json,
  ) => _$ApiResponsePageResultDepartmentListSummaryFromJson(json);

  static const toJsonFactory =
      _$ApiResponsePageResultDepartmentListSummaryToJson;
  Map<String, dynamic> toJson() =>
      _$ApiResponsePageResultDepartmentListSummaryToJson(this);

  @JsonKey(name: 'data')
  final PageResultDepartmentListSummary? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory =
      _$ApiResponsePageResultDepartmentListSummaryFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponsePageResultDepartmentListSummary &&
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

extension $ApiResponsePageResultDepartmentListSummaryExtension
    on ApiResponsePageResultDepartmentListSummary {
  ApiResponsePageResultDepartmentListSummary copyWith({
    PageResultDepartmentListSummary? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponsePageResultDepartmentListSummary(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponsePageResultDepartmentListSummary copyWithWrapped({
    Wrapped<PageResultDepartmentListSummary?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponsePageResultDepartmentListSummary(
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
class ApiResponsePageResultJournalScopeView {
  const ApiResponsePageResultJournalScopeView({
    this.data,
    this.error,
    this.success,
  });

  factory ApiResponsePageResultJournalScopeView.fromJson(
    Map<String, dynamic> json,
  ) => _$ApiResponsePageResultJournalScopeViewFromJson(json);

  static const toJsonFactory = _$ApiResponsePageResultJournalScopeViewToJson;
  Map<String, dynamic> toJson() =>
      _$ApiResponsePageResultJournalScopeViewToJson(this);

  @JsonKey(name: 'data')
  final PageResultJournalScopeView? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory =
      _$ApiResponsePageResultJournalScopeViewFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponsePageResultJournalScopeView &&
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

extension $ApiResponsePageResultJournalScopeViewExtension
    on ApiResponsePageResultJournalScopeView {
  ApiResponsePageResultJournalScopeView copyWith({
    PageResultJournalScopeView? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponsePageResultJournalScopeView(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponsePageResultJournalScopeView copyWithWrapped({
    Wrapped<PageResultJournalScopeView?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponsePageResultJournalScopeView(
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
class ApiResponsePageResultNotificationSummary {
  const ApiResponsePageResultNotificationSummary({
    this.data,
    this.error,
    this.success,
  });

  factory ApiResponsePageResultNotificationSummary.fromJson(
    Map<String, dynamic> json,
  ) => _$ApiResponsePageResultNotificationSummaryFromJson(json);

  static const toJsonFactory = _$ApiResponsePageResultNotificationSummaryToJson;
  Map<String, dynamic> toJson() =>
      _$ApiResponsePageResultNotificationSummaryToJson(this);

  @JsonKey(name: 'data')
  final PageResultNotificationSummary? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory =
      _$ApiResponsePageResultNotificationSummaryFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponsePageResultNotificationSummary &&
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

extension $ApiResponsePageResultNotificationSummaryExtension
    on ApiResponsePageResultNotificationSummary {
  ApiResponsePageResultNotificationSummary copyWith({
    PageResultNotificationSummary? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponsePageResultNotificationSummary(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponsePageResultNotificationSummary copyWithWrapped({
    Wrapped<PageResultNotificationSummary?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponsePageResultNotificationSummary(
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
class ApiResponsePageResultTagView {
  const ApiResponsePageResultTagView({this.data, this.error, this.success});

  factory ApiResponsePageResultTagView.fromJson(Map<String, dynamic> json) =>
      _$ApiResponsePageResultTagViewFromJson(json);

  static const toJsonFactory = _$ApiResponsePageResultTagViewToJson;
  Map<String, dynamic> toJson() => _$ApiResponsePageResultTagViewToJson(this);

  @JsonKey(name: 'data')
  final PageResultTagView? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponsePageResultTagViewFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponsePageResultTagView &&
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

extension $ApiResponsePageResultTagViewExtension
    on ApiResponsePageResultTagView {
  ApiResponsePageResultTagView copyWith({
    PageResultTagView? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponsePageResultTagView(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponsePageResultTagView copyWithWrapped({
    Wrapped<PageResultTagView?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponsePageResultTagView(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponsePageResultTaskHistoryTask {
  const ApiResponsePageResultTaskHistoryTask({
    this.data,
    this.error,
    this.success,
  });

  factory ApiResponsePageResultTaskHistoryTask.fromJson(
    Map<String, dynamic> json,
  ) => _$ApiResponsePageResultTaskHistoryTaskFromJson(json);

  static const toJsonFactory = _$ApiResponsePageResultTaskHistoryTaskToJson;
  Map<String, dynamic> toJson() =>
      _$ApiResponsePageResultTaskHistoryTaskToJson(this);

  @JsonKey(name: 'data')
  final PageResultTaskHistoryTask? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponsePageResultTaskHistoryTaskFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponsePageResultTaskHistoryTask &&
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

extension $ApiResponsePageResultTaskHistoryTaskExtension
    on ApiResponsePageResultTaskHistoryTask {
  ApiResponsePageResultTaskHistoryTask copyWith({
    PageResultTaskHistoryTask? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponsePageResultTaskHistoryTask(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponsePageResultTaskHistoryTask copyWithWrapped({
    Wrapped<PageResultTaskHistoryTask?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponsePageResultTaskHistoryTask(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponsePageResultTaskHistoryVersion {
  const ApiResponsePageResultTaskHistoryVersion({
    this.data,
    this.error,
    this.success,
  });

  factory ApiResponsePageResultTaskHistoryVersion.fromJson(
    Map<String, dynamic> json,
  ) => _$ApiResponsePageResultTaskHistoryVersionFromJson(json);

  static const toJsonFactory = _$ApiResponsePageResultTaskHistoryVersionToJson;
  Map<String, dynamic> toJson() =>
      _$ApiResponsePageResultTaskHistoryVersionToJson(this);

  @JsonKey(name: 'data')
  final PageResultTaskHistoryVersion? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory =
      _$ApiResponsePageResultTaskHistoryVersionFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponsePageResultTaskHistoryVersion &&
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

extension $ApiResponsePageResultTaskHistoryVersionExtension
    on ApiResponsePageResultTaskHistoryVersion {
  ApiResponsePageResultTaskHistoryVersion copyWith({
    PageResultTaskHistoryVersion? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponsePageResultTaskHistoryVersion(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponsePageResultTaskHistoryVersion copyWithWrapped({
    Wrapped<PageResultTaskHistoryVersion?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponsePageResultTaskHistoryVersion(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponsePageResultTaskSummaryResponse {
  const ApiResponsePageResultTaskSummaryResponse({
    this.data,
    this.error,
    this.success,
  });

  factory ApiResponsePageResultTaskSummaryResponse.fromJson(
    Map<String, dynamic> json,
  ) => _$ApiResponsePageResultTaskSummaryResponseFromJson(json);

  static const toJsonFactory = _$ApiResponsePageResultTaskSummaryResponseToJson;
  Map<String, dynamic> toJson() =>
      _$ApiResponsePageResultTaskSummaryResponseToJson(this);

  @JsonKey(name: 'data')
  final PageResultTaskSummaryResponse? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory =
      _$ApiResponsePageResultTaskSummaryResponseFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponsePageResultTaskSummaryResponse &&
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

extension $ApiResponsePageResultTaskSummaryResponseExtension
    on ApiResponsePageResultTaskSummaryResponse {
  ApiResponsePageResultTaskSummaryResponse copyWith({
    PageResultTaskSummaryResponse? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponsePageResultTaskSummaryResponse(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponsePageResultTaskSummaryResponse copyWithWrapped({
    Wrapped<PageResultTaskSummaryResponse?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponsePageResultTaskSummaryResponse(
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
class ApiResponsePersonCalendarOverview {
  const ApiResponsePersonCalendarOverview({
    this.data,
    this.error,
    this.success,
  });

  factory ApiResponsePersonCalendarOverview.fromJson(
    Map<String, dynamic> json,
  ) => _$ApiResponsePersonCalendarOverviewFromJson(json);

  static const toJsonFactory = _$ApiResponsePersonCalendarOverviewToJson;
  Map<String, dynamic> toJson() =>
      _$ApiResponsePersonCalendarOverviewToJson(this);

  @JsonKey(name: 'data')
  final PersonCalendarOverview? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponsePersonCalendarOverviewFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponsePersonCalendarOverview &&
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

extension $ApiResponsePersonCalendarOverviewExtension
    on ApiResponsePersonCalendarOverview {
  ApiResponsePersonCalendarOverview copyWith({
    PersonCalendarOverview? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponsePersonCalendarOverview(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponsePersonCalendarOverview copyWithWrapped({
    Wrapped<PersonCalendarOverview?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponsePersonCalendarOverview(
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
class ApiResponseSessionInfo {
  const ApiResponseSessionInfo({this.data, this.error, this.success});

  factory ApiResponseSessionInfo.fromJson(Map<String, dynamic> json) =>
      _$ApiResponseSessionInfoFromJson(json);

  static const toJsonFactory = _$ApiResponseSessionInfoToJson;
  Map<String, dynamic> toJson() => _$ApiResponseSessionInfoToJson(this);

  @JsonKey(name: 'data')
  final SessionInfo? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponseSessionInfoFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseSessionInfo &&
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

extension $ApiResponseSessionInfoExtension on ApiResponseSessionInfo {
  ApiResponseSessionInfo copyWith({
    SessionInfo? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponseSessionInfo(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseSessionInfo copyWithWrapped({
    Wrapped<SessionInfo?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponseSessionInfo(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponseSetupStatus {
  const ApiResponseSetupStatus({this.data, this.error, this.success});

  factory ApiResponseSetupStatus.fromJson(Map<String, dynamic> json) =>
      _$ApiResponseSetupStatusFromJson(json);

  static const toJsonFactory = _$ApiResponseSetupStatusToJson;
  Map<String, dynamic> toJson() => _$ApiResponseSetupStatusToJson(this);

  @JsonKey(name: 'data')
  final SetupStatus? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponseSetupStatusFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseSetupStatus &&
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

extension $ApiResponseSetupStatusExtension on ApiResponseSetupStatus {
  ApiResponseSetupStatus copyWith({
    SetupStatus? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponseSetupStatus(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseSetupStatus copyWithWrapped({
    Wrapped<SetupStatus?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponseSetupStatus(
      data: (data != null ? data.value : this.data),
      error: (error != null ? error.value : this.error),
      success: (success != null ? success.value : this.success),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiResponseTagView {
  const ApiResponseTagView({this.data, this.error, this.success});

  factory ApiResponseTagView.fromJson(Map<String, dynamic> json) =>
      _$ApiResponseTagViewFromJson(json);

  static const toJsonFactory = _$ApiResponseTagViewToJson;
  Map<String, dynamic> toJson() => _$ApiResponseTagViewToJson(this);

  @JsonKey(name: 'data')
  final TagView? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponseTagViewFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseTagView &&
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

extension $ApiResponseTagViewExtension on ApiResponseTagView {
  ApiResponseTagView copyWith({TagView? data, ApiError? error, bool? success}) {
    return ApiResponseTagView(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseTagView copyWithWrapped({
    Wrapped<TagView?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponseTagView(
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
class ApiResponseTaskHistoryDetail {
  const ApiResponseTaskHistoryDetail({this.data, this.error, this.success});

  factory ApiResponseTaskHistoryDetail.fromJson(Map<String, dynamic> json) =>
      _$ApiResponseTaskHistoryDetailFromJson(json);

  static const toJsonFactory = _$ApiResponseTaskHistoryDetailToJson;
  Map<String, dynamic> toJson() => _$ApiResponseTaskHistoryDetailToJson(this);

  @JsonKey(name: 'data')
  final TaskHistoryDetail? data;
  @JsonKey(name: 'error')
  final ApiError? error;
  @JsonKey(name: 'success')
  final bool? success;
  static const fromJsonFactory = _$ApiResponseTaskHistoryDetailFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiResponseTaskHistoryDetail &&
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

extension $ApiResponseTaskHistoryDetailExtension
    on ApiResponseTaskHistoryDetail {
  ApiResponseTaskHistoryDetail copyWith({
    TaskHistoryDetail? data,
    ApiError? error,
    bool? success,
  }) {
    return ApiResponseTaskHistoryDetail(
      data: data ?? this.data,
      error: error ?? this.error,
      success: success ?? this.success,
    );
  }

  ApiResponseTaskHistoryDetail copyWithWrapped({
    Wrapped<TaskHistoryDetail?>? data,
    Wrapped<ApiError?>? error,
    Wrapped<bool?>? success,
  }) {
    return ApiResponseTaskHistoryDetail(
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
class AuditDayStat {
  const AuditDayStat({
    this.date,
    this.failed,
    this.future,
    this.success,
    this.total,
  });

  factory AuditDayStat.fromJson(Map<String, dynamic> json) =>
      _$AuditDayStatFromJson(json);

  static const toJsonFactory = _$AuditDayStatToJson;
  Map<String, dynamic> toJson() => _$AuditDayStatToJson(this);

  @JsonKey(name: 'date', toJson: _dateToJson)
  final DateTime? date;
  @JsonKey(name: 'failed')
  final int? failed;
  @JsonKey(name: 'future')
  final bool? future;
  @JsonKey(name: 'success')
  final int? success;
  @JsonKey(name: 'total')
  final int? total;
  static const fromJsonFactory = _$AuditDayStatFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is AuditDayStat &&
            (identical(other.date, date) ||
                const DeepCollectionEquality().equals(other.date, date)) &&
            (identical(other.failed, failed) ||
                const DeepCollectionEquality().equals(other.failed, failed)) &&
            (identical(other.future, future) ||
                const DeepCollectionEquality().equals(other.future, future)) &&
            (identical(other.success, success) ||
                const DeepCollectionEquality().equals(
                  other.success,
                  success,
                )) &&
            (identical(other.total, total) ||
                const DeepCollectionEquality().equals(other.total, total)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(date) ^
      const DeepCollectionEquality().hash(failed) ^
      const DeepCollectionEquality().hash(future) ^
      const DeepCollectionEquality().hash(success) ^
      const DeepCollectionEquality().hash(total) ^
      runtimeType.hashCode;
}

extension $AuditDayStatExtension on AuditDayStat {
  AuditDayStat copyWith({
    DateTime? date,
    int? failed,
    bool? future,
    int? success,
    int? total,
  }) {
    return AuditDayStat(
      date: date ?? this.date,
      failed: failed ?? this.failed,
      future: future ?? this.future,
      success: success ?? this.success,
      total: total ?? this.total,
    );
  }

  AuditDayStat copyWithWrapped({
    Wrapped<DateTime?>? date,
    Wrapped<int?>? failed,
    Wrapped<bool?>? future,
    Wrapped<int?>? success,
    Wrapped<int?>? total,
  }) {
    return AuditDayStat(
      date: (date != null ? date.value : this.date),
      failed: (failed != null ? failed.value : this.failed),
      future: (future != null ? future.value : this.future),
      success: (success != null ? success.value : this.success),
      total: (total != null ? total.value : this.total),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class AuditLogItem {
  const AuditLogItem({
    this.action,
    this.actorName,
    this.actorPosition,
    this.actorUserId,
    this.afterJson,
    this.afterTruncated,
    this.beforeJson,
    this.beforeTruncated,
    this.errorCode,
    this.errorReason,
    this.id,
    this.occurredAt,
    this.relatedId,
    this.relatedType,
    this.success,
    this.targetId,
    this.targetType,
  });

  factory AuditLogItem.fromJson(Map<String, dynamic> json) =>
      _$AuditLogItemFromJson(json);

  static const toJsonFactory = _$AuditLogItemToJson;
  Map<String, dynamic> toJson() => _$AuditLogItemToJson(this);

  @JsonKey(
    name: 'action',
    toJson: auditLogItemActionNullableToJson,
    fromJson: auditLogItemActionNullableFromJson,
  )
  final enums.AuditLogItemAction? action;
  @JsonKey(name: 'actorName')
  final String? actorName;
  @JsonKey(name: 'actorPosition')
  final String? actorPosition;
  @JsonKey(name: 'actorUserId')
  final int? actorUserId;
  @JsonKey(name: 'afterJson')
  final Map<String, dynamic>? afterJson;
  @JsonKey(name: 'afterTruncated')
  final bool? afterTruncated;
  @JsonKey(name: 'beforeJson')
  final Map<String, dynamic>? beforeJson;
  @JsonKey(name: 'beforeTruncated')
  final bool? beforeTruncated;
  @JsonKey(name: 'errorCode')
  final String? errorCode;
  @JsonKey(name: 'errorReason')
  final String? errorReason;
  @JsonKey(name: 'id')
  final int? id;
  @JsonKey(name: 'occurredAt')
  final DateTime? occurredAt;
  @JsonKey(name: 'relatedId')
  final int? relatedId;
  @JsonKey(
    name: 'relatedType',
    toJson: auditLogItemRelatedTypeNullableToJson,
    fromJson: auditLogItemRelatedTypeNullableFromJson,
  )
  final enums.AuditLogItemRelatedType? relatedType;
  @JsonKey(name: 'success')
  final bool? success;
  @JsonKey(name: 'targetId')
  final int? targetId;
  @JsonKey(
    name: 'targetType',
    toJson: auditLogItemTargetTypeNullableToJson,
    fromJson: auditLogItemTargetTypeNullableFromJson,
  )
  final enums.AuditLogItemTargetType? targetType;
  static const fromJsonFactory = _$AuditLogItemFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is AuditLogItem &&
            (identical(other.action, action) ||
                const DeepCollectionEquality().equals(other.action, action)) &&
            (identical(other.actorName, actorName) ||
                const DeepCollectionEquality().equals(
                  other.actorName,
                  actorName,
                )) &&
            (identical(other.actorPosition, actorPosition) ||
                const DeepCollectionEquality().equals(
                  other.actorPosition,
                  actorPosition,
                )) &&
            (identical(other.actorUserId, actorUserId) ||
                const DeepCollectionEquality().equals(
                  other.actorUserId,
                  actorUserId,
                )) &&
            (identical(other.afterJson, afterJson) ||
                const DeepCollectionEquality().equals(
                  other.afterJson,
                  afterJson,
                )) &&
            (identical(other.afterTruncated, afterTruncated) ||
                const DeepCollectionEquality().equals(
                  other.afterTruncated,
                  afterTruncated,
                )) &&
            (identical(other.beforeJson, beforeJson) ||
                const DeepCollectionEquality().equals(
                  other.beforeJson,
                  beforeJson,
                )) &&
            (identical(other.beforeTruncated, beforeTruncated) ||
                const DeepCollectionEquality().equals(
                  other.beforeTruncated,
                  beforeTruncated,
                )) &&
            (identical(other.errorCode, errorCode) ||
                const DeepCollectionEquality().equals(
                  other.errorCode,
                  errorCode,
                )) &&
            (identical(other.errorReason, errorReason) ||
                const DeepCollectionEquality().equals(
                  other.errorReason,
                  errorReason,
                )) &&
            (identical(other.id, id) ||
                const DeepCollectionEquality().equals(other.id, id)) &&
            (identical(other.occurredAt, occurredAt) ||
                const DeepCollectionEquality().equals(
                  other.occurredAt,
                  occurredAt,
                )) &&
            (identical(other.relatedId, relatedId) ||
                const DeepCollectionEquality().equals(
                  other.relatedId,
                  relatedId,
                )) &&
            (identical(other.relatedType, relatedType) ||
                const DeepCollectionEquality().equals(
                  other.relatedType,
                  relatedType,
                )) &&
            (identical(other.success, success) ||
                const DeepCollectionEquality().equals(
                  other.success,
                  success,
                )) &&
            (identical(other.targetId, targetId) ||
                const DeepCollectionEquality().equals(
                  other.targetId,
                  targetId,
                )) &&
            (identical(other.targetType, targetType) ||
                const DeepCollectionEquality().equals(
                  other.targetType,
                  targetType,
                )));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(action) ^
      const DeepCollectionEquality().hash(actorName) ^
      const DeepCollectionEquality().hash(actorPosition) ^
      const DeepCollectionEquality().hash(actorUserId) ^
      const DeepCollectionEquality().hash(afterJson) ^
      const DeepCollectionEquality().hash(afterTruncated) ^
      const DeepCollectionEquality().hash(beforeJson) ^
      const DeepCollectionEquality().hash(beforeTruncated) ^
      const DeepCollectionEquality().hash(errorCode) ^
      const DeepCollectionEquality().hash(errorReason) ^
      const DeepCollectionEquality().hash(id) ^
      const DeepCollectionEquality().hash(occurredAt) ^
      const DeepCollectionEquality().hash(relatedId) ^
      const DeepCollectionEquality().hash(relatedType) ^
      const DeepCollectionEquality().hash(success) ^
      const DeepCollectionEquality().hash(targetId) ^
      const DeepCollectionEquality().hash(targetType) ^
      runtimeType.hashCode;
}

extension $AuditLogItemExtension on AuditLogItem {
  AuditLogItem copyWith({
    enums.AuditLogItemAction? action,
    String? actorName,
    String? actorPosition,
    int? actorUserId,
    Map<String, dynamic>? afterJson,
    bool? afterTruncated,
    Map<String, dynamic>? beforeJson,
    bool? beforeTruncated,
    String? errorCode,
    String? errorReason,
    int? id,
    DateTime? occurredAt,
    int? relatedId,
    enums.AuditLogItemRelatedType? relatedType,
    bool? success,
    int? targetId,
    enums.AuditLogItemTargetType? targetType,
  }) {
    return AuditLogItem(
      action: action ?? this.action,
      actorName: actorName ?? this.actorName,
      actorPosition: actorPosition ?? this.actorPosition,
      actorUserId: actorUserId ?? this.actorUserId,
      afterJson: afterJson ?? this.afterJson,
      afterTruncated: afterTruncated ?? this.afterTruncated,
      beforeJson: beforeJson ?? this.beforeJson,
      beforeTruncated: beforeTruncated ?? this.beforeTruncated,
      errorCode: errorCode ?? this.errorCode,
      errorReason: errorReason ?? this.errorReason,
      id: id ?? this.id,
      occurredAt: occurredAt ?? this.occurredAt,
      relatedId: relatedId ?? this.relatedId,
      relatedType: relatedType ?? this.relatedType,
      success: success ?? this.success,
      targetId: targetId ?? this.targetId,
      targetType: targetType ?? this.targetType,
    );
  }

  AuditLogItem copyWithWrapped({
    Wrapped<enums.AuditLogItemAction?>? action,
    Wrapped<String?>? actorName,
    Wrapped<String?>? actorPosition,
    Wrapped<int?>? actorUserId,
    Wrapped<Map<String, dynamic>?>? afterJson,
    Wrapped<bool?>? afterTruncated,
    Wrapped<Map<String, dynamic>?>? beforeJson,
    Wrapped<bool?>? beforeTruncated,
    Wrapped<String?>? errorCode,
    Wrapped<String?>? errorReason,
    Wrapped<int?>? id,
    Wrapped<DateTime?>? occurredAt,
    Wrapped<int?>? relatedId,
    Wrapped<enums.AuditLogItemRelatedType?>? relatedType,
    Wrapped<bool?>? success,
    Wrapped<int?>? targetId,
    Wrapped<enums.AuditLogItemTargetType?>? targetType,
  }) {
    return AuditLogItem(
      action: (action != null ? action.value : this.action),
      actorName: (actorName != null ? actorName.value : this.actorName),
      actorPosition: (actorPosition != null
          ? actorPosition.value
          : this.actorPosition),
      actorUserId: (actorUserId != null ? actorUserId.value : this.actorUserId),
      afterJson: (afterJson != null ? afterJson.value : this.afterJson),
      afterTruncated: (afterTruncated != null
          ? afterTruncated.value
          : this.afterTruncated),
      beforeJson: (beforeJson != null ? beforeJson.value : this.beforeJson),
      beforeTruncated: (beforeTruncated != null
          ? beforeTruncated.value
          : this.beforeTruncated),
      errorCode: (errorCode != null ? errorCode.value : this.errorCode),
      errorReason: (errorReason != null ? errorReason.value : this.errorReason),
      id: (id != null ? id.value : this.id),
      occurredAt: (occurredAt != null ? occurredAt.value : this.occurredAt),
      relatedId: (relatedId != null ? relatedId.value : this.relatedId),
      relatedType: (relatedType != null ? relatedType.value : this.relatedType),
      success: (success != null ? success.value : this.success),
      targetId: (targetId != null ? targetId.value : this.targetId),
      targetType: (targetType != null ? targetType.value : this.targetType),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class AuditStatsResponse {
  const AuditStatsResponse({
    this.asOf,
    this.days,
    this.failed,
    this.succeeded,
    this.total,
    this.windowEnd,
    this.windowStart,
  });

  factory AuditStatsResponse.fromJson(Map<String, dynamic> json) =>
      _$AuditStatsResponseFromJson(json);

  static const toJsonFactory = _$AuditStatsResponseToJson;
  Map<String, dynamic> toJson() => _$AuditStatsResponseToJson(this);

  @JsonKey(name: 'asOf', toJson: _dateToJson)
  final DateTime? asOf;
  @JsonKey(name: 'days', defaultValue: <AuditDayStat>[])
  final List<AuditDayStat>? days;
  @JsonKey(name: 'failed')
  final int? failed;
  @JsonKey(name: 'succeeded')
  final int? succeeded;
  @JsonKey(name: 'total')
  final int? total;
  @JsonKey(name: 'windowEnd', toJson: _dateToJson)
  final DateTime? windowEnd;
  @JsonKey(name: 'windowStart', toJson: _dateToJson)
  final DateTime? windowStart;
  static const fromJsonFactory = _$AuditStatsResponseFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is AuditStatsResponse &&
            (identical(other.asOf, asOf) ||
                const DeepCollectionEquality().equals(other.asOf, asOf)) &&
            (identical(other.days, days) ||
                const DeepCollectionEquality().equals(other.days, days)) &&
            (identical(other.failed, failed) ||
                const DeepCollectionEquality().equals(other.failed, failed)) &&
            (identical(other.succeeded, succeeded) ||
                const DeepCollectionEquality().equals(
                  other.succeeded,
                  succeeded,
                )) &&
            (identical(other.total, total) ||
                const DeepCollectionEquality().equals(other.total, total)) &&
            (identical(other.windowEnd, windowEnd) ||
                const DeepCollectionEquality().equals(
                  other.windowEnd,
                  windowEnd,
                )) &&
            (identical(other.windowStart, windowStart) ||
                const DeepCollectionEquality().equals(
                  other.windowStart,
                  windowStart,
                )));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(asOf) ^
      const DeepCollectionEquality().hash(days) ^
      const DeepCollectionEquality().hash(failed) ^
      const DeepCollectionEquality().hash(succeeded) ^
      const DeepCollectionEquality().hash(total) ^
      const DeepCollectionEquality().hash(windowEnd) ^
      const DeepCollectionEquality().hash(windowStart) ^
      runtimeType.hashCode;
}

extension $AuditStatsResponseExtension on AuditStatsResponse {
  AuditStatsResponse copyWith({
    DateTime? asOf,
    List<AuditDayStat>? days,
    int? failed,
    int? succeeded,
    int? total,
    DateTime? windowEnd,
    DateTime? windowStart,
  }) {
    return AuditStatsResponse(
      asOf: asOf ?? this.asOf,
      days: days ?? this.days,
      failed: failed ?? this.failed,
      succeeded: succeeded ?? this.succeeded,
      total: total ?? this.total,
      windowEnd: windowEnd ?? this.windowEnd,
      windowStart: windowStart ?? this.windowStart,
    );
  }

  AuditStatsResponse copyWithWrapped({
    Wrapped<DateTime?>? asOf,
    Wrapped<List<AuditDayStat>?>? days,
    Wrapped<int?>? failed,
    Wrapped<int?>? succeeded,
    Wrapped<int?>? total,
    Wrapped<DateTime?>? windowEnd,
    Wrapped<DateTime?>? windowStart,
  }) {
    return AuditStatsResponse(
      asOf: (asOf != null ? asOf.value : this.asOf),
      days: (days != null ? days.value : this.days),
      failed: (failed != null ? failed.value : this.failed),
      succeeded: (succeeded != null ? succeeded.value : this.succeeded),
      total: (total != null ? total.value : this.total),
      windowEnd: (windowEnd != null ? windowEnd.value : this.windowEnd),
      windowStart: (windowStart != null ? windowStart.value : this.windowStart),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class AuthMetricsResponse {
  const AuthMetricsResponse({
    this.counts,
    this.droppedSinceStartup,
    this.from,
    this.oldestRetainedAt,
    this.sampledEvents,
    this.to,
    this.truncated,
  });

  factory AuthMetricsResponse.fromJson(Map<String, dynamic> json) =>
      _$AuthMetricsResponseFromJson(json);

  static const toJsonFactory = _$AuthMetricsResponseToJson;
  Map<String, dynamic> toJson() => _$AuthMetricsResponseToJson(this);

  @JsonKey(name: 'counts')
  final Map<String, dynamic>? counts;
  @JsonKey(name: 'droppedSinceStartup')
  final int? droppedSinceStartup;
  @JsonKey(name: 'from')
  final DateTime? from;
  @JsonKey(name: 'oldestRetainedAt')
  final DateTime? oldestRetainedAt;
  @JsonKey(name: 'sampledEvents')
  final int? sampledEvents;
  @JsonKey(name: 'to')
  final DateTime? to;
  @JsonKey(name: 'truncated')
  final bool? truncated;
  static const fromJsonFactory = _$AuthMetricsResponseFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is AuthMetricsResponse &&
            (identical(other.counts, counts) ||
                const DeepCollectionEquality().equals(other.counts, counts)) &&
            (identical(other.droppedSinceStartup, droppedSinceStartup) ||
                const DeepCollectionEquality().equals(
                  other.droppedSinceStartup,
                  droppedSinceStartup,
                )) &&
            (identical(other.from, from) ||
                const DeepCollectionEquality().equals(other.from, from)) &&
            (identical(other.oldestRetainedAt, oldestRetainedAt) ||
                const DeepCollectionEquality().equals(
                  other.oldestRetainedAt,
                  oldestRetainedAt,
                )) &&
            (identical(other.sampledEvents, sampledEvents) ||
                const DeepCollectionEquality().equals(
                  other.sampledEvents,
                  sampledEvents,
                )) &&
            (identical(other.to, to) ||
                const DeepCollectionEquality().equals(other.to, to)) &&
            (identical(other.truncated, truncated) ||
                const DeepCollectionEquality().equals(
                  other.truncated,
                  truncated,
                )));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(counts) ^
      const DeepCollectionEquality().hash(droppedSinceStartup) ^
      const DeepCollectionEquality().hash(from) ^
      const DeepCollectionEquality().hash(oldestRetainedAt) ^
      const DeepCollectionEquality().hash(sampledEvents) ^
      const DeepCollectionEquality().hash(to) ^
      const DeepCollectionEquality().hash(truncated) ^
      runtimeType.hashCode;
}

extension $AuthMetricsResponseExtension on AuthMetricsResponse {
  AuthMetricsResponse copyWith({
    Map<String, dynamic>? counts,
    int? droppedSinceStartup,
    DateTime? from,
    DateTime? oldestRetainedAt,
    int? sampledEvents,
    DateTime? to,
    bool? truncated,
  }) {
    return AuthMetricsResponse(
      counts: counts ?? this.counts,
      droppedSinceStartup: droppedSinceStartup ?? this.droppedSinceStartup,
      from: from ?? this.from,
      oldestRetainedAt: oldestRetainedAt ?? this.oldestRetainedAt,
      sampledEvents: sampledEvents ?? this.sampledEvents,
      to: to ?? this.to,
      truncated: truncated ?? this.truncated,
    );
  }

  AuthMetricsResponse copyWithWrapped({
    Wrapped<Map<String, dynamic>?>? counts,
    Wrapped<int?>? droppedSinceStartup,
    Wrapped<DateTime?>? from,
    Wrapped<DateTime?>? oldestRetainedAt,
    Wrapped<int?>? sampledEvents,
    Wrapped<DateTime?>? to,
    Wrapped<bool?>? truncated,
  }) {
    return AuthMetricsResponse(
      counts: (counts != null ? counts.value : this.counts),
      droppedSinceStartup: (droppedSinceStartup != null
          ? droppedSinceStartup.value
          : this.droppedSinceStartup),
      from: (from != null ? from.value : this.from),
      oldestRetainedAt: (oldestRetainedAt != null
          ? oldestRetainedAt.value
          : this.oldestRetainedAt),
      sampledEvents: (sampledEvents != null
          ? sampledEvents.value
          : this.sampledEvents),
      to: (to != null ? to.value : this.to),
      truncated: (truncated != null ? truncated.value : this.truncated),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class AuthUser {
  const AuthUser({this.position, this.realName, this.userId, this.username});

  factory AuthUser.fromJson(Map<String, dynamic> json) =>
      _$AuthUserFromJson(json);

  static const toJsonFactory = _$AuthUserToJson;
  Map<String, dynamic> toJson() => _$AuthUserToJson(this);

  @JsonKey(name: 'position')
  final String? position;
  @JsonKey(name: 'realName')
  final String? realName;
  @JsonKey(name: 'userId')
  final int? userId;
  @JsonKey(name: 'username')
  final String? username;
  static const fromJsonFactory = _$AuthUserFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is AuthUser &&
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
      const DeepCollectionEquality().hash(position) ^
      const DeepCollectionEquality().hash(realName) ^
      const DeepCollectionEquality().hash(userId) ^
      const DeepCollectionEquality().hash(username) ^
      runtimeType.hashCode;
}

extension $AuthUserExtension on AuthUser {
  AuthUser copyWith({
    String? position,
    String? realName,
    int? userId,
    String? username,
  }) {
    return AuthUser(
      position: position ?? this.position,
      realName: realName ?? this.realName,
      userId: userId ?? this.userId,
      username: username ?? this.username,
    );
  }

  AuthUser copyWithWrapped({
    Wrapped<String?>? position,
    Wrapped<String?>? realName,
    Wrapped<int?>? userId,
    Wrapped<String?>? username,
  }) {
    return AuthUser(
      position: (position != null ? position.value : this.position),
      realName: (realName != null ? realName.value : this.realName),
      userId: (userId != null ? userId.value : this.userId),
      username: (username != null ? username.value : this.username),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class AvatarUpload {
  const AvatarUpload({this.avatarUrl});

  factory AvatarUpload.fromJson(Map<String, dynamic> json) =>
      _$AvatarUploadFromJson(json);

  static const toJsonFactory = _$AvatarUploadToJson;
  Map<String, dynamic> toJson() => _$AvatarUploadToJson(this);

  @JsonKey(name: 'avatarUrl')
  final String? avatarUrl;
  static const fromJsonFactory = _$AvatarUploadFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is AvatarUpload &&
            (identical(other.avatarUrl, avatarUrl) ||
                const DeepCollectionEquality().equals(
                  other.avatarUrl,
                  avatarUrl,
                )));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(avatarUrl) ^ runtimeType.hashCode;
}

extension $AvatarUploadExtension on AvatarUpload {
  AvatarUpload copyWith({String? avatarUrl}) {
    return AvatarUpload(avatarUrl: avatarUrl ?? this.avatarUrl);
  }

  AvatarUpload copyWithWrapped({Wrapped<String?>? avatarUrl}) {
    return AvatarUpload(
      avatarUrl: (avatarUrl != null ? avatarUrl.value : this.avatarUrl),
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
class CommentView {
  const CommentView({
    this.authorName,
    this.comment,
    this.commentId,
    this.createdAt,
    this.creatorId,
  });

  factory CommentView.fromJson(Map<String, dynamic> json) =>
      _$CommentViewFromJson(json);

  static const toJsonFactory = _$CommentViewToJson;
  Map<String, dynamic> toJson() => _$CommentViewToJson(this);

  @JsonKey(name: 'authorName')
  final String? authorName;
  @JsonKey(name: 'comment')
  final String? comment;
  @JsonKey(name: 'commentId')
  final int? commentId;
  @JsonKey(name: 'createdAt')
  final DateTime? createdAt;
  @JsonKey(name: 'creatorId')
  final int? creatorId;
  static const fromJsonFactory = _$CommentViewFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is CommentView &&
            (identical(other.authorName, authorName) ||
                const DeepCollectionEquality().equals(
                  other.authorName,
                  authorName,
                )) &&
            (identical(other.comment, comment) ||
                const DeepCollectionEquality().equals(
                  other.comment,
                  comment,
                )) &&
            (identical(other.commentId, commentId) ||
                const DeepCollectionEquality().equals(
                  other.commentId,
                  commentId,
                )) &&
            (identical(other.createdAt, createdAt) ||
                const DeepCollectionEquality().equals(
                  other.createdAt,
                  createdAt,
                )) &&
            (identical(other.creatorId, creatorId) ||
                const DeepCollectionEquality().equals(
                  other.creatorId,
                  creatorId,
                )));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(authorName) ^
      const DeepCollectionEquality().hash(comment) ^
      const DeepCollectionEquality().hash(commentId) ^
      const DeepCollectionEquality().hash(createdAt) ^
      const DeepCollectionEquality().hash(creatorId) ^
      runtimeType.hashCode;
}

extension $CommentViewExtension on CommentView {
  CommentView copyWith({
    String? authorName,
    String? comment,
    int? commentId,
    DateTime? createdAt,
    int? creatorId,
  }) {
    return CommentView(
      authorName: authorName ?? this.authorName,
      comment: comment ?? this.comment,
      commentId: commentId ?? this.commentId,
      createdAt: createdAt ?? this.createdAt,
      creatorId: creatorId ?? this.creatorId,
    );
  }

  CommentView copyWithWrapped({
    Wrapped<String?>? authorName,
    Wrapped<String?>? comment,
    Wrapped<int?>? commentId,
    Wrapped<DateTime?>? createdAt,
    Wrapped<int?>? creatorId,
  }) {
    return CommentView(
      authorName: (authorName != null ? authorName.value : this.authorName),
      comment: (comment != null ? comment.value : this.comment),
      commentId: (commentId != null ? commentId.value : this.commentId),
      createdAt: (createdAt != null ? createdAt.value : this.createdAt),
      creatorId: (creatorId != null ? creatorId.value : this.creatorId),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class CommentWrite {
  const CommentWrite({
    required this.comment,
    this.targetId,
    required this.targetType,
  });

  factory CommentWrite.fromJson(Map<String, dynamic> json) =>
      _$CommentWriteFromJson(json);

  static const toJsonFactory = _$CommentWriteToJson;
  Map<String, dynamic> toJson() => _$CommentWriteToJson(this);

  @JsonKey(name: 'comment')
  final String comment;
  @JsonKey(name: 'targetId')
  final int? targetId;
  @JsonKey(
    name: 'targetType',
    toJson: commentWriteTargetTypeToJson,
    fromJson: commentWriteTargetTypeFromJson,
  )
  final enums.CommentWriteTargetType targetType;
  static const fromJsonFactory = _$CommentWriteFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is CommentWrite &&
            (identical(other.comment, comment) ||
                const DeepCollectionEquality().equals(
                  other.comment,
                  comment,
                )) &&
            (identical(other.targetId, targetId) ||
                const DeepCollectionEquality().equals(
                  other.targetId,
                  targetId,
                )) &&
            (identical(other.targetType, targetType) ||
                const DeepCollectionEquality().equals(
                  other.targetType,
                  targetType,
                )));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(comment) ^
      const DeepCollectionEquality().hash(targetId) ^
      const DeepCollectionEquality().hash(targetType) ^
      runtimeType.hashCode;
}

extension $CommentWriteExtension on CommentWrite {
  CommentWrite copyWith({
    String? comment,
    int? targetId,
    enums.CommentWriteTargetType? targetType,
  }) {
    return CommentWrite(
      comment: comment ?? this.comment,
      targetId: targetId ?? this.targetId,
      targetType: targetType ?? this.targetType,
    );
  }

  CommentWrite copyWithWrapped({
    Wrapped<String>? comment,
    Wrapped<int?>? targetId,
    Wrapped<enums.CommentWriteTargetType>? targetType,
  }) {
    return CommentWrite(
      comment: (comment != null ? comment.value : this.comment),
      targetId: (targetId != null ? targetId.value : this.targetId),
      targetType: (targetType != null ? targetType.value : this.targetType),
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
class Coverage {
  const Coverage({required this.endExclusive, required this.startInclusive});

  factory Coverage.fromJson(Map<String, dynamic> json) =>
      _$CoverageFromJson(json);

  static const toJsonFactory = _$CoverageToJson;
  Map<String, dynamic> toJson() => _$CoverageToJson(this);

  @JsonKey(name: 'endExclusive', toJson: _dateToJson)
  final DateTime endExclusive;
  @JsonKey(name: 'startInclusive', toJson: _dateToJson)
  final DateTime startInclusive;
  static const fromJsonFactory = _$CoverageFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is Coverage &&
            (identical(other.endExclusive, endExclusive) ||
                const DeepCollectionEquality().equals(
                  other.endExclusive,
                  endExclusive,
                )) &&
            (identical(other.startInclusive, startInclusive) ||
                const DeepCollectionEquality().equals(
                  other.startInclusive,
                  startInclusive,
                )));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(endExclusive) ^
      const DeepCollectionEquality().hash(startInclusive) ^
      runtimeType.hashCode;
}

extension $CoverageExtension on Coverage {
  Coverage copyWith({DateTime? endExclusive, DateTime? startInclusive}) {
    return Coverage(
      endExclusive: endExclusive ?? this.endExclusive,
      startInclusive: startInclusive ?? this.startInclusive,
    );
  }

  Coverage copyWithWrapped({
    Wrapped<DateTime>? endExclusive,
    Wrapped<DateTime>? startInclusive,
  }) {
    return Coverage(
      endExclusive: (endExclusive != null
          ? endExclusive.value
          : this.endExclusive),
      startInclusive: (startInclusive != null
          ? startInclusive.value
          : this.startInclusive),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class CreateDepartmentRequest {
  const CreateDepartmentRequest({required this.deptName});

  factory CreateDepartmentRequest.fromJson(Map<String, dynamic> json) =>
      _$CreateDepartmentRequestFromJson(json);

  static const toJsonFactory = _$CreateDepartmentRequestToJson;
  Map<String, dynamic> toJson() => _$CreateDepartmentRequestToJson(this);

  @JsonKey(name: 'deptName')
  final String deptName;
  static const fromJsonFactory = _$CreateDepartmentRequestFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is CreateDepartmentRequest &&
            (identical(other.deptName, deptName) ||
                const DeepCollectionEquality().equals(
                  other.deptName,
                  deptName,
                )));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(deptName) ^ runtimeType.hashCode;
}

extension $CreateDepartmentRequestExtension on CreateDepartmentRequest {
  CreateDepartmentRequest copyWith({String? deptName}) {
    return CreateDepartmentRequest(deptName: deptName ?? this.deptName);
  }

  CreateDepartmentRequest copyWithWrapped({Wrapped<String>? deptName}) {
    return CreateDepartmentRequest(
      deptName: (deptName != null ? deptName.value : this.deptName),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class CreateRequest {
  const CreateRequest({
    required this.contract,
    this.email,
    required this.idCard,
    this.mbti,
    this.phone,
    required this.realName,
    this.username,
  });

  factory CreateRequest.fromJson(Map<String, dynamic> json) =>
      _$CreateRequestFromJson(json);

  static const toJsonFactory = _$CreateRequestToJson;
  Map<String, dynamic> toJson() => _$CreateRequestToJson(this);

  @JsonKey(name: 'contract')
  final EmployeeContractCreateRequest contract;
  @JsonKey(name: 'email')
  final String? email;
  @JsonKey(name: 'idCard')
  final String idCard;
  @JsonKey(name: 'mbti')
  final String? mbti;
  @JsonKey(name: 'phone')
  final String? phone;
  @JsonKey(name: 'realName')
  final String realName;
  @JsonKey(name: 'username')
  final String? username;
  static const fromJsonFactory = _$CreateRequestFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is CreateRequest &&
            (identical(other.contract, contract) ||
                const DeepCollectionEquality().equals(
                  other.contract,
                  contract,
                )) &&
            (identical(other.email, email) ||
                const DeepCollectionEquality().equals(other.email, email)) &&
            (identical(other.idCard, idCard) ||
                const DeepCollectionEquality().equals(other.idCard, idCard)) &&
            (identical(other.mbti, mbti) ||
                const DeepCollectionEquality().equals(other.mbti, mbti)) &&
            (identical(other.phone, phone) ||
                const DeepCollectionEquality().equals(other.phone, phone)) &&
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
      const DeepCollectionEquality().hash(contract) ^
      const DeepCollectionEquality().hash(email) ^
      const DeepCollectionEquality().hash(idCard) ^
      const DeepCollectionEquality().hash(mbti) ^
      const DeepCollectionEquality().hash(phone) ^
      const DeepCollectionEquality().hash(realName) ^
      const DeepCollectionEquality().hash(username) ^
      runtimeType.hashCode;
}

extension $CreateRequestExtension on CreateRequest {
  CreateRequest copyWith({
    EmployeeContractCreateRequest? contract,
    String? email,
    String? idCard,
    String? mbti,
    String? phone,
    String? realName,
    String? username,
  }) {
    return CreateRequest(
      contract: contract ?? this.contract,
      email: email ?? this.email,
      idCard: idCard ?? this.idCard,
      mbti: mbti ?? this.mbti,
      phone: phone ?? this.phone,
      realName: realName ?? this.realName,
      username: username ?? this.username,
    );
  }

  CreateRequest copyWithWrapped({
    Wrapped<EmployeeContractCreateRequest>? contract,
    Wrapped<String?>? email,
    Wrapped<String>? idCard,
    Wrapped<String?>? mbti,
    Wrapped<String?>? phone,
    Wrapped<String>? realName,
    Wrapped<String?>? username,
  }) {
    return CreateRequest(
      contract: (contract != null ? contract.value : this.contract),
      email: (email != null ? email.value : this.email),
      idCard: (idCard != null ? idCard.value : this.idCard),
      mbti: (mbti != null ? mbti.value : this.mbti),
      phone: (phone != null ? phone.value : this.phone),
      realName: (realName != null ? realName.value : this.realName),
      username: (username != null ? username.value : this.username),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class CreateTeamRequest {
  const CreateTeamRequest({this.deptId, required this.teamName});

  factory CreateTeamRequest.fromJson(Map<String, dynamic> json) =>
      _$CreateTeamRequestFromJson(json);

  static const toJsonFactory = _$CreateTeamRequestToJson;
  Map<String, dynamic> toJson() => _$CreateTeamRequestToJson(this);

  @JsonKey(name: 'deptId')
  final int? deptId;
  @JsonKey(name: 'teamName')
  final String teamName;
  static const fromJsonFactory = _$CreateTeamRequestFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is CreateTeamRequest &&
            (identical(other.deptId, deptId) ||
                const DeepCollectionEquality().equals(other.deptId, deptId)) &&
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
      const DeepCollectionEquality().hash(teamName) ^
      runtimeType.hashCode;
}

extension $CreateTeamRequestExtension on CreateTeamRequest {
  CreateTeamRequest copyWith({int? deptId, String? teamName}) {
    return CreateTeamRequest(
      deptId: deptId ?? this.deptId,
      teamName: teamName ?? this.teamName,
    );
  }

  CreateTeamRequest copyWithWrapped({
    Wrapped<int?>? deptId,
    Wrapped<String>? teamName,
  }) {
    return CreateTeamRequest(
      deptId: (deptId != null ? deptId.value : this.deptId),
      teamName: (teamName != null ? teamName.value : this.teamName),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class CustomerContact {
  const CustomerContact({this.contactName, this.contactPhone});

  factory CustomerContact.fromJson(Map<String, dynamic> json) =>
      _$CustomerContactFromJson(json);

  static const toJsonFactory = _$CustomerContactToJson;
  Map<String, dynamic> toJson() => _$CustomerContactToJson(this);

  @JsonKey(name: 'contactName')
  final String? contactName;
  @JsonKey(name: 'contactPhone')
  final String? contactPhone;
  static const fromJsonFactory = _$CustomerContactFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is CustomerContact &&
            (identical(other.contactName, contactName) ||
                const DeepCollectionEquality().equals(
                  other.contactName,
                  contactName,
                )) &&
            (identical(other.contactPhone, contactPhone) ||
                const DeepCollectionEquality().equals(
                  other.contactPhone,
                  contactPhone,
                )));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(contactName) ^
      const DeepCollectionEquality().hash(contactPhone) ^
      runtimeType.hashCode;
}

extension $CustomerContactExtension on CustomerContact {
  CustomerContact copyWith({String? contactName, String? contactPhone}) {
    return CustomerContact(
      contactName: contactName ?? this.contactName,
      contactPhone: contactPhone ?? this.contactPhone,
    );
  }

  CustomerContact copyWithWrapped({
    Wrapped<String?>? contactName,
    Wrapped<String?>? contactPhone,
  }) {
    return CustomerContact(
      contactName: (contactName != null ? contactName.value : this.contactName),
      contactPhone: (contactPhone != null
          ? contactPhone.value
          : this.contactPhone),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class CustomerCreateRequest {
  const CustomerCreateRequest({
    this.activityParticipationCount,
    this.address,
    this.benefitsReturnedAmount,
    this.contactName,
    this.contactPhone,
    required this.customerType,
    this.membershipExpiresOn,
    required this.name,
    this.noWinCount,
    this.notes,
  });

  factory CustomerCreateRequest.fromJson(Map<String, dynamic> json) =>
      _$CustomerCreateRequestFromJson(json);

  static const toJsonFactory = _$CustomerCreateRequestToJson;
  Map<String, dynamic> toJson() => _$CustomerCreateRequestToJson(this);

  @JsonKey(name: 'activityParticipationCount')
  final int? activityParticipationCount;
  @JsonKey(name: 'address')
  final String? address;
  @JsonKey(name: 'benefitsReturnedAmount')
  final String? benefitsReturnedAmount;
  @JsonKey(name: 'contactName')
  final String? contactName;
  @JsonKey(name: 'contactPhone')
  final String? contactPhone;
  @JsonKey(
    name: 'customerType',
    toJson: customerCreateRequestCustomerTypeToJson,
    fromJson: customerCreateRequestCustomerTypeFromJson,
  )
  final enums.CustomerCreateRequestCustomerType customerType;
  @JsonKey(name: 'membershipExpiresOn', toJson: _dateToJson)
  final DateTime? membershipExpiresOn;
  @JsonKey(name: 'name')
  final String name;
  @JsonKey(name: 'noWinCount')
  final int? noWinCount;
  @JsonKey(name: 'notes')
  final String? notes;
  static const fromJsonFactory = _$CustomerCreateRequestFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is CustomerCreateRequest &&
            (identical(
                  other.activityParticipationCount,
                  activityParticipationCount,
                ) ||
                const DeepCollectionEquality().equals(
                  other.activityParticipationCount,
                  activityParticipationCount,
                )) &&
            (identical(other.address, address) ||
                const DeepCollectionEquality().equals(
                  other.address,
                  address,
                )) &&
            (identical(other.benefitsReturnedAmount, benefitsReturnedAmount) ||
                const DeepCollectionEquality().equals(
                  other.benefitsReturnedAmount,
                  benefitsReturnedAmount,
                )) &&
            (identical(other.contactName, contactName) ||
                const DeepCollectionEquality().equals(
                  other.contactName,
                  contactName,
                )) &&
            (identical(other.contactPhone, contactPhone) ||
                const DeepCollectionEquality().equals(
                  other.contactPhone,
                  contactPhone,
                )) &&
            (identical(other.customerType, customerType) ||
                const DeepCollectionEquality().equals(
                  other.customerType,
                  customerType,
                )) &&
            (identical(other.membershipExpiresOn, membershipExpiresOn) ||
                const DeepCollectionEquality().equals(
                  other.membershipExpiresOn,
                  membershipExpiresOn,
                )) &&
            (identical(other.name, name) ||
                const DeepCollectionEquality().equals(other.name, name)) &&
            (identical(other.noWinCount, noWinCount) ||
                const DeepCollectionEquality().equals(
                  other.noWinCount,
                  noWinCount,
                )) &&
            (identical(other.notes, notes) ||
                const DeepCollectionEquality().equals(other.notes, notes)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(activityParticipationCount) ^
      const DeepCollectionEquality().hash(address) ^
      const DeepCollectionEquality().hash(benefitsReturnedAmount) ^
      const DeepCollectionEquality().hash(contactName) ^
      const DeepCollectionEquality().hash(contactPhone) ^
      const DeepCollectionEquality().hash(customerType) ^
      const DeepCollectionEquality().hash(membershipExpiresOn) ^
      const DeepCollectionEquality().hash(name) ^
      const DeepCollectionEquality().hash(noWinCount) ^
      const DeepCollectionEquality().hash(notes) ^
      runtimeType.hashCode;
}

extension $CustomerCreateRequestExtension on CustomerCreateRequest {
  CustomerCreateRequest copyWith({
    int? activityParticipationCount,
    String? address,
    String? benefitsReturnedAmount,
    String? contactName,
    String? contactPhone,
    enums.CustomerCreateRequestCustomerType? customerType,
    DateTime? membershipExpiresOn,
    String? name,
    int? noWinCount,
    String? notes,
  }) {
    return CustomerCreateRequest(
      activityParticipationCount:
          activityParticipationCount ?? this.activityParticipationCount,
      address: address ?? this.address,
      benefitsReturnedAmount:
          benefitsReturnedAmount ?? this.benefitsReturnedAmount,
      contactName: contactName ?? this.contactName,
      contactPhone: contactPhone ?? this.contactPhone,
      customerType: customerType ?? this.customerType,
      membershipExpiresOn: membershipExpiresOn ?? this.membershipExpiresOn,
      name: name ?? this.name,
      noWinCount: noWinCount ?? this.noWinCount,
      notes: notes ?? this.notes,
    );
  }

  CustomerCreateRequest copyWithWrapped({
    Wrapped<int?>? activityParticipationCount,
    Wrapped<String?>? address,
    Wrapped<String?>? benefitsReturnedAmount,
    Wrapped<String?>? contactName,
    Wrapped<String?>? contactPhone,
    Wrapped<enums.CustomerCreateRequestCustomerType>? customerType,
    Wrapped<DateTime?>? membershipExpiresOn,
    Wrapped<String>? name,
    Wrapped<int?>? noWinCount,
    Wrapped<String?>? notes,
  }) {
    return CustomerCreateRequest(
      activityParticipationCount: (activityParticipationCount != null
          ? activityParticipationCount.value
          : this.activityParticipationCount),
      address: (address != null ? address.value : this.address),
      benefitsReturnedAmount: (benefitsReturnedAmount != null
          ? benefitsReturnedAmount.value
          : this.benefitsReturnedAmount),
      contactName: (contactName != null ? contactName.value : this.contactName),
      contactPhone: (contactPhone != null
          ? contactPhone.value
          : this.contactPhone),
      customerType: (customerType != null
          ? customerType.value
          : this.customerType),
      membershipExpiresOn: (membershipExpiresOn != null
          ? membershipExpiresOn.value
          : this.membershipExpiresOn),
      name: (name != null ? name.value : this.name),
      noWinCount: (noWinCount != null ? noWinCount.value : this.noWinCount),
      notes: (notes != null ? notes.value : this.notes),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class CustomerDetail {
  const CustomerDetail({
    this.activityParticipationCount,
    this.address,
    this.benefitsReturnedAmount,
    this.contact,
    required this.customerType,
    required this.id,
    this.membershipExpiresOn,
    required this.name,
    this.noWinCount,
    this.notes,
    this.sourceOrderAt,
  });

  factory CustomerDetail.fromJson(Map<String, dynamic> json) =>
      _$CustomerDetailFromJson(json);

  static const toJsonFactory = _$CustomerDetailToJson;
  Map<String, dynamic> toJson() => _$CustomerDetailToJson(this);

  @JsonKey(name: 'activityParticipationCount')
  final int? activityParticipationCount;
  @JsonKey(name: 'address')
  final String? address;
  @JsonKey(name: 'benefitsReturnedAmount')
  final String? benefitsReturnedAmount;
  @JsonKey(name: 'contact')
  final CustomerContact? contact;
  @JsonKey(
    name: 'customerType',
    toJson: customerDetailCustomerTypeToJson,
    fromJson: customerDetailCustomerTypeFromJson,
  )
  final enums.CustomerDetailCustomerType customerType;
  @JsonKey(name: 'id')
  final int id;
  @JsonKey(name: 'membershipExpiresOn', toJson: _dateToJson)
  final DateTime? membershipExpiresOn;
  @JsonKey(name: 'name')
  final String name;
  @JsonKey(name: 'noWinCount')
  final int? noWinCount;
  @JsonKey(name: 'notes')
  final String? notes;
  @JsonKey(name: 'sourceOrderAt')
  final int? sourceOrderAt;
  static const fromJsonFactory = _$CustomerDetailFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is CustomerDetail &&
            (identical(
                  other.activityParticipationCount,
                  activityParticipationCount,
                ) ||
                const DeepCollectionEquality().equals(
                  other.activityParticipationCount,
                  activityParticipationCount,
                )) &&
            (identical(other.address, address) ||
                const DeepCollectionEquality().equals(
                  other.address,
                  address,
                )) &&
            (identical(other.benefitsReturnedAmount, benefitsReturnedAmount) ||
                const DeepCollectionEquality().equals(
                  other.benefitsReturnedAmount,
                  benefitsReturnedAmount,
                )) &&
            (identical(other.contact, contact) ||
                const DeepCollectionEquality().equals(
                  other.contact,
                  contact,
                )) &&
            (identical(other.customerType, customerType) ||
                const DeepCollectionEquality().equals(
                  other.customerType,
                  customerType,
                )) &&
            (identical(other.id, id) ||
                const DeepCollectionEquality().equals(other.id, id)) &&
            (identical(other.membershipExpiresOn, membershipExpiresOn) ||
                const DeepCollectionEquality().equals(
                  other.membershipExpiresOn,
                  membershipExpiresOn,
                )) &&
            (identical(other.name, name) ||
                const DeepCollectionEquality().equals(other.name, name)) &&
            (identical(other.noWinCount, noWinCount) ||
                const DeepCollectionEquality().equals(
                  other.noWinCount,
                  noWinCount,
                )) &&
            (identical(other.notes, notes) ||
                const DeepCollectionEquality().equals(other.notes, notes)) &&
            (identical(other.sourceOrderAt, sourceOrderAt) ||
                const DeepCollectionEquality().equals(
                  other.sourceOrderAt,
                  sourceOrderAt,
                )));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(activityParticipationCount) ^
      const DeepCollectionEquality().hash(address) ^
      const DeepCollectionEquality().hash(benefitsReturnedAmount) ^
      const DeepCollectionEquality().hash(contact) ^
      const DeepCollectionEquality().hash(customerType) ^
      const DeepCollectionEquality().hash(id) ^
      const DeepCollectionEquality().hash(membershipExpiresOn) ^
      const DeepCollectionEquality().hash(name) ^
      const DeepCollectionEquality().hash(noWinCount) ^
      const DeepCollectionEquality().hash(notes) ^
      const DeepCollectionEquality().hash(sourceOrderAt) ^
      runtimeType.hashCode;
}

extension $CustomerDetailExtension on CustomerDetail {
  CustomerDetail copyWith({
    int? activityParticipationCount,
    String? address,
    String? benefitsReturnedAmount,
    CustomerContact? contact,
    enums.CustomerDetailCustomerType? customerType,
    int? id,
    DateTime? membershipExpiresOn,
    String? name,
    int? noWinCount,
    String? notes,
    int? sourceOrderAt,
  }) {
    return CustomerDetail(
      activityParticipationCount:
          activityParticipationCount ?? this.activityParticipationCount,
      address: address ?? this.address,
      benefitsReturnedAmount:
          benefitsReturnedAmount ?? this.benefitsReturnedAmount,
      contact: contact ?? this.contact,
      customerType: customerType ?? this.customerType,
      id: id ?? this.id,
      membershipExpiresOn: membershipExpiresOn ?? this.membershipExpiresOn,
      name: name ?? this.name,
      noWinCount: noWinCount ?? this.noWinCount,
      notes: notes ?? this.notes,
      sourceOrderAt: sourceOrderAt ?? this.sourceOrderAt,
    );
  }

  CustomerDetail copyWithWrapped({
    Wrapped<int?>? activityParticipationCount,
    Wrapped<String?>? address,
    Wrapped<String?>? benefitsReturnedAmount,
    Wrapped<CustomerContact?>? contact,
    Wrapped<enums.CustomerDetailCustomerType>? customerType,
    Wrapped<int>? id,
    Wrapped<DateTime?>? membershipExpiresOn,
    Wrapped<String>? name,
    Wrapped<int?>? noWinCount,
    Wrapped<String?>? notes,
    Wrapped<int?>? sourceOrderAt,
  }) {
    return CustomerDetail(
      activityParticipationCount: (activityParticipationCount != null
          ? activityParticipationCount.value
          : this.activityParticipationCount),
      address: (address != null ? address.value : this.address),
      benefitsReturnedAmount: (benefitsReturnedAmount != null
          ? benefitsReturnedAmount.value
          : this.benefitsReturnedAmount),
      contact: (contact != null ? contact.value : this.contact),
      customerType: (customerType != null
          ? customerType.value
          : this.customerType),
      id: (id != null ? id.value : this.id),
      membershipExpiresOn: (membershipExpiresOn != null
          ? membershipExpiresOn.value
          : this.membershipExpiresOn),
      name: (name != null ? name.value : this.name),
      noWinCount: (noWinCount != null ? noWinCount.value : this.noWinCount),
      notes: (notes != null ? notes.value : this.notes),
      sourceOrderAt: (sourceOrderAt != null
          ? sourceOrderAt.value
          : this.sourceOrderAt),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class CustomerDirectorySection {
  const CustomerDirectorySection({
    required this.count,
    required this.firstOffset,
    required this.key,
  });

  factory CustomerDirectorySection.fromJson(Map<String, dynamic> json) =>
      _$CustomerDirectorySectionFromJson(json);

  static const toJsonFactory = _$CustomerDirectorySectionToJson;
  Map<String, dynamic> toJson() => _$CustomerDirectorySectionToJson(this);

  @JsonKey(name: 'count')
  final int count;
  @JsonKey(name: 'firstOffset')
  final int firstOffset;
  @JsonKey(name: 'key')
  final String key;
  static const fromJsonFactory = _$CustomerDirectorySectionFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is CustomerDirectorySection &&
            (identical(other.count, count) ||
                const DeepCollectionEquality().equals(other.count, count)) &&
            (identical(other.firstOffset, firstOffset) ||
                const DeepCollectionEquality().equals(
                  other.firstOffset,
                  firstOffset,
                )) &&
            (identical(other.key, key) ||
                const DeepCollectionEquality().equals(other.key, key)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(count) ^
      const DeepCollectionEquality().hash(firstOffset) ^
      const DeepCollectionEquality().hash(key) ^
      runtimeType.hashCode;
}

extension $CustomerDirectorySectionExtension on CustomerDirectorySection {
  CustomerDirectorySection copyWith({
    int? count,
    int? firstOffset,
    String? key,
  }) {
    return CustomerDirectorySection(
      count: count ?? this.count,
      firstOffset: firstOffset ?? this.firstOffset,
      key: key ?? this.key,
    );
  }

  CustomerDirectorySection copyWithWrapped({
    Wrapped<int>? count,
    Wrapped<int>? firstOffset,
    Wrapped<String>? key,
  }) {
    return CustomerDirectorySection(
      count: (count != null ? count.value : this.count),
      firstOffset: (firstOffset != null ? firstOffset.value : this.firstOffset),
      key: (key != null ? key.value : this.key),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class CustomerDirectoryView {
  const CustomerDirectoryView({required this.result, required this.sections});

  factory CustomerDirectoryView.fromJson(Map<String, dynamic> json) =>
      _$CustomerDirectoryViewFromJson(json);

  static const toJsonFactory = _$CustomerDirectoryViewToJson;
  Map<String, dynamic> toJson() => _$CustomerDirectoryViewToJson(this);

  @JsonKey(name: 'result')
  final PageResultCustomerDetail result;
  @JsonKey(name: 'sections', defaultValue: <CustomerDirectorySection>[])
  final List<CustomerDirectorySection> sections;
  static const fromJsonFactory = _$CustomerDirectoryViewFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is CustomerDirectoryView &&
            (identical(other.result, result) ||
                const DeepCollectionEquality().equals(other.result, result)) &&
            (identical(other.sections, sections) ||
                const DeepCollectionEquality().equals(
                  other.sections,
                  sections,
                )));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(result) ^
      const DeepCollectionEquality().hash(sections) ^
      runtimeType.hashCode;
}

extension $CustomerDirectoryViewExtension on CustomerDirectoryView {
  CustomerDirectoryView copyWith({
    PageResultCustomerDetail? result,
    List<CustomerDirectorySection>? sections,
  }) {
    return CustomerDirectoryView(
      result: result ?? this.result,
      sections: sections ?? this.sections,
    );
  }

  CustomerDirectoryView copyWithWrapped({
    Wrapped<PageResultCustomerDetail>? result,
    Wrapped<List<CustomerDirectorySection>>? sections,
  }) {
    return CustomerDirectoryView(
      result: (result != null ? result.value : this.result),
      sections: (sections != null ? sections.value : this.sections),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class CustomerImportExisting {
  const CustomerImportExisting({
    this.customerType,
    this.membershipExpiresOn,
    this.notes,
    this.sourceOrderAt,
    this.updatedAt,
  });

  factory CustomerImportExisting.fromJson(Map<String, dynamic> json) =>
      _$CustomerImportExistingFromJson(json);

  static const toJsonFactory = _$CustomerImportExistingToJson;
  Map<String, dynamic> toJson() => _$CustomerImportExistingToJson(this);

  @JsonKey(
    name: 'customerType',
    toJson: customerImportExistingCustomerTypeNullableToJson,
    fromJson: customerImportExistingCustomerTypeNullableFromJson,
  )
  final enums.CustomerImportExistingCustomerType? customerType;
  @JsonKey(name: 'membershipExpiresOn', toJson: _dateToJson)
  final DateTime? membershipExpiresOn;
  @JsonKey(name: 'notes')
  final String? notes;
  @JsonKey(name: 'sourceOrderAt')
  final int? sourceOrderAt;
  @JsonKey(name: 'updatedAt')
  final DateTime? updatedAt;
  static const fromJsonFactory = _$CustomerImportExistingFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is CustomerImportExisting &&
            (identical(other.customerType, customerType) ||
                const DeepCollectionEquality().equals(
                  other.customerType,
                  customerType,
                )) &&
            (identical(other.membershipExpiresOn, membershipExpiresOn) ||
                const DeepCollectionEquality().equals(
                  other.membershipExpiresOn,
                  membershipExpiresOn,
                )) &&
            (identical(other.notes, notes) ||
                const DeepCollectionEquality().equals(other.notes, notes)) &&
            (identical(other.sourceOrderAt, sourceOrderAt) ||
                const DeepCollectionEquality().equals(
                  other.sourceOrderAt,
                  sourceOrderAt,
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
      const DeepCollectionEquality().hash(customerType) ^
      const DeepCollectionEquality().hash(membershipExpiresOn) ^
      const DeepCollectionEquality().hash(notes) ^
      const DeepCollectionEquality().hash(sourceOrderAt) ^
      const DeepCollectionEquality().hash(updatedAt) ^
      runtimeType.hashCode;
}

extension $CustomerImportExistingExtension on CustomerImportExisting {
  CustomerImportExisting copyWith({
    enums.CustomerImportExistingCustomerType? customerType,
    DateTime? membershipExpiresOn,
    String? notes,
    int? sourceOrderAt,
    DateTime? updatedAt,
  }) {
    return CustomerImportExisting(
      customerType: customerType ?? this.customerType,
      membershipExpiresOn: membershipExpiresOn ?? this.membershipExpiresOn,
      notes: notes ?? this.notes,
      sourceOrderAt: sourceOrderAt ?? this.sourceOrderAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  CustomerImportExisting copyWithWrapped({
    Wrapped<enums.CustomerImportExistingCustomerType?>? customerType,
    Wrapped<DateTime?>? membershipExpiresOn,
    Wrapped<String?>? notes,
    Wrapped<int?>? sourceOrderAt,
    Wrapped<DateTime?>? updatedAt,
  }) {
    return CustomerImportExisting(
      customerType: (customerType != null
          ? customerType.value
          : this.customerType),
      membershipExpiresOn: (membershipExpiresOn != null
          ? membershipExpiresOn.value
          : this.membershipExpiresOn),
      notes: (notes != null ? notes.value : this.notes),
      sourceOrderAt: (sourceOrderAt != null
          ? sourceOrderAt.value
          : this.sourceOrderAt),
      updatedAt: (updatedAt != null ? updatedAt.value : this.updatedAt),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class CustomerImportFields {
  const CustomerImportFields({
    this.activityParticipationCount,
    this.benefitsReturnedAmount,
    this.customerType,
    this.membershipExpiresOn,
    this.name,
    this.noWinCount,
    this.notes,
  });

  factory CustomerImportFields.fromJson(Map<String, dynamic> json) =>
      _$CustomerImportFieldsFromJson(json);

  static const toJsonFactory = _$CustomerImportFieldsToJson;
  Map<String, dynamic> toJson() => _$CustomerImportFieldsToJson(this);

  @JsonKey(name: 'activityParticipationCount')
  final int? activityParticipationCount;
  @JsonKey(name: 'benefitsReturnedAmount')
  final String? benefitsReturnedAmount;
  @JsonKey(
    name: 'customerType',
    toJson: customerImportFieldsCustomerTypeNullableToJson,
    fromJson: customerImportFieldsCustomerTypeNullableFromJson,
  )
  final enums.CustomerImportFieldsCustomerType? customerType;
  @JsonKey(name: 'membershipExpiresOn', toJson: _dateToJson)
  final DateTime? membershipExpiresOn;
  @JsonKey(name: 'name')
  final String? name;
  @JsonKey(name: 'noWinCount')
  final int? noWinCount;
  @JsonKey(name: 'notes')
  final String? notes;
  static const fromJsonFactory = _$CustomerImportFieldsFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is CustomerImportFields &&
            (identical(
                  other.activityParticipationCount,
                  activityParticipationCount,
                ) ||
                const DeepCollectionEquality().equals(
                  other.activityParticipationCount,
                  activityParticipationCount,
                )) &&
            (identical(other.benefitsReturnedAmount, benefitsReturnedAmount) ||
                const DeepCollectionEquality().equals(
                  other.benefitsReturnedAmount,
                  benefitsReturnedAmount,
                )) &&
            (identical(other.customerType, customerType) ||
                const DeepCollectionEquality().equals(
                  other.customerType,
                  customerType,
                )) &&
            (identical(other.membershipExpiresOn, membershipExpiresOn) ||
                const DeepCollectionEquality().equals(
                  other.membershipExpiresOn,
                  membershipExpiresOn,
                )) &&
            (identical(other.name, name) ||
                const DeepCollectionEquality().equals(other.name, name)) &&
            (identical(other.noWinCount, noWinCount) ||
                const DeepCollectionEquality().equals(
                  other.noWinCount,
                  noWinCount,
                )) &&
            (identical(other.notes, notes) ||
                const DeepCollectionEquality().equals(other.notes, notes)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(activityParticipationCount) ^
      const DeepCollectionEquality().hash(benefitsReturnedAmount) ^
      const DeepCollectionEquality().hash(customerType) ^
      const DeepCollectionEquality().hash(membershipExpiresOn) ^
      const DeepCollectionEquality().hash(name) ^
      const DeepCollectionEquality().hash(noWinCount) ^
      const DeepCollectionEquality().hash(notes) ^
      runtimeType.hashCode;
}

extension $CustomerImportFieldsExtension on CustomerImportFields {
  CustomerImportFields copyWith({
    int? activityParticipationCount,
    String? benefitsReturnedAmount,
    enums.CustomerImportFieldsCustomerType? customerType,
    DateTime? membershipExpiresOn,
    String? name,
    int? noWinCount,
    String? notes,
  }) {
    return CustomerImportFields(
      activityParticipationCount:
          activityParticipationCount ?? this.activityParticipationCount,
      benefitsReturnedAmount:
          benefitsReturnedAmount ?? this.benefitsReturnedAmount,
      customerType: customerType ?? this.customerType,
      membershipExpiresOn: membershipExpiresOn ?? this.membershipExpiresOn,
      name: name ?? this.name,
      noWinCount: noWinCount ?? this.noWinCount,
      notes: notes ?? this.notes,
    );
  }

  CustomerImportFields copyWithWrapped({
    Wrapped<int?>? activityParticipationCount,
    Wrapped<String?>? benefitsReturnedAmount,
    Wrapped<enums.CustomerImportFieldsCustomerType?>? customerType,
    Wrapped<DateTime?>? membershipExpiresOn,
    Wrapped<String?>? name,
    Wrapped<int?>? noWinCount,
    Wrapped<String?>? notes,
  }) {
    return CustomerImportFields(
      activityParticipationCount: (activityParticipationCount != null
          ? activityParticipationCount.value
          : this.activityParticipationCount),
      benefitsReturnedAmount: (benefitsReturnedAmount != null
          ? benefitsReturnedAmount.value
          : this.benefitsReturnedAmount),
      customerType: (customerType != null
          ? customerType.value
          : this.customerType),
      membershipExpiresOn: (membershipExpiresOn != null
          ? membershipExpiresOn.value
          : this.membershipExpiresOn),
      name: (name != null ? name.value : this.name),
      noWinCount: (noWinCount != null ? noWinCount.value : this.noWinCount),
      notes: (notes != null ? notes.value : this.notes),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class CustomerImportPreview {
  const CustomerImportPreview({this.rows, this.summary});

  factory CustomerImportPreview.fromJson(Map<String, dynamic> json) =>
      _$CustomerImportPreviewFromJson(json);

  static const toJsonFactory = _$CustomerImportPreviewToJson;
  Map<String, dynamic> toJson() => _$CustomerImportPreviewToJson(this);

  @JsonKey(name: 'rows', defaultValue: <CustomerImportPreviewRow>[])
  final List<CustomerImportPreviewRow>? rows;
  @JsonKey(name: 'summary')
  final CustomerImportPreviewSummary? summary;
  static const fromJsonFactory = _$CustomerImportPreviewFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is CustomerImportPreview &&
            (identical(other.rows, rows) ||
                const DeepCollectionEquality().equals(other.rows, rows)) &&
            (identical(other.summary, summary) ||
                const DeepCollectionEquality().equals(other.summary, summary)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(rows) ^
      const DeepCollectionEquality().hash(summary) ^
      runtimeType.hashCode;
}

extension $CustomerImportPreviewExtension on CustomerImportPreview {
  CustomerImportPreview copyWith({
    List<CustomerImportPreviewRow>? rows,
    CustomerImportPreviewSummary? summary,
  }) {
    return CustomerImportPreview(
      rows: rows ?? this.rows,
      summary: summary ?? this.summary,
    );
  }

  CustomerImportPreview copyWithWrapped({
    Wrapped<List<CustomerImportPreviewRow>?>? rows,
    Wrapped<CustomerImportPreviewSummary?>? summary,
  }) {
    return CustomerImportPreview(
      rows: (rows != null ? rows.value : this.rows),
      summary: (summary != null ? summary.value : this.summary),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class CustomerImportPreviewRow {
  const CustomerImportPreviewRow({
    this.errors,
    this.existing,
    this.matchedCustomerId,
    this.row,
    this.status,
  });

  factory CustomerImportPreviewRow.fromJson(Map<String, dynamic> json) =>
      _$CustomerImportPreviewRowFromJson(json);

  static const toJsonFactory = _$CustomerImportPreviewRowToJson;
  Map<String, dynamic> toJson() => _$CustomerImportPreviewRowToJson(this);

  @JsonKey(name: 'errors')
  final Map<String, dynamic>? errors;
  @JsonKey(name: 'existing')
  final CustomerImportExisting? existing;
  @JsonKey(name: 'matchedCustomerId')
  final int? matchedCustomerId;
  @JsonKey(name: 'row')
  final int? row;
  @JsonKey(
    name: 'status',
    toJson: customerImportPreviewRowStatusNullableToJson,
    fromJson: customerImportPreviewRowStatusNullableFromJson,
  )
  final enums.CustomerImportPreviewRowStatus? status;
  static const fromJsonFactory = _$CustomerImportPreviewRowFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is CustomerImportPreviewRow &&
            (identical(other.errors, errors) ||
                const DeepCollectionEquality().equals(other.errors, errors)) &&
            (identical(other.existing, existing) ||
                const DeepCollectionEquality().equals(
                  other.existing,
                  existing,
                )) &&
            (identical(other.matchedCustomerId, matchedCustomerId) ||
                const DeepCollectionEquality().equals(
                  other.matchedCustomerId,
                  matchedCustomerId,
                )) &&
            (identical(other.row, row) ||
                const DeepCollectionEquality().equals(other.row, row)) &&
            (identical(other.status, status) ||
                const DeepCollectionEquality().equals(other.status, status)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(errors) ^
      const DeepCollectionEquality().hash(existing) ^
      const DeepCollectionEquality().hash(matchedCustomerId) ^
      const DeepCollectionEquality().hash(row) ^
      const DeepCollectionEquality().hash(status) ^
      runtimeType.hashCode;
}

extension $CustomerImportPreviewRowExtension on CustomerImportPreviewRow {
  CustomerImportPreviewRow copyWith({
    Map<String, dynamic>? errors,
    CustomerImportExisting? existing,
    int? matchedCustomerId,
    int? row,
    enums.CustomerImportPreviewRowStatus? status,
  }) {
    return CustomerImportPreviewRow(
      errors: errors ?? this.errors,
      existing: existing ?? this.existing,
      matchedCustomerId: matchedCustomerId ?? this.matchedCustomerId,
      row: row ?? this.row,
      status: status ?? this.status,
    );
  }

  CustomerImportPreviewRow copyWithWrapped({
    Wrapped<Map<String, dynamic>?>? errors,
    Wrapped<CustomerImportExisting?>? existing,
    Wrapped<int?>? matchedCustomerId,
    Wrapped<int?>? row,
    Wrapped<enums.CustomerImportPreviewRowStatus?>? status,
  }) {
    return CustomerImportPreviewRow(
      errors: (errors != null ? errors.value : this.errors),
      existing: (existing != null ? existing.value : this.existing),
      matchedCustomerId: (matchedCustomerId != null
          ? matchedCustomerId.value
          : this.matchedCustomerId),
      row: (row != null ? row.value : this.row),
      status: (status != null ? status.value : this.status),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class CustomerImportPreviewSummary {
  const CustomerImportPreviewSummary({
    this.conflict,
    this.create,
    this.skip,
    this.update,
  });

  factory CustomerImportPreviewSummary.fromJson(Map<String, dynamic> json) =>
      _$CustomerImportPreviewSummaryFromJson(json);

  static const toJsonFactory = _$CustomerImportPreviewSummaryToJson;
  Map<String, dynamic> toJson() => _$CustomerImportPreviewSummaryToJson(this);

  @JsonKey(name: 'conflict')
  final int? conflict;
  @JsonKey(name: 'create')
  final int? create;
  @JsonKey(name: 'skip')
  final int? skip;
  @JsonKey(name: 'update')
  final int? update;
  static const fromJsonFactory = _$CustomerImportPreviewSummaryFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is CustomerImportPreviewSummary &&
            (identical(other.conflict, conflict) ||
                const DeepCollectionEquality().equals(
                  other.conflict,
                  conflict,
                )) &&
            (identical(other.create, create) ||
                const DeepCollectionEquality().equals(other.create, create)) &&
            (identical(other.skip, skip) ||
                const DeepCollectionEquality().equals(other.skip, skip)) &&
            (identical(other.update, update) ||
                const DeepCollectionEquality().equals(other.update, update)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(conflict) ^
      const DeepCollectionEquality().hash(create) ^
      const DeepCollectionEquality().hash(skip) ^
      const DeepCollectionEquality().hash(update) ^
      runtimeType.hashCode;
}

extension $CustomerImportPreviewSummaryExtension
    on CustomerImportPreviewSummary {
  CustomerImportPreviewSummary copyWith({
    int? conflict,
    int? create,
    int? skip,
    int? update,
  }) {
    return CustomerImportPreviewSummary(
      conflict: conflict ?? this.conflict,
      create: create ?? this.create,
      skip: skip ?? this.skip,
      update: update ?? this.update,
    );
  }

  CustomerImportPreviewSummary copyWithWrapped({
    Wrapped<int?>? conflict,
    Wrapped<int?>? create,
    Wrapped<int?>? skip,
    Wrapped<int?>? update,
  }) {
    return CustomerImportPreviewSummary(
      conflict: (conflict != null ? conflict.value : this.conflict),
      create: (create != null ? create.value : this.create),
      skip: (skip != null ? skip.value : this.skip),
      update: (update != null ? update.value : this.update),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class CustomerImportRequest {
  const CustomerImportRequest({this.rows});

  factory CustomerImportRequest.fromJson(Map<String, dynamic> json) =>
      _$CustomerImportRequestFromJson(json);

  static const toJsonFactory = _$CustomerImportRequestToJson;
  Map<String, dynamic> toJson() => _$CustomerImportRequestToJson(this);

  @JsonKey(name: 'rows', defaultValue: <CustomerImportRow>[])
  final List<CustomerImportRow>? rows;
  static const fromJsonFactory = _$CustomerImportRequestFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is CustomerImportRequest &&
            (identical(other.rows, rows) ||
                const DeepCollectionEquality().equals(other.rows, rows)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(rows) ^ runtimeType.hashCode;
}

extension $CustomerImportRequestExtension on CustomerImportRequest {
  CustomerImportRequest copyWith({List<CustomerImportRow>? rows}) {
    return CustomerImportRequest(rows: rows ?? this.rows);
  }

  CustomerImportRequest copyWithWrapped({
    Wrapped<List<CustomerImportRow>?>? rows,
  }) {
    return CustomerImportRequest(rows: (rows != null ? rows.value : this.rows));
  }
}

@JsonSerializable(explicitToJson: true)
class CustomerImportResult {
  const CustomerImportResult({
    this.created,
    this.errors,
    this.skipped,
    this.skippedRows,
    this.updated,
  });

  factory CustomerImportResult.fromJson(Map<String, dynamic> json) =>
      _$CustomerImportResultFromJson(json);

  static const toJsonFactory = _$CustomerImportResultToJson;
  Map<String, dynamic> toJson() => _$CustomerImportResultToJson(this);

  @JsonKey(name: 'created')
  final int? created;
  @JsonKey(name: 'errors', defaultValue: <String>[])
  final List<String>? errors;
  @JsonKey(name: 'skipped')
  final int? skipped;
  @JsonKey(name: 'skippedRows', defaultValue: <CustomerImportSkippedRow>[])
  final List<CustomerImportSkippedRow>? skippedRows;
  @JsonKey(name: 'updated')
  final int? updated;
  static const fromJsonFactory = _$CustomerImportResultFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is CustomerImportResult &&
            (identical(other.created, created) ||
                const DeepCollectionEquality().equals(
                  other.created,
                  created,
                )) &&
            (identical(other.errors, errors) ||
                const DeepCollectionEquality().equals(other.errors, errors)) &&
            (identical(other.skipped, skipped) ||
                const DeepCollectionEquality().equals(
                  other.skipped,
                  skipped,
                )) &&
            (identical(other.skippedRows, skippedRows) ||
                const DeepCollectionEquality().equals(
                  other.skippedRows,
                  skippedRows,
                )) &&
            (identical(other.updated, updated) ||
                const DeepCollectionEquality().equals(other.updated, updated)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(created) ^
      const DeepCollectionEquality().hash(errors) ^
      const DeepCollectionEquality().hash(skipped) ^
      const DeepCollectionEquality().hash(skippedRows) ^
      const DeepCollectionEquality().hash(updated) ^
      runtimeType.hashCode;
}

extension $CustomerImportResultExtension on CustomerImportResult {
  CustomerImportResult copyWith({
    int? created,
    List<String>? errors,
    int? skipped,
    List<CustomerImportSkippedRow>? skippedRows,
    int? updated,
  }) {
    return CustomerImportResult(
      created: created ?? this.created,
      errors: errors ?? this.errors,
      skipped: skipped ?? this.skipped,
      skippedRows: skippedRows ?? this.skippedRows,
      updated: updated ?? this.updated,
    );
  }

  CustomerImportResult copyWithWrapped({
    Wrapped<int?>? created,
    Wrapped<List<String>?>? errors,
    Wrapped<int?>? skipped,
    Wrapped<List<CustomerImportSkippedRow>?>? skippedRows,
    Wrapped<int?>? updated,
  }) {
    return CustomerImportResult(
      created: (created != null ? created.value : this.created),
      errors: (errors != null ? errors.value : this.errors),
      skipped: (skipped != null ? skipped.value : this.skipped),
      skippedRows: (skippedRows != null ? skippedRows.value : this.skippedRows),
      updated: (updated != null ? updated.value : this.updated),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class CustomerImportRow {
  const CustomerImportRow({
    this.customer,
    this.expectedCustomerId,
    this.expectedCustomerUpdatedAt,
    this.row,
    this.sourceOrderAt,
  });

  factory CustomerImportRow.fromJson(Map<String, dynamic> json) =>
      _$CustomerImportRowFromJson(json);

  static const toJsonFactory = _$CustomerImportRowToJson;
  Map<String, dynamic> toJson() => _$CustomerImportRowToJson(this);

  @JsonKey(name: 'customer')
  final CustomerImportFields? customer;
  @JsonKey(name: 'expectedCustomerId')
  final int? expectedCustomerId;
  @JsonKey(name: 'expectedCustomerUpdatedAt')
  final DateTime? expectedCustomerUpdatedAt;
  @JsonKey(name: 'row')
  final int? row;
  @JsonKey(name: 'sourceOrderAt')
  final int? sourceOrderAt;
  static const fromJsonFactory = _$CustomerImportRowFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is CustomerImportRow &&
            (identical(other.customer, customer) ||
                const DeepCollectionEquality().equals(
                  other.customer,
                  customer,
                )) &&
            (identical(other.expectedCustomerId, expectedCustomerId) ||
                const DeepCollectionEquality().equals(
                  other.expectedCustomerId,
                  expectedCustomerId,
                )) &&
            (identical(
                  other.expectedCustomerUpdatedAt,
                  expectedCustomerUpdatedAt,
                ) ||
                const DeepCollectionEquality().equals(
                  other.expectedCustomerUpdatedAt,
                  expectedCustomerUpdatedAt,
                )) &&
            (identical(other.row, row) ||
                const DeepCollectionEquality().equals(other.row, row)) &&
            (identical(other.sourceOrderAt, sourceOrderAt) ||
                const DeepCollectionEquality().equals(
                  other.sourceOrderAt,
                  sourceOrderAt,
                )));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(customer) ^
      const DeepCollectionEquality().hash(expectedCustomerId) ^
      const DeepCollectionEquality().hash(expectedCustomerUpdatedAt) ^
      const DeepCollectionEquality().hash(row) ^
      const DeepCollectionEquality().hash(sourceOrderAt) ^
      runtimeType.hashCode;
}

extension $CustomerImportRowExtension on CustomerImportRow {
  CustomerImportRow copyWith({
    CustomerImportFields? customer,
    int? expectedCustomerId,
    DateTime? expectedCustomerUpdatedAt,
    int? row,
    int? sourceOrderAt,
  }) {
    return CustomerImportRow(
      customer: customer ?? this.customer,
      expectedCustomerId: expectedCustomerId ?? this.expectedCustomerId,
      expectedCustomerUpdatedAt:
          expectedCustomerUpdatedAt ?? this.expectedCustomerUpdatedAt,
      row: row ?? this.row,
      sourceOrderAt: sourceOrderAt ?? this.sourceOrderAt,
    );
  }

  CustomerImportRow copyWithWrapped({
    Wrapped<CustomerImportFields?>? customer,
    Wrapped<int?>? expectedCustomerId,
    Wrapped<DateTime?>? expectedCustomerUpdatedAt,
    Wrapped<int?>? row,
    Wrapped<int?>? sourceOrderAt,
  }) {
    return CustomerImportRow(
      customer: (customer != null ? customer.value : this.customer),
      expectedCustomerId: (expectedCustomerId != null
          ? expectedCustomerId.value
          : this.expectedCustomerId),
      expectedCustomerUpdatedAt: (expectedCustomerUpdatedAt != null
          ? expectedCustomerUpdatedAt.value
          : this.expectedCustomerUpdatedAt),
      row: (row != null ? row.value : this.row),
      sourceOrderAt: (sourceOrderAt != null
          ? sourceOrderAt.value
          : this.sourceOrderAt),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class CustomerImportSkippedRow {
  const CustomerImportSkippedRow({this.name, this.reason, this.row});

  factory CustomerImportSkippedRow.fromJson(Map<String, dynamic> json) =>
      _$CustomerImportSkippedRowFromJson(json);

  static const toJsonFactory = _$CustomerImportSkippedRowToJson;
  Map<String, dynamic> toJson() => _$CustomerImportSkippedRowToJson(this);

  @JsonKey(name: 'name')
  final String? name;
  @JsonKey(name: 'reason')
  final String? reason;
  @JsonKey(name: 'row')
  final int? row;
  static const fromJsonFactory = _$CustomerImportSkippedRowFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is CustomerImportSkippedRow &&
            (identical(other.name, name) ||
                const DeepCollectionEquality().equals(other.name, name)) &&
            (identical(other.reason, reason) ||
                const DeepCollectionEquality().equals(other.reason, reason)) &&
            (identical(other.row, row) ||
                const DeepCollectionEquality().equals(other.row, row)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(name) ^
      const DeepCollectionEquality().hash(reason) ^
      const DeepCollectionEquality().hash(row) ^
      runtimeType.hashCode;
}

extension $CustomerImportSkippedRowExtension on CustomerImportSkippedRow {
  CustomerImportSkippedRow copyWith({String? name, String? reason, int? row}) {
    return CustomerImportSkippedRow(
      name: name ?? this.name,
      reason: reason ?? this.reason,
      row: row ?? this.row,
    );
  }

  CustomerImportSkippedRow copyWithWrapped({
    Wrapped<String?>? name,
    Wrapped<String?>? reason,
    Wrapped<int?>? row,
  }) {
    return CustomerImportSkippedRow(
      name: (name != null ? name.value : this.name),
      reason: (reason != null ? reason.value : this.reason),
      row: (row != null ? row.value : this.row),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class CustomerLiaison {
  const CustomerLiaison({
    required this.authorName,
    required this.authorUserId,
    required this.content,
    required this.customerId,
    required this.id,
    required this.liaisonAt,
    this.positionIndex,
    this.positionPage,
    this.reviewComment,
    this.reviewedAt,
    this.reviewerUserId,
    required this.status,
  });

  factory CustomerLiaison.fromJson(Map<String, dynamic> json) =>
      _$CustomerLiaisonFromJson(json);

  static const toJsonFactory = _$CustomerLiaisonToJson;
  Map<String, dynamic> toJson() => _$CustomerLiaisonToJson(this);

  @JsonKey(name: 'authorName')
  final String authorName;
  @JsonKey(name: 'authorUserId')
  final int authorUserId;
  @JsonKey(name: 'content')
  final String content;
  @JsonKey(name: 'customerId')
  final int customerId;
  @JsonKey(name: 'id')
  final int id;
  @JsonKey(name: 'liaisonAt')
  final DateTime liaisonAt;
  @JsonKey(name: 'positionIndex')
  final int? positionIndex;
  @JsonKey(name: 'positionPage')
  final int? positionPage;
  @JsonKey(name: 'reviewComment')
  final String? reviewComment;
  @JsonKey(name: 'reviewedAt')
  final DateTime? reviewedAt;
  @JsonKey(name: 'reviewerUserId')
  final int? reviewerUserId;
  @JsonKey(
    name: 'status',
    toJson: customerLiaisonStatusToJson,
    fromJson: customerLiaisonStatusFromJson,
  )
  final enums.CustomerLiaisonStatus status;
  static const fromJsonFactory = _$CustomerLiaisonFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is CustomerLiaison &&
            (identical(other.authorName, authorName) ||
                const DeepCollectionEquality().equals(
                  other.authorName,
                  authorName,
                )) &&
            (identical(other.authorUserId, authorUserId) ||
                const DeepCollectionEquality().equals(
                  other.authorUserId,
                  authorUserId,
                )) &&
            (identical(other.content, content) ||
                const DeepCollectionEquality().equals(
                  other.content,
                  content,
                )) &&
            (identical(other.customerId, customerId) ||
                const DeepCollectionEquality().equals(
                  other.customerId,
                  customerId,
                )) &&
            (identical(other.id, id) ||
                const DeepCollectionEquality().equals(other.id, id)) &&
            (identical(other.liaisonAt, liaisonAt) ||
                const DeepCollectionEquality().equals(
                  other.liaisonAt,
                  liaisonAt,
                )) &&
            (identical(other.positionIndex, positionIndex) ||
                const DeepCollectionEquality().equals(
                  other.positionIndex,
                  positionIndex,
                )) &&
            (identical(other.positionPage, positionPage) ||
                const DeepCollectionEquality().equals(
                  other.positionPage,
                  positionPage,
                )) &&
            (identical(other.reviewComment, reviewComment) ||
                const DeepCollectionEquality().equals(
                  other.reviewComment,
                  reviewComment,
                )) &&
            (identical(other.reviewedAt, reviewedAt) ||
                const DeepCollectionEquality().equals(
                  other.reviewedAt,
                  reviewedAt,
                )) &&
            (identical(other.reviewerUserId, reviewerUserId) ||
                const DeepCollectionEquality().equals(
                  other.reviewerUserId,
                  reviewerUserId,
                )) &&
            (identical(other.status, status) ||
                const DeepCollectionEquality().equals(other.status, status)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(authorName) ^
      const DeepCollectionEquality().hash(authorUserId) ^
      const DeepCollectionEquality().hash(content) ^
      const DeepCollectionEquality().hash(customerId) ^
      const DeepCollectionEquality().hash(id) ^
      const DeepCollectionEquality().hash(liaisonAt) ^
      const DeepCollectionEquality().hash(positionIndex) ^
      const DeepCollectionEquality().hash(positionPage) ^
      const DeepCollectionEquality().hash(reviewComment) ^
      const DeepCollectionEquality().hash(reviewedAt) ^
      const DeepCollectionEquality().hash(reviewerUserId) ^
      const DeepCollectionEquality().hash(status) ^
      runtimeType.hashCode;
}

extension $CustomerLiaisonExtension on CustomerLiaison {
  CustomerLiaison copyWith({
    String? authorName,
    int? authorUserId,
    String? content,
    int? customerId,
    int? id,
    DateTime? liaisonAt,
    int? positionIndex,
    int? positionPage,
    String? reviewComment,
    DateTime? reviewedAt,
    int? reviewerUserId,
    enums.CustomerLiaisonStatus? status,
  }) {
    return CustomerLiaison(
      authorName: authorName ?? this.authorName,
      authorUserId: authorUserId ?? this.authorUserId,
      content: content ?? this.content,
      customerId: customerId ?? this.customerId,
      id: id ?? this.id,
      liaisonAt: liaisonAt ?? this.liaisonAt,
      positionIndex: positionIndex ?? this.positionIndex,
      positionPage: positionPage ?? this.positionPage,
      reviewComment: reviewComment ?? this.reviewComment,
      reviewedAt: reviewedAt ?? this.reviewedAt,
      reviewerUserId: reviewerUserId ?? this.reviewerUserId,
      status: status ?? this.status,
    );
  }

  CustomerLiaison copyWithWrapped({
    Wrapped<String>? authorName,
    Wrapped<int>? authorUserId,
    Wrapped<String>? content,
    Wrapped<int>? customerId,
    Wrapped<int>? id,
    Wrapped<DateTime>? liaisonAt,
    Wrapped<int?>? positionIndex,
    Wrapped<int?>? positionPage,
    Wrapped<String?>? reviewComment,
    Wrapped<DateTime?>? reviewedAt,
    Wrapped<int?>? reviewerUserId,
    Wrapped<enums.CustomerLiaisonStatus>? status,
  }) {
    return CustomerLiaison(
      authorName: (authorName != null ? authorName.value : this.authorName),
      authorUserId: (authorUserId != null
          ? authorUserId.value
          : this.authorUserId),
      content: (content != null ? content.value : this.content),
      customerId: (customerId != null ? customerId.value : this.customerId),
      id: (id != null ? id.value : this.id),
      liaisonAt: (liaisonAt != null ? liaisonAt.value : this.liaisonAt),
      positionIndex: (positionIndex != null
          ? positionIndex.value
          : this.positionIndex),
      positionPage: (positionPage != null
          ? positionPage.value
          : this.positionPage),
      reviewComment: (reviewComment != null
          ? reviewComment.value
          : this.reviewComment),
      reviewedAt: (reviewedAt != null ? reviewedAt.value : this.reviewedAt),
      reviewerUserId: (reviewerUserId != null
          ? reviewerUserId.value
          : this.reviewerUserId),
      status: (status != null ? status.value : this.status),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class CustomerLiaisonCreateRequest {
  const CustomerLiaisonCreateRequest({
    required this.content,
    required this.liaisonAt,
  });

  factory CustomerLiaisonCreateRequest.fromJson(Map<String, dynamic> json) =>
      _$CustomerLiaisonCreateRequestFromJson(json);

  static const toJsonFactory = _$CustomerLiaisonCreateRequestToJson;
  Map<String, dynamic> toJson() => _$CustomerLiaisonCreateRequestToJson(this);

  @JsonKey(name: 'content')
  final String content;
  @JsonKey(name: 'liaisonAt')
  final DateTime liaisonAt;
  static const fromJsonFactory = _$CustomerLiaisonCreateRequestFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is CustomerLiaisonCreateRequest &&
            (identical(other.content, content) ||
                const DeepCollectionEquality().equals(
                  other.content,
                  content,
                )) &&
            (identical(other.liaisonAt, liaisonAt) ||
                const DeepCollectionEquality().equals(
                  other.liaisonAt,
                  liaisonAt,
                )));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(content) ^
      const DeepCollectionEquality().hash(liaisonAt) ^
      runtimeType.hashCode;
}

extension $CustomerLiaisonCreateRequestExtension
    on CustomerLiaisonCreateRequest {
  CustomerLiaisonCreateRequest copyWith({
    String? content,
    DateTime? liaisonAt,
  }) {
    return CustomerLiaisonCreateRequest(
      content: content ?? this.content,
      liaisonAt: liaisonAt ?? this.liaisonAt,
    );
  }

  CustomerLiaisonCreateRequest copyWithWrapped({
    Wrapped<String>? content,
    Wrapped<DateTime>? liaisonAt,
  }) {
    return CustomerLiaisonCreateRequest(
      content: (content != null ? content.value : this.content),
      liaisonAt: (liaisonAt != null ? liaisonAt.value : this.liaisonAt),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class CustomerLiaisonReviewRequest {
  const CustomerLiaisonReviewRequest({
    required this.decision,
    this.reviewComment,
  });

  factory CustomerLiaisonReviewRequest.fromJson(Map<String, dynamic> json) =>
      _$CustomerLiaisonReviewRequestFromJson(json);

  static const toJsonFactory = _$CustomerLiaisonReviewRequestToJson;
  Map<String, dynamic> toJson() => _$CustomerLiaisonReviewRequestToJson(this);

  @JsonKey(
    name: 'decision',
    toJson: customerLiaisonReviewRequestDecisionToJson,
    fromJson: customerLiaisonReviewRequestDecisionFromJson,
  )
  final enums.CustomerLiaisonReviewRequestDecision decision;
  @JsonKey(name: 'reviewComment')
  final String? reviewComment;
  static const fromJsonFactory = _$CustomerLiaisonReviewRequestFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is CustomerLiaisonReviewRequest &&
            (identical(other.decision, decision) ||
                const DeepCollectionEquality().equals(
                  other.decision,
                  decision,
                )) &&
            (identical(other.reviewComment, reviewComment) ||
                const DeepCollectionEquality().equals(
                  other.reviewComment,
                  reviewComment,
                )));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(decision) ^
      const DeepCollectionEquality().hash(reviewComment) ^
      runtimeType.hashCode;
}

extension $CustomerLiaisonReviewRequestExtension
    on CustomerLiaisonReviewRequest {
  CustomerLiaisonReviewRequest copyWith({
    enums.CustomerLiaisonReviewRequestDecision? decision,
    String? reviewComment,
  }) {
    return CustomerLiaisonReviewRequest(
      decision: decision ?? this.decision,
      reviewComment: reviewComment ?? this.reviewComment,
    );
  }

  CustomerLiaisonReviewRequest copyWithWrapped({
    Wrapped<enums.CustomerLiaisonReviewRequestDecision>? decision,
    Wrapped<String?>? reviewComment,
  }) {
    return CustomerLiaisonReviewRequest(
      decision: (decision != null ? decision.value : this.decision),
      reviewComment: (reviewComment != null
          ? reviewComment.value
          : this.reviewComment),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class CustomerSummary {
  const CustomerSummary({this.customerType, this.id, this.name});

  factory CustomerSummary.fromJson(Map<String, dynamic> json) =>
      _$CustomerSummaryFromJson(json);

  static const toJsonFactory = _$CustomerSummaryToJson;
  Map<String, dynamic> toJson() => _$CustomerSummaryToJson(this);

  @JsonKey(
    name: 'customerType',
    toJson: customerSummaryCustomerTypeNullableToJson,
    fromJson: customerSummaryCustomerTypeNullableFromJson,
  )
  final enums.CustomerSummaryCustomerType? customerType;
  @JsonKey(name: 'id')
  final int? id;
  @JsonKey(name: 'name')
  final String? name;
  static const fromJsonFactory = _$CustomerSummaryFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is CustomerSummary &&
            (identical(other.customerType, customerType) ||
                const DeepCollectionEquality().equals(
                  other.customerType,
                  customerType,
                )) &&
            (identical(other.id, id) ||
                const DeepCollectionEquality().equals(other.id, id)) &&
            (identical(other.name, name) ||
                const DeepCollectionEquality().equals(other.name, name)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(customerType) ^
      const DeepCollectionEquality().hash(id) ^
      const DeepCollectionEquality().hash(name) ^
      runtimeType.hashCode;
}

extension $CustomerSummaryExtension on CustomerSummary {
  CustomerSummary copyWith({
    enums.CustomerSummaryCustomerType? customerType,
    int? id,
    String? name,
  }) {
    return CustomerSummary(
      customerType: customerType ?? this.customerType,
      id: id ?? this.id,
      name: name ?? this.name,
    );
  }

  CustomerSummary copyWithWrapped({
    Wrapped<enums.CustomerSummaryCustomerType?>? customerType,
    Wrapped<int?>? id,
    Wrapped<String?>? name,
  }) {
    return CustomerSummary(
      customerType: (customerType != null
          ? customerType.value
          : this.customerType),
      id: (id != null ? id.value : this.id),
      name: (name != null ? name.value : this.name),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class CustomerUpdateRequest {
  const CustomerUpdateRequest({
    this.activityParticipationCount,
    this.address,
    this.benefitsReturnedAmount,
    this.contactName,
    this.contactPhone,
    this.customerType,
    this.membershipExpiresOn,
    this.name,
    this.noWinCount,
    this.notes,
  });

  factory CustomerUpdateRequest.fromJson(Map<String, dynamic> json) =>
      _$CustomerUpdateRequestFromJson(json);

  static const toJsonFactory = _$CustomerUpdateRequestToJson;
  Map<String, dynamic> toJson() => _$CustomerUpdateRequestToJson(this);

  @JsonKey(name: 'activityParticipationCount')
  final int? activityParticipationCount;
  @JsonKey(name: 'address')
  final String? address;
  @JsonKey(name: 'benefitsReturnedAmount')
  final String? benefitsReturnedAmount;
  @JsonKey(name: 'contactName')
  final String? contactName;
  @JsonKey(name: 'contactPhone')
  final String? contactPhone;
  @JsonKey(
    name: 'customerType',
    toJson: customerUpdateRequestCustomerTypeNullableToJson,
    fromJson: customerUpdateRequestCustomerTypeNullableFromJson,
  )
  final enums.CustomerUpdateRequestCustomerType? customerType;
  @JsonKey(name: 'membershipExpiresOn', toJson: _dateToJson)
  final DateTime? membershipExpiresOn;
  @JsonKey(name: 'name')
  final String? name;
  @JsonKey(name: 'noWinCount')
  final int? noWinCount;
  @JsonKey(name: 'notes')
  final String? notes;
  static const fromJsonFactory = _$CustomerUpdateRequestFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is CustomerUpdateRequest &&
            (identical(
                  other.activityParticipationCount,
                  activityParticipationCount,
                ) ||
                const DeepCollectionEquality().equals(
                  other.activityParticipationCount,
                  activityParticipationCount,
                )) &&
            (identical(other.address, address) ||
                const DeepCollectionEquality().equals(
                  other.address,
                  address,
                )) &&
            (identical(other.benefitsReturnedAmount, benefitsReturnedAmount) ||
                const DeepCollectionEquality().equals(
                  other.benefitsReturnedAmount,
                  benefitsReturnedAmount,
                )) &&
            (identical(other.contactName, contactName) ||
                const DeepCollectionEquality().equals(
                  other.contactName,
                  contactName,
                )) &&
            (identical(other.contactPhone, contactPhone) ||
                const DeepCollectionEquality().equals(
                  other.contactPhone,
                  contactPhone,
                )) &&
            (identical(other.customerType, customerType) ||
                const DeepCollectionEquality().equals(
                  other.customerType,
                  customerType,
                )) &&
            (identical(other.membershipExpiresOn, membershipExpiresOn) ||
                const DeepCollectionEquality().equals(
                  other.membershipExpiresOn,
                  membershipExpiresOn,
                )) &&
            (identical(other.name, name) ||
                const DeepCollectionEquality().equals(other.name, name)) &&
            (identical(other.noWinCount, noWinCount) ||
                const DeepCollectionEquality().equals(
                  other.noWinCount,
                  noWinCount,
                )) &&
            (identical(other.notes, notes) ||
                const DeepCollectionEquality().equals(other.notes, notes)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(activityParticipationCount) ^
      const DeepCollectionEquality().hash(address) ^
      const DeepCollectionEquality().hash(benefitsReturnedAmount) ^
      const DeepCollectionEquality().hash(contactName) ^
      const DeepCollectionEquality().hash(contactPhone) ^
      const DeepCollectionEquality().hash(customerType) ^
      const DeepCollectionEquality().hash(membershipExpiresOn) ^
      const DeepCollectionEquality().hash(name) ^
      const DeepCollectionEquality().hash(noWinCount) ^
      const DeepCollectionEquality().hash(notes) ^
      runtimeType.hashCode;
}

extension $CustomerUpdateRequestExtension on CustomerUpdateRequest {
  CustomerUpdateRequest copyWith({
    int? activityParticipationCount,
    String? address,
    String? benefitsReturnedAmount,
    String? contactName,
    String? contactPhone,
    enums.CustomerUpdateRequestCustomerType? customerType,
    DateTime? membershipExpiresOn,
    String? name,
    int? noWinCount,
    String? notes,
  }) {
    return CustomerUpdateRequest(
      activityParticipationCount:
          activityParticipationCount ?? this.activityParticipationCount,
      address: address ?? this.address,
      benefitsReturnedAmount:
          benefitsReturnedAmount ?? this.benefitsReturnedAmount,
      contactName: contactName ?? this.contactName,
      contactPhone: contactPhone ?? this.contactPhone,
      customerType: customerType ?? this.customerType,
      membershipExpiresOn: membershipExpiresOn ?? this.membershipExpiresOn,
      name: name ?? this.name,
      noWinCount: noWinCount ?? this.noWinCount,
      notes: notes ?? this.notes,
    );
  }

  CustomerUpdateRequest copyWithWrapped({
    Wrapped<int?>? activityParticipationCount,
    Wrapped<String?>? address,
    Wrapped<String?>? benefitsReturnedAmount,
    Wrapped<String?>? contactName,
    Wrapped<String?>? contactPhone,
    Wrapped<enums.CustomerUpdateRequestCustomerType?>? customerType,
    Wrapped<DateTime?>? membershipExpiresOn,
    Wrapped<String?>? name,
    Wrapped<int?>? noWinCount,
    Wrapped<String?>? notes,
  }) {
    return CustomerUpdateRequest(
      activityParticipationCount: (activityParticipationCount != null
          ? activityParticipationCount.value
          : this.activityParticipationCount),
      address: (address != null ? address.value : this.address),
      benefitsReturnedAmount: (benefitsReturnedAmount != null
          ? benefitsReturnedAmount.value
          : this.benefitsReturnedAmount),
      contactName: (contactName != null ? contactName.value : this.contactName),
      contactPhone: (contactPhone != null
          ? contactPhone.value
          : this.contactPhone),
      customerType: (customerType != null
          ? customerType.value
          : this.customerType),
      membershipExpiresOn: (membershipExpiresOn != null
          ? membershipExpiresOn.value
          : this.membershipExpiresOn),
      name: (name != null ? name.value : this.name),
      noWinCount: (noWinCount != null ? noWinCount.value : this.noWinCount),
      notes: (notes != null ? notes.value : this.notes),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class CustomerUserCreateRequest {
  const CustomerUserCreateRequest({
    this.canViewActivityParticipationCount,
    this.canViewAddress,
    this.canViewContact,
    this.canViewMembership,
    this.canViewNoWinCount,
    this.canViewNotes,
    this.revokeAt,
    required this.userId,
  });

  factory CustomerUserCreateRequest.fromJson(Map<String, dynamic> json) =>
      _$CustomerUserCreateRequestFromJson(json);

  static const toJsonFactory = _$CustomerUserCreateRequestToJson;
  Map<String, dynamic> toJson() => _$CustomerUserCreateRequestToJson(this);

  @JsonKey(name: 'canViewActivityParticipationCount', defaultValue: false)
  final bool? canViewActivityParticipationCount;
  @JsonKey(name: 'canViewAddress', defaultValue: false)
  final bool? canViewAddress;
  @JsonKey(name: 'canViewContact', defaultValue: false)
  final bool? canViewContact;
  @JsonKey(name: 'canViewMembership', defaultValue: false)
  final bool? canViewMembership;
  @JsonKey(name: 'canViewNoWinCount', defaultValue: false)
  final bool? canViewNoWinCount;
  @JsonKey(name: 'canViewNotes', defaultValue: false)
  final bool? canViewNotes;
  @JsonKey(name: 'revokeAt')
  final DateTime? revokeAt;
  @JsonKey(name: 'userId')
  final int userId;
  static const fromJsonFactory = _$CustomerUserCreateRequestFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is CustomerUserCreateRequest &&
            (identical(
                  other.canViewActivityParticipationCount,
                  canViewActivityParticipationCount,
                ) ||
                const DeepCollectionEquality().equals(
                  other.canViewActivityParticipationCount,
                  canViewActivityParticipationCount,
                )) &&
            (identical(other.canViewAddress, canViewAddress) ||
                const DeepCollectionEquality().equals(
                  other.canViewAddress,
                  canViewAddress,
                )) &&
            (identical(other.canViewContact, canViewContact) ||
                const DeepCollectionEquality().equals(
                  other.canViewContact,
                  canViewContact,
                )) &&
            (identical(other.canViewMembership, canViewMembership) ||
                const DeepCollectionEquality().equals(
                  other.canViewMembership,
                  canViewMembership,
                )) &&
            (identical(other.canViewNoWinCount, canViewNoWinCount) ||
                const DeepCollectionEquality().equals(
                  other.canViewNoWinCount,
                  canViewNoWinCount,
                )) &&
            (identical(other.canViewNotes, canViewNotes) ||
                const DeepCollectionEquality().equals(
                  other.canViewNotes,
                  canViewNotes,
                )) &&
            (identical(other.revokeAt, revokeAt) ||
                const DeepCollectionEquality().equals(
                  other.revokeAt,
                  revokeAt,
                )) &&
            (identical(other.userId, userId) ||
                const DeepCollectionEquality().equals(other.userId, userId)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(canViewActivityParticipationCount) ^
      const DeepCollectionEquality().hash(canViewAddress) ^
      const DeepCollectionEquality().hash(canViewContact) ^
      const DeepCollectionEquality().hash(canViewMembership) ^
      const DeepCollectionEquality().hash(canViewNoWinCount) ^
      const DeepCollectionEquality().hash(canViewNotes) ^
      const DeepCollectionEquality().hash(revokeAt) ^
      const DeepCollectionEquality().hash(userId) ^
      runtimeType.hashCode;
}

extension $CustomerUserCreateRequestExtension on CustomerUserCreateRequest {
  CustomerUserCreateRequest copyWith({
    bool? canViewActivityParticipationCount,
    bool? canViewAddress,
    bool? canViewContact,
    bool? canViewMembership,
    bool? canViewNoWinCount,
    bool? canViewNotes,
    DateTime? revokeAt,
    int? userId,
  }) {
    return CustomerUserCreateRequest(
      canViewActivityParticipationCount:
          canViewActivityParticipationCount ??
          this.canViewActivityParticipationCount,
      canViewAddress: canViewAddress ?? this.canViewAddress,
      canViewContact: canViewContact ?? this.canViewContact,
      canViewMembership: canViewMembership ?? this.canViewMembership,
      canViewNoWinCount: canViewNoWinCount ?? this.canViewNoWinCount,
      canViewNotes: canViewNotes ?? this.canViewNotes,
      revokeAt: revokeAt ?? this.revokeAt,
      userId: userId ?? this.userId,
    );
  }

  CustomerUserCreateRequest copyWithWrapped({
    Wrapped<bool?>? canViewActivityParticipationCount,
    Wrapped<bool?>? canViewAddress,
    Wrapped<bool?>? canViewContact,
    Wrapped<bool?>? canViewMembership,
    Wrapped<bool?>? canViewNoWinCount,
    Wrapped<bool?>? canViewNotes,
    Wrapped<DateTime?>? revokeAt,
    Wrapped<int>? userId,
  }) {
    return CustomerUserCreateRequest(
      canViewActivityParticipationCount:
          (canViewActivityParticipationCount != null
          ? canViewActivityParticipationCount.value
          : this.canViewActivityParticipationCount),
      canViewAddress: (canViewAddress != null
          ? canViewAddress.value
          : this.canViewAddress),
      canViewContact: (canViewContact != null
          ? canViewContact.value
          : this.canViewContact),
      canViewMembership: (canViewMembership != null
          ? canViewMembership.value
          : this.canViewMembership),
      canViewNoWinCount: (canViewNoWinCount != null
          ? canViewNoWinCount.value
          : this.canViewNoWinCount),
      canViewNotes: (canViewNotes != null
          ? canViewNotes.value
          : this.canViewNotes),
      revokeAt: (revokeAt != null ? revokeAt.value : this.revokeAt),
      userId: (userId != null ? userId.value : this.userId),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class CustomerUserGrantView {
  const CustomerUserGrantView({
    this.canViewActivityParticipationCount,
    this.canViewAddress,
    this.canViewContact,
    this.canViewMembership,
    this.canViewNoWinCount,
    this.canViewNotes,
    this.createdAt,
    this.grantedBy,
    this.id,
    this.name,
    this.revokeAt,
    this.updatedAt,
    this.userId,
  });

  factory CustomerUserGrantView.fromJson(Map<String, dynamic> json) =>
      _$CustomerUserGrantViewFromJson(json);

  static const toJsonFactory = _$CustomerUserGrantViewToJson;
  Map<String, dynamic> toJson() => _$CustomerUserGrantViewToJson(this);

  @JsonKey(name: 'canViewActivityParticipationCount')
  final bool? canViewActivityParticipationCount;
  @JsonKey(name: 'canViewAddress')
  final bool? canViewAddress;
  @JsonKey(name: 'canViewContact')
  final bool? canViewContact;
  @JsonKey(name: 'canViewMembership')
  final bool? canViewMembership;
  @JsonKey(name: 'canViewNoWinCount')
  final bool? canViewNoWinCount;
  @JsonKey(name: 'canViewNotes')
  final bool? canViewNotes;
  @JsonKey(name: 'createdAt')
  final DateTime? createdAt;
  @JsonKey(name: 'grantedBy')
  final int? grantedBy;
  @JsonKey(name: 'id')
  final int? id;
  @JsonKey(name: 'name')
  final String? name;
  @JsonKey(name: 'revokeAt')
  final DateTime? revokeAt;
  @JsonKey(name: 'updatedAt')
  final DateTime? updatedAt;
  @JsonKey(name: 'userId')
  final int? userId;
  static const fromJsonFactory = _$CustomerUserGrantViewFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is CustomerUserGrantView &&
            (identical(
                  other.canViewActivityParticipationCount,
                  canViewActivityParticipationCount,
                ) ||
                const DeepCollectionEquality().equals(
                  other.canViewActivityParticipationCount,
                  canViewActivityParticipationCount,
                )) &&
            (identical(other.canViewAddress, canViewAddress) ||
                const DeepCollectionEquality().equals(
                  other.canViewAddress,
                  canViewAddress,
                )) &&
            (identical(other.canViewContact, canViewContact) ||
                const DeepCollectionEquality().equals(
                  other.canViewContact,
                  canViewContact,
                )) &&
            (identical(other.canViewMembership, canViewMembership) ||
                const DeepCollectionEquality().equals(
                  other.canViewMembership,
                  canViewMembership,
                )) &&
            (identical(other.canViewNoWinCount, canViewNoWinCount) ||
                const DeepCollectionEquality().equals(
                  other.canViewNoWinCount,
                  canViewNoWinCount,
                )) &&
            (identical(other.canViewNotes, canViewNotes) ||
                const DeepCollectionEquality().equals(
                  other.canViewNotes,
                  canViewNotes,
                )) &&
            (identical(other.createdAt, createdAt) ||
                const DeepCollectionEquality().equals(
                  other.createdAt,
                  createdAt,
                )) &&
            (identical(other.grantedBy, grantedBy) ||
                const DeepCollectionEquality().equals(
                  other.grantedBy,
                  grantedBy,
                )) &&
            (identical(other.id, id) ||
                const DeepCollectionEquality().equals(other.id, id)) &&
            (identical(other.name, name) ||
                const DeepCollectionEquality().equals(other.name, name)) &&
            (identical(other.revokeAt, revokeAt) ||
                const DeepCollectionEquality().equals(
                  other.revokeAt,
                  revokeAt,
                )) &&
            (identical(other.updatedAt, updatedAt) ||
                const DeepCollectionEquality().equals(
                  other.updatedAt,
                  updatedAt,
                )) &&
            (identical(other.userId, userId) ||
                const DeepCollectionEquality().equals(other.userId, userId)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(canViewActivityParticipationCount) ^
      const DeepCollectionEquality().hash(canViewAddress) ^
      const DeepCollectionEquality().hash(canViewContact) ^
      const DeepCollectionEquality().hash(canViewMembership) ^
      const DeepCollectionEquality().hash(canViewNoWinCount) ^
      const DeepCollectionEquality().hash(canViewNotes) ^
      const DeepCollectionEquality().hash(createdAt) ^
      const DeepCollectionEquality().hash(grantedBy) ^
      const DeepCollectionEquality().hash(id) ^
      const DeepCollectionEquality().hash(name) ^
      const DeepCollectionEquality().hash(revokeAt) ^
      const DeepCollectionEquality().hash(updatedAt) ^
      const DeepCollectionEquality().hash(userId) ^
      runtimeType.hashCode;
}

extension $CustomerUserGrantViewExtension on CustomerUserGrantView {
  CustomerUserGrantView copyWith({
    bool? canViewActivityParticipationCount,
    bool? canViewAddress,
    bool? canViewContact,
    bool? canViewMembership,
    bool? canViewNoWinCount,
    bool? canViewNotes,
    DateTime? createdAt,
    int? grantedBy,
    int? id,
    String? name,
    DateTime? revokeAt,
    DateTime? updatedAt,
    int? userId,
  }) {
    return CustomerUserGrantView(
      canViewActivityParticipationCount:
          canViewActivityParticipationCount ??
          this.canViewActivityParticipationCount,
      canViewAddress: canViewAddress ?? this.canViewAddress,
      canViewContact: canViewContact ?? this.canViewContact,
      canViewMembership: canViewMembership ?? this.canViewMembership,
      canViewNoWinCount: canViewNoWinCount ?? this.canViewNoWinCount,
      canViewNotes: canViewNotes ?? this.canViewNotes,
      createdAt: createdAt ?? this.createdAt,
      grantedBy: grantedBy ?? this.grantedBy,
      id: id ?? this.id,
      name: name ?? this.name,
      revokeAt: revokeAt ?? this.revokeAt,
      updatedAt: updatedAt ?? this.updatedAt,
      userId: userId ?? this.userId,
    );
  }

  CustomerUserGrantView copyWithWrapped({
    Wrapped<bool?>? canViewActivityParticipationCount,
    Wrapped<bool?>? canViewAddress,
    Wrapped<bool?>? canViewContact,
    Wrapped<bool?>? canViewMembership,
    Wrapped<bool?>? canViewNoWinCount,
    Wrapped<bool?>? canViewNotes,
    Wrapped<DateTime?>? createdAt,
    Wrapped<int?>? grantedBy,
    Wrapped<int?>? id,
    Wrapped<String?>? name,
    Wrapped<DateTime?>? revokeAt,
    Wrapped<DateTime?>? updatedAt,
    Wrapped<int?>? userId,
  }) {
    return CustomerUserGrantView(
      canViewActivityParticipationCount:
          (canViewActivityParticipationCount != null
          ? canViewActivityParticipationCount.value
          : this.canViewActivityParticipationCount),
      canViewAddress: (canViewAddress != null
          ? canViewAddress.value
          : this.canViewAddress),
      canViewContact: (canViewContact != null
          ? canViewContact.value
          : this.canViewContact),
      canViewMembership: (canViewMembership != null
          ? canViewMembership.value
          : this.canViewMembership),
      canViewNoWinCount: (canViewNoWinCount != null
          ? canViewNoWinCount.value
          : this.canViewNoWinCount),
      canViewNotes: (canViewNotes != null
          ? canViewNotes.value
          : this.canViewNotes),
      createdAt: (createdAt != null ? createdAt.value : this.createdAt),
      grantedBy: (grantedBy != null ? grantedBy.value : this.grantedBy),
      id: (id != null ? id.value : this.id),
      name: (name != null ? name.value : this.name),
      revokeAt: (revokeAt != null ? revokeAt.value : this.revokeAt),
      updatedAt: (updatedAt != null ? updatedAt.value : this.updatedAt),
      userId: (userId != null ? userId.value : this.userId),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class CustomerUserWriteRequest {
  const CustomerUserWriteRequest({
    this.canViewActivityParticipationCount,
    this.canViewAddress,
    this.canViewContact,
    this.canViewMembership,
    this.canViewNoWinCount,
    this.canViewNotes,
    this.revokeAt,
  });

  factory CustomerUserWriteRequest.fromJson(Map<String, dynamic> json) =>
      _$CustomerUserWriteRequestFromJson(json);

  static const toJsonFactory = _$CustomerUserWriteRequestToJson;
  Map<String, dynamic> toJson() => _$CustomerUserWriteRequestToJson(this);

  @JsonKey(name: 'canViewActivityParticipationCount', defaultValue: false)
  final bool? canViewActivityParticipationCount;
  @JsonKey(name: 'canViewAddress', defaultValue: false)
  final bool? canViewAddress;
  @JsonKey(name: 'canViewContact', defaultValue: false)
  final bool? canViewContact;
  @JsonKey(name: 'canViewMembership', defaultValue: false)
  final bool? canViewMembership;
  @JsonKey(name: 'canViewNoWinCount', defaultValue: false)
  final bool? canViewNoWinCount;
  @JsonKey(name: 'canViewNotes', defaultValue: false)
  final bool? canViewNotes;
  @JsonKey(name: 'revokeAt')
  final DateTime? revokeAt;
  static const fromJsonFactory = _$CustomerUserWriteRequestFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is CustomerUserWriteRequest &&
            (identical(
                  other.canViewActivityParticipationCount,
                  canViewActivityParticipationCount,
                ) ||
                const DeepCollectionEquality().equals(
                  other.canViewActivityParticipationCount,
                  canViewActivityParticipationCount,
                )) &&
            (identical(other.canViewAddress, canViewAddress) ||
                const DeepCollectionEquality().equals(
                  other.canViewAddress,
                  canViewAddress,
                )) &&
            (identical(other.canViewContact, canViewContact) ||
                const DeepCollectionEquality().equals(
                  other.canViewContact,
                  canViewContact,
                )) &&
            (identical(other.canViewMembership, canViewMembership) ||
                const DeepCollectionEquality().equals(
                  other.canViewMembership,
                  canViewMembership,
                )) &&
            (identical(other.canViewNoWinCount, canViewNoWinCount) ||
                const DeepCollectionEquality().equals(
                  other.canViewNoWinCount,
                  canViewNoWinCount,
                )) &&
            (identical(other.canViewNotes, canViewNotes) ||
                const DeepCollectionEquality().equals(
                  other.canViewNotes,
                  canViewNotes,
                )) &&
            (identical(other.revokeAt, revokeAt) ||
                const DeepCollectionEquality().equals(
                  other.revokeAt,
                  revokeAt,
                )));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(canViewActivityParticipationCount) ^
      const DeepCollectionEquality().hash(canViewAddress) ^
      const DeepCollectionEquality().hash(canViewContact) ^
      const DeepCollectionEquality().hash(canViewMembership) ^
      const DeepCollectionEquality().hash(canViewNoWinCount) ^
      const DeepCollectionEquality().hash(canViewNotes) ^
      const DeepCollectionEquality().hash(revokeAt) ^
      runtimeType.hashCode;
}

extension $CustomerUserWriteRequestExtension on CustomerUserWriteRequest {
  CustomerUserWriteRequest copyWith({
    bool? canViewActivityParticipationCount,
    bool? canViewAddress,
    bool? canViewContact,
    bool? canViewMembership,
    bool? canViewNoWinCount,
    bool? canViewNotes,
    DateTime? revokeAt,
  }) {
    return CustomerUserWriteRequest(
      canViewActivityParticipationCount:
          canViewActivityParticipationCount ??
          this.canViewActivityParticipationCount,
      canViewAddress: canViewAddress ?? this.canViewAddress,
      canViewContact: canViewContact ?? this.canViewContact,
      canViewMembership: canViewMembership ?? this.canViewMembership,
      canViewNoWinCount: canViewNoWinCount ?? this.canViewNoWinCount,
      canViewNotes: canViewNotes ?? this.canViewNotes,
      revokeAt: revokeAt ?? this.revokeAt,
    );
  }

  CustomerUserWriteRequest copyWithWrapped({
    Wrapped<bool?>? canViewActivityParticipationCount,
    Wrapped<bool?>? canViewAddress,
    Wrapped<bool?>? canViewContact,
    Wrapped<bool?>? canViewMembership,
    Wrapped<bool?>? canViewNoWinCount,
    Wrapped<bool?>? canViewNotes,
    Wrapped<DateTime?>? revokeAt,
  }) {
    return CustomerUserWriteRequest(
      canViewActivityParticipationCount:
          (canViewActivityParticipationCount != null
          ? canViewActivityParticipationCount.value
          : this.canViewActivityParticipationCount),
      canViewAddress: (canViewAddress != null
          ? canViewAddress.value
          : this.canViewAddress),
      canViewContact: (canViewContact != null
          ? canViewContact.value
          : this.canViewContact),
      canViewMembership: (canViewMembership != null
          ? canViewMembership.value
          : this.canViewMembership),
      canViewNoWinCount: (canViewNoWinCount != null
          ? canViewNoWinCount.value
          : this.canViewNoWinCount),
      canViewNotes: (canViewNotes != null
          ? canViewNotes.value
          : this.canViewNotes),
      revokeAt: (revokeAt != null ? revokeAt.value : this.revokeAt),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class DailyItemCreateRequest {
  const DailyItemCreateRequest({
    required this.content,
    this.endTime,
    required this.startTime,
  });

  factory DailyItemCreateRequest.fromJson(Map<String, dynamic> json) =>
      _$DailyItemCreateRequestFromJson(json);

  static const toJsonFactory = _$DailyItemCreateRequestToJson;
  Map<String, dynamic> toJson() => _$DailyItemCreateRequestToJson(this);

  @JsonKey(name: 'content')
  final String content;
  @JsonKey(name: 'end_time')
  final DateTime? endTime;
  @JsonKey(name: 'start_time')
  final DateTime startTime;
  static const fromJsonFactory = _$DailyItemCreateRequestFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is DailyItemCreateRequest &&
            (identical(other.content, content) ||
                const DeepCollectionEquality().equals(
                  other.content,
                  content,
                )) &&
            (identical(other.endTime, endTime) ||
                const DeepCollectionEquality().equals(
                  other.endTime,
                  endTime,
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
      const DeepCollectionEquality().hash(content) ^
      const DeepCollectionEquality().hash(endTime) ^
      const DeepCollectionEquality().hash(startTime) ^
      runtimeType.hashCode;
}

extension $DailyItemCreateRequestExtension on DailyItemCreateRequest {
  DailyItemCreateRequest copyWith({
    String? content,
    DateTime? endTime,
    DateTime? startTime,
  }) {
    return DailyItemCreateRequest(
      content: content ?? this.content,
      endTime: endTime ?? this.endTime,
      startTime: startTime ?? this.startTime,
    );
  }

  DailyItemCreateRequest copyWithWrapped({
    Wrapped<String>? content,
    Wrapped<DateTime?>? endTime,
    Wrapped<DateTime>? startTime,
  }) {
    return DailyItemCreateRequest(
      content: (content != null ? content.value : this.content),
      endTime: (endTime != null ? endTime.value : this.endTime),
      startTime: (startTime != null ? startTime.value : this.startTime),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class DailyItemEditRequest {
  const DailyItemEditRequest({this.content, this.endTime, this.startTime});

  factory DailyItemEditRequest.fromJson(Map<String, dynamic> json) =>
      _$DailyItemEditRequestFromJson(json);

  static const toJsonFactory = _$DailyItemEditRequestToJson;
  Map<String, dynamic> toJson() => _$DailyItemEditRequestToJson(this);

  @JsonKey(name: 'content')
  final String? content;
  @JsonKey(name: 'end_time')
  final DateTime? endTime;
  @JsonKey(name: 'start_time')
  final DateTime? startTime;
  static const fromJsonFactory = _$DailyItemEditRequestFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is DailyItemEditRequest &&
            (identical(other.content, content) ||
                const DeepCollectionEquality().equals(
                  other.content,
                  content,
                )) &&
            (identical(other.endTime, endTime) ||
                const DeepCollectionEquality().equals(
                  other.endTime,
                  endTime,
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
      const DeepCollectionEquality().hash(content) ^
      const DeepCollectionEquality().hash(endTime) ^
      const DeepCollectionEquality().hash(startTime) ^
      runtimeType.hashCode;
}

extension $DailyItemEditRequestExtension on DailyItemEditRequest {
  DailyItemEditRequest copyWith({
    String? content,
    DateTime? endTime,
    DateTime? startTime,
  }) {
    return DailyItemEditRequest(
      content: content ?? this.content,
      endTime: endTime ?? this.endTime,
      startTime: startTime ?? this.startTime,
    );
  }

  DailyItemEditRequest copyWithWrapped({
    Wrapped<String?>? content,
    Wrapped<DateTime?>? endTime,
    Wrapped<DateTime?>? startTime,
  }) {
    return DailyItemEditRequest(
      content: (content != null ? content.value : this.content),
      endTime: (endTime != null ? endTime.value : this.endTime),
      startTime: (startTime != null ? startTime.value : this.startTime),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class DailyItemView {
  const DailyItemView({this.content, this.endTime, this.id, this.startTime});

  factory DailyItemView.fromJson(Map<String, dynamic> json) =>
      _$DailyItemViewFromJson(json);

  static const toJsonFactory = _$DailyItemViewToJson;
  Map<String, dynamic> toJson() => _$DailyItemViewToJson(this);

  @JsonKey(name: 'content')
  final String? content;
  @JsonKey(name: 'end_time')
  final DateTime? endTime;
  @JsonKey(name: 'id')
  final int? id;
  @JsonKey(name: 'start_time')
  final DateTime? startTime;
  static const fromJsonFactory = _$DailyItemViewFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is DailyItemView &&
            (identical(other.content, content) ||
                const DeepCollectionEquality().equals(
                  other.content,
                  content,
                )) &&
            (identical(other.endTime, endTime) ||
                const DeepCollectionEquality().equals(
                  other.endTime,
                  endTime,
                )) &&
            (identical(other.id, id) ||
                const DeepCollectionEquality().equals(other.id, id)) &&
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
      const DeepCollectionEquality().hash(content) ^
      const DeepCollectionEquality().hash(endTime) ^
      const DeepCollectionEquality().hash(id) ^
      const DeepCollectionEquality().hash(startTime) ^
      runtimeType.hashCode;
}

extension $DailyItemViewExtension on DailyItemView {
  DailyItemView copyWith({
    String? content,
    DateTime? endTime,
    int? id,
    DateTime? startTime,
  }) {
    return DailyItemView(
      content: content ?? this.content,
      endTime: endTime ?? this.endTime,
      id: id ?? this.id,
      startTime: startTime ?? this.startTime,
    );
  }

  DailyItemView copyWithWrapped({
    Wrapped<String?>? content,
    Wrapped<DateTime?>? endTime,
    Wrapped<int?>? id,
    Wrapped<DateTime?>? startTime,
  }) {
    return DailyItemView(
      content: (content != null ? content.value : this.content),
      endTime: (endTime != null ? endTime.value : this.endTime),
      id: (id != null ? id.value : this.id),
      startTime: (startTime != null ? startTime.value : this.startTime),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class DepartmentAssignment {
  const DepartmentAssignment({this.departmentId});

  factory DepartmentAssignment.fromJson(Map<String, dynamic> json) =>
      _$DepartmentAssignmentFromJson(json);

  static const toJsonFactory = _$DepartmentAssignmentToJson;
  Map<String, dynamic> toJson() => _$DepartmentAssignmentToJson(this);

  @JsonKey(name: 'departmentId')
  final int? departmentId;
  static const fromJsonFactory = _$DepartmentAssignmentFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is DepartmentAssignment &&
            (identical(other.departmentId, departmentId) ||
                const DeepCollectionEquality().equals(
                  other.departmentId,
                  departmentId,
                )));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(departmentId) ^ runtimeType.hashCode;
}

extension $DepartmentAssignmentExtension on DepartmentAssignment {
  DepartmentAssignment copyWith({int? departmentId}) {
    return DepartmentAssignment(
      departmentId: departmentId ?? this.departmentId,
    );
  }

  DepartmentAssignment copyWithWrapped({Wrapped<int?>? departmentId}) {
    return DepartmentAssignment(
      departmentId: (departmentId != null
          ? departmentId.value
          : this.departmentId),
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
class DepartmentListSummary {
  const DepartmentListSummary({
    this.deptId,
    this.deptName,
    this.leaderId,
    required this.restrictedBusiness,
  });

  factory DepartmentListSummary.fromJson(Map<String, dynamic> json) =>
      _$DepartmentListSummaryFromJson(json);

  static const toJsonFactory = _$DepartmentListSummaryToJson;
  Map<String, dynamic> toJson() => _$DepartmentListSummaryToJson(this);

  @JsonKey(name: 'deptId')
  final int? deptId;
  @JsonKey(name: 'deptName')
  final String? deptName;
  @JsonKey(name: 'leaderId')
  final int? leaderId;
  @JsonKey(name: 'restrictedBusiness')
  final bool restrictedBusiness;
  static const fromJsonFactory = _$DepartmentListSummaryFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is DepartmentListSummary &&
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
            (identical(other.restrictedBusiness, restrictedBusiness) ||
                const DeepCollectionEquality().equals(
                  other.restrictedBusiness,
                  restrictedBusiness,
                )));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(deptId) ^
      const DeepCollectionEquality().hash(deptName) ^
      const DeepCollectionEquality().hash(leaderId) ^
      const DeepCollectionEquality().hash(restrictedBusiness) ^
      runtimeType.hashCode;
}

extension $DepartmentListSummaryExtension on DepartmentListSummary {
  DepartmentListSummary copyWith({
    int? deptId,
    String? deptName,
    int? leaderId,
    bool? restrictedBusiness,
  }) {
    return DepartmentListSummary(
      deptId: deptId ?? this.deptId,
      deptName: deptName ?? this.deptName,
      leaderId: leaderId ?? this.leaderId,
      restrictedBusiness: restrictedBusiness ?? this.restrictedBusiness,
    );
  }

  DepartmentListSummary copyWithWrapped({
    Wrapped<int?>? deptId,
    Wrapped<String?>? deptName,
    Wrapped<int?>? leaderId,
    Wrapped<bool>? restrictedBusiness,
  }) {
    return DepartmentListSummary(
      deptId: (deptId != null ? deptId.value : this.deptId),
      deptName: (deptName != null ? deptName.value : this.deptName),
      leaderId: (leaderId != null ? leaderId.value : this.leaderId),
      restrictedBusiness: (restrictedBusiness != null
          ? restrictedBusiness.value
          : this.restrictedBusiness),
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
class Detail {
  const Detail({
    this.avatarUrl,
    this.birthday,
    this.createdAt,
    this.department,
    this.email,
    this.employmentDays,
    this.employmentDuration,
    this.idCard,
    this.mbti,
    this.phone,
    this.position,
    this.realName,
    this.status,
    this.team,
    this.updatedAt,
    this.userId,
    this.username,
  });

  factory Detail.fromJson(Map<String, dynamic> json) => _$DetailFromJson(json);

  static const toJsonFactory = _$DetailToJson;
  Map<String, dynamic> toJson() => _$DetailToJson(this);

  @JsonKey(name: 'avatarUrl')
  final String? avatarUrl;
  @JsonKey(name: 'birthday', toJson: _dateToJson)
  final DateTime? birthday;
  @JsonKey(name: 'createdAt')
  final DateTime? createdAt;
  @JsonKey(name: 'department')
  final DepartmentSummary? department;
  @JsonKey(name: 'email')
  final String? email;
  @JsonKey(name: 'employmentDays')
  final int? employmentDays;
  @JsonKey(name: 'employmentDuration')
  final String? employmentDuration;
  @JsonKey(name: 'idCard')
  final String? idCard;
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
  @JsonKey(name: 'team')
  final TeamSummary? team;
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
            (identical(other.avatarUrl, avatarUrl) ||
                const DeepCollectionEquality().equals(
                  other.avatarUrl,
                  avatarUrl,
                )) &&
            (identical(other.birthday, birthday) ||
                const DeepCollectionEquality().equals(
                  other.birthday,
                  birthday,
                )) &&
            (identical(other.createdAt, createdAt) ||
                const DeepCollectionEquality().equals(
                  other.createdAt,
                  createdAt,
                )) &&
            (identical(other.department, department) ||
                const DeepCollectionEquality().equals(
                  other.department,
                  department,
                )) &&
            (identical(other.email, email) ||
                const DeepCollectionEquality().equals(other.email, email)) &&
            (identical(other.employmentDays, employmentDays) ||
                const DeepCollectionEquality().equals(
                  other.employmentDays,
                  employmentDays,
                )) &&
            (identical(other.employmentDuration, employmentDuration) ||
                const DeepCollectionEquality().equals(
                  other.employmentDuration,
                  employmentDuration,
                )) &&
            (identical(other.idCard, idCard) ||
                const DeepCollectionEquality().equals(other.idCard, idCard)) &&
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
            (identical(other.team, team) ||
                const DeepCollectionEquality().equals(other.team, team)) &&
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
      const DeepCollectionEquality().hash(avatarUrl) ^
      const DeepCollectionEquality().hash(birthday) ^
      const DeepCollectionEquality().hash(createdAt) ^
      const DeepCollectionEquality().hash(department) ^
      const DeepCollectionEquality().hash(email) ^
      const DeepCollectionEquality().hash(employmentDays) ^
      const DeepCollectionEquality().hash(employmentDuration) ^
      const DeepCollectionEquality().hash(idCard) ^
      const DeepCollectionEquality().hash(mbti) ^
      const DeepCollectionEquality().hash(phone) ^
      const DeepCollectionEquality().hash(position) ^
      const DeepCollectionEquality().hash(realName) ^
      const DeepCollectionEquality().hash(status) ^
      const DeepCollectionEquality().hash(team) ^
      const DeepCollectionEquality().hash(updatedAt) ^
      const DeepCollectionEquality().hash(userId) ^
      const DeepCollectionEquality().hash(username) ^
      runtimeType.hashCode;
}

extension $DetailExtension on Detail {
  Detail copyWith({
    String? avatarUrl,
    DateTime? birthday,
    DateTime? createdAt,
    DepartmentSummary? department,
    String? email,
    int? employmentDays,
    String? employmentDuration,
    String? idCard,
    String? mbti,
    String? phone,
    String? position,
    String? realName,
    String? status,
    TeamSummary? team,
    DateTime? updatedAt,
    int? userId,
    String? username,
  }) {
    return Detail(
      avatarUrl: avatarUrl ?? this.avatarUrl,
      birthday: birthday ?? this.birthday,
      createdAt: createdAt ?? this.createdAt,
      department: department ?? this.department,
      email: email ?? this.email,
      employmentDays: employmentDays ?? this.employmentDays,
      employmentDuration: employmentDuration ?? this.employmentDuration,
      idCard: idCard ?? this.idCard,
      mbti: mbti ?? this.mbti,
      phone: phone ?? this.phone,
      position: position ?? this.position,
      realName: realName ?? this.realName,
      status: status ?? this.status,
      team: team ?? this.team,
      updatedAt: updatedAt ?? this.updatedAt,
      userId: userId ?? this.userId,
      username: username ?? this.username,
    );
  }

  Detail copyWithWrapped({
    Wrapped<String?>? avatarUrl,
    Wrapped<DateTime?>? birthday,
    Wrapped<DateTime?>? createdAt,
    Wrapped<DepartmentSummary?>? department,
    Wrapped<String?>? email,
    Wrapped<int?>? employmentDays,
    Wrapped<String?>? employmentDuration,
    Wrapped<String?>? idCard,
    Wrapped<String?>? mbti,
    Wrapped<String?>? phone,
    Wrapped<String?>? position,
    Wrapped<String?>? realName,
    Wrapped<String?>? status,
    Wrapped<TeamSummary?>? team,
    Wrapped<DateTime?>? updatedAt,
    Wrapped<int?>? userId,
    Wrapped<String?>? username,
  }) {
    return Detail(
      avatarUrl: (avatarUrl != null ? avatarUrl.value : this.avatarUrl),
      birthday: (birthday != null ? birthday.value : this.birthday),
      createdAt: (createdAt != null ? createdAt.value : this.createdAt),
      department: (department != null ? department.value : this.department),
      email: (email != null ? email.value : this.email),
      employmentDays: (employmentDays != null
          ? employmentDays.value
          : this.employmentDays),
      employmentDuration: (employmentDuration != null
          ? employmentDuration.value
          : this.employmentDuration),
      idCard: (idCard != null ? idCard.value : this.idCard),
      mbti: (mbti != null ? mbti.value : this.mbti),
      phone: (phone != null ? phone.value : this.phone),
      position: (position != null ? position.value : this.position),
      realName: (realName != null ? realName.value : this.realName),
      status: (status != null ? status.value : this.status),
      team: (team != null ? team.value : this.team),
      updatedAt: (updatedAt != null ? updatedAt.value : this.updatedAt),
      userId: (userId != null ? userId.value : this.userId),
      username: (username != null ? username.value : this.username),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class EmployeeContractCreateRequest {
  const EmployeeContractCreateRequest({
    required this.contractNo,
    this.endsOn,
    required this.salary,
    required this.signedOn,
    required this.startsOn,
    required this.termType,
    required this.uploadReceipt,
  });

  factory EmployeeContractCreateRequest.fromJson(Map<String, dynamic> json) =>
      _$EmployeeContractCreateRequestFromJson(json);

  static const toJsonFactory = _$EmployeeContractCreateRequestToJson;
  Map<String, dynamic> toJson() => _$EmployeeContractCreateRequestToJson(this);

  @JsonKey(name: 'contractNo')
  final String contractNo;
  @JsonKey(name: 'endsOn', toJson: _dateToJson)
  final DateTime? endsOn;
  @JsonKey(name: 'salary')
  final String salary;
  @JsonKey(name: 'signedOn', toJson: _dateToJson)
  final DateTime signedOn;
  @JsonKey(name: 'startsOn', toJson: _dateToJson)
  final DateTime startsOn;
  @JsonKey(name: 'termType')
  final String termType;
  @JsonKey(name: 'uploadReceipt')
  final String uploadReceipt;
  static const fromJsonFactory = _$EmployeeContractCreateRequestFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is EmployeeContractCreateRequest &&
            (identical(other.contractNo, contractNo) ||
                const DeepCollectionEquality().equals(
                  other.contractNo,
                  contractNo,
                )) &&
            (identical(other.endsOn, endsOn) ||
                const DeepCollectionEquality().equals(other.endsOn, endsOn)) &&
            (identical(other.salary, salary) ||
                const DeepCollectionEquality().equals(other.salary, salary)) &&
            (identical(other.signedOn, signedOn) ||
                const DeepCollectionEquality().equals(
                  other.signedOn,
                  signedOn,
                )) &&
            (identical(other.startsOn, startsOn) ||
                const DeepCollectionEquality().equals(
                  other.startsOn,
                  startsOn,
                )) &&
            (identical(other.termType, termType) ||
                const DeepCollectionEquality().equals(
                  other.termType,
                  termType,
                )) &&
            (identical(other.uploadReceipt, uploadReceipt) ||
                const DeepCollectionEquality().equals(
                  other.uploadReceipt,
                  uploadReceipt,
                )));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(contractNo) ^
      const DeepCollectionEquality().hash(endsOn) ^
      const DeepCollectionEquality().hash(salary) ^
      const DeepCollectionEquality().hash(signedOn) ^
      const DeepCollectionEquality().hash(startsOn) ^
      const DeepCollectionEquality().hash(termType) ^
      const DeepCollectionEquality().hash(uploadReceipt) ^
      runtimeType.hashCode;
}

extension $EmployeeContractCreateRequestExtension
    on EmployeeContractCreateRequest {
  EmployeeContractCreateRequest copyWith({
    String? contractNo,
    DateTime? endsOn,
    String? salary,
    DateTime? signedOn,
    DateTime? startsOn,
    String? termType,
    String? uploadReceipt,
  }) {
    return EmployeeContractCreateRequest(
      contractNo: contractNo ?? this.contractNo,
      endsOn: endsOn ?? this.endsOn,
      salary: salary ?? this.salary,
      signedOn: signedOn ?? this.signedOn,
      startsOn: startsOn ?? this.startsOn,
      termType: termType ?? this.termType,
      uploadReceipt: uploadReceipt ?? this.uploadReceipt,
    );
  }

  EmployeeContractCreateRequest copyWithWrapped({
    Wrapped<String>? contractNo,
    Wrapped<DateTime?>? endsOn,
    Wrapped<String>? salary,
    Wrapped<DateTime>? signedOn,
    Wrapped<DateTime>? startsOn,
    Wrapped<String>? termType,
    Wrapped<String>? uploadReceipt,
  }) {
    return EmployeeContractCreateRequest(
      contractNo: (contractNo != null ? contractNo.value : this.contractNo),
      endsOn: (endsOn != null ? endsOn.value : this.endsOn),
      salary: (salary != null ? salary.value : this.salary),
      signedOn: (signedOn != null ? signedOn.value : this.signedOn),
      startsOn: (startsOn != null ? startsOn.value : this.startsOn),
      termType: (termType != null ? termType.value : this.termType),
      uploadReceipt: (uploadReceipt != null
          ? uploadReceipt.value
          : this.uploadReceipt),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class EmployeeContractDisableResult {
  const EmployeeContractDisableResult({this.contractId, this.disabledAt});

  factory EmployeeContractDisableResult.fromJson(Map<String, dynamic> json) =>
      _$EmployeeContractDisableResultFromJson(json);

  static const toJsonFactory = _$EmployeeContractDisableResultToJson;
  Map<String, dynamic> toJson() => _$EmployeeContractDisableResultToJson(this);

  @JsonKey(name: 'contractId')
  final int? contractId;
  @JsonKey(name: 'disabledAt')
  final DateTime? disabledAt;
  static const fromJsonFactory = _$EmployeeContractDisableResultFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is EmployeeContractDisableResult &&
            (identical(other.contractId, contractId) ||
                const DeepCollectionEquality().equals(
                  other.contractId,
                  contractId,
                )) &&
            (identical(other.disabledAt, disabledAt) ||
                const DeepCollectionEquality().equals(
                  other.disabledAt,
                  disabledAt,
                )));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(contractId) ^
      const DeepCollectionEquality().hash(disabledAt) ^
      runtimeType.hashCode;
}

extension $EmployeeContractDisableResultExtension
    on EmployeeContractDisableResult {
  EmployeeContractDisableResult copyWith({
    int? contractId,
    DateTime? disabledAt,
  }) {
    return EmployeeContractDisableResult(
      contractId: contractId ?? this.contractId,
      disabledAt: disabledAt ?? this.disabledAt,
    );
  }

  EmployeeContractDisableResult copyWithWrapped({
    Wrapped<int?>? contractId,
    Wrapped<DateTime?>? disabledAt,
  }) {
    return EmployeeContractDisableResult(
      contractId: (contractId != null ? contractId.value : this.contractId),
      disabledAt: (disabledAt != null ? disabledAt.value : this.disabledAt),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class EmployeeContractItem {
  const EmployeeContractItem({
    this.attachmentName,
    this.contractId,
    this.contractNo,
    this.daysRemaining,
    this.disabledAt,
    this.downloadPath,
    this.endsOn,
    this.salary,
    this.signedOn,
    this.startsOn,
    this.status,
    this.termType,
    this.userId,
  });

  factory EmployeeContractItem.fromJson(Map<String, dynamic> json) =>
      _$EmployeeContractItemFromJson(json);

  static const toJsonFactory = _$EmployeeContractItemToJson;
  Map<String, dynamic> toJson() => _$EmployeeContractItemToJson(this);

  @JsonKey(name: 'attachmentName')
  final String? attachmentName;
  @JsonKey(name: 'contractId')
  final int? contractId;
  @JsonKey(name: 'contractNo')
  final String? contractNo;
  @JsonKey(name: 'daysRemaining')
  final int? daysRemaining;
  @JsonKey(name: 'disabledAt')
  final DateTime? disabledAt;
  @JsonKey(name: 'downloadPath')
  final String? downloadPath;
  @JsonKey(name: 'endsOn', toJson: _dateToJson)
  final DateTime? endsOn;
  @JsonKey(name: 'salary')
  final String? salary;
  @JsonKey(name: 'signedOn', toJson: _dateToJson)
  final DateTime? signedOn;
  @JsonKey(name: 'startsOn', toJson: _dateToJson)
  final DateTime? startsOn;
  @JsonKey(name: 'status')
  final String? status;
  @JsonKey(name: 'termType')
  final String? termType;
  @JsonKey(name: 'userId')
  final int? userId;
  static const fromJsonFactory = _$EmployeeContractItemFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is EmployeeContractItem &&
            (identical(other.attachmentName, attachmentName) ||
                const DeepCollectionEquality().equals(
                  other.attachmentName,
                  attachmentName,
                )) &&
            (identical(other.contractId, contractId) ||
                const DeepCollectionEquality().equals(
                  other.contractId,
                  contractId,
                )) &&
            (identical(other.contractNo, contractNo) ||
                const DeepCollectionEquality().equals(
                  other.contractNo,
                  contractNo,
                )) &&
            (identical(other.daysRemaining, daysRemaining) ||
                const DeepCollectionEquality().equals(
                  other.daysRemaining,
                  daysRemaining,
                )) &&
            (identical(other.disabledAt, disabledAt) ||
                const DeepCollectionEquality().equals(
                  other.disabledAt,
                  disabledAt,
                )) &&
            (identical(other.downloadPath, downloadPath) ||
                const DeepCollectionEquality().equals(
                  other.downloadPath,
                  downloadPath,
                )) &&
            (identical(other.endsOn, endsOn) ||
                const DeepCollectionEquality().equals(other.endsOn, endsOn)) &&
            (identical(other.salary, salary) ||
                const DeepCollectionEquality().equals(other.salary, salary)) &&
            (identical(other.signedOn, signedOn) ||
                const DeepCollectionEquality().equals(
                  other.signedOn,
                  signedOn,
                )) &&
            (identical(other.startsOn, startsOn) ||
                const DeepCollectionEquality().equals(
                  other.startsOn,
                  startsOn,
                )) &&
            (identical(other.status, status) ||
                const DeepCollectionEquality().equals(other.status, status)) &&
            (identical(other.termType, termType) ||
                const DeepCollectionEquality().equals(
                  other.termType,
                  termType,
                )) &&
            (identical(other.userId, userId) ||
                const DeepCollectionEquality().equals(other.userId, userId)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(attachmentName) ^
      const DeepCollectionEquality().hash(contractId) ^
      const DeepCollectionEquality().hash(contractNo) ^
      const DeepCollectionEquality().hash(daysRemaining) ^
      const DeepCollectionEquality().hash(disabledAt) ^
      const DeepCollectionEquality().hash(downloadPath) ^
      const DeepCollectionEquality().hash(endsOn) ^
      const DeepCollectionEquality().hash(salary) ^
      const DeepCollectionEquality().hash(signedOn) ^
      const DeepCollectionEquality().hash(startsOn) ^
      const DeepCollectionEquality().hash(status) ^
      const DeepCollectionEquality().hash(termType) ^
      const DeepCollectionEquality().hash(userId) ^
      runtimeType.hashCode;
}

extension $EmployeeContractItemExtension on EmployeeContractItem {
  EmployeeContractItem copyWith({
    String? attachmentName,
    int? contractId,
    String? contractNo,
    int? daysRemaining,
    DateTime? disabledAt,
    String? downloadPath,
    DateTime? endsOn,
    String? salary,
    DateTime? signedOn,
    DateTime? startsOn,
    String? status,
    String? termType,
    int? userId,
  }) {
    return EmployeeContractItem(
      attachmentName: attachmentName ?? this.attachmentName,
      contractId: contractId ?? this.contractId,
      contractNo: contractNo ?? this.contractNo,
      daysRemaining: daysRemaining ?? this.daysRemaining,
      disabledAt: disabledAt ?? this.disabledAt,
      downloadPath: downloadPath ?? this.downloadPath,
      endsOn: endsOn ?? this.endsOn,
      salary: salary ?? this.salary,
      signedOn: signedOn ?? this.signedOn,
      startsOn: startsOn ?? this.startsOn,
      status: status ?? this.status,
      termType: termType ?? this.termType,
      userId: userId ?? this.userId,
    );
  }

  EmployeeContractItem copyWithWrapped({
    Wrapped<String?>? attachmentName,
    Wrapped<int?>? contractId,
    Wrapped<String?>? contractNo,
    Wrapped<int?>? daysRemaining,
    Wrapped<DateTime?>? disabledAt,
    Wrapped<String?>? downloadPath,
    Wrapped<DateTime?>? endsOn,
    Wrapped<String?>? salary,
    Wrapped<DateTime?>? signedOn,
    Wrapped<DateTime?>? startsOn,
    Wrapped<String?>? status,
    Wrapped<String?>? termType,
    Wrapped<int?>? userId,
  }) {
    return EmployeeContractItem(
      attachmentName: (attachmentName != null
          ? attachmentName.value
          : this.attachmentName),
      contractId: (contractId != null ? contractId.value : this.contractId),
      contractNo: (contractNo != null ? contractNo.value : this.contractNo),
      daysRemaining: (daysRemaining != null
          ? daysRemaining.value
          : this.daysRemaining),
      disabledAt: (disabledAt != null ? disabledAt.value : this.disabledAt),
      downloadPath: (downloadPath != null
          ? downloadPath.value
          : this.downloadPath),
      endsOn: (endsOn != null ? endsOn.value : this.endsOn),
      salary: (salary != null ? salary.value : this.salary),
      signedOn: (signedOn != null ? signedOn.value : this.signedOn),
      startsOn: (startsOn != null ? startsOn.value : this.startsOn),
      status: (status != null ? status.value : this.status),
      termType: (termType != null ? termType.value : this.termType),
      userId: (userId != null ? userId.value : this.userId),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class EmployeeContractPage {
  const EmployeeContractPage({
    this.asOfDate,
    this.defaultContractId,
    this.items,
    this.page,
    this.size,
    this.total,
  });

  factory EmployeeContractPage.fromJson(Map<String, dynamic> json) =>
      _$EmployeeContractPageFromJson(json);

  static const toJsonFactory = _$EmployeeContractPageToJson;
  Map<String, dynamic> toJson() => _$EmployeeContractPageToJson(this);

  @JsonKey(name: 'asOfDate', toJson: _dateToJson)
  final DateTime? asOfDate;
  @JsonKey(name: 'defaultContractId')
  final int? defaultContractId;
  @JsonKey(name: 'items', defaultValue: <EmployeeContractItem>[])
  final List<EmployeeContractItem>? items;
  @JsonKey(name: 'page')
  final int? page;
  @JsonKey(name: 'size')
  final int? size;
  @JsonKey(name: 'total')
  final int? total;
  static const fromJsonFactory = _$EmployeeContractPageFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is EmployeeContractPage &&
            (identical(other.asOfDate, asOfDate) ||
                const DeepCollectionEquality().equals(
                  other.asOfDate,
                  asOfDate,
                )) &&
            (identical(other.defaultContractId, defaultContractId) ||
                const DeepCollectionEquality().equals(
                  other.defaultContractId,
                  defaultContractId,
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
      const DeepCollectionEquality().hash(asOfDate) ^
      const DeepCollectionEquality().hash(defaultContractId) ^
      const DeepCollectionEquality().hash(items) ^
      const DeepCollectionEquality().hash(page) ^
      const DeepCollectionEquality().hash(size) ^
      const DeepCollectionEquality().hash(total) ^
      runtimeType.hashCode;
}

extension $EmployeeContractPageExtension on EmployeeContractPage {
  EmployeeContractPage copyWith({
    DateTime? asOfDate,
    int? defaultContractId,
    List<EmployeeContractItem>? items,
    int? page,
    int? size,
    int? total,
  }) {
    return EmployeeContractPage(
      asOfDate: asOfDate ?? this.asOfDate,
      defaultContractId: defaultContractId ?? this.defaultContractId,
      items: items ?? this.items,
      page: page ?? this.page,
      size: size ?? this.size,
      total: total ?? this.total,
    );
  }

  EmployeeContractPage copyWithWrapped({
    Wrapped<DateTime?>? asOfDate,
    Wrapped<int?>? defaultContractId,
    Wrapped<List<EmployeeContractItem>?>? items,
    Wrapped<int?>? page,
    Wrapped<int?>? size,
    Wrapped<int?>? total,
  }) {
    return EmployeeContractPage(
      asOfDate: (asOfDate != null ? asOfDate.value : this.asOfDate),
      defaultContractId: (defaultContractId != null
          ? defaultContractId.value
          : this.defaultContractId),
      items: (items != null ? items.value : this.items),
      page: (page != null ? page.value : this.page),
      size: (size != null ? size.value : this.size),
      total: (total != null ? total.value : this.total),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class EmployeeContractRecognition {
  const EmployeeContractRecognition({
    this.endsOn,
    this.idCard,
    this.name,
    this.phone,
    this.salary,
    this.startsOn,
  });

  factory EmployeeContractRecognition.fromJson(Map<String, dynamic> json) =>
      _$EmployeeContractRecognitionFromJson(json);

  static const toJsonFactory = _$EmployeeContractRecognitionToJson;
  Map<String, dynamic> toJson() => _$EmployeeContractRecognitionToJson(this);

  @JsonKey(name: 'endsOn', toJson: _dateToJson)
  final DateTime? endsOn;
  @JsonKey(name: 'idCard')
  final String? idCard;
  @JsonKey(name: 'name')
  final String? name;
  @JsonKey(name: 'phone')
  final String? phone;
  @JsonKey(name: 'salary')
  final String? salary;
  @JsonKey(name: 'startsOn', toJson: _dateToJson)
  final DateTime? startsOn;
  static const fromJsonFactory = _$EmployeeContractRecognitionFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is EmployeeContractRecognition &&
            (identical(other.endsOn, endsOn) ||
                const DeepCollectionEquality().equals(other.endsOn, endsOn)) &&
            (identical(other.idCard, idCard) ||
                const DeepCollectionEquality().equals(other.idCard, idCard)) &&
            (identical(other.name, name) ||
                const DeepCollectionEquality().equals(other.name, name)) &&
            (identical(other.phone, phone) ||
                const DeepCollectionEquality().equals(other.phone, phone)) &&
            (identical(other.salary, salary) ||
                const DeepCollectionEquality().equals(other.salary, salary)) &&
            (identical(other.startsOn, startsOn) ||
                const DeepCollectionEquality().equals(
                  other.startsOn,
                  startsOn,
                )));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(endsOn) ^
      const DeepCollectionEquality().hash(idCard) ^
      const DeepCollectionEquality().hash(name) ^
      const DeepCollectionEquality().hash(phone) ^
      const DeepCollectionEquality().hash(salary) ^
      const DeepCollectionEquality().hash(startsOn) ^
      runtimeType.hashCode;
}

extension $EmployeeContractRecognitionExtension on EmployeeContractRecognition {
  EmployeeContractRecognition copyWith({
    DateTime? endsOn,
    String? idCard,
    String? name,
    String? phone,
    String? salary,
    DateTime? startsOn,
  }) {
    return EmployeeContractRecognition(
      endsOn: endsOn ?? this.endsOn,
      idCard: idCard ?? this.idCard,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      salary: salary ?? this.salary,
      startsOn: startsOn ?? this.startsOn,
    );
  }

  EmployeeContractRecognition copyWithWrapped({
    Wrapped<DateTime?>? endsOn,
    Wrapped<String?>? idCard,
    Wrapped<String?>? name,
    Wrapped<String?>? phone,
    Wrapped<String?>? salary,
    Wrapped<DateTime?>? startsOn,
  }) {
    return EmployeeContractRecognition(
      endsOn: (endsOn != null ? endsOn.value : this.endsOn),
      idCard: (idCard != null ? idCard.value : this.idCard),
      name: (name != null ? name.value : this.name),
      phone: (phone != null ? phone.value : this.phone),
      salary: (salary != null ? salary.value : this.salary),
      startsOn: (startsOn != null ? startsOn.value : this.startsOn),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class EmployeeContractRecognitionRequest {
  const EmployeeContractRecognitionRequest({required this.uploadReceipt});

  factory EmployeeContractRecognitionRequest.fromJson(
    Map<String, dynamic> json,
  ) => _$EmployeeContractRecognitionRequestFromJson(json);

  static const toJsonFactory = _$EmployeeContractRecognitionRequestToJson;
  Map<String, dynamic> toJson() =>
      _$EmployeeContractRecognitionRequestToJson(this);

  @JsonKey(name: 'uploadReceipt')
  final String uploadReceipt;
  static const fromJsonFactory = _$EmployeeContractRecognitionRequestFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is EmployeeContractRecognitionRequest &&
            (identical(other.uploadReceipt, uploadReceipt) ||
                const DeepCollectionEquality().equals(
                  other.uploadReceipt,
                  uploadReceipt,
                )));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(uploadReceipt) ^ runtimeType.hashCode;
}

extension $EmployeeContractRecognitionRequestExtension
    on EmployeeContractRecognitionRequest {
  EmployeeContractRecognitionRequest copyWith({String? uploadReceipt}) {
    return EmployeeContractRecognitionRequest(
      uploadReceipt: uploadReceipt ?? this.uploadReceipt,
    );
  }

  EmployeeContractRecognitionRequest copyWithWrapped({
    Wrapped<String>? uploadReceipt,
  }) {
    return EmployeeContractRecognitionRequest(
      uploadReceipt: (uploadReceipt != null
          ? uploadReceipt.value
          : this.uploadReceipt),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class EmployeeContractReminderItem {
  const EmployeeContractReminderItem({
    this.contractId,
    this.daysRemaining,
    this.kind,
    this.userId,
  });

  factory EmployeeContractReminderItem.fromJson(Map<String, dynamic> json) =>
      _$EmployeeContractReminderItemFromJson(json);

  static const toJsonFactory = _$EmployeeContractReminderItemToJson;
  Map<String, dynamic> toJson() => _$EmployeeContractReminderItemToJson(this);

  @JsonKey(name: 'contractId')
  final int? contractId;
  @JsonKey(name: 'daysRemaining')
  final int? daysRemaining;
  @JsonKey(
    name: 'kind',
    toJson: employeeContractReminderItemKindNullableToJson,
    fromJson: employeeContractReminderItemKindNullableFromJson,
  )
  final enums.EmployeeContractReminderItemKind? kind;
  @JsonKey(name: 'userId')
  final int? userId;
  static const fromJsonFactory = _$EmployeeContractReminderItemFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is EmployeeContractReminderItem &&
            (identical(other.contractId, contractId) ||
                const DeepCollectionEquality().equals(
                  other.contractId,
                  contractId,
                )) &&
            (identical(other.daysRemaining, daysRemaining) ||
                const DeepCollectionEquality().equals(
                  other.daysRemaining,
                  daysRemaining,
                )) &&
            (identical(other.kind, kind) ||
                const DeepCollectionEquality().equals(other.kind, kind)) &&
            (identical(other.userId, userId) ||
                const DeepCollectionEquality().equals(other.userId, userId)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(contractId) ^
      const DeepCollectionEquality().hash(daysRemaining) ^
      const DeepCollectionEquality().hash(kind) ^
      const DeepCollectionEquality().hash(userId) ^
      runtimeType.hashCode;
}

extension $EmployeeContractReminderItemExtension
    on EmployeeContractReminderItem {
  EmployeeContractReminderItem copyWith({
    int? contractId,
    int? daysRemaining,
    enums.EmployeeContractReminderItemKind? kind,
    int? userId,
  }) {
    return EmployeeContractReminderItem(
      contractId: contractId ?? this.contractId,
      daysRemaining: daysRemaining ?? this.daysRemaining,
      kind: kind ?? this.kind,
      userId: userId ?? this.userId,
    );
  }

  EmployeeContractReminderItem copyWithWrapped({
    Wrapped<int?>? contractId,
    Wrapped<int?>? daysRemaining,
    Wrapped<enums.EmployeeContractReminderItemKind?>? kind,
    Wrapped<int?>? userId,
  }) {
    return EmployeeContractReminderItem(
      contractId: (contractId != null ? contractId.value : this.contractId),
      daysRemaining: (daysRemaining != null
          ? daysRemaining.value
          : this.daysRemaining),
      kind: (kind != null ? kind.value : this.kind),
      userId: (userId != null ? userId.value : this.userId),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class EmployeeContractReminderQuery {
  const EmployeeContractReminderQuery({this.userIds});

  factory EmployeeContractReminderQuery.fromJson(Map<String, dynamic> json) =>
      _$EmployeeContractReminderQueryFromJson(json);

  static const toJsonFactory = _$EmployeeContractReminderQueryToJson;
  Map<String, dynamic> toJson() => _$EmployeeContractReminderQueryToJson(this);

  @JsonKey(name: 'userIds', defaultValue: <int>[])
  final List<int>? userIds;
  static const fromJsonFactory = _$EmployeeContractReminderQueryFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is EmployeeContractReminderQuery &&
            (identical(other.userIds, userIds) ||
                const DeepCollectionEquality().equals(other.userIds, userIds)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(userIds) ^ runtimeType.hashCode;
}

extension $EmployeeContractReminderQueryExtension
    on EmployeeContractReminderQuery {
  EmployeeContractReminderQuery copyWith({List<int>? userIds}) {
    return EmployeeContractReminderQuery(userIds: userIds ?? this.userIds);
  }

  EmployeeContractReminderQuery copyWithWrapped({
    Wrapped<List<int>?>? userIds,
  }) {
    return EmployeeContractReminderQuery(
      userIds: (userIds != null ? userIds.value : this.userIds),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class EmployeeContractReminderResponse {
  const EmployeeContractReminderResponse({this.asOfDate, this.items});

  factory EmployeeContractReminderResponse.fromJson(
    Map<String, dynamic> json,
  ) => _$EmployeeContractReminderResponseFromJson(json);

  static const toJsonFactory = _$EmployeeContractReminderResponseToJson;
  Map<String, dynamic> toJson() =>
      _$EmployeeContractReminderResponseToJson(this);

  @JsonKey(name: 'asOfDate', toJson: _dateToJson)
  final DateTime? asOfDate;
  @JsonKey(name: 'items', defaultValue: <EmployeeContractReminderItem>[])
  final List<EmployeeContractReminderItem>? items;
  static const fromJsonFactory = _$EmployeeContractReminderResponseFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is EmployeeContractReminderResponse &&
            (identical(other.asOfDate, asOfDate) ||
                const DeepCollectionEquality().equals(
                  other.asOfDate,
                  asOfDate,
                )) &&
            (identical(other.items, items) ||
                const DeepCollectionEquality().equals(other.items, items)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(asOfDate) ^
      const DeepCollectionEquality().hash(items) ^
      runtimeType.hashCode;
}

extension $EmployeeContractReminderResponseExtension
    on EmployeeContractReminderResponse {
  EmployeeContractReminderResponse copyWith({
    DateTime? asOfDate,
    List<EmployeeContractReminderItem>? items,
  }) {
    return EmployeeContractReminderResponse(
      asOfDate: asOfDate ?? this.asOfDate,
      items: items ?? this.items,
    );
  }

  EmployeeContractReminderResponse copyWithWrapped({
    Wrapped<DateTime?>? asOfDate,
    Wrapped<List<EmployeeContractReminderItem>?>? items,
  }) {
    return EmployeeContractReminderResponse(
      asOfDate: (asOfDate != null ? asOfDate.value : this.asOfDate),
      items: (items != null ? items.value : this.items),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class EmployeeContractUpload {
  const EmployeeContractUpload({
    this.expiresAt,
    this.fileName,
    this.size,
    this.uploadReceipt,
  });

  factory EmployeeContractUpload.fromJson(Map<String, dynamic> json) =>
      _$EmployeeContractUploadFromJson(json);

  static const toJsonFactory = _$EmployeeContractUploadToJson;
  Map<String, dynamic> toJson() => _$EmployeeContractUploadToJson(this);

  @JsonKey(name: 'expiresAt')
  final DateTime? expiresAt;
  @JsonKey(name: 'fileName')
  final String? fileName;
  @JsonKey(name: 'size')
  final int? size;
  @JsonKey(name: 'uploadReceipt')
  final String? uploadReceipt;
  static const fromJsonFactory = _$EmployeeContractUploadFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is EmployeeContractUpload &&
            (identical(other.expiresAt, expiresAt) ||
                const DeepCollectionEquality().equals(
                  other.expiresAt,
                  expiresAt,
                )) &&
            (identical(other.fileName, fileName) ||
                const DeepCollectionEquality().equals(
                  other.fileName,
                  fileName,
                )) &&
            (identical(other.size, size) ||
                const DeepCollectionEquality().equals(other.size, size)) &&
            (identical(other.uploadReceipt, uploadReceipt) ||
                const DeepCollectionEquality().equals(
                  other.uploadReceipt,
                  uploadReceipt,
                )));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(expiresAt) ^
      const DeepCollectionEquality().hash(fileName) ^
      const DeepCollectionEquality().hash(size) ^
      const DeepCollectionEquality().hash(uploadReceipt) ^
      runtimeType.hashCode;
}

extension $EmployeeContractUploadExtension on EmployeeContractUpload {
  EmployeeContractUpload copyWith({
    DateTime? expiresAt,
    String? fileName,
    int? size,
    String? uploadReceipt,
  }) {
    return EmployeeContractUpload(
      expiresAt: expiresAt ?? this.expiresAt,
      fileName: fileName ?? this.fileName,
      size: size ?? this.size,
      uploadReceipt: uploadReceipt ?? this.uploadReceipt,
    );
  }

  EmployeeContractUpload copyWithWrapped({
    Wrapped<DateTime?>? expiresAt,
    Wrapped<String?>? fileName,
    Wrapped<int?>? size,
    Wrapped<String?>? uploadReceipt,
  }) {
    return EmployeeContractUpload(
      expiresAt: (expiresAt != null ? expiresAt.value : this.expiresAt),
      fileName: (fileName != null ? fileName.value : this.fileName),
      size: (size != null ? size.value : this.size),
      uploadReceipt: (uploadReceipt != null
          ? uploadReceipt.value
          : this.uploadReceipt),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class Entry {
  const Entry({required this.displayOrder, required this.taskId});

  factory Entry.fromJson(Map<String, dynamic> json) => _$EntryFromJson(json);

  static const toJsonFactory = _$EntryToJson;
  Map<String, dynamic> toJson() => _$EntryToJson(this);

  @JsonKey(name: 'displayOrder')
  final int displayOrder;
  @JsonKey(name: 'taskId')
  final int taskId;
  static const fromJsonFactory = _$EntryFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is Entry &&
            (identical(other.displayOrder, displayOrder) ||
                const DeepCollectionEquality().equals(
                  other.displayOrder,
                  displayOrder,
                )) &&
            (identical(other.taskId, taskId) ||
                const DeepCollectionEquality().equals(other.taskId, taskId)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(displayOrder) ^
      const DeepCollectionEquality().hash(taskId) ^
      runtimeType.hashCode;
}

extension $EntryExtension on Entry {
  Entry copyWith({int? displayOrder, int? taskId}) {
    return Entry(
      displayOrder: displayOrder ?? this.displayOrder,
      taskId: taskId ?? this.taskId,
    );
  }

  Entry copyWithWrapped({Wrapped<int>? displayOrder, Wrapped<int>? taskId}) {
    return Entry(
      displayOrder: (displayOrder != null
          ? displayOrder.value
          : this.displayOrder),
      taskId: (taskId != null ? taskId.value : this.taskId),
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
class GenerationResult {
  const GenerationResult({this.accepted, this.code, this.report, this.state});

  factory GenerationResult.fromJson(Map<String, dynamic> json) =>
      _$GenerationResultFromJson(json);

  static const toJsonFactory = _$GenerationResultToJson;
  Map<String, dynamic> toJson() => _$GenerationResultToJson(this);

  @JsonKey(name: 'accepted')
  final bool? accepted;
  @JsonKey(name: 'code')
  final String? code;
  @JsonKey(name: 'report')
  final ReportView? report;
  @JsonKey(name: 'state')
  final String? state;
  static const fromJsonFactory = _$GenerationResultFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is GenerationResult &&
            (identical(other.accepted, accepted) ||
                const DeepCollectionEquality().equals(
                  other.accepted,
                  accepted,
                )) &&
            (identical(other.code, code) ||
                const DeepCollectionEquality().equals(other.code, code)) &&
            (identical(other.report, report) ||
                const DeepCollectionEquality().equals(other.report, report)) &&
            (identical(other.state, state) ||
                const DeepCollectionEquality().equals(other.state, state)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(accepted) ^
      const DeepCollectionEquality().hash(code) ^
      const DeepCollectionEquality().hash(report) ^
      const DeepCollectionEquality().hash(state) ^
      runtimeType.hashCode;
}

extension $GenerationResultExtension on GenerationResult {
  GenerationResult copyWith({
    bool? accepted,
    String? code,
    ReportView? report,
    String? state,
  }) {
    return GenerationResult(
      accepted: accepted ?? this.accepted,
      code: code ?? this.code,
      report: report ?? this.report,
      state: state ?? this.state,
    );
  }

  GenerationResult copyWithWrapped({
    Wrapped<bool?>? accepted,
    Wrapped<String?>? code,
    Wrapped<ReportView?>? report,
    Wrapped<String?>? state,
  }) {
    return GenerationResult(
      accepted: (accepted != null ? accepted.value : this.accepted),
      code: (code != null ? code.value : this.code),
      report: (report != null ? report.value : this.report),
      state: (state != null ? state.value : this.state),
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
class HandoverReview {
  const HandoverReview({required this.decision, this.requestNotificationId});

  factory HandoverReview.fromJson(Map<String, dynamic> json) =>
      _$HandoverReviewFromJson(json);

  static const toJsonFactory = _$HandoverReviewToJson;
  Map<String, dynamic> toJson() => _$HandoverReviewToJson(this);

  @JsonKey(
    name: 'decision',
    toJson: handoverReviewDecisionToJson,
    fromJson: handoverReviewDecisionFromJson,
  )
  final enums.HandoverReviewDecision decision;
  @JsonKey(name: 'requestNotificationId')
  final int? requestNotificationId;
  static const fromJsonFactory = _$HandoverReviewFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is HandoverReview &&
            (identical(other.decision, decision) ||
                const DeepCollectionEquality().equals(
                  other.decision,
                  decision,
                )) &&
            (identical(other.requestNotificationId, requestNotificationId) ||
                const DeepCollectionEquality().equals(
                  other.requestNotificationId,
                  requestNotificationId,
                )));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(decision) ^
      const DeepCollectionEquality().hash(requestNotificationId) ^
      runtimeType.hashCode;
}

extension $HandoverReviewExtension on HandoverReview {
  HandoverReview copyWith({
    enums.HandoverReviewDecision? decision,
    int? requestNotificationId,
  }) {
    return HandoverReview(
      decision: decision ?? this.decision,
      requestNotificationId:
          requestNotificationId ?? this.requestNotificationId,
    );
  }

  HandoverReview copyWithWrapped({
    Wrapped<enums.HandoverReviewDecision>? decision,
    Wrapped<int?>? requestNotificationId,
  }) {
    return HandoverReview(
      decision: (decision != null ? decision.value : this.decision),
      requestNotificationId: (requestNotificationId != null
          ? requestNotificationId.value
          : this.requestNotificationId),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class HandoverSubmission {
  const HandoverSubmission({
    required this.idempotencyKey,
    required this.targetResponsibleUserId,
  });

  factory HandoverSubmission.fromJson(Map<String, dynamic> json) =>
      _$HandoverSubmissionFromJson(json);

  static const toJsonFactory = _$HandoverSubmissionToJson;
  Map<String, dynamic> toJson() => _$HandoverSubmissionToJson(this);

  @JsonKey(name: 'idempotencyKey')
  final String idempotencyKey;
  @JsonKey(name: 'targetResponsibleUserId')
  final int targetResponsibleUserId;
  static const fromJsonFactory = _$HandoverSubmissionFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is HandoverSubmission &&
            (identical(other.idempotencyKey, idempotencyKey) ||
                const DeepCollectionEquality().equals(
                  other.idempotencyKey,
                  idempotencyKey,
                )) &&
            (identical(
                  other.targetResponsibleUserId,
                  targetResponsibleUserId,
                ) ||
                const DeepCollectionEquality().equals(
                  other.targetResponsibleUserId,
                  targetResponsibleUserId,
                )));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(idempotencyKey) ^
      const DeepCollectionEquality().hash(targetResponsibleUserId) ^
      runtimeType.hashCode;
}

extension $HandoverSubmissionExtension on HandoverSubmission {
  HandoverSubmission copyWith({
    String? idempotencyKey,
    int? targetResponsibleUserId,
  }) {
    return HandoverSubmission(
      idempotencyKey: idempotencyKey ?? this.idempotencyKey,
      targetResponsibleUserId:
          targetResponsibleUserId ?? this.targetResponsibleUserId,
    );
  }

  HandoverSubmission copyWithWrapped({
    Wrapped<String>? idempotencyKey,
    Wrapped<int>? targetResponsibleUserId,
  }) {
    return HandoverSubmission(
      idempotencyKey: (idempotencyKey != null
          ? idempotencyKey.value
          : this.idempotencyKey),
      targetResponsibleUserId: (targetResponsibleUserId != null
          ? targetResponsibleUserId.value
          : this.targetResponsibleUserId),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class HandoverView {
  const HandoverView({
    this.id,
    this.reviewEligible,
    this.targetResponsibleUserId,
  });

  factory HandoverView.fromJson(Map<String, dynamic> json) =>
      _$HandoverViewFromJson(json);

  static const toJsonFactory = _$HandoverViewToJson;
  Map<String, dynamic> toJson() => _$HandoverViewToJson(this);

  @JsonKey(name: 'id')
  final int? id;
  @JsonKey(name: 'reviewEligible')
  final bool? reviewEligible;
  @JsonKey(name: 'targetResponsibleUserId')
  final int? targetResponsibleUserId;
  static const fromJsonFactory = _$HandoverViewFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is HandoverView &&
            (identical(other.id, id) ||
                const DeepCollectionEquality().equals(other.id, id)) &&
            (identical(other.reviewEligible, reviewEligible) ||
                const DeepCollectionEquality().equals(
                  other.reviewEligible,
                  reviewEligible,
                )) &&
            (identical(
                  other.targetResponsibleUserId,
                  targetResponsibleUserId,
                ) ||
                const DeepCollectionEquality().equals(
                  other.targetResponsibleUserId,
                  targetResponsibleUserId,
                )));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(id) ^
      const DeepCollectionEquality().hash(reviewEligible) ^
      const DeepCollectionEquality().hash(targetResponsibleUserId) ^
      runtimeType.hashCode;
}

extension $HandoverViewExtension on HandoverView {
  HandoverView copyWith({
    int? id,
    bool? reviewEligible,
    int? targetResponsibleUserId,
  }) {
    return HandoverView(
      id: id ?? this.id,
      reviewEligible: reviewEligible ?? this.reviewEligible,
      targetResponsibleUserId:
          targetResponsibleUserId ?? this.targetResponsibleUserId,
    );
  }

  HandoverView copyWithWrapped({
    Wrapped<int?>? id,
    Wrapped<bool?>? reviewEligible,
    Wrapped<int?>? targetResponsibleUserId,
  }) {
    return HandoverView(
      id: (id != null ? id.value : this.id),
      reviewEligible: (reviewEligible != null
          ? reviewEligible.value
          : this.reviewEligible),
      targetResponsibleUserId: (targetResponsibleUserId != null
          ? targetResponsibleUserId.value
          : this.targetResponsibleUserId),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class HolidayCalendarDayView {
  const HolidayCalendarDayView({
    required this.date,
    required this.kind,
    this.name,
  });

  factory HolidayCalendarDayView.fromJson(Map<String, dynamic> json) =>
      _$HolidayCalendarDayViewFromJson(json);

  static const toJsonFactory = _$HolidayCalendarDayViewToJson;
  Map<String, dynamic> toJson() => _$HolidayCalendarDayViewToJson(this);

  @JsonKey(name: 'date', toJson: _dateToJson)
  final DateTime date;
  @JsonKey(
    name: 'kind',
    toJson: holidayCalendarDayViewKindToJson,
    fromJson: holidayCalendarDayViewKindFromJson,
  )
  final enums.HolidayCalendarDayViewKind kind;
  @JsonKey(name: 'name')
  final String? name;
  static const fromJsonFactory = _$HolidayCalendarDayViewFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is HolidayCalendarDayView &&
            (identical(other.date, date) ||
                const DeepCollectionEquality().equals(other.date, date)) &&
            (identical(other.kind, kind) ||
                const DeepCollectionEquality().equals(other.kind, kind)) &&
            (identical(other.name, name) ||
                const DeepCollectionEquality().equals(other.name, name)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(date) ^
      const DeepCollectionEquality().hash(kind) ^
      const DeepCollectionEquality().hash(name) ^
      runtimeType.hashCode;
}

extension $HolidayCalendarDayViewExtension on HolidayCalendarDayView {
  HolidayCalendarDayView copyWith({
    DateTime? date,
    enums.HolidayCalendarDayViewKind? kind,
    String? name,
  }) {
    return HolidayCalendarDayView(
      date: date ?? this.date,
      kind: kind ?? this.kind,
      name: name ?? this.name,
    );
  }

  HolidayCalendarDayView copyWithWrapped({
    Wrapped<DateTime>? date,
    Wrapped<enums.HolidayCalendarDayViewKind>? kind,
    Wrapped<String?>? name,
  }) {
    return HolidayCalendarDayView(
      date: (date != null ? date.value : this.date),
      kind: (kind != null ? kind.value : this.kind),
      name: (name != null ? name.value : this.name),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class HolidayCalendarDiagnosticsView {
  const HolidayCalendarDiagnosticsView({
    required this.affectedRanges,
    required this.degradedAt,
    required this.fallbackCoverage,
    required this.fallbackObservedAt,
    required this.fallbackSourceId,
    required this.primarySourceId,
  });

  factory HolidayCalendarDiagnosticsView.fromJson(Map<String, dynamic> json) =>
      _$HolidayCalendarDiagnosticsViewFromJson(json);

  static const toJsonFactory = _$HolidayCalendarDiagnosticsViewToJson;
  Map<String, dynamic> toJson() => _$HolidayCalendarDiagnosticsViewToJson(this);

  @JsonKey(name: 'affectedRanges', defaultValue: <AffectedRange>[])
  final List<AffectedRange> affectedRanges;
  @JsonKey(name: 'degradedAt')
  final DateTime degradedAt;
  @JsonKey(name: 'fallbackCoverage')
  final Coverage fallbackCoverage;
  @JsonKey(name: 'fallbackObservedAt')
  final DateTime fallbackObservedAt;
  @JsonKey(name: 'fallbackSourceId')
  final String fallbackSourceId;
  @JsonKey(name: 'primarySourceId')
  final String primarySourceId;
  static const fromJsonFactory = _$HolidayCalendarDiagnosticsViewFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is HolidayCalendarDiagnosticsView &&
            (identical(other.affectedRanges, affectedRanges) ||
                const DeepCollectionEquality().equals(
                  other.affectedRanges,
                  affectedRanges,
                )) &&
            (identical(other.degradedAt, degradedAt) ||
                const DeepCollectionEquality().equals(
                  other.degradedAt,
                  degradedAt,
                )) &&
            (identical(other.fallbackCoverage, fallbackCoverage) ||
                const DeepCollectionEquality().equals(
                  other.fallbackCoverage,
                  fallbackCoverage,
                )) &&
            (identical(other.fallbackObservedAt, fallbackObservedAt) ||
                const DeepCollectionEquality().equals(
                  other.fallbackObservedAt,
                  fallbackObservedAt,
                )) &&
            (identical(other.fallbackSourceId, fallbackSourceId) ||
                const DeepCollectionEquality().equals(
                  other.fallbackSourceId,
                  fallbackSourceId,
                )) &&
            (identical(other.primarySourceId, primarySourceId) ||
                const DeepCollectionEquality().equals(
                  other.primarySourceId,
                  primarySourceId,
                )));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(affectedRanges) ^
      const DeepCollectionEquality().hash(degradedAt) ^
      const DeepCollectionEquality().hash(fallbackCoverage) ^
      const DeepCollectionEquality().hash(fallbackObservedAt) ^
      const DeepCollectionEquality().hash(fallbackSourceId) ^
      const DeepCollectionEquality().hash(primarySourceId) ^
      runtimeType.hashCode;
}

extension $HolidayCalendarDiagnosticsViewExtension
    on HolidayCalendarDiagnosticsView {
  HolidayCalendarDiagnosticsView copyWith({
    List<AffectedRange>? affectedRanges,
    DateTime? degradedAt,
    Coverage? fallbackCoverage,
    DateTime? fallbackObservedAt,
    String? fallbackSourceId,
    String? primarySourceId,
  }) {
    return HolidayCalendarDiagnosticsView(
      affectedRanges: affectedRanges ?? this.affectedRanges,
      degradedAt: degradedAt ?? this.degradedAt,
      fallbackCoverage: fallbackCoverage ?? this.fallbackCoverage,
      fallbackObservedAt: fallbackObservedAt ?? this.fallbackObservedAt,
      fallbackSourceId: fallbackSourceId ?? this.fallbackSourceId,
      primarySourceId: primarySourceId ?? this.primarySourceId,
    );
  }

  HolidayCalendarDiagnosticsView copyWithWrapped({
    Wrapped<List<AffectedRange>>? affectedRanges,
    Wrapped<DateTime>? degradedAt,
    Wrapped<Coverage>? fallbackCoverage,
    Wrapped<DateTime>? fallbackObservedAt,
    Wrapped<String>? fallbackSourceId,
    Wrapped<String>? primarySourceId,
  }) {
    return HolidayCalendarDiagnosticsView(
      affectedRanges: (affectedRanges != null
          ? affectedRanges.value
          : this.affectedRanges),
      degradedAt: (degradedAt != null ? degradedAt.value : this.degradedAt),
      fallbackCoverage: (fallbackCoverage != null
          ? fallbackCoverage.value
          : this.fallbackCoverage),
      fallbackObservedAt: (fallbackObservedAt != null
          ? fallbackObservedAt.value
          : this.fallbackObservedAt),
      fallbackSourceId: (fallbackSourceId != null
          ? fallbackSourceId.value
          : this.fallbackSourceId),
      primarySourceId: (primarySourceId != null
          ? primarySourceId.value
          : this.primarySourceId),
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
class JournalScopeView {
  const JournalScopeView({
    this.content,
    this.creatorId,
    this.creatorName,
    this.date,
    this.id,
    this.positionName,
    this.tags,
  });

  factory JournalScopeView.fromJson(Map<String, dynamic> json) =>
      _$JournalScopeViewFromJson(json);

  static const toJsonFactory = _$JournalScopeViewToJson;
  Map<String, dynamic> toJson() => _$JournalScopeViewToJson(this);

  @JsonKey(name: 'content')
  final String? content;
  @JsonKey(name: 'creatorId')
  final int? creatorId;
  @JsonKey(name: 'creatorName')
  final String? creatorName;
  @JsonKey(name: 'date', toJson: _dateToJson)
  final DateTime? date;
  @JsonKey(name: 'id')
  final int? id;
  @JsonKey(name: 'positionName')
  final String? positionName;
  @JsonKey(name: 'tags', defaultValue: <TagView>[])
  final List<TagView>? tags;
  static const fromJsonFactory = _$JournalScopeViewFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is JournalScopeView &&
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
            (identical(other.creatorName, creatorName) ||
                const DeepCollectionEquality().equals(
                  other.creatorName,
                  creatorName,
                )) &&
            (identical(other.date, date) ||
                const DeepCollectionEquality().equals(other.date, date)) &&
            (identical(other.id, id) ||
                const DeepCollectionEquality().equals(other.id, id)) &&
            (identical(other.positionName, positionName) ||
                const DeepCollectionEquality().equals(
                  other.positionName,
                  positionName,
                )) &&
            (identical(other.tags, tags) ||
                const DeepCollectionEquality().equals(other.tags, tags)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(content) ^
      const DeepCollectionEquality().hash(creatorId) ^
      const DeepCollectionEquality().hash(creatorName) ^
      const DeepCollectionEquality().hash(date) ^
      const DeepCollectionEquality().hash(id) ^
      const DeepCollectionEquality().hash(positionName) ^
      const DeepCollectionEquality().hash(tags) ^
      runtimeType.hashCode;
}

extension $JournalScopeViewExtension on JournalScopeView {
  JournalScopeView copyWith({
    String? content,
    int? creatorId,
    String? creatorName,
    DateTime? date,
    int? id,
    String? positionName,
    List<TagView>? tags,
  }) {
    return JournalScopeView(
      content: content ?? this.content,
      creatorId: creatorId ?? this.creatorId,
      creatorName: creatorName ?? this.creatorName,
      date: date ?? this.date,
      id: id ?? this.id,
      positionName: positionName ?? this.positionName,
      tags: tags ?? this.tags,
    );
  }

  JournalScopeView copyWithWrapped({
    Wrapped<String?>? content,
    Wrapped<int?>? creatorId,
    Wrapped<String?>? creatorName,
    Wrapped<DateTime?>? date,
    Wrapped<int?>? id,
    Wrapped<String?>? positionName,
    Wrapped<List<TagView>?>? tags,
  }) {
    return JournalScopeView(
      content: (content != null ? content.value : this.content),
      creatorId: (creatorId != null ? creatorId.value : this.creatorId),
      creatorName: (creatorName != null ? creatorName.value : this.creatorName),
      date: (date != null ? date.value : this.date),
      id: (id != null ? id.value : this.id),
      positionName: (positionName != null
          ? positionName.value
          : this.positionName),
      tags: (tags != null ? tags.value : this.tags),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class JournalView {
  const JournalView({
    this.content,
    this.createdAt,
    this.creatorId,
    this.date,
    this.id,
    this.tags,
  });

  factory JournalView.fromJson(Map<String, dynamic> json) =>
      _$JournalViewFromJson(json);

  static const toJsonFactory = _$JournalViewToJson;
  Map<String, dynamic> toJson() => _$JournalViewToJson(this);

  @JsonKey(name: 'content')
  final String? content;
  @JsonKey(name: 'createdAt')
  final DateTime? createdAt;
  @JsonKey(name: 'creatorId')
  final int? creatorId;
  @JsonKey(name: 'date', toJson: _dateToJson)
  final DateTime? date;
  @JsonKey(name: 'id')
  final int? id;
  @JsonKey(name: 'tags', defaultValue: <TagView>[])
  final List<TagView>? tags;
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
            (identical(other.createdAt, createdAt) ||
                const DeepCollectionEquality().equals(
                  other.createdAt,
                  createdAt,
                )) &&
            (identical(other.creatorId, creatorId) ||
                const DeepCollectionEquality().equals(
                  other.creatorId,
                  creatorId,
                )) &&
            (identical(other.date, date) ||
                const DeepCollectionEquality().equals(other.date, date)) &&
            (identical(other.id, id) ||
                const DeepCollectionEquality().equals(other.id, id)) &&
            (identical(other.tags, tags) ||
                const DeepCollectionEquality().equals(other.tags, tags)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(content) ^
      const DeepCollectionEquality().hash(createdAt) ^
      const DeepCollectionEquality().hash(creatorId) ^
      const DeepCollectionEquality().hash(date) ^
      const DeepCollectionEquality().hash(id) ^
      const DeepCollectionEquality().hash(tags) ^
      runtimeType.hashCode;
}

extension $JournalViewExtension on JournalView {
  JournalView copyWith({
    String? content,
    DateTime? createdAt,
    int? creatorId,
    DateTime? date,
    int? id,
    List<TagView>? tags,
  }) {
    return JournalView(
      content: content ?? this.content,
      createdAt: createdAt ?? this.createdAt,
      creatorId: creatorId ?? this.creatorId,
      date: date ?? this.date,
      id: id ?? this.id,
      tags: tags ?? this.tags,
    );
  }

  JournalView copyWithWrapped({
    Wrapped<String?>? content,
    Wrapped<DateTime?>? createdAt,
    Wrapped<int?>? creatorId,
    Wrapped<DateTime?>? date,
    Wrapped<int?>? id,
    Wrapped<List<TagView>?>? tags,
  }) {
    return JournalView(
      content: (content != null ? content.value : this.content),
      createdAt: (createdAt != null ? createdAt.value : this.createdAt),
      creatorId: (creatorId != null ? creatorId.value : this.creatorId),
      date: (date != null ? date.value : this.date),
      id: (id != null ? id.value : this.id),
      tags: (tags != null ? tags.value : this.tags),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class JournalWrite {
  const JournalWrite({
    required this.content,
    required this.creatorId,
    required this.date,
    this.initialTagIds,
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
  @JsonKey(name: 'initialTagIds', defaultValue: <int>[])
  final List<int>? initialTagIds;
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
                const DeepCollectionEquality().equals(other.date, date)) &&
            (identical(other.initialTagIds, initialTagIds) ||
                const DeepCollectionEquality().equals(
                  other.initialTagIds,
                  initialTagIds,
                )));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(content) ^
      const DeepCollectionEquality().hash(creatorId) ^
      const DeepCollectionEquality().hash(date) ^
      const DeepCollectionEquality().hash(initialTagIds) ^
      runtimeType.hashCode;
}

extension $JournalWriteExtension on JournalWrite {
  JournalWrite copyWith({
    String? content,
    int? creatorId,
    DateTime? date,
    List<int>? initialTagIds,
  }) {
    return JournalWrite(
      content: content ?? this.content,
      creatorId: creatorId ?? this.creatorId,
      date: date ?? this.date,
      initialTagIds: initialTagIds ?? this.initialTagIds,
    );
  }

  JournalWrite copyWithWrapped({
    Wrapped<String>? content,
    Wrapped<int>? creatorId,
    Wrapped<DateTime>? date,
    Wrapped<List<int>?>? initialTagIds,
  }) {
    return JournalWrite(
      content: (content != null ? content.value : this.content),
      creatorId: (creatorId != null ? creatorId.value : this.creatorId),
      date: (date != null ? date.value : this.date),
      initialTagIds: (initialTagIds != null
          ? initialTagIds.value
          : this.initialTagIds),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class LeaderAppointment {
  const LeaderAppointment({this.userId});

  factory LeaderAppointment.fromJson(Map<String, dynamic> json) =>
      _$LeaderAppointmentFromJson(json);

  static const toJsonFactory = _$LeaderAppointmentToJson;
  Map<String, dynamic> toJson() => _$LeaderAppointmentToJson(this);

  @JsonKey(name: 'userId')
  final int? userId;
  static const fromJsonFactory = _$LeaderAppointmentFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is LeaderAppointment &&
            (identical(other.userId, userId) ||
                const DeepCollectionEquality().equals(other.userId, userId)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(userId) ^ runtimeType.hashCode;
}

extension $LeaderAppointmentExtension on LeaderAppointment {
  LeaderAppointment copyWith({int? userId}) {
    return LeaderAppointment(userId: userId ?? this.userId);
  }

  LeaderAppointment copyWithWrapped({Wrapped<int?>? userId}) {
    return LeaderAppointment(
      userId: (userId != null ? userId.value : this.userId),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class LoginRequest {
  const LoginRequest({this.password, this.username});

  factory LoginRequest.fromJson(Map<String, dynamic> json) =>
      _$LoginRequestFromJson(json);

  static const toJsonFactory = _$LoginRequestToJson;
  Map<String, dynamic> toJson() => _$LoginRequestToJson(this);

  @JsonKey(name: 'password')
  final String? password;
  @JsonKey(name: 'username')
  final String? username;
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
    Wrapped<String?>? password,
    Wrapped<String?>? username,
  }) {
    return LoginRequest(
      password: (password != null ? password.value : this.password),
      username: (username != null ? username.value : this.username),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class LoginResult {
  const LoginResult({
    this.adminAdmission,
    this.expiresAt,
    this.refreshToken,
    this.token,
    this.user,
  });

  factory LoginResult.fromJson(Map<String, dynamic> json) =>
      _$LoginResultFromJson(json);

  static const toJsonFactory = _$LoginResultToJson;
  Map<String, dynamic> toJson() => _$LoginResultToJson(this);

  @JsonKey(name: 'adminAdmission')
  final String? adminAdmission;
  @JsonKey(name: 'expiresAt')
  final DateTime? expiresAt;
  @JsonKey(name: 'refreshToken')
  final String? refreshToken;
  @JsonKey(name: 'token')
  final String? token;
  @JsonKey(name: 'user')
  final AuthUser? user;
  static const fromJsonFactory = _$LoginResultFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is LoginResult &&
            (identical(other.adminAdmission, adminAdmission) ||
                const DeepCollectionEquality().equals(
                  other.adminAdmission,
                  adminAdmission,
                )) &&
            (identical(other.expiresAt, expiresAt) ||
                const DeepCollectionEquality().equals(
                  other.expiresAt,
                  expiresAt,
                )) &&
            (identical(other.refreshToken, refreshToken) ||
                const DeepCollectionEquality().equals(
                  other.refreshToken,
                  refreshToken,
                )) &&
            (identical(other.token, token) ||
                const DeepCollectionEquality().equals(other.token, token)) &&
            (identical(other.user, user) ||
                const DeepCollectionEquality().equals(other.user, user)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(adminAdmission) ^
      const DeepCollectionEquality().hash(expiresAt) ^
      const DeepCollectionEquality().hash(refreshToken) ^
      const DeepCollectionEquality().hash(token) ^
      const DeepCollectionEquality().hash(user) ^
      runtimeType.hashCode;
}

extension $LoginResultExtension on LoginResult {
  LoginResult copyWith({
    String? adminAdmission,
    DateTime? expiresAt,
    String? refreshToken,
    String? token,
    AuthUser? user,
  }) {
    return LoginResult(
      adminAdmission: adminAdmission ?? this.adminAdmission,
      expiresAt: expiresAt ?? this.expiresAt,
      refreshToken: refreshToken ?? this.refreshToken,
      token: token ?? this.token,
      user: user ?? this.user,
    );
  }

  LoginResult copyWithWrapped({
    Wrapped<String?>? adminAdmission,
    Wrapped<DateTime?>? expiresAt,
    Wrapped<String?>? refreshToken,
    Wrapped<String?>? token,
    Wrapped<AuthUser?>? user,
  }) {
    return LoginResult(
      adminAdmission: (adminAdmission != null
          ? adminAdmission.value
          : this.adminAdmission),
      expiresAt: (expiresAt != null ? expiresAt.value : this.expiresAt),
      refreshToken: (refreshToken != null
          ? refreshToken.value
          : this.refreshToken),
      token: (token != null ? token.value : this.token),
      user: (user != null ? user.value : this.user),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class NotificationDetail {
  const NotificationDetail({
    this.canProcess,
    this.canVisitTarget,
    this.commentId,
    this.customerId,
    this.eventType,
    this.id,
    this.occurredAt,
    this.processedAt,
    this.processedBy,
    this.processorName,
    this.readAt,
    this.requestNotificationId,
    this.resolutionReason,
    this.resolutionState,
    this.summary,
    this.targetAvailability,
    this.targetId,
    this.targetName,
    this.targetType,
    this.title,
  });

  factory NotificationDetail.fromJson(Map<String, dynamic> json) =>
      _$NotificationDetailFromJson(json);

  static const toJsonFactory = _$NotificationDetailToJson;
  Map<String, dynamic> toJson() => _$NotificationDetailToJson(this);

  @JsonKey(name: 'canProcess')
  final bool? canProcess;
  @JsonKey(name: 'canVisitTarget')
  final bool? canVisitTarget;
  @JsonKey(name: 'commentId')
  final int? commentId;
  @JsonKey(name: 'customerId')
  final int? customerId;
  @JsonKey(
    name: 'eventType',
    toJson: notificationDetailEventTypeNullableToJson,
    fromJson: notificationDetailEventTypeNullableFromJson,
  )
  final enums.NotificationDetailEventType? eventType;
  @JsonKey(name: 'id')
  final int? id;
  @JsonKey(name: 'occurredAt')
  final DateTime? occurredAt;
  @JsonKey(name: 'processedAt')
  final DateTime? processedAt;
  @JsonKey(name: 'processedBy')
  final int? processedBy;
  @JsonKey(name: 'processorName')
  final String? processorName;
  @JsonKey(name: 'readAt')
  final DateTime? readAt;
  @JsonKey(name: 'requestNotificationId')
  final int? requestNotificationId;
  @JsonKey(name: 'resolutionReason')
  final String? resolutionReason;
  @JsonKey(
    name: 'resolutionState',
    toJson: notificationDetailResolutionStateNullableToJson,
    fromJson: notificationDetailResolutionStateNullableFromJson,
  )
  final enums.NotificationDetailResolutionState? resolutionState;
  @JsonKey(name: 'summary')
  final String? summary;
  @JsonKey(name: 'targetAvailability')
  final String? targetAvailability;
  @JsonKey(name: 'targetId')
  final int? targetId;
  @JsonKey(name: 'targetName')
  final String? targetName;
  @JsonKey(name: 'targetType')
  final String? targetType;
  @JsonKey(name: 'title')
  final String? title;
  static const fromJsonFactory = _$NotificationDetailFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is NotificationDetail &&
            (identical(other.canProcess, canProcess) ||
                const DeepCollectionEquality().equals(
                  other.canProcess,
                  canProcess,
                )) &&
            (identical(other.canVisitTarget, canVisitTarget) ||
                const DeepCollectionEquality().equals(
                  other.canVisitTarget,
                  canVisitTarget,
                )) &&
            (identical(other.commentId, commentId) ||
                const DeepCollectionEquality().equals(
                  other.commentId,
                  commentId,
                )) &&
            (identical(other.customerId, customerId) ||
                const DeepCollectionEquality().equals(
                  other.customerId,
                  customerId,
                )) &&
            (identical(other.eventType, eventType) ||
                const DeepCollectionEquality().equals(
                  other.eventType,
                  eventType,
                )) &&
            (identical(other.id, id) ||
                const DeepCollectionEquality().equals(other.id, id)) &&
            (identical(other.occurredAt, occurredAt) ||
                const DeepCollectionEquality().equals(
                  other.occurredAt,
                  occurredAt,
                )) &&
            (identical(other.processedAt, processedAt) ||
                const DeepCollectionEquality().equals(
                  other.processedAt,
                  processedAt,
                )) &&
            (identical(other.processedBy, processedBy) ||
                const DeepCollectionEquality().equals(
                  other.processedBy,
                  processedBy,
                )) &&
            (identical(other.processorName, processorName) ||
                const DeepCollectionEquality().equals(
                  other.processorName,
                  processorName,
                )) &&
            (identical(other.readAt, readAt) ||
                const DeepCollectionEquality().equals(other.readAt, readAt)) &&
            (identical(other.requestNotificationId, requestNotificationId) ||
                const DeepCollectionEquality().equals(
                  other.requestNotificationId,
                  requestNotificationId,
                )) &&
            (identical(other.resolutionReason, resolutionReason) ||
                const DeepCollectionEquality().equals(
                  other.resolutionReason,
                  resolutionReason,
                )) &&
            (identical(other.resolutionState, resolutionState) ||
                const DeepCollectionEquality().equals(
                  other.resolutionState,
                  resolutionState,
                )) &&
            (identical(other.summary, summary) ||
                const DeepCollectionEquality().equals(
                  other.summary,
                  summary,
                )) &&
            (identical(other.targetAvailability, targetAvailability) ||
                const DeepCollectionEquality().equals(
                  other.targetAvailability,
                  targetAvailability,
                )) &&
            (identical(other.targetId, targetId) ||
                const DeepCollectionEquality().equals(
                  other.targetId,
                  targetId,
                )) &&
            (identical(other.targetName, targetName) ||
                const DeepCollectionEquality().equals(
                  other.targetName,
                  targetName,
                )) &&
            (identical(other.targetType, targetType) ||
                const DeepCollectionEquality().equals(
                  other.targetType,
                  targetType,
                )) &&
            (identical(other.title, title) ||
                const DeepCollectionEquality().equals(other.title, title)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(canProcess) ^
      const DeepCollectionEquality().hash(canVisitTarget) ^
      const DeepCollectionEquality().hash(commentId) ^
      const DeepCollectionEquality().hash(customerId) ^
      const DeepCollectionEquality().hash(eventType) ^
      const DeepCollectionEquality().hash(id) ^
      const DeepCollectionEquality().hash(occurredAt) ^
      const DeepCollectionEquality().hash(processedAt) ^
      const DeepCollectionEquality().hash(processedBy) ^
      const DeepCollectionEquality().hash(processorName) ^
      const DeepCollectionEquality().hash(readAt) ^
      const DeepCollectionEquality().hash(requestNotificationId) ^
      const DeepCollectionEquality().hash(resolutionReason) ^
      const DeepCollectionEquality().hash(resolutionState) ^
      const DeepCollectionEquality().hash(summary) ^
      const DeepCollectionEquality().hash(targetAvailability) ^
      const DeepCollectionEquality().hash(targetId) ^
      const DeepCollectionEquality().hash(targetName) ^
      const DeepCollectionEquality().hash(targetType) ^
      const DeepCollectionEquality().hash(title) ^
      runtimeType.hashCode;
}

extension $NotificationDetailExtension on NotificationDetail {
  NotificationDetail copyWith({
    bool? canProcess,
    bool? canVisitTarget,
    int? commentId,
    int? customerId,
    enums.NotificationDetailEventType? eventType,
    int? id,
    DateTime? occurredAt,
    DateTime? processedAt,
    int? processedBy,
    String? processorName,
    DateTime? readAt,
    int? requestNotificationId,
    String? resolutionReason,
    enums.NotificationDetailResolutionState? resolutionState,
    String? summary,
    String? targetAvailability,
    int? targetId,
    String? targetName,
    String? targetType,
    String? title,
  }) {
    return NotificationDetail(
      canProcess: canProcess ?? this.canProcess,
      canVisitTarget: canVisitTarget ?? this.canVisitTarget,
      commentId: commentId ?? this.commentId,
      customerId: customerId ?? this.customerId,
      eventType: eventType ?? this.eventType,
      id: id ?? this.id,
      occurredAt: occurredAt ?? this.occurredAt,
      processedAt: processedAt ?? this.processedAt,
      processedBy: processedBy ?? this.processedBy,
      processorName: processorName ?? this.processorName,
      readAt: readAt ?? this.readAt,
      requestNotificationId:
          requestNotificationId ?? this.requestNotificationId,
      resolutionReason: resolutionReason ?? this.resolutionReason,
      resolutionState: resolutionState ?? this.resolutionState,
      summary: summary ?? this.summary,
      targetAvailability: targetAvailability ?? this.targetAvailability,
      targetId: targetId ?? this.targetId,
      targetName: targetName ?? this.targetName,
      targetType: targetType ?? this.targetType,
      title: title ?? this.title,
    );
  }

  NotificationDetail copyWithWrapped({
    Wrapped<bool?>? canProcess,
    Wrapped<bool?>? canVisitTarget,
    Wrapped<int?>? commentId,
    Wrapped<int?>? customerId,
    Wrapped<enums.NotificationDetailEventType?>? eventType,
    Wrapped<int?>? id,
    Wrapped<DateTime?>? occurredAt,
    Wrapped<DateTime?>? processedAt,
    Wrapped<int?>? processedBy,
    Wrapped<String?>? processorName,
    Wrapped<DateTime?>? readAt,
    Wrapped<int?>? requestNotificationId,
    Wrapped<String?>? resolutionReason,
    Wrapped<enums.NotificationDetailResolutionState?>? resolutionState,
    Wrapped<String?>? summary,
    Wrapped<String?>? targetAvailability,
    Wrapped<int?>? targetId,
    Wrapped<String?>? targetName,
    Wrapped<String?>? targetType,
    Wrapped<String?>? title,
  }) {
    return NotificationDetail(
      canProcess: (canProcess != null ? canProcess.value : this.canProcess),
      canVisitTarget: (canVisitTarget != null
          ? canVisitTarget.value
          : this.canVisitTarget),
      commentId: (commentId != null ? commentId.value : this.commentId),
      customerId: (customerId != null ? customerId.value : this.customerId),
      eventType: (eventType != null ? eventType.value : this.eventType),
      id: (id != null ? id.value : this.id),
      occurredAt: (occurredAt != null ? occurredAt.value : this.occurredAt),
      processedAt: (processedAt != null ? processedAt.value : this.processedAt),
      processedBy: (processedBy != null ? processedBy.value : this.processedBy),
      processorName: (processorName != null
          ? processorName.value
          : this.processorName),
      readAt: (readAt != null ? readAt.value : this.readAt),
      requestNotificationId: (requestNotificationId != null
          ? requestNotificationId.value
          : this.requestNotificationId),
      resolutionReason: (resolutionReason != null
          ? resolutionReason.value
          : this.resolutionReason),
      resolutionState: (resolutionState != null
          ? resolutionState.value
          : this.resolutionState),
      summary: (summary != null ? summary.value : this.summary),
      targetAvailability: (targetAvailability != null
          ? targetAvailability.value
          : this.targetAvailability),
      targetId: (targetId != null ? targetId.value : this.targetId),
      targetName: (targetName != null ? targetName.value : this.targetName),
      targetType: (targetType != null ? targetType.value : this.targetType),
      title: (title != null ? title.value : this.title),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class NotificationRead {
  const NotificationRead({this.readAt, this.unreadCount});

  factory NotificationRead.fromJson(Map<String, dynamic> json) =>
      _$NotificationReadFromJson(json);

  static const toJsonFactory = _$NotificationReadToJson;
  Map<String, dynamic> toJson() => _$NotificationReadToJson(this);

  @JsonKey(name: 'readAt')
  final DateTime? readAt;
  @JsonKey(name: 'unreadCount')
  final int? unreadCount;
  static const fromJsonFactory = _$NotificationReadFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is NotificationRead &&
            (identical(other.readAt, readAt) ||
                const DeepCollectionEquality().equals(other.readAt, readAt)) &&
            (identical(other.unreadCount, unreadCount) ||
                const DeepCollectionEquality().equals(
                  other.unreadCount,
                  unreadCount,
                )));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(readAt) ^
      const DeepCollectionEquality().hash(unreadCount) ^
      runtimeType.hashCode;
}

extension $NotificationReadExtension on NotificationRead {
  NotificationRead copyWith({DateTime? readAt, int? unreadCount}) {
    return NotificationRead(
      readAt: readAt ?? this.readAt,
      unreadCount: unreadCount ?? this.unreadCount,
    );
  }

  NotificationRead copyWithWrapped({
    Wrapped<DateTime?>? readAt,
    Wrapped<int?>? unreadCount,
  }) {
    return NotificationRead(
      readAt: (readAt != null ? readAt.value : this.readAt),
      unreadCount: (unreadCount != null ? unreadCount.value : this.unreadCount),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class NotificationSummary {
  const NotificationSummary({
    this.eventType,
    this.id,
    this.occurredAt,
    this.readAt,
    this.resolutionState,
    this.summary,
    this.targetAvailability,
    this.title,
  });

  factory NotificationSummary.fromJson(Map<String, dynamic> json) =>
      _$NotificationSummaryFromJson(json);

  static const toJsonFactory = _$NotificationSummaryToJson;
  Map<String, dynamic> toJson() => _$NotificationSummaryToJson(this);

  @JsonKey(
    name: 'eventType',
    toJson: notificationSummaryEventTypeNullableToJson,
    fromJson: notificationSummaryEventTypeNullableFromJson,
  )
  final enums.NotificationSummaryEventType? eventType;
  @JsonKey(name: 'id')
  final int? id;
  @JsonKey(name: 'occurredAt')
  final DateTime? occurredAt;
  @JsonKey(name: 'readAt')
  final DateTime? readAt;
  @JsonKey(
    name: 'resolutionState',
    toJson: notificationSummaryResolutionStateNullableToJson,
    fromJson: notificationSummaryResolutionStateNullableFromJson,
  )
  final enums.NotificationSummaryResolutionState? resolutionState;
  @JsonKey(name: 'summary')
  final String? summary;
  @JsonKey(name: 'targetAvailability')
  final String? targetAvailability;
  @JsonKey(name: 'title')
  final String? title;
  static const fromJsonFactory = _$NotificationSummaryFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is NotificationSummary &&
            (identical(other.eventType, eventType) ||
                const DeepCollectionEquality().equals(
                  other.eventType,
                  eventType,
                )) &&
            (identical(other.id, id) ||
                const DeepCollectionEquality().equals(other.id, id)) &&
            (identical(other.occurredAt, occurredAt) ||
                const DeepCollectionEquality().equals(
                  other.occurredAt,
                  occurredAt,
                )) &&
            (identical(other.readAt, readAt) ||
                const DeepCollectionEquality().equals(other.readAt, readAt)) &&
            (identical(other.resolutionState, resolutionState) ||
                const DeepCollectionEquality().equals(
                  other.resolutionState,
                  resolutionState,
                )) &&
            (identical(other.summary, summary) ||
                const DeepCollectionEquality().equals(
                  other.summary,
                  summary,
                )) &&
            (identical(other.targetAvailability, targetAvailability) ||
                const DeepCollectionEquality().equals(
                  other.targetAvailability,
                  targetAvailability,
                )) &&
            (identical(other.title, title) ||
                const DeepCollectionEquality().equals(other.title, title)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(eventType) ^
      const DeepCollectionEquality().hash(id) ^
      const DeepCollectionEquality().hash(occurredAt) ^
      const DeepCollectionEquality().hash(readAt) ^
      const DeepCollectionEquality().hash(resolutionState) ^
      const DeepCollectionEquality().hash(summary) ^
      const DeepCollectionEquality().hash(targetAvailability) ^
      const DeepCollectionEquality().hash(title) ^
      runtimeType.hashCode;
}

extension $NotificationSummaryExtension on NotificationSummary {
  NotificationSummary copyWith({
    enums.NotificationSummaryEventType? eventType,
    int? id,
    DateTime? occurredAt,
    DateTime? readAt,
    enums.NotificationSummaryResolutionState? resolutionState,
    String? summary,
    String? targetAvailability,
    String? title,
  }) {
    return NotificationSummary(
      eventType: eventType ?? this.eventType,
      id: id ?? this.id,
      occurredAt: occurredAt ?? this.occurredAt,
      readAt: readAt ?? this.readAt,
      resolutionState: resolutionState ?? this.resolutionState,
      summary: summary ?? this.summary,
      targetAvailability: targetAvailability ?? this.targetAvailability,
      title: title ?? this.title,
    );
  }

  NotificationSummary copyWithWrapped({
    Wrapped<enums.NotificationSummaryEventType?>? eventType,
    Wrapped<int?>? id,
    Wrapped<DateTime?>? occurredAt,
    Wrapped<DateTime?>? readAt,
    Wrapped<enums.NotificationSummaryResolutionState?>? resolutionState,
    Wrapped<String?>? summary,
    Wrapped<String?>? targetAvailability,
    Wrapped<String?>? title,
  }) {
    return NotificationSummary(
      eventType: (eventType != null ? eventType.value : this.eventType),
      id: (id != null ? id.value : this.id),
      occurredAt: (occurredAt != null ? occurredAt.value : this.occurredAt),
      readAt: (readAt != null ? readAt.value : this.readAt),
      resolutionState: (resolutionState != null
          ? resolutionState.value
          : this.resolutionState),
      summary: (summary != null ? summary.value : this.summary),
      targetAvailability: (targetAvailability != null
          ? targetAvailability.value
          : this.targetAvailability),
      title: (title != null ? title.value : this.title),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class NotificationUnread {
  const NotificationUnread({this.unreadCount});

  factory NotificationUnread.fromJson(Map<String, dynamic> json) =>
      _$NotificationUnreadFromJson(json);

  static const toJsonFactory = _$NotificationUnreadToJson;
  Map<String, dynamic> toJson() => _$NotificationUnreadToJson(this);

  @JsonKey(name: 'unreadCount')
  final int? unreadCount;
  static const fromJsonFactory = _$NotificationUnreadFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is NotificationUnread &&
            (identical(other.unreadCount, unreadCount) ||
                const DeepCollectionEquality().equals(
                  other.unreadCount,
                  unreadCount,
                )));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(unreadCount) ^ runtimeType.hashCode;
}

extension $NotificationUnreadExtension on NotificationUnread {
  NotificationUnread copyWith({int? unreadCount}) {
    return NotificationUnread(unreadCount: unreadCount ?? this.unreadCount);
  }

  NotificationUnread copyWithWrapped({Wrapped<int?>? unreadCount}) {
    return NotificationUnread(
      unreadCount: (unreadCount != null ? unreadCount.value : this.unreadCount),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class PageResultAuditLogItem {
  const PageResultAuditLogItem({
    this.items,
    this.last,
    this.page,
    this.size,
    this.total,
  });

  factory PageResultAuditLogItem.fromJson(Map<String, dynamic> json) =>
      _$PageResultAuditLogItemFromJson(json);

  static const toJsonFactory = _$PageResultAuditLogItemToJson;
  Map<String, dynamic> toJson() => _$PageResultAuditLogItemToJson(this);

  @JsonKey(name: 'items', defaultValue: <AuditLogItem>[])
  final List<AuditLogItem>? items;
  @JsonKey(name: 'last')
  final bool? last;
  @JsonKey(name: 'page')
  final int? page;
  @JsonKey(name: 'size')
  final int? size;
  @JsonKey(name: 'total')
  final int? total;
  static const fromJsonFactory = _$PageResultAuditLogItemFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is PageResultAuditLogItem &&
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

extension $PageResultAuditLogItemExtension on PageResultAuditLogItem {
  PageResultAuditLogItem copyWith({
    List<AuditLogItem>? items,
    bool? last,
    int? page,
    int? size,
    int? total,
  }) {
    return PageResultAuditLogItem(
      items: items ?? this.items,
      last: last ?? this.last,
      page: page ?? this.page,
      size: size ?? this.size,
      total: total ?? this.total,
    );
  }

  PageResultAuditLogItem copyWithWrapped({
    Wrapped<List<AuditLogItem>?>? items,
    Wrapped<bool?>? last,
    Wrapped<int?>? page,
    Wrapped<int?>? size,
    Wrapped<int?>? total,
  }) {
    return PageResultAuditLogItem(
      items: (items != null ? items.value : this.items),
      last: (last != null ? last.value : this.last),
      page: (page != null ? page.value : this.page),
      size: (size != null ? size.value : this.size),
      total: (total != null ? total.value : this.total),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class PageResultCommentView {
  const PageResultCommentView({
    this.items,
    this.last,
    this.page,
    this.size,
    this.total,
  });

  factory PageResultCommentView.fromJson(Map<String, dynamic> json) =>
      _$PageResultCommentViewFromJson(json);

  static const toJsonFactory = _$PageResultCommentViewToJson;
  Map<String, dynamic> toJson() => _$PageResultCommentViewToJson(this);

  @JsonKey(name: 'items', defaultValue: <CommentView>[])
  final List<CommentView>? items;
  @JsonKey(name: 'last')
  final bool? last;
  @JsonKey(name: 'page')
  final int? page;
  @JsonKey(name: 'size')
  final int? size;
  @JsonKey(name: 'total')
  final int? total;
  static const fromJsonFactory = _$PageResultCommentViewFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is PageResultCommentView &&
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

extension $PageResultCommentViewExtension on PageResultCommentView {
  PageResultCommentView copyWith({
    List<CommentView>? items,
    bool? last,
    int? page,
    int? size,
    int? total,
  }) {
    return PageResultCommentView(
      items: items ?? this.items,
      last: last ?? this.last,
      page: page ?? this.page,
      size: size ?? this.size,
      total: total ?? this.total,
    );
  }

  PageResultCommentView copyWithWrapped({
    Wrapped<List<CommentView>?>? items,
    Wrapped<bool?>? last,
    Wrapped<int?>? page,
    Wrapped<int?>? size,
    Wrapped<int?>? total,
  }) {
    return PageResultCommentView(
      items: (items != null ? items.value : this.items),
      last: (last != null ? last.value : this.last),
      page: (page != null ? page.value : this.page),
      size: (size != null ? size.value : this.size),
      total: (total != null ? total.value : this.total),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class PageResultCustomerDetail {
  const PageResultCustomerDetail({
    this.items,
    this.last,
    this.page,
    this.size,
    this.total,
  });

  factory PageResultCustomerDetail.fromJson(Map<String, dynamic> json) =>
      _$PageResultCustomerDetailFromJson(json);

  static const toJsonFactory = _$PageResultCustomerDetailToJson;
  Map<String, dynamic> toJson() => _$PageResultCustomerDetailToJson(this);

  @JsonKey(name: 'items', defaultValue: <CustomerDetail>[])
  final List<CustomerDetail>? items;
  @JsonKey(name: 'last')
  final bool? last;
  @JsonKey(name: 'page')
  final int? page;
  @JsonKey(name: 'size')
  final int? size;
  @JsonKey(name: 'total')
  final int? total;
  static const fromJsonFactory = _$PageResultCustomerDetailFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is PageResultCustomerDetail &&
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

extension $PageResultCustomerDetailExtension on PageResultCustomerDetail {
  PageResultCustomerDetail copyWith({
    List<CustomerDetail>? items,
    bool? last,
    int? page,
    int? size,
    int? total,
  }) {
    return PageResultCustomerDetail(
      items: items ?? this.items,
      last: last ?? this.last,
      page: page ?? this.page,
      size: size ?? this.size,
      total: total ?? this.total,
    );
  }

  PageResultCustomerDetail copyWithWrapped({
    Wrapped<List<CustomerDetail>?>? items,
    Wrapped<bool?>? last,
    Wrapped<int?>? page,
    Wrapped<int?>? size,
    Wrapped<int?>? total,
  }) {
    return PageResultCustomerDetail(
      items: (items != null ? items.value : this.items),
      last: (last != null ? last.value : this.last),
      page: (page != null ? page.value : this.page),
      size: (size != null ? size.value : this.size),
      total: (total != null ? total.value : this.total),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class PageResultCustomerLiaison {
  const PageResultCustomerLiaison({
    this.items,
    this.last,
    this.page,
    this.size,
    this.total,
  });

  factory PageResultCustomerLiaison.fromJson(Map<String, dynamic> json) =>
      _$PageResultCustomerLiaisonFromJson(json);

  static const toJsonFactory = _$PageResultCustomerLiaisonToJson;
  Map<String, dynamic> toJson() => _$PageResultCustomerLiaisonToJson(this);

  @JsonKey(name: 'items', defaultValue: <CustomerLiaison>[])
  final List<CustomerLiaison>? items;
  @JsonKey(name: 'last')
  final bool? last;
  @JsonKey(name: 'page')
  final int? page;
  @JsonKey(name: 'size')
  final int? size;
  @JsonKey(name: 'total')
  final int? total;
  static const fromJsonFactory = _$PageResultCustomerLiaisonFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is PageResultCustomerLiaison &&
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

extension $PageResultCustomerLiaisonExtension on PageResultCustomerLiaison {
  PageResultCustomerLiaison copyWith({
    List<CustomerLiaison>? items,
    bool? last,
    int? page,
    int? size,
    int? total,
  }) {
    return PageResultCustomerLiaison(
      items: items ?? this.items,
      last: last ?? this.last,
      page: page ?? this.page,
      size: size ?? this.size,
      total: total ?? this.total,
    );
  }

  PageResultCustomerLiaison copyWithWrapped({
    Wrapped<List<CustomerLiaison>?>? items,
    Wrapped<bool?>? last,
    Wrapped<int?>? page,
    Wrapped<int?>? size,
    Wrapped<int?>? total,
  }) {
    return PageResultCustomerLiaison(
      items: (items != null ? items.value : this.items),
      last: (last != null ? last.value : this.last),
      page: (page != null ? page.value : this.page),
      size: (size != null ? size.value : this.size),
      total: (total != null ? total.value : this.total),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class PageResultCustomerSummary {
  const PageResultCustomerSummary({
    this.items,
    this.last,
    this.page,
    this.size,
    this.total,
  });

  factory PageResultCustomerSummary.fromJson(Map<String, dynamic> json) =>
      _$PageResultCustomerSummaryFromJson(json);

  static const toJsonFactory = _$PageResultCustomerSummaryToJson;
  Map<String, dynamic> toJson() => _$PageResultCustomerSummaryToJson(this);

  @JsonKey(name: 'items', defaultValue: <CustomerSummary>[])
  final List<CustomerSummary>? items;
  @JsonKey(name: 'last')
  final bool? last;
  @JsonKey(name: 'page')
  final int? page;
  @JsonKey(name: 'size')
  final int? size;
  @JsonKey(name: 'total')
  final int? total;
  static const fromJsonFactory = _$PageResultCustomerSummaryFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is PageResultCustomerSummary &&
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

extension $PageResultCustomerSummaryExtension on PageResultCustomerSummary {
  PageResultCustomerSummary copyWith({
    List<CustomerSummary>? items,
    bool? last,
    int? page,
    int? size,
    int? total,
  }) {
    return PageResultCustomerSummary(
      items: items ?? this.items,
      last: last ?? this.last,
      page: page ?? this.page,
      size: size ?? this.size,
      total: total ?? this.total,
    );
  }

  PageResultCustomerSummary copyWithWrapped({
    Wrapped<List<CustomerSummary>?>? items,
    Wrapped<bool?>? last,
    Wrapped<int?>? page,
    Wrapped<int?>? size,
    Wrapped<int?>? total,
  }) {
    return PageResultCustomerSummary(
      items: (items != null ? items.value : this.items),
      last: (last != null ? last.value : this.last),
      page: (page != null ? page.value : this.page),
      size: (size != null ? size.value : this.size),
      total: (total != null ? total.value : this.total),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class PageResultCustomerUserGrantView {
  const PageResultCustomerUserGrantView({
    this.items,
    this.last,
    this.page,
    this.size,
    this.total,
  });

  factory PageResultCustomerUserGrantView.fromJson(Map<String, dynamic> json) =>
      _$PageResultCustomerUserGrantViewFromJson(json);

  static const toJsonFactory = _$PageResultCustomerUserGrantViewToJson;
  Map<String, dynamic> toJson() =>
      _$PageResultCustomerUserGrantViewToJson(this);

  @JsonKey(name: 'items', defaultValue: <CustomerUserGrantView>[])
  final List<CustomerUserGrantView>? items;
  @JsonKey(name: 'last')
  final bool? last;
  @JsonKey(name: 'page')
  final int? page;
  @JsonKey(name: 'size')
  final int? size;
  @JsonKey(name: 'total')
  final int? total;
  static const fromJsonFactory = _$PageResultCustomerUserGrantViewFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is PageResultCustomerUserGrantView &&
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

extension $PageResultCustomerUserGrantViewExtension
    on PageResultCustomerUserGrantView {
  PageResultCustomerUserGrantView copyWith({
    List<CustomerUserGrantView>? items,
    bool? last,
    int? page,
    int? size,
    int? total,
  }) {
    return PageResultCustomerUserGrantView(
      items: items ?? this.items,
      last: last ?? this.last,
      page: page ?? this.page,
      size: size ?? this.size,
      total: total ?? this.total,
    );
  }

  PageResultCustomerUserGrantView copyWithWrapped({
    Wrapped<List<CustomerUserGrantView>?>? items,
    Wrapped<bool?>? last,
    Wrapped<int?>? page,
    Wrapped<int?>? size,
    Wrapped<int?>? total,
  }) {
    return PageResultCustomerUserGrantView(
      items: (items != null ? items.value : this.items),
      last: (last != null ? last.value : this.last),
      page: (page != null ? page.value : this.page),
      size: (size != null ? size.value : this.size),
      total: (total != null ? total.value : this.total),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class PageResultDepartmentListSummary {
  const PageResultDepartmentListSummary({
    this.items,
    this.last,
    this.page,
    this.size,
    this.total,
  });

  factory PageResultDepartmentListSummary.fromJson(Map<String, dynamic> json) =>
      _$PageResultDepartmentListSummaryFromJson(json);

  static const toJsonFactory = _$PageResultDepartmentListSummaryToJson;
  Map<String, dynamic> toJson() =>
      _$PageResultDepartmentListSummaryToJson(this);

  @JsonKey(name: 'items', defaultValue: <DepartmentListSummary>[])
  final List<DepartmentListSummary>? items;
  @JsonKey(name: 'last')
  final bool? last;
  @JsonKey(name: 'page')
  final int? page;
  @JsonKey(name: 'size')
  final int? size;
  @JsonKey(name: 'total')
  final int? total;
  static const fromJsonFactory = _$PageResultDepartmentListSummaryFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is PageResultDepartmentListSummary &&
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

extension $PageResultDepartmentListSummaryExtension
    on PageResultDepartmentListSummary {
  PageResultDepartmentListSummary copyWith({
    List<DepartmentListSummary>? items,
    bool? last,
    int? page,
    int? size,
    int? total,
  }) {
    return PageResultDepartmentListSummary(
      items: items ?? this.items,
      last: last ?? this.last,
      page: page ?? this.page,
      size: size ?? this.size,
      total: total ?? this.total,
    );
  }

  PageResultDepartmentListSummary copyWithWrapped({
    Wrapped<List<DepartmentListSummary>?>? items,
    Wrapped<bool?>? last,
    Wrapped<int?>? page,
    Wrapped<int?>? size,
    Wrapped<int?>? total,
  }) {
    return PageResultDepartmentListSummary(
      items: (items != null ? items.value : this.items),
      last: (last != null ? last.value : this.last),
      page: (page != null ? page.value : this.page),
      size: (size != null ? size.value : this.size),
      total: (total != null ? total.value : this.total),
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
class PageResultJournalScopeView {
  const PageResultJournalScopeView({
    this.items,
    this.last,
    this.page,
    this.size,
    this.total,
  });

  factory PageResultJournalScopeView.fromJson(Map<String, dynamic> json) =>
      _$PageResultJournalScopeViewFromJson(json);

  static const toJsonFactory = _$PageResultJournalScopeViewToJson;
  Map<String, dynamic> toJson() => _$PageResultJournalScopeViewToJson(this);

  @JsonKey(name: 'items', defaultValue: <JournalScopeView>[])
  final List<JournalScopeView>? items;
  @JsonKey(name: 'last')
  final bool? last;
  @JsonKey(name: 'page')
  final int? page;
  @JsonKey(name: 'size')
  final int? size;
  @JsonKey(name: 'total')
  final int? total;
  static const fromJsonFactory = _$PageResultJournalScopeViewFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is PageResultJournalScopeView &&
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

extension $PageResultJournalScopeViewExtension on PageResultJournalScopeView {
  PageResultJournalScopeView copyWith({
    List<JournalScopeView>? items,
    bool? last,
    int? page,
    int? size,
    int? total,
  }) {
    return PageResultJournalScopeView(
      items: items ?? this.items,
      last: last ?? this.last,
      page: page ?? this.page,
      size: size ?? this.size,
      total: total ?? this.total,
    );
  }

  PageResultJournalScopeView copyWithWrapped({
    Wrapped<List<JournalScopeView>?>? items,
    Wrapped<bool?>? last,
    Wrapped<int?>? page,
    Wrapped<int?>? size,
    Wrapped<int?>? total,
  }) {
    return PageResultJournalScopeView(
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
class PageResultNotificationSummary {
  const PageResultNotificationSummary({
    this.items,
    this.last,
    this.page,
    this.size,
    this.total,
  });

  factory PageResultNotificationSummary.fromJson(Map<String, dynamic> json) =>
      _$PageResultNotificationSummaryFromJson(json);

  static const toJsonFactory = _$PageResultNotificationSummaryToJson;
  Map<String, dynamic> toJson() => _$PageResultNotificationSummaryToJson(this);

  @JsonKey(name: 'items', defaultValue: <NotificationSummary>[])
  final List<NotificationSummary>? items;
  @JsonKey(name: 'last')
  final bool? last;
  @JsonKey(name: 'page')
  final int? page;
  @JsonKey(name: 'size')
  final int? size;
  @JsonKey(name: 'total')
  final int? total;
  static const fromJsonFactory = _$PageResultNotificationSummaryFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is PageResultNotificationSummary &&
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

extension $PageResultNotificationSummaryExtension
    on PageResultNotificationSummary {
  PageResultNotificationSummary copyWith({
    List<NotificationSummary>? items,
    bool? last,
    int? page,
    int? size,
    int? total,
  }) {
    return PageResultNotificationSummary(
      items: items ?? this.items,
      last: last ?? this.last,
      page: page ?? this.page,
      size: size ?? this.size,
      total: total ?? this.total,
    );
  }

  PageResultNotificationSummary copyWithWrapped({
    Wrapped<List<NotificationSummary>?>? items,
    Wrapped<bool?>? last,
    Wrapped<int?>? page,
    Wrapped<int?>? size,
    Wrapped<int?>? total,
  }) {
    return PageResultNotificationSummary(
      items: (items != null ? items.value : this.items),
      last: (last != null ? last.value : this.last),
      page: (page != null ? page.value : this.page),
      size: (size != null ? size.value : this.size),
      total: (total != null ? total.value : this.total),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class PageResultSummary {
  const PageResultSummary({
    this.items,
    this.last,
    this.page,
    this.size,
    this.total,
  });

  factory PageResultSummary.fromJson(Map<String, dynamic> json) =>
      _$PageResultSummaryFromJson(json);

  static const toJsonFactory = _$PageResultSummaryToJson;
  Map<String, dynamic> toJson() => _$PageResultSummaryToJson(this);

  @JsonKey(name: 'items', defaultValue: <Summary>[])
  final List<Summary>? items;
  @JsonKey(name: 'last')
  final bool? last;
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

extension $PageResultSummaryExtension on PageResultSummary {
  PageResultSummary copyWith({
    List<Summary>? items,
    bool? last,
    int? page,
    int? size,
    int? total,
  }) {
    return PageResultSummary(
      items: items ?? this.items,
      last: last ?? this.last,
      page: page ?? this.page,
      size: size ?? this.size,
      total: total ?? this.total,
    );
  }

  PageResultSummary copyWithWrapped({
    Wrapped<List<Summary>?>? items,
    Wrapped<bool?>? last,
    Wrapped<int?>? page,
    Wrapped<int?>? size,
    Wrapped<int?>? total,
  }) {
    return PageResultSummary(
      items: (items != null ? items.value : this.items),
      last: (last != null ? last.value : this.last),
      page: (page != null ? page.value : this.page),
      size: (size != null ? size.value : this.size),
      total: (total != null ? total.value : this.total),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class PageResultTagView {
  const PageResultTagView({
    this.items,
    this.last,
    this.page,
    this.size,
    this.total,
  });

  factory PageResultTagView.fromJson(Map<String, dynamic> json) =>
      _$PageResultTagViewFromJson(json);

  static const toJsonFactory = _$PageResultTagViewToJson;
  Map<String, dynamic> toJson() => _$PageResultTagViewToJson(this);

  @JsonKey(name: 'items', defaultValue: <TagView>[])
  final List<TagView>? items;
  @JsonKey(name: 'last')
  final bool? last;
  @JsonKey(name: 'page')
  final int? page;
  @JsonKey(name: 'size')
  final int? size;
  @JsonKey(name: 'total')
  final int? total;
  static const fromJsonFactory = _$PageResultTagViewFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is PageResultTagView &&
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

extension $PageResultTagViewExtension on PageResultTagView {
  PageResultTagView copyWith({
    List<TagView>? items,
    bool? last,
    int? page,
    int? size,
    int? total,
  }) {
    return PageResultTagView(
      items: items ?? this.items,
      last: last ?? this.last,
      page: page ?? this.page,
      size: size ?? this.size,
      total: total ?? this.total,
    );
  }

  PageResultTagView copyWithWrapped({
    Wrapped<List<TagView>?>? items,
    Wrapped<bool?>? last,
    Wrapped<int?>? page,
    Wrapped<int?>? size,
    Wrapped<int?>? total,
  }) {
    return PageResultTagView(
      items: (items != null ? items.value : this.items),
      last: (last != null ? last.value : this.last),
      page: (page != null ? page.value : this.page),
      size: (size != null ? size.value : this.size),
      total: (total != null ? total.value : this.total),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class PageResultTaskHistoryTask {
  const PageResultTaskHistoryTask({
    this.items,
    this.last,
    this.page,
    this.size,
    this.total,
  });

  factory PageResultTaskHistoryTask.fromJson(Map<String, dynamic> json) =>
      _$PageResultTaskHistoryTaskFromJson(json);

  static const toJsonFactory = _$PageResultTaskHistoryTaskToJson;
  Map<String, dynamic> toJson() => _$PageResultTaskHistoryTaskToJson(this);

  @JsonKey(name: 'items', defaultValue: <TaskHistoryTask>[])
  final List<TaskHistoryTask>? items;
  @JsonKey(name: 'last')
  final bool? last;
  @JsonKey(name: 'page')
  final int? page;
  @JsonKey(name: 'size')
  final int? size;
  @JsonKey(name: 'total')
  final int? total;
  static const fromJsonFactory = _$PageResultTaskHistoryTaskFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is PageResultTaskHistoryTask &&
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

extension $PageResultTaskHistoryTaskExtension on PageResultTaskHistoryTask {
  PageResultTaskHistoryTask copyWith({
    List<TaskHistoryTask>? items,
    bool? last,
    int? page,
    int? size,
    int? total,
  }) {
    return PageResultTaskHistoryTask(
      items: items ?? this.items,
      last: last ?? this.last,
      page: page ?? this.page,
      size: size ?? this.size,
      total: total ?? this.total,
    );
  }

  PageResultTaskHistoryTask copyWithWrapped({
    Wrapped<List<TaskHistoryTask>?>? items,
    Wrapped<bool?>? last,
    Wrapped<int?>? page,
    Wrapped<int?>? size,
    Wrapped<int?>? total,
  }) {
    return PageResultTaskHistoryTask(
      items: (items != null ? items.value : this.items),
      last: (last != null ? last.value : this.last),
      page: (page != null ? page.value : this.page),
      size: (size != null ? size.value : this.size),
      total: (total != null ? total.value : this.total),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class PageResultTaskHistoryVersion {
  const PageResultTaskHistoryVersion({
    this.items,
    this.last,
    this.page,
    this.size,
    this.total,
  });

  factory PageResultTaskHistoryVersion.fromJson(Map<String, dynamic> json) =>
      _$PageResultTaskHistoryVersionFromJson(json);

  static const toJsonFactory = _$PageResultTaskHistoryVersionToJson;
  Map<String, dynamic> toJson() => _$PageResultTaskHistoryVersionToJson(this);

  @JsonKey(name: 'items', defaultValue: <TaskHistoryVersion>[])
  final List<TaskHistoryVersion>? items;
  @JsonKey(name: 'last')
  final bool? last;
  @JsonKey(name: 'page')
  final int? page;
  @JsonKey(name: 'size')
  final int? size;
  @JsonKey(name: 'total')
  final int? total;
  static const fromJsonFactory = _$PageResultTaskHistoryVersionFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is PageResultTaskHistoryVersion &&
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

extension $PageResultTaskHistoryVersionExtension
    on PageResultTaskHistoryVersion {
  PageResultTaskHistoryVersion copyWith({
    List<TaskHistoryVersion>? items,
    bool? last,
    int? page,
    int? size,
    int? total,
  }) {
    return PageResultTaskHistoryVersion(
      items: items ?? this.items,
      last: last ?? this.last,
      page: page ?? this.page,
      size: size ?? this.size,
      total: total ?? this.total,
    );
  }

  PageResultTaskHistoryVersion copyWithWrapped({
    Wrapped<List<TaskHistoryVersion>?>? items,
    Wrapped<bool?>? last,
    Wrapped<int?>? page,
    Wrapped<int?>? size,
    Wrapped<int?>? total,
  }) {
    return PageResultTaskHistoryVersion(
      items: (items != null ? items.value : this.items),
      last: (last != null ? last.value : this.last),
      page: (page != null ? page.value : this.page),
      size: (size != null ? size.value : this.size),
      total: (total != null ? total.value : this.total),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class PageResultTaskSummaryResponse {
  const PageResultTaskSummaryResponse({
    this.items,
    this.last,
    this.page,
    this.size,
    this.total,
  });

  factory PageResultTaskSummaryResponse.fromJson(Map<String, dynamic> json) =>
      _$PageResultTaskSummaryResponseFromJson(json);

  static const toJsonFactory = _$PageResultTaskSummaryResponseToJson;
  Map<String, dynamic> toJson() => _$PageResultTaskSummaryResponseToJson(this);

  @JsonKey(name: 'items', defaultValue: <TaskSummaryResponse>[])
  final List<TaskSummaryResponse>? items;
  @JsonKey(name: 'last')
  final bool? last;
  @JsonKey(name: 'page')
  final int? page;
  @JsonKey(name: 'size')
  final int? size;
  @JsonKey(name: 'total')
  final int? total;
  static const fromJsonFactory = _$PageResultTaskSummaryResponseFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is PageResultTaskSummaryResponse &&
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

extension $PageResultTaskSummaryResponseExtension
    on PageResultTaskSummaryResponse {
  PageResultTaskSummaryResponse copyWith({
    List<TaskSummaryResponse>? items,
    bool? last,
    int? page,
    int? size,
    int? total,
  }) {
    return PageResultTaskSummaryResponse(
      items: items ?? this.items,
      last: last ?? this.last,
      page: page ?? this.page,
      size: size ?? this.size,
      total: total ?? this.total,
    );
  }

  PageResultTaskSummaryResponse copyWithWrapped({
    Wrapped<List<TaskSummaryResponse>?>? items,
    Wrapped<bool?>? last,
    Wrapped<int?>? page,
    Wrapped<int?>? size,
    Wrapped<int?>? total,
  }) {
    return PageResultTaskSummaryResponse(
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
class PersonCalendarOverview {
  const PersonCalendarOverview({
    this.applicable,
    this.completed,
    this.email,
    this.executable,
    this.month,
    this.name,
    this.phone,
    this.userId,
  });

  factory PersonCalendarOverview.fromJson(Map<String, dynamic> json) =>
      _$PersonCalendarOverviewFromJson(json);

  static const toJsonFactory = _$PersonCalendarOverviewToJson;
  Map<String, dynamic> toJson() => _$PersonCalendarOverviewToJson(this);

  @JsonKey(name: 'applicable')
  final bool? applicable;
  @JsonKey(name: 'completed')
  final int? completed;
  @JsonKey(name: 'email')
  final String? email;
  @JsonKey(name: 'executable')
  final int? executable;
  @JsonKey(name: 'month')
  final String? month;
  @JsonKey(name: 'name')
  final String? name;
  @JsonKey(name: 'phone')
  final String? phone;
  @JsonKey(name: 'userId')
  final int? userId;
  static const fromJsonFactory = _$PersonCalendarOverviewFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is PersonCalendarOverview &&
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
            (identical(other.email, email) ||
                const DeepCollectionEquality().equals(other.email, email)) &&
            (identical(other.executable, executable) ||
                const DeepCollectionEquality().equals(
                  other.executable,
                  executable,
                )) &&
            (identical(other.month, month) ||
                const DeepCollectionEquality().equals(other.month, month)) &&
            (identical(other.name, name) ||
                const DeepCollectionEquality().equals(other.name, name)) &&
            (identical(other.phone, phone) ||
                const DeepCollectionEquality().equals(other.phone, phone)) &&
            (identical(other.userId, userId) ||
                const DeepCollectionEquality().equals(other.userId, userId)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(applicable) ^
      const DeepCollectionEquality().hash(completed) ^
      const DeepCollectionEquality().hash(email) ^
      const DeepCollectionEquality().hash(executable) ^
      const DeepCollectionEquality().hash(month) ^
      const DeepCollectionEquality().hash(name) ^
      const DeepCollectionEquality().hash(phone) ^
      const DeepCollectionEquality().hash(userId) ^
      runtimeType.hashCode;
}

extension $PersonCalendarOverviewExtension on PersonCalendarOverview {
  PersonCalendarOverview copyWith({
    bool? applicable,
    int? completed,
    String? email,
    int? executable,
    String? month,
    String? name,
    String? phone,
    int? userId,
  }) {
    return PersonCalendarOverview(
      applicable: applicable ?? this.applicable,
      completed: completed ?? this.completed,
      email: email ?? this.email,
      executable: executable ?? this.executable,
      month: month ?? this.month,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      userId: userId ?? this.userId,
    );
  }

  PersonCalendarOverview copyWithWrapped({
    Wrapped<bool?>? applicable,
    Wrapped<int?>? completed,
    Wrapped<String?>? email,
    Wrapped<int?>? executable,
    Wrapped<String?>? month,
    Wrapped<String?>? name,
    Wrapped<String?>? phone,
    Wrapped<int?>? userId,
  }) {
    return PersonCalendarOverview(
      applicable: (applicable != null ? applicable.value : this.applicable),
      completed: (completed != null ? completed.value : this.completed),
      email: (email != null ? email.value : this.email),
      executable: (executable != null ? executable.value : this.executable),
      month: (month != null ? month.value : this.month),
      name: (name != null ? name.value : this.name),
      phone: (phone != null ? phone.value : this.phone),
      userId: (userId != null ? userId.value : this.userId),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class PersonalTopTaskResponse {
  const PersonalTopTaskResponse({this.displayOrder, this.task});

  factory PersonalTopTaskResponse.fromJson(Map<String, dynamic> json) =>
      _$PersonalTopTaskResponseFromJson(json);

  static const toJsonFactory = _$PersonalTopTaskResponseToJson;
  Map<String, dynamic> toJson() => _$PersonalTopTaskResponseToJson(this);

  @JsonKey(name: 'displayOrder')
  final int? displayOrder;
  @JsonKey(name: 'task')
  final TaskSummaryResponse? task;
  static const fromJsonFactory = _$PersonalTopTaskResponseFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is PersonalTopTaskResponse &&
            (identical(other.displayOrder, displayOrder) ||
                const DeepCollectionEquality().equals(
                  other.displayOrder,
                  displayOrder,
                )) &&
            (identical(other.task, task) ||
                const DeepCollectionEquality().equals(other.task, task)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(displayOrder) ^
      const DeepCollectionEquality().hash(task) ^
      runtimeType.hashCode;
}

extension $PersonalTopTaskResponseExtension on PersonalTopTaskResponse {
  PersonalTopTaskResponse copyWith({
    int? displayOrder,
    TaskSummaryResponse? task,
  }) {
    return PersonalTopTaskResponse(
      displayOrder: displayOrder ?? this.displayOrder,
      task: task ?? this.task,
    );
  }

  PersonalTopTaskResponse copyWithWrapped({
    Wrapped<int?>? displayOrder,
    Wrapped<TaskSummaryResponse?>? task,
  }) {
    return PersonalTopTaskResponse(
      displayOrder: (displayOrder != null
          ? displayOrder.value
          : this.displayOrder),
      task: (task != null ? task.value : this.task),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class PersonalTopTasksRequest {
  const PersonalTopTasksRequest({required this.entries});

  factory PersonalTopTasksRequest.fromJson(Map<String, dynamic> json) =>
      _$PersonalTopTasksRequestFromJson(json);

  static const toJsonFactory = _$PersonalTopTasksRequestToJson;
  Map<String, dynamic> toJson() => _$PersonalTopTasksRequestToJson(this);

  @JsonKey(name: 'entries', defaultValue: <Entry>[])
  final List<Entry> entries;
  static const fromJsonFactory = _$PersonalTopTasksRequestFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is PersonalTopTasksRequest &&
            (identical(other.entries, entries) ||
                const DeepCollectionEquality().equals(other.entries, entries)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(entries) ^ runtimeType.hashCode;
}

extension $PersonalTopTasksRequestExtension on PersonalTopTasksRequest {
  PersonalTopTasksRequest copyWith({List<Entry>? entries}) {
    return PersonalTopTasksRequest(entries: entries ?? this.entries);
  }

  PersonalTopTasksRequest copyWithWrapped({Wrapped<List<Entry>>? entries}) {
    return PersonalTopTasksRequest(
      entries: (entries != null ? entries.value : this.entries),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class Registration {
  const Registration({
    this.email,
    this.password,
    this.phone,
    this.realName,
    this.setupCode,
    this.username,
  });

  factory Registration.fromJson(Map<String, dynamic> json) =>
      _$RegistrationFromJson(json);

  static const toJsonFactory = _$RegistrationToJson;
  Map<String, dynamic> toJson() => _$RegistrationToJson(this);

  @JsonKey(name: 'email')
  final String? email;
  @JsonKey(name: 'password')
  final String? password;
  @JsonKey(name: 'phone')
  final String? phone;
  @JsonKey(name: 'realName')
  final String? realName;
  @JsonKey(name: 'setupCode')
  final String? setupCode;
  @JsonKey(name: 'username')
  final String? username;
  static const fromJsonFactory = _$RegistrationFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is Registration &&
            (identical(other.email, email) ||
                const DeepCollectionEquality().equals(other.email, email)) &&
            (identical(other.password, password) ||
                const DeepCollectionEquality().equals(
                  other.password,
                  password,
                )) &&
            (identical(other.phone, phone) ||
                const DeepCollectionEquality().equals(other.phone, phone)) &&
            (identical(other.realName, realName) ||
                const DeepCollectionEquality().equals(
                  other.realName,
                  realName,
                )) &&
            (identical(other.setupCode, setupCode) ||
                const DeepCollectionEquality().equals(
                  other.setupCode,
                  setupCode,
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
      const DeepCollectionEquality().hash(email) ^
      const DeepCollectionEquality().hash(password) ^
      const DeepCollectionEquality().hash(phone) ^
      const DeepCollectionEquality().hash(realName) ^
      const DeepCollectionEquality().hash(setupCode) ^
      const DeepCollectionEquality().hash(username) ^
      runtimeType.hashCode;
}

extension $RegistrationExtension on Registration {
  Registration copyWith({
    String? email,
    String? password,
    String? phone,
    String? realName,
    String? setupCode,
    String? username,
  }) {
    return Registration(
      email: email ?? this.email,
      password: password ?? this.password,
      phone: phone ?? this.phone,
      realName: realName ?? this.realName,
      setupCode: setupCode ?? this.setupCode,
      username: username ?? this.username,
    );
  }

  Registration copyWithWrapped({
    Wrapped<String?>? email,
    Wrapped<String?>? password,
    Wrapped<String?>? phone,
    Wrapped<String?>? realName,
    Wrapped<String?>? setupCode,
    Wrapped<String?>? username,
  }) {
    return Registration(
      email: (email != null ? email.value : this.email),
      password: (password != null ? password.value : this.password),
      phone: (phone != null ? phone.value : this.phone),
      realName: (realName != null ? realName.value : this.realName),
      setupCode: (setupCode != null ? setupCode.value : this.setupCode),
      username: (username != null ? username.value : this.username),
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
    this.canRetry,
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

  @JsonKey(name: 'canRetry')
  final bool? canRetry;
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
            (identical(other.canRetry, canRetry) ||
                const DeepCollectionEquality().equals(
                  other.canRetry,
                  canRetry,
                )) &&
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
      const DeepCollectionEquality().hash(canRetry) ^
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
    bool? canRetry,
    DateTime? generatedAt,
    int? holderId,
    GenerationAttempt? lastAttempt,
    ReportContent? report,
    DateTime? reportDate,
    String? status,
  }) {
    return ReportReadResult(
      canRetry: canRetry ?? this.canRetry,
      generatedAt: generatedAt ?? this.generatedAt,
      holderId: holderId ?? this.holderId,
      lastAttempt: lastAttempt ?? this.lastAttempt,
      report: report ?? this.report,
      reportDate: reportDate ?? this.reportDate,
      status: status ?? this.status,
    );
  }

  ReportReadResult copyWithWrapped({
    Wrapped<bool?>? canRetry,
    Wrapped<DateTime?>? generatedAt,
    Wrapped<int?>? holderId,
    Wrapped<GenerationAttempt?>? lastAttempt,
    Wrapped<ReportContent?>? report,
    Wrapped<DateTime?>? reportDate,
    Wrapped<String?>? status,
  }) {
    return ReportReadResult(
      canRetry: (canRetry != null ? canRetry.value : this.canRetry),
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
class SelfUpdateRequest {
  const SelfUpdateRequest({this.email, this.mbti, this.phone});

  factory SelfUpdateRequest.fromJson(Map<String, dynamic> json) =>
      _$SelfUpdateRequestFromJson(json);

  static const toJsonFactory = _$SelfUpdateRequestToJson;
  Map<String, dynamic> toJson() => _$SelfUpdateRequestToJson(this);

  @JsonKey(name: 'email')
  final String? email;
  @JsonKey(name: 'mbti')
  final String? mbti;
  @JsonKey(name: 'phone')
  final String? phone;
  static const fromJsonFactory = _$SelfUpdateRequestFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is SelfUpdateRequest &&
            (identical(other.email, email) ||
                const DeepCollectionEquality().equals(other.email, email)) &&
            (identical(other.mbti, mbti) ||
                const DeepCollectionEquality().equals(other.mbti, mbti)) &&
            (identical(other.phone, phone) ||
                const DeepCollectionEquality().equals(other.phone, phone)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(email) ^
      const DeepCollectionEquality().hash(mbti) ^
      const DeepCollectionEquality().hash(phone) ^
      runtimeType.hashCode;
}

extension $SelfUpdateRequestExtension on SelfUpdateRequest {
  SelfUpdateRequest copyWith({String? email, String? mbti, String? phone}) {
    return SelfUpdateRequest(
      email: email ?? this.email,
      mbti: mbti ?? this.mbti,
      phone: phone ?? this.phone,
    );
  }

  SelfUpdateRequest copyWithWrapped({
    Wrapped<String?>? email,
    Wrapped<String?>? mbti,
    Wrapped<String?>? phone,
  }) {
    return SelfUpdateRequest(
      email: (email != null ? email.value : this.email),
      mbti: (mbti != null ? mbti.value : this.mbti),
      phone: (phone != null ? phone.value : this.phone),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class SessionInfo {
  const SessionInfo({this.adminAdmission, this.expiresAt, this.user});

  factory SessionInfo.fromJson(Map<String, dynamic> json) =>
      _$SessionInfoFromJson(json);

  static const toJsonFactory = _$SessionInfoToJson;
  Map<String, dynamic> toJson() => _$SessionInfoToJson(this);

  @JsonKey(name: 'adminAdmission')
  final String? adminAdmission;
  @JsonKey(name: 'expiresAt')
  final DateTime? expiresAt;
  @JsonKey(name: 'user')
  final AuthUser? user;
  static const fromJsonFactory = _$SessionInfoFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is SessionInfo &&
            (identical(other.adminAdmission, adminAdmission) ||
                const DeepCollectionEquality().equals(
                  other.adminAdmission,
                  adminAdmission,
                )) &&
            (identical(other.expiresAt, expiresAt) ||
                const DeepCollectionEquality().equals(
                  other.expiresAt,
                  expiresAt,
                )) &&
            (identical(other.user, user) ||
                const DeepCollectionEquality().equals(other.user, user)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(adminAdmission) ^
      const DeepCollectionEquality().hash(expiresAt) ^
      const DeepCollectionEquality().hash(user) ^
      runtimeType.hashCode;
}

extension $SessionInfoExtension on SessionInfo {
  SessionInfo copyWith({
    String? adminAdmission,
    DateTime? expiresAt,
    AuthUser? user,
  }) {
    return SessionInfo(
      adminAdmission: adminAdmission ?? this.adminAdmission,
      expiresAt: expiresAt ?? this.expiresAt,
      user: user ?? this.user,
    );
  }

  SessionInfo copyWithWrapped({
    Wrapped<String?>? adminAdmission,
    Wrapped<DateTime?>? expiresAt,
    Wrapped<AuthUser?>? user,
  }) {
    return SessionInfo(
      adminAdmission: (adminAdmission != null
          ? adminAdmission.value
          : this.adminAdmission),
      expiresAt: (expiresAt != null ? expiresAt.value : this.expiresAt),
      user: (user != null ? user.value : this.user),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class SetupStatus {
  const SetupStatus({this.pending});

  factory SetupStatus.fromJson(Map<String, dynamic> json) =>
      _$SetupStatusFromJson(json);

  static const toJsonFactory = _$SetupStatusToJson;
  Map<String, dynamic> toJson() => _$SetupStatusToJson(this);

  @JsonKey(name: 'pending')
  final bool? pending;
  static const fromJsonFactory = _$SetupStatusFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is SetupStatus &&
            (identical(other.pending, pending) ||
                const DeepCollectionEquality().equals(other.pending, pending)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(pending) ^ runtimeType.hashCode;
}

extension $SetupStatusExtension on SetupStatus {
  SetupStatus copyWith({bool? pending}) {
    return SetupStatus(pending: pending ?? this.pending);
  }

  SetupStatus copyWithWrapped({Wrapped<bool?>? pending}) {
    return SetupStatus(
      pending: (pending != null ? pending.value : this.pending),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class StreamingResponseBody {
  const StreamingResponseBody();

  factory StreamingResponseBody.fromJson(Map<String, dynamic> json) =>
      _$StreamingResponseBodyFromJson(json);

  static const toJsonFactory = _$StreamingResponseBodyToJson;
  Map<String, dynamic> toJson() => _$StreamingResponseBodyToJson(this);

  static const fromJsonFactory = _$StreamingResponseBodyFromJson;

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode => runtimeType.hashCode;
}

@JsonSerializable(explicitToJson: true)
class Summary {
  const Summary({
    this.avatarUrl,
    this.departmentId,
    this.mbti,
    this.phone,
    this.position,
    this.realName,
    this.status,
    this.teamId,
    this.userId,
    this.username,
  });

  factory Summary.fromJson(Map<String, dynamic> json) =>
      _$SummaryFromJson(json);

  static const toJsonFactory = _$SummaryToJson;
  Map<String, dynamic> toJson() => _$SummaryToJson(this);

  @JsonKey(name: 'avatarUrl')
  final String? avatarUrl;
  @JsonKey(name: 'departmentId')
  final int? departmentId;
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
  @JsonKey(name: 'teamId')
  final int? teamId;
  @JsonKey(name: 'userId')
  final int? userId;
  @JsonKey(name: 'username')
  final String? username;
  static const fromJsonFactory = _$SummaryFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is Summary &&
            (identical(other.avatarUrl, avatarUrl) ||
                const DeepCollectionEquality().equals(
                  other.avatarUrl,
                  avatarUrl,
                )) &&
            (identical(other.departmentId, departmentId) ||
                const DeepCollectionEquality().equals(
                  other.departmentId,
                  departmentId,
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
            (identical(other.teamId, teamId) ||
                const DeepCollectionEquality().equals(other.teamId, teamId)) &&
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
      const DeepCollectionEquality().hash(avatarUrl) ^
      const DeepCollectionEquality().hash(departmentId) ^
      const DeepCollectionEquality().hash(mbti) ^
      const DeepCollectionEquality().hash(phone) ^
      const DeepCollectionEquality().hash(position) ^
      const DeepCollectionEquality().hash(realName) ^
      const DeepCollectionEquality().hash(status) ^
      const DeepCollectionEquality().hash(teamId) ^
      const DeepCollectionEquality().hash(userId) ^
      const DeepCollectionEquality().hash(username) ^
      runtimeType.hashCode;
}

extension $SummaryExtension on Summary {
  Summary copyWith({
    String? avatarUrl,
    int? departmentId,
    String? mbti,
    String? phone,
    String? position,
    String? realName,
    String? status,
    int? teamId,
    int? userId,
    String? username,
  }) {
    return Summary(
      avatarUrl: avatarUrl ?? this.avatarUrl,
      departmentId: departmentId ?? this.departmentId,
      mbti: mbti ?? this.mbti,
      phone: phone ?? this.phone,
      position: position ?? this.position,
      realName: realName ?? this.realName,
      status: status ?? this.status,
      teamId: teamId ?? this.teamId,
      userId: userId ?? this.userId,
      username: username ?? this.username,
    );
  }

  Summary copyWithWrapped({
    Wrapped<String?>? avatarUrl,
    Wrapped<int?>? departmentId,
    Wrapped<String?>? mbti,
    Wrapped<String?>? phone,
    Wrapped<String?>? position,
    Wrapped<String?>? realName,
    Wrapped<String?>? status,
    Wrapped<int?>? teamId,
    Wrapped<int?>? userId,
    Wrapped<String?>? username,
  }) {
    return Summary(
      avatarUrl: (avatarUrl != null ? avatarUrl.value : this.avatarUrl),
      departmentId: (departmentId != null
          ? departmentId.value
          : this.departmentId),
      mbti: (mbti != null ? mbti.value : this.mbti),
      phone: (phone != null ? phone.value : this.phone),
      position: (position != null ? position.value : this.position),
      realName: (realName != null ? realName.value : this.realName),
      status: (status != null ? status.value : this.status),
      teamId: (teamId != null ? teamId.value : this.teamId),
      userId: (userId != null ? userId.value : this.userId),
      username: (username != null ? username.value : this.username),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class TagOrderRequest {
  const TagOrderRequest({this.tagIds});

  factory TagOrderRequest.fromJson(Map<String, dynamic> json) =>
      _$TagOrderRequestFromJson(json);

  static const toJsonFactory = _$TagOrderRequestToJson;
  Map<String, dynamic> toJson() => _$TagOrderRequestToJson(this);

  @JsonKey(name: 'tagIds', defaultValue: <int>[])
  final List<int>? tagIds;
  static const fromJsonFactory = _$TagOrderRequestFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is TagOrderRequest &&
            (identical(other.tagIds, tagIds) ||
                const DeepCollectionEquality().equals(other.tagIds, tagIds)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(tagIds) ^ runtimeType.hashCode;
}

extension $TagOrderRequestExtension on TagOrderRequest {
  TagOrderRequest copyWith({List<int>? tagIds}) {
    return TagOrderRequest(tagIds: tagIds ?? this.tagIds);
  }

  TagOrderRequest copyWithWrapped({Wrapped<List<int>?>? tagIds}) {
    return TagOrderRequest(
      tagIds: (tagIds != null ? tagIds.value : this.tagIds),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class TagView {
  const TagView({this.colorTagHex, this.content, this.tagId});

  factory TagView.fromJson(Map<String, dynamic> json) =>
      _$TagViewFromJson(json);

  static const toJsonFactory = _$TagViewToJson;
  Map<String, dynamic> toJson() => _$TagViewToJson(this);

  @JsonKey(name: 'colorTagHex')
  final String? colorTagHex;
  @JsonKey(name: 'content')
  final String? content;
  @JsonKey(name: 'tagId')
  final int? tagId;
  static const fromJsonFactory = _$TagViewFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is TagView &&
            (identical(other.colorTagHex, colorTagHex) ||
                const DeepCollectionEquality().equals(
                  other.colorTagHex,
                  colorTagHex,
                )) &&
            (identical(other.content, content) ||
                const DeepCollectionEquality().equals(
                  other.content,
                  content,
                )) &&
            (identical(other.tagId, tagId) ||
                const DeepCollectionEquality().equals(other.tagId, tagId)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(colorTagHex) ^
      const DeepCollectionEquality().hash(content) ^
      const DeepCollectionEquality().hash(tagId) ^
      runtimeType.hashCode;
}

extension $TagViewExtension on TagView {
  TagView copyWith({String? colorTagHex, String? content, int? tagId}) {
    return TagView(
      colorTagHex: colorTagHex ?? this.colorTagHex,
      content: content ?? this.content,
      tagId: tagId ?? this.tagId,
    );
  }

  TagView copyWithWrapped({
    Wrapped<String?>? colorTagHex,
    Wrapped<String?>? content,
    Wrapped<int?>? tagId,
  }) {
    return TagView(
      colorTagHex: (colorTagHex != null ? colorTagHex.value : this.colorTagHex),
      content: (content != null ? content.value : this.content),
      tagId: (tagId != null ? tagId.value : this.tagId),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class TagWrite {
  const TagWrite({required this.colorTagHex, required this.content});

  factory TagWrite.fromJson(Map<String, dynamic> json) =>
      _$TagWriteFromJson(json);

  static const toJsonFactory = _$TagWriteToJson;
  Map<String, dynamic> toJson() => _$TagWriteToJson(this);

  @JsonKey(name: 'colorTagHex')
  final String colorTagHex;
  @JsonKey(name: 'content')
  final String content;
  static const fromJsonFactory = _$TagWriteFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is TagWrite &&
            (identical(other.colorTagHex, colorTagHex) ||
                const DeepCollectionEquality().equals(
                  other.colorTagHex,
                  colorTagHex,
                )) &&
            (identical(other.content, content) ||
                const DeepCollectionEquality().equals(other.content, content)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(colorTagHex) ^
      const DeepCollectionEquality().hash(content) ^
      runtimeType.hashCode;
}

extension $TagWriteExtension on TagWrite {
  TagWrite copyWith({String? colorTagHex, String? content}) {
    return TagWrite(
      colorTagHex: colorTagHex ?? this.colorTagHex,
      content: content ?? this.content,
    );
  }

  TagWrite copyWithWrapped({
    Wrapped<String>? colorTagHex,
    Wrapped<String>? content,
  }) {
    return TagWrite(
      colorTagHex: (colorTagHex != null ? colorTagHex.value : this.colorTagHex),
      content: (content != null ? content.value : this.content),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class TaskAssigneesRequest {
  const TaskAssigneesRequest({required this.userIds});

  factory TaskAssigneesRequest.fromJson(Map<String, dynamic> json) =>
      _$TaskAssigneesRequestFromJson(json);

  static const toJsonFactory = _$TaskAssigneesRequestToJson;
  Map<String, dynamic> toJson() => _$TaskAssigneesRequestToJson(this);

  @JsonKey(name: 'userIds', defaultValue: <int>[])
  final List<int> userIds;
  static const fromJsonFactory = _$TaskAssigneesRequestFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is TaskAssigneesRequest &&
            (identical(other.userIds, userIds) ||
                const DeepCollectionEquality().equals(other.userIds, userIds)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(userIds) ^ runtimeType.hashCode;
}

extension $TaskAssigneesRequestExtension on TaskAssigneesRequest {
  TaskAssigneesRequest copyWith({List<int>? userIds}) {
    return TaskAssigneesRequest(userIds: userIds ?? this.userIds);
  }

  TaskAssigneesRequest copyWithWrapped({Wrapped<List<int>>? userIds}) {
    return TaskAssigneesRequest(
      userIds: (userIds != null ? userIds.value : this.userIds),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class TaskCreateRequest {
  const TaskCreateRequest({
    this.allDay,
    required this.assigneeUserIds,
    this.customerIds,
    this.departmentId,
    this.detail,
    required this.endTime,
    this.initialTagIds,
    required this.name,
    required this.startTime,
  });

  factory TaskCreateRequest.fromJson(Map<String, dynamic> json) =>
      _$TaskCreateRequestFromJson(json);

  static const toJsonFactory = _$TaskCreateRequestToJson;
  Map<String, dynamic> toJson() => _$TaskCreateRequestToJson(this);

  @JsonKey(name: 'allDay', defaultValue: false)
  final bool? allDay;
  @JsonKey(name: 'assigneeUserIds', defaultValue: <int>[])
  final List<int> assigneeUserIds;
  @JsonKey(name: 'customerIds', defaultValue: <int>[])
  final List<int>? customerIds;
  @JsonKey(name: 'departmentId')
  final int? departmentId;
  @JsonKey(name: 'detail')
  final String? detail;
  @JsonKey(name: 'endTime')
  final DateTime endTime;
  @JsonKey(name: 'initialTagIds', defaultValue: <int>[])
  final List<int>? initialTagIds;
  @JsonKey(name: 'name')
  final String name;
  @JsonKey(name: 'startTime')
  final DateTime startTime;
  static const fromJsonFactory = _$TaskCreateRequestFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is TaskCreateRequest &&
            (identical(other.allDay, allDay) ||
                const DeepCollectionEquality().equals(other.allDay, allDay)) &&
            (identical(other.assigneeUserIds, assigneeUserIds) ||
                const DeepCollectionEquality().equals(
                  other.assigneeUserIds,
                  assigneeUserIds,
                )) &&
            (identical(other.customerIds, customerIds) ||
                const DeepCollectionEquality().equals(
                  other.customerIds,
                  customerIds,
                )) &&
            (identical(other.departmentId, departmentId) ||
                const DeepCollectionEquality().equals(
                  other.departmentId,
                  departmentId,
                )) &&
            (identical(other.detail, detail) ||
                const DeepCollectionEquality().equals(other.detail, detail)) &&
            (identical(other.endTime, endTime) ||
                const DeepCollectionEquality().equals(
                  other.endTime,
                  endTime,
                )) &&
            (identical(other.initialTagIds, initialTagIds) ||
                const DeepCollectionEquality().equals(
                  other.initialTagIds,
                  initialTagIds,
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
      const DeepCollectionEquality().hash(allDay) ^
      const DeepCollectionEquality().hash(assigneeUserIds) ^
      const DeepCollectionEquality().hash(customerIds) ^
      const DeepCollectionEquality().hash(departmentId) ^
      const DeepCollectionEquality().hash(detail) ^
      const DeepCollectionEquality().hash(endTime) ^
      const DeepCollectionEquality().hash(initialTagIds) ^
      const DeepCollectionEquality().hash(name) ^
      const DeepCollectionEquality().hash(startTime) ^
      runtimeType.hashCode;
}

extension $TaskCreateRequestExtension on TaskCreateRequest {
  TaskCreateRequest copyWith({
    bool? allDay,
    List<int>? assigneeUserIds,
    List<int>? customerIds,
    int? departmentId,
    String? detail,
    DateTime? endTime,
    List<int>? initialTagIds,
    String? name,
    DateTime? startTime,
  }) {
    return TaskCreateRequest(
      allDay: allDay ?? this.allDay,
      assigneeUserIds: assigneeUserIds ?? this.assigneeUserIds,
      customerIds: customerIds ?? this.customerIds,
      departmentId: departmentId ?? this.departmentId,
      detail: detail ?? this.detail,
      endTime: endTime ?? this.endTime,
      initialTagIds: initialTagIds ?? this.initialTagIds,
      name: name ?? this.name,
      startTime: startTime ?? this.startTime,
    );
  }

  TaskCreateRequest copyWithWrapped({
    Wrapped<bool?>? allDay,
    Wrapped<List<int>>? assigneeUserIds,
    Wrapped<List<int>?>? customerIds,
    Wrapped<int?>? departmentId,
    Wrapped<String?>? detail,
    Wrapped<DateTime>? endTime,
    Wrapped<List<int>?>? initialTagIds,
    Wrapped<String>? name,
    Wrapped<DateTime>? startTime,
  }) {
    return TaskCreateRequest(
      allDay: (allDay != null ? allDay.value : this.allDay),
      assigneeUserIds: (assigneeUserIds != null
          ? assigneeUserIds.value
          : this.assigneeUserIds),
      customerIds: (customerIds != null ? customerIds.value : this.customerIds),
      departmentId: (departmentId != null
          ? departmentId.value
          : this.departmentId),
      detail: (detail != null ? detail.value : this.detail),
      endTime: (endTime != null ? endTime.value : this.endTime),
      initialTagIds: (initialTagIds != null
          ? initialTagIds.value
          : this.initialTagIds),
      name: (name != null ? name.value : this.name),
      startTime: (startTime != null ? startTime.value : this.startTime),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class TaskDetailResponse {
  const TaskDetailResponse({
    this.allDay,
    this.assigneeIds,
    this.completedTime,
    this.createdTime,
    this.creatorId,
    this.departmentId,
    this.detail,
    this.endTime,
    this.handoverRequest,
    this.id,
    this.name,
    this.responsibleUserId,
    this.reviewEligible,
    this.startTime,
    this.status,
    this.tags,
  });

  factory TaskDetailResponse.fromJson(Map<String, dynamic> json) =>
      _$TaskDetailResponseFromJson(json);

  static const toJsonFactory = _$TaskDetailResponseToJson;
  Map<String, dynamic> toJson() => _$TaskDetailResponseToJson(this);

  @JsonKey(name: 'allDay')
  final bool? allDay;
  @JsonKey(name: 'assigneeIds', defaultValue: <int>[])
  final List<int>? assigneeIds;
  @JsonKey(name: 'completedTime')
  final DateTime? completedTime;
  @JsonKey(name: 'createdTime')
  final DateTime? createdTime;
  @JsonKey(name: 'creatorId')
  final int? creatorId;
  @JsonKey(name: 'departmentId')
  final int? departmentId;
  @JsonKey(name: 'detail')
  final String? detail;
  @JsonKey(name: 'endTime')
  final DateTime? endTime;
  @JsonKey(name: 'handoverRequest')
  final HandoverView? handoverRequest;
  @JsonKey(name: 'id')
  final int? id;
  @JsonKey(name: 'name')
  final String? name;
  @JsonKey(name: 'responsibleUserId')
  final int? responsibleUserId;
  @JsonKey(name: 'reviewEligible')
  final bool? reviewEligible;
  @JsonKey(name: 'startTime')
  final DateTime? startTime;
  @JsonKey(
    name: 'status',
    toJson: taskDetailResponseStatusNullableToJson,
    fromJson: taskDetailResponseStatusNullableFromJson,
  )
  final enums.TaskDetailResponseStatus? status;
  @JsonKey(name: 'tags', defaultValue: <TagView>[])
  final List<TagView>? tags;
  static const fromJsonFactory = _$TaskDetailResponseFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is TaskDetailResponse &&
            (identical(other.allDay, allDay) ||
                const DeepCollectionEquality().equals(other.allDay, allDay)) &&
            (identical(other.assigneeIds, assigneeIds) ||
                const DeepCollectionEquality().equals(
                  other.assigneeIds,
                  assigneeIds,
                )) &&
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
            (identical(other.departmentId, departmentId) ||
                const DeepCollectionEquality().equals(
                  other.departmentId,
                  departmentId,
                )) &&
            (identical(other.detail, detail) ||
                const DeepCollectionEquality().equals(other.detail, detail)) &&
            (identical(other.endTime, endTime) ||
                const DeepCollectionEquality().equals(
                  other.endTime,
                  endTime,
                )) &&
            (identical(other.handoverRequest, handoverRequest) ||
                const DeepCollectionEquality().equals(
                  other.handoverRequest,
                  handoverRequest,
                )) &&
            (identical(other.id, id) ||
                const DeepCollectionEquality().equals(other.id, id)) &&
            (identical(other.name, name) ||
                const DeepCollectionEquality().equals(other.name, name)) &&
            (identical(other.responsibleUserId, responsibleUserId) ||
                const DeepCollectionEquality().equals(
                  other.responsibleUserId,
                  responsibleUserId,
                )) &&
            (identical(other.reviewEligible, reviewEligible) ||
                const DeepCollectionEquality().equals(
                  other.reviewEligible,
                  reviewEligible,
                )) &&
            (identical(other.startTime, startTime) ||
                const DeepCollectionEquality().equals(
                  other.startTime,
                  startTime,
                )) &&
            (identical(other.status, status) ||
                const DeepCollectionEquality().equals(other.status, status)) &&
            (identical(other.tags, tags) ||
                const DeepCollectionEquality().equals(other.tags, tags)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(allDay) ^
      const DeepCollectionEquality().hash(assigneeIds) ^
      const DeepCollectionEquality().hash(completedTime) ^
      const DeepCollectionEquality().hash(createdTime) ^
      const DeepCollectionEquality().hash(creatorId) ^
      const DeepCollectionEquality().hash(departmentId) ^
      const DeepCollectionEquality().hash(detail) ^
      const DeepCollectionEquality().hash(endTime) ^
      const DeepCollectionEquality().hash(handoverRequest) ^
      const DeepCollectionEquality().hash(id) ^
      const DeepCollectionEquality().hash(name) ^
      const DeepCollectionEquality().hash(responsibleUserId) ^
      const DeepCollectionEquality().hash(reviewEligible) ^
      const DeepCollectionEquality().hash(startTime) ^
      const DeepCollectionEquality().hash(status) ^
      const DeepCollectionEquality().hash(tags) ^
      runtimeType.hashCode;
}

extension $TaskDetailResponseExtension on TaskDetailResponse {
  TaskDetailResponse copyWith({
    bool? allDay,
    List<int>? assigneeIds,
    DateTime? completedTime,
    DateTime? createdTime,
    int? creatorId,
    int? departmentId,
    String? detail,
    DateTime? endTime,
    HandoverView? handoverRequest,
    int? id,
    String? name,
    int? responsibleUserId,
    bool? reviewEligible,
    DateTime? startTime,
    enums.TaskDetailResponseStatus? status,
    List<TagView>? tags,
  }) {
    return TaskDetailResponse(
      allDay: allDay ?? this.allDay,
      assigneeIds: assigneeIds ?? this.assigneeIds,
      completedTime: completedTime ?? this.completedTime,
      createdTime: createdTime ?? this.createdTime,
      creatorId: creatorId ?? this.creatorId,
      departmentId: departmentId ?? this.departmentId,
      detail: detail ?? this.detail,
      endTime: endTime ?? this.endTime,
      handoverRequest: handoverRequest ?? this.handoverRequest,
      id: id ?? this.id,
      name: name ?? this.name,
      responsibleUserId: responsibleUserId ?? this.responsibleUserId,
      reviewEligible: reviewEligible ?? this.reviewEligible,
      startTime: startTime ?? this.startTime,
      status: status ?? this.status,
      tags: tags ?? this.tags,
    );
  }

  TaskDetailResponse copyWithWrapped({
    Wrapped<bool?>? allDay,
    Wrapped<List<int>?>? assigneeIds,
    Wrapped<DateTime?>? completedTime,
    Wrapped<DateTime?>? createdTime,
    Wrapped<int?>? creatorId,
    Wrapped<int?>? departmentId,
    Wrapped<String?>? detail,
    Wrapped<DateTime?>? endTime,
    Wrapped<HandoverView?>? handoverRequest,
    Wrapped<int?>? id,
    Wrapped<String?>? name,
    Wrapped<int?>? responsibleUserId,
    Wrapped<bool?>? reviewEligible,
    Wrapped<DateTime?>? startTime,
    Wrapped<enums.TaskDetailResponseStatus?>? status,
    Wrapped<List<TagView>?>? tags,
  }) {
    return TaskDetailResponse(
      allDay: (allDay != null ? allDay.value : this.allDay),
      assigneeIds: (assigneeIds != null ? assigneeIds.value : this.assigneeIds),
      completedTime: (completedTime != null
          ? completedTime.value
          : this.completedTime),
      createdTime: (createdTime != null ? createdTime.value : this.createdTime),
      creatorId: (creatorId != null ? creatorId.value : this.creatorId),
      departmentId: (departmentId != null
          ? departmentId.value
          : this.departmentId),
      detail: (detail != null ? detail.value : this.detail),
      endTime: (endTime != null ? endTime.value : this.endTime),
      handoverRequest: (handoverRequest != null
          ? handoverRequest.value
          : this.handoverRequest),
      id: (id != null ? id.value : this.id),
      name: (name != null ? name.value : this.name),
      responsibleUserId: (responsibleUserId != null
          ? responsibleUserId.value
          : this.responsibleUserId),
      reviewEligible: (reviewEligible != null
          ? reviewEligible.value
          : this.reviewEligible),
      startTime: (startTime != null ? startTime.value : this.startTime),
      status: (status != null ? status.value : this.status),
      tags: (tags != null ? tags.value : this.tags),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class TaskEditRequest {
  const TaskEditRequest({
    this.allDay,
    this.detail,
    required this.endTime,
    required this.name,
    required this.startTime,
  });

  factory TaskEditRequest.fromJson(Map<String, dynamic> json) =>
      _$TaskEditRequestFromJson(json);

  static const toJsonFactory = _$TaskEditRequestToJson;
  Map<String, dynamic> toJson() => _$TaskEditRequestToJson(this);

  @JsonKey(name: 'allDay')
  final bool? allDay;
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
            (identical(other.allDay, allDay) ||
                const DeepCollectionEquality().equals(other.allDay, allDay)) &&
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
      const DeepCollectionEquality().hash(allDay) ^
      const DeepCollectionEquality().hash(detail) ^
      const DeepCollectionEquality().hash(endTime) ^
      const DeepCollectionEquality().hash(name) ^
      const DeepCollectionEquality().hash(startTime) ^
      runtimeType.hashCode;
}

extension $TaskEditRequestExtension on TaskEditRequest {
  TaskEditRequest copyWith({
    bool? allDay,
    String? detail,
    DateTime? endTime,
    String? name,
    DateTime? startTime,
  }) {
    return TaskEditRequest(
      allDay: allDay ?? this.allDay,
      detail: detail ?? this.detail,
      endTime: endTime ?? this.endTime,
      name: name ?? this.name,
      startTime: startTime ?? this.startTime,
    );
  }

  TaskEditRequest copyWithWrapped({
    Wrapped<bool?>? allDay,
    Wrapped<String?>? detail,
    Wrapped<DateTime>? endTime,
    Wrapped<String>? name,
    Wrapped<DateTime>? startTime,
  }) {
    return TaskEditRequest(
      allDay: (allDay != null ? allDay.value : this.allDay),
      detail: (detail != null ? detail.value : this.detail),
      endTime: (endTime != null ? endTime.value : this.endTime),
      name: (name != null ? name.value : this.name),
      startTime: (startTime != null ? startTime.value : this.startTime),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class TaskHistoryDetail {
  const TaskHistoryDetail({
    this.canRestore,
    this.currentToken,
    this.latestVersionId,
    this.snapshot,
    this.version,
  });

  factory TaskHistoryDetail.fromJson(Map<String, dynamic> json) =>
      _$TaskHistoryDetailFromJson(json);

  static const toJsonFactory = _$TaskHistoryDetailToJson;
  Map<String, dynamic> toJson() => _$TaskHistoryDetailToJson(this);

  @JsonKey(name: 'canRestore')
  final bool? canRestore;
  @JsonKey(name: 'currentToken')
  final String? currentToken;
  @JsonKey(name: 'latestVersionId')
  final int? latestVersionId;
  @JsonKey(name: 'snapshot')
  final TaskHistorySnapshot? snapshot;
  @JsonKey(name: 'version')
  final TaskHistoryVersion? version;
  static const fromJsonFactory = _$TaskHistoryDetailFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is TaskHistoryDetail &&
            (identical(other.canRestore, canRestore) ||
                const DeepCollectionEquality().equals(
                  other.canRestore,
                  canRestore,
                )) &&
            (identical(other.currentToken, currentToken) ||
                const DeepCollectionEquality().equals(
                  other.currentToken,
                  currentToken,
                )) &&
            (identical(other.latestVersionId, latestVersionId) ||
                const DeepCollectionEquality().equals(
                  other.latestVersionId,
                  latestVersionId,
                )) &&
            (identical(other.snapshot, snapshot) ||
                const DeepCollectionEquality().equals(
                  other.snapshot,
                  snapshot,
                )) &&
            (identical(other.version, version) ||
                const DeepCollectionEquality().equals(other.version, version)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(canRestore) ^
      const DeepCollectionEquality().hash(currentToken) ^
      const DeepCollectionEquality().hash(latestVersionId) ^
      const DeepCollectionEquality().hash(snapshot) ^
      const DeepCollectionEquality().hash(version) ^
      runtimeType.hashCode;
}

extension $TaskHistoryDetailExtension on TaskHistoryDetail {
  TaskHistoryDetail copyWith({
    bool? canRestore,
    String? currentToken,
    int? latestVersionId,
    TaskHistorySnapshot? snapshot,
    TaskHistoryVersion? version,
  }) {
    return TaskHistoryDetail(
      canRestore: canRestore ?? this.canRestore,
      currentToken: currentToken ?? this.currentToken,
      latestVersionId: latestVersionId ?? this.latestVersionId,
      snapshot: snapshot ?? this.snapshot,
      version: version ?? this.version,
    );
  }

  TaskHistoryDetail copyWithWrapped({
    Wrapped<bool?>? canRestore,
    Wrapped<String?>? currentToken,
    Wrapped<int?>? latestVersionId,
    Wrapped<TaskHistorySnapshot?>? snapshot,
    Wrapped<TaskHistoryVersion?>? version,
  }) {
    return TaskHistoryDetail(
      canRestore: (canRestore != null ? canRestore.value : this.canRestore),
      currentToken: (currentToken != null
          ? currentToken.value
          : this.currentToken),
      latestVersionId: (latestVersionId != null
          ? latestVersionId.value
          : this.latestVersionId),
      snapshot: (snapshot != null ? snapshot.value : this.snapshot),
      version: (version != null ? version.value : this.version),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class TaskHistoryPerson {
  const TaskHistoryPerson({this.id, this.name});

  factory TaskHistoryPerson.fromJson(Map<String, dynamic> json) =>
      _$TaskHistoryPersonFromJson(json);

  static const toJsonFactory = _$TaskHistoryPersonToJson;
  Map<String, dynamic> toJson() => _$TaskHistoryPersonToJson(this);

  @JsonKey(name: 'id')
  final int? id;
  @JsonKey(name: 'name')
  final String? name;
  static const fromJsonFactory = _$TaskHistoryPersonFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is TaskHistoryPerson &&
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

extension $TaskHistoryPersonExtension on TaskHistoryPerson {
  TaskHistoryPerson copyWith({int? id, String? name}) {
    return TaskHistoryPerson(id: id ?? this.id, name: name ?? this.name);
  }

  TaskHistoryPerson copyWithWrapped({
    Wrapped<int?>? id,
    Wrapped<String?>? name,
  }) {
    return TaskHistoryPerson(
      id: (id != null ? id.value : this.id),
      name: (name != null ? name.value : this.name),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class TaskHistoryRestoreRequest {
  const TaskHistoryRestoreRequest({
    required this.expectedToken,
    this.restoreAssignees,
    this.restoreTags,
    required this.versionId,
  });

  factory TaskHistoryRestoreRequest.fromJson(Map<String, dynamic> json) =>
      _$TaskHistoryRestoreRequestFromJson(json);

  static const toJsonFactory = _$TaskHistoryRestoreRequestToJson;
  Map<String, dynamic> toJson() => _$TaskHistoryRestoreRequestToJson(this);

  @JsonKey(name: 'expectedToken')
  final String expectedToken;
  @JsonKey(name: 'restoreAssignees')
  final bool? restoreAssignees;
  @JsonKey(name: 'restoreTags')
  final bool? restoreTags;
  @JsonKey(name: 'versionId')
  final int versionId;
  static const fromJsonFactory = _$TaskHistoryRestoreRequestFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is TaskHistoryRestoreRequest &&
            (identical(other.expectedToken, expectedToken) ||
                const DeepCollectionEquality().equals(
                  other.expectedToken,
                  expectedToken,
                )) &&
            (identical(other.restoreAssignees, restoreAssignees) ||
                const DeepCollectionEquality().equals(
                  other.restoreAssignees,
                  restoreAssignees,
                )) &&
            (identical(other.restoreTags, restoreTags) ||
                const DeepCollectionEquality().equals(
                  other.restoreTags,
                  restoreTags,
                )) &&
            (identical(other.versionId, versionId) ||
                const DeepCollectionEquality().equals(
                  other.versionId,
                  versionId,
                )));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(expectedToken) ^
      const DeepCollectionEquality().hash(restoreAssignees) ^
      const DeepCollectionEquality().hash(restoreTags) ^
      const DeepCollectionEquality().hash(versionId) ^
      runtimeType.hashCode;
}

extension $TaskHistoryRestoreRequestExtension on TaskHistoryRestoreRequest {
  TaskHistoryRestoreRequest copyWith({
    String? expectedToken,
    bool? restoreAssignees,
    bool? restoreTags,
    int? versionId,
  }) {
    return TaskHistoryRestoreRequest(
      expectedToken: expectedToken ?? this.expectedToken,
      restoreAssignees: restoreAssignees ?? this.restoreAssignees,
      restoreTags: restoreTags ?? this.restoreTags,
      versionId: versionId ?? this.versionId,
    );
  }

  TaskHistoryRestoreRequest copyWithWrapped({
    Wrapped<String>? expectedToken,
    Wrapped<bool?>? restoreAssignees,
    Wrapped<bool?>? restoreTags,
    Wrapped<int>? versionId,
  }) {
    return TaskHistoryRestoreRequest(
      expectedToken: (expectedToken != null
          ? expectedToken.value
          : this.expectedToken),
      restoreAssignees: (restoreAssignees != null
          ? restoreAssignees.value
          : this.restoreAssignees),
      restoreTags: (restoreTags != null ? restoreTags.value : this.restoreTags),
      versionId: (versionId != null ? versionId.value : this.versionId),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class TaskHistorySnapshot {
  const TaskHistorySnapshot({
    this.allDay,
    this.assignees,
    this.completedTime,
    this.createdTime,
    this.creatorId,
    this.creatorName,
    this.departmentId,
    this.detail,
    this.endTime,
    this.name,
    this.ownershipKnown,
    this.responsibleUserId,
    this.startTime,
    this.status,
    this.tags,
  });

  factory TaskHistorySnapshot.fromJson(Map<String, dynamic> json) =>
      _$TaskHistorySnapshotFromJson(json);

  static const toJsonFactory = _$TaskHistorySnapshotToJson;
  Map<String, dynamic> toJson() => _$TaskHistorySnapshotToJson(this);

  @JsonKey(name: 'allDay')
  final bool? allDay;
  @JsonKey(name: 'assignees', defaultValue: <TaskHistoryPerson>[])
  final List<TaskHistoryPerson>? assignees;
  @JsonKey(name: 'completedTime')
  final String? completedTime;
  @JsonKey(name: 'createdTime')
  final String? createdTime;
  @JsonKey(name: 'creatorId')
  final int? creatorId;
  @JsonKey(name: 'creatorName')
  final String? creatorName;
  @JsonKey(name: 'departmentId')
  final int? departmentId;
  @JsonKey(name: 'detail')
  final String? detail;
  @JsonKey(name: 'endTime')
  final String? endTime;
  @JsonKey(name: 'name')
  final String? name;
  @JsonKey(name: 'ownershipKnown')
  final bool? ownershipKnown;
  @JsonKey(name: 'responsibleUserId')
  final int? responsibleUserId;
  @JsonKey(name: 'startTime')
  final String? startTime;
  @JsonKey(name: 'status')
  final String? status;
  @JsonKey(name: 'tags', defaultValue: <TaskHistoryTag>[])
  final List<TaskHistoryTag>? tags;
  static const fromJsonFactory = _$TaskHistorySnapshotFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is TaskHistorySnapshot &&
            (identical(other.allDay, allDay) ||
                const DeepCollectionEquality().equals(other.allDay, allDay)) &&
            (identical(other.assignees, assignees) ||
                const DeepCollectionEquality().equals(
                  other.assignees,
                  assignees,
                )) &&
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
            (identical(other.creatorName, creatorName) ||
                const DeepCollectionEquality().equals(
                  other.creatorName,
                  creatorName,
                )) &&
            (identical(other.departmentId, departmentId) ||
                const DeepCollectionEquality().equals(
                  other.departmentId,
                  departmentId,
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
            (identical(other.ownershipKnown, ownershipKnown) ||
                const DeepCollectionEquality().equals(
                  other.ownershipKnown,
                  ownershipKnown,
                )) &&
            (identical(other.responsibleUserId, responsibleUserId) ||
                const DeepCollectionEquality().equals(
                  other.responsibleUserId,
                  responsibleUserId,
                )) &&
            (identical(other.startTime, startTime) ||
                const DeepCollectionEquality().equals(
                  other.startTime,
                  startTime,
                )) &&
            (identical(other.status, status) ||
                const DeepCollectionEquality().equals(other.status, status)) &&
            (identical(other.tags, tags) ||
                const DeepCollectionEquality().equals(other.tags, tags)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(allDay) ^
      const DeepCollectionEquality().hash(assignees) ^
      const DeepCollectionEquality().hash(completedTime) ^
      const DeepCollectionEquality().hash(createdTime) ^
      const DeepCollectionEquality().hash(creatorId) ^
      const DeepCollectionEquality().hash(creatorName) ^
      const DeepCollectionEquality().hash(departmentId) ^
      const DeepCollectionEquality().hash(detail) ^
      const DeepCollectionEquality().hash(endTime) ^
      const DeepCollectionEquality().hash(name) ^
      const DeepCollectionEquality().hash(ownershipKnown) ^
      const DeepCollectionEquality().hash(responsibleUserId) ^
      const DeepCollectionEquality().hash(startTime) ^
      const DeepCollectionEquality().hash(status) ^
      const DeepCollectionEquality().hash(tags) ^
      runtimeType.hashCode;
}

extension $TaskHistorySnapshotExtension on TaskHistorySnapshot {
  TaskHistorySnapshot copyWith({
    bool? allDay,
    List<TaskHistoryPerson>? assignees,
    String? completedTime,
    String? createdTime,
    int? creatorId,
    String? creatorName,
    int? departmentId,
    String? detail,
    String? endTime,
    String? name,
    bool? ownershipKnown,
    int? responsibleUserId,
    String? startTime,
    String? status,
    List<TaskHistoryTag>? tags,
  }) {
    return TaskHistorySnapshot(
      allDay: allDay ?? this.allDay,
      assignees: assignees ?? this.assignees,
      completedTime: completedTime ?? this.completedTime,
      createdTime: createdTime ?? this.createdTime,
      creatorId: creatorId ?? this.creatorId,
      creatorName: creatorName ?? this.creatorName,
      departmentId: departmentId ?? this.departmentId,
      detail: detail ?? this.detail,
      endTime: endTime ?? this.endTime,
      name: name ?? this.name,
      ownershipKnown: ownershipKnown ?? this.ownershipKnown,
      responsibleUserId: responsibleUserId ?? this.responsibleUserId,
      startTime: startTime ?? this.startTime,
      status: status ?? this.status,
      tags: tags ?? this.tags,
    );
  }

  TaskHistorySnapshot copyWithWrapped({
    Wrapped<bool?>? allDay,
    Wrapped<List<TaskHistoryPerson>?>? assignees,
    Wrapped<String?>? completedTime,
    Wrapped<String?>? createdTime,
    Wrapped<int?>? creatorId,
    Wrapped<String?>? creatorName,
    Wrapped<int?>? departmentId,
    Wrapped<String?>? detail,
    Wrapped<String?>? endTime,
    Wrapped<String?>? name,
    Wrapped<bool?>? ownershipKnown,
    Wrapped<int?>? responsibleUserId,
    Wrapped<String?>? startTime,
    Wrapped<String?>? status,
    Wrapped<List<TaskHistoryTag>?>? tags,
  }) {
    return TaskHistorySnapshot(
      allDay: (allDay != null ? allDay.value : this.allDay),
      assignees: (assignees != null ? assignees.value : this.assignees),
      completedTime: (completedTime != null
          ? completedTime.value
          : this.completedTime),
      createdTime: (createdTime != null ? createdTime.value : this.createdTime),
      creatorId: (creatorId != null ? creatorId.value : this.creatorId),
      creatorName: (creatorName != null ? creatorName.value : this.creatorName),
      departmentId: (departmentId != null
          ? departmentId.value
          : this.departmentId),
      detail: (detail != null ? detail.value : this.detail),
      endTime: (endTime != null ? endTime.value : this.endTime),
      name: (name != null ? name.value : this.name),
      ownershipKnown: (ownershipKnown != null
          ? ownershipKnown.value
          : this.ownershipKnown),
      responsibleUserId: (responsibleUserId != null
          ? responsibleUserId.value
          : this.responsibleUserId),
      startTime: (startTime != null ? startTime.value : this.startTime),
      status: (status != null ? status.value : this.status),
      tags: (tags != null ? tags.value : this.tags),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class TaskHistoryTag {
  const TaskHistoryTag({this.color, this.id, this.name});

  factory TaskHistoryTag.fromJson(Map<String, dynamic> json) =>
      _$TaskHistoryTagFromJson(json);

  static const toJsonFactory = _$TaskHistoryTagToJson;
  Map<String, dynamic> toJson() => _$TaskHistoryTagToJson(this);

  @JsonKey(name: 'color')
  final String? color;
  @JsonKey(name: 'id')
  final int? id;
  @JsonKey(name: 'name')
  final String? name;
  static const fromJsonFactory = _$TaskHistoryTagFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is TaskHistoryTag &&
            (identical(other.color, color) ||
                const DeepCollectionEquality().equals(other.color, color)) &&
            (identical(other.id, id) ||
                const DeepCollectionEquality().equals(other.id, id)) &&
            (identical(other.name, name) ||
                const DeepCollectionEquality().equals(other.name, name)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(color) ^
      const DeepCollectionEquality().hash(id) ^
      const DeepCollectionEquality().hash(name) ^
      runtimeType.hashCode;
}

extension $TaskHistoryTagExtension on TaskHistoryTag {
  TaskHistoryTag copyWith({String? color, int? id, String? name}) {
    return TaskHistoryTag(
      color: color ?? this.color,
      id: id ?? this.id,
      name: name ?? this.name,
    );
  }

  TaskHistoryTag copyWithWrapped({
    Wrapped<String?>? color,
    Wrapped<int?>? id,
    Wrapped<String?>? name,
  }) {
    return TaskHistoryTag(
      color: (color != null ? color.value : this.color),
      id: (id != null ? id.value : this.id),
      name: (name != null ? name.value : this.name),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class TaskHistoryTask {
  const TaskHistoryTask({
    this.id,
    this.lastChangedAt,
    this.lastChangedBy,
    this.name,
    this.status,
    this.versionCount,
  });

  factory TaskHistoryTask.fromJson(Map<String, dynamic> json) =>
      _$TaskHistoryTaskFromJson(json);

  static const toJsonFactory = _$TaskHistoryTaskToJson;
  Map<String, dynamic> toJson() => _$TaskHistoryTaskToJson(this);

  @JsonKey(name: 'id')
  final int? id;
  @JsonKey(name: 'lastChangedAt')
  final String? lastChangedAt;
  @JsonKey(name: 'lastChangedBy')
  final String? lastChangedBy;
  @JsonKey(name: 'name')
  final String? name;
  @JsonKey(name: 'status')
  final String? status;
  @JsonKey(name: 'versionCount')
  final int? versionCount;
  static const fromJsonFactory = _$TaskHistoryTaskFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is TaskHistoryTask &&
            (identical(other.id, id) ||
                const DeepCollectionEquality().equals(other.id, id)) &&
            (identical(other.lastChangedAt, lastChangedAt) ||
                const DeepCollectionEquality().equals(
                  other.lastChangedAt,
                  lastChangedAt,
                )) &&
            (identical(other.lastChangedBy, lastChangedBy) ||
                const DeepCollectionEquality().equals(
                  other.lastChangedBy,
                  lastChangedBy,
                )) &&
            (identical(other.name, name) ||
                const DeepCollectionEquality().equals(other.name, name)) &&
            (identical(other.status, status) ||
                const DeepCollectionEquality().equals(other.status, status)) &&
            (identical(other.versionCount, versionCount) ||
                const DeepCollectionEquality().equals(
                  other.versionCount,
                  versionCount,
                )));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(id) ^
      const DeepCollectionEquality().hash(lastChangedAt) ^
      const DeepCollectionEquality().hash(lastChangedBy) ^
      const DeepCollectionEquality().hash(name) ^
      const DeepCollectionEquality().hash(status) ^
      const DeepCollectionEquality().hash(versionCount) ^
      runtimeType.hashCode;
}

extension $TaskHistoryTaskExtension on TaskHistoryTask {
  TaskHistoryTask copyWith({
    int? id,
    String? lastChangedAt,
    String? lastChangedBy,
    String? name,
    String? status,
    int? versionCount,
  }) {
    return TaskHistoryTask(
      id: id ?? this.id,
      lastChangedAt: lastChangedAt ?? this.lastChangedAt,
      lastChangedBy: lastChangedBy ?? this.lastChangedBy,
      name: name ?? this.name,
      status: status ?? this.status,
      versionCount: versionCount ?? this.versionCount,
    );
  }

  TaskHistoryTask copyWithWrapped({
    Wrapped<int?>? id,
    Wrapped<String?>? lastChangedAt,
    Wrapped<String?>? lastChangedBy,
    Wrapped<String?>? name,
    Wrapped<String?>? status,
    Wrapped<int?>? versionCount,
  }) {
    return TaskHistoryTask(
      id: (id != null ? id.value : this.id),
      lastChangedAt: (lastChangedAt != null
          ? lastChangedAt.value
          : this.lastChangedAt),
      lastChangedBy: (lastChangedBy != null
          ? lastChangedBy.value
          : this.lastChangedBy),
      name: (name != null ? name.value : this.name),
      status: (status != null ? status.value : this.status),
      versionCount: (versionCount != null
          ? versionCount.value
          : this.versionCount),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class TaskHistoryVersion {
  const TaskHistoryVersion({
    this.action,
    this.actorId,
    this.actorName,
    this.id,
    this.recordedAt,
    this.sourceVersionId,
    this.summary,
    this.taskId,
    this.version,
  });

  factory TaskHistoryVersion.fromJson(Map<String, dynamic> json) =>
      _$TaskHistoryVersionFromJson(json);

  static const toJsonFactory = _$TaskHistoryVersionToJson;
  Map<String, dynamic> toJson() => _$TaskHistoryVersionToJson(this);

  @JsonKey(name: 'action')
  final String? action;
  @JsonKey(name: 'actorId')
  final int? actorId;
  @JsonKey(name: 'actorName')
  final String? actorName;
  @JsonKey(name: 'id')
  final int? id;
  @JsonKey(name: 'recordedAt')
  final String? recordedAt;
  @JsonKey(name: 'sourceVersionId')
  final int? sourceVersionId;
  @JsonKey(name: 'summary')
  final String? summary;
  @JsonKey(name: 'taskId')
  final int? taskId;
  @JsonKey(name: 'version')
  final int? version;
  static const fromJsonFactory = _$TaskHistoryVersionFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is TaskHistoryVersion &&
            (identical(other.action, action) ||
                const DeepCollectionEquality().equals(other.action, action)) &&
            (identical(other.actorId, actorId) ||
                const DeepCollectionEquality().equals(
                  other.actorId,
                  actorId,
                )) &&
            (identical(other.actorName, actorName) ||
                const DeepCollectionEquality().equals(
                  other.actorName,
                  actorName,
                )) &&
            (identical(other.id, id) ||
                const DeepCollectionEquality().equals(other.id, id)) &&
            (identical(other.recordedAt, recordedAt) ||
                const DeepCollectionEquality().equals(
                  other.recordedAt,
                  recordedAt,
                )) &&
            (identical(other.sourceVersionId, sourceVersionId) ||
                const DeepCollectionEquality().equals(
                  other.sourceVersionId,
                  sourceVersionId,
                )) &&
            (identical(other.summary, summary) ||
                const DeepCollectionEquality().equals(
                  other.summary,
                  summary,
                )) &&
            (identical(other.taskId, taskId) ||
                const DeepCollectionEquality().equals(other.taskId, taskId)) &&
            (identical(other.version, version) ||
                const DeepCollectionEquality().equals(other.version, version)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(action) ^
      const DeepCollectionEquality().hash(actorId) ^
      const DeepCollectionEquality().hash(actorName) ^
      const DeepCollectionEquality().hash(id) ^
      const DeepCollectionEquality().hash(recordedAt) ^
      const DeepCollectionEquality().hash(sourceVersionId) ^
      const DeepCollectionEquality().hash(summary) ^
      const DeepCollectionEquality().hash(taskId) ^
      const DeepCollectionEquality().hash(version) ^
      runtimeType.hashCode;
}

extension $TaskHistoryVersionExtension on TaskHistoryVersion {
  TaskHistoryVersion copyWith({
    String? action,
    int? actorId,
    String? actorName,
    int? id,
    String? recordedAt,
    int? sourceVersionId,
    String? summary,
    int? taskId,
    int? version,
  }) {
    return TaskHistoryVersion(
      action: action ?? this.action,
      actorId: actorId ?? this.actorId,
      actorName: actorName ?? this.actorName,
      id: id ?? this.id,
      recordedAt: recordedAt ?? this.recordedAt,
      sourceVersionId: sourceVersionId ?? this.sourceVersionId,
      summary: summary ?? this.summary,
      taskId: taskId ?? this.taskId,
      version: version ?? this.version,
    );
  }

  TaskHistoryVersion copyWithWrapped({
    Wrapped<String?>? action,
    Wrapped<int?>? actorId,
    Wrapped<String?>? actorName,
    Wrapped<int?>? id,
    Wrapped<String?>? recordedAt,
    Wrapped<int?>? sourceVersionId,
    Wrapped<String?>? summary,
    Wrapped<int?>? taskId,
    Wrapped<int?>? version,
  }) {
    return TaskHistoryVersion(
      action: (action != null ? action.value : this.action),
      actorId: (actorId != null ? actorId.value : this.actorId),
      actorName: (actorName != null ? actorName.value : this.actorName),
      id: (id != null ? id.value : this.id),
      recordedAt: (recordedAt != null ? recordedAt.value : this.recordedAt),
      sourceVersionId: (sourceVersionId != null
          ? sourceVersionId.value
          : this.sourceVersionId),
      summary: (summary != null ? summary.value : this.summary),
      taskId: (taskId != null ? taskId.value : this.taskId),
      version: (version != null ? version.value : this.version),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class TaskPinRequest {
  const TaskPinRequest({required this.pinned});

  factory TaskPinRequest.fromJson(Map<String, dynamic> json) =>
      _$TaskPinRequestFromJson(json);

  static const toJsonFactory = _$TaskPinRequestToJson;
  Map<String, dynamic> toJson() => _$TaskPinRequestToJson(this);

  @JsonKey(name: 'pinned')
  final bool pinned;
  static const fromJsonFactory = _$TaskPinRequestFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is TaskPinRequest &&
            (identical(other.pinned, pinned) ||
                const DeepCollectionEquality().equals(other.pinned, pinned)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(pinned) ^ runtimeType.hashCode;
}

extension $TaskPinRequestExtension on TaskPinRequest {
  TaskPinRequest copyWith({bool? pinned}) {
    return TaskPinRequest(pinned: pinned ?? this.pinned);
  }

  TaskPinRequest copyWithWrapped({Wrapped<bool>? pinned}) {
    return TaskPinRequest(
      pinned: (pinned != null ? pinned.value : this.pinned),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class TaskReviewRequest {
  const TaskReviewRequest({required this.decision, this.requestNotificationId});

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
  @JsonKey(name: 'requestNotificationId')
  final int? requestNotificationId;
  static const fromJsonFactory = _$TaskReviewRequestFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is TaskReviewRequest &&
            (identical(other.decision, decision) ||
                const DeepCollectionEquality().equals(
                  other.decision,
                  decision,
                )) &&
            (identical(other.requestNotificationId, requestNotificationId) ||
                const DeepCollectionEquality().equals(
                  other.requestNotificationId,
                  requestNotificationId,
                )));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(decision) ^
      const DeepCollectionEquality().hash(requestNotificationId) ^
      runtimeType.hashCode;
}

extension $TaskReviewRequestExtension on TaskReviewRequest {
  TaskReviewRequest copyWith({
    enums.TaskReviewRequestDecision? decision,
    int? requestNotificationId,
  }) {
    return TaskReviewRequest(
      decision: decision ?? this.decision,
      requestNotificationId:
          requestNotificationId ?? this.requestNotificationId,
    );
  }

  TaskReviewRequest copyWithWrapped({
    Wrapped<enums.TaskReviewRequestDecision>? decision,
    Wrapped<int?>? requestNotificationId,
  }) {
    return TaskReviewRequest(
      decision: (decision != null ? decision.value : this.decision),
      requestNotificationId: (requestNotificationId != null
          ? requestNotificationId.value
          : this.requestNotificationId),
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
    this.createdTime,
    this.creatorId,
    this.departmentId,
    this.endTime,
    this.id,
    this.name,
    this.pinned,
    this.responsibleUserId,
    this.startTime,
    this.status,
    this.tags,
  });

  factory TaskSummaryResponse.fromJson(Map<String, dynamic> json) =>
      _$TaskSummaryResponseFromJson(json);

  static const toJsonFactory = _$TaskSummaryResponseToJson;
  Map<String, dynamic> toJson() => _$TaskSummaryResponseToJson(this);

  @JsonKey(name: 'createdTime')
  final DateTime? createdTime;
  @JsonKey(name: 'creatorId')
  final int? creatorId;
  @JsonKey(name: 'departmentId')
  final int? departmentId;
  @JsonKey(name: 'endTime')
  final DateTime? endTime;
  @JsonKey(name: 'id')
  final int? id;
  @JsonKey(name: 'name')
  final String? name;
  @JsonKey(name: 'pinned')
  final bool? pinned;
  @JsonKey(name: 'responsibleUserId')
  final int? responsibleUserId;
  @JsonKey(name: 'startTime')
  final DateTime? startTime;
  @JsonKey(
    name: 'status',
    toJson: taskSummaryResponseStatusNullableToJson,
    fromJson: taskSummaryResponseStatusNullableFromJson,
  )
  final enums.TaskSummaryResponseStatus? status;
  @JsonKey(name: 'tags', defaultValue: <TagView>[])
  final List<TagView>? tags;
  static const fromJsonFactory = _$TaskSummaryResponseFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is TaskSummaryResponse &&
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
            (identical(other.departmentId, departmentId) ||
                const DeepCollectionEquality().equals(
                  other.departmentId,
                  departmentId,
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
            (identical(other.pinned, pinned) ||
                const DeepCollectionEquality().equals(other.pinned, pinned)) &&
            (identical(other.responsibleUserId, responsibleUserId) ||
                const DeepCollectionEquality().equals(
                  other.responsibleUserId,
                  responsibleUserId,
                )) &&
            (identical(other.startTime, startTime) ||
                const DeepCollectionEquality().equals(
                  other.startTime,
                  startTime,
                )) &&
            (identical(other.status, status) ||
                const DeepCollectionEquality().equals(other.status, status)) &&
            (identical(other.tags, tags) ||
                const DeepCollectionEquality().equals(other.tags, tags)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(createdTime) ^
      const DeepCollectionEquality().hash(creatorId) ^
      const DeepCollectionEquality().hash(departmentId) ^
      const DeepCollectionEquality().hash(endTime) ^
      const DeepCollectionEquality().hash(id) ^
      const DeepCollectionEquality().hash(name) ^
      const DeepCollectionEquality().hash(pinned) ^
      const DeepCollectionEquality().hash(responsibleUserId) ^
      const DeepCollectionEquality().hash(startTime) ^
      const DeepCollectionEquality().hash(status) ^
      const DeepCollectionEquality().hash(tags) ^
      runtimeType.hashCode;
}

extension $TaskSummaryResponseExtension on TaskSummaryResponse {
  TaskSummaryResponse copyWith({
    DateTime? createdTime,
    int? creatorId,
    int? departmentId,
    DateTime? endTime,
    int? id,
    String? name,
    bool? pinned,
    int? responsibleUserId,
    DateTime? startTime,
    enums.TaskSummaryResponseStatus? status,
    List<TagView>? tags,
  }) {
    return TaskSummaryResponse(
      createdTime: createdTime ?? this.createdTime,
      creatorId: creatorId ?? this.creatorId,
      departmentId: departmentId ?? this.departmentId,
      endTime: endTime ?? this.endTime,
      id: id ?? this.id,
      name: name ?? this.name,
      pinned: pinned ?? this.pinned,
      responsibleUserId: responsibleUserId ?? this.responsibleUserId,
      startTime: startTime ?? this.startTime,
      status: status ?? this.status,
      tags: tags ?? this.tags,
    );
  }

  TaskSummaryResponse copyWithWrapped({
    Wrapped<DateTime?>? createdTime,
    Wrapped<int?>? creatorId,
    Wrapped<int?>? departmentId,
    Wrapped<DateTime?>? endTime,
    Wrapped<int?>? id,
    Wrapped<String?>? name,
    Wrapped<bool?>? pinned,
    Wrapped<int?>? responsibleUserId,
    Wrapped<DateTime?>? startTime,
    Wrapped<enums.TaskSummaryResponseStatus?>? status,
    Wrapped<List<TagView>?>? tags,
  }) {
    return TaskSummaryResponse(
      createdTime: (createdTime != null ? createdTime.value : this.createdTime),
      creatorId: (creatorId != null ? creatorId.value : this.creatorId),
      departmentId: (departmentId != null
          ? departmentId.value
          : this.departmentId),
      endTime: (endTime != null ? endTime.value : this.endTime),
      id: (id != null ? id.value : this.id),
      name: (name != null ? name.value : this.name),
      pinned: (pinned != null ? pinned.value : this.pinned),
      responsibleUserId: (responsibleUserId != null
          ? responsibleUserId.value
          : this.responsibleUserId),
      startTime: (startTime != null ? startTime.value : this.startTime),
      status: (status != null ? status.value : this.status),
      tags: (tags != null ? tags.value : this.tags),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class TeamAssignment {
  const TeamAssignment({this.teamId});

  factory TeamAssignment.fromJson(Map<String, dynamic> json) =>
      _$TeamAssignmentFromJson(json);

  static const toJsonFactory = _$TeamAssignmentToJson;
  Map<String, dynamic> toJson() => _$TeamAssignmentToJson(this);

  @JsonKey(name: 'teamId')
  final int? teamId;
  static const fromJsonFactory = _$TeamAssignmentFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is TeamAssignment &&
            (identical(other.teamId, teamId) ||
                const DeepCollectionEquality().equals(other.teamId, teamId)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(teamId) ^ runtimeType.hashCode;
}

extension $TeamAssignmentExtension on TeamAssignment {
  TeamAssignment copyWith({int? teamId}) {
    return TeamAssignment(teamId: teamId ?? this.teamId);
  }

  TeamAssignment copyWithWrapped({Wrapped<int?>? teamId}) {
    return TeamAssignment(
      teamId: (teamId != null ? teamId.value : this.teamId),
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
  const UpdateDepartmentRequest({required this.deptName});

  factory UpdateDepartmentRequest.fromJson(Map<String, dynamic> json) =>
      _$UpdateDepartmentRequestFromJson(json);

  static const toJsonFactory = _$UpdateDepartmentRequestToJson;
  Map<String, dynamic> toJson() => _$UpdateDepartmentRequestToJson(this);

  @JsonKey(name: 'deptName')
  final String deptName;
  static const fromJsonFactory = _$UpdateDepartmentRequestFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is UpdateDepartmentRequest &&
            (identical(other.deptName, deptName) ||
                const DeepCollectionEquality().equals(
                  other.deptName,
                  deptName,
                )));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(deptName) ^ runtimeType.hashCode;
}

extension $UpdateDepartmentRequestExtension on UpdateDepartmentRequest {
  UpdateDepartmentRequest copyWith({String? deptName}) {
    return UpdateDepartmentRequest(deptName: deptName ?? this.deptName);
  }

  UpdateDepartmentRequest copyWithWrapped({Wrapped<String>? deptName}) {
    return UpdateDepartmentRequest(
      deptName: (deptName != null ? deptName.value : this.deptName),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class UpdateRequest {
  const UpdateRequest({
    this.email,
    this.idCard,
    this.mbti,
    this.phone,
    this.realName,
  });

  factory UpdateRequest.fromJson(Map<String, dynamic> json) =>
      _$UpdateRequestFromJson(json);

  static const toJsonFactory = _$UpdateRequestToJson;
  Map<String, dynamic> toJson() => _$UpdateRequestToJson(this);

  @JsonKey(name: 'email')
  final String? email;
  @JsonKey(name: 'idCard')
  final String? idCard;
  @JsonKey(name: 'mbti')
  final String? mbti;
  @JsonKey(name: 'phone')
  final String? phone;
  @JsonKey(name: 'realName')
  final String? realName;
  static const fromJsonFactory = _$UpdateRequestFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is UpdateRequest &&
            (identical(other.email, email) ||
                const DeepCollectionEquality().equals(other.email, email)) &&
            (identical(other.idCard, idCard) ||
                const DeepCollectionEquality().equals(other.idCard, idCard)) &&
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
      const DeepCollectionEquality().hash(email) ^
      const DeepCollectionEquality().hash(idCard) ^
      const DeepCollectionEquality().hash(mbti) ^
      const DeepCollectionEquality().hash(phone) ^
      const DeepCollectionEquality().hash(realName) ^
      runtimeType.hashCode;
}

extension $UpdateRequestExtension on UpdateRequest {
  UpdateRequest copyWith({
    String? email,
    String? idCard,
    String? mbti,
    String? phone,
    String? realName,
  }) {
    return UpdateRequest(
      email: email ?? this.email,
      idCard: idCard ?? this.idCard,
      mbti: mbti ?? this.mbti,
      phone: phone ?? this.phone,
      realName: realName ?? this.realName,
    );
  }

  UpdateRequest copyWithWrapped({
    Wrapped<String?>? email,
    Wrapped<String?>? idCard,
    Wrapped<String?>? mbti,
    Wrapped<String?>? phone,
    Wrapped<String?>? realName,
  }) {
    return UpdateRequest(
      email: (email != null ? email.value : this.email),
      idCard: (idCard != null ? idCard.value : this.idCard),
      mbti: (mbti != null ? mbti.value : this.mbti),
      phone: (phone != null ? phone.value : this.phone),
      realName: (realName != null ? realName.value : this.realName),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class UpdateTeamRequest {
  const UpdateTeamRequest({required this.teamName});

  factory UpdateTeamRequest.fromJson(Map<String, dynamic> json) =>
      _$UpdateTeamRequestFromJson(json);

  static const toJsonFactory = _$UpdateTeamRequestToJson;
  Map<String, dynamic> toJson() => _$UpdateTeamRequestToJson(this);

  @JsonKey(name: 'teamName')
  final String teamName;
  static const fromJsonFactory = _$UpdateTeamRequestFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is UpdateTeamRequest &&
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
      const DeepCollectionEquality().hash(teamName) ^ runtimeType.hashCode;
}

extension $UpdateTeamRequestExtension on UpdateTeamRequest {
  UpdateTeamRequest copyWith({String? teamName}) {
    return UpdateTeamRequest(teamName: teamName ?? this.teamName);
  }

  UpdateTeamRequest copyWithWrapped({Wrapped<String>? teamName}) {
    return UpdateTeamRequest(
      teamName: (teamName != null ? teamName.value : this.teamName),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiEmployeeContractUploadsPost$RequestBody {
  const ApiEmployeeContractUploadsPost$RequestBody({required this.file});

  factory ApiEmployeeContractUploadsPost$RequestBody.fromJson(
    Map<String, dynamic> json,
  ) => _$ApiEmployeeContractUploadsPost$RequestBodyFromJson(json);

  static const toJsonFactory =
      _$ApiEmployeeContractUploadsPost$RequestBodyToJson;
  Map<String, dynamic> toJson() =>
      _$ApiEmployeeContractUploadsPost$RequestBodyToJson(this);

  @JsonKey(name: 'file')
  final String file;
  static const fromJsonFactory =
      _$ApiEmployeeContractUploadsPost$RequestBodyFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiEmployeeContractUploadsPost$RequestBody &&
            (identical(other.file, file) ||
                const DeepCollectionEquality().equals(other.file, file)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(file) ^ runtimeType.hashCode;
}

extension $ApiEmployeeContractUploadsPost$RequestBodyExtension
    on ApiEmployeeContractUploadsPost$RequestBody {
  ApiEmployeeContractUploadsPost$RequestBody copyWith({String? file}) {
    return ApiEmployeeContractUploadsPost$RequestBody(file: file ?? this.file);
  }

  ApiEmployeeContractUploadsPost$RequestBody copyWithWrapped({
    Wrapped<String>? file,
  }) {
    return ApiEmployeeContractUploadsPost$RequestBody(
      file: (file != null ? file.value : this.file),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiProfileAvatarPost$RequestBody {
  const ApiProfileAvatarPost$RequestBody({required this.file});

  factory ApiProfileAvatarPost$RequestBody.fromJson(
    Map<String, dynamic> json,
  ) => _$ApiProfileAvatarPost$RequestBodyFromJson(json);

  static const toJsonFactory = _$ApiProfileAvatarPost$RequestBodyToJson;
  Map<String, dynamic> toJson() =>
      _$ApiProfileAvatarPost$RequestBodyToJson(this);

  @JsonKey(name: 'file')
  final String file;
  static const fromJsonFactory = _$ApiProfileAvatarPost$RequestBodyFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiProfileAvatarPost$RequestBody &&
            (identical(other.file, file) ||
                const DeepCollectionEquality().equals(other.file, file)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(file) ^ runtimeType.hashCode;
}

extension $ApiProfileAvatarPost$RequestBodyExtension
    on ApiProfileAvatarPost$RequestBody {
  ApiProfileAvatarPost$RequestBody copyWith({String? file}) {
    return ApiProfileAvatarPost$RequestBody(file: file ?? this.file);
  }

  ApiProfileAvatarPost$RequestBody copyWithWrapped({Wrapped<String>? file}) {
    return ApiProfileAvatarPost$RequestBody(
      file: (file != null ? file.value : this.file),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiUsersUserIdEmployeeContractUploadsPost$RequestBody {
  const ApiUsersUserIdEmployeeContractUploadsPost$RequestBody({
    required this.file,
  });

  factory ApiUsersUserIdEmployeeContractUploadsPost$RequestBody.fromJson(
    Map<String, dynamic> json,
  ) => _$ApiUsersUserIdEmployeeContractUploadsPost$RequestBodyFromJson(json);

  static const toJsonFactory =
      _$ApiUsersUserIdEmployeeContractUploadsPost$RequestBodyToJson;
  Map<String, dynamic> toJson() =>
      _$ApiUsersUserIdEmployeeContractUploadsPost$RequestBodyToJson(this);

  @JsonKey(name: 'file')
  final String file;
  static const fromJsonFactory =
      _$ApiUsersUserIdEmployeeContractUploadsPost$RequestBodyFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiUsersUserIdEmployeeContractUploadsPost$RequestBody &&
            (identical(other.file, file) ||
                const DeepCollectionEquality().equals(other.file, file)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(file) ^ runtimeType.hashCode;
}

extension $ApiUsersUserIdEmployeeContractUploadsPost$RequestBodyExtension
    on ApiUsersUserIdEmployeeContractUploadsPost$RequestBody {
  ApiUsersUserIdEmployeeContractUploadsPost$RequestBody copyWith({
    String? file,
  }) {
    return ApiUsersUserIdEmployeeContractUploadsPost$RequestBody(
      file: file ?? this.file,
    );
  }

  ApiUsersUserIdEmployeeContractUploadsPost$RequestBody copyWithWrapped({
    Wrapped<String>? file,
  }) {
    return ApiUsersUserIdEmployeeContractUploadsPost$RequestBody(
      file: (file != null ? file.value : this.file),
    );
  }
}

String? auditLogItemActionNullableToJson(
  enums.AuditLogItemAction? auditLogItemAction,
) {
  return auditLogItemAction?.value;
}

String? auditLogItemActionToJson(enums.AuditLogItemAction auditLogItemAction) {
  return auditLogItemAction.value;
}

enums.AuditLogItemAction auditLogItemActionFromJson(
  Object? auditLogItemAction, [
  enums.AuditLogItemAction? defaultValue,
]) {
  return enums.AuditLogItemAction.values.firstWhereOrNull(
        (e) => e.value == auditLogItemAction,
      ) ??
      defaultValue ??
      enums.AuditLogItemAction.swaggerGeneratedUnknown;
}

enums.AuditLogItemAction? auditLogItemActionNullableFromJson(
  Object? auditLogItemAction, [
  enums.AuditLogItemAction? defaultValue,
]) {
  if (auditLogItemAction == null) {
    return null;
  }
  return enums.AuditLogItemAction.values.firstWhereOrNull(
        (e) => e.value == auditLogItemAction,
      ) ??
      defaultValue;
}

String auditLogItemActionExplodedListToJson(
  List<enums.AuditLogItemAction>? auditLogItemAction,
) {
  return auditLogItemAction?.map((e) => e.value!).join(',') ?? '';
}

List<String> auditLogItemActionListToJson(
  List<enums.AuditLogItemAction>? auditLogItemAction,
) {
  if (auditLogItemAction == null) {
    return [];
  }

  return auditLogItemAction.map((e) => e.value!).toList();
}

List<enums.AuditLogItemAction> auditLogItemActionListFromJson(
  List? auditLogItemAction, [
  List<enums.AuditLogItemAction>? defaultValue,
]) {
  if (auditLogItemAction == null) {
    return defaultValue ?? [];
  }

  return auditLogItemAction
      .map((e) => auditLogItemActionFromJson(e.toString()))
      .toList();
}

List<enums.AuditLogItemAction>? auditLogItemActionNullableListFromJson(
  List? auditLogItemAction, [
  List<enums.AuditLogItemAction>? defaultValue,
]) {
  if (auditLogItemAction == null) {
    return defaultValue;
  }

  return auditLogItemAction
      .map((e) => auditLogItemActionFromJson(e.toString()))
      .toList();
}

String? auditLogItemRelatedTypeNullableToJson(
  enums.AuditLogItemRelatedType? auditLogItemRelatedType,
) {
  return auditLogItemRelatedType?.value;
}

String? auditLogItemRelatedTypeToJson(
  enums.AuditLogItemRelatedType auditLogItemRelatedType,
) {
  return auditLogItemRelatedType.value;
}

enums.AuditLogItemRelatedType auditLogItemRelatedTypeFromJson(
  Object? auditLogItemRelatedType, [
  enums.AuditLogItemRelatedType? defaultValue,
]) {
  return enums.AuditLogItemRelatedType.values.firstWhereOrNull(
        (e) => e.value == auditLogItemRelatedType,
      ) ??
      defaultValue ??
      enums.AuditLogItemRelatedType.swaggerGeneratedUnknown;
}

enums.AuditLogItemRelatedType? auditLogItemRelatedTypeNullableFromJson(
  Object? auditLogItemRelatedType, [
  enums.AuditLogItemRelatedType? defaultValue,
]) {
  if (auditLogItemRelatedType == null) {
    return null;
  }
  return enums.AuditLogItemRelatedType.values.firstWhereOrNull(
        (e) => e.value == auditLogItemRelatedType,
      ) ??
      defaultValue;
}

String auditLogItemRelatedTypeExplodedListToJson(
  List<enums.AuditLogItemRelatedType>? auditLogItemRelatedType,
) {
  return auditLogItemRelatedType?.map((e) => e.value!).join(',') ?? '';
}

List<String> auditLogItemRelatedTypeListToJson(
  List<enums.AuditLogItemRelatedType>? auditLogItemRelatedType,
) {
  if (auditLogItemRelatedType == null) {
    return [];
  }

  return auditLogItemRelatedType.map((e) => e.value!).toList();
}

List<enums.AuditLogItemRelatedType> auditLogItemRelatedTypeListFromJson(
  List? auditLogItemRelatedType, [
  List<enums.AuditLogItemRelatedType>? defaultValue,
]) {
  if (auditLogItemRelatedType == null) {
    return defaultValue ?? [];
  }

  return auditLogItemRelatedType
      .map((e) => auditLogItemRelatedTypeFromJson(e.toString()))
      .toList();
}

List<enums.AuditLogItemRelatedType>?
auditLogItemRelatedTypeNullableListFromJson(
  List? auditLogItemRelatedType, [
  List<enums.AuditLogItemRelatedType>? defaultValue,
]) {
  if (auditLogItemRelatedType == null) {
    return defaultValue;
  }

  return auditLogItemRelatedType
      .map((e) => auditLogItemRelatedTypeFromJson(e.toString()))
      .toList();
}

String? auditLogItemTargetTypeNullableToJson(
  enums.AuditLogItemTargetType? auditLogItemTargetType,
) {
  return auditLogItemTargetType?.value;
}

String? auditLogItemTargetTypeToJson(
  enums.AuditLogItemTargetType auditLogItemTargetType,
) {
  return auditLogItemTargetType.value;
}

enums.AuditLogItemTargetType auditLogItemTargetTypeFromJson(
  Object? auditLogItemTargetType, [
  enums.AuditLogItemTargetType? defaultValue,
]) {
  return enums.AuditLogItemTargetType.values.firstWhereOrNull(
        (e) => e.value == auditLogItemTargetType,
      ) ??
      defaultValue ??
      enums.AuditLogItemTargetType.swaggerGeneratedUnknown;
}

enums.AuditLogItemTargetType? auditLogItemTargetTypeNullableFromJson(
  Object? auditLogItemTargetType, [
  enums.AuditLogItemTargetType? defaultValue,
]) {
  if (auditLogItemTargetType == null) {
    return null;
  }
  return enums.AuditLogItemTargetType.values.firstWhereOrNull(
        (e) => e.value == auditLogItemTargetType,
      ) ??
      defaultValue;
}

String auditLogItemTargetTypeExplodedListToJson(
  List<enums.AuditLogItemTargetType>? auditLogItemTargetType,
) {
  return auditLogItemTargetType?.map((e) => e.value!).join(',') ?? '';
}

List<String> auditLogItemTargetTypeListToJson(
  List<enums.AuditLogItemTargetType>? auditLogItemTargetType,
) {
  if (auditLogItemTargetType == null) {
    return [];
  }

  return auditLogItemTargetType.map((e) => e.value!).toList();
}

List<enums.AuditLogItemTargetType> auditLogItemTargetTypeListFromJson(
  List? auditLogItemTargetType, [
  List<enums.AuditLogItemTargetType>? defaultValue,
]) {
  if (auditLogItemTargetType == null) {
    return defaultValue ?? [];
  }

  return auditLogItemTargetType
      .map((e) => auditLogItemTargetTypeFromJson(e.toString()))
      .toList();
}

List<enums.AuditLogItemTargetType>? auditLogItemTargetTypeNullableListFromJson(
  List? auditLogItemTargetType, [
  List<enums.AuditLogItemTargetType>? defaultValue,
]) {
  if (auditLogItemTargetType == null) {
    return defaultValue;
  }

  return auditLogItemTargetType
      .map((e) => auditLogItemTargetTypeFromJson(e.toString()))
      .toList();
}

String? commentWriteTargetTypeNullableToJson(
  enums.CommentWriteTargetType? commentWriteTargetType,
) {
  return commentWriteTargetType?.value;
}

String? commentWriteTargetTypeToJson(
  enums.CommentWriteTargetType commentWriteTargetType,
) {
  return commentWriteTargetType.value;
}

enums.CommentWriteTargetType commentWriteTargetTypeFromJson(
  Object? commentWriteTargetType, [
  enums.CommentWriteTargetType? defaultValue,
]) {
  return enums.CommentWriteTargetType.values.firstWhereOrNull(
        (e) => e.value == commentWriteTargetType,
      ) ??
      defaultValue ??
      enums.CommentWriteTargetType.swaggerGeneratedUnknown;
}

enums.CommentWriteTargetType? commentWriteTargetTypeNullableFromJson(
  Object? commentWriteTargetType, [
  enums.CommentWriteTargetType? defaultValue,
]) {
  if (commentWriteTargetType == null) {
    return null;
  }
  return enums.CommentWriteTargetType.values.firstWhereOrNull(
        (e) => e.value == commentWriteTargetType,
      ) ??
      defaultValue;
}

String commentWriteTargetTypeExplodedListToJson(
  List<enums.CommentWriteTargetType>? commentWriteTargetType,
) {
  return commentWriteTargetType?.map((e) => e.value!).join(',') ?? '';
}

List<String> commentWriteTargetTypeListToJson(
  List<enums.CommentWriteTargetType>? commentWriteTargetType,
) {
  if (commentWriteTargetType == null) {
    return [];
  }

  return commentWriteTargetType.map((e) => e.value!).toList();
}

List<enums.CommentWriteTargetType> commentWriteTargetTypeListFromJson(
  List? commentWriteTargetType, [
  List<enums.CommentWriteTargetType>? defaultValue,
]) {
  if (commentWriteTargetType == null) {
    return defaultValue ?? [];
  }

  return commentWriteTargetType
      .map((e) => commentWriteTargetTypeFromJson(e.toString()))
      .toList();
}

List<enums.CommentWriteTargetType>? commentWriteTargetTypeNullableListFromJson(
  List? commentWriteTargetType, [
  List<enums.CommentWriteTargetType>? defaultValue,
]) {
  if (commentWriteTargetType == null) {
    return defaultValue;
  }

  return commentWriteTargetType
      .map((e) => commentWriteTargetTypeFromJson(e.toString()))
      .toList();
}

String? customerCreateRequestCustomerTypeNullableToJson(
  enums.CustomerCreateRequestCustomerType? customerCreateRequestCustomerType,
) {
  return customerCreateRequestCustomerType?.value;
}

String? customerCreateRequestCustomerTypeToJson(
  enums.CustomerCreateRequestCustomerType customerCreateRequestCustomerType,
) {
  return customerCreateRequestCustomerType.value;
}

enums.CustomerCreateRequestCustomerType
customerCreateRequestCustomerTypeFromJson(
  Object? customerCreateRequestCustomerType, [
  enums.CustomerCreateRequestCustomerType? defaultValue,
]) {
  return enums.CustomerCreateRequestCustomerType.values.firstWhereOrNull(
        (e) => e.value == customerCreateRequestCustomerType,
      ) ??
      defaultValue ??
      enums.CustomerCreateRequestCustomerType.swaggerGeneratedUnknown;
}

enums.CustomerCreateRequestCustomerType?
customerCreateRequestCustomerTypeNullableFromJson(
  Object? customerCreateRequestCustomerType, [
  enums.CustomerCreateRequestCustomerType? defaultValue,
]) {
  if (customerCreateRequestCustomerType == null) {
    return null;
  }
  return enums.CustomerCreateRequestCustomerType.values.firstWhereOrNull(
        (e) => e.value == customerCreateRequestCustomerType,
      ) ??
      defaultValue;
}

String customerCreateRequestCustomerTypeExplodedListToJson(
  List<enums.CustomerCreateRequestCustomerType>?
  customerCreateRequestCustomerType,
) {
  return customerCreateRequestCustomerType?.map((e) => e.value!).join(',') ??
      '';
}

List<String> customerCreateRequestCustomerTypeListToJson(
  List<enums.CustomerCreateRequestCustomerType>?
  customerCreateRequestCustomerType,
) {
  if (customerCreateRequestCustomerType == null) {
    return [];
  }

  return customerCreateRequestCustomerType.map((e) => e.value!).toList();
}

List<enums.CustomerCreateRequestCustomerType>
customerCreateRequestCustomerTypeListFromJson(
  List? customerCreateRequestCustomerType, [
  List<enums.CustomerCreateRequestCustomerType>? defaultValue,
]) {
  if (customerCreateRequestCustomerType == null) {
    return defaultValue ?? [];
  }

  return customerCreateRequestCustomerType
      .map((e) => customerCreateRequestCustomerTypeFromJson(e.toString()))
      .toList();
}

List<enums.CustomerCreateRequestCustomerType>?
customerCreateRequestCustomerTypeNullableListFromJson(
  List? customerCreateRequestCustomerType, [
  List<enums.CustomerCreateRequestCustomerType>? defaultValue,
]) {
  if (customerCreateRequestCustomerType == null) {
    return defaultValue;
  }

  return customerCreateRequestCustomerType
      .map((e) => customerCreateRequestCustomerTypeFromJson(e.toString()))
      .toList();
}

String? customerDetailCustomerTypeNullableToJson(
  enums.CustomerDetailCustomerType? customerDetailCustomerType,
) {
  return customerDetailCustomerType?.value;
}

String? customerDetailCustomerTypeToJson(
  enums.CustomerDetailCustomerType customerDetailCustomerType,
) {
  return customerDetailCustomerType.value;
}

enums.CustomerDetailCustomerType customerDetailCustomerTypeFromJson(
  Object? customerDetailCustomerType, [
  enums.CustomerDetailCustomerType? defaultValue,
]) {
  return enums.CustomerDetailCustomerType.values.firstWhereOrNull(
        (e) => e.value == customerDetailCustomerType,
      ) ??
      defaultValue ??
      enums.CustomerDetailCustomerType.swaggerGeneratedUnknown;
}

enums.CustomerDetailCustomerType? customerDetailCustomerTypeNullableFromJson(
  Object? customerDetailCustomerType, [
  enums.CustomerDetailCustomerType? defaultValue,
]) {
  if (customerDetailCustomerType == null) {
    return null;
  }
  return enums.CustomerDetailCustomerType.values.firstWhereOrNull(
        (e) => e.value == customerDetailCustomerType,
      ) ??
      defaultValue;
}

String customerDetailCustomerTypeExplodedListToJson(
  List<enums.CustomerDetailCustomerType>? customerDetailCustomerType,
) {
  return customerDetailCustomerType?.map((e) => e.value!).join(',') ?? '';
}

List<String> customerDetailCustomerTypeListToJson(
  List<enums.CustomerDetailCustomerType>? customerDetailCustomerType,
) {
  if (customerDetailCustomerType == null) {
    return [];
  }

  return customerDetailCustomerType.map((e) => e.value!).toList();
}

List<enums.CustomerDetailCustomerType> customerDetailCustomerTypeListFromJson(
  List? customerDetailCustomerType, [
  List<enums.CustomerDetailCustomerType>? defaultValue,
]) {
  if (customerDetailCustomerType == null) {
    return defaultValue ?? [];
  }

  return customerDetailCustomerType
      .map((e) => customerDetailCustomerTypeFromJson(e.toString()))
      .toList();
}

List<enums.CustomerDetailCustomerType>?
customerDetailCustomerTypeNullableListFromJson(
  List? customerDetailCustomerType, [
  List<enums.CustomerDetailCustomerType>? defaultValue,
]) {
  if (customerDetailCustomerType == null) {
    return defaultValue;
  }

  return customerDetailCustomerType
      .map((e) => customerDetailCustomerTypeFromJson(e.toString()))
      .toList();
}

String? customerImportExistingCustomerTypeNullableToJson(
  enums.CustomerImportExistingCustomerType? customerImportExistingCustomerType,
) {
  return customerImportExistingCustomerType?.value;
}

String? customerImportExistingCustomerTypeToJson(
  enums.CustomerImportExistingCustomerType customerImportExistingCustomerType,
) {
  return customerImportExistingCustomerType.value;
}

enums.CustomerImportExistingCustomerType
customerImportExistingCustomerTypeFromJson(
  Object? customerImportExistingCustomerType, [
  enums.CustomerImportExistingCustomerType? defaultValue,
]) {
  return enums.CustomerImportExistingCustomerType.values.firstWhereOrNull(
        (e) => e.value == customerImportExistingCustomerType,
      ) ??
      defaultValue ??
      enums.CustomerImportExistingCustomerType.swaggerGeneratedUnknown;
}

enums.CustomerImportExistingCustomerType?
customerImportExistingCustomerTypeNullableFromJson(
  Object? customerImportExistingCustomerType, [
  enums.CustomerImportExistingCustomerType? defaultValue,
]) {
  if (customerImportExistingCustomerType == null) {
    return null;
  }
  return enums.CustomerImportExistingCustomerType.values.firstWhereOrNull(
        (e) => e.value == customerImportExistingCustomerType,
      ) ??
      defaultValue;
}

String customerImportExistingCustomerTypeExplodedListToJson(
  List<enums.CustomerImportExistingCustomerType>?
  customerImportExistingCustomerType,
) {
  return customerImportExistingCustomerType?.map((e) => e.value!).join(',') ??
      '';
}

List<String> customerImportExistingCustomerTypeListToJson(
  List<enums.CustomerImportExistingCustomerType>?
  customerImportExistingCustomerType,
) {
  if (customerImportExistingCustomerType == null) {
    return [];
  }

  return customerImportExistingCustomerType.map((e) => e.value!).toList();
}

List<enums.CustomerImportExistingCustomerType>
customerImportExistingCustomerTypeListFromJson(
  List? customerImportExistingCustomerType, [
  List<enums.CustomerImportExistingCustomerType>? defaultValue,
]) {
  if (customerImportExistingCustomerType == null) {
    return defaultValue ?? [];
  }

  return customerImportExistingCustomerType
      .map((e) => customerImportExistingCustomerTypeFromJson(e.toString()))
      .toList();
}

List<enums.CustomerImportExistingCustomerType>?
customerImportExistingCustomerTypeNullableListFromJson(
  List? customerImportExistingCustomerType, [
  List<enums.CustomerImportExistingCustomerType>? defaultValue,
]) {
  if (customerImportExistingCustomerType == null) {
    return defaultValue;
  }

  return customerImportExistingCustomerType
      .map((e) => customerImportExistingCustomerTypeFromJson(e.toString()))
      .toList();
}

String? customerImportFieldsCustomerTypeNullableToJson(
  enums.CustomerImportFieldsCustomerType? customerImportFieldsCustomerType,
) {
  return customerImportFieldsCustomerType?.value;
}

String? customerImportFieldsCustomerTypeToJson(
  enums.CustomerImportFieldsCustomerType customerImportFieldsCustomerType,
) {
  return customerImportFieldsCustomerType.value;
}

enums.CustomerImportFieldsCustomerType customerImportFieldsCustomerTypeFromJson(
  Object? customerImportFieldsCustomerType, [
  enums.CustomerImportFieldsCustomerType? defaultValue,
]) {
  return enums.CustomerImportFieldsCustomerType.values.firstWhereOrNull(
        (e) => e.value == customerImportFieldsCustomerType,
      ) ??
      defaultValue ??
      enums.CustomerImportFieldsCustomerType.swaggerGeneratedUnknown;
}

enums.CustomerImportFieldsCustomerType?
customerImportFieldsCustomerTypeNullableFromJson(
  Object? customerImportFieldsCustomerType, [
  enums.CustomerImportFieldsCustomerType? defaultValue,
]) {
  if (customerImportFieldsCustomerType == null) {
    return null;
  }
  return enums.CustomerImportFieldsCustomerType.values.firstWhereOrNull(
        (e) => e.value == customerImportFieldsCustomerType,
      ) ??
      defaultValue;
}

String customerImportFieldsCustomerTypeExplodedListToJson(
  List<enums.CustomerImportFieldsCustomerType>?
  customerImportFieldsCustomerType,
) {
  return customerImportFieldsCustomerType?.map((e) => e.value!).join(',') ?? '';
}

List<String> customerImportFieldsCustomerTypeListToJson(
  List<enums.CustomerImportFieldsCustomerType>?
  customerImportFieldsCustomerType,
) {
  if (customerImportFieldsCustomerType == null) {
    return [];
  }

  return customerImportFieldsCustomerType.map((e) => e.value!).toList();
}

List<enums.CustomerImportFieldsCustomerType>
customerImportFieldsCustomerTypeListFromJson(
  List? customerImportFieldsCustomerType, [
  List<enums.CustomerImportFieldsCustomerType>? defaultValue,
]) {
  if (customerImportFieldsCustomerType == null) {
    return defaultValue ?? [];
  }

  return customerImportFieldsCustomerType
      .map((e) => customerImportFieldsCustomerTypeFromJson(e.toString()))
      .toList();
}

List<enums.CustomerImportFieldsCustomerType>?
customerImportFieldsCustomerTypeNullableListFromJson(
  List? customerImportFieldsCustomerType, [
  List<enums.CustomerImportFieldsCustomerType>? defaultValue,
]) {
  if (customerImportFieldsCustomerType == null) {
    return defaultValue;
  }

  return customerImportFieldsCustomerType
      .map((e) => customerImportFieldsCustomerTypeFromJson(e.toString()))
      .toList();
}

String? customerImportPreviewRowStatusNullableToJson(
  enums.CustomerImportPreviewRowStatus? customerImportPreviewRowStatus,
) {
  return customerImportPreviewRowStatus?.value;
}

String? customerImportPreviewRowStatusToJson(
  enums.CustomerImportPreviewRowStatus customerImportPreviewRowStatus,
) {
  return customerImportPreviewRowStatus.value;
}

enums.CustomerImportPreviewRowStatus customerImportPreviewRowStatusFromJson(
  Object? customerImportPreviewRowStatus, [
  enums.CustomerImportPreviewRowStatus? defaultValue,
]) {
  return enums.CustomerImportPreviewRowStatus.values.firstWhereOrNull(
        (e) => e.value == customerImportPreviewRowStatus,
      ) ??
      defaultValue ??
      enums.CustomerImportPreviewRowStatus.swaggerGeneratedUnknown;
}

enums.CustomerImportPreviewRowStatus?
customerImportPreviewRowStatusNullableFromJson(
  Object? customerImportPreviewRowStatus, [
  enums.CustomerImportPreviewRowStatus? defaultValue,
]) {
  if (customerImportPreviewRowStatus == null) {
    return null;
  }
  return enums.CustomerImportPreviewRowStatus.values.firstWhereOrNull(
        (e) => e.value == customerImportPreviewRowStatus,
      ) ??
      defaultValue;
}

String customerImportPreviewRowStatusExplodedListToJson(
  List<enums.CustomerImportPreviewRowStatus>? customerImportPreviewRowStatus,
) {
  return customerImportPreviewRowStatus?.map((e) => e.value!).join(',') ?? '';
}

List<String> customerImportPreviewRowStatusListToJson(
  List<enums.CustomerImportPreviewRowStatus>? customerImportPreviewRowStatus,
) {
  if (customerImportPreviewRowStatus == null) {
    return [];
  }

  return customerImportPreviewRowStatus.map((e) => e.value!).toList();
}

List<enums.CustomerImportPreviewRowStatus>
customerImportPreviewRowStatusListFromJson(
  List? customerImportPreviewRowStatus, [
  List<enums.CustomerImportPreviewRowStatus>? defaultValue,
]) {
  if (customerImportPreviewRowStatus == null) {
    return defaultValue ?? [];
  }

  return customerImportPreviewRowStatus
      .map((e) => customerImportPreviewRowStatusFromJson(e.toString()))
      .toList();
}

List<enums.CustomerImportPreviewRowStatus>?
customerImportPreviewRowStatusNullableListFromJson(
  List? customerImportPreviewRowStatus, [
  List<enums.CustomerImportPreviewRowStatus>? defaultValue,
]) {
  if (customerImportPreviewRowStatus == null) {
    return defaultValue;
  }

  return customerImportPreviewRowStatus
      .map((e) => customerImportPreviewRowStatusFromJson(e.toString()))
      .toList();
}

String? customerLiaisonStatusNullableToJson(
  enums.CustomerLiaisonStatus? customerLiaisonStatus,
) {
  return customerLiaisonStatus?.value;
}

String? customerLiaisonStatusToJson(
  enums.CustomerLiaisonStatus customerLiaisonStatus,
) {
  return customerLiaisonStatus.value;
}

enums.CustomerLiaisonStatus customerLiaisonStatusFromJson(
  Object? customerLiaisonStatus, [
  enums.CustomerLiaisonStatus? defaultValue,
]) {
  return enums.CustomerLiaisonStatus.values.firstWhereOrNull(
        (e) => e.value == customerLiaisonStatus,
      ) ??
      defaultValue ??
      enums.CustomerLiaisonStatus.swaggerGeneratedUnknown;
}

enums.CustomerLiaisonStatus? customerLiaisonStatusNullableFromJson(
  Object? customerLiaisonStatus, [
  enums.CustomerLiaisonStatus? defaultValue,
]) {
  if (customerLiaisonStatus == null) {
    return null;
  }
  return enums.CustomerLiaisonStatus.values.firstWhereOrNull(
        (e) => e.value == customerLiaisonStatus,
      ) ??
      defaultValue;
}

String customerLiaisonStatusExplodedListToJson(
  List<enums.CustomerLiaisonStatus>? customerLiaisonStatus,
) {
  return customerLiaisonStatus?.map((e) => e.value!).join(',') ?? '';
}

List<String> customerLiaisonStatusListToJson(
  List<enums.CustomerLiaisonStatus>? customerLiaisonStatus,
) {
  if (customerLiaisonStatus == null) {
    return [];
  }

  return customerLiaisonStatus.map((e) => e.value!).toList();
}

List<enums.CustomerLiaisonStatus> customerLiaisonStatusListFromJson(
  List? customerLiaisonStatus, [
  List<enums.CustomerLiaisonStatus>? defaultValue,
]) {
  if (customerLiaisonStatus == null) {
    return defaultValue ?? [];
  }

  return customerLiaisonStatus
      .map((e) => customerLiaisonStatusFromJson(e.toString()))
      .toList();
}

List<enums.CustomerLiaisonStatus>? customerLiaisonStatusNullableListFromJson(
  List? customerLiaisonStatus, [
  List<enums.CustomerLiaisonStatus>? defaultValue,
]) {
  if (customerLiaisonStatus == null) {
    return defaultValue;
  }

  return customerLiaisonStatus
      .map((e) => customerLiaisonStatusFromJson(e.toString()))
      .toList();
}

String? customerLiaisonReviewRequestDecisionNullableToJson(
  enums.CustomerLiaisonReviewRequestDecision?
  customerLiaisonReviewRequestDecision,
) {
  return customerLiaisonReviewRequestDecision?.value;
}

String? customerLiaisonReviewRequestDecisionToJson(
  enums.CustomerLiaisonReviewRequestDecision
  customerLiaisonReviewRequestDecision,
) {
  return customerLiaisonReviewRequestDecision.value;
}

enums.CustomerLiaisonReviewRequestDecision
customerLiaisonReviewRequestDecisionFromJson(
  Object? customerLiaisonReviewRequestDecision, [
  enums.CustomerLiaisonReviewRequestDecision? defaultValue,
]) {
  return enums.CustomerLiaisonReviewRequestDecision.values.firstWhereOrNull(
        (e) => e.value == customerLiaisonReviewRequestDecision,
      ) ??
      defaultValue ??
      enums.CustomerLiaisonReviewRequestDecision.swaggerGeneratedUnknown;
}

enums.CustomerLiaisonReviewRequestDecision?
customerLiaisonReviewRequestDecisionNullableFromJson(
  Object? customerLiaisonReviewRequestDecision, [
  enums.CustomerLiaisonReviewRequestDecision? defaultValue,
]) {
  if (customerLiaisonReviewRequestDecision == null) {
    return null;
  }
  return enums.CustomerLiaisonReviewRequestDecision.values.firstWhereOrNull(
        (e) => e.value == customerLiaisonReviewRequestDecision,
      ) ??
      defaultValue;
}

String customerLiaisonReviewRequestDecisionExplodedListToJson(
  List<enums.CustomerLiaisonReviewRequestDecision>?
  customerLiaisonReviewRequestDecision,
) {
  return customerLiaisonReviewRequestDecision?.map((e) => e.value!).join(',') ??
      '';
}

List<String> customerLiaisonReviewRequestDecisionListToJson(
  List<enums.CustomerLiaisonReviewRequestDecision>?
  customerLiaisonReviewRequestDecision,
) {
  if (customerLiaisonReviewRequestDecision == null) {
    return [];
  }

  return customerLiaisonReviewRequestDecision.map((e) => e.value!).toList();
}

List<enums.CustomerLiaisonReviewRequestDecision>
customerLiaisonReviewRequestDecisionListFromJson(
  List? customerLiaisonReviewRequestDecision, [
  List<enums.CustomerLiaisonReviewRequestDecision>? defaultValue,
]) {
  if (customerLiaisonReviewRequestDecision == null) {
    return defaultValue ?? [];
  }

  return customerLiaisonReviewRequestDecision
      .map((e) => customerLiaisonReviewRequestDecisionFromJson(e.toString()))
      .toList();
}

List<enums.CustomerLiaisonReviewRequestDecision>?
customerLiaisonReviewRequestDecisionNullableListFromJson(
  List? customerLiaisonReviewRequestDecision, [
  List<enums.CustomerLiaisonReviewRequestDecision>? defaultValue,
]) {
  if (customerLiaisonReviewRequestDecision == null) {
    return defaultValue;
  }

  return customerLiaisonReviewRequestDecision
      .map((e) => customerLiaisonReviewRequestDecisionFromJson(e.toString()))
      .toList();
}

String? customerSummaryCustomerTypeNullableToJson(
  enums.CustomerSummaryCustomerType? customerSummaryCustomerType,
) {
  return customerSummaryCustomerType?.value;
}

String? customerSummaryCustomerTypeToJson(
  enums.CustomerSummaryCustomerType customerSummaryCustomerType,
) {
  return customerSummaryCustomerType.value;
}

enums.CustomerSummaryCustomerType customerSummaryCustomerTypeFromJson(
  Object? customerSummaryCustomerType, [
  enums.CustomerSummaryCustomerType? defaultValue,
]) {
  return enums.CustomerSummaryCustomerType.values.firstWhereOrNull(
        (e) => e.value == customerSummaryCustomerType,
      ) ??
      defaultValue ??
      enums.CustomerSummaryCustomerType.swaggerGeneratedUnknown;
}

enums.CustomerSummaryCustomerType? customerSummaryCustomerTypeNullableFromJson(
  Object? customerSummaryCustomerType, [
  enums.CustomerSummaryCustomerType? defaultValue,
]) {
  if (customerSummaryCustomerType == null) {
    return null;
  }
  return enums.CustomerSummaryCustomerType.values.firstWhereOrNull(
        (e) => e.value == customerSummaryCustomerType,
      ) ??
      defaultValue;
}

String customerSummaryCustomerTypeExplodedListToJson(
  List<enums.CustomerSummaryCustomerType>? customerSummaryCustomerType,
) {
  return customerSummaryCustomerType?.map((e) => e.value!).join(',') ?? '';
}

List<String> customerSummaryCustomerTypeListToJson(
  List<enums.CustomerSummaryCustomerType>? customerSummaryCustomerType,
) {
  if (customerSummaryCustomerType == null) {
    return [];
  }

  return customerSummaryCustomerType.map((e) => e.value!).toList();
}

List<enums.CustomerSummaryCustomerType> customerSummaryCustomerTypeListFromJson(
  List? customerSummaryCustomerType, [
  List<enums.CustomerSummaryCustomerType>? defaultValue,
]) {
  if (customerSummaryCustomerType == null) {
    return defaultValue ?? [];
  }

  return customerSummaryCustomerType
      .map((e) => customerSummaryCustomerTypeFromJson(e.toString()))
      .toList();
}

List<enums.CustomerSummaryCustomerType>?
customerSummaryCustomerTypeNullableListFromJson(
  List? customerSummaryCustomerType, [
  List<enums.CustomerSummaryCustomerType>? defaultValue,
]) {
  if (customerSummaryCustomerType == null) {
    return defaultValue;
  }

  return customerSummaryCustomerType
      .map((e) => customerSummaryCustomerTypeFromJson(e.toString()))
      .toList();
}

String? customerUpdateRequestCustomerTypeNullableToJson(
  enums.CustomerUpdateRequestCustomerType? customerUpdateRequestCustomerType,
) {
  return customerUpdateRequestCustomerType?.value;
}

String? customerUpdateRequestCustomerTypeToJson(
  enums.CustomerUpdateRequestCustomerType customerUpdateRequestCustomerType,
) {
  return customerUpdateRequestCustomerType.value;
}

enums.CustomerUpdateRequestCustomerType
customerUpdateRequestCustomerTypeFromJson(
  Object? customerUpdateRequestCustomerType, [
  enums.CustomerUpdateRequestCustomerType? defaultValue,
]) {
  return enums.CustomerUpdateRequestCustomerType.values.firstWhereOrNull(
        (e) => e.value == customerUpdateRequestCustomerType,
      ) ??
      defaultValue ??
      enums.CustomerUpdateRequestCustomerType.swaggerGeneratedUnknown;
}

enums.CustomerUpdateRequestCustomerType?
customerUpdateRequestCustomerTypeNullableFromJson(
  Object? customerUpdateRequestCustomerType, [
  enums.CustomerUpdateRequestCustomerType? defaultValue,
]) {
  if (customerUpdateRequestCustomerType == null) {
    return null;
  }
  return enums.CustomerUpdateRequestCustomerType.values.firstWhereOrNull(
        (e) => e.value == customerUpdateRequestCustomerType,
      ) ??
      defaultValue;
}

String customerUpdateRequestCustomerTypeExplodedListToJson(
  List<enums.CustomerUpdateRequestCustomerType>?
  customerUpdateRequestCustomerType,
) {
  return customerUpdateRequestCustomerType?.map((e) => e.value!).join(',') ??
      '';
}

List<String> customerUpdateRequestCustomerTypeListToJson(
  List<enums.CustomerUpdateRequestCustomerType>?
  customerUpdateRequestCustomerType,
) {
  if (customerUpdateRequestCustomerType == null) {
    return [];
  }

  return customerUpdateRequestCustomerType.map((e) => e.value!).toList();
}

List<enums.CustomerUpdateRequestCustomerType>
customerUpdateRequestCustomerTypeListFromJson(
  List? customerUpdateRequestCustomerType, [
  List<enums.CustomerUpdateRequestCustomerType>? defaultValue,
]) {
  if (customerUpdateRequestCustomerType == null) {
    return defaultValue ?? [];
  }

  return customerUpdateRequestCustomerType
      .map((e) => customerUpdateRequestCustomerTypeFromJson(e.toString()))
      .toList();
}

List<enums.CustomerUpdateRequestCustomerType>?
customerUpdateRequestCustomerTypeNullableListFromJson(
  List? customerUpdateRequestCustomerType, [
  List<enums.CustomerUpdateRequestCustomerType>? defaultValue,
]) {
  if (customerUpdateRequestCustomerType == null) {
    return defaultValue;
  }

  return customerUpdateRequestCustomerType
      .map((e) => customerUpdateRequestCustomerTypeFromJson(e.toString()))
      .toList();
}

String? employeeContractReminderItemKindNullableToJson(
  enums.EmployeeContractReminderItemKind? employeeContractReminderItemKind,
) {
  return employeeContractReminderItemKind?.value;
}

String? employeeContractReminderItemKindToJson(
  enums.EmployeeContractReminderItemKind employeeContractReminderItemKind,
) {
  return employeeContractReminderItemKind.value;
}

enums.EmployeeContractReminderItemKind employeeContractReminderItemKindFromJson(
  Object? employeeContractReminderItemKind, [
  enums.EmployeeContractReminderItemKind? defaultValue,
]) {
  return enums.EmployeeContractReminderItemKind.values.firstWhereOrNull(
        (e) => e.value == employeeContractReminderItemKind,
      ) ??
      defaultValue ??
      enums.EmployeeContractReminderItemKind.swaggerGeneratedUnknown;
}

enums.EmployeeContractReminderItemKind?
employeeContractReminderItemKindNullableFromJson(
  Object? employeeContractReminderItemKind, [
  enums.EmployeeContractReminderItemKind? defaultValue,
]) {
  if (employeeContractReminderItemKind == null) {
    return null;
  }
  return enums.EmployeeContractReminderItemKind.values.firstWhereOrNull(
        (e) => e.value == employeeContractReminderItemKind,
      ) ??
      defaultValue;
}

String employeeContractReminderItemKindExplodedListToJson(
  List<enums.EmployeeContractReminderItemKind>?
  employeeContractReminderItemKind,
) {
  return employeeContractReminderItemKind?.map((e) => e.value!).join(',') ?? '';
}

List<String> employeeContractReminderItemKindListToJson(
  List<enums.EmployeeContractReminderItemKind>?
  employeeContractReminderItemKind,
) {
  if (employeeContractReminderItemKind == null) {
    return [];
  }

  return employeeContractReminderItemKind.map((e) => e.value!).toList();
}

List<enums.EmployeeContractReminderItemKind>
employeeContractReminderItemKindListFromJson(
  List? employeeContractReminderItemKind, [
  List<enums.EmployeeContractReminderItemKind>? defaultValue,
]) {
  if (employeeContractReminderItemKind == null) {
    return defaultValue ?? [];
  }

  return employeeContractReminderItemKind
      .map((e) => employeeContractReminderItemKindFromJson(e.toString()))
      .toList();
}

List<enums.EmployeeContractReminderItemKind>?
employeeContractReminderItemKindNullableListFromJson(
  List? employeeContractReminderItemKind, [
  List<enums.EmployeeContractReminderItemKind>? defaultValue,
]) {
  if (employeeContractReminderItemKind == null) {
    return defaultValue;
  }

  return employeeContractReminderItemKind
      .map((e) => employeeContractReminderItemKindFromJson(e.toString()))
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

String? handoverReviewDecisionNullableToJson(
  enums.HandoverReviewDecision? handoverReviewDecision,
) {
  return handoverReviewDecision?.value;
}

String? handoverReviewDecisionToJson(
  enums.HandoverReviewDecision handoverReviewDecision,
) {
  return handoverReviewDecision.value;
}

enums.HandoverReviewDecision handoverReviewDecisionFromJson(
  Object? handoverReviewDecision, [
  enums.HandoverReviewDecision? defaultValue,
]) {
  return enums.HandoverReviewDecision.values.firstWhereOrNull(
        (e) => e.value == handoverReviewDecision,
      ) ??
      defaultValue ??
      enums.HandoverReviewDecision.swaggerGeneratedUnknown;
}

enums.HandoverReviewDecision? handoverReviewDecisionNullableFromJson(
  Object? handoverReviewDecision, [
  enums.HandoverReviewDecision? defaultValue,
]) {
  if (handoverReviewDecision == null) {
    return null;
  }
  return enums.HandoverReviewDecision.values.firstWhereOrNull(
        (e) => e.value == handoverReviewDecision,
      ) ??
      defaultValue;
}

String handoverReviewDecisionExplodedListToJson(
  List<enums.HandoverReviewDecision>? handoverReviewDecision,
) {
  return handoverReviewDecision?.map((e) => e.value!).join(',') ?? '';
}

List<String> handoverReviewDecisionListToJson(
  List<enums.HandoverReviewDecision>? handoverReviewDecision,
) {
  if (handoverReviewDecision == null) {
    return [];
  }

  return handoverReviewDecision.map((e) => e.value!).toList();
}

List<enums.HandoverReviewDecision> handoverReviewDecisionListFromJson(
  List? handoverReviewDecision, [
  List<enums.HandoverReviewDecision>? defaultValue,
]) {
  if (handoverReviewDecision == null) {
    return defaultValue ?? [];
  }

  return handoverReviewDecision
      .map((e) => handoverReviewDecisionFromJson(e.toString()))
      .toList();
}

List<enums.HandoverReviewDecision>? handoverReviewDecisionNullableListFromJson(
  List? handoverReviewDecision, [
  List<enums.HandoverReviewDecision>? defaultValue,
]) {
  if (handoverReviewDecision == null) {
    return defaultValue;
  }

  return handoverReviewDecision
      .map((e) => handoverReviewDecisionFromJson(e.toString()))
      .toList();
}

String? holidayCalendarDayViewKindNullableToJson(
  enums.HolidayCalendarDayViewKind? holidayCalendarDayViewKind,
) {
  return holidayCalendarDayViewKind?.value;
}

String? holidayCalendarDayViewKindToJson(
  enums.HolidayCalendarDayViewKind holidayCalendarDayViewKind,
) {
  return holidayCalendarDayViewKind.value;
}

enums.HolidayCalendarDayViewKind holidayCalendarDayViewKindFromJson(
  Object? holidayCalendarDayViewKind, [
  enums.HolidayCalendarDayViewKind? defaultValue,
]) {
  return enums.HolidayCalendarDayViewKind.values.firstWhereOrNull(
        (e) => e.value == holidayCalendarDayViewKind,
      ) ??
      defaultValue ??
      enums.HolidayCalendarDayViewKind.swaggerGeneratedUnknown;
}

enums.HolidayCalendarDayViewKind? holidayCalendarDayViewKindNullableFromJson(
  Object? holidayCalendarDayViewKind, [
  enums.HolidayCalendarDayViewKind? defaultValue,
]) {
  if (holidayCalendarDayViewKind == null) {
    return null;
  }
  return enums.HolidayCalendarDayViewKind.values.firstWhereOrNull(
        (e) => e.value == holidayCalendarDayViewKind,
      ) ??
      defaultValue;
}

String holidayCalendarDayViewKindExplodedListToJson(
  List<enums.HolidayCalendarDayViewKind>? holidayCalendarDayViewKind,
) {
  return holidayCalendarDayViewKind?.map((e) => e.value!).join(',') ?? '';
}

List<String> holidayCalendarDayViewKindListToJson(
  List<enums.HolidayCalendarDayViewKind>? holidayCalendarDayViewKind,
) {
  if (holidayCalendarDayViewKind == null) {
    return [];
  }

  return holidayCalendarDayViewKind.map((e) => e.value!).toList();
}

List<enums.HolidayCalendarDayViewKind> holidayCalendarDayViewKindListFromJson(
  List? holidayCalendarDayViewKind, [
  List<enums.HolidayCalendarDayViewKind>? defaultValue,
]) {
  if (holidayCalendarDayViewKind == null) {
    return defaultValue ?? [];
  }

  return holidayCalendarDayViewKind
      .map((e) => holidayCalendarDayViewKindFromJson(e.toString()))
      .toList();
}

List<enums.HolidayCalendarDayViewKind>?
holidayCalendarDayViewKindNullableListFromJson(
  List? holidayCalendarDayViewKind, [
  List<enums.HolidayCalendarDayViewKind>? defaultValue,
]) {
  if (holidayCalendarDayViewKind == null) {
    return defaultValue;
  }

  return holidayCalendarDayViewKind
      .map((e) => holidayCalendarDayViewKindFromJson(e.toString()))
      .toList();
}

String? notificationDetailEventTypeNullableToJson(
  enums.NotificationDetailEventType? notificationDetailEventType,
) {
  return notificationDetailEventType?.value;
}

String? notificationDetailEventTypeToJson(
  enums.NotificationDetailEventType notificationDetailEventType,
) {
  return notificationDetailEventType.value;
}

enums.NotificationDetailEventType notificationDetailEventTypeFromJson(
  Object? notificationDetailEventType, [
  enums.NotificationDetailEventType? defaultValue,
]) {
  return enums.NotificationDetailEventType.values.firstWhereOrNull(
        (e) => e.value == notificationDetailEventType,
      ) ??
      defaultValue ??
      enums.NotificationDetailEventType.swaggerGeneratedUnknown;
}

enums.NotificationDetailEventType? notificationDetailEventTypeNullableFromJson(
  Object? notificationDetailEventType, [
  enums.NotificationDetailEventType? defaultValue,
]) {
  if (notificationDetailEventType == null) {
    return null;
  }
  return enums.NotificationDetailEventType.values.firstWhereOrNull(
        (e) => e.value == notificationDetailEventType,
      ) ??
      defaultValue;
}

String notificationDetailEventTypeExplodedListToJson(
  List<enums.NotificationDetailEventType>? notificationDetailEventType,
) {
  return notificationDetailEventType?.map((e) => e.value!).join(',') ?? '';
}

List<String> notificationDetailEventTypeListToJson(
  List<enums.NotificationDetailEventType>? notificationDetailEventType,
) {
  if (notificationDetailEventType == null) {
    return [];
  }

  return notificationDetailEventType.map((e) => e.value!).toList();
}

List<enums.NotificationDetailEventType> notificationDetailEventTypeListFromJson(
  List? notificationDetailEventType, [
  List<enums.NotificationDetailEventType>? defaultValue,
]) {
  if (notificationDetailEventType == null) {
    return defaultValue ?? [];
  }

  return notificationDetailEventType
      .map((e) => notificationDetailEventTypeFromJson(e.toString()))
      .toList();
}

List<enums.NotificationDetailEventType>?
notificationDetailEventTypeNullableListFromJson(
  List? notificationDetailEventType, [
  List<enums.NotificationDetailEventType>? defaultValue,
]) {
  if (notificationDetailEventType == null) {
    return defaultValue;
  }

  return notificationDetailEventType
      .map((e) => notificationDetailEventTypeFromJson(e.toString()))
      .toList();
}

String? notificationDetailResolutionStateNullableToJson(
  enums.NotificationDetailResolutionState? notificationDetailResolutionState,
) {
  return notificationDetailResolutionState?.value;
}

String? notificationDetailResolutionStateToJson(
  enums.NotificationDetailResolutionState notificationDetailResolutionState,
) {
  return notificationDetailResolutionState.value;
}

enums.NotificationDetailResolutionState
notificationDetailResolutionStateFromJson(
  Object? notificationDetailResolutionState, [
  enums.NotificationDetailResolutionState? defaultValue,
]) {
  return enums.NotificationDetailResolutionState.values.firstWhereOrNull(
        (e) => e.value == notificationDetailResolutionState,
      ) ??
      defaultValue ??
      enums.NotificationDetailResolutionState.swaggerGeneratedUnknown;
}

enums.NotificationDetailResolutionState?
notificationDetailResolutionStateNullableFromJson(
  Object? notificationDetailResolutionState, [
  enums.NotificationDetailResolutionState? defaultValue,
]) {
  if (notificationDetailResolutionState == null) {
    return null;
  }
  return enums.NotificationDetailResolutionState.values.firstWhereOrNull(
        (e) => e.value == notificationDetailResolutionState,
      ) ??
      defaultValue;
}

String notificationDetailResolutionStateExplodedListToJson(
  List<enums.NotificationDetailResolutionState>?
  notificationDetailResolutionState,
) {
  return notificationDetailResolutionState?.map((e) => e.value!).join(',') ??
      '';
}

List<String> notificationDetailResolutionStateListToJson(
  List<enums.NotificationDetailResolutionState>?
  notificationDetailResolutionState,
) {
  if (notificationDetailResolutionState == null) {
    return [];
  }

  return notificationDetailResolutionState.map((e) => e.value!).toList();
}

List<enums.NotificationDetailResolutionState>
notificationDetailResolutionStateListFromJson(
  List? notificationDetailResolutionState, [
  List<enums.NotificationDetailResolutionState>? defaultValue,
]) {
  if (notificationDetailResolutionState == null) {
    return defaultValue ?? [];
  }

  return notificationDetailResolutionState
      .map((e) => notificationDetailResolutionStateFromJson(e.toString()))
      .toList();
}

List<enums.NotificationDetailResolutionState>?
notificationDetailResolutionStateNullableListFromJson(
  List? notificationDetailResolutionState, [
  List<enums.NotificationDetailResolutionState>? defaultValue,
]) {
  if (notificationDetailResolutionState == null) {
    return defaultValue;
  }

  return notificationDetailResolutionState
      .map((e) => notificationDetailResolutionStateFromJson(e.toString()))
      .toList();
}

String? notificationSummaryEventTypeNullableToJson(
  enums.NotificationSummaryEventType? notificationSummaryEventType,
) {
  return notificationSummaryEventType?.value;
}

String? notificationSummaryEventTypeToJson(
  enums.NotificationSummaryEventType notificationSummaryEventType,
) {
  return notificationSummaryEventType.value;
}

enums.NotificationSummaryEventType notificationSummaryEventTypeFromJson(
  Object? notificationSummaryEventType, [
  enums.NotificationSummaryEventType? defaultValue,
]) {
  return enums.NotificationSummaryEventType.values.firstWhereOrNull(
        (e) => e.value == notificationSummaryEventType,
      ) ??
      defaultValue ??
      enums.NotificationSummaryEventType.swaggerGeneratedUnknown;
}

enums.NotificationSummaryEventType?
notificationSummaryEventTypeNullableFromJson(
  Object? notificationSummaryEventType, [
  enums.NotificationSummaryEventType? defaultValue,
]) {
  if (notificationSummaryEventType == null) {
    return null;
  }
  return enums.NotificationSummaryEventType.values.firstWhereOrNull(
        (e) => e.value == notificationSummaryEventType,
      ) ??
      defaultValue;
}

String notificationSummaryEventTypeExplodedListToJson(
  List<enums.NotificationSummaryEventType>? notificationSummaryEventType,
) {
  return notificationSummaryEventType?.map((e) => e.value!).join(',') ?? '';
}

List<String> notificationSummaryEventTypeListToJson(
  List<enums.NotificationSummaryEventType>? notificationSummaryEventType,
) {
  if (notificationSummaryEventType == null) {
    return [];
  }

  return notificationSummaryEventType.map((e) => e.value!).toList();
}

List<enums.NotificationSummaryEventType>
notificationSummaryEventTypeListFromJson(
  List? notificationSummaryEventType, [
  List<enums.NotificationSummaryEventType>? defaultValue,
]) {
  if (notificationSummaryEventType == null) {
    return defaultValue ?? [];
  }

  return notificationSummaryEventType
      .map((e) => notificationSummaryEventTypeFromJson(e.toString()))
      .toList();
}

List<enums.NotificationSummaryEventType>?
notificationSummaryEventTypeNullableListFromJson(
  List? notificationSummaryEventType, [
  List<enums.NotificationSummaryEventType>? defaultValue,
]) {
  if (notificationSummaryEventType == null) {
    return defaultValue;
  }

  return notificationSummaryEventType
      .map((e) => notificationSummaryEventTypeFromJson(e.toString()))
      .toList();
}

String? notificationSummaryResolutionStateNullableToJson(
  enums.NotificationSummaryResolutionState? notificationSummaryResolutionState,
) {
  return notificationSummaryResolutionState?.value;
}

String? notificationSummaryResolutionStateToJson(
  enums.NotificationSummaryResolutionState notificationSummaryResolutionState,
) {
  return notificationSummaryResolutionState.value;
}

enums.NotificationSummaryResolutionState
notificationSummaryResolutionStateFromJson(
  Object? notificationSummaryResolutionState, [
  enums.NotificationSummaryResolutionState? defaultValue,
]) {
  return enums.NotificationSummaryResolutionState.values.firstWhereOrNull(
        (e) => e.value == notificationSummaryResolutionState,
      ) ??
      defaultValue ??
      enums.NotificationSummaryResolutionState.swaggerGeneratedUnknown;
}

enums.NotificationSummaryResolutionState?
notificationSummaryResolutionStateNullableFromJson(
  Object? notificationSummaryResolutionState, [
  enums.NotificationSummaryResolutionState? defaultValue,
]) {
  if (notificationSummaryResolutionState == null) {
    return null;
  }
  return enums.NotificationSummaryResolutionState.values.firstWhereOrNull(
        (e) => e.value == notificationSummaryResolutionState,
      ) ??
      defaultValue;
}

String notificationSummaryResolutionStateExplodedListToJson(
  List<enums.NotificationSummaryResolutionState>?
  notificationSummaryResolutionState,
) {
  return notificationSummaryResolutionState?.map((e) => e.value!).join(',') ??
      '';
}

List<String> notificationSummaryResolutionStateListToJson(
  List<enums.NotificationSummaryResolutionState>?
  notificationSummaryResolutionState,
) {
  if (notificationSummaryResolutionState == null) {
    return [];
  }

  return notificationSummaryResolutionState.map((e) => e.value!).toList();
}

List<enums.NotificationSummaryResolutionState>
notificationSummaryResolutionStateListFromJson(
  List? notificationSummaryResolutionState, [
  List<enums.NotificationSummaryResolutionState>? defaultValue,
]) {
  if (notificationSummaryResolutionState == null) {
    return defaultValue ?? [];
  }

  return notificationSummaryResolutionState
      .map((e) => notificationSummaryResolutionStateFromJson(e.toString()))
      .toList();
}

List<enums.NotificationSummaryResolutionState>?
notificationSummaryResolutionStateNullableListFromJson(
  List? notificationSummaryResolutionState, [
  List<enums.NotificationSummaryResolutionState>? defaultValue,
]) {
  if (notificationSummaryResolutionState == null) {
    return defaultValue;
  }

  return notificationSummaryResolutionState
      .map((e) => notificationSummaryResolutionStateFromJson(e.toString()))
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

String? apiCommentsGetTargetTypeNullableToJson(
  enums.ApiCommentsGetTargetType? apiCommentsGetTargetType,
) {
  return apiCommentsGetTargetType?.value;
}

String? apiCommentsGetTargetTypeToJson(
  enums.ApiCommentsGetTargetType apiCommentsGetTargetType,
) {
  return apiCommentsGetTargetType.value;
}

enums.ApiCommentsGetTargetType apiCommentsGetTargetTypeFromJson(
  Object? apiCommentsGetTargetType, [
  enums.ApiCommentsGetTargetType? defaultValue,
]) {
  return enums.ApiCommentsGetTargetType.values.firstWhereOrNull(
        (e) => e.value == apiCommentsGetTargetType,
      ) ??
      defaultValue ??
      enums.ApiCommentsGetTargetType.swaggerGeneratedUnknown;
}

enums.ApiCommentsGetTargetType? apiCommentsGetTargetTypeNullableFromJson(
  Object? apiCommentsGetTargetType, [
  enums.ApiCommentsGetTargetType? defaultValue,
]) {
  if (apiCommentsGetTargetType == null) {
    return null;
  }
  return enums.ApiCommentsGetTargetType.values.firstWhereOrNull(
        (e) => e.value == apiCommentsGetTargetType,
      ) ??
      defaultValue;
}

String apiCommentsGetTargetTypeExplodedListToJson(
  List<enums.ApiCommentsGetTargetType>? apiCommentsGetTargetType,
) {
  return apiCommentsGetTargetType?.map((e) => e.value!).join(',') ?? '';
}

List<String> apiCommentsGetTargetTypeListToJson(
  List<enums.ApiCommentsGetTargetType>? apiCommentsGetTargetType,
) {
  if (apiCommentsGetTargetType == null) {
    return [];
  }

  return apiCommentsGetTargetType.map((e) => e.value!).toList();
}

List<enums.ApiCommentsGetTargetType> apiCommentsGetTargetTypeListFromJson(
  List? apiCommentsGetTargetType, [
  List<enums.ApiCommentsGetTargetType>? defaultValue,
]) {
  if (apiCommentsGetTargetType == null) {
    return defaultValue ?? [];
  }

  return apiCommentsGetTargetType
      .map((e) => apiCommentsGetTargetTypeFromJson(e.toString()))
      .toList();
}

List<enums.ApiCommentsGetTargetType>?
apiCommentsGetTargetTypeNullableListFromJson(
  List? apiCommentsGetTargetType, [
  List<enums.ApiCommentsGetTargetType>? defaultValue,
]) {
  if (apiCommentsGetTargetType == null) {
    return defaultValue;
  }

  return apiCommentsGetTargetType
      .map((e) => apiCommentsGetTargetTypeFromJson(e.toString()))
      .toList();
}

String? apiCustomersDirectoryGetCustomerTypeNullableToJson(
  enums.ApiCustomersDirectoryGetCustomerType?
  apiCustomersDirectoryGetCustomerType,
) {
  return apiCustomersDirectoryGetCustomerType?.value;
}

String? apiCustomersDirectoryGetCustomerTypeToJson(
  enums.ApiCustomersDirectoryGetCustomerType
  apiCustomersDirectoryGetCustomerType,
) {
  return apiCustomersDirectoryGetCustomerType.value;
}

enums.ApiCustomersDirectoryGetCustomerType
apiCustomersDirectoryGetCustomerTypeFromJson(
  Object? apiCustomersDirectoryGetCustomerType, [
  enums.ApiCustomersDirectoryGetCustomerType? defaultValue,
]) {
  return enums.ApiCustomersDirectoryGetCustomerType.values.firstWhereOrNull(
        (e) => e.value == apiCustomersDirectoryGetCustomerType,
      ) ??
      defaultValue ??
      enums.ApiCustomersDirectoryGetCustomerType.swaggerGeneratedUnknown;
}

enums.ApiCustomersDirectoryGetCustomerType?
apiCustomersDirectoryGetCustomerTypeNullableFromJson(
  Object? apiCustomersDirectoryGetCustomerType, [
  enums.ApiCustomersDirectoryGetCustomerType? defaultValue,
]) {
  if (apiCustomersDirectoryGetCustomerType == null) {
    return null;
  }
  return enums.ApiCustomersDirectoryGetCustomerType.values.firstWhereOrNull(
        (e) => e.value == apiCustomersDirectoryGetCustomerType,
      ) ??
      defaultValue;
}

String apiCustomersDirectoryGetCustomerTypeExplodedListToJson(
  List<enums.ApiCustomersDirectoryGetCustomerType>?
  apiCustomersDirectoryGetCustomerType,
) {
  return apiCustomersDirectoryGetCustomerType?.map((e) => e.value!).join(',') ??
      '';
}

List<String> apiCustomersDirectoryGetCustomerTypeListToJson(
  List<enums.ApiCustomersDirectoryGetCustomerType>?
  apiCustomersDirectoryGetCustomerType,
) {
  if (apiCustomersDirectoryGetCustomerType == null) {
    return [];
  }

  return apiCustomersDirectoryGetCustomerType.map((e) => e.value!).toList();
}

List<enums.ApiCustomersDirectoryGetCustomerType>
apiCustomersDirectoryGetCustomerTypeListFromJson(
  List? apiCustomersDirectoryGetCustomerType, [
  List<enums.ApiCustomersDirectoryGetCustomerType>? defaultValue,
]) {
  if (apiCustomersDirectoryGetCustomerType == null) {
    return defaultValue ?? [];
  }

  return apiCustomersDirectoryGetCustomerType
      .map((e) => apiCustomersDirectoryGetCustomerTypeFromJson(e.toString()))
      .toList();
}

List<enums.ApiCustomersDirectoryGetCustomerType>?
apiCustomersDirectoryGetCustomerTypeNullableListFromJson(
  List? apiCustomersDirectoryGetCustomerType, [
  List<enums.ApiCustomersDirectoryGetCustomerType>? defaultValue,
]) {
  if (apiCustomersDirectoryGetCustomerType == null) {
    return defaultValue;
  }

  return apiCustomersDirectoryGetCustomerType
      .map((e) => apiCustomersDirectoryGetCustomerTypeFromJson(e.toString()))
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

String? apiNotificationsGetFilterNullableToJson(
  enums.ApiNotificationsGetFilter? apiNotificationsGetFilter,
) {
  return apiNotificationsGetFilter?.value;
}

String? apiNotificationsGetFilterToJson(
  enums.ApiNotificationsGetFilter apiNotificationsGetFilter,
) {
  return apiNotificationsGetFilter.value;
}

enums.ApiNotificationsGetFilter apiNotificationsGetFilterFromJson(
  Object? apiNotificationsGetFilter, [
  enums.ApiNotificationsGetFilter? defaultValue,
]) {
  return enums.ApiNotificationsGetFilter.values.firstWhereOrNull(
        (e) => e.value == apiNotificationsGetFilter,
      ) ??
      defaultValue ??
      enums.ApiNotificationsGetFilter.swaggerGeneratedUnknown;
}

enums.ApiNotificationsGetFilter? apiNotificationsGetFilterNullableFromJson(
  Object? apiNotificationsGetFilter, [
  enums.ApiNotificationsGetFilter? defaultValue,
]) {
  if (apiNotificationsGetFilter == null) {
    return null;
  }
  return enums.ApiNotificationsGetFilter.values.firstWhereOrNull(
        (e) => e.value == apiNotificationsGetFilter,
      ) ??
      defaultValue;
}

String apiNotificationsGetFilterExplodedListToJson(
  List<enums.ApiNotificationsGetFilter>? apiNotificationsGetFilter,
) {
  return apiNotificationsGetFilter?.map((e) => e.value!).join(',') ?? '';
}

List<String> apiNotificationsGetFilterListToJson(
  List<enums.ApiNotificationsGetFilter>? apiNotificationsGetFilter,
) {
  if (apiNotificationsGetFilter == null) {
    return [];
  }

  return apiNotificationsGetFilter.map((e) => e.value!).toList();
}

List<enums.ApiNotificationsGetFilter> apiNotificationsGetFilterListFromJson(
  List? apiNotificationsGetFilter, [
  List<enums.ApiNotificationsGetFilter>? defaultValue,
]) {
  if (apiNotificationsGetFilter == null) {
    return defaultValue ?? [];
  }

  return apiNotificationsGetFilter
      .map((e) => apiNotificationsGetFilterFromJson(e.toString()))
      .toList();
}

List<enums.ApiNotificationsGetFilter>?
apiNotificationsGetFilterNullableListFromJson(
  List? apiNotificationsGetFilter, [
  List<enums.ApiNotificationsGetFilter>? defaultValue,
]) {
  if (apiNotificationsGetFilter == null) {
    return defaultValue;
  }

  return apiNotificationsGetFilter
      .map((e) => apiNotificationsGetFilterFromJson(e.toString()))
      .toList();
}

String? apiNotificationsGetCategoryNullableToJson(
  enums.ApiNotificationsGetCategory? apiNotificationsGetCategory,
) {
  return apiNotificationsGetCategory?.value;
}

String? apiNotificationsGetCategoryToJson(
  enums.ApiNotificationsGetCategory apiNotificationsGetCategory,
) {
  return apiNotificationsGetCategory.value;
}

enums.ApiNotificationsGetCategory apiNotificationsGetCategoryFromJson(
  Object? apiNotificationsGetCategory, [
  enums.ApiNotificationsGetCategory? defaultValue,
]) {
  return enums.ApiNotificationsGetCategory.values.firstWhereOrNull(
        (e) => e.value == apiNotificationsGetCategory,
      ) ??
      defaultValue ??
      enums.ApiNotificationsGetCategory.swaggerGeneratedUnknown;
}

enums.ApiNotificationsGetCategory? apiNotificationsGetCategoryNullableFromJson(
  Object? apiNotificationsGetCategory, [
  enums.ApiNotificationsGetCategory? defaultValue,
]) {
  if (apiNotificationsGetCategory == null) {
    return null;
  }
  return enums.ApiNotificationsGetCategory.values.firstWhereOrNull(
        (e) => e.value == apiNotificationsGetCategory,
      ) ??
      defaultValue;
}

String apiNotificationsGetCategoryExplodedListToJson(
  List<enums.ApiNotificationsGetCategory>? apiNotificationsGetCategory,
) {
  return apiNotificationsGetCategory?.map((e) => e.value!).join(',') ?? '';
}

List<String> apiNotificationsGetCategoryListToJson(
  List<enums.ApiNotificationsGetCategory>? apiNotificationsGetCategory,
) {
  if (apiNotificationsGetCategory == null) {
    return [];
  }

  return apiNotificationsGetCategory.map((e) => e.value!).toList();
}

List<enums.ApiNotificationsGetCategory> apiNotificationsGetCategoryListFromJson(
  List? apiNotificationsGetCategory, [
  List<enums.ApiNotificationsGetCategory>? defaultValue,
]) {
  if (apiNotificationsGetCategory == null) {
    return defaultValue ?? [];
  }

  return apiNotificationsGetCategory
      .map((e) => apiNotificationsGetCategoryFromJson(e.toString()))
      .toList();
}

List<enums.ApiNotificationsGetCategory>?
apiNotificationsGetCategoryNullableListFromJson(
  List? apiNotificationsGetCategory, [
  List<enums.ApiNotificationsGetCategory>? defaultValue,
]) {
  if (apiNotificationsGetCategory == null) {
    return defaultValue;
  }

  return apiNotificationsGetCategory
      .map((e) => apiNotificationsGetCategoryFromJson(e.toString()))
      .toList();
}

String? apiTargetsTargetTypeTargetIdTagEditableGetTargetTypeNullableToJson(
  enums.ApiTargetsTargetTypeTargetIdTagEditableGetTargetType?
  apiTargetsTargetTypeTargetIdTagEditableGetTargetType,
) {
  return apiTargetsTargetTypeTargetIdTagEditableGetTargetType?.value;
}

String? apiTargetsTargetTypeTargetIdTagEditableGetTargetTypeToJson(
  enums.ApiTargetsTargetTypeTargetIdTagEditableGetTargetType
  apiTargetsTargetTypeTargetIdTagEditableGetTargetType,
) {
  return apiTargetsTargetTypeTargetIdTagEditableGetTargetType.value;
}

enums.ApiTargetsTargetTypeTargetIdTagEditableGetTargetType
apiTargetsTargetTypeTargetIdTagEditableGetTargetTypeFromJson(
  Object? apiTargetsTargetTypeTargetIdTagEditableGetTargetType, [
  enums.ApiTargetsTargetTypeTargetIdTagEditableGetTargetType? defaultValue,
]) {
  return enums.ApiTargetsTargetTypeTargetIdTagEditableGetTargetType.values
          .firstWhereOrNull(
            (e) =>
                e.value == apiTargetsTargetTypeTargetIdTagEditableGetTargetType,
          ) ??
      defaultValue ??
      enums
          .ApiTargetsTargetTypeTargetIdTagEditableGetTargetType
          .swaggerGeneratedUnknown;
}

enums.ApiTargetsTargetTypeTargetIdTagEditableGetTargetType?
apiTargetsTargetTypeTargetIdTagEditableGetTargetTypeNullableFromJson(
  Object? apiTargetsTargetTypeTargetIdTagEditableGetTargetType, [
  enums.ApiTargetsTargetTypeTargetIdTagEditableGetTargetType? defaultValue,
]) {
  if (apiTargetsTargetTypeTargetIdTagEditableGetTargetType == null) {
    return null;
  }
  return enums.ApiTargetsTargetTypeTargetIdTagEditableGetTargetType.values
          .firstWhereOrNull(
            (e) =>
                e.value == apiTargetsTargetTypeTargetIdTagEditableGetTargetType,
          ) ??
      defaultValue;
}

String apiTargetsTargetTypeTargetIdTagEditableGetTargetTypeExplodedListToJson(
  List<enums.ApiTargetsTargetTypeTargetIdTagEditableGetTargetType>?
  apiTargetsTargetTypeTargetIdTagEditableGetTargetType,
) {
  return apiTargetsTargetTypeTargetIdTagEditableGetTargetType
          ?.map((e) => e.value!)
          .join(',') ??
      '';
}

List<String> apiTargetsTargetTypeTargetIdTagEditableGetTargetTypeListToJson(
  List<enums.ApiTargetsTargetTypeTargetIdTagEditableGetTargetType>?
  apiTargetsTargetTypeTargetIdTagEditableGetTargetType,
) {
  if (apiTargetsTargetTypeTargetIdTagEditableGetTargetType == null) {
    return [];
  }

  return apiTargetsTargetTypeTargetIdTagEditableGetTargetType
      .map((e) => e.value!)
      .toList();
}

List<enums.ApiTargetsTargetTypeTargetIdTagEditableGetTargetType>
apiTargetsTargetTypeTargetIdTagEditableGetTargetTypeListFromJson(
  List? apiTargetsTargetTypeTargetIdTagEditableGetTargetType, [
  List<enums.ApiTargetsTargetTypeTargetIdTagEditableGetTargetType>?
  defaultValue,
]) {
  if (apiTargetsTargetTypeTargetIdTagEditableGetTargetType == null) {
    return defaultValue ?? [];
  }

  return apiTargetsTargetTypeTargetIdTagEditableGetTargetType
      .map(
        (e) => apiTargetsTargetTypeTargetIdTagEditableGetTargetTypeFromJson(
          e.toString(),
        ),
      )
      .toList();
}

List<enums.ApiTargetsTargetTypeTargetIdTagEditableGetTargetType>?
apiTargetsTargetTypeTargetIdTagEditableGetTargetTypeNullableListFromJson(
  List? apiTargetsTargetTypeTargetIdTagEditableGetTargetType, [
  List<enums.ApiTargetsTargetTypeTargetIdTagEditableGetTargetType>?
  defaultValue,
]) {
  if (apiTargetsTargetTypeTargetIdTagEditableGetTargetType == null) {
    return defaultValue;
  }

  return apiTargetsTargetTypeTargetIdTagEditableGetTargetType
      .map(
        (e) => apiTargetsTargetTypeTargetIdTagEditableGetTargetTypeFromJson(
          e.toString(),
        ),
      )
      .toList();
}

String? apiTargetsTargetTypeTargetIdTagsGetTargetTypeNullableToJson(
  enums.ApiTargetsTargetTypeTargetIdTagsGetTargetType?
  apiTargetsTargetTypeTargetIdTagsGetTargetType,
) {
  return apiTargetsTargetTypeTargetIdTagsGetTargetType?.value;
}

String? apiTargetsTargetTypeTargetIdTagsGetTargetTypeToJson(
  enums.ApiTargetsTargetTypeTargetIdTagsGetTargetType
  apiTargetsTargetTypeTargetIdTagsGetTargetType,
) {
  return apiTargetsTargetTypeTargetIdTagsGetTargetType.value;
}

enums.ApiTargetsTargetTypeTargetIdTagsGetTargetType
apiTargetsTargetTypeTargetIdTagsGetTargetTypeFromJson(
  Object? apiTargetsTargetTypeTargetIdTagsGetTargetType, [
  enums.ApiTargetsTargetTypeTargetIdTagsGetTargetType? defaultValue,
]) {
  return enums.ApiTargetsTargetTypeTargetIdTagsGetTargetType.values
          .firstWhereOrNull(
            (e) => e.value == apiTargetsTargetTypeTargetIdTagsGetTargetType,
          ) ??
      defaultValue ??
      enums
          .ApiTargetsTargetTypeTargetIdTagsGetTargetType
          .swaggerGeneratedUnknown;
}

enums.ApiTargetsTargetTypeTargetIdTagsGetTargetType?
apiTargetsTargetTypeTargetIdTagsGetTargetTypeNullableFromJson(
  Object? apiTargetsTargetTypeTargetIdTagsGetTargetType, [
  enums.ApiTargetsTargetTypeTargetIdTagsGetTargetType? defaultValue,
]) {
  if (apiTargetsTargetTypeTargetIdTagsGetTargetType == null) {
    return null;
  }
  return enums.ApiTargetsTargetTypeTargetIdTagsGetTargetType.values
          .firstWhereOrNull(
            (e) => e.value == apiTargetsTargetTypeTargetIdTagsGetTargetType,
          ) ??
      defaultValue;
}

String apiTargetsTargetTypeTargetIdTagsGetTargetTypeExplodedListToJson(
  List<enums.ApiTargetsTargetTypeTargetIdTagsGetTargetType>?
  apiTargetsTargetTypeTargetIdTagsGetTargetType,
) {
  return apiTargetsTargetTypeTargetIdTagsGetTargetType
          ?.map((e) => e.value!)
          .join(',') ??
      '';
}

List<String> apiTargetsTargetTypeTargetIdTagsGetTargetTypeListToJson(
  List<enums.ApiTargetsTargetTypeTargetIdTagsGetTargetType>?
  apiTargetsTargetTypeTargetIdTagsGetTargetType,
) {
  if (apiTargetsTargetTypeTargetIdTagsGetTargetType == null) {
    return [];
  }

  return apiTargetsTargetTypeTargetIdTagsGetTargetType
      .map((e) => e.value!)
      .toList();
}

List<enums.ApiTargetsTargetTypeTargetIdTagsGetTargetType>
apiTargetsTargetTypeTargetIdTagsGetTargetTypeListFromJson(
  List? apiTargetsTargetTypeTargetIdTagsGetTargetType, [
  List<enums.ApiTargetsTargetTypeTargetIdTagsGetTargetType>? defaultValue,
]) {
  if (apiTargetsTargetTypeTargetIdTagsGetTargetType == null) {
    return defaultValue ?? [];
  }

  return apiTargetsTargetTypeTargetIdTagsGetTargetType
      .map(
        (e) =>
            apiTargetsTargetTypeTargetIdTagsGetTargetTypeFromJson(e.toString()),
      )
      .toList();
}

List<enums.ApiTargetsTargetTypeTargetIdTagsGetTargetType>?
apiTargetsTargetTypeTargetIdTagsGetTargetTypeNullableListFromJson(
  List? apiTargetsTargetTypeTargetIdTagsGetTargetType, [
  List<enums.ApiTargetsTargetTypeTargetIdTagsGetTargetType>? defaultValue,
]) {
  if (apiTargetsTargetTypeTargetIdTagsGetTargetType == null) {
    return defaultValue;
  }

  return apiTargetsTargetTypeTargetIdTagsGetTargetType
      .map(
        (e) =>
            apiTargetsTargetTypeTargetIdTagsGetTargetTypeFromJson(e.toString()),
      )
      .toList();
}

String? apiTargetsTargetTypeTargetIdTagsOrderPutTargetTypeNullableToJson(
  enums.ApiTargetsTargetTypeTargetIdTagsOrderPutTargetType?
  apiTargetsTargetTypeTargetIdTagsOrderPutTargetType,
) {
  return apiTargetsTargetTypeTargetIdTagsOrderPutTargetType?.value;
}

String? apiTargetsTargetTypeTargetIdTagsOrderPutTargetTypeToJson(
  enums.ApiTargetsTargetTypeTargetIdTagsOrderPutTargetType
  apiTargetsTargetTypeTargetIdTagsOrderPutTargetType,
) {
  return apiTargetsTargetTypeTargetIdTagsOrderPutTargetType.value;
}

enums.ApiTargetsTargetTypeTargetIdTagsOrderPutTargetType
apiTargetsTargetTypeTargetIdTagsOrderPutTargetTypeFromJson(
  Object? apiTargetsTargetTypeTargetIdTagsOrderPutTargetType, [
  enums.ApiTargetsTargetTypeTargetIdTagsOrderPutTargetType? defaultValue,
]) {
  return enums.ApiTargetsTargetTypeTargetIdTagsOrderPutTargetType.values
          .firstWhereOrNull(
            (e) =>
                e.value == apiTargetsTargetTypeTargetIdTagsOrderPutTargetType,
          ) ??
      defaultValue ??
      enums
          .ApiTargetsTargetTypeTargetIdTagsOrderPutTargetType
          .swaggerGeneratedUnknown;
}

enums.ApiTargetsTargetTypeTargetIdTagsOrderPutTargetType?
apiTargetsTargetTypeTargetIdTagsOrderPutTargetTypeNullableFromJson(
  Object? apiTargetsTargetTypeTargetIdTagsOrderPutTargetType, [
  enums.ApiTargetsTargetTypeTargetIdTagsOrderPutTargetType? defaultValue,
]) {
  if (apiTargetsTargetTypeTargetIdTagsOrderPutTargetType == null) {
    return null;
  }
  return enums.ApiTargetsTargetTypeTargetIdTagsOrderPutTargetType.values
          .firstWhereOrNull(
            (e) =>
                e.value == apiTargetsTargetTypeTargetIdTagsOrderPutTargetType,
          ) ??
      defaultValue;
}

String apiTargetsTargetTypeTargetIdTagsOrderPutTargetTypeExplodedListToJson(
  List<enums.ApiTargetsTargetTypeTargetIdTagsOrderPutTargetType>?
  apiTargetsTargetTypeTargetIdTagsOrderPutTargetType,
) {
  return apiTargetsTargetTypeTargetIdTagsOrderPutTargetType
          ?.map((e) => e.value!)
          .join(',') ??
      '';
}

List<String> apiTargetsTargetTypeTargetIdTagsOrderPutTargetTypeListToJson(
  List<enums.ApiTargetsTargetTypeTargetIdTagsOrderPutTargetType>?
  apiTargetsTargetTypeTargetIdTagsOrderPutTargetType,
) {
  if (apiTargetsTargetTypeTargetIdTagsOrderPutTargetType == null) {
    return [];
  }

  return apiTargetsTargetTypeTargetIdTagsOrderPutTargetType
      .map((e) => e.value!)
      .toList();
}

List<enums.ApiTargetsTargetTypeTargetIdTagsOrderPutTargetType>
apiTargetsTargetTypeTargetIdTagsOrderPutTargetTypeListFromJson(
  List? apiTargetsTargetTypeTargetIdTagsOrderPutTargetType, [
  List<enums.ApiTargetsTargetTypeTargetIdTagsOrderPutTargetType>? defaultValue,
]) {
  if (apiTargetsTargetTypeTargetIdTagsOrderPutTargetType == null) {
    return defaultValue ?? [];
  }

  return apiTargetsTargetTypeTargetIdTagsOrderPutTargetType
      .map(
        (e) => apiTargetsTargetTypeTargetIdTagsOrderPutTargetTypeFromJson(
          e.toString(),
        ),
      )
      .toList();
}

List<enums.ApiTargetsTargetTypeTargetIdTagsOrderPutTargetType>?
apiTargetsTargetTypeTargetIdTagsOrderPutTargetTypeNullableListFromJson(
  List? apiTargetsTargetTypeTargetIdTagsOrderPutTargetType, [
  List<enums.ApiTargetsTargetTypeTargetIdTagsOrderPutTargetType>? defaultValue,
]) {
  if (apiTargetsTargetTypeTargetIdTagsOrderPutTargetType == null) {
    return defaultValue;
  }

  return apiTargetsTargetTypeTargetIdTagsOrderPutTargetType
      .map(
        (e) => apiTargetsTargetTypeTargetIdTagsOrderPutTargetTypeFromJson(
          e.toString(),
        ),
      )
      .toList();
}

String? apiTargetsTargetTypeTargetIdTagsTagIdDeleteTargetTypeNullableToJson(
  enums.ApiTargetsTargetTypeTargetIdTagsTagIdDeleteTargetType?
  apiTargetsTargetTypeTargetIdTagsTagIdDeleteTargetType,
) {
  return apiTargetsTargetTypeTargetIdTagsTagIdDeleteTargetType?.value;
}

String? apiTargetsTargetTypeTargetIdTagsTagIdDeleteTargetTypeToJson(
  enums.ApiTargetsTargetTypeTargetIdTagsTagIdDeleteTargetType
  apiTargetsTargetTypeTargetIdTagsTagIdDeleteTargetType,
) {
  return apiTargetsTargetTypeTargetIdTagsTagIdDeleteTargetType.value;
}

enums.ApiTargetsTargetTypeTargetIdTagsTagIdDeleteTargetType
apiTargetsTargetTypeTargetIdTagsTagIdDeleteTargetTypeFromJson(
  Object? apiTargetsTargetTypeTargetIdTagsTagIdDeleteTargetType, [
  enums.ApiTargetsTargetTypeTargetIdTagsTagIdDeleteTargetType? defaultValue,
]) {
  return enums.ApiTargetsTargetTypeTargetIdTagsTagIdDeleteTargetType.values
          .firstWhereOrNull(
            (e) =>
                e.value ==
                apiTargetsTargetTypeTargetIdTagsTagIdDeleteTargetType,
          ) ??
      defaultValue ??
      enums
          .ApiTargetsTargetTypeTargetIdTagsTagIdDeleteTargetType
          .swaggerGeneratedUnknown;
}

enums.ApiTargetsTargetTypeTargetIdTagsTagIdDeleteTargetType?
apiTargetsTargetTypeTargetIdTagsTagIdDeleteTargetTypeNullableFromJson(
  Object? apiTargetsTargetTypeTargetIdTagsTagIdDeleteTargetType, [
  enums.ApiTargetsTargetTypeTargetIdTagsTagIdDeleteTargetType? defaultValue,
]) {
  if (apiTargetsTargetTypeTargetIdTagsTagIdDeleteTargetType == null) {
    return null;
  }
  return enums.ApiTargetsTargetTypeTargetIdTagsTagIdDeleteTargetType.values
          .firstWhereOrNull(
            (e) =>
                e.value ==
                apiTargetsTargetTypeTargetIdTagsTagIdDeleteTargetType,
          ) ??
      defaultValue;
}

String apiTargetsTargetTypeTargetIdTagsTagIdDeleteTargetTypeExplodedListToJson(
  List<enums.ApiTargetsTargetTypeTargetIdTagsTagIdDeleteTargetType>?
  apiTargetsTargetTypeTargetIdTagsTagIdDeleteTargetType,
) {
  return apiTargetsTargetTypeTargetIdTagsTagIdDeleteTargetType
          ?.map((e) => e.value!)
          .join(',') ??
      '';
}

List<String> apiTargetsTargetTypeTargetIdTagsTagIdDeleteTargetTypeListToJson(
  List<enums.ApiTargetsTargetTypeTargetIdTagsTagIdDeleteTargetType>?
  apiTargetsTargetTypeTargetIdTagsTagIdDeleteTargetType,
) {
  if (apiTargetsTargetTypeTargetIdTagsTagIdDeleteTargetType == null) {
    return [];
  }

  return apiTargetsTargetTypeTargetIdTagsTagIdDeleteTargetType
      .map((e) => e.value!)
      .toList();
}

List<enums.ApiTargetsTargetTypeTargetIdTagsTagIdDeleteTargetType>
apiTargetsTargetTypeTargetIdTagsTagIdDeleteTargetTypeListFromJson(
  List? apiTargetsTargetTypeTargetIdTagsTagIdDeleteTargetType, [
  List<enums.ApiTargetsTargetTypeTargetIdTagsTagIdDeleteTargetType>?
  defaultValue,
]) {
  if (apiTargetsTargetTypeTargetIdTagsTagIdDeleteTargetType == null) {
    return defaultValue ?? [];
  }

  return apiTargetsTargetTypeTargetIdTagsTagIdDeleteTargetType
      .map(
        (e) => apiTargetsTargetTypeTargetIdTagsTagIdDeleteTargetTypeFromJson(
          e.toString(),
        ),
      )
      .toList();
}

List<enums.ApiTargetsTargetTypeTargetIdTagsTagIdDeleteTargetType>?
apiTargetsTargetTypeTargetIdTagsTagIdDeleteTargetTypeNullableListFromJson(
  List? apiTargetsTargetTypeTargetIdTagsTagIdDeleteTargetType, [
  List<enums.ApiTargetsTargetTypeTargetIdTagsTagIdDeleteTargetType>?
  defaultValue,
]) {
  if (apiTargetsTargetTypeTargetIdTagsTagIdDeleteTargetType == null) {
    return defaultValue;
  }

  return apiTargetsTargetTypeTargetIdTagsTagIdDeleteTargetType
      .map(
        (e) => apiTargetsTargetTypeTargetIdTagsTagIdDeleteTargetTypeFromJson(
          e.toString(),
        ),
      )
      .toList();
}

String? apiTargetsTargetTypeTargetIdTagsTagIdPutTargetTypeNullableToJson(
  enums.ApiTargetsTargetTypeTargetIdTagsTagIdPutTargetType?
  apiTargetsTargetTypeTargetIdTagsTagIdPutTargetType,
) {
  return apiTargetsTargetTypeTargetIdTagsTagIdPutTargetType?.value;
}

String? apiTargetsTargetTypeTargetIdTagsTagIdPutTargetTypeToJson(
  enums.ApiTargetsTargetTypeTargetIdTagsTagIdPutTargetType
  apiTargetsTargetTypeTargetIdTagsTagIdPutTargetType,
) {
  return apiTargetsTargetTypeTargetIdTagsTagIdPutTargetType.value;
}

enums.ApiTargetsTargetTypeTargetIdTagsTagIdPutTargetType
apiTargetsTargetTypeTargetIdTagsTagIdPutTargetTypeFromJson(
  Object? apiTargetsTargetTypeTargetIdTagsTagIdPutTargetType, [
  enums.ApiTargetsTargetTypeTargetIdTagsTagIdPutTargetType? defaultValue,
]) {
  return enums.ApiTargetsTargetTypeTargetIdTagsTagIdPutTargetType.values
          .firstWhereOrNull(
            (e) =>
                e.value == apiTargetsTargetTypeTargetIdTagsTagIdPutTargetType,
          ) ??
      defaultValue ??
      enums
          .ApiTargetsTargetTypeTargetIdTagsTagIdPutTargetType
          .swaggerGeneratedUnknown;
}

enums.ApiTargetsTargetTypeTargetIdTagsTagIdPutTargetType?
apiTargetsTargetTypeTargetIdTagsTagIdPutTargetTypeNullableFromJson(
  Object? apiTargetsTargetTypeTargetIdTagsTagIdPutTargetType, [
  enums.ApiTargetsTargetTypeTargetIdTagsTagIdPutTargetType? defaultValue,
]) {
  if (apiTargetsTargetTypeTargetIdTagsTagIdPutTargetType == null) {
    return null;
  }
  return enums.ApiTargetsTargetTypeTargetIdTagsTagIdPutTargetType.values
          .firstWhereOrNull(
            (e) =>
                e.value == apiTargetsTargetTypeTargetIdTagsTagIdPutTargetType,
          ) ??
      defaultValue;
}

String apiTargetsTargetTypeTargetIdTagsTagIdPutTargetTypeExplodedListToJson(
  List<enums.ApiTargetsTargetTypeTargetIdTagsTagIdPutTargetType>?
  apiTargetsTargetTypeTargetIdTagsTagIdPutTargetType,
) {
  return apiTargetsTargetTypeTargetIdTagsTagIdPutTargetType
          ?.map((e) => e.value!)
          .join(',') ??
      '';
}

List<String> apiTargetsTargetTypeTargetIdTagsTagIdPutTargetTypeListToJson(
  List<enums.ApiTargetsTargetTypeTargetIdTagsTagIdPutTargetType>?
  apiTargetsTargetTypeTargetIdTagsTagIdPutTargetType,
) {
  if (apiTargetsTargetTypeTargetIdTagsTagIdPutTargetType == null) {
    return [];
  }

  return apiTargetsTargetTypeTargetIdTagsTagIdPutTargetType
      .map((e) => e.value!)
      .toList();
}

List<enums.ApiTargetsTargetTypeTargetIdTagsTagIdPutTargetType>
apiTargetsTargetTypeTargetIdTagsTagIdPutTargetTypeListFromJson(
  List? apiTargetsTargetTypeTargetIdTagsTagIdPutTargetType, [
  List<enums.ApiTargetsTargetTypeTargetIdTagsTagIdPutTargetType>? defaultValue,
]) {
  if (apiTargetsTargetTypeTargetIdTagsTagIdPutTargetType == null) {
    return defaultValue ?? [];
  }

  return apiTargetsTargetTypeTargetIdTagsTagIdPutTargetType
      .map(
        (e) => apiTargetsTargetTypeTargetIdTagsTagIdPutTargetTypeFromJson(
          e.toString(),
        ),
      )
      .toList();
}

List<enums.ApiTargetsTargetTypeTargetIdTagsTagIdPutTargetType>?
apiTargetsTargetTypeTargetIdTagsTagIdPutTargetTypeNullableListFromJson(
  List? apiTargetsTargetTypeTargetIdTagsTagIdPutTargetType, [
  List<enums.ApiTargetsTargetTypeTargetIdTagsTagIdPutTargetType>? defaultValue,
]) {
  if (apiTargetsTargetTypeTargetIdTagsTagIdPutTargetType == null) {
    return defaultValue;
  }

  return apiTargetsTargetTypeTargetIdTagsTagIdPutTargetType
      .map(
        (e) => apiTargetsTargetTypeTargetIdTagsTagIdPutTargetTypeFromJson(
          e.toString(),
        ),
      )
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
