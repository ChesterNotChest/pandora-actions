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

ApiResponseCompletionRateResponse _$ApiResponseCompletionRateResponseFromJson(
  Map<String, dynamic> json,
) => ApiResponseCompletionRateResponse(
  data: json['data'] == null
      ? null
      : CompletionRateResponse.fromJson(json['data'] as Map<String, dynamic>),
  error: json['error'] == null
      ? null
      : ApiError.fromJson(json['error'] as Map<String, dynamic>),
  success: json['success'] as bool?,
);

Map<String, dynamic> _$ApiResponseCompletionRateResponseToJson(
  ApiResponseCompletionRateResponse instance,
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

ApiResponseListLong _$ApiResponseListLongFromJson(Map<String, dynamic> json) =>
    ApiResponseListLong(
      data:
          (json['data'] as List<dynamic>?)
              ?.map((e) => (e as num).toInt())
              .toList() ??
          [],
      error: json['error'] == null
          ? null
          : ApiError.fromJson(json['error'] as Map<String, dynamic>),
      success: json['success'] as bool?,
    );

Map<String, dynamic> _$ApiResponseListLongToJson(
  ApiResponseListLong instance,
) => <String, dynamic>{
  'data': instance.data,
  'error': instance.error?.toJson(),
  'success': instance.success,
};

ApiResponseListPersonalTopTaskResponse
_$ApiResponseListPersonalTopTaskResponseFromJson(Map<String, dynamic> json) =>
    ApiResponseListPersonalTopTaskResponse(
      data:
          (json['data'] as List<dynamic>?)
              ?.map(
                (e) =>
                    PersonalTopTaskResponse.fromJson(e as Map<String, dynamic>),
              )
              .toList() ??
          [],
      error: json['error'] == null
          ? null
          : ApiError.fromJson(json['error'] as Map<String, dynamic>),
      success: json['success'] as bool?,
    );

Map<String, dynamic> _$ApiResponseListPersonalTopTaskResponseToJson(
  ApiResponseListPersonalTopTaskResponse instance,
) => <String, dynamic>{
  'data': instance.data?.map((e) => e.toJson()).toList(),
  'error': instance.error?.toJson(),
  'success': instance.success,
};

ApiResponseListTaskSummaryResponse _$ApiResponseListTaskSummaryResponseFromJson(
  Map<String, dynamic> json,
) => ApiResponseListTaskSummaryResponse(
  data:
      (json['data'] as List<dynamic>?)
          ?.map((e) => TaskSummaryResponse.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
  error: json['error'] == null
      ? null
      : ApiError.fromJson(json['error'] as Map<String, dynamic>),
  success: json['success'] as bool?,
);

Map<String, dynamic> _$ApiResponseListTaskSummaryResponseToJson(
  ApiResponseListTaskSummaryResponse instance,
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

ApiResponsePageResponseTaskSummaryResponse
_$ApiResponsePageResponseTaskSummaryResponseFromJson(
  Map<String, dynamic> json,
) => ApiResponsePageResponseTaskSummaryResponse(
  data: json['data'] == null
      ? null
      : PageResponseTaskSummaryResponse.fromJson(
          json['data'] as Map<String, dynamic>,
        ),
  error: json['error'] == null
      ? null
      : ApiError.fromJson(json['error'] as Map<String, dynamic>),
  success: json['success'] as bool?,
);

Map<String, dynamic> _$ApiResponsePageResponseTaskSummaryResponseToJson(
  ApiResponsePageResponseTaskSummaryResponse instance,
) => <String, dynamic>{
  'data': instance.data?.toJson(),
  'error': instance.error?.toJson(),
  'success': instance.success,
};

ApiResponsePageResponseUserTeamRelationResponse
_$ApiResponsePageResponseUserTeamRelationResponseFromJson(
  Map<String, dynamic> json,
) => ApiResponsePageResponseUserTeamRelationResponse(
  data: json['data'] == null
      ? null
      : PageResponseUserTeamRelationResponse.fromJson(
          json['data'] as Map<String, dynamic>,
        ),
  error: json['error'] == null
      ? null
      : ApiError.fromJson(json['error'] as Map<String, dynamic>),
  success: json['success'] as bool?,
);

Map<String, dynamic> _$ApiResponsePageResponseUserTeamRelationResponseToJson(
  ApiResponsePageResponseUserTeamRelationResponse instance,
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

ApiResponseTaskDetailResponse _$ApiResponseTaskDetailResponseFromJson(
  Map<String, dynamic> json,
) => ApiResponseTaskDetailResponse(
  data: json['data'] == null
      ? null
      : TaskDetailResponse.fromJson(json['data'] as Map<String, dynamic>),
  error: json['error'] == null
      ? null
      : ApiError.fromJson(json['error'] as Map<String, dynamic>),
  success: json['success'] as bool?,
);

Map<String, dynamic> _$ApiResponseTaskDetailResponseToJson(
  ApiResponseTaskDetailResponse instance,
) => <String, dynamic>{
  'data': instance.data?.toJson(),
  'error': instance.error?.toJson(),
  'success': instance.success,
};

ApiResponseTaskSubmissionResponse _$ApiResponseTaskSubmissionResponseFromJson(
  Map<String, dynamic> json,
) => ApiResponseTaskSubmissionResponse(
  data: json['data'] == null
      ? null
      : TaskSubmissionResponse.fromJson(json['data'] as Map<String, dynamic>),
  error: json['error'] == null
      ? null
      : ApiError.fromJson(json['error'] as Map<String, dynamic>),
  success: json['success'] as bool?,
);

Map<String, dynamic> _$ApiResponseTaskSubmissionResponseToJson(
  ApiResponseTaskSubmissionResponse instance,
) => <String, dynamic>{
  'data': instance.data?.toJson(),
  'error': instance.error?.toJson(),
  'success': instance.success,
};

ApiResponseUserTeamRelationResponse
_$ApiResponseUserTeamRelationResponseFromJson(Map<String, dynamic> json) =>
    ApiResponseUserTeamRelationResponse(
      data: json['data'] == null
          ? null
          : UserTeamRelationResponse.fromJson(
              json['data'] as Map<String, dynamic>,
            ),
      error: json['error'] == null
          ? null
          : ApiError.fromJson(json['error'] as Map<String, dynamic>),
      success: json['success'] as bool?,
    );

Map<String, dynamic> _$ApiResponseUserTeamRelationResponseToJson(
  ApiResponseUserTeamRelationResponse instance,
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

CompletionRateResponse _$CompletionRateResponseFromJson(
  Map<String, dynamic> json,
) => CompletionRateResponse(
  applicable: json['applicable'] as bool?,
  completed: (json['completed'] as num?)?.toInt(),
  executable: (json['executable'] as num?)?.toInt(),
  month: json['month'] as String?,
  ratePercent: (json['ratePercent'] as num?)?.toDouble(),
);

Map<String, dynamic> _$CompletionRateResponseToJson(
  CompletionRateResponse instance,
) => <String, dynamic>{
  'applicable': instance.applicable,
  'completed': instance.completed,
  'executable': instance.executable,
  'month': instance.month,
  'ratePercent': instance.ratePercent,
};

Entry _$EntryFromJson(Map<String, dynamic> json) => Entry(
  displayOrder: (json['displayOrder'] as num).toInt(),
  taskId: (json['taskId'] as num).toInt(),
);

Map<String, dynamic> _$EntryToJson(Entry instance) => <String, dynamic>{
  'displayOrder': instance.displayOrder,
  'taskId': instance.taskId,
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

PageResponseTaskSummaryResponse _$PageResponseTaskSummaryResponseFromJson(
  Map<String, dynamic> json,
) => PageResponseTaskSummaryResponse(
  hasNext: json['hasNext'] as bool?,
  items:
      (json['items'] as List<dynamic>?)
          ?.map((e) => TaskSummaryResponse.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
  page: (json['page'] as num?)?.toInt(),
  size: (json['size'] as num?)?.toInt(),
  total: (json['total'] as num?)?.toInt(),
);

Map<String, dynamic> _$PageResponseTaskSummaryResponseToJson(
  PageResponseTaskSummaryResponse instance,
) => <String, dynamic>{
  'hasNext': instance.hasNext,
  'items': instance.items?.map((e) => e.toJson()).toList(),
  'page': instance.page,
  'size': instance.size,
  'total': instance.total,
};

PageResponseUserTeamRelationResponse
_$PageResponseUserTeamRelationResponseFromJson(Map<String, dynamic> json) =>
    PageResponseUserTeamRelationResponse(
      hasNext: json['hasNext'] as bool?,
      items:
          (json['items'] as List<dynamic>?)
              ?.map(
                (e) => UserTeamRelationResponse.fromJson(
                  e as Map<String, dynamic>,
                ),
              )
              .toList() ??
          [],
      page: (json['page'] as num?)?.toInt(),
      size: (json['size'] as num?)?.toInt(),
      total: (json['total'] as num?)?.toInt(),
    );

Map<String, dynamic> _$PageResponseUserTeamRelationResponseToJson(
  PageResponseUserTeamRelationResponse instance,
) => <String, dynamic>{
  'hasNext': instance.hasNext,
  'items': instance.items?.map((e) => e.toJson()).toList(),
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

PersonalTopTaskResponse _$PersonalTopTaskResponseFromJson(
  Map<String, dynamic> json,
) => PersonalTopTaskResponse(
  displayOrder: (json['displayOrder'] as num?)?.toInt(),
  task: json['task'] == null
      ? null
      : TaskSummaryResponse.fromJson(json['task'] as Map<String, dynamic>),
);

Map<String, dynamic> _$PersonalTopTaskResponseToJson(
  PersonalTopTaskResponse instance,
) => <String, dynamic>{
  'displayOrder': instance.displayOrder,
  'task': instance.task?.toJson(),
};

PersonalTopTasksRequest _$PersonalTopTasksRequestFromJson(
  Map<String, dynamic> json,
) => PersonalTopTasksRequest(
  entries:
      (json['entries'] as List<dynamic>?)
          ?.map((e) => Entry.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
);

Map<String, dynamic> _$PersonalTopTasksRequestToJson(
  PersonalTopTasksRequest instance,
) => <String, dynamic>{
  'entries': instance.entries.map((e) => e.toJson()).toList(),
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

TaskAssigneesRequest _$TaskAssigneesRequestFromJson(
  Map<String, dynamic> json,
) => TaskAssigneesRequest(
  userIds:
      (json['userIds'] as List<dynamic>?)
          ?.map((e) => (e as num).toInt())
          .toList() ??
      [],
);

Map<String, dynamic> _$TaskAssigneesRequestToJson(
  TaskAssigneesRequest instance,
) => <String, dynamic>{'userIds': instance.userIds};

TaskCreateRequest _$TaskCreateRequestFromJson(Map<String, dynamic> json) =>
    TaskCreateRequest(
      assigneeUserIds:
          (json['assigneeUserIds'] as List<dynamic>?)
              ?.map((e) => (e as num).toInt())
              .toList() ??
          [],
      detail: json['detail'] as String?,
      endTime: DateTime.parse(json['endTime'] as String),
      name: json['name'] as String,
      startTime: DateTime.parse(json['startTime'] as String),
    );

Map<String, dynamic> _$TaskCreateRequestToJson(TaskCreateRequest instance) =>
    <String, dynamic>{
      'assigneeUserIds': instance.assigneeUserIds,
      'detail': instance.detail,
      'endTime': instance.endTime.toIso8601String(),
      'name': instance.name,
      'startTime': instance.startTime.toIso8601String(),
    };

TaskDetailResponse _$TaskDetailResponseFromJson(Map<String, dynamic> json) =>
    TaskDetailResponse(
      assigneeIds:
          (json['assigneeIds'] as List<dynamic>?)
              ?.map((e) => (e as num).toInt())
              .toList() ??
          [],
      completedTime: json['completedTime'] == null
          ? null
          : DateTime.parse(json['completedTime'] as String),
      createdTime: json['createdTime'] == null
          ? null
          : DateTime.parse(json['createdTime'] as String),
      creatorId: (json['creatorId'] as num?)?.toInt(),
      detail: json['detail'] as String?,
      endTime: json['endTime'] == null
          ? null
          : DateTime.parse(json['endTime'] as String),
      id: (json['id'] as num?)?.toInt(),
      name: json['name'] as String?,
      source: taskDetailResponseSourceNullableFromJson(json['source']),
      startTime: json['startTime'] == null
          ? null
          : DateTime.parse(json['startTime'] as String),
      status: taskDetailResponseStatusNullableFromJson(json['status']),
    );

Map<String, dynamic> _$TaskDetailResponseToJson(TaskDetailResponse instance) =>
    <String, dynamic>{
      'assigneeIds': instance.assigneeIds,
      'completedTime': instance.completedTime?.toIso8601String(),
      'createdTime': instance.createdTime?.toIso8601String(),
      'creatorId': instance.creatorId,
      'detail': instance.detail,
      'endTime': instance.endTime?.toIso8601String(),
      'id': instance.id,
      'name': instance.name,
      'source': taskDetailResponseSourceNullableToJson(instance.source),
      'startTime': instance.startTime?.toIso8601String(),
      'status': taskDetailResponseStatusNullableToJson(instance.status),
    };

TaskEditRequest _$TaskEditRequestFromJson(Map<String, dynamic> json) =>
    TaskEditRequest(
      detail: json['detail'] as String?,
      endTime: DateTime.parse(json['endTime'] as String),
      name: json['name'] as String,
      startTime: DateTime.parse(json['startTime'] as String),
    );

Map<String, dynamic> _$TaskEditRequestToJson(TaskEditRequest instance) =>
    <String, dynamic>{
      'detail': instance.detail,
      'endTime': instance.endTime.toIso8601String(),
      'name': instance.name,
      'startTime': instance.startTime.toIso8601String(),
    };

TaskReviewRequest _$TaskReviewRequestFromJson(Map<String, dynamic> json) =>
    TaskReviewRequest(
      decision: taskReviewRequestDecisionFromJson(json['decision']),
    );

Map<String, dynamic> _$TaskReviewRequestToJson(TaskReviewRequest instance) =>
    <String, dynamic>{
      'decision': taskReviewRequestDecisionToJson(instance.decision),
    };

TaskSubmissionResponse _$TaskSubmissionResponseFromJson(
  Map<String, dynamic> json,
) => TaskSubmissionResponse(
  notice: json['notice'] as String?,
  task: json['task'] == null
      ? null
      : TaskDetailResponse.fromJson(json['task'] as Map<String, dynamic>),
);

Map<String, dynamic> _$TaskSubmissionResponseToJson(
  TaskSubmissionResponse instance,
) => <String, dynamic>{
  'notice': instance.notice,
  'task': instance.task?.toJson(),
};

TaskSummaryResponse _$TaskSummaryResponseFromJson(Map<String, dynamic> json) =>
    TaskSummaryResponse(
      creatorId: (json['creatorId'] as num?)?.toInt(),
      endTime: json['endTime'] == null
          ? null
          : DateTime.parse(json['endTime'] as String),
      id: (json['id'] as num?)?.toInt(),
      name: json['name'] as String?,
      source: taskSummaryResponseSourceNullableFromJson(json['source']),
      startTime: json['startTime'] == null
          ? null
          : DateTime.parse(json['startTime'] as String),
      status: taskSummaryResponseStatusNullableFromJson(json['status']),
    );

Map<String, dynamic> _$TaskSummaryResponseToJson(
  TaskSummaryResponse instance,
) => <String, dynamic>{
  'creatorId': instance.creatorId,
  'endTime': instance.endTime?.toIso8601String(),
  'id': instance.id,
  'name': instance.name,
  'source': taskSummaryResponseSourceNullableToJson(instance.source),
  'startTime': instance.startTime?.toIso8601String(),
  'status': taskSummaryResponseStatusNullableToJson(instance.status),
};

UserTeamMemberRequest _$UserTeamMemberRequestFromJson(
  Map<String, dynamic> json,
) => UserTeamMemberRequest(userId: (json['userId'] as num).toInt());

Map<String, dynamic> _$UserTeamMemberRequestToJson(
  UserTeamMemberRequest instance,
) => <String, dynamic>{'userId': instance.userId};

UserTeamRelationResponse _$UserTeamRelationResponseFromJson(
  Map<String, dynamic> json,
) => UserTeamRelationResponse(
  teamId: (json['teamId'] as num?)?.toInt(),
  userId: (json['userId'] as num?)?.toInt(),
);

Map<String, dynamic> _$UserTeamRelationResponseToJson(
  UserTeamRelationResponse instance,
) => <String, dynamic>{'teamId': instance.teamId, 'userId': instance.userId};
