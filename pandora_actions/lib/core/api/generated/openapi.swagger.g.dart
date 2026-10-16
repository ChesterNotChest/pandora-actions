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

ApiResponseCurrentUser _$ApiResponseCurrentUserFromJson(
  Map<String, dynamic> json,
) => ApiResponseCurrentUser(
  data: json['data'] == null
      ? null
      : CurrentUser.fromJson(json['data'] as Map<String, dynamic>),
  error: json['error'] == null
      ? null
      : ApiError.fromJson(json['error'] as Map<String, dynamic>),
  success: json['success'] as bool?,
);

Map<String, dynamic> _$ApiResponseCurrentUserToJson(
  ApiResponseCurrentUser instance,
) => <String, dynamic>{
  'data': instance.data?.toJson(),
  'error': instance.error?.toJson(),
  'success': instance.success,
};

ApiResponseGoalHomeView _$ApiResponseGoalHomeViewFromJson(
  Map<String, dynamic> json,
) => ApiResponseGoalHomeView(
  data: json['data'] == null
      ? null
      : GoalHomeView.fromJson(json['data'] as Map<String, dynamic>),
  error: json['error'] == null
      ? null
      : ApiError.fromJson(json['error'] as Map<String, dynamic>),
  success: json['success'] as bool?,
);

Map<String, dynamic> _$ApiResponseGoalHomeViewToJson(
  ApiResponseGoalHomeView instance,
) => <String, dynamic>{
  'data': instance.data?.toJson(),
  'error': instance.error?.toJson(),
  'success': instance.success,
};

ApiResponseGoalView _$ApiResponseGoalViewFromJson(Map<String, dynamic> json) =>
    ApiResponseGoalView(
      data: json['data'] == null
          ? null
          : GoalView.fromJson(json['data'] as Map<String, dynamic>),
      error: json['error'] == null
          ? null
          : ApiError.fromJson(json['error'] as Map<String, dynamic>),
      success: json['success'] as bool?,
    );

Map<String, dynamic> _$ApiResponseGoalViewToJson(
  ApiResponseGoalView instance,
) => <String, dynamic>{
  'data': instance.data?.toJson(),
  'error': instance.error?.toJson(),
  'success': instance.success,
};

ApiResponseJournalSaveResult _$ApiResponseJournalSaveResultFromJson(
  Map<String, dynamic> json,
) => ApiResponseJournalSaveResult(
  data: json['data'] == null
      ? null
      : JournalSaveResult.fromJson(json['data'] as Map<String, dynamic>),
  error: json['error'] == null
      ? null
      : ApiError.fromJson(json['error'] as Map<String, dynamic>),
  success: json['success'] as bool?,
);

Map<String, dynamic> _$ApiResponseJournalSaveResultToJson(
  ApiResponseJournalSaveResult instance,
) => <String, dynamic>{
  'data': instance.data?.toJson(),
  'error': instance.error?.toJson(),
  'success': instance.success,
};

ApiResponseJournalView _$ApiResponseJournalViewFromJson(
  Map<String, dynamic> json,
) => ApiResponseJournalView(
  data: json['data'] == null
      ? null
      : JournalView.fromJson(json['data'] as Map<String, dynamic>),
  error: json['error'] == null
      ? null
      : ApiError.fromJson(json['error'] as Map<String, dynamic>),
  success: json['success'] as bool?,
);

Map<String, dynamic> _$ApiResponseJournalViewToJson(
  ApiResponseJournalView instance,
) => <String, dynamic>{
  'data': instance.data?.toJson(),
  'error': instance.error?.toJson(),
  'success': instance.success,
};

ApiResponseListJournalDayCount _$ApiResponseListJournalDayCountFromJson(
  Map<String, dynamic> json,
) => ApiResponseListJournalDayCount(
  data:
      (json['data'] as List<dynamic>?)
          ?.map((e) => JournalDayCount.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
  error: json['error'] == null
      ? null
      : ApiError.fromJson(json['error'] as Map<String, dynamic>),
  success: json['success'] as bool?,
);

Map<String, dynamic> _$ApiResponseListJournalDayCountToJson(
  ApiResponseListJournalDayCount instance,
) => <String, dynamic>{
  'data': instance.data?.map((e) => e.toJson()).toList(),
  'error': instance.error?.toJson(),
  'success': instance.success,
};

ApiResponseLoginResult _$ApiResponseLoginResultFromJson(
  Map<String, dynamic> json,
) => ApiResponseLoginResult(
  data: json['data'] == null
      ? null
      : LoginResult.fromJson(json['data'] as Map<String, dynamic>),
  error: json['error'] == null
      ? null
      : ApiError.fromJson(json['error'] as Map<String, dynamic>),
  success: json['success'] as bool?,
);

Map<String, dynamic> _$ApiResponseLoginResultToJson(
  ApiResponseLoginResult instance,
) => <String, dynamic>{
  'data': instance.data?.toJson(),
  'error': instance.error?.toJson(),
  'success': instance.success,
};

ApiResponseLong _$ApiResponseLongFromJson(Map<String, dynamic> json) =>
    ApiResponseLong(
      data: (json['data'] as num?)?.toInt(),
      error: json['error'] == null
          ? null
          : ApiError.fromJson(json['error'] as Map<String, dynamic>),
      success: json['success'] as bool?,
    );

Map<String, dynamic> _$ApiResponseLongToJson(ApiResponseLong instance) =>
    <String, dynamic>{
      'data': instance.data,
      'error': instance.error?.toJson(),
      'success': instance.success,
    };

ApiResponsePageResultGoalView _$ApiResponsePageResultGoalViewFromJson(
  Map<String, dynamic> json,
) => ApiResponsePageResultGoalView(
  data: json['data'] == null
      ? null
      : PageResultGoalView.fromJson(json['data'] as Map<String, dynamic>),
  error: json['error'] == null
      ? null
      : ApiError.fromJson(json['error'] as Map<String, dynamic>),
  success: json['success'] as bool?,
);

Map<String, dynamic> _$ApiResponsePageResultGoalViewToJson(
  ApiResponsePageResultGoalView instance,
) => <String, dynamic>{
  'data': instance.data?.toJson(),
  'error': instance.error?.toJson(),
  'success': instance.success,
};

ApiResponsePageResultJournalView _$ApiResponsePageResultJournalViewFromJson(
  Map<String, dynamic> json,
) => ApiResponsePageResultJournalView(
  data: json['data'] == null
      ? null
      : PageResultJournalView.fromJson(json['data'] as Map<String, dynamic>),
  error: json['error'] == null
      ? null
      : ApiError.fromJson(json['error'] as Map<String, dynamic>),
  success: json['success'] as bool?,
);

Map<String, dynamic> _$ApiResponsePageResultJournalViewToJson(
  ApiResponsePageResultJournalView instance,
) => <String, dynamic>{
  'data': instance.data?.toJson(),
  'error': instance.error?.toJson(),
  'success': instance.success,
};

ApiResponseReportView _$ApiResponseReportViewFromJson(
  Map<String, dynamic> json,
) => ApiResponseReportView(
  data: json['data'] == null
      ? null
      : ReportView.fromJson(json['data'] as Map<String, dynamic>),
  error: json['error'] == null
      ? null
      : ApiError.fromJson(json['error'] as Map<String, dynamic>),
  success: json['success'] as bool?,
);

Map<String, dynamic> _$ApiResponseReportViewToJson(
  ApiResponseReportView instance,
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

CurrentUser _$CurrentUserFromJson(Map<String, dynamic> json) => CurrentUser(
  id: (json['id'] as num?)?.toInt(),
  name: json['name'] as String?,
  role: currentUserRoleNullableFromJson(json['role']),
);

Map<String, dynamic> _$CurrentUserToJson(CurrentUser instance) =>
    <String, dynamic>{
      'id': instance.id,
      'name': instance.name,
      'role': currentUserRoleNullableToJson(instance.role),
    };

GenerationResult _$GenerationResultFromJson(Map<String, dynamic> json) =>
    GenerationResult(
      code: json['code'] as String?,
      report: json['report'] == null
          ? null
          : ReportView.fromJson(json['report'] as Map<String, dynamic>),
      status: (json['status'] as num?)?.toInt(),
      success: json['success'] as bool?,
    );

Map<String, dynamic> _$GenerationResultToJson(GenerationResult instance) =>
    <String, dynamic>{
      'code': instance.code,
      'report': instance.report?.toJson(),
      'status': instance.status,
      'success': instance.success,
    };

GoalHomeView _$GoalHomeViewFromJson(Map<String, dynamic> json) => GoalHomeView(
  goals:
      (json['goals'] as List<dynamic>?)
          ?.map((e) => GoalView.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
  revision: (json['revision'] as num?)?.toInt(),
);

Map<String, dynamic> _$GoalHomeViewToJson(GoalHomeView instance) =>
    <String, dynamic>{
      'goals': instance.goals?.map((e) => e.toJson()).toList(),
      'revision': instance.revision,
    };

GoalHomeWrite _$GoalHomeWriteFromJson(Map<String, dynamic> json) =>
    GoalHomeWrite(
      goalIds:
          (json['goalIds'] as List<dynamic>?)
              ?.map((e) => (e as num).toInt())
              .toList() ??
          [],
      revision: (json['revision'] as num).toInt(),
    );

Map<String, dynamic> _$GoalHomeWriteToJson(GoalHomeWrite instance) =>
    <String, dynamic>{
      'goalIds': instance.goalIds,
      'revision': instance.revision,
    };

GoalView _$GoalViewFromJson(Map<String, dynamic> json) => GoalView(
  content: json['content'] as String?,
  creatorId: (json['creatorId'] as num?)?.toInt(),
  editedAt: json['editedAt'] == null
      ? null
      : DateTime.parse(json['editedAt'] as String),
  id: (json['id'] as num?)?.toInt(),
  state: goalViewStateNullableFromJson(json['state']),
);

Map<String, dynamic> _$GoalViewToJson(GoalView instance) => <String, dynamic>{
  'content': instance.content,
  'creatorId': instance.creatorId,
  'editedAt': instance.editedAt?.toIso8601String(),
  'id': instance.id,
  'state': goalViewStateNullableToJson(instance.state),
};

GoalWrite _$GoalWriteFromJson(Map<String, dynamic> json) =>
    GoalWrite(content: json['content'] as String);

Map<String, dynamic> _$GoalWriteToJson(GoalWrite instance) => <String, dynamic>{
  'content': instance.content,
};

JournalDayCount _$JournalDayCountFromJson(Map<String, dynamic> json) =>
    JournalDayCount(
      count: (json['count'] as num?)?.toInt(),
      date: json['date'] == null
          ? null
          : DateTime.parse(json['date'] as String),
    );

Map<String, dynamic> _$JournalDayCountToJson(JournalDayCount instance) =>
    <String, dynamic>{
      'count': instance.count,
      'date': _dateToJson(instance.date),
    };

JournalSaveResult _$JournalSaveResultFromJson(Map<String, dynamic> json) =>
    JournalSaveResult(
      generation: json['generation'] == null
          ? null
          : GenerationResult.fromJson(
              json['generation'] as Map<String, dynamic>,
            ),
      journal: json['journal'] == null
          ? null
          : JournalView.fromJson(json['journal'] as Map<String, dynamic>),
      saved: json['saved'] as bool?,
    );

Map<String, dynamic> _$JournalSaveResultToJson(JournalSaveResult instance) =>
    <String, dynamic>{
      'generation': instance.generation?.toJson(),
      'journal': instance.journal?.toJson(),
      'saved': instance.saved,
    };

JournalView _$JournalViewFromJson(Map<String, dynamic> json) => JournalView(
  content: json['content'] as String?,
  creatorId: (json['creatorId'] as num?)?.toInt(),
  date: json['date'] == null ? null : DateTime.parse(json['date'] as String),
  id: (json['id'] as num?)?.toInt(),
);

Map<String, dynamic> _$JournalViewToJson(JournalView instance) =>
    <String, dynamic>{
      'content': instance.content,
      'creatorId': instance.creatorId,
      'date': _dateToJson(instance.date),
      'id': instance.id,
    };

JournalWrite _$JournalWriteFromJson(Map<String, dynamic> json) => JournalWrite(
  content: json['content'] as String,
  creatorId: (json['creatorId'] as num).toInt(),
  date: DateTime.parse(json['date'] as String),
);

Map<String, dynamic> _$JournalWriteToJson(JournalWrite instance) =>
    <String, dynamic>{
      'content': instance.content,
      'creatorId': instance.creatorId,
      'date': _dateToJson(instance.date),
    };

LoginRequest _$LoginRequestFromJson(Map<String, dynamic> json) => LoginRequest(
  password:
      (json['password'] as List<dynamic>?)?.map((e) => e as String).toList() ??
      [],
  userId: (json['userId'] as num).toInt(),
);

Map<String, dynamic> _$LoginRequestToJson(LoginRequest instance) =>
    <String, dynamic>{'password': instance.password, 'userId': instance.userId};

LoginResult _$LoginResultFromJson(Map<String, dynamic> json) => LoginResult(
  expiresAt: json['expiresAt'] == null
      ? null
      : DateTime.parse(json['expiresAt'] as String),
  role: loginResultRoleNullableFromJson(json['role']),
  token: json['token'] as String?,
  userId: (json['userId'] as num?)?.toInt(),
);

Map<String, dynamic> _$LoginResultToJson(LoginResult instance) =>
    <String, dynamic>{
      'expiresAt': instance.expiresAt?.toIso8601String(),
      'role': loginResultRoleNullableToJson(instance.role),
      'token': instance.token,
      'userId': instance.userId,
    };

PageResultGoalView _$PageResultGoalViewFromJson(Map<String, dynamic> json) =>
    PageResultGoalView(
      items:
          (json['items'] as List<dynamic>?)
              ?.map((e) => GoalView.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
      last: json['last'] as bool?,
      page: (json['page'] as num?)?.toInt(),
      size: (json['size'] as num?)?.toInt(),
      total: (json['total'] as num?)?.toInt(),
    );

Map<String, dynamic> _$PageResultGoalViewToJson(PageResultGoalView instance) =>
    <String, dynamic>{
      'items': instance.items?.map((e) => e.toJson()).toList(),
      'last': instance.last,
      'page': instance.page,
      'size': instance.size,
      'total': instance.total,
    };

PageResultJournalView _$PageResultJournalViewFromJson(
  Map<String, dynamic> json,
) => PageResultJournalView(
  items:
      (json['items'] as List<dynamic>?)
          ?.map((e) => JournalView.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
  last: json['last'] as bool?,
  page: (json['page'] as num?)?.toInt(),
  size: (json['size'] as num?)?.toInt(),
  total: (json['total'] as num?)?.toInt(),
);

Map<String, dynamic> _$PageResultJournalViewToJson(
  PageResultJournalView instance,
) => <String, dynamic>{
  'items': instance.items?.map((e) => e.toJson()).toList(),
  'last': instance.last,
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

ReportView _$ReportViewFromJson(Map<String, dynamic> json) => ReportView(
  content: json['content'] == null
      ? null
      : ReportContent.fromJson(json['content'] as Map<String, dynamic>),
  date: json['date'] == null ? null : DateTime.parse(json['date'] as String),
  holderId: (json['holderId'] as num?)?.toInt(),
  id: (json['id'] as num?)?.toInt(),
  latestGenerationCode: json['latestGenerationCode'] as String?,
  present: json['present'] as bool?,
);

Map<String, dynamic> _$ReportViewToJson(ReportView instance) =>
    <String, dynamic>{
      'content': instance.content?.toJson(),
      'date': _dateToJson(instance.date),
      'holderId': instance.holderId,
      'id': instance.id,
      'latestGenerationCode': instance.latestGenerationCode,
      'present': instance.present,
    };
