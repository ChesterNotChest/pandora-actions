// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'openapi.swagger.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ActiveCount _$ActiveCountFromJson(Map<String, dynamic> json) =>
    ActiveCount(activeCount: (json['activeCount'] as num?)?.toInt());

Map<String, dynamic> _$ActiveCountToJson(ActiveCount instance) =>
    <String, dynamic>{'activeCount': instance.activeCount};

AffectedRange _$AffectedRangeFromJson(Map<String, dynamic> json) =>
    AffectedRange(
      endExclusive: DateTime.parse(json['endExclusive'] as String),
      primaryFailure: json['primaryFailure'] as String,
      startInclusive: DateTime.parse(json['startInclusive'] as String),
    );

Map<String, dynamic> _$AffectedRangeToJson(AffectedRange instance) =>
    <String, dynamic>{
      'endExclusive': _dateToJson(instance.endExclusive),
      'primaryFailure': instance.primaryFailure,
      'startInclusive': _dateToJson(instance.startInclusive),
    };

Affiliation _$AffiliationFromJson(Map<String, dynamic> json) => Affiliation(
  departmentId: (json['departmentId'] as num?)?.toInt(),
  position: json['position'] as String?,
  teamId: (json['teamId'] as num?)?.toInt(),
  userId: (json['userId'] as num?)?.toInt(),
);

Map<String, dynamic> _$AffiliationToJson(Affiliation instance) =>
    <String, dynamic>{
      'departmentId': instance.departmentId,
      'position': instance.position,
      'teamId': instance.teamId,
      'userId': instance.userId,
    };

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

ApiResponseAffiliation _$ApiResponseAffiliationFromJson(
  Map<String, dynamic> json,
) => ApiResponseAffiliation(
  data: json['data'] == null
      ? null
      : Affiliation.fromJson(json['data'] as Map<String, dynamic>),
  error: json['error'] == null
      ? null
      : ApiError.fromJson(json['error'] as Map<String, dynamic>),
  success: json['success'] as bool?,
);

Map<String, dynamic> _$ApiResponseAffiliationToJson(
  ApiResponseAffiliation instance,
) => <String, dynamic>{
  'data': instance.data?.toJson(),
  'error': instance.error?.toJson(),
  'success': instance.success,
};

ApiResponseAuditStatsResponse _$ApiResponseAuditStatsResponseFromJson(
  Map<String, dynamic> json,
) => ApiResponseAuditStatsResponse(
  data: json['data'] == null
      ? null
      : AuditStatsResponse.fromJson(json['data'] as Map<String, dynamic>),
  error: json['error'] == null
      ? null
      : ApiError.fromJson(json['error'] as Map<String, dynamic>),
  success: json['success'] as bool?,
);

Map<String, dynamic> _$ApiResponseAuditStatsResponseToJson(
  ApiResponseAuditStatsResponse instance,
) => <String, dynamic>{
  'data': instance.data?.toJson(),
  'error': instance.error?.toJson(),
  'success': instance.success,
};

ApiResponseAuthMetricsResponse _$ApiResponseAuthMetricsResponseFromJson(
  Map<String, dynamic> json,
) => ApiResponseAuthMetricsResponse(
  data: json['data'] == null
      ? null
      : AuthMetricsResponse.fromJson(json['data'] as Map<String, dynamic>),
  error: json['error'] == null
      ? null
      : ApiError.fromJson(json['error'] as Map<String, dynamic>),
  success: json['success'] as bool?,
);

Map<String, dynamic> _$ApiResponseAuthMetricsResponseToJson(
  ApiResponseAuthMetricsResponse instance,
) => <String, dynamic>{
  'data': instance.data?.toJson(),
  'error': instance.error?.toJson(),
  'success': instance.success,
};

ApiResponseAvatarUpload _$ApiResponseAvatarUploadFromJson(
  Map<String, dynamic> json,
) => ApiResponseAvatarUpload(
  data: json['data'] == null
      ? null
      : AvatarUpload.fromJson(json['data'] as Map<String, dynamic>),
  error: json['error'] == null
      ? null
      : ApiError.fromJson(json['error'] as Map<String, dynamic>),
  success: json['success'] as bool?,
);

Map<String, dynamic> _$ApiResponseAvatarUploadToJson(
  ApiResponseAvatarUpload instance,
) => <String, dynamic>{
  'data': instance.data?.toJson(),
  'error': instance.error?.toJson(),
  'success': instance.success,
};

ApiResponseBoolean _$ApiResponseBooleanFromJson(Map<String, dynamic> json) =>
    ApiResponseBoolean(
      data: json['data'] as bool?,
      error: json['error'] == null
          ? null
          : ApiError.fromJson(json['error'] as Map<String, dynamic>),
      success: json['success'] as bool?,
    );

Map<String, dynamic> _$ApiResponseBooleanToJson(ApiResponseBoolean instance) =>
    <String, dynamic>{
      'data': instance.data,
      'error': instance.error?.toJson(),
      'success': instance.success,
    };

ApiResponseCommentView _$ApiResponseCommentViewFromJson(
  Map<String, dynamic> json,
) => ApiResponseCommentView(
  data: json['data'] == null
      ? null
      : CommentView.fromJson(json['data'] as Map<String, dynamic>),
  error: json['error'] == null
      ? null
      : ApiError.fromJson(json['error'] as Map<String, dynamic>),
  success: json['success'] as bool?,
);

Map<String, dynamic> _$ApiResponseCommentViewToJson(
  ApiResponseCommentView instance,
) => <String, dynamic>{
  'data': instance.data?.toJson(),
  'error': instance.error?.toJson(),
  'success': instance.success,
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

ApiResponseCustomerDetail _$ApiResponseCustomerDetailFromJson(
  Map<String, dynamic> json,
) => ApiResponseCustomerDetail(
  data: json['data'] == null
      ? null
      : CustomerDetail.fromJson(json['data'] as Map<String, dynamic>),
  error: json['error'] == null
      ? null
      : ApiError.fromJson(json['error'] as Map<String, dynamic>),
  success: json['success'] as bool?,
);

Map<String, dynamic> _$ApiResponseCustomerDetailToJson(
  ApiResponseCustomerDetail instance,
) => <String, dynamic>{
  'data': instance.data?.toJson(),
  'error': instance.error?.toJson(),
  'success': instance.success,
};

ApiResponseCustomerDirectoryView _$ApiResponseCustomerDirectoryViewFromJson(
  Map<String, dynamic> json,
) => ApiResponseCustomerDirectoryView(
  data: json['data'] == null
      ? null
      : CustomerDirectoryView.fromJson(json['data'] as Map<String, dynamic>),
  error: json['error'] == null
      ? null
      : ApiError.fromJson(json['error'] as Map<String, dynamic>),
  success: json['success'] as bool?,
);

Map<String, dynamic> _$ApiResponseCustomerDirectoryViewToJson(
  ApiResponseCustomerDirectoryView instance,
) => <String, dynamic>{
  'data': instance.data?.toJson(),
  'error': instance.error?.toJson(),
  'success': instance.success,
};

ApiResponseCustomerImportPreview _$ApiResponseCustomerImportPreviewFromJson(
  Map<String, dynamic> json,
) => ApiResponseCustomerImportPreview(
  data: json['data'] == null
      ? null
      : CustomerImportPreview.fromJson(json['data'] as Map<String, dynamic>),
  error: json['error'] == null
      ? null
      : ApiError.fromJson(json['error'] as Map<String, dynamic>),
  success: json['success'] as bool?,
);

Map<String, dynamic> _$ApiResponseCustomerImportPreviewToJson(
  ApiResponseCustomerImportPreview instance,
) => <String, dynamic>{
  'data': instance.data?.toJson(),
  'error': instance.error?.toJson(),
  'success': instance.success,
};

ApiResponseCustomerImportResult _$ApiResponseCustomerImportResultFromJson(
  Map<String, dynamic> json,
) => ApiResponseCustomerImportResult(
  data: json['data'] == null
      ? null
      : CustomerImportResult.fromJson(json['data'] as Map<String, dynamic>),
  error: json['error'] == null
      ? null
      : ApiError.fromJson(json['error'] as Map<String, dynamic>),
  success: json['success'] as bool?,
);

Map<String, dynamic> _$ApiResponseCustomerImportResultToJson(
  ApiResponseCustomerImportResult instance,
) => <String, dynamic>{
  'data': instance.data?.toJson(),
  'error': instance.error?.toJson(),
  'success': instance.success,
};

ApiResponseCustomerLiaison _$ApiResponseCustomerLiaisonFromJson(
  Map<String, dynamic> json,
) => ApiResponseCustomerLiaison(
  data: json['data'] == null
      ? null
      : CustomerLiaison.fromJson(json['data'] as Map<String, dynamic>),
  error: json['error'] == null
      ? null
      : ApiError.fromJson(json['error'] as Map<String, dynamic>),
  success: json['success'] as bool?,
);

Map<String, dynamic> _$ApiResponseCustomerLiaisonToJson(
  ApiResponseCustomerLiaison instance,
) => <String, dynamic>{
  'data': instance.data?.toJson(),
  'error': instance.error?.toJson(),
  'success': instance.success,
};

ApiResponseCustomerUserGrantView _$ApiResponseCustomerUserGrantViewFromJson(
  Map<String, dynamic> json,
) => ApiResponseCustomerUserGrantView(
  data: json['data'] == null
      ? null
      : CustomerUserGrantView.fromJson(json['data'] as Map<String, dynamic>),
  error: json['error'] == null
      ? null
      : ApiError.fromJson(json['error'] as Map<String, dynamic>),
  success: json['success'] as bool?,
);

Map<String, dynamic> _$ApiResponseCustomerUserGrantViewToJson(
  ApiResponseCustomerUserGrantView instance,
) => <String, dynamic>{
  'data': instance.data?.toJson(),
  'error': instance.error?.toJson(),
  'success': instance.success,
};

ApiResponseDailyItemView _$ApiResponseDailyItemViewFromJson(
  Map<String, dynamic> json,
) => ApiResponseDailyItemView(
  data: json['data'] == null
      ? null
      : DailyItemView.fromJson(json['data'] as Map<String, dynamic>),
  error: json['error'] == null
      ? null
      : ApiError.fromJson(json['error'] as Map<String, dynamic>),
  success: json['success'] as bool?,
);

Map<String, dynamic> _$ApiResponseDailyItemViewToJson(
  ApiResponseDailyItemView instance,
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

ApiResponseEmployeeContractDisableResult
_$ApiResponseEmployeeContractDisableResultFromJson(Map<String, dynamic> json) =>
    ApiResponseEmployeeContractDisableResult(
      data: json['data'] == null
          ? null
          : EmployeeContractDisableResult.fromJson(
              json['data'] as Map<String, dynamic>,
            ),
      error: json['error'] == null
          ? null
          : ApiError.fromJson(json['error'] as Map<String, dynamic>),
      success: json['success'] as bool?,
    );

Map<String, dynamic> _$ApiResponseEmployeeContractDisableResultToJson(
  ApiResponseEmployeeContractDisableResult instance,
) => <String, dynamic>{
  'data': instance.data?.toJson(),
  'error': instance.error?.toJson(),
  'success': instance.success,
};

ApiResponseEmployeeContractItem _$ApiResponseEmployeeContractItemFromJson(
  Map<String, dynamic> json,
) => ApiResponseEmployeeContractItem(
  data: json['data'] == null
      ? null
      : EmployeeContractItem.fromJson(json['data'] as Map<String, dynamic>),
  error: json['error'] == null
      ? null
      : ApiError.fromJson(json['error'] as Map<String, dynamic>),
  success: json['success'] as bool?,
);

Map<String, dynamic> _$ApiResponseEmployeeContractItemToJson(
  ApiResponseEmployeeContractItem instance,
) => <String, dynamic>{
  'data': instance.data?.toJson(),
  'error': instance.error?.toJson(),
  'success': instance.success,
};

ApiResponseEmployeeContractPage _$ApiResponseEmployeeContractPageFromJson(
  Map<String, dynamic> json,
) => ApiResponseEmployeeContractPage(
  data: json['data'] == null
      ? null
      : EmployeeContractPage.fromJson(json['data'] as Map<String, dynamic>),
  error: json['error'] == null
      ? null
      : ApiError.fromJson(json['error'] as Map<String, dynamic>),
  success: json['success'] as bool?,
);

Map<String, dynamic> _$ApiResponseEmployeeContractPageToJson(
  ApiResponseEmployeeContractPage instance,
) => <String, dynamic>{
  'data': instance.data?.toJson(),
  'error': instance.error?.toJson(),
  'success': instance.success,
};

ApiResponseEmployeeContractRecognition
_$ApiResponseEmployeeContractRecognitionFromJson(Map<String, dynamic> json) =>
    ApiResponseEmployeeContractRecognition(
      data: json['data'] == null
          ? null
          : EmployeeContractRecognition.fromJson(
              json['data'] as Map<String, dynamic>,
            ),
      error: json['error'] == null
          ? null
          : ApiError.fromJson(json['error'] as Map<String, dynamic>),
      success: json['success'] as bool?,
    );

Map<String, dynamic> _$ApiResponseEmployeeContractRecognitionToJson(
  ApiResponseEmployeeContractRecognition instance,
) => <String, dynamic>{
  'data': instance.data?.toJson(),
  'error': instance.error?.toJson(),
  'success': instance.success,
};

ApiResponseEmployeeContractReminderResponse
_$ApiResponseEmployeeContractReminderResponseFromJson(
  Map<String, dynamic> json,
) => ApiResponseEmployeeContractReminderResponse(
  data: json['data'] == null
      ? null
      : EmployeeContractReminderResponse.fromJson(
          json['data'] as Map<String, dynamic>,
        ),
  error: json['error'] == null
      ? null
      : ApiError.fromJson(json['error'] as Map<String, dynamic>),
  success: json['success'] as bool?,
);

Map<String, dynamic> _$ApiResponseEmployeeContractReminderResponseToJson(
  ApiResponseEmployeeContractReminderResponse instance,
) => <String, dynamic>{
  'data': instance.data?.toJson(),
  'error': instance.error?.toJson(),
  'success': instance.success,
};

ApiResponseEmployeeContractUpload _$ApiResponseEmployeeContractUploadFromJson(
  Map<String, dynamic> json,
) => ApiResponseEmployeeContractUpload(
  data: json['data'] == null
      ? null
      : EmployeeContractUpload.fromJson(json['data'] as Map<String, dynamic>),
  error: json['error'] == null
      ? null
      : ApiError.fromJson(json['error'] as Map<String, dynamic>),
  success: json['success'] as bool?,
);

Map<String, dynamic> _$ApiResponseEmployeeContractUploadToJson(
  ApiResponseEmployeeContractUpload instance,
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

ApiResponseListDailyItemView _$ApiResponseListDailyItemViewFromJson(
  Map<String, dynamic> json,
) => ApiResponseListDailyItemView(
  data:
      (json['data'] as List<dynamic>?)
          ?.map((e) => DailyItemView.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
  error: json['error'] == null
      ? null
      : ApiError.fromJson(json['error'] as Map<String, dynamic>),
  success: json['success'] as bool?,
);

Map<String, dynamic> _$ApiResponseListDailyItemViewToJson(
  ApiResponseListDailyItemView instance,
) => <String, dynamic>{
  'data': instance.data?.map((e) => e.toJson()).toList(),
  'error': instance.error?.toJson(),
  'success': instance.success,
};

ApiResponseListHolidayCalendarDayView
_$ApiResponseListHolidayCalendarDayViewFromJson(Map<String, dynamic> json) =>
    ApiResponseListHolidayCalendarDayView(
      data:
          (json['data'] as List<dynamic>?)
              ?.map(
                (e) =>
                    HolidayCalendarDayView.fromJson(e as Map<String, dynamic>),
              )
              .toList() ??
          [],
      diagnostics: json['diagnostics'] == null
          ? null
          : HolidayCalendarDiagnosticsView.fromJson(
              json['diagnostics'] as Map<String, dynamic>,
            ),
      error: json['error'] == null
          ? null
          : ApiError.fromJson(json['error'] as Map<String, dynamic>),
      success: json['success'] as bool,
    );

Map<String, dynamic> _$ApiResponseListHolidayCalendarDayViewToJson(
  ApiResponseListHolidayCalendarDayView instance,
) => <String, dynamic>{
  'data': instance.data.map((e) => e.toJson()).toList(),
  'diagnostics': instance.diagnostics?.toJson(),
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

ApiResponseListTagView _$ApiResponseListTagViewFromJson(
  Map<String, dynamic> json,
) => ApiResponseListTagView(
  data:
      (json['data'] as List<dynamic>?)
          ?.map((e) => TagView.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
  error: json['error'] == null
      ? null
      : ApiError.fromJson(json['error'] as Map<String, dynamic>),
  success: json['success'] as bool?,
);

Map<String, dynamic> _$ApiResponseListTagViewToJson(
  ApiResponseListTagView instance,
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

ApiResponseNotificationDetail _$ApiResponseNotificationDetailFromJson(
  Map<String, dynamic> json,
) => ApiResponseNotificationDetail(
  data: json['data'] == null
      ? null
      : NotificationDetail.fromJson(json['data'] as Map<String, dynamic>),
  error: json['error'] == null
      ? null
      : ApiError.fromJson(json['error'] as Map<String, dynamic>),
  success: json['success'] as bool?,
);

Map<String, dynamic> _$ApiResponseNotificationDetailToJson(
  ApiResponseNotificationDetail instance,
) => <String, dynamic>{
  'data': instance.data?.toJson(),
  'error': instance.error?.toJson(),
  'success': instance.success,
};

ApiResponseNotificationRead _$ApiResponseNotificationReadFromJson(
  Map<String, dynamic> json,
) => ApiResponseNotificationRead(
  data: json['data'] == null
      ? null
      : NotificationRead.fromJson(json['data'] as Map<String, dynamic>),
  error: json['error'] == null
      ? null
      : ApiError.fromJson(json['error'] as Map<String, dynamic>),
  success: json['success'] as bool?,
);

Map<String, dynamic> _$ApiResponseNotificationReadToJson(
  ApiResponseNotificationRead instance,
) => <String, dynamic>{
  'data': instance.data?.toJson(),
  'error': instance.error?.toJson(),
  'success': instance.success,
};

ApiResponseNotificationUnread _$ApiResponseNotificationUnreadFromJson(
  Map<String, dynamic> json,
) => ApiResponseNotificationUnread(
  data: json['data'] == null
      ? null
      : NotificationUnread.fromJson(json['data'] as Map<String, dynamic>),
  error: json['error'] == null
      ? null
      : ApiError.fromJson(json['error'] as Map<String, dynamic>),
  success: json['success'] as bool?,
);

Map<String, dynamic> _$ApiResponseNotificationUnreadToJson(
  ApiResponseNotificationUnread instance,
) => <String, dynamic>{
  'data': instance.data?.toJson(),
  'error': instance.error?.toJson(),
  'success': instance.success,
};

ApiResponsePageResultAuditLogItem _$ApiResponsePageResultAuditLogItemFromJson(
  Map<String, dynamic> json,
) => ApiResponsePageResultAuditLogItem(
  data: json['data'] == null
      ? null
      : PageResultAuditLogItem.fromJson(json['data'] as Map<String, dynamic>),
  error: json['error'] == null
      ? null
      : ApiError.fromJson(json['error'] as Map<String, dynamic>),
  success: json['success'] as bool?,
);

Map<String, dynamic> _$ApiResponsePageResultAuditLogItemToJson(
  ApiResponsePageResultAuditLogItem instance,
) => <String, dynamic>{
  'data': instance.data?.toJson(),
  'error': instance.error?.toJson(),
  'success': instance.success,
};

ApiResponsePageResultCommentView _$ApiResponsePageResultCommentViewFromJson(
  Map<String, dynamic> json,
) => ApiResponsePageResultCommentView(
  data: json['data'] == null
      ? null
      : PageResultCommentView.fromJson(json['data'] as Map<String, dynamic>),
  error: json['error'] == null
      ? null
      : ApiError.fromJson(json['error'] as Map<String, dynamic>),
  success: json['success'] as bool?,
);

Map<String, dynamic> _$ApiResponsePageResultCommentViewToJson(
  ApiResponsePageResultCommentView instance,
) => <String, dynamic>{
  'data': instance.data?.toJson(),
  'error': instance.error?.toJson(),
  'success': instance.success,
};

ApiResponsePageResultCustomerDetail
_$ApiResponsePageResultCustomerDetailFromJson(Map<String, dynamic> json) =>
    ApiResponsePageResultCustomerDetail(
      data: json['data'] == null
          ? null
          : PageResultCustomerDetail.fromJson(
              json['data'] as Map<String, dynamic>,
            ),
      error: json['error'] == null
          ? null
          : ApiError.fromJson(json['error'] as Map<String, dynamic>),
      success: json['success'] as bool?,
    );

Map<String, dynamic> _$ApiResponsePageResultCustomerDetailToJson(
  ApiResponsePageResultCustomerDetail instance,
) => <String, dynamic>{
  'data': instance.data?.toJson(),
  'error': instance.error?.toJson(),
  'success': instance.success,
};

ApiResponsePageResultCustomerLiaison
_$ApiResponsePageResultCustomerLiaisonFromJson(Map<String, dynamic> json) =>
    ApiResponsePageResultCustomerLiaison(
      data: json['data'] == null
          ? null
          : PageResultCustomerLiaison.fromJson(
              json['data'] as Map<String, dynamic>,
            ),
      error: json['error'] == null
          ? null
          : ApiError.fromJson(json['error'] as Map<String, dynamic>),
      success: json['success'] as bool?,
    );

Map<String, dynamic> _$ApiResponsePageResultCustomerLiaisonToJson(
  ApiResponsePageResultCustomerLiaison instance,
) => <String, dynamic>{
  'data': instance.data?.toJson(),
  'error': instance.error?.toJson(),
  'success': instance.success,
};

ApiResponsePageResultCustomerSummary
_$ApiResponsePageResultCustomerSummaryFromJson(Map<String, dynamic> json) =>
    ApiResponsePageResultCustomerSummary(
      data: json['data'] == null
          ? null
          : PageResultCustomerSummary.fromJson(
              json['data'] as Map<String, dynamic>,
            ),
      error: json['error'] == null
          ? null
          : ApiError.fromJson(json['error'] as Map<String, dynamic>),
      success: json['success'] as bool?,
    );

Map<String, dynamic> _$ApiResponsePageResultCustomerSummaryToJson(
  ApiResponsePageResultCustomerSummary instance,
) => <String, dynamic>{
  'data': instance.data?.toJson(),
  'error': instance.error?.toJson(),
  'success': instance.success,
};

ApiResponsePageResultCustomerUserGrantView
_$ApiResponsePageResultCustomerUserGrantViewFromJson(
  Map<String, dynamic> json,
) => ApiResponsePageResultCustomerUserGrantView(
  data: json['data'] == null
      ? null
      : PageResultCustomerUserGrantView.fromJson(
          json['data'] as Map<String, dynamic>,
        ),
  error: json['error'] == null
      ? null
      : ApiError.fromJson(json['error'] as Map<String, dynamic>),
  success: json['success'] as bool?,
);

Map<String, dynamic> _$ApiResponsePageResultCustomerUserGrantViewToJson(
  ApiResponsePageResultCustomerUserGrantView instance,
) => <String, dynamic>{
  'data': instance.data?.toJson(),
  'error': instance.error?.toJson(),
  'success': instance.success,
};

ApiResponsePageResultDepartmentListSummary
_$ApiResponsePageResultDepartmentListSummaryFromJson(
  Map<String, dynamic> json,
) => ApiResponsePageResultDepartmentListSummary(
  data: json['data'] == null
      ? null
      : PageResultDepartmentListSummary.fromJson(
          json['data'] as Map<String, dynamic>,
        ),
  error: json['error'] == null
      ? null
      : ApiError.fromJson(json['error'] as Map<String, dynamic>),
  success: json['success'] as bool?,
);

Map<String, dynamic> _$ApiResponsePageResultDepartmentListSummaryToJson(
  ApiResponsePageResultDepartmentListSummary instance,
) => <String, dynamic>{
  'data': instance.data?.toJson(),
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

ApiResponsePageResultJournalScopeView
_$ApiResponsePageResultJournalScopeViewFromJson(Map<String, dynamic> json) =>
    ApiResponsePageResultJournalScopeView(
      data: json['data'] == null
          ? null
          : PageResultJournalScopeView.fromJson(
              json['data'] as Map<String, dynamic>,
            ),
      error: json['error'] == null
          ? null
          : ApiError.fromJson(json['error'] as Map<String, dynamic>),
      success: json['success'] as bool?,
    );

Map<String, dynamic> _$ApiResponsePageResultJournalScopeViewToJson(
  ApiResponsePageResultJournalScopeView instance,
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

ApiResponsePageResultNotificationSummary
_$ApiResponsePageResultNotificationSummaryFromJson(Map<String, dynamic> json) =>
    ApiResponsePageResultNotificationSummary(
      data: json['data'] == null
          ? null
          : PageResultNotificationSummary.fromJson(
              json['data'] as Map<String, dynamic>,
            ),
      error: json['error'] == null
          ? null
          : ApiError.fromJson(json['error'] as Map<String, dynamic>),
      success: json['success'] as bool?,
    );

Map<String, dynamic> _$ApiResponsePageResultNotificationSummaryToJson(
  ApiResponsePageResultNotificationSummary instance,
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

ApiResponsePageResultTagView _$ApiResponsePageResultTagViewFromJson(
  Map<String, dynamic> json,
) => ApiResponsePageResultTagView(
  data: json['data'] == null
      ? null
      : PageResultTagView.fromJson(json['data'] as Map<String, dynamic>),
  error: json['error'] == null
      ? null
      : ApiError.fromJson(json['error'] as Map<String, dynamic>),
  success: json['success'] as bool?,
);

Map<String, dynamic> _$ApiResponsePageResultTagViewToJson(
  ApiResponsePageResultTagView instance,
) => <String, dynamic>{
  'data': instance.data?.toJson(),
  'error': instance.error?.toJson(),
  'success': instance.success,
};

ApiResponsePageResultTaskHistoryTask
_$ApiResponsePageResultTaskHistoryTaskFromJson(Map<String, dynamic> json) =>
    ApiResponsePageResultTaskHistoryTask(
      data: json['data'] == null
          ? null
          : PageResultTaskHistoryTask.fromJson(
              json['data'] as Map<String, dynamic>,
            ),
      error: json['error'] == null
          ? null
          : ApiError.fromJson(json['error'] as Map<String, dynamic>),
      success: json['success'] as bool?,
    );

Map<String, dynamic> _$ApiResponsePageResultTaskHistoryTaskToJson(
  ApiResponsePageResultTaskHistoryTask instance,
) => <String, dynamic>{
  'data': instance.data?.toJson(),
  'error': instance.error?.toJson(),
  'success': instance.success,
};

ApiResponsePageResultTaskHistoryVersion
_$ApiResponsePageResultTaskHistoryVersionFromJson(Map<String, dynamic> json) =>
    ApiResponsePageResultTaskHistoryVersion(
      data: json['data'] == null
          ? null
          : PageResultTaskHistoryVersion.fromJson(
              json['data'] as Map<String, dynamic>,
            ),
      error: json['error'] == null
          ? null
          : ApiError.fromJson(json['error'] as Map<String, dynamic>),
      success: json['success'] as bool?,
    );

Map<String, dynamic> _$ApiResponsePageResultTaskHistoryVersionToJson(
  ApiResponsePageResultTaskHistoryVersion instance,
) => <String, dynamic>{
  'data': instance.data?.toJson(),
  'error': instance.error?.toJson(),
  'success': instance.success,
};

ApiResponsePageResultTaskSummaryResponse
_$ApiResponsePageResultTaskSummaryResponseFromJson(Map<String, dynamic> json) =>
    ApiResponsePageResultTaskSummaryResponse(
      data: json['data'] == null
          ? null
          : PageResultTaskSummaryResponse.fromJson(
              json['data'] as Map<String, dynamic>,
            ),
      error: json['error'] == null
          ? null
          : ApiError.fromJson(json['error'] as Map<String, dynamic>),
      success: json['success'] as bool?,
    );

Map<String, dynamic> _$ApiResponsePageResultTaskSummaryResponseToJson(
  ApiResponsePageResultTaskSummaryResponse instance,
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

ApiResponsePersonCalendarOverview _$ApiResponsePersonCalendarOverviewFromJson(
  Map<String, dynamic> json,
) => ApiResponsePersonCalendarOverview(
  data: json['data'] == null
      ? null
      : PersonCalendarOverview.fromJson(json['data'] as Map<String, dynamic>),
  error: json['error'] == null
      ? null
      : ApiError.fromJson(json['error'] as Map<String, dynamic>),
  success: json['success'] as bool?,
);

Map<String, dynamic> _$ApiResponsePersonCalendarOverviewToJson(
  ApiResponsePersonCalendarOverview instance,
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

ApiResponseSessionInfo _$ApiResponseSessionInfoFromJson(
  Map<String, dynamic> json,
) => ApiResponseSessionInfo(
  data: json['data'] == null
      ? null
      : SessionInfo.fromJson(json['data'] as Map<String, dynamic>),
  error: json['error'] == null
      ? null
      : ApiError.fromJson(json['error'] as Map<String, dynamic>),
  success: json['success'] as bool?,
);

Map<String, dynamic> _$ApiResponseSessionInfoToJson(
  ApiResponseSessionInfo instance,
) => <String, dynamic>{
  'data': instance.data?.toJson(),
  'error': instance.error?.toJson(),
  'success': instance.success,
};

ApiResponseSetupStatus _$ApiResponseSetupStatusFromJson(
  Map<String, dynamic> json,
) => ApiResponseSetupStatus(
  data: json['data'] == null
      ? null
      : SetupStatus.fromJson(json['data'] as Map<String, dynamic>),
  error: json['error'] == null
      ? null
      : ApiError.fromJson(json['error'] as Map<String, dynamic>),
  success: json['success'] as bool?,
);

Map<String, dynamic> _$ApiResponseSetupStatusToJson(
  ApiResponseSetupStatus instance,
) => <String, dynamic>{
  'data': instance.data?.toJson(),
  'error': instance.error?.toJson(),
  'success': instance.success,
};

ApiResponseTagView _$ApiResponseTagViewFromJson(Map<String, dynamic> json) =>
    ApiResponseTagView(
      data: json['data'] == null
          ? null
          : TagView.fromJson(json['data'] as Map<String, dynamic>),
      error: json['error'] == null
          ? null
          : ApiError.fromJson(json['error'] as Map<String, dynamic>),
      success: json['success'] as bool?,
    );

Map<String, dynamic> _$ApiResponseTagViewToJson(ApiResponseTagView instance) =>
    <String, dynamic>{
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

ApiResponseTaskHistoryDetail _$ApiResponseTaskHistoryDetailFromJson(
  Map<String, dynamic> json,
) => ApiResponseTaskHistoryDetail(
  data: json['data'] == null
      ? null
      : TaskHistoryDetail.fromJson(json['data'] as Map<String, dynamic>),
  error: json['error'] == null
      ? null
      : ApiError.fromJson(json['error'] as Map<String, dynamic>),
  success: json['success'] as bool?,
);

Map<String, dynamic> _$ApiResponseTaskHistoryDetailToJson(
  ApiResponseTaskHistoryDetail instance,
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

AuditDayStat _$AuditDayStatFromJson(Map<String, dynamic> json) => AuditDayStat(
  date: json['date'] == null ? null : DateTime.parse(json['date'] as String),
  failed: (json['failed'] as num?)?.toInt(),
  future: json['future'] as bool?,
  success: (json['success'] as num?)?.toInt(),
  total: (json['total'] as num?)?.toInt(),
);

Map<String, dynamic> _$AuditDayStatToJson(AuditDayStat instance) =>
    <String, dynamic>{
      'date': _dateToJson(instance.date),
      'failed': instance.failed,
      'future': instance.future,
      'success': instance.success,
      'total': instance.total,
    };

AuditLogItem _$AuditLogItemFromJson(Map<String, dynamic> json) => AuditLogItem(
  action: auditLogItemActionNullableFromJson(json['action']),
  actorName: json['actorName'] as String?,
  actorPosition: json['actorPosition'] as String?,
  actorUserId: (json['actorUserId'] as num?)?.toInt(),
  afterJson: json['afterJson'] as Map<String, dynamic>?,
  afterTruncated: json['afterTruncated'] as bool?,
  beforeJson: json['beforeJson'] as Map<String, dynamic>?,
  beforeTruncated: json['beforeTruncated'] as bool?,
  errorCode: json['errorCode'] as String?,
  errorReason: json['errorReason'] as String?,
  id: (json['id'] as num?)?.toInt(),
  occurredAt: json['occurredAt'] == null
      ? null
      : DateTime.parse(json['occurredAt'] as String),
  relatedId: (json['relatedId'] as num?)?.toInt(),
  relatedType: auditLogItemRelatedTypeNullableFromJson(json['relatedType']),
  success: json['success'] as bool?,
  targetId: (json['targetId'] as num?)?.toInt(),
  targetType: auditLogItemTargetTypeNullableFromJson(json['targetType']),
);

Map<String, dynamic> _$AuditLogItemToJson(
  AuditLogItem instance,
) => <String, dynamic>{
  'action': auditLogItemActionNullableToJson(instance.action),
  'actorName': instance.actorName,
  'actorPosition': instance.actorPosition,
  'actorUserId': instance.actorUserId,
  'afterJson': instance.afterJson,
  'afterTruncated': instance.afterTruncated,
  'beforeJson': instance.beforeJson,
  'beforeTruncated': instance.beforeTruncated,
  'errorCode': instance.errorCode,
  'errorReason': instance.errorReason,
  'id': instance.id,
  'occurredAt': instance.occurredAt?.toIso8601String(),
  'relatedId': instance.relatedId,
  'relatedType': auditLogItemRelatedTypeNullableToJson(instance.relatedType),
  'success': instance.success,
  'targetId': instance.targetId,
  'targetType': auditLogItemTargetTypeNullableToJson(instance.targetType),
};

AuditStatsResponse _$AuditStatsResponseFromJson(Map<String, dynamic> json) =>
    AuditStatsResponse(
      asOf: json['asOf'] == null
          ? null
          : DateTime.parse(json['asOf'] as String),
      days:
          (json['days'] as List<dynamic>?)
              ?.map((e) => AuditDayStat.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
      failed: (json['failed'] as num?)?.toInt(),
      succeeded: (json['succeeded'] as num?)?.toInt(),
      total: (json['total'] as num?)?.toInt(),
      windowEnd: json['windowEnd'] == null
          ? null
          : DateTime.parse(json['windowEnd'] as String),
      windowStart: json['windowStart'] == null
          ? null
          : DateTime.parse(json['windowStart'] as String),
    );

Map<String, dynamic> _$AuditStatsResponseToJson(AuditStatsResponse instance) =>
    <String, dynamic>{
      'asOf': _dateToJson(instance.asOf),
      'days': instance.days?.map((e) => e.toJson()).toList(),
      'failed': instance.failed,
      'succeeded': instance.succeeded,
      'total': instance.total,
      'windowEnd': _dateToJson(instance.windowEnd),
      'windowStart': _dateToJson(instance.windowStart),
    };

AuthMetricsResponse _$AuthMetricsResponseFromJson(Map<String, dynamic> json) =>
    AuthMetricsResponse(
      counts: json['counts'] as Map<String, dynamic>?,
      droppedSinceStartup: (json['droppedSinceStartup'] as num?)?.toInt(),
      from: json['from'] == null
          ? null
          : DateTime.parse(json['from'] as String),
      oldestRetainedAt: json['oldestRetainedAt'] == null
          ? null
          : DateTime.parse(json['oldestRetainedAt'] as String),
      sampledEvents: (json['sampledEvents'] as num?)?.toInt(),
      to: json['to'] == null ? null : DateTime.parse(json['to'] as String),
      truncated: json['truncated'] as bool?,
    );

Map<String, dynamic> _$AuthMetricsResponseToJson(
  AuthMetricsResponse instance,
) => <String, dynamic>{
  'counts': instance.counts,
  'droppedSinceStartup': instance.droppedSinceStartup,
  'from': instance.from?.toIso8601String(),
  'oldestRetainedAt': instance.oldestRetainedAt?.toIso8601String(),
  'sampledEvents': instance.sampledEvents,
  'to': instance.to?.toIso8601String(),
  'truncated': instance.truncated,
};

AuthUser _$AuthUserFromJson(Map<String, dynamic> json) => AuthUser(
  position: json['position'] as String?,
  realName: json['realName'] as String?,
  userId: (json['userId'] as num?)?.toInt(),
  username: json['username'] as String?,
);

Map<String, dynamic> _$AuthUserToJson(AuthUser instance) => <String, dynamic>{
  'position': instance.position,
  'realName': instance.realName,
  'userId': instance.userId,
  'username': instance.username,
};

AvatarUpload _$AvatarUploadFromJson(Map<String, dynamic> json) =>
    AvatarUpload(avatarUrl: json['avatarUrl'] as String?);

Map<String, dynamic> _$AvatarUploadToJson(AvatarUpload instance) =>
    <String, dynamic>{'avatarUrl': instance.avatarUrl};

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

CommentView _$CommentViewFromJson(Map<String, dynamic> json) => CommentView(
  authorName: json['authorName'] as String?,
  comment: json['comment'] as String?,
  commentId: (json['commentId'] as num?)?.toInt(),
  createdAt: json['createdAt'] == null
      ? null
      : DateTime.parse(json['createdAt'] as String),
  creatorId: (json['creatorId'] as num?)?.toInt(),
);

Map<String, dynamic> _$CommentViewToJson(CommentView instance) =>
    <String, dynamic>{
      'authorName': instance.authorName,
      'comment': instance.comment,
      'commentId': instance.commentId,
      'createdAt': instance.createdAt?.toIso8601String(),
      'creatorId': instance.creatorId,
    };

CommentWrite _$CommentWriteFromJson(Map<String, dynamic> json) => CommentWrite(
  comment: json['comment'] as String,
  targetId: (json['targetId'] as num?)?.toInt(),
  targetType: commentWriteTargetTypeFromJson(json['targetType']),
);

Map<String, dynamic> _$CommentWriteToJson(CommentWrite instance) =>
    <String, dynamic>{
      'comment': instance.comment,
      'targetId': instance.targetId,
      'targetType': commentWriteTargetTypeToJson(instance.targetType),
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

CountResult _$CountResultFromJson(Map<String, dynamic> json) =>
    CountResult(count: (json['count'] as num?)?.toInt());

Map<String, dynamic> _$CountResultToJson(CountResult instance) =>
    <String, dynamic>{'count': instance.count};

Coverage _$CoverageFromJson(Map<String, dynamic> json) => Coverage(
  endExclusive: DateTime.parse(json['endExclusive'] as String),
  startInclusive: DateTime.parse(json['startInclusive'] as String),
);

Map<String, dynamic> _$CoverageToJson(Coverage instance) => <String, dynamic>{
  'endExclusive': _dateToJson(instance.endExclusive),
  'startInclusive': _dateToJson(instance.startInclusive),
};

CreateDepartmentRequest _$CreateDepartmentRequestFromJson(
  Map<String, dynamic> json,
) => CreateDepartmentRequest(deptName: json['deptName'] as String);

Map<String, dynamic> _$CreateDepartmentRequestToJson(
  CreateDepartmentRequest instance,
) => <String, dynamic>{'deptName': instance.deptName};

CreateRequest _$CreateRequestFromJson(Map<String, dynamic> json) =>
    CreateRequest(
      contract: EmployeeContractCreateRequest.fromJson(
        json['contract'] as Map<String, dynamic>,
      ),
      email: json['email'] as String?,
      idCard: json['idCard'] as String,
      mbti: json['mbti'] as String?,
      phone: json['phone'] as String?,
      realName: json['realName'] as String,
      username: json['username'] as String?,
    );

Map<String, dynamic> _$CreateRequestToJson(CreateRequest instance) =>
    <String, dynamic>{
      'contract': instance.contract.toJson(),
      'email': instance.email,
      'idCard': instance.idCard,
      'mbti': instance.mbti,
      'phone': instance.phone,
      'realName': instance.realName,
      'username': instance.username,
    };

CreateTeamRequest _$CreateTeamRequestFromJson(Map<String, dynamic> json) =>
    CreateTeamRequest(
      deptId: (json['deptId'] as num?)?.toInt(),
      teamName: json['teamName'] as String,
    );

Map<String, dynamic> _$CreateTeamRequestToJson(CreateTeamRequest instance) =>
    <String, dynamic>{'deptId': instance.deptId, 'teamName': instance.teamName};

CustomerContact _$CustomerContactFromJson(Map<String, dynamic> json) =>
    CustomerContact(
      contactName: json['contactName'] as String?,
      contactPhone: json['contactPhone'] as String?,
    );

Map<String, dynamic> _$CustomerContactToJson(CustomerContact instance) =>
    <String, dynamic>{
      'contactName': instance.contactName,
      'contactPhone': instance.contactPhone,
    };

CustomerCreateRequest _$CustomerCreateRequestFromJson(
  Map<String, dynamic> json,
) => CustomerCreateRequest(
  activityParticipationCount: (json['activityParticipationCount'] as num?)
      ?.toInt(),
  address: json['address'] as String?,
  benefitsReturnedAmount: json['benefitsReturnedAmount'] as String?,
  contactName: json['contactName'] as String?,
  contactPhone: json['contactPhone'] as String?,
  customerType: customerCreateRequestCustomerTypeFromJson(json['customerType']),
  membershipExpiresOn: json['membershipExpiresOn'] == null
      ? null
      : DateTime.parse(json['membershipExpiresOn'] as String),
  name: json['name'] as String,
  noWinCount: (json['noWinCount'] as num?)?.toInt(),
  notes: json['notes'] as String?,
);

Map<String, dynamic> _$CustomerCreateRequestToJson(
  CustomerCreateRequest instance,
) => <String, dynamic>{
  'activityParticipationCount': instance.activityParticipationCount,
  'address': instance.address,
  'benefitsReturnedAmount': instance.benefitsReturnedAmount,
  'contactName': instance.contactName,
  'contactPhone': instance.contactPhone,
  'customerType': customerCreateRequestCustomerTypeToJson(
    instance.customerType,
  ),
  'membershipExpiresOn': _dateToJson(instance.membershipExpiresOn),
  'name': instance.name,
  'noWinCount': instance.noWinCount,
  'notes': instance.notes,
};

CustomerDetail _$CustomerDetailFromJson(Map<String, dynamic> json) =>
    CustomerDetail(
      activityParticipationCount: (json['activityParticipationCount'] as num?)
          ?.toInt(),
      address: json['address'] as String?,
      benefitsReturnedAmount: json['benefitsReturnedAmount'] as String?,
      contact: json['contact'] == null
          ? null
          : CustomerContact.fromJson(json['contact'] as Map<String, dynamic>),
      customerType: customerDetailCustomerTypeFromJson(json['customerType']),
      id: (json['id'] as num).toInt(),
      membershipExpiresOn: json['membershipExpiresOn'] == null
          ? null
          : DateTime.parse(json['membershipExpiresOn'] as String),
      name: json['name'] as String,
      noWinCount: (json['noWinCount'] as num?)?.toInt(),
      notes: json['notes'] as String?,
      sourceOrderAt: (json['sourceOrderAt'] as num?)?.toInt(),
    );

Map<String, dynamic> _$CustomerDetailToJson(CustomerDetail instance) =>
    <String, dynamic>{
      'activityParticipationCount': instance.activityParticipationCount,
      'address': instance.address,
      'benefitsReturnedAmount': instance.benefitsReturnedAmount,
      'contact': instance.contact?.toJson(),
      'customerType': customerDetailCustomerTypeToJson(instance.customerType),
      'id': instance.id,
      'membershipExpiresOn': _dateToJson(instance.membershipExpiresOn),
      'name': instance.name,
      'noWinCount': instance.noWinCount,
      'notes': instance.notes,
      'sourceOrderAt': instance.sourceOrderAt,
    };

CustomerDirectorySection _$CustomerDirectorySectionFromJson(
  Map<String, dynamic> json,
) => CustomerDirectorySection(
  count: (json['count'] as num).toInt(),
  firstOffset: (json['firstOffset'] as num).toInt(),
  key: json['key'] as String,
);

Map<String, dynamic> _$CustomerDirectorySectionToJson(
  CustomerDirectorySection instance,
) => <String, dynamic>{
  'count': instance.count,
  'firstOffset': instance.firstOffset,
  'key': instance.key,
};

CustomerDirectoryView _$CustomerDirectoryViewFromJson(
  Map<String, dynamic> json,
) => CustomerDirectoryView(
  result: PageResultCustomerDetail.fromJson(
    json['result'] as Map<String, dynamic>,
  ),
  sections:
      (json['sections'] as List<dynamic>?)
          ?.map(
            (e) => CustomerDirectorySection.fromJson(e as Map<String, dynamic>),
          )
          .toList() ??
      [],
);

Map<String, dynamic> _$CustomerDirectoryViewToJson(
  CustomerDirectoryView instance,
) => <String, dynamic>{
  'result': instance.result.toJson(),
  'sections': instance.sections.map((e) => e.toJson()).toList(),
};

CustomerImportExisting _$CustomerImportExistingFromJson(
  Map<String, dynamic> json,
) => CustomerImportExisting(
  customerType: customerImportExistingCustomerTypeNullableFromJson(
    json['customerType'],
  ),
  membershipExpiresOn: json['membershipExpiresOn'] == null
      ? null
      : DateTime.parse(json['membershipExpiresOn'] as String),
  notes: json['notes'] as String?,
  sourceOrderAt: (json['sourceOrderAt'] as num?)?.toInt(),
  updatedAt: json['updatedAt'] == null
      ? null
      : DateTime.parse(json['updatedAt'] as String),
);

Map<String, dynamic> _$CustomerImportExistingToJson(
  CustomerImportExisting instance,
) => <String, dynamic>{
  'customerType': customerImportExistingCustomerTypeNullableToJson(
    instance.customerType,
  ),
  'membershipExpiresOn': _dateToJson(instance.membershipExpiresOn),
  'notes': instance.notes,
  'sourceOrderAt': instance.sourceOrderAt,
  'updatedAt': instance.updatedAt?.toIso8601String(),
};

CustomerImportFields _$CustomerImportFieldsFromJson(
  Map<String, dynamic> json,
) => CustomerImportFields(
  activityParticipationCount: (json['activityParticipationCount'] as num?)
      ?.toInt(),
  benefitsReturnedAmount: json['benefitsReturnedAmount'] as String?,
  customerType: customerImportFieldsCustomerTypeNullableFromJson(
    json['customerType'],
  ),
  membershipExpiresOn: json['membershipExpiresOn'] == null
      ? null
      : DateTime.parse(json['membershipExpiresOn'] as String),
  name: json['name'] as String?,
  noWinCount: (json['noWinCount'] as num?)?.toInt(),
  notes: json['notes'] as String?,
);

Map<String, dynamic> _$CustomerImportFieldsToJson(
  CustomerImportFields instance,
) => <String, dynamic>{
  'activityParticipationCount': instance.activityParticipationCount,
  'benefitsReturnedAmount': instance.benefitsReturnedAmount,
  'customerType': customerImportFieldsCustomerTypeNullableToJson(
    instance.customerType,
  ),
  'membershipExpiresOn': _dateToJson(instance.membershipExpiresOn),
  'name': instance.name,
  'noWinCount': instance.noWinCount,
  'notes': instance.notes,
};

CustomerImportPreview _$CustomerImportPreviewFromJson(
  Map<String, dynamic> json,
) => CustomerImportPreview(
  rows:
      (json['rows'] as List<dynamic>?)
          ?.map(
            (e) => CustomerImportPreviewRow.fromJson(e as Map<String, dynamic>),
          )
          .toList() ??
      [],
  summary: json['summary'] == null
      ? null
      : CustomerImportPreviewSummary.fromJson(
          json['summary'] as Map<String, dynamic>,
        ),
);

Map<String, dynamic> _$CustomerImportPreviewToJson(
  CustomerImportPreview instance,
) => <String, dynamic>{
  'rows': instance.rows?.map((e) => e.toJson()).toList(),
  'summary': instance.summary?.toJson(),
};

CustomerImportPreviewRow _$CustomerImportPreviewRowFromJson(
  Map<String, dynamic> json,
) => CustomerImportPreviewRow(
  errors: json['errors'] as Map<String, dynamic>?,
  existing: json['existing'] == null
      ? null
      : CustomerImportExisting.fromJson(
          json['existing'] as Map<String, dynamic>,
        ),
  matchedCustomerId: (json['matchedCustomerId'] as num?)?.toInt(),
  row: (json['row'] as num?)?.toInt(),
  status: customerImportPreviewRowStatusNullableFromJson(json['status']),
);

Map<String, dynamic> _$CustomerImportPreviewRowToJson(
  CustomerImportPreviewRow instance,
) => <String, dynamic>{
  'errors': instance.errors,
  'existing': instance.existing?.toJson(),
  'matchedCustomerId': instance.matchedCustomerId,
  'row': instance.row,
  'status': customerImportPreviewRowStatusNullableToJson(instance.status),
};

CustomerImportPreviewSummary _$CustomerImportPreviewSummaryFromJson(
  Map<String, dynamic> json,
) => CustomerImportPreviewSummary(
  conflict: (json['conflict'] as num?)?.toInt(),
  create: (json['create'] as num?)?.toInt(),
  skip: (json['skip'] as num?)?.toInt(),
  update: (json['update'] as num?)?.toInt(),
);

Map<String, dynamic> _$CustomerImportPreviewSummaryToJson(
  CustomerImportPreviewSummary instance,
) => <String, dynamic>{
  'conflict': instance.conflict,
  'create': instance.create,
  'skip': instance.skip,
  'update': instance.update,
};

CustomerImportRequest _$CustomerImportRequestFromJson(
  Map<String, dynamic> json,
) => CustomerImportRequest(
  rows:
      (json['rows'] as List<dynamic>?)
          ?.map((e) => CustomerImportRow.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
);

Map<String, dynamic> _$CustomerImportRequestToJson(
  CustomerImportRequest instance,
) => <String, dynamic>{'rows': instance.rows?.map((e) => e.toJson()).toList()};

CustomerImportResult _$CustomerImportResultFromJson(
  Map<String, dynamic> json,
) => CustomerImportResult(
  created: (json['created'] as num?)?.toInt(),
  errors:
      (json['errors'] as List<dynamic>?)?.map((e) => e as String).toList() ??
      [],
  skipped: (json['skipped'] as num?)?.toInt(),
  skippedRows:
      (json['skippedRows'] as List<dynamic>?)
          ?.map(
            (e) => CustomerImportSkippedRow.fromJson(e as Map<String, dynamic>),
          )
          .toList() ??
      [],
  updated: (json['updated'] as num?)?.toInt(),
);

Map<String, dynamic> _$CustomerImportResultToJson(
  CustomerImportResult instance,
) => <String, dynamic>{
  'created': instance.created,
  'errors': instance.errors,
  'skipped': instance.skipped,
  'skippedRows': instance.skippedRows?.map((e) => e.toJson()).toList(),
  'updated': instance.updated,
};

CustomerImportRow _$CustomerImportRowFromJson(Map<String, dynamic> json) =>
    CustomerImportRow(
      customer: json['customer'] == null
          ? null
          : CustomerImportFields.fromJson(
              json['customer'] as Map<String, dynamic>,
            ),
      expectedCustomerId: (json['expectedCustomerId'] as num?)?.toInt(),
      expectedCustomerUpdatedAt: json['expectedCustomerUpdatedAt'] == null
          ? null
          : DateTime.parse(json['expectedCustomerUpdatedAt'] as String),
      row: (json['row'] as num?)?.toInt(),
      sourceOrderAt: (json['sourceOrderAt'] as num?)?.toInt(),
    );

Map<String, dynamic> _$CustomerImportRowToJson(CustomerImportRow instance) =>
    <String, dynamic>{
      'customer': instance.customer?.toJson(),
      'expectedCustomerId': instance.expectedCustomerId,
      'expectedCustomerUpdatedAt': instance.expectedCustomerUpdatedAt
          ?.toIso8601String(),
      'row': instance.row,
      'sourceOrderAt': instance.sourceOrderAt,
    };

CustomerImportSkippedRow _$CustomerImportSkippedRowFromJson(
  Map<String, dynamic> json,
) => CustomerImportSkippedRow(
  name: json['name'] as String?,
  reason: json['reason'] as String?,
  row: (json['row'] as num?)?.toInt(),
);

Map<String, dynamic> _$CustomerImportSkippedRowToJson(
  CustomerImportSkippedRow instance,
) => <String, dynamic>{
  'name': instance.name,
  'reason': instance.reason,
  'row': instance.row,
};

CustomerLiaison _$CustomerLiaisonFromJson(Map<String, dynamic> json) =>
    CustomerLiaison(
      authorName: json['authorName'] as String,
      authorUserId: (json['authorUserId'] as num).toInt(),
      content: json['content'] as String,
      customerId: (json['customerId'] as num).toInt(),
      id: (json['id'] as num).toInt(),
      liaisonAt: DateTime.parse(json['liaisonAt'] as String),
      positionIndex: (json['positionIndex'] as num?)?.toInt(),
      positionPage: (json['positionPage'] as num?)?.toInt(),
      reviewComment: json['reviewComment'] as String?,
      reviewedAt: json['reviewedAt'] == null
          ? null
          : DateTime.parse(json['reviewedAt'] as String),
      reviewerUserId: (json['reviewerUserId'] as num?)?.toInt(),
      status: customerLiaisonStatusFromJson(json['status']),
    );

Map<String, dynamic> _$CustomerLiaisonToJson(CustomerLiaison instance) =>
    <String, dynamic>{
      'authorName': instance.authorName,
      'authorUserId': instance.authorUserId,
      'content': instance.content,
      'customerId': instance.customerId,
      'id': instance.id,
      'liaisonAt': instance.liaisonAt.toIso8601String(),
      'positionIndex': instance.positionIndex,
      'positionPage': instance.positionPage,
      'reviewComment': instance.reviewComment,
      'reviewedAt': instance.reviewedAt?.toIso8601String(),
      'reviewerUserId': instance.reviewerUserId,
      'status': customerLiaisonStatusToJson(instance.status),
    };

CustomerLiaisonCreateRequest _$CustomerLiaisonCreateRequestFromJson(
  Map<String, dynamic> json,
) => CustomerLiaisonCreateRequest(
  content: json['content'] as String,
  liaisonAt: DateTime.parse(json['liaisonAt'] as String),
);

Map<String, dynamic> _$CustomerLiaisonCreateRequestToJson(
  CustomerLiaisonCreateRequest instance,
) => <String, dynamic>{
  'content': instance.content,
  'liaisonAt': instance.liaisonAt.toIso8601String(),
};

CustomerLiaisonReviewRequest _$CustomerLiaisonReviewRequestFromJson(
  Map<String, dynamic> json,
) => CustomerLiaisonReviewRequest(
  decision: customerLiaisonReviewRequestDecisionFromJson(json['decision']),
  reviewComment: json['reviewComment'] as String?,
);

Map<String, dynamic> _$CustomerLiaisonReviewRequestToJson(
  CustomerLiaisonReviewRequest instance,
) => <String, dynamic>{
  'decision': customerLiaisonReviewRequestDecisionToJson(instance.decision),
  'reviewComment': instance.reviewComment,
};

CustomerSummary _$CustomerSummaryFromJson(Map<String, dynamic> json) =>
    CustomerSummary(
      customerType: customerSummaryCustomerTypeNullableFromJson(
        json['customerType'],
      ),
      id: (json['id'] as num?)?.toInt(),
      name: json['name'] as String?,
    );

Map<String, dynamic> _$CustomerSummaryToJson(CustomerSummary instance) =>
    <String, dynamic>{
      'customerType': customerSummaryCustomerTypeNullableToJson(
        instance.customerType,
      ),
      'id': instance.id,
      'name': instance.name,
    };

CustomerUpdateRequest _$CustomerUpdateRequestFromJson(
  Map<String, dynamic> json,
) => CustomerUpdateRequest(
  activityParticipationCount: (json['activityParticipationCount'] as num?)
      ?.toInt(),
  address: json['address'] as String?,
  benefitsReturnedAmount: json['benefitsReturnedAmount'] as String?,
  contactName: json['contactName'] as String?,
  contactPhone: json['contactPhone'] as String?,
  customerType: customerUpdateRequestCustomerTypeNullableFromJson(
    json['customerType'],
  ),
  membershipExpiresOn: json['membershipExpiresOn'] == null
      ? null
      : DateTime.parse(json['membershipExpiresOn'] as String),
  name: json['name'] as String?,
  noWinCount: (json['noWinCount'] as num?)?.toInt(),
  notes: json['notes'] as String?,
);

Map<String, dynamic> _$CustomerUpdateRequestToJson(
  CustomerUpdateRequest instance,
) => <String, dynamic>{
  'activityParticipationCount': instance.activityParticipationCount,
  'address': instance.address,
  'benefitsReturnedAmount': instance.benefitsReturnedAmount,
  'contactName': instance.contactName,
  'contactPhone': instance.contactPhone,
  'customerType': customerUpdateRequestCustomerTypeNullableToJson(
    instance.customerType,
  ),
  'membershipExpiresOn': _dateToJson(instance.membershipExpiresOn),
  'name': instance.name,
  'noWinCount': instance.noWinCount,
  'notes': instance.notes,
};

CustomerUserCreateRequest _$CustomerUserCreateRequestFromJson(
  Map<String, dynamic> json,
) => CustomerUserCreateRequest(
  canViewActivityParticipationCount:
      json['canViewActivityParticipationCount'] as bool? ?? false,
  canViewAddress: json['canViewAddress'] as bool? ?? false,
  canViewContact: json['canViewContact'] as bool? ?? false,
  canViewMembership: json['canViewMembership'] as bool? ?? false,
  canViewNoWinCount: json['canViewNoWinCount'] as bool? ?? false,
  canViewNotes: json['canViewNotes'] as bool? ?? false,
  revokeAt: json['revokeAt'] == null
      ? null
      : DateTime.parse(json['revokeAt'] as String),
  userId: (json['userId'] as num).toInt(),
);

Map<String, dynamic> _$CustomerUserCreateRequestToJson(
  CustomerUserCreateRequest instance,
) => <String, dynamic>{
  'canViewActivityParticipationCount':
      instance.canViewActivityParticipationCount,
  'canViewAddress': instance.canViewAddress,
  'canViewContact': instance.canViewContact,
  'canViewMembership': instance.canViewMembership,
  'canViewNoWinCount': instance.canViewNoWinCount,
  'canViewNotes': instance.canViewNotes,
  'revokeAt': instance.revokeAt?.toIso8601String(),
  'userId': instance.userId,
};

CustomerUserGrantView _$CustomerUserGrantViewFromJson(
  Map<String, dynamic> json,
) => CustomerUserGrantView(
  canViewActivityParticipationCount:
      json['canViewActivityParticipationCount'] as bool?,
  canViewAddress: json['canViewAddress'] as bool?,
  canViewContact: json['canViewContact'] as bool?,
  canViewMembership: json['canViewMembership'] as bool?,
  canViewNoWinCount: json['canViewNoWinCount'] as bool?,
  canViewNotes: json['canViewNotes'] as bool?,
  createdAt: json['createdAt'] == null
      ? null
      : DateTime.parse(json['createdAt'] as String),
  grantedBy: (json['grantedBy'] as num?)?.toInt(),
  id: (json['id'] as num?)?.toInt(),
  name: json['name'] as String?,
  revokeAt: json['revokeAt'] == null
      ? null
      : DateTime.parse(json['revokeAt'] as String),
  updatedAt: json['updatedAt'] == null
      ? null
      : DateTime.parse(json['updatedAt'] as String),
  userId: (json['userId'] as num?)?.toInt(),
);

Map<String, dynamic> _$CustomerUserGrantViewToJson(
  CustomerUserGrantView instance,
) => <String, dynamic>{
  'canViewActivityParticipationCount':
      instance.canViewActivityParticipationCount,
  'canViewAddress': instance.canViewAddress,
  'canViewContact': instance.canViewContact,
  'canViewMembership': instance.canViewMembership,
  'canViewNoWinCount': instance.canViewNoWinCount,
  'canViewNotes': instance.canViewNotes,
  'createdAt': instance.createdAt?.toIso8601String(),
  'grantedBy': instance.grantedBy,
  'id': instance.id,
  'name': instance.name,
  'revokeAt': instance.revokeAt?.toIso8601String(),
  'updatedAt': instance.updatedAt?.toIso8601String(),
  'userId': instance.userId,
};

CustomerUserWriteRequest _$CustomerUserWriteRequestFromJson(
  Map<String, dynamic> json,
) => CustomerUserWriteRequest(
  canViewActivityParticipationCount:
      json['canViewActivityParticipationCount'] as bool? ?? false,
  canViewAddress: json['canViewAddress'] as bool? ?? false,
  canViewContact: json['canViewContact'] as bool? ?? false,
  canViewMembership: json['canViewMembership'] as bool? ?? false,
  canViewNoWinCount: json['canViewNoWinCount'] as bool? ?? false,
  canViewNotes: json['canViewNotes'] as bool? ?? false,
  revokeAt: json['revokeAt'] == null
      ? null
      : DateTime.parse(json['revokeAt'] as String),
);

Map<String, dynamic> _$CustomerUserWriteRequestToJson(
  CustomerUserWriteRequest instance,
) => <String, dynamic>{
  'canViewActivityParticipationCount':
      instance.canViewActivityParticipationCount,
  'canViewAddress': instance.canViewAddress,
  'canViewContact': instance.canViewContact,
  'canViewMembership': instance.canViewMembership,
  'canViewNoWinCount': instance.canViewNoWinCount,
  'canViewNotes': instance.canViewNotes,
  'revokeAt': instance.revokeAt?.toIso8601String(),
};

DailyItemCreateRequest _$DailyItemCreateRequestFromJson(
  Map<String, dynamic> json,
) => DailyItemCreateRequest(
  content: json['content'] as String,
  endTime: json['end_time'] == null
      ? null
      : DateTime.parse(json['end_time'] as String),
  startTime: DateTime.parse(json['start_time'] as String),
);

Map<String, dynamic> _$DailyItemCreateRequestToJson(
  DailyItemCreateRequest instance,
) => <String, dynamic>{
  'content': instance.content,
  'end_time': instance.endTime?.toIso8601String(),
  'start_time': instance.startTime.toIso8601String(),
};

DailyItemEditRequest _$DailyItemEditRequestFromJson(
  Map<String, dynamic> json,
) => DailyItemEditRequest(
  content: json['content'] as String?,
  endTime: json['end_time'] == null
      ? null
      : DateTime.parse(json['end_time'] as String),
  startTime: json['start_time'] == null
      ? null
      : DateTime.parse(json['start_time'] as String),
);

Map<String, dynamic> _$DailyItemEditRequestToJson(
  DailyItemEditRequest instance,
) => <String, dynamic>{
  'content': instance.content,
  'end_time': instance.endTime?.toIso8601String(),
  'start_time': instance.startTime?.toIso8601String(),
};

DailyItemView _$DailyItemViewFromJson(Map<String, dynamic> json) =>
    DailyItemView(
      content: json['content'] as String?,
      endTime: json['end_time'] == null
          ? null
          : DateTime.parse(json['end_time'] as String),
      id: (json['id'] as num?)?.toInt(),
      startTime: json['start_time'] == null
          ? null
          : DateTime.parse(json['start_time'] as String),
    );

Map<String, dynamic> _$DailyItemViewToJson(DailyItemView instance) =>
    <String, dynamic>{
      'content': instance.content,
      'end_time': instance.endTime?.toIso8601String(),
      'id': instance.id,
      'start_time': instance.startTime?.toIso8601String(),
    };

DepartmentAssignment _$DepartmentAssignmentFromJson(
  Map<String, dynamic> json,
) =>
    DepartmentAssignment(departmentId: (json['departmentId'] as num?)?.toInt());

Map<String, dynamic> _$DepartmentAssignmentToJson(
  DepartmentAssignment instance,
) => <String, dynamic>{'departmentId': instance.departmentId};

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

DepartmentListSummary _$DepartmentListSummaryFromJson(
  Map<String, dynamic> json,
) => DepartmentListSummary(
  deptId: (json['deptId'] as num?)?.toInt(),
  deptName: json['deptName'] as String?,
  leaderId: (json['leaderId'] as num?)?.toInt(),
  restrictedBusiness: json['restrictedBusiness'] as bool,
);

Map<String, dynamic> _$DepartmentListSummaryToJson(
  DepartmentListSummary instance,
) => <String, dynamic>{
  'deptId': instance.deptId,
  'deptName': instance.deptName,
  'leaderId': instance.leaderId,
  'restrictedBusiness': instance.restrictedBusiness,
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
  avatarUrl: json['avatarUrl'] as String?,
  birthday: json['birthday'] == null
      ? null
      : DateTime.parse(json['birthday'] as String),
  createdAt: json['createdAt'] == null
      ? null
      : DateTime.parse(json['createdAt'] as String),
  department: json['department'] == null
      ? null
      : DepartmentSummary.fromJson(json['department'] as Map<String, dynamic>),
  email: json['email'] as String?,
  employmentDays: (json['employmentDays'] as num?)?.toInt(),
  employmentDuration: json['employmentDuration'] as String?,
  idCard: json['idCard'] as String?,
  mbti: json['mbti'] as String?,
  phone: json['phone'] as String?,
  position: json['position'] as String?,
  realName: json['realName'] as String?,
  status: json['status'] as String?,
  team: json['team'] == null
      ? null
      : TeamSummary.fromJson(json['team'] as Map<String, dynamic>),
  updatedAt: json['updatedAt'] == null
      ? null
      : DateTime.parse(json['updatedAt'] as String),
  userId: (json['userId'] as num?)?.toInt(),
  username: json['username'] as String?,
);

Map<String, dynamic> _$DetailToJson(Detail instance) => <String, dynamic>{
  'avatarUrl': instance.avatarUrl,
  'birthday': _dateToJson(instance.birthday),
  'createdAt': instance.createdAt?.toIso8601String(),
  'department': instance.department?.toJson(),
  'email': instance.email,
  'employmentDays': instance.employmentDays,
  'employmentDuration': instance.employmentDuration,
  'idCard': instance.idCard,
  'mbti': instance.mbti,
  'phone': instance.phone,
  'position': instance.position,
  'realName': instance.realName,
  'status': instance.status,
  'team': instance.team?.toJson(),
  'updatedAt': instance.updatedAt?.toIso8601String(),
  'userId': instance.userId,
  'username': instance.username,
};

EmployeeContractCreateRequest _$EmployeeContractCreateRequestFromJson(
  Map<String, dynamic> json,
) => EmployeeContractCreateRequest(
  contractNo: json['contractNo'] as String,
  endsOn: json['endsOn'] == null
      ? null
      : DateTime.parse(json['endsOn'] as String),
  salary: json['salary'] as String,
  signedOn: DateTime.parse(json['signedOn'] as String),
  startsOn: DateTime.parse(json['startsOn'] as String),
  termType: json['termType'] as String,
  uploadReceipt: json['uploadReceipt'] as String,
);

Map<String, dynamic> _$EmployeeContractCreateRequestToJson(
  EmployeeContractCreateRequest instance,
) => <String, dynamic>{
  'contractNo': instance.contractNo,
  'endsOn': _dateToJson(instance.endsOn),
  'salary': instance.salary,
  'signedOn': _dateToJson(instance.signedOn),
  'startsOn': _dateToJson(instance.startsOn),
  'termType': instance.termType,
  'uploadReceipt': instance.uploadReceipt,
};

EmployeeContractDisableResult _$EmployeeContractDisableResultFromJson(
  Map<String, dynamic> json,
) => EmployeeContractDisableResult(
  contractId: (json['contractId'] as num?)?.toInt(),
  disabledAt: json['disabledAt'] == null
      ? null
      : DateTime.parse(json['disabledAt'] as String),
);

Map<String, dynamic> _$EmployeeContractDisableResultToJson(
  EmployeeContractDisableResult instance,
) => <String, dynamic>{
  'contractId': instance.contractId,
  'disabledAt': instance.disabledAt?.toIso8601String(),
};

EmployeeContractItem _$EmployeeContractItemFromJson(
  Map<String, dynamic> json,
) => EmployeeContractItem(
  attachmentName: json['attachmentName'] as String?,
  contractId: (json['contractId'] as num?)?.toInt(),
  contractNo: json['contractNo'] as String?,
  daysRemaining: (json['daysRemaining'] as num?)?.toInt(),
  disabledAt: json['disabledAt'] == null
      ? null
      : DateTime.parse(json['disabledAt'] as String),
  downloadPath: json['downloadPath'] as String?,
  endsOn: json['endsOn'] == null
      ? null
      : DateTime.parse(json['endsOn'] as String),
  salary: json['salary'] as String?,
  signedOn: json['signedOn'] == null
      ? null
      : DateTime.parse(json['signedOn'] as String),
  startsOn: json['startsOn'] == null
      ? null
      : DateTime.parse(json['startsOn'] as String),
  status: json['status'] as String?,
  termType: json['termType'] as String?,
  userId: (json['userId'] as num?)?.toInt(),
);

Map<String, dynamic> _$EmployeeContractItemToJson(
  EmployeeContractItem instance,
) => <String, dynamic>{
  'attachmentName': instance.attachmentName,
  'contractId': instance.contractId,
  'contractNo': instance.contractNo,
  'daysRemaining': instance.daysRemaining,
  'disabledAt': instance.disabledAt?.toIso8601String(),
  'downloadPath': instance.downloadPath,
  'endsOn': _dateToJson(instance.endsOn),
  'salary': instance.salary,
  'signedOn': _dateToJson(instance.signedOn),
  'startsOn': _dateToJson(instance.startsOn),
  'status': instance.status,
  'termType': instance.termType,
  'userId': instance.userId,
};

EmployeeContractPage _$EmployeeContractPageFromJson(
  Map<String, dynamic> json,
) => EmployeeContractPage(
  asOfDate: json['asOfDate'] == null
      ? null
      : DateTime.parse(json['asOfDate'] as String),
  defaultContractId: (json['defaultContractId'] as num?)?.toInt(),
  items:
      (json['items'] as List<dynamic>?)
          ?.map((e) => EmployeeContractItem.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
  page: (json['page'] as num?)?.toInt(),
  size: (json['size'] as num?)?.toInt(),
  total: (json['total'] as num?)?.toInt(),
);

Map<String, dynamic> _$EmployeeContractPageToJson(
  EmployeeContractPage instance,
) => <String, dynamic>{
  'asOfDate': _dateToJson(instance.asOfDate),
  'defaultContractId': instance.defaultContractId,
  'items': instance.items?.map((e) => e.toJson()).toList(),
  'page': instance.page,
  'size': instance.size,
  'total': instance.total,
};

EmployeeContractRecognition _$EmployeeContractRecognitionFromJson(
  Map<String, dynamic> json,
) => EmployeeContractRecognition(
  endsOn: json['endsOn'] == null
      ? null
      : DateTime.parse(json['endsOn'] as String),
  idCard: json['idCard'] as String?,
  name: json['name'] as String?,
  phone: json['phone'] as String?,
  salary: json['salary'] as String?,
  startsOn: json['startsOn'] == null
      ? null
      : DateTime.parse(json['startsOn'] as String),
);

Map<String, dynamic> _$EmployeeContractRecognitionToJson(
  EmployeeContractRecognition instance,
) => <String, dynamic>{
  'endsOn': _dateToJson(instance.endsOn),
  'idCard': instance.idCard,
  'name': instance.name,
  'phone': instance.phone,
  'salary': instance.salary,
  'startsOn': _dateToJson(instance.startsOn),
};

EmployeeContractRecognitionRequest _$EmployeeContractRecognitionRequestFromJson(
  Map<String, dynamic> json,
) => EmployeeContractRecognitionRequest(
  uploadReceipt: json['uploadReceipt'] as String,
);

Map<String, dynamic> _$EmployeeContractRecognitionRequestToJson(
  EmployeeContractRecognitionRequest instance,
) => <String, dynamic>{'uploadReceipt': instance.uploadReceipt};

EmployeeContractReminderItem _$EmployeeContractReminderItemFromJson(
  Map<String, dynamic> json,
) => EmployeeContractReminderItem(
  contractId: (json['contractId'] as num?)?.toInt(),
  daysRemaining: (json['daysRemaining'] as num?)?.toInt(),
  kind: employeeContractReminderItemKindNullableFromJson(json['kind']),
  userId: (json['userId'] as num?)?.toInt(),
);

Map<String, dynamic> _$EmployeeContractReminderItemToJson(
  EmployeeContractReminderItem instance,
) => <String, dynamic>{
  'contractId': instance.contractId,
  'daysRemaining': instance.daysRemaining,
  'kind': employeeContractReminderItemKindNullableToJson(instance.kind),
  'userId': instance.userId,
};

EmployeeContractReminderQuery _$EmployeeContractReminderQueryFromJson(
  Map<String, dynamic> json,
) => EmployeeContractReminderQuery(
  userIds:
      (json['userIds'] as List<dynamic>?)
          ?.map((e) => (e as num).toInt())
          .toList() ??
      [],
);

Map<String, dynamic> _$EmployeeContractReminderQueryToJson(
  EmployeeContractReminderQuery instance,
) => <String, dynamic>{'userIds': instance.userIds};

EmployeeContractReminderResponse _$EmployeeContractReminderResponseFromJson(
  Map<String, dynamic> json,
) => EmployeeContractReminderResponse(
  asOfDate: json['asOfDate'] == null
      ? null
      : DateTime.parse(json['asOfDate'] as String),
  items:
      (json['items'] as List<dynamic>?)
          ?.map(
            (e) => EmployeeContractReminderItem.fromJson(
              e as Map<String, dynamic>,
            ),
          )
          .toList() ??
      [],
);

Map<String, dynamic> _$EmployeeContractReminderResponseToJson(
  EmployeeContractReminderResponse instance,
) => <String, dynamic>{
  'asOfDate': _dateToJson(instance.asOfDate),
  'items': instance.items?.map((e) => e.toJson()).toList(),
};

EmployeeContractUpload _$EmployeeContractUploadFromJson(
  Map<String, dynamic> json,
) => EmployeeContractUpload(
  expiresAt: json['expiresAt'] == null
      ? null
      : DateTime.parse(json['expiresAt'] as String),
  fileName: json['fileName'] as String?,
  size: (json['size'] as num?)?.toInt(),
  uploadReceipt: json['uploadReceipt'] as String?,
);

Map<String, dynamic> _$EmployeeContractUploadToJson(
  EmployeeContractUpload instance,
) => <String, dynamic>{
  'expiresAt': instance.expiresAt?.toIso8601String(),
  'fileName': instance.fileName,
  'size': instance.size,
  'uploadReceipt': instance.uploadReceipt,
};

Entry _$EntryFromJson(Map<String, dynamic> json) => Entry(
  displayOrder: (json['displayOrder'] as num).toInt(),
  taskId: (json['taskId'] as num).toInt(),
);

Map<String, dynamic> _$EntryToJson(Entry instance) => <String, dynamic>{
  'displayOrder': instance.displayOrder,
  'taskId': instance.taskId,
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
      accepted: json['accepted'] as bool?,
      code: json['code'] as String?,
      report: json['report'] == null
          ? null
          : ReportView.fromJson(json['report'] as Map<String, dynamic>),
      state: json['state'] as String?,
    );

Map<String, dynamic> _$GenerationResultToJson(GenerationResult instance) =>
    <String, dynamic>{
      'accepted': instance.accepted,
      'code': instance.code,
      'report': instance.report?.toJson(),
      'state': instance.state,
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

HandoverReview _$HandoverReviewFromJson(Map<String, dynamic> json) =>
    HandoverReview(
      decision: handoverReviewDecisionFromJson(json['decision']),
      requestNotificationId: (json['requestNotificationId'] as num?)?.toInt(),
    );

Map<String, dynamic> _$HandoverReviewToJson(HandoverReview instance) =>
    <String, dynamic>{
      'decision': handoverReviewDecisionToJson(instance.decision),
      'requestNotificationId': instance.requestNotificationId,
    };

HandoverSubmission _$HandoverSubmissionFromJson(Map<String, dynamic> json) =>
    HandoverSubmission(
      idempotencyKey: json['idempotencyKey'] as String,
      targetResponsibleUserId: (json['targetResponsibleUserId'] as num).toInt(),
    );

Map<String, dynamic> _$HandoverSubmissionToJson(HandoverSubmission instance) =>
    <String, dynamic>{
      'idempotencyKey': instance.idempotencyKey,
      'targetResponsibleUserId': instance.targetResponsibleUserId,
    };

HandoverView _$HandoverViewFromJson(Map<String, dynamic> json) => HandoverView(
  id: (json['id'] as num?)?.toInt(),
  reviewEligible: json['reviewEligible'] as bool?,
  targetResponsibleUserId: (json['targetResponsibleUserId'] as num?)?.toInt(),
);

Map<String, dynamic> _$HandoverViewToJson(HandoverView instance) =>
    <String, dynamic>{
      'id': instance.id,
      'reviewEligible': instance.reviewEligible,
      'targetResponsibleUserId': instance.targetResponsibleUserId,
    };

HolidayCalendarDayView _$HolidayCalendarDayViewFromJson(
  Map<String, dynamic> json,
) => HolidayCalendarDayView(
  date: DateTime.parse(json['date'] as String),
  kind: holidayCalendarDayViewKindFromJson(json['kind']),
  name: json['name'] as String?,
);

Map<String, dynamic> _$HolidayCalendarDayViewToJson(
  HolidayCalendarDayView instance,
) => <String, dynamic>{
  'date': _dateToJson(instance.date),
  'kind': holidayCalendarDayViewKindToJson(instance.kind),
  'name': instance.name,
};

HolidayCalendarDiagnosticsView _$HolidayCalendarDiagnosticsViewFromJson(
  Map<String, dynamic> json,
) => HolidayCalendarDiagnosticsView(
  affectedRanges:
      (json['affectedRanges'] as List<dynamic>?)
          ?.map((e) => AffectedRange.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
  degradedAt: DateTime.parse(json['degradedAt'] as String),
  fallbackCoverage: Coverage.fromJson(
    json['fallbackCoverage'] as Map<String, dynamic>,
  ),
  fallbackObservedAt: DateTime.parse(json['fallbackObservedAt'] as String),
  fallbackSourceId: json['fallbackSourceId'] as String,
  primarySourceId: json['primarySourceId'] as String,
);

Map<String, dynamic> _$HolidayCalendarDiagnosticsViewToJson(
  HolidayCalendarDiagnosticsView instance,
) => <String, dynamic>{
  'affectedRanges': instance.affectedRanges.map((e) => e.toJson()).toList(),
  'degradedAt': instance.degradedAt.toIso8601String(),
  'fallbackCoverage': instance.fallbackCoverage.toJson(),
  'fallbackObservedAt': instance.fallbackObservedAt.toIso8601String(),
  'fallbackSourceId': instance.fallbackSourceId,
  'primarySourceId': instance.primarySourceId,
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

JournalScopeView _$JournalScopeViewFromJson(Map<String, dynamic> json) =>
    JournalScopeView(
      content: json['content'] as String?,
      creatorId: (json['creatorId'] as num?)?.toInt(),
      creatorName: json['creatorName'] as String?,
      date: json['date'] == null
          ? null
          : DateTime.parse(json['date'] as String),
      id: (json['id'] as num?)?.toInt(),
      positionName: json['positionName'] as String?,
      tags:
          (json['tags'] as List<dynamic>?)
              ?.map((e) => TagView.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
    );

Map<String, dynamic> _$JournalScopeViewToJson(JournalScopeView instance) =>
    <String, dynamic>{
      'content': instance.content,
      'creatorId': instance.creatorId,
      'creatorName': instance.creatorName,
      'date': _dateToJson(instance.date),
      'id': instance.id,
      'positionName': instance.positionName,
      'tags': instance.tags?.map((e) => e.toJson()).toList(),
    };

JournalView _$JournalViewFromJson(Map<String, dynamic> json) => JournalView(
  content: json['content'] as String?,
  createdAt: json['createdAt'] == null
      ? null
      : DateTime.parse(json['createdAt'] as String),
  creatorId: (json['creatorId'] as num?)?.toInt(),
  date: json['date'] == null ? null : DateTime.parse(json['date'] as String),
  id: (json['id'] as num?)?.toInt(),
  tags:
      (json['tags'] as List<dynamic>?)
          ?.map((e) => TagView.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
);

Map<String, dynamic> _$JournalViewToJson(JournalView instance) =>
    <String, dynamic>{
      'content': instance.content,
      'createdAt': instance.createdAt?.toIso8601String(),
      'creatorId': instance.creatorId,
      'date': _dateToJson(instance.date),
      'id': instance.id,
      'tags': instance.tags?.map((e) => e.toJson()).toList(),
    };

JournalWrite _$JournalWriteFromJson(Map<String, dynamic> json) => JournalWrite(
  content: json['content'] as String,
  creatorId: (json['creatorId'] as num).toInt(),
  date: DateTime.parse(json['date'] as String),
  initialTagIds:
      (json['initialTagIds'] as List<dynamic>?)
          ?.map((e) => (e as num).toInt())
          .toList() ??
      [],
);

Map<String, dynamic> _$JournalWriteToJson(JournalWrite instance) =>
    <String, dynamic>{
      'content': instance.content,
      'creatorId': instance.creatorId,
      'date': _dateToJson(instance.date),
      'initialTagIds': instance.initialTagIds,
    };

LeaderAppointment _$LeaderAppointmentFromJson(Map<String, dynamic> json) =>
    LeaderAppointment(userId: (json['userId'] as num?)?.toInt());

Map<String, dynamic> _$LeaderAppointmentToJson(LeaderAppointment instance) =>
    <String, dynamic>{'userId': instance.userId};

LoginRequest _$LoginRequestFromJson(Map<String, dynamic> json) => LoginRequest(
  password: json['password'] as String?,
  username: json['username'] as String?,
);

Map<String, dynamic> _$LoginRequestToJson(LoginRequest instance) =>
    <String, dynamic>{
      'password': instance.password,
      'username': instance.username,
    };

LoginResult _$LoginResultFromJson(Map<String, dynamic> json) => LoginResult(
  adminAdmission: json['adminAdmission'] as String?,
  expiresAt: json['expiresAt'] == null
      ? null
      : DateTime.parse(json['expiresAt'] as String),
  refreshToken: json['refreshToken'] as String?,
  token: json['token'] as String?,
  user: json['user'] == null
      ? null
      : AuthUser.fromJson(json['user'] as Map<String, dynamic>),
);

Map<String, dynamic> _$LoginResultToJson(LoginResult instance) =>
    <String, dynamic>{
      'adminAdmission': instance.adminAdmission,
      'expiresAt': instance.expiresAt?.toIso8601String(),
      'refreshToken': instance.refreshToken,
      'token': instance.token,
      'user': instance.user?.toJson(),
    };

NotificationDetail _$NotificationDetailFromJson(Map<String, dynamic> json) =>
    NotificationDetail(
      canProcess: json['canProcess'] as bool?,
      canVisitTarget: json['canVisitTarget'] as bool?,
      commentId: (json['commentId'] as num?)?.toInt(),
      customerId: (json['customerId'] as num?)?.toInt(),
      eventType: notificationDetailEventTypeNullableFromJson(json['eventType']),
      id: (json['id'] as num?)?.toInt(),
      occurredAt: json['occurredAt'] == null
          ? null
          : DateTime.parse(json['occurredAt'] as String),
      processedAt: json['processedAt'] == null
          ? null
          : DateTime.parse(json['processedAt'] as String),
      processedBy: (json['processedBy'] as num?)?.toInt(),
      processorName: json['processorName'] as String?,
      readAt: json['readAt'] == null
          ? null
          : DateTime.parse(json['readAt'] as String),
      requestNotificationId: (json['requestNotificationId'] as num?)?.toInt(),
      resolutionReason: json['resolutionReason'] as String?,
      resolutionState: notificationDetailResolutionStateNullableFromJson(
        json['resolutionState'],
      ),
      summary: json['summary'] as String?,
      targetAvailability: json['targetAvailability'] as String?,
      targetId: (json['targetId'] as num?)?.toInt(),
      targetName: json['targetName'] as String?,
      targetType: json['targetType'] as String?,
      title: json['title'] as String?,
    );

Map<String, dynamic> _$NotificationDetailToJson(
  NotificationDetail instance,
) => <String, dynamic>{
  'canProcess': instance.canProcess,
  'canVisitTarget': instance.canVisitTarget,
  'commentId': instance.commentId,
  'customerId': instance.customerId,
  'eventType': notificationDetailEventTypeNullableToJson(instance.eventType),
  'id': instance.id,
  'occurredAt': instance.occurredAt?.toIso8601String(),
  'processedAt': instance.processedAt?.toIso8601String(),
  'processedBy': instance.processedBy,
  'processorName': instance.processorName,
  'readAt': instance.readAt?.toIso8601String(),
  'requestNotificationId': instance.requestNotificationId,
  'resolutionReason': instance.resolutionReason,
  'resolutionState': notificationDetailResolutionStateNullableToJson(
    instance.resolutionState,
  ),
  'summary': instance.summary,
  'targetAvailability': instance.targetAvailability,
  'targetId': instance.targetId,
  'targetName': instance.targetName,
  'targetType': instance.targetType,
  'title': instance.title,
};

NotificationRead _$NotificationReadFromJson(Map<String, dynamic> json) =>
    NotificationRead(
      readAt: json['readAt'] == null
          ? null
          : DateTime.parse(json['readAt'] as String),
      unreadCount: (json['unreadCount'] as num?)?.toInt(),
    );

Map<String, dynamic> _$NotificationReadToJson(NotificationRead instance) =>
    <String, dynamic>{
      'readAt': instance.readAt?.toIso8601String(),
      'unreadCount': instance.unreadCount,
    };

NotificationSummary _$NotificationSummaryFromJson(Map<String, dynamic> json) =>
    NotificationSummary(
      eventType: notificationSummaryEventTypeNullableFromJson(
        json['eventType'],
      ),
      id: (json['id'] as num?)?.toInt(),
      occurredAt: json['occurredAt'] == null
          ? null
          : DateTime.parse(json['occurredAt'] as String),
      readAt: json['readAt'] == null
          ? null
          : DateTime.parse(json['readAt'] as String),
      resolutionState: notificationSummaryResolutionStateNullableFromJson(
        json['resolutionState'],
      ),
      summary: json['summary'] as String?,
      targetAvailability: json['targetAvailability'] as String?,
      title: json['title'] as String?,
    );

Map<String, dynamic> _$NotificationSummaryToJson(
  NotificationSummary instance,
) => <String, dynamic>{
  'eventType': notificationSummaryEventTypeNullableToJson(instance.eventType),
  'id': instance.id,
  'occurredAt': instance.occurredAt?.toIso8601String(),
  'readAt': instance.readAt?.toIso8601String(),
  'resolutionState': notificationSummaryResolutionStateNullableToJson(
    instance.resolutionState,
  ),
  'summary': instance.summary,
  'targetAvailability': instance.targetAvailability,
  'title': instance.title,
};

NotificationUnread _$NotificationUnreadFromJson(Map<String, dynamic> json) =>
    NotificationUnread(unreadCount: (json['unreadCount'] as num?)?.toInt());

Map<String, dynamic> _$NotificationUnreadToJson(NotificationUnread instance) =>
    <String, dynamic>{'unreadCount': instance.unreadCount};

PageResultAuditLogItem _$PageResultAuditLogItemFromJson(
  Map<String, dynamic> json,
) => PageResultAuditLogItem(
  items:
      (json['items'] as List<dynamic>?)
          ?.map((e) => AuditLogItem.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
  last: json['last'] as bool?,
  page: (json['page'] as num?)?.toInt(),
  size: (json['size'] as num?)?.toInt(),
  total: (json['total'] as num?)?.toInt(),
);

Map<String, dynamic> _$PageResultAuditLogItemToJson(
  PageResultAuditLogItem instance,
) => <String, dynamic>{
  'items': instance.items?.map((e) => e.toJson()).toList(),
  'last': instance.last,
  'page': instance.page,
  'size': instance.size,
  'total': instance.total,
};

PageResultCommentView _$PageResultCommentViewFromJson(
  Map<String, dynamic> json,
) => PageResultCommentView(
  items:
      (json['items'] as List<dynamic>?)
          ?.map((e) => CommentView.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
  last: json['last'] as bool?,
  page: (json['page'] as num?)?.toInt(),
  size: (json['size'] as num?)?.toInt(),
  total: (json['total'] as num?)?.toInt(),
);

Map<String, dynamic> _$PageResultCommentViewToJson(
  PageResultCommentView instance,
) => <String, dynamic>{
  'items': instance.items?.map((e) => e.toJson()).toList(),
  'last': instance.last,
  'page': instance.page,
  'size': instance.size,
  'total': instance.total,
};

PageResultCustomerDetail _$PageResultCustomerDetailFromJson(
  Map<String, dynamic> json,
) => PageResultCustomerDetail(
  items:
      (json['items'] as List<dynamic>?)
          ?.map((e) => CustomerDetail.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
  last: json['last'] as bool?,
  page: (json['page'] as num?)?.toInt(),
  size: (json['size'] as num?)?.toInt(),
  total: (json['total'] as num?)?.toInt(),
);

Map<String, dynamic> _$PageResultCustomerDetailToJson(
  PageResultCustomerDetail instance,
) => <String, dynamic>{
  'items': instance.items?.map((e) => e.toJson()).toList(),
  'last': instance.last,
  'page': instance.page,
  'size': instance.size,
  'total': instance.total,
};

PageResultCustomerLiaison _$PageResultCustomerLiaisonFromJson(
  Map<String, dynamic> json,
) => PageResultCustomerLiaison(
  items:
      (json['items'] as List<dynamic>?)
          ?.map((e) => CustomerLiaison.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
  last: json['last'] as bool?,
  page: (json['page'] as num?)?.toInt(),
  size: (json['size'] as num?)?.toInt(),
  total: (json['total'] as num?)?.toInt(),
);

Map<String, dynamic> _$PageResultCustomerLiaisonToJson(
  PageResultCustomerLiaison instance,
) => <String, dynamic>{
  'items': instance.items?.map((e) => e.toJson()).toList(),
  'last': instance.last,
  'page': instance.page,
  'size': instance.size,
  'total': instance.total,
};

PageResultCustomerSummary _$PageResultCustomerSummaryFromJson(
  Map<String, dynamic> json,
) => PageResultCustomerSummary(
  items:
      (json['items'] as List<dynamic>?)
          ?.map((e) => CustomerSummary.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
  last: json['last'] as bool?,
  page: (json['page'] as num?)?.toInt(),
  size: (json['size'] as num?)?.toInt(),
  total: (json['total'] as num?)?.toInt(),
);

Map<String, dynamic> _$PageResultCustomerSummaryToJson(
  PageResultCustomerSummary instance,
) => <String, dynamic>{
  'items': instance.items?.map((e) => e.toJson()).toList(),
  'last': instance.last,
  'page': instance.page,
  'size': instance.size,
  'total': instance.total,
};

PageResultCustomerUserGrantView _$PageResultCustomerUserGrantViewFromJson(
  Map<String, dynamic> json,
) => PageResultCustomerUserGrantView(
  items:
      (json['items'] as List<dynamic>?)
          ?.map(
            (e) => CustomerUserGrantView.fromJson(e as Map<String, dynamic>),
          )
          .toList() ??
      [],
  last: json['last'] as bool?,
  page: (json['page'] as num?)?.toInt(),
  size: (json['size'] as num?)?.toInt(),
  total: (json['total'] as num?)?.toInt(),
);

Map<String, dynamic> _$PageResultCustomerUserGrantViewToJson(
  PageResultCustomerUserGrantView instance,
) => <String, dynamic>{
  'items': instance.items?.map((e) => e.toJson()).toList(),
  'last': instance.last,
  'page': instance.page,
  'size': instance.size,
  'total': instance.total,
};

PageResultDepartmentListSummary _$PageResultDepartmentListSummaryFromJson(
  Map<String, dynamic> json,
) => PageResultDepartmentListSummary(
  items:
      (json['items'] as List<dynamic>?)
          ?.map(
            (e) => DepartmentListSummary.fromJson(e as Map<String, dynamic>),
          )
          .toList() ??
      [],
  last: json['last'] as bool?,
  page: (json['page'] as num?)?.toInt(),
  size: (json['size'] as num?)?.toInt(),
  total: (json['total'] as num?)?.toInt(),
);

Map<String, dynamic> _$PageResultDepartmentListSummaryToJson(
  PageResultDepartmentListSummary instance,
) => <String, dynamic>{
  'items': instance.items?.map((e) => e.toJson()).toList(),
  'last': instance.last,
  'page': instance.page,
  'size': instance.size,
  'total': instance.total,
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

PageResultJournalScopeView _$PageResultJournalScopeViewFromJson(
  Map<String, dynamic> json,
) => PageResultJournalScopeView(
  items:
      (json['items'] as List<dynamic>?)
          ?.map((e) => JournalScopeView.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
  last: json['last'] as bool?,
  page: (json['page'] as num?)?.toInt(),
  size: (json['size'] as num?)?.toInt(),
  total: (json['total'] as num?)?.toInt(),
);

Map<String, dynamic> _$PageResultJournalScopeViewToJson(
  PageResultJournalScopeView instance,
) => <String, dynamic>{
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

PageResultNotificationSummary _$PageResultNotificationSummaryFromJson(
  Map<String, dynamic> json,
) => PageResultNotificationSummary(
  items:
      (json['items'] as List<dynamic>?)
          ?.map((e) => NotificationSummary.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
  last: json['last'] as bool?,
  page: (json['page'] as num?)?.toInt(),
  size: (json['size'] as num?)?.toInt(),
  total: (json['total'] as num?)?.toInt(),
);

Map<String, dynamic> _$PageResultNotificationSummaryToJson(
  PageResultNotificationSummary instance,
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

PageResultTagView _$PageResultTagViewFromJson(Map<String, dynamic> json) =>
    PageResultTagView(
      items:
          (json['items'] as List<dynamic>?)
              ?.map((e) => TagView.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
      last: json['last'] as bool?,
      page: (json['page'] as num?)?.toInt(),
      size: (json['size'] as num?)?.toInt(),
      total: (json['total'] as num?)?.toInt(),
    );

Map<String, dynamic> _$PageResultTagViewToJson(PageResultTagView instance) =>
    <String, dynamic>{
      'items': instance.items?.map((e) => e.toJson()).toList(),
      'last': instance.last,
      'page': instance.page,
      'size': instance.size,
      'total': instance.total,
    };

PageResultTaskHistoryTask _$PageResultTaskHistoryTaskFromJson(
  Map<String, dynamic> json,
) => PageResultTaskHistoryTask(
  items:
      (json['items'] as List<dynamic>?)
          ?.map((e) => TaskHistoryTask.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
  last: json['last'] as bool?,
  page: (json['page'] as num?)?.toInt(),
  size: (json['size'] as num?)?.toInt(),
  total: (json['total'] as num?)?.toInt(),
);

Map<String, dynamic> _$PageResultTaskHistoryTaskToJson(
  PageResultTaskHistoryTask instance,
) => <String, dynamic>{
  'items': instance.items?.map((e) => e.toJson()).toList(),
  'last': instance.last,
  'page': instance.page,
  'size': instance.size,
  'total': instance.total,
};

PageResultTaskHistoryVersion _$PageResultTaskHistoryVersionFromJson(
  Map<String, dynamic> json,
) => PageResultTaskHistoryVersion(
  items:
      (json['items'] as List<dynamic>?)
          ?.map((e) => TaskHistoryVersion.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
  last: json['last'] as bool?,
  page: (json['page'] as num?)?.toInt(),
  size: (json['size'] as num?)?.toInt(),
  total: (json['total'] as num?)?.toInt(),
);

Map<String, dynamic> _$PageResultTaskHistoryVersionToJson(
  PageResultTaskHistoryVersion instance,
) => <String, dynamic>{
  'items': instance.items?.map((e) => e.toJson()).toList(),
  'last': instance.last,
  'page': instance.page,
  'size': instance.size,
  'total': instance.total,
};

PageResultTaskSummaryResponse _$PageResultTaskSummaryResponseFromJson(
  Map<String, dynamic> json,
) => PageResultTaskSummaryResponse(
  items:
      (json['items'] as List<dynamic>?)
          ?.map((e) => TaskSummaryResponse.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
  last: json['last'] as bool?,
  page: (json['page'] as num?)?.toInt(),
  size: (json['size'] as num?)?.toInt(),
  total: (json['total'] as num?)?.toInt(),
);

Map<String, dynamic> _$PageResultTaskSummaryResponseToJson(
  PageResultTaskSummaryResponse instance,
) => <String, dynamic>{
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

PersonCalendarOverview _$PersonCalendarOverviewFromJson(
  Map<String, dynamic> json,
) => PersonCalendarOverview(
  applicable: json['applicable'] as bool?,
  completed: (json['completed'] as num?)?.toInt(),
  email: json['email'] as String?,
  executable: (json['executable'] as num?)?.toInt(),
  month: json['month'] as String?,
  name: json['name'] as String?,
  phone: json['phone'] as String?,
  userId: (json['userId'] as num?)?.toInt(),
);

Map<String, dynamic> _$PersonCalendarOverviewToJson(
  PersonCalendarOverview instance,
) => <String, dynamic>{
  'applicable': instance.applicable,
  'completed': instance.completed,
  'email': instance.email,
  'executable': instance.executable,
  'month': instance.month,
  'name': instance.name,
  'phone': instance.phone,
  'userId': instance.userId,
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

Registration _$RegistrationFromJson(Map<String, dynamic> json) => Registration(
  email: json['email'] as String?,
  password: json['password'] as String?,
  phone: json['phone'] as String?,
  realName: json['realName'] as String?,
  setupCode: json['setupCode'] as String?,
  username: json['username'] as String?,
);

Map<String, dynamic> _$RegistrationToJson(Registration instance) =>
    <String, dynamic>{
      'email': instance.email,
      'password': instance.password,
      'phone': instance.phone,
      'realName': instance.realName,
      'setupCode': instance.setupCode,
      'username': instance.username,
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
      canRetry: json['canRetry'] as bool?,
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
      'canRetry': instance.canRetry,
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
      email: json['email'] as String?,
      mbti: json['mbti'] as String?,
      phone: json['phone'] as String?,
    );

Map<String, dynamic> _$SelfUpdateRequestToJson(SelfUpdateRequest instance) =>
    <String, dynamic>{
      'email': instance.email,
      'mbti': instance.mbti,
      'phone': instance.phone,
    };

SessionInfo _$SessionInfoFromJson(Map<String, dynamic> json) => SessionInfo(
  adminAdmission: json['adminAdmission'] as String?,
  expiresAt: json['expiresAt'] == null
      ? null
      : DateTime.parse(json['expiresAt'] as String),
  user: json['user'] == null
      ? null
      : AuthUser.fromJson(json['user'] as Map<String, dynamic>),
);

Map<String, dynamic> _$SessionInfoToJson(SessionInfo instance) =>
    <String, dynamic>{
      'adminAdmission': instance.adminAdmission,
      'expiresAt': instance.expiresAt?.toIso8601String(),
      'user': instance.user?.toJson(),
    };

SetupStatus _$SetupStatusFromJson(Map<String, dynamic> json) =>
    SetupStatus(pending: json['pending'] as bool?);

Map<String, dynamic> _$SetupStatusToJson(SetupStatus instance) =>
    <String, dynamic>{'pending': instance.pending};

StreamingResponseBody _$StreamingResponseBodyFromJson(
  Map<String, dynamic> json,
) => StreamingResponseBody();

Map<String, dynamic> _$StreamingResponseBodyToJson(
  StreamingResponseBody instance,
) => <String, dynamic>{};

Summary _$SummaryFromJson(Map<String, dynamic> json) => Summary(
  avatarUrl: json['avatarUrl'] as String?,
  departmentId: (json['departmentId'] as num?)?.toInt(),
  mbti: json['mbti'] as String?,
  phone: json['phone'] as String?,
  position: json['position'] as String?,
  realName: json['realName'] as String?,
  status: json['status'] as String?,
  teamId: (json['teamId'] as num?)?.toInt(),
  userId: (json['userId'] as num?)?.toInt(),
  username: json['username'] as String?,
);

Map<String, dynamic> _$SummaryToJson(Summary instance) => <String, dynamic>{
  'avatarUrl': instance.avatarUrl,
  'departmentId': instance.departmentId,
  'mbti': instance.mbti,
  'phone': instance.phone,
  'position': instance.position,
  'realName': instance.realName,
  'status': instance.status,
  'teamId': instance.teamId,
  'userId': instance.userId,
  'username': instance.username,
};

TagOrderRequest _$TagOrderRequestFromJson(Map<String, dynamic> json) =>
    TagOrderRequest(
      tagIds:
          (json['tagIds'] as List<dynamic>?)
              ?.map((e) => (e as num).toInt())
              .toList() ??
          [],
    );

Map<String, dynamic> _$TagOrderRequestToJson(TagOrderRequest instance) =>
    <String, dynamic>{'tagIds': instance.tagIds};

TagView _$TagViewFromJson(Map<String, dynamic> json) => TagView(
  colorTagHex: json['colorTagHex'] as String?,
  content: json['content'] as String?,
  tagId: (json['tagId'] as num?)?.toInt(),
);

Map<String, dynamic> _$TagViewToJson(TagView instance) => <String, dynamic>{
  'colorTagHex': instance.colorTagHex,
  'content': instance.content,
  'tagId': instance.tagId,
};

TagWrite _$TagWriteFromJson(Map<String, dynamic> json) => TagWrite(
  colorTagHex: json['colorTagHex'] as String,
  content: json['content'] as String,
);

Map<String, dynamic> _$TagWriteToJson(TagWrite instance) => <String, dynamic>{
  'colorTagHex': instance.colorTagHex,
  'content': instance.content,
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
      allDay: json['allDay'] as bool? ?? false,
      assigneeUserIds:
          (json['assigneeUserIds'] as List<dynamic>?)
              ?.map((e) => (e as num).toInt())
              .toList() ??
          [],
      customerIds:
          (json['customerIds'] as List<dynamic>?)
              ?.map((e) => (e as num).toInt())
              .toList() ??
          [],
      departmentId: (json['departmentId'] as num?)?.toInt(),
      detail: json['detail'] as String?,
      endTime: DateTime.parse(json['endTime'] as String),
      initialTagIds:
          (json['initialTagIds'] as List<dynamic>?)
              ?.map((e) => (e as num).toInt())
              .toList() ??
          [],
      name: json['name'] as String,
      startTime: DateTime.parse(json['startTime'] as String),
    );

Map<String, dynamic> _$TaskCreateRequestToJson(TaskCreateRequest instance) =>
    <String, dynamic>{
      'allDay': instance.allDay,
      'assigneeUserIds': instance.assigneeUserIds,
      'customerIds': instance.customerIds,
      'departmentId': instance.departmentId,
      'detail': instance.detail,
      'endTime': instance.endTime.toIso8601String(),
      'initialTagIds': instance.initialTagIds,
      'name': instance.name,
      'startTime': instance.startTime.toIso8601String(),
    };

TaskDetailResponse _$TaskDetailResponseFromJson(Map<String, dynamic> json) =>
    TaskDetailResponse(
      allDay: json['allDay'] as bool?,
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
      departmentId: (json['departmentId'] as num?)?.toInt(),
      detail: json['detail'] as String?,
      endTime: json['endTime'] == null
          ? null
          : DateTime.parse(json['endTime'] as String),
      handoverRequest: json['handoverRequest'] == null
          ? null
          : HandoverView.fromJson(
              json['handoverRequest'] as Map<String, dynamic>,
            ),
      id: (json['id'] as num?)?.toInt(),
      name: json['name'] as String?,
      responsibleUserId: (json['responsibleUserId'] as num?)?.toInt(),
      reviewEligible: json['reviewEligible'] as bool?,
      startTime: json['startTime'] == null
          ? null
          : DateTime.parse(json['startTime'] as String),
      status: taskDetailResponseStatusNullableFromJson(json['status']),
      tags:
          (json['tags'] as List<dynamic>?)
              ?.map((e) => TagView.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
    );

Map<String, dynamic> _$TaskDetailResponseToJson(TaskDetailResponse instance) =>
    <String, dynamic>{
      'allDay': instance.allDay,
      'assigneeIds': instance.assigneeIds,
      'completedTime': instance.completedTime?.toIso8601String(),
      'createdTime': instance.createdTime?.toIso8601String(),
      'creatorId': instance.creatorId,
      'departmentId': instance.departmentId,
      'detail': instance.detail,
      'endTime': instance.endTime?.toIso8601String(),
      'handoverRequest': instance.handoverRequest?.toJson(),
      'id': instance.id,
      'name': instance.name,
      'responsibleUserId': instance.responsibleUserId,
      'reviewEligible': instance.reviewEligible,
      'startTime': instance.startTime?.toIso8601String(),
      'status': taskDetailResponseStatusNullableToJson(instance.status),
      'tags': instance.tags?.map((e) => e.toJson()).toList(),
    };

TaskEditRequest _$TaskEditRequestFromJson(Map<String, dynamic> json) =>
    TaskEditRequest(
      allDay: json['allDay'] as bool?,
      detail: json['detail'] as String?,
      endTime: DateTime.parse(json['endTime'] as String),
      name: json['name'] as String,
      startTime: DateTime.parse(json['startTime'] as String),
    );

Map<String, dynamic> _$TaskEditRequestToJson(TaskEditRequest instance) =>
    <String, dynamic>{
      'allDay': instance.allDay,
      'detail': instance.detail,
      'endTime': instance.endTime.toIso8601String(),
      'name': instance.name,
      'startTime': instance.startTime.toIso8601String(),
    };

TaskHistoryDetail _$TaskHistoryDetailFromJson(
  Map<String, dynamic> json,
) => TaskHistoryDetail(
  canRestore: json['canRestore'] as bool?,
  currentToken: json['currentToken'] as String?,
  latestVersionId: (json['latestVersionId'] as num?)?.toInt(),
  snapshot: json['snapshot'] == null
      ? null
      : TaskHistorySnapshot.fromJson(json['snapshot'] as Map<String, dynamic>),
  version: json['version'] == null
      ? null
      : TaskHistoryVersion.fromJson(json['version'] as Map<String, dynamic>),
);

Map<String, dynamic> _$TaskHistoryDetailToJson(TaskHistoryDetail instance) =>
    <String, dynamic>{
      'canRestore': instance.canRestore,
      'currentToken': instance.currentToken,
      'latestVersionId': instance.latestVersionId,
      'snapshot': instance.snapshot?.toJson(),
      'version': instance.version?.toJson(),
    };

TaskHistoryPerson _$TaskHistoryPersonFromJson(Map<String, dynamic> json) =>
    TaskHistoryPerson(
      id: (json['id'] as num?)?.toInt(),
      name: json['name'] as String?,
    );

Map<String, dynamic> _$TaskHistoryPersonToJson(TaskHistoryPerson instance) =>
    <String, dynamic>{'id': instance.id, 'name': instance.name};

TaskHistoryRestoreRequest _$TaskHistoryRestoreRequestFromJson(
  Map<String, dynamic> json,
) => TaskHistoryRestoreRequest(
  expectedToken: json['expectedToken'] as String,
  restoreAssignees: json['restoreAssignees'] as bool?,
  restoreTags: json['restoreTags'] as bool?,
  versionId: (json['versionId'] as num).toInt(),
);

Map<String, dynamic> _$TaskHistoryRestoreRequestToJson(
  TaskHistoryRestoreRequest instance,
) => <String, dynamic>{
  'expectedToken': instance.expectedToken,
  'restoreAssignees': instance.restoreAssignees,
  'restoreTags': instance.restoreTags,
  'versionId': instance.versionId,
};

TaskHistorySnapshot _$TaskHistorySnapshotFromJson(Map<String, dynamic> json) =>
    TaskHistorySnapshot(
      allDay: json['allDay'] as bool?,
      assignees:
          (json['assignees'] as List<dynamic>?)
              ?.map(
                (e) => TaskHistoryPerson.fromJson(e as Map<String, dynamic>),
              )
              .toList() ??
          [],
      completedTime: json['completedTime'] as String?,
      createdTime: json['createdTime'] as String?,
      creatorId: (json['creatorId'] as num?)?.toInt(),
      creatorName: json['creatorName'] as String?,
      departmentId: (json['departmentId'] as num?)?.toInt(),
      detail: json['detail'] as String?,
      endTime: json['endTime'] as String?,
      name: json['name'] as String?,
      ownershipKnown: json['ownershipKnown'] as bool?,
      responsibleUserId: (json['responsibleUserId'] as num?)?.toInt(),
      startTime: json['startTime'] as String?,
      status: json['status'] as String?,
      tags:
          (json['tags'] as List<dynamic>?)
              ?.map((e) => TaskHistoryTag.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
    );

Map<String, dynamic> _$TaskHistorySnapshotToJson(
  TaskHistorySnapshot instance,
) => <String, dynamic>{
  'allDay': instance.allDay,
  'assignees': instance.assignees?.map((e) => e.toJson()).toList(),
  'completedTime': instance.completedTime,
  'createdTime': instance.createdTime,
  'creatorId': instance.creatorId,
  'creatorName': instance.creatorName,
  'departmentId': instance.departmentId,
  'detail': instance.detail,
  'endTime': instance.endTime,
  'name': instance.name,
  'ownershipKnown': instance.ownershipKnown,
  'responsibleUserId': instance.responsibleUserId,
  'startTime': instance.startTime,
  'status': instance.status,
  'tags': instance.tags?.map((e) => e.toJson()).toList(),
};

TaskHistoryTag _$TaskHistoryTagFromJson(Map<String, dynamic> json) =>
    TaskHistoryTag(
      color: json['color'] as String?,
      id: (json['id'] as num?)?.toInt(),
      name: json['name'] as String?,
    );

Map<String, dynamic> _$TaskHistoryTagToJson(TaskHistoryTag instance) =>
    <String, dynamic>{
      'color': instance.color,
      'id': instance.id,
      'name': instance.name,
    };

TaskHistoryTask _$TaskHistoryTaskFromJson(Map<String, dynamic> json) =>
    TaskHistoryTask(
      id: (json['id'] as num?)?.toInt(),
      lastChangedAt: json['lastChangedAt'] as String?,
      lastChangedBy: json['lastChangedBy'] as String?,
      name: json['name'] as String?,
      status: json['status'] as String?,
      versionCount: (json['versionCount'] as num?)?.toInt(),
    );

Map<String, dynamic> _$TaskHistoryTaskToJson(TaskHistoryTask instance) =>
    <String, dynamic>{
      'id': instance.id,
      'lastChangedAt': instance.lastChangedAt,
      'lastChangedBy': instance.lastChangedBy,
      'name': instance.name,
      'status': instance.status,
      'versionCount': instance.versionCount,
    };

TaskHistoryVersion _$TaskHistoryVersionFromJson(Map<String, dynamic> json) =>
    TaskHistoryVersion(
      action: json['action'] as String?,
      actorId: (json['actorId'] as num?)?.toInt(),
      actorName: json['actorName'] as String?,
      id: (json['id'] as num?)?.toInt(),
      recordedAt: json['recordedAt'] as String?,
      sourceVersionId: (json['sourceVersionId'] as num?)?.toInt(),
      summary: json['summary'] as String?,
      taskId: (json['taskId'] as num?)?.toInt(),
      version: (json['version'] as num?)?.toInt(),
    );

Map<String, dynamic> _$TaskHistoryVersionToJson(TaskHistoryVersion instance) =>
    <String, dynamic>{
      'action': instance.action,
      'actorId': instance.actorId,
      'actorName': instance.actorName,
      'id': instance.id,
      'recordedAt': instance.recordedAt,
      'sourceVersionId': instance.sourceVersionId,
      'summary': instance.summary,
      'taskId': instance.taskId,
      'version': instance.version,
    };

TaskPinRequest _$TaskPinRequestFromJson(Map<String, dynamic> json) =>
    TaskPinRequest(pinned: json['pinned'] as bool);

Map<String, dynamic> _$TaskPinRequestToJson(TaskPinRequest instance) =>
    <String, dynamic>{'pinned': instance.pinned};

TaskReviewRequest _$TaskReviewRequestFromJson(Map<String, dynamic> json) =>
    TaskReviewRequest(
      decision: taskReviewRequestDecisionFromJson(json['decision']),
      requestNotificationId: (json['requestNotificationId'] as num?)?.toInt(),
    );

Map<String, dynamic> _$TaskReviewRequestToJson(TaskReviewRequest instance) =>
    <String, dynamic>{
      'decision': taskReviewRequestDecisionToJson(instance.decision),
      'requestNotificationId': instance.requestNotificationId,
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
      createdTime: json['createdTime'] == null
          ? null
          : DateTime.parse(json['createdTime'] as String),
      creatorId: (json['creatorId'] as num?)?.toInt(),
      departmentId: (json['departmentId'] as num?)?.toInt(),
      endTime: json['endTime'] == null
          ? null
          : DateTime.parse(json['endTime'] as String),
      id: (json['id'] as num?)?.toInt(),
      name: json['name'] as String?,
      pinned: json['pinned'] as bool?,
      responsibleUserId: (json['responsibleUserId'] as num?)?.toInt(),
      startTime: json['startTime'] == null
          ? null
          : DateTime.parse(json['startTime'] as String),
      status: taskSummaryResponseStatusNullableFromJson(json['status']),
      tags:
          (json['tags'] as List<dynamic>?)
              ?.map((e) => TagView.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
    );

Map<String, dynamic> _$TaskSummaryResponseToJson(
  TaskSummaryResponse instance,
) => <String, dynamic>{
  'createdTime': instance.createdTime?.toIso8601String(),
  'creatorId': instance.creatorId,
  'departmentId': instance.departmentId,
  'endTime': instance.endTime?.toIso8601String(),
  'id': instance.id,
  'name': instance.name,
  'pinned': instance.pinned,
  'responsibleUserId': instance.responsibleUserId,
  'startTime': instance.startTime?.toIso8601String(),
  'status': taskSummaryResponseStatusNullableToJson(instance.status),
  'tags': instance.tags?.map((e) => e.toJson()).toList(),
};

TeamAssignment _$TeamAssignmentFromJson(Map<String, dynamic> json) =>
    TeamAssignment(teamId: (json['teamId'] as num?)?.toInt());

Map<String, dynamic> _$TeamAssignmentToJson(TeamAssignment instance) =>
    <String, dynamic>{'teamId': instance.teamId};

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
) => UpdateDepartmentRequest(deptName: json['deptName'] as String);

Map<String, dynamic> _$UpdateDepartmentRequestToJson(
  UpdateDepartmentRequest instance,
) => <String, dynamic>{'deptName': instance.deptName};

UpdateRequest _$UpdateRequestFromJson(Map<String, dynamic> json) =>
    UpdateRequest(
      email: json['email'] as String?,
      idCard: json['idCard'] as String?,
      mbti: json['mbti'] as String?,
      phone: json['phone'] as String?,
      realName: json['realName'] as String?,
    );

Map<String, dynamic> _$UpdateRequestToJson(UpdateRequest instance) =>
    <String, dynamic>{
      'email': instance.email,
      'idCard': instance.idCard,
      'mbti': instance.mbti,
      'phone': instance.phone,
      'realName': instance.realName,
    };

UpdateTeamRequest _$UpdateTeamRequestFromJson(Map<String, dynamic> json) =>
    UpdateTeamRequest(teamName: json['teamName'] as String);

Map<String, dynamic> _$UpdateTeamRequestToJson(UpdateTeamRequest instance) =>
    <String, dynamic>{'teamName': instance.teamName};

ApiEmployeeContractUploadsPost$RequestBody
_$ApiEmployeeContractUploadsPost$RequestBodyFromJson(
  Map<String, dynamic> json,
) => ApiEmployeeContractUploadsPost$RequestBody(file: json['file'] as String);

Map<String, dynamic> _$ApiEmployeeContractUploadsPost$RequestBodyToJson(
  ApiEmployeeContractUploadsPost$RequestBody instance,
) => <String, dynamic>{'file': instance.file};

ApiProfileAvatarPost$RequestBody _$ApiProfileAvatarPost$RequestBodyFromJson(
  Map<String, dynamic> json,
) => ApiProfileAvatarPost$RequestBody(file: json['file'] as String);

Map<String, dynamic> _$ApiProfileAvatarPost$RequestBodyToJson(
  ApiProfileAvatarPost$RequestBody instance,
) => <String, dynamic>{'file': instance.file};

ApiUsersUserIdEmployeeContractUploadsPost$RequestBody
_$ApiUsersUserIdEmployeeContractUploadsPost$RequestBodyFromJson(
  Map<String, dynamic> json,
) => ApiUsersUserIdEmployeeContractUploadsPost$RequestBody(
  file: json['file'] as String,
);

Map<String, dynamic>
_$ApiUsersUserIdEmployeeContractUploadsPost$RequestBodyToJson(
  ApiUsersUserIdEmployeeContractUploadsPost$RequestBody instance,
) => <String, dynamic>{'file': instance.file};
