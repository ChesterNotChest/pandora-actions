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

PageResultDepartmentSummary _$PageResultDepartmentSummaryFromJson(
  Map<String, dynamic> json,
) => PageResultDepartmentSummary(
  items:
      (json['items'] as List<dynamic>?)
          ?.map((e) => DepartmentSummary.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
  last: json['last'] as bool?,
  page: (json['page'] as num?)?.toInt(),
  size: (json['size'] as num?)?.toInt(),
  total: (json['total'] as num?)?.toInt(),
);

Map<String, dynamic> _$PageResultDepartmentSummaryToJson(
  PageResultDepartmentSummary instance,
) => <String, dynamic>{
  'items': instance.items?.map((e) => e.toJson()).toList(),
  'last': instance.last,
  'page': instance.page,
  'size': instance.size,
  'total': instance.total,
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

PageResultSummary _$PageResultSummaryFromJson(Map<String, dynamic> json) =>
    PageResultSummary(
      items:
          (json['items'] as List<dynamic>?)
              ?.map((e) => Summary.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
      last: json['last'] as bool?,
      page: (json['page'] as num?)?.toInt(),
      size: (json['size'] as num?)?.toInt(),
      total: (json['total'] as num?)?.toInt(),
    );

Map<String, dynamic> _$PageResultSummaryToJson(PageResultSummary instance) =>
    <String, dynamic>{
      'items': instance.items?.map((e) => e.toJson()).toList(),
      'last': instance.last,
      'page': instance.page,
      'size': instance.size,
      'total': instance.total,
    };

PageResultTeamSummary _$PageResultTeamSummaryFromJson(
  Map<String, dynamic> json,
) => PageResultTeamSummary(
  items:
      (json['items'] as List<dynamic>?)
          ?.map((e) => TeamSummary.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
  last: json['last'] as bool?,
  page: (json['page'] as num?)?.toInt(),
  size: (json['size'] as num?)?.toInt(),
  total: (json['total'] as num?)?.toInt(),
);

Map<String, dynamic> _$PageResultTeamSummaryToJson(
  PageResultTeamSummary instance,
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

UpdateTeamRequest _$UpdateTeamRequestFromJson(Map<String, dynamic> json) =>
    UpdateTeamRequest(
      leaderId: (json['leaderId'] as num?)?.toInt(),
      teamName: json['teamName'] as String,
    );

Map<String, dynamic> _$UpdateTeamRequestToJson(UpdateTeamRequest instance) =>
    <String, dynamic>{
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
