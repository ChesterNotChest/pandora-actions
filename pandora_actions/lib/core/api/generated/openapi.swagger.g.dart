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

TaskCreateRequest _$TaskCreateRequestFromJson(Map<String, dynamic> json) =>
    TaskCreateRequest(
      detail: json['detail'] as String?,
      endTime: DateTime.parse(json['endTime'] as String),
      name: json['name'] as String,
      startTime: DateTime.parse(json['startTime'] as String),
    );

Map<String, dynamic> _$TaskCreateRequestToJson(TaskCreateRequest instance) =>
    <String, dynamic>{
      'detail': instance.detail,
      'endTime': instance.endTime.toIso8601String(),
      'name': instance.name,
      'startTime': instance.startTime.toIso8601String(),
    };

TaskDetailResponse _$TaskDetailResponseFromJson(Map<String, dynamic> json) =>
    TaskDetailResponse(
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
