// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'openapi.swagger.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ApiError _$ApiErrorFromJson(Map<String, dynamic> json) => ApiError(
  code: json['code'] as String?,
  fields: json['fields'] as Map<String, dynamic>?,
  message: json['message'] as String?,
);

Map<String, dynamic> _$ApiErrorToJson(ApiError instance) => <String, dynamic>{
  'code': instance.code,
  'fields': instance.fields,
  'message': instance.message,
};

ApiResponseCountResult _$ApiResponseCountResultFromJson(
  Map<String, dynamic> json,
) => ApiResponseCountResult(
  data: json['data'] == null
      ? null
      : CountResult.fromJson(json['data'] as Map<String, dynamic>),
  error: json['error'] == null
      ? null
      : ApiError.fromJson(json['error'] as Map<String, dynamic>),
  success: json['success'] as bool?,
);

Map<String, dynamic> _$ApiResponseCountResultToJson(
  ApiResponseCountResult instance,
) => <String, dynamic>{
  'data': instance.data?.toJson(),
  'error': instance.error?.toJson(),
  'success': instance.success,
};

ApiResponseDepartmentDetail _$ApiResponseDepartmentDetailFromJson(
  Map<String, dynamic> json,
) => ApiResponseDepartmentDetail(
  data: json['data'] == null
      ? null
      : DepartmentDetail.fromJson(json['data'] as Map<String, dynamic>),
  error: json['error'] == null
      ? null
      : ApiError.fromJson(json['error'] as Map<String, dynamic>),
  success: json['success'] as bool?,
);

Map<String, dynamic> _$ApiResponseDepartmentDetailToJson(
  ApiResponseDepartmentDetail instance,
) => <String, dynamic>{
  'data': instance.data?.toJson(),
  'error': instance.error?.toJson(),
  'success': instance.success,
};

ApiResponseListUserDepartmentEntry _$ApiResponseListUserDepartmentEntryFromJson(
  Map<String, dynamic> json,
) => ApiResponseListUserDepartmentEntry(
  data:
      (json['data'] as List<dynamic>?)
          ?.map((e) => UserDepartmentEntry.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
  error: json['error'] == null
      ? null
      : ApiError.fromJson(json['error'] as Map<String, dynamic>),
  success: json['success'] as bool?,
);

Map<String, dynamic> _$ApiResponseListUserDepartmentEntryToJson(
  ApiResponseListUserDepartmentEntry instance,
) => <String, dynamic>{
  'data': instance.data?.map((e) => e.toJson()).toList(),
  'error': instance.error?.toJson(),
  'success': instance.success,
};

ApiResponsePageResultDepartmentSummary
_$ApiResponsePageResultDepartmentSummaryFromJson(Map<String, dynamic> json) =>
    ApiResponsePageResultDepartmentSummary(
      data: json['data'] == null
          ? null
          : PageResultDepartmentSummary.fromJson(
              json['data'] as Map<String, dynamic>,
            ),
      error: json['error'] == null
          ? null
          : ApiError.fromJson(json['error'] as Map<String, dynamic>),
      success: json['success'] as bool?,
    );

Map<String, dynamic> _$ApiResponsePageResultDepartmentSummaryToJson(
  ApiResponsePageResultDepartmentSummary instance,
) => <String, dynamic>{
  'data': instance.data?.toJson(),
  'error': instance.error?.toJson(),
  'success': instance.success,
};

ApiResponsePageResultTeamSummary _$ApiResponsePageResultTeamSummaryFromJson(
  Map<String, dynamic> json,
) => ApiResponsePageResultTeamSummary(
  data: json['data'] == null
      ? null
      : PageResultTeamSummary.fromJson(json['data'] as Map<String, dynamic>),
  error: json['error'] == null
      ? null
      : ApiError.fromJson(json['error'] as Map<String, dynamic>),
  success: json['success'] as bool?,
);

Map<String, dynamic> _$ApiResponsePageResultTeamSummaryToJson(
  ApiResponsePageResultTeamSummary instance,
) => <String, dynamic>{
  'data': instance.data?.toJson(),
  'error': instance.error?.toJson(),
  'success': instance.success,
};

ApiResponseTeamDetail _$ApiResponseTeamDetailFromJson(
  Map<String, dynamic> json,
) => ApiResponseTeamDetail(
  data: json['data'] == null
      ? null
      : TeamDetail.fromJson(json['data'] as Map<String, dynamic>),
  error: json['error'] == null
      ? null
      : ApiError.fromJson(json['error'] as Map<String, dynamic>),
  success: json['success'] as bool?,
);

Map<String, dynamic> _$ApiResponseTeamDetailToJson(
  ApiResponseTeamDetail instance,
) => <String, dynamic>{
  'data': instance.data?.toJson(),
  'error': instance.error?.toJson(),
  'success': instance.success,
};

ApiResponseUserDepartmentEntry _$ApiResponseUserDepartmentEntryFromJson(
  Map<String, dynamic> json,
) => ApiResponseUserDepartmentEntry(
  data: json['data'] == null
      ? null
      : UserDepartmentEntry.fromJson(json['data'] as Map<String, dynamic>),
  error: json['error'] == null
      ? null
      : ApiError.fromJson(json['error'] as Map<String, dynamic>),
  success: json['success'] as bool?,
);

Map<String, dynamic> _$ApiResponseUserDepartmentEntryToJson(
  ApiResponseUserDepartmentEntry instance,
) => <String, dynamic>{
  'data': instance.data?.toJson(),
  'error': instance.error?.toJson(),
  'success': instance.success,
};

ApiResponseVoid _$ApiResponseVoidFromJson(Map<String, dynamic> json) =>
    ApiResponseVoid(
      data: json['data'],
      error: json['error'] == null
          ? null
          : ApiError.fromJson(json['error'] as Map<String, dynamic>),
      success: json['success'] as bool?,
    );

Map<String, dynamic> _$ApiResponseVoidToJson(ApiResponseVoid instance) =>
    <String, dynamic>{
      'data': instance.data,
      'error': instance.error?.toJson(),
      'success': instance.success,
    };

CountResult _$CountResultFromJson(Map<String, dynamic> json) =>
    CountResult(count: (json['count'] as num?)?.toInt());

Map<String, dynamic> _$CountResultToJson(CountResult instance) =>
    <String, dynamic>{'count': instance.count};

CreateDepartmentRequest _$CreateDepartmentRequestFromJson(
  Map<String, dynamic> json,
) => CreateDepartmentRequest(
  deptName: json['deptName'] as String,
  leaderId: (json['leaderId'] as num?)?.toInt(),
);

Map<String, dynamic> _$CreateDepartmentRequestToJson(
  CreateDepartmentRequest instance,
) => <String, dynamic>{
  'deptName': instance.deptName,
  'leaderId': instance.leaderId,
};

CreateTeamRequest _$CreateTeamRequestFromJson(Map<String, dynamic> json) =>
    CreateTeamRequest(
      deptId: (json['deptId'] as num?)?.toInt(),
      leaderId: (json['leaderId'] as num?)?.toInt(),
      teamName: json['teamName'] as String,
    );

Map<String, dynamic> _$CreateTeamRequestToJson(CreateTeamRequest instance) =>
    <String, dynamic>{
      'deptId': instance.deptId,
      'leaderId': instance.leaderId,
      'teamName': instance.teamName,
    };

CreateUserDepartmentRequest _$CreateUserDepartmentRequestFromJson(
  Map<String, dynamic> json,
) => CreateUserDepartmentRequest(
  deptId: (json['deptId'] as num?)?.toInt(),
  userId: (json['userId'] as num?)?.toInt(),
);

Map<String, dynamic> _$CreateUserDepartmentRequestToJson(
  CreateUserDepartmentRequest instance,
) => <String, dynamic>{'deptId': instance.deptId, 'userId': instance.userId};

DepartmentDetail _$DepartmentDetailFromJson(Map<String, dynamic> json) =>
    DepartmentDetail(
      createdAt: json['createdAt'] == null
          ? null
          : DateTime.parse(json['createdAt'] as String),
      deptId: (json['deptId'] as num?)?.toInt(),
      deptName: json['deptName'] as String?,
      leaderId: (json['leaderId'] as num?)?.toInt(),
      leaderName: json['leaderName'] as String?,
      status: json['status'] as String?,
    );

Map<String, dynamic> _$DepartmentDetailToJson(DepartmentDetail instance) =>
    <String, dynamic>{
      'createdAt': instance.createdAt?.toIso8601String(),
      'deptId': instance.deptId,
      'deptName': instance.deptName,
      'leaderId': instance.leaderId,
      'leaderName': instance.leaderName,
      'status': instance.status,
    };

DepartmentSummary _$DepartmentSummaryFromJson(Map<String, dynamic> json) =>
    DepartmentSummary(
      deptId: (json['deptId'] as num?)?.toInt(),
      deptName: json['deptName'] as String?,
      leaderId: (json['leaderId'] as num?)?.toInt(),
    );

Map<String, dynamic> _$DepartmentSummaryToJson(DepartmentSummary instance) =>
    <String, dynamic>{
      'deptId': instance.deptId,
      'deptName': instance.deptName,
      'leaderId': instance.leaderId,
    };

PageResultDepartmentSummary _$PageResultDepartmentSummaryFromJson(
  Map<String, dynamic> json,
) => PageResultDepartmentSummary(
  hasNext: json['hasNext'] as bool?,
  items:
      (json['items'] as List<dynamic>?)
          ?.map((e) => DepartmentSummary.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
  page: (json['page'] as num?)?.toInt(),
  size: (json['size'] as num?)?.toInt(),
  total: (json['total'] as num?)?.toInt(),
);

Map<String, dynamic> _$PageResultDepartmentSummaryToJson(
  PageResultDepartmentSummary instance,
) => <String, dynamic>{
  'hasNext': instance.hasNext,
  'items': instance.items?.map((e) => e.toJson()).toList(),
  'page': instance.page,
  'size': instance.size,
  'total': instance.total,
};

PageResultTeamSummary _$PageResultTeamSummaryFromJson(
  Map<String, dynamic> json,
) => PageResultTeamSummary(
  hasNext: json['hasNext'] as bool?,
  items:
      (json['items'] as List<dynamic>?)
          ?.map((e) => TeamSummary.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
  page: (json['page'] as num?)?.toInt(),
  size: (json['size'] as num?)?.toInt(),
  total: (json['total'] as num?)?.toInt(),
);

Map<String, dynamic> _$PageResultTeamSummaryToJson(
  PageResultTeamSummary instance,
) => <String, dynamic>{
  'hasNext': instance.hasNext,
  'items': instance.items?.map((e) => e.toJson()).toList(),
  'page': instance.page,
  'size': instance.size,
  'total': instance.total,
};

TeamDetail _$TeamDetailFromJson(Map<String, dynamic> json) => TeamDetail(
  createdAt: json['createdAt'] == null
      ? null
      : DateTime.parse(json['createdAt'] as String),
  deptId: (json['deptId'] as num?)?.toInt(),
  deptName: json['deptName'] as String?,
  leaderId: (json['leaderId'] as num?)?.toInt(),
  leaderName: json['leaderName'] as String?,
  status: json['status'] as String?,
  teamId: (json['teamId'] as num?)?.toInt(),
  teamName: json['teamName'] as String?,
);

Map<String, dynamic> _$TeamDetailToJson(TeamDetail instance) =>
    <String, dynamic>{
      'createdAt': instance.createdAt?.toIso8601String(),
      'deptId': instance.deptId,
      'deptName': instance.deptName,
      'leaderId': instance.leaderId,
      'leaderName': instance.leaderName,
      'status': instance.status,
      'teamId': instance.teamId,
      'teamName': instance.teamName,
    };

TeamSummary _$TeamSummaryFromJson(Map<String, dynamic> json) => TeamSummary(
  deptId: (json['deptId'] as num?)?.toInt(),
  leaderId: (json['leaderId'] as num?)?.toInt(),
  teamId: (json['teamId'] as num?)?.toInt(),
  teamName: json['teamName'] as String?,
);

Map<String, dynamic> _$TeamSummaryToJson(TeamSummary instance) =>
    <String, dynamic>{
      'deptId': instance.deptId,
      'leaderId': instance.leaderId,
      'teamId': instance.teamId,
      'teamName': instance.teamName,
    };

UpdateDepartmentRequest _$UpdateDepartmentRequestFromJson(
  Map<String, dynamic> json,
) => UpdateDepartmentRequest(
  deptName: json['deptName'] as String,
  leaderId: (json['leaderId'] as num?)?.toInt(),
);

Map<String, dynamic> _$UpdateDepartmentRequestToJson(
  UpdateDepartmentRequest instance,
) => <String, dynamic>{
  'deptName': instance.deptName,
  'leaderId': instance.leaderId,
};

UpdateTeamRequest _$UpdateTeamRequestFromJson(Map<String, dynamic> json) =>
    UpdateTeamRequest(
      deptId: (json['deptId'] as num?)?.toInt(),
      leaderId: (json['leaderId'] as num?)?.toInt(),
      teamName: json['teamName'] as String,
    );

Map<String, dynamic> _$UpdateTeamRequestToJson(UpdateTeamRequest instance) =>
    <String, dynamic>{
      'deptId': instance.deptId,
      'leaderId': instance.leaderId,
      'teamName': instance.teamName,
    };

UserDepartmentEntry _$UserDepartmentEntryFromJson(Map<String, dynamic> json) =>
    UserDepartmentEntry(
      deptId: (json['deptId'] as num?)?.toInt(),
      userId: (json['userId'] as num?)?.toInt(),
    );

Map<String, dynamic> _$UserDepartmentEntryToJson(
  UserDepartmentEntry instance,
) => <String, dynamic>{'deptId': instance.deptId, 'userId': instance.userId};
