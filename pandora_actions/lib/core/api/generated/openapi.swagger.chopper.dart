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
  Future<Response<ApiResponsePageResultDepartmentSummary>> _apiDepartmentsGet({
    String? name,
    int? page,
    int? size,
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
  }) {
    final Uri $url = Uri.parse('/api/departments');
    final Map<String, dynamic> $params = <String, dynamic>{
      'name': name,
      'page': page,
      'size': size,
    };
    final Request $request = Request(
      'GET',
      $url,
      client.baseUrl,
      parameters: $params,
      tag: swaggerMetaData,
    );
    return client.send<
      ApiResponsePageResultDepartmentSummary,
      ApiResponsePageResultDepartmentSummary
    >($request);
  }

  @override
  Future<Response<ApiResponseDepartmentDetail>> _apiDepartmentsPost({
    required CreateDepartmentRequest? body,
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
  }) {
    final Uri $url = Uri.parse('/api/departments');
    final $body = body;
    final Request $request = Request(
      'POST',
      $url,
      client.baseUrl,
      body: $body,
      tag: swaggerMetaData,
    );
    return client
        .send<ApiResponseDepartmentDetail, ApiResponseDepartmentDetail>(
          $request,
        );
  }

  @override
  Future<Response<ApiResponseCountResult>> _apiDepartmentsCountGet({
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
  }) {
    final Uri $url = Uri.parse('/api/departments/count');
    final Request $request = Request(
      'GET',
      $url,
      client.baseUrl,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseCountResult, ApiResponseCountResult>(
      $request,
    );
  }

  @override
  Future<Response<ApiResponseVoid>> _apiDepartmentsDeptIdDelete({
    required int? deptId,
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
  }) {
    final Uri $url = Uri.parse('/api/departments/${deptId}');
    final Request $request = Request(
      'DELETE',
      $url,
      client.baseUrl,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseVoid, ApiResponseVoid>($request);
  }

  @override
  Future<Response<ApiResponseDepartmentDetail>> _apiDepartmentsDeptIdGet({
    required int? deptId,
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
  }) {
    final Uri $url = Uri.parse('/api/departments/${deptId}');
    final Request $request = Request(
      'GET',
      $url,
      client.baseUrl,
      tag: swaggerMetaData,
    );
    return client
        .send<ApiResponseDepartmentDetail, ApiResponseDepartmentDetail>(
          $request,
        );
  }

  @override
  Future<Response<ApiResponseDepartmentDetail>> _apiDepartmentsDeptIdPut({
    required int? deptId,
    required UpdateDepartmentRequest? body,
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
  }) {
    final Uri $url = Uri.parse('/api/departments/${deptId}');
    final $body = body;
    final Request $request = Request(
      'PUT',
      $url,
      client.baseUrl,
      body: $body,
      tag: swaggerMetaData,
    );
    return client
        .send<ApiResponseDepartmentDetail, ApiResponseDepartmentDetail>(
          $request,
        );
  }

  @override
  Future<Response<ApiResponsePageResultTeamSummary>> _apiTeamsGet({
    String? name,
    int? page,
    int? size,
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
  }) {
    final Uri $url = Uri.parse('/api/teams');
    final Map<String, dynamic> $params = <String, dynamic>{
      'name': name,
      'page': page,
      'size': size,
    };
    final Request $request = Request(
      'GET',
      $url,
      client.baseUrl,
      parameters: $params,
      tag: swaggerMetaData,
    );
    return client.send<
      ApiResponsePageResultTeamSummary,
      ApiResponsePageResultTeamSummary
    >($request);
  }

  @override
  Future<Response<ApiResponseTeamDetail>> _apiTeamsPost({
    required CreateTeamRequest? body,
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
  }) {
    final Uri $url = Uri.parse('/api/teams');
    final $body = body;
    final Request $request = Request(
      'POST',
      $url,
      client.baseUrl,
      body: $body,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseTeamDetail, ApiResponseTeamDetail>($request);
  }

  @override
  Future<Response<ApiResponseCountResult>> _apiTeamsCountGet({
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
  }) {
    final Uri $url = Uri.parse('/api/teams/count');
    final Request $request = Request(
      'GET',
      $url,
      client.baseUrl,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseCountResult, ApiResponseCountResult>(
      $request,
    );
  }

  @override
  Future<Response<ApiResponseVoid>> _apiTeamsTeamIdDelete({
    required int? teamId,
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
  }) {
    final Uri $url = Uri.parse('/api/teams/${teamId}');
    final Request $request = Request(
      'DELETE',
      $url,
      client.baseUrl,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseVoid, ApiResponseVoid>($request);
  }

  @override
  Future<Response<ApiResponseTeamDetail>> _apiTeamsTeamIdGet({
    required int? teamId,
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
  }) {
    final Uri $url = Uri.parse('/api/teams/${teamId}');
    final Request $request = Request(
      'GET',
      $url,
      client.baseUrl,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseTeamDetail, ApiResponseTeamDetail>($request);
  }

  @override
  Future<Response<ApiResponseTeamDetail>> _apiTeamsTeamIdPut({
    required int? teamId,
    required UpdateTeamRequest? body,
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
  }) {
    final Uri $url = Uri.parse('/api/teams/${teamId}');
    final $body = body;
    final Request $request = Request(
      'PUT',
      $url,
      client.baseUrl,
      body: $body,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseTeamDetail, ApiResponseTeamDetail>($request);
  }

  @override
  Future<Response<ApiResponseVoid>> _apiUserDepartmentsDelete({
    int? userId,
    int? deptId,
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
  }) {
    final Uri $url = Uri.parse('/api/user-departments');
    final Map<String, dynamic> $params = <String, dynamic>{
      'userId': userId,
      'deptId': deptId,
    };
    final Request $request = Request(
      'DELETE',
      $url,
      client.baseUrl,
      parameters: $params,
      tag: swaggerMetaData,
    );
    return client.send<ApiResponseVoid, ApiResponseVoid>($request);
  }

  @override
  Future<Response<ApiResponseListUserDepartmentEntry>> _apiUserDepartmentsGet({
    int? userId,
    int? deptId,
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
  }) {
    final Uri $url = Uri.parse('/api/user-departments');
    final Map<String, dynamic> $params = <String, dynamic>{
      'userId': userId,
      'deptId': deptId,
    };
    final Request $request = Request(
      'GET',
      $url,
      client.baseUrl,
      parameters: $params,
      tag: swaggerMetaData,
    );
    return client.send<
      ApiResponseListUserDepartmentEntry,
      ApiResponseListUserDepartmentEntry
    >($request);
  }

  @override
  Future<Response<ApiResponseUserDepartmentEntry>> _apiUserDepartmentsPost({
    required CreateUserDepartmentRequest? body,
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
  }) {
    final Uri $url = Uri.parse('/api/user-departments');
    final $body = body;
    final Request $request = Request(
      'POST',
      $url,
      client.baseUrl,
      body: $body,
      tag: swaggerMetaData,
    );
    return client
        .send<ApiResponseUserDepartmentEntry, ApiResponseUserDepartmentEntry>(
          $request,
        );
  }
}
