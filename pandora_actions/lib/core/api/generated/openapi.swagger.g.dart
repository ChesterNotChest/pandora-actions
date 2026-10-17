// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'openapi.swagger.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ActiveCount _$ActiveCountFromJson(Map<String, dynamic> json) =>
    ActiveCount(activeCount: (json['activeCount'] as num?)?.toInt());

Map<String, dynamic> _$ActiveCountToJson(ActiveCount instance) =>
    <String, dynamic>{'activeCount': instance.activeCount};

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

ApiResponseActiveCount _$ApiResponseActiveCountFromJson(
  Map<String, dynamic> json,
) => ApiResponseActiveCount(
  data: json['data'] == null
      ? null
      : ActiveCount.fromJson(json['data'] as Map<String, dynamic>),
  error: json['error'] == null
      ? null
      : ApiError.fromJson(json['error'] as Map<String, dynamic>),
  success: json['success'] as bool?,
);

Map<String, dynamic> _$ApiResponseActiveCountToJson(
  ApiResponseActiveCount instance,
) => <String, dynamic>{
  'data': instance.data?.toJson(),
  'error': instance.error?.toJson(),
  'success': instance.success,
};

ApiResponseDetail _$ApiResponseDetailFromJson(Map<String, dynamic> json) =>
    ApiResponseDetail(
      data: json['data'] == null
          ? null
          : Detail.fromJson(json['data'] as Map<String, dynamic>),
      error: json['error'] == null
          ? null
          : ApiError.fromJson(json['error'] as Map<String, dynamic>),
      success: json['success'] as bool?,
    );

Map<String, dynamic> _$ApiResponseDetailToJson(ApiResponseDetail instance) =>
    <String, dynamic>{
      'data': instance.data?.toJson(),
      'error': instance.error?.toJson(),
      'success': instance.success,
    };

ApiResponseInitialPasswordDelivered
_$ApiResponseInitialPasswordDeliveredFromJson(Map<String, dynamic> json) =>
    ApiResponseInitialPasswordDelivered(
      data: json['data'] == null
          ? null
          : InitialPasswordDelivered.fromJson(
              json['data'] as Map<String, dynamic>,
            ),
      error: json['error'] == null
          ? null
          : ApiError.fromJson(json['error'] as Map<String, dynamic>),
      success: json['success'] as bool?,
    );

Map<String, dynamic> _$ApiResponseInitialPasswordDeliveredToJson(
  ApiResponseInitialPasswordDelivered instance,
) => <String, dynamic>{
  'data': instance.data?.toJson(),
  'error': instance.error?.toJson(),
  'success': instance.success,
};

ApiResponsePageResultSummary _$ApiResponsePageResultSummaryFromJson(
  Map<String, dynamic> json,
) => ApiResponsePageResultSummary(
  data: json['data'] == null
      ? null
      : PageResultSummary.fromJson(json['data'] as Map<String, dynamic>),
  error: json['error'] == null
      ? null
      : ApiError.fromJson(json['error'] as Map<String, dynamic>),
  success: json['success'] as bool?,
);

Map<String, dynamic> _$ApiResponsePageResultSummaryToJson(
  ApiResponsePageResultSummary instance,
) => <String, dynamic>{
  'data': instance.data?.toJson(),
  'error': instance.error?.toJson(),
  'success': instance.success,
};

ApiResponseReportReadResult _$ApiResponseReportReadResultFromJson(
  Map<String, dynamic> json,
) => ApiResponseReportReadResult(
  data: json['data'] == null
      ? null
      : ReportReadResult.fromJson(json['data'] as Map<String, dynamic>),
  error: json['error'] == null
      ? null
      : ApiError.fromJson(json['error'] as Map<String, dynamic>),
  success: json['success'] as bool?,
);

Map<String, dynamic> _$ApiResponseReportReadResultToJson(
  ApiResponseReportReadResult instance,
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

ChangePasswordRequest _$ChangePasswordRequestFromJson(
  Map<String, dynamic> json,
) => ChangePasswordRequest(
  currentPassword: json['currentPassword'] as String?,
  newPassword: json['newPassword'] as String?,
);

Map<String, dynamic> _$ChangePasswordRequestToJson(
  ChangePasswordRequest instance,
) => <String, dynamic>{
  'currentPassword': instance.currentPassword,
  'newPassword': instance.newPassword,
};

CreateRequest _$CreateRequestFromJson(Map<String, dynamic> json) =>
    CreateRequest(
      age: (json['age'] as num?)?.toInt(),
      mbti: json['mbti'] as String?,
      phone: json['phone'] as String?,
      position: json['position'] as String?,
      realName: json['realName'] as String?,
      username: json['username'] as String?,
    );

Map<String, dynamic> _$CreateRequestToJson(CreateRequest instance) =>
    <String, dynamic>{
      'age': instance.age,
      'mbti': instance.mbti,
      'phone': instance.phone,
      'position': instance.position,
      'realName': instance.realName,
      'username': instance.username,
    };

Detail _$DetailFromJson(Map<String, dynamic> json) => Detail(
  age: (json['age'] as num?)?.toInt(),
  createdAt: json['createdAt'] == null
      ? null
      : DateTime.parse(json['createdAt'] as String),
  mbti: json['mbti'] as String?,
  phone: json['phone'] as String?,
  position: json['position'] as String?,
  realName: json['realName'] as String?,
  status: json['status'] as String?,
  updatedAt: json['updatedAt'] == null
      ? null
      : DateTime.parse(json['updatedAt'] as String),
  userId: (json['userId'] as num?)?.toInt(),
  username: json['username'] as String?,
);

Map<String, dynamic> _$DetailToJson(Detail instance) => <String, dynamic>{
  'age': instance.age,
  'createdAt': instance.createdAt?.toIso8601String(),
  'mbti': instance.mbti,
  'phone': instance.phone,
  'position': instance.position,
  'realName': instance.realName,
  'status': instance.status,
  'updatedAt': instance.updatedAt?.toIso8601String(),
  'userId': instance.userId,
  'username': instance.username,
};

GenerationAttempt _$GenerationAttemptFromJson(Map<String, dynamic> json) =>
    GenerationAttempt(
      at: json['at'] == null ? null : DateTime.parse(json['at'] as String),
      outcome: json['outcome'] as String?,
      reason: json['reason'] as String?,
    );

Map<String, dynamic> _$GenerationAttemptToJson(GenerationAttempt instance) =>
    <String, dynamic>{
      'at': instance.at?.toIso8601String(),
      'outcome': instance.outcome,
      'reason': instance.reason,
    };

InitialPasswordDelivered _$InitialPasswordDeliveredFromJson(
  Map<String, dynamic> json,
) => InitialPasswordDelivered(
  initialPassword: json['initialPassword'] as String?,
  userId: (json['userId'] as num?)?.toInt(),
  username: json['username'] as String?,
);

Map<String, dynamic> _$InitialPasswordDeliveredToJson(
  InitialPasswordDelivered instance,
) => <String, dynamic>{
  'initialPassword': instance.initialPassword,
  'userId': instance.userId,
  'username': instance.username,
};

PageResultSummary _$PageResultSummaryFromJson(Map<String, dynamic> json) =>
    PageResultSummary(
      hasMore: json['hasMore'] as bool?,
      items:
          (json['items'] as List<dynamic>?)
              ?.map((e) => Summary.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
      page: (json['page'] as num?)?.toInt(),
      size: (json['size'] as num?)?.toInt(),
      total: (json['total'] as num?)?.toInt(),
    );

Map<String, dynamic> _$PageResultSummaryToJson(PageResultSummary instance) =>
    <String, dynamic>{
      'hasMore': instance.hasMore,
      'items': instance.items?.map((e) => e.toJson()).toList(),
      'page': instance.page,
      'size': instance.size,
      'total': instance.total,
    };

ReportContent _$ReportContentFromJson(Map<String, dynamic> json) =>
    ReportContent(
      careerAdvice: json['careerAdvice'] as String?,
      portrait: json['portrait'] as String?,
      recentAdvice: json['recentAdvice'] as String?,
    );

Map<String, dynamic> _$ReportContentToJson(ReportContent instance) =>
    <String, dynamic>{
      'careerAdvice': instance.careerAdvice,
      'portrait': instance.portrait,
      'recentAdvice': instance.recentAdvice,
    };

ReportReadResult _$ReportReadResultFromJson(Map<String, dynamic> json) =>
    ReportReadResult(
      generatedAt: json['generatedAt'] == null
          ? null
          : DateTime.parse(json['generatedAt'] as String),
      holderId: (json['holderId'] as num?)?.toInt(),
      lastAttempt: json['lastAttempt'] == null
          ? null
          : GenerationAttempt.fromJson(
              json['lastAttempt'] as Map<String, dynamic>,
            ),
      report: json['report'] == null
          ? null
          : ReportContent.fromJson(json['report'] as Map<String, dynamic>),
      reportDate: json['reportDate'] == null
          ? null
          : DateTime.parse(json['reportDate'] as String),
      status: json['status'] as String?,
    );

Map<String, dynamic> _$ReportReadResultToJson(ReportReadResult instance) =>
    <String, dynamic>{
      'generatedAt': instance.generatedAt?.toIso8601String(),
      'holderId': instance.holderId,
      'lastAttempt': instance.lastAttempt?.toJson(),
      'report': instance.report?.toJson(),
      'reportDate': _dateToJson(instance.reportDate),
      'status': instance.status,
    };

SelfUpdateRequest _$SelfUpdateRequestFromJson(Map<String, dynamic> json) =>
    SelfUpdateRequest(
      age: (json['age'] as num?)?.toInt(),
      mbti: json['mbti'] as String?,
      phone: json['phone'] as String?,
      realName: json['realName'] as String?,
    );

Map<String, dynamic> _$SelfUpdateRequestToJson(SelfUpdateRequest instance) =>
    <String, dynamic>{
      'age': instance.age,
      'mbti': instance.mbti,
      'phone': instance.phone,
      'realName': instance.realName,
    };

Summary _$SummaryFromJson(Map<String, dynamic> json) => Summary(
  age: (json['age'] as num?)?.toInt(),
  mbti: json['mbti'] as String?,
  phone: json['phone'] as String?,
  position: json['position'] as String?,
  realName: json['realName'] as String?,
  status: json['status'] as String?,
  userId: (json['userId'] as num?)?.toInt(),
  username: json['username'] as String?,
);

Map<String, dynamic> _$SummaryToJson(Summary instance) => <String, dynamic>{
  'age': instance.age,
  'mbti': instance.mbti,
  'phone': instance.phone,
  'position': instance.position,
  'realName': instance.realName,
  'status': instance.status,
  'userId': instance.userId,
  'username': instance.username,
};

UpdateRequest _$UpdateRequestFromJson(Map<String, dynamic> json) =>
    UpdateRequest(
      age: (json['age'] as num?)?.toInt(),
      mbti: json['mbti'] as String?,
      phone: json['phone'] as String?,
      position: json['position'] as String?,
      realName: json['realName'] as String?,
    );

Map<String, dynamic> _$UpdateRequestToJson(UpdateRequest instance) =>
    <String, dynamic>{
      'age': instance.age,
      'mbti': instance.mbti,
      'phone': instance.phone,
      'position': instance.position,
      'realName': instance.realName,
    };
