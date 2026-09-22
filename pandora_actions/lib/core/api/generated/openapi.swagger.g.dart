// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'openapi.swagger.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

AdminStats _$AdminStatsFromJson(Map<String, dynamic> json) => AdminStats(
  departmentCount: (json['departmentCount'] as num?)?.toInt(),
  taskClosed: (json['taskClosed'] as num?)?.toInt(),
  taskInProgress: (json['taskInProgress'] as num?)?.toInt(),
  taskTotal: (json['taskTotal'] as num?)?.toInt(),
  teamCount: (json['teamCount'] as num?)?.toInt(),
  userActive: (json['userActive'] as num?)?.toInt(),
);

Map<String, dynamic> _$AdminStatsToJson(AdminStats instance) =>
    <String, dynamic>{
      'departmentCount': instance.departmentCount,
      'taskClosed': instance.taskClosed,
      'taskInProgress': instance.taskInProgress,
      'taskTotal': instance.taskTotal,
      'teamCount': instance.teamCount,
      'userActive': instance.userActive,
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

ApiResponseAdminStats _$ApiResponseAdminStatsFromJson(
  Map<String, dynamic> json,
) => ApiResponseAdminStats(
  data: json['data'] == null
      ? null
      : AdminStats.fromJson(json['data'] as Map<String, dynamic>),
  error: json['error'] == null
      ? null
      : ApiError.fromJson(json['error'] as Map<String, dynamic>),
  success: json['success'] as bool?,
);

Map<String, dynamic> _$ApiResponseAdminStatsToJson(
  ApiResponseAdminStats instance,
) => <String, dynamic>{
  'data': instance.data?.toJson(),
  'error': instance.error?.toJson(),
  'success': instance.success,
};

ApiResponseCalendarMonth _$ApiResponseCalendarMonthFromJson(
  Map<String, dynamic> json,
) => ApiResponseCalendarMonth(
  data: json['data'] == null
      ? null
      : CalendarMonth.fromJson(json['data'] as Map<String, dynamic>),
  error: json['error'] == null
      ? null
      : ApiError.fromJson(json['error'] as Map<String, dynamic>),
  success: json['success'] as bool?,
);

Map<String, dynamic> _$ApiResponseCalendarMonthToJson(
  ApiResponseCalendarMonth instance,
) => <String, dynamic>{
  'data': instance.data?.toJson(),
  'error': instance.error?.toJson(),
  'success': instance.success,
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

ApiResponseDepartmentView _$ApiResponseDepartmentViewFromJson(
  Map<String, dynamic> json,
) => ApiResponseDepartmentView(
  data: json['data'] == null
      ? null
      : DepartmentView.fromJson(json['data'] as Map<String, dynamic>),
  error: json['error'] == null
      ? null
      : ApiError.fromJson(json['error'] as Map<String, dynamic>),
  success: json['success'] as bool?,
);

Map<String, dynamic> _$ApiResponseDepartmentViewToJson(
  ApiResponseDepartmentView instance,
) => <String, dynamic>{
  'data': instance.data?.toJson(),
  'error': instance.error?.toJson(),
  'success': instance.success,
};

ApiResponseHomePanels _$ApiResponseHomePanelsFromJson(
  Map<String, dynamic> json,
) => ApiResponseHomePanels(
  data: json['data'] == null
      ? null
      : HomePanels.fromJson(json['data'] as Map<String, dynamic>),
  error: json['error'] == null
      ? null
      : ApiError.fromJson(json['error'] as Map<String, dynamic>),
  success: json['success'] as bool?,
);

Map<String, dynamic> _$ApiResponseHomePanelsToJson(
  ApiResponseHomePanels instance,
) => <String, dynamic>{
  'data': instance.data?.toJson(),
  'error': instance.error?.toJson(),
  'success': instance.success,
};

ApiResponseInsightView _$ApiResponseInsightViewFromJson(
  Map<String, dynamic> json,
) => ApiResponseInsightView(
  data: json['data'] == null
      ? null
      : InsightView.fromJson(json['data'] as Map<String, dynamic>),
  error: json['error'] == null
      ? null
      : ApiError.fromJson(json['error'] as Map<String, dynamic>),
  success: json['success'] as bool?,
);

Map<String, dynamic> _$ApiResponseInsightViewToJson(
  ApiResponseInsightView instance,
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

ApiResponseListDepartmentView _$ApiResponseListDepartmentViewFromJson(
  Map<String, dynamic> json,
) => ApiResponseListDepartmentView(
  data:
      (json['data'] as List<dynamic>?)
          ?.map((e) => DepartmentView.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
  error: json['error'] == null
      ? null
      : ApiError.fromJson(json['error'] as Map<String, dynamic>),
  success: json['success'] as bool?,
);

Map<String, dynamic> _$ApiResponseListDepartmentViewToJson(
  ApiResponseListDepartmentView instance,
) => <String, dynamic>{
  'data': instance.data?.map((e) => e.toJson()).toList(),
  'error': instance.error?.toJson(),
  'success': instance.success,
};

ApiResponseListJobTitleItem _$ApiResponseListJobTitleItemFromJson(
  Map<String, dynamic> json,
) => ApiResponseListJobTitleItem(
  data:
      (json['data'] as List<dynamic>?)
          ?.map((e) => JobTitleItem.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
  error: json['error'] == null
      ? null
      : ApiError.fromJson(json['error'] as Map<String, dynamic>),
  success: json['success'] as bool?,
);

Map<String, dynamic> _$ApiResponseListJobTitleItemToJson(
  ApiResponseListJobTitleItem instance,
) => <String, dynamic>{
  'data': instance.data?.map((e) => e.toJson()).toList(),
  'error': instance.error?.toJson(),
  'success': instance.success,
};

ApiResponseListJournalEntryView _$ApiResponseListJournalEntryViewFromJson(
  Map<String, dynamic> json,
) => ApiResponseListJournalEntryView(
  data:
      (json['data'] as List<dynamic>?)
          ?.map((e) => JournalEntryView.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
  error: json['error'] == null
      ? null
      : ApiError.fromJson(json['error'] as Map<String, dynamic>),
  success: json['success'] as bool?,
);

Map<String, dynamic> _$ApiResponseListJournalEntryViewToJson(
  ApiResponseListJournalEntryView instance,
) => <String, dynamic>{
  'data': instance.data?.map((e) => e.toJson()).toList(),
  'error': instance.error?.toJson(),
  'success': instance.success,
};

ApiResponseListJournalSummary _$ApiResponseListJournalSummaryFromJson(
  Map<String, dynamic> json,
) => ApiResponseListJournalSummary(
  data:
      (json['data'] as List<dynamic>?)
          ?.map((e) => JournalSummary.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
  error: json['error'] == null
      ? null
      : ApiError.fromJson(json['error'] as Map<String, dynamic>),
  success: json['success'] as bool?,
);

Map<String, dynamic> _$ApiResponseListJournalSummaryToJson(
  ApiResponseListJournalSummary instance,
) => <String, dynamic>{
  'data': instance.data?.map((e) => e.toJson()).toList(),
  'error': instance.error?.toJson(),
  'success': instance.success,
};

ApiResponseListLabeled _$ApiResponseListLabeledFromJson(
  Map<String, dynamic> json,
) => ApiResponseListLabeled(
  data:
      (json['data'] as List<dynamic>?)
          ?.map((e) => Labeled.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
  error: json['error'] == null
      ? null
      : ApiError.fromJson(json['error'] as Map<String, dynamic>),
  success: json['success'] as bool?,
);

Map<String, dynamic> _$ApiResponseListLabeledToJson(
  ApiResponseListLabeled instance,
) => <String, dynamic>{
  'data': instance.data?.map((e) => e.toJson()).toList(),
  'error': instance.error?.toJson(),
  'success': instance.success,
};

ApiResponseListString _$ApiResponseListStringFromJson(
  Map<String, dynamic> json,
) => ApiResponseListString(
  data:
      (json['data'] as List<dynamic>?)?.map((e) => e as String).toList() ?? [],
  error: json['error'] == null
      ? null
      : ApiError.fromJson(json['error'] as Map<String, dynamic>),
  success: json['success'] as bool?,
);

Map<String, dynamic> _$ApiResponseListStringToJson(
  ApiResponseListString instance,
) => <String, dynamic>{
  'data': instance.data,
  'error': instance.error?.toJson(),
  'success': instance.success,
};

ApiResponseListTaskView _$ApiResponseListTaskViewFromJson(
  Map<String, dynamic> json,
) => ApiResponseListTaskView(
  data:
      (json['data'] as List<dynamic>?)
          ?.map((e) => TaskView.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
  error: json['error'] == null
      ? null
      : ApiError.fromJson(json['error'] as Map<String, dynamic>),
  success: json['success'] as bool?,
);

Map<String, dynamic> _$ApiResponseListTaskViewToJson(
  ApiResponseListTaskView instance,
) => <String, dynamic>{
  'data': instance.data?.map((e) => e.toJson()).toList(),
  'error': instance.error?.toJson(),
  'success': instance.success,
};

ApiResponseListTeamView _$ApiResponseListTeamViewFromJson(
  Map<String, dynamic> json,
) => ApiResponseListTeamView(
  data:
      (json['data'] as List<dynamic>?)
          ?.map((e) => TeamView.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
  error: json['error'] == null
      ? null
      : ApiError.fromJson(json['error'] as Map<String, dynamic>),
  success: json['success'] as bool?,
);

Map<String, dynamic> _$ApiResponseListTeamViewToJson(
  ApiResponseListTeamView instance,
) => <String, dynamic>{
  'data': instance.data?.map((e) => e.toJson()).toList(),
  'error': instance.error?.toJson(),
  'success': instance.success,
};

ApiResponseListUserSummary _$ApiResponseListUserSummaryFromJson(
  Map<String, dynamic> json,
) => ApiResponseListUserSummary(
  data:
      (json['data'] as List<dynamic>?)
          ?.map((e) => UserSummary.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
  error: json['error'] == null
      ? null
      : ApiError.fromJson(json['error'] as Map<String, dynamic>),
  success: json['success'] as bool?,
);

Map<String, dynamic> _$ApiResponseListUserSummaryToJson(
  ApiResponseListUserSummary instance,
) => <String, dynamic>{
  'data': instance.data?.map((e) => e.toJson()).toList(),
  'error': instance.error?.toJson(),
  'success': instance.success,
};

ApiResponseLoginResponse _$ApiResponseLoginResponseFromJson(
  Map<String, dynamic> json,
) => ApiResponseLoginResponse(
  data: json['data'] == null
      ? null
      : LoginResponse.fromJson(json['data'] as Map<String, dynamic>),
  error: json['error'] == null
      ? null
      : ApiError.fromJson(json['error'] as Map<String, dynamic>),
  success: json['success'] as bool?,
);

Map<String, dynamic> _$ApiResponseLoginResponseToJson(
  ApiResponseLoginResponse instance,
) => <String, dynamic>{
  'data': instance.data?.toJson(),
  'error': instance.error?.toJson(),
  'success': instance.success,
};

ApiResponseOrgNode _$ApiResponseOrgNodeFromJson(Map<String, dynamic> json) =>
    ApiResponseOrgNode(
      data: json['data'] == null
          ? null
          : OrgNode.fromJson(json['data'] as Map<String, dynamic>),
      error: json['error'] == null
          ? null
          : ApiError.fromJson(json['error'] as Map<String, dynamic>),
      success: json['success'] as bool?,
    );

Map<String, dynamic> _$ApiResponseOrgNodeToJson(ApiResponseOrgNode instance) =>
    <String, dynamic>{
      'data': instance.data?.toJson(),
      'error': instance.error?.toJson(),
      'success': instance.success,
    };

ApiResponseProfileStats _$ApiResponseProfileStatsFromJson(
  Map<String, dynamic> json,
) => ApiResponseProfileStats(
  data: json['data'] == null
      ? null
      : ProfileStats.fromJson(json['data'] as Map<String, dynamic>),
  error: json['error'] == null
      ? null
      : ApiError.fromJson(json['error'] as Map<String, dynamic>),
  success: json['success'] as bool?,
);

Map<String, dynamic> _$ApiResponseProfileStatsToJson(
  ApiResponseProfileStats instance,
) => <String, dynamic>{
  'data': instance.data?.toJson(),
  'error': instance.error?.toJson(),
  'success': instance.success,
};

ApiResponseProfileView _$ApiResponseProfileViewFromJson(
  Map<String, dynamic> json,
) => ApiResponseProfileView(
  data: json['data'] == null
      ? null
      : ProfileView.fromJson(json['data'] as Map<String, dynamic>),
  error: json['error'] == null
      ? null
      : ApiError.fromJson(json['error'] as Map<String, dynamic>),
  success: json['success'] as bool?,
);

Map<String, dynamic> _$ApiResponseProfileViewToJson(
  ApiResponseProfileView instance,
) => <String, dynamic>{
  'data': instance.data?.toJson(),
  'error': instance.error?.toJson(),
  'success': instance.success,
};

ApiResponseTaskView _$ApiResponseTaskViewFromJson(Map<String, dynamic> json) =>
    ApiResponseTaskView(
      data: json['data'] == null
          ? null
          : TaskView.fromJson(json['data'] as Map<String, dynamic>),
      error: json['error'] == null
          ? null
          : ApiError.fromJson(json['error'] as Map<String, dynamic>),
      success: json['success'] as bool?,
    );

Map<String, dynamic> _$ApiResponseTaskViewToJson(
  ApiResponseTaskView instance,
) => <String, dynamic>{
  'data': instance.data?.toJson(),
  'error': instance.error?.toJson(),
  'success': instance.success,
};

ApiResponseTeamView _$ApiResponseTeamViewFromJson(Map<String, dynamic> json) =>
    ApiResponseTeamView(
      data: json['data'] == null
          ? null
          : TeamView.fromJson(json['data'] as Map<String, dynamic>),
      error: json['error'] == null
          ? null
          : ApiError.fromJson(json['error'] as Map<String, dynamic>),
      success: json['success'] as bool?,
    );

Map<String, dynamic> _$ApiResponseTeamViewToJson(
  ApiResponseTeamView instance,
) => <String, dynamic>{
  'data': instance.data?.toJson(),
  'error': instance.error?.toJson(),
  'success': instance.success,
};

ApiResponseUserSummary _$ApiResponseUserSummaryFromJson(
  Map<String, dynamic> json,
) => ApiResponseUserSummary(
  data: json['data'] == null
      ? null
      : UserSummary.fromJson(json['data'] as Map<String, dynamic>),
  error: json['error'] == null
      ? null
      : ApiError.fromJson(json['error'] as Map<String, dynamic>),
  success: json['success'] as bool?,
);

Map<String, dynamic> _$ApiResponseUserSummaryToJson(
  ApiResponseUserSummary instance,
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

CalendarDay _$CalendarDayFromJson(Map<String, dynamic> json) => CalendarDay(
  date: json['date'] as String?,
  tasks:
      (json['tasks'] as List<dynamic>?)
          ?.map((e) => TaskView.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
);

Map<String, dynamic> _$CalendarDayToJson(CalendarDay instance) =>
    <String, dynamic>{
      'date': instance.date,
      'tasks': instance.tasks?.map((e) => e.toJson()).toList(),
    };

CalendarMonth _$CalendarMonthFromJson(Map<String, dynamic> json) =>
    CalendarMonth(
      days:
          (json['days'] as List<dynamic>?)
              ?.map((e) => CalendarDay.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
      month: (json['month'] as num?)?.toInt(),
      year: (json['year'] as num?)?.toInt(),
    );

Map<String, dynamic> _$CalendarMonthToJson(CalendarMonth instance) =>
    <String, dynamic>{
      'days': instance.days?.map((e) => e.toJson()).toList(),
      'month': instance.month,
      'year': instance.year,
    };

CreateTaskRequest _$CreateTaskRequestFromJson(Map<String, dynamic> json) =>
    CreateTaskRequest(
      assigneeIds:
          (json['assigneeIds'] as List<dynamic>?)
              ?.map((e) => (e as num).toInt())
              .toList() ??
          [],
      detail: json['detail'] as String?,
      endTime: json['endTime'] == null
          ? null
          : DateTime.parse(json['endTime'] as String),
      name: json['name'] as String,
      priority: json['priority'] as String,
      startTime: json['startTime'] == null
          ? null
          : DateTime.parse(json['startTime'] as String),
    );

Map<String, dynamic> _$CreateTaskRequestToJson(CreateTaskRequest instance) =>
    <String, dynamic>{
      'assigneeIds': instance.assigneeIds,
      'detail': instance.detail,
      'endTime': instance.endTime?.toIso8601String(),
      'name': instance.name,
      'priority': instance.priority,
      'startTime': instance.startTime?.toIso8601String(),
    };

CreateUserRequest _$CreateUserRequestFromJson(Map<String, dynamic> json) =>
    CreateUserRequest(
      age: (json['age'] as num?)?.toInt(),
      avatarUrl: json['avatarUrl'] as String?,
      departmentIds:
          (json['departmentIds'] as List<dynamic>?)
              ?.map((e) => (e as num).toInt())
              .toList() ??
          [],
      jobTitle: json['jobTitle'] as String?,
      mbti: json['mbti'] as String?,
      name: json['name'] as String,
      password: json['password'] as String,
      position: json['position'] as String,
      teamIds:
          (json['teamIds'] as List<dynamic>?)
              ?.map((e) => (e as num).toInt())
              .toList() ??
          [],
      username: json['username'] as String,
    );

Map<String, dynamic> _$CreateUserRequestToJson(CreateUserRequest instance) =>
    <String, dynamic>{
      'age': instance.age,
      'avatarUrl': instance.avatarUrl,
      'departmentIds': instance.departmentIds,
      'jobTitle': instance.jobTitle,
      'mbti': instance.mbti,
      'name': instance.name,
      'password': instance.password,
      'position': instance.position,
      'teamIds': instance.teamIds,
      'username': instance.username,
    };

CurrentUser _$CurrentUserFromJson(Map<String, dynamic> json) => CurrentUser(
  age: (json['age'] as num?)?.toInt(),
  avatarUrl: json['avatarUrl'] as String?,
  departments:
      (json['departments'] as List<dynamic>?)
          ?.map((e) => e as String)
          .toList() ??
      [],
  id: (json['id'] as num?)?.toInt(),
  jobTitle: json['jobTitle'] as String?,
  mbti: json['mbti'] as String?,
  name: json['name'] as String?,
  position: json['position'] as String?,
  teams:
      (json['teams'] as List<dynamic>?)?.map((e) => e as String).toList() ?? [],
  username: json['username'] as String?,
);

Map<String, dynamic> _$CurrentUserToJson(CurrentUser instance) =>
    <String, dynamic>{
      'age': instance.age,
      'avatarUrl': instance.avatarUrl,
      'departments': instance.departments,
      'id': instance.id,
      'jobTitle': instance.jobTitle,
      'mbti': instance.mbti,
      'name': instance.name,
      'position': instance.position,
      'teams': instance.teams,
      'username': instance.username,
    };

DayCount _$DayCountFromJson(Map<String, dynamic> json) => DayCount(
  count: (json['count'] as num?)?.toInt(),
  date: json['date'] as String?,
);

Map<String, dynamic> _$DayCountToJson(DayCount instance) => <String, dynamic>{
  'count': instance.count,
  'date': instance.date,
};

DepartmentView _$DepartmentViewFromJson(Map<String, dynamic> json) =>
    DepartmentView(
      id: (json['id'] as num?)?.toInt(),
      leaderId: (json['leaderId'] as num?)?.toInt(),
      leaderName: json['leaderName'] as String?,
      members:
          (json['members'] as List<dynamic>?)
              ?.map((e) => NamedRef.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
      name: json['name'] as String?,
    );

Map<String, dynamic> _$DepartmentViewToJson(DepartmentView instance) =>
    <String, dynamic>{
      'id': instance.id,
      'leaderId': instance.leaderId,
      'leaderName': instance.leaderName,
      'members': instance.members?.map((e) => e.toJson()).toList(),
      'name': instance.name,
    };

HeatCell _$HeatCellFromJson(Map<String, dynamic> json) => HeatCell(
  count: (json['count'] as num?)?.toInt(),
  date: json['date'] as String?,
);

Map<String, dynamic> _$HeatCellToJson(HeatCell instance) => <String, dynamic>{
  'count': instance.count,
  'date': instance.date,
};

HomePanels _$HomePanelsFromJson(Map<String, dynamic> json) => HomePanels(
  createdHigh:
      (json['createdHigh'] as List<dynamic>?)
          ?.map((e) => TaskView.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
  createdLow:
      (json['createdLow'] as List<dynamic>?)
          ?.map((e) => TaskView.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
  dispatchedHigh:
      (json['dispatchedHigh'] as List<dynamic>?)
          ?.map((e) => TaskView.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
  dispatchedLow:
      (json['dispatchedLow'] as List<dynamic>?)
          ?.map((e) => TaskView.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
);

Map<String, dynamic> _$HomePanelsToJson(
  HomePanels instance,
) => <String, dynamic>{
  'createdHigh': instance.createdHigh?.map((e) => e.toJson()).toList(),
  'createdLow': instance.createdLow?.map((e) => e.toJson()).toList(),
  'dispatchedHigh': instance.dispatchedHigh?.map((e) => e.toJson()).toList(),
  'dispatchedLow': instance.dispatchedLow?.map((e) => e.toJson()).toList(),
};

InsightView _$InsightViewFromJson(Map<String, dynamic> json) => InsightView(
  objective: json['objective'] == null
      ? null
      : ObjectiveData.fromJson(json['objective'] as Map<String, dynamic>),
  report: json['report'] == null
      ? null
      : ReportView.fromJson(json['report'] as Map<String, dynamic>),
  reportUnavailableReason: json['reportUnavailableReason'] as String?,
);

Map<String, dynamic> _$InsightViewToJson(InsightView instance) =>
    <String, dynamic>{
      'objective': instance.objective?.toJson(),
      'report': instance.report?.toJson(),
      'reportUnavailableReason': instance.reportUnavailableReason,
    };

JobTitleItem _$JobTitleItemFromJson(Map<String, dynamic> json) => JobTitleItem(
  label: json['label'] as String?,
  level: (json['level'] as num?)?.toInt(),
  track: json['track'] as String?,
);

Map<String, dynamic> _$JobTitleItemToJson(JobTitleItem instance) =>
    <String, dynamic>{
      'label': instance.label,
      'level': instance.level,
      'track': instance.track,
    };

JournalEntryView _$JournalEntryViewFromJson(Map<String, dynamic> json) =>
    JournalEntryView(
      content: json['content'] as String?,
      createdAt: json['createdAt'] == null
          ? null
          : DateTime.parse(json['createdAt'] as String),
      id: (json['id'] as num?)?.toInt(),
      taskId: (json['taskId'] as num?)?.toInt(),
      taskName: json['taskName'] as String?,
    );

Map<String, dynamic> _$JournalEntryViewToJson(JournalEntryView instance) =>
    <String, dynamic>{
      'content': instance.content,
      'createdAt': instance.createdAt?.toIso8601String(),
      'id': instance.id,
      'taskId': instance.taskId,
      'taskName': instance.taskName,
    };

JournalSummary _$JournalSummaryFromJson(Map<String, dynamic> json) =>
    JournalSummary(
      entryCount: (json['entryCount'] as num?)?.toInt(),
      excerpt: json['excerpt'] as String?,
      id: (json['id'] as num?)?.toInt(),
      logDate: json['logDate'] == null
          ? null
          : DateTime.parse(json['logDate'] as String),
    );

Map<String, dynamic> _$JournalSummaryToJson(JournalSummary instance) =>
    <String, dynamic>{
      'entryCount': instance.entryCount,
      'excerpt': instance.excerpt,
      'id': instance.id,
      'logDate': _dateToJson(instance.logDate),
    };

JournalView _$JournalViewFromJson(Map<String, dynamic> json) => JournalView(
  contentPlan: json['contentPlan'] as String?,
  contentToday: json['contentToday'] as String?,
  entries:
      (json['entries'] as List<dynamic>?)
          ?.map((e) => JournalEntryView.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
  id: (json['id'] as num?)?.toInt(),
  logDate: json['logDate'] == null
      ? null
      : DateTime.parse(json['logDate'] as String),
  referencedTasks:
      (json['referencedTasks'] as List<dynamic>?)
          ?.map((e) => NamedRef.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
  updatedAt: json['updatedAt'] == null
      ? null
      : DateTime.parse(json['updatedAt'] as String),
);

Map<String, dynamic> _$JournalViewToJson(
  JournalView instance,
) => <String, dynamic>{
  'contentPlan': instance.contentPlan,
  'contentToday': instance.contentToday,
  'entries': instance.entries?.map((e) => e.toJson()).toList(),
  'id': instance.id,
  'logDate': _dateToJson(instance.logDate),
  'referencedTasks': instance.referencedTasks?.map((e) => e.toJson()).toList(),
  'updatedAt': instance.updatedAt?.toIso8601String(),
};

Labeled _$LabeledFromJson(Map<String, dynamic> json) => Labeled(
  label: json['label'] as String?,
  level: (json['level'] as num?)?.toInt(),
);

Map<String, dynamic> _$LabeledToJson(Labeled instance) => <String, dynamic>{
  'label': instance.label,
  'level': instance.level,
};

LoginRequest _$LoginRequestFromJson(Map<String, dynamic> json) => LoginRequest(
  password: json['password'] as String,
  username: json['username'] as String,
);

Map<String, dynamic> _$LoginRequestToJson(LoginRequest instance) =>
    <String, dynamic>{
      'password': instance.password,
      'username': instance.username,
    };

LoginResponse _$LoginResponseFromJson(Map<String, dynamic> json) =>
    LoginResponse(
      token: json['token'] as String?,
      user: json['user'] == null
          ? null
          : CurrentUser.fromJson(json['user'] as Map<String, dynamic>),
    );

Map<String, dynamic> _$LoginResponseToJson(LoginResponse instance) =>
    <String, dynamic>{'token': instance.token, 'user': instance.user?.toJson()};

MemberRequest _$MemberRequestFromJson(Map<String, dynamic> json) =>
    MemberRequest(userId: (json['userId'] as num?)?.toInt());

Map<String, dynamic> _$MemberRequestToJson(MemberRequest instance) =>
    <String, dynamic>{'userId': instance.userId};

NamedRef _$NamedRefFromJson(Map<String, dynamic> json) =>
    NamedRef(id: (json['id'] as num?)?.toInt(), name: json['name'] as String?);

Map<String, dynamic> _$NamedRefToJson(NamedRef instance) => <String, dynamic>{
  'id': instance.id,
  'name': instance.name,
};

ObjectiveData _$ObjectiveDataFromJson(Map<String, dynamic> json) =>
    ObjectiveData(
      closedRatio: (json['closedRatio'] as num?)?.toDouble(),
      entryCount: (json['entryCount'] as num?)?.toInt(),
      journalCount: (json['journalCount'] as num?)?.toInt(),
      taskClosed: (json['taskClosed'] as num?)?.toInt(),
      taskInProgress: (json['taskInProgress'] as num?)?.toInt(),
      taskSeries:
          (json['taskSeries'] as List<dynamic>?)
              ?.map((e) => DayCount.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
      taskTotal: (json['taskTotal'] as num?)?.toInt(),
    );

Map<String, dynamic> _$ObjectiveDataToJson(ObjectiveData instance) =>
    <String, dynamic>{
      'closedRatio': instance.closedRatio,
      'entryCount': instance.entryCount,
      'journalCount': instance.journalCount,
      'taskClosed': instance.taskClosed,
      'taskInProgress': instance.taskInProgress,
      'taskSeries': instance.taskSeries?.map((e) => e.toJson()).toList(),
      'taskTotal': instance.taskTotal,
    };

OrgNode _$OrgNodeFromJson(Map<String, dynamic> json) => OrgNode(
  children:
      (json['children'] as List<dynamic>?)
          ?.map((e) => OrgNode.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
  id: (json['id'] as num?)?.toInt(),
  label: json['label'] as String?,
  subtitle: json['subtitle'] as String?,
  type: json['type'] as String?,
);

Map<String, dynamic> _$OrgNodeToJson(OrgNode instance) => <String, dynamic>{
  'children': instance.children?.map((e) => e.toJson()).toList(),
  'id': instance.id,
  'label': instance.label,
  'subtitle': instance.subtitle,
  'type': instance.type,
};

ProfileStats _$ProfileStatsFromJson(Map<String, dynamic> json) => ProfileStats(
  entryCount: (json['entryCount'] as num?)?.toInt(),
  heatmap:
      (json['heatmap'] as List<dynamic>?)
          ?.map((e) => HeatCell.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
  journalCount: (json['journalCount'] as num?)?.toInt(),
  workTaskCount: (json['workTaskCount'] as num?)?.toInt(),
);

Map<String, dynamic> _$ProfileStatsToJson(ProfileStats instance) =>
    <String, dynamic>{
      'entryCount': instance.entryCount,
      'heatmap': instance.heatmap?.map((e) => e.toJson()).toList(),
      'journalCount': instance.journalCount,
      'workTaskCount': instance.workTaskCount,
    };

ProfileView _$ProfileViewFromJson(Map<String, dynamic> json) => ProfileView(
  age: (json['age'] as num?)?.toInt(),
  avatarUrl: json['avatarUrl'] as String?,
  departments:
      (json['departments'] as List<dynamic>?)
          ?.map((e) => NamedRef.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
  id: (json['id'] as num?)?.toInt(),
  jobTitle: json['jobTitle'] as String?,
  mbti: json['mbti'] as String?,
  name: json['name'] as String?,
  position: json['position'] as String?,
  teams:
      (json['teams'] as List<dynamic>?)
          ?.map((e) => NamedRef.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
  username: json['username'] as String?,
);

Map<String, dynamic> _$ProfileViewToJson(ProfileView instance) =>
    <String, dynamic>{
      'age': instance.age,
      'avatarUrl': instance.avatarUrl,
      'departments': instance.departments?.map((e) => e.toJson()).toList(),
      'id': instance.id,
      'jobTitle': instance.jobTitle,
      'mbti': instance.mbti,
      'name': instance.name,
      'position': instance.position,
      'teams': instance.teams?.map((e) => e.toJson()).toList(),
      'username': instance.username,
    };

ReportView _$ReportViewFromJson(Map<String, dynamic> json) => ReportView(
  careerAdvice: json['careerAdvice'] as String?,
  id: (json['id'] as num?)?.toInt(),
  portrait: json['portrait'] as String?,
  recentAdvice: json['recentAdvice'] as String?,
  reportDate: json['reportDate'] == null
      ? null
      : DateTime.parse(json['reportDate'] as String),
);

Map<String, dynamic> _$ReportViewToJson(ReportView instance) =>
    <String, dynamic>{
      'careerAdvice': instance.careerAdvice,
      'id': instance.id,
      'portrait': instance.portrait,
      'recentAdvice': instance.recentAdvice,
      'reportDate': _dateToJson(instance.reportDate),
    };

SaveDepartmentRequest _$SaveDepartmentRequestFromJson(
  Map<String, dynamic> json,
) => SaveDepartmentRequest(
  leaderId: (json['leaderId'] as num?)?.toInt(),
  name: json['name'] as String,
);

Map<String, dynamic> _$SaveDepartmentRequestToJson(
  SaveDepartmentRequest instance,
) => <String, dynamic>{'leaderId': instance.leaderId, 'name': instance.name};

SaveJournalRequest _$SaveJournalRequestFromJson(Map<String, dynamic> json) =>
    SaveJournalRequest(
      contentPlan: json['contentPlan'] as String?,
      contentToday: json['contentToday'] as String?,
      logDate: DateTime.parse(json['logDate'] as String),
      taskIds:
          (json['taskIds'] as List<dynamic>?)
              ?.map((e) => (e as num).toInt())
              .toList() ??
          [],
    );

Map<String, dynamic> _$SaveJournalRequestToJson(SaveJournalRequest instance) =>
    <String, dynamic>{
      'contentPlan': instance.contentPlan,
      'contentToday': instance.contentToday,
      'logDate': _dateToJson(instance.logDate),
      'taskIds': instance.taskIds,
    };

SaveTeamRequest _$SaveTeamRequestFromJson(Map<String, dynamic> json) =>
    SaveTeamRequest(
      leaderId: (json['leaderId'] as num?)?.toInt(),
      name: json['name'] as String,
    );

Map<String, dynamic> _$SaveTeamRequestToJson(SaveTeamRequest instance) =>
    <String, dynamic>{'leaderId': instance.leaderId, 'name': instance.name};

TaskView _$TaskViewFromJson(Map<String, dynamic> json) => TaskView(
  assignees:
      (json['assignees'] as List<dynamic>?)
          ?.map((e) => NamedRef.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
  creatorId: (json['creatorId'] as num?)?.toInt(),
  creatorName: json['creatorName'] as String?,
  detail: json['detail'] as String?,
  endTime: json['endTime'] == null
      ? null
      : DateTime.parse(json['endTime'] as String),
  entries:
      (json['entries'] as List<dynamic>?)
          ?.map((e) => JournalEntryView.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
  entryCount: (json['entryCount'] as num?)?.toInt(),
  finishedAt: json['finishedAt'] == null
      ? null
      : DateTime.parse(json['finishedAt'] as String),
  id: (json['id'] as num?)?.toInt(),
  name: json['name'] as String?,
  priority: json['priority'] as String?,
  source: json['source'] as String?,
  startTime: json['startTime'] == null
      ? null
      : DateTime.parse(json['startTime'] as String),
  status: json['status'] as String?,
);

Map<String, dynamic> _$TaskViewToJson(TaskView instance) => <String, dynamic>{
  'assignees': instance.assignees?.map((e) => e.toJson()).toList(),
  'creatorId': instance.creatorId,
  'creatorName': instance.creatorName,
  'detail': instance.detail,
  'endTime': instance.endTime?.toIso8601String(),
  'entries': instance.entries?.map((e) => e.toJson()).toList(),
  'entryCount': instance.entryCount,
  'finishedAt': instance.finishedAt?.toIso8601String(),
  'id': instance.id,
  'name': instance.name,
  'priority': instance.priority,
  'source': instance.source,
  'startTime': instance.startTime?.toIso8601String(),
  'status': instance.status,
};

TeamView _$TeamViewFromJson(Map<String, dynamic> json) => TeamView(
  derivedDepartmentId: (json['derivedDepartmentId'] as num?)?.toInt(),
  derivedDepartmentName: json['derivedDepartmentName'] as String?,
  id: (json['id'] as num?)?.toInt(),
  leaderId: (json['leaderId'] as num?)?.toInt(),
  leaderName: json['leaderName'] as String?,
  members:
      (json['members'] as List<dynamic>?)
          ?.map((e) => NamedRef.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
  name: json['name'] as String?,
);

Map<String, dynamic> _$TeamViewToJson(TeamView instance) => <String, dynamic>{
  'derivedDepartmentId': instance.derivedDepartmentId,
  'derivedDepartmentName': instance.derivedDepartmentName,
  'id': instance.id,
  'leaderId': instance.leaderId,
  'leaderName': instance.leaderName,
  'members': instance.members?.map((e) => e.toJson()).toList(),
  'name': instance.name,
};

UpdateProfileRequest _$UpdateProfileRequestFromJson(
  Map<String, dynamic> json,
) => UpdateProfileRequest(
  age: (json['age'] as num?)?.toInt(),
  avatarUrl: json['avatarUrl'] as String?,
  mbti: json['mbti'] as String?,
  name: json['name'] as String?,
);

Map<String, dynamic> _$UpdateProfileRequestToJson(
  UpdateProfileRequest instance,
) => <String, dynamic>{
  'age': instance.age,
  'avatarUrl': instance.avatarUrl,
  'mbti': instance.mbti,
  'name': instance.name,
};

UpdateTaskRequest _$UpdateTaskRequestFromJson(Map<String, dynamic> json) =>
    UpdateTaskRequest(
      assigneeIds:
          (json['assigneeIds'] as List<dynamic>?)
              ?.map((e) => (e as num).toInt())
              .toList() ??
          [],
      detail: json['detail'] as String?,
      endTime: json['endTime'] == null
          ? null
          : DateTime.parse(json['endTime'] as String),
      name: json['name'] as String?,
      priority: json['priority'] as String?,
      startTime: json['startTime'] == null
          ? null
          : DateTime.parse(json['startTime'] as String),
    );

Map<String, dynamic> _$UpdateTaskRequestToJson(UpdateTaskRequest instance) =>
    <String, dynamic>{
      'assigneeIds': instance.assigneeIds,
      'detail': instance.detail,
      'endTime': instance.endTime?.toIso8601String(),
      'name': instance.name,
      'priority': instance.priority,
      'startTime': instance.startTime?.toIso8601String(),
    };

UpdateUserRequest _$UpdateUserRequestFromJson(Map<String, dynamic> json) =>
    UpdateUserRequest(
      age: (json['age'] as num?)?.toInt(),
      avatarUrl: json['avatarUrl'] as String?,
      departmentIds:
          (json['departmentIds'] as List<dynamic>?)
              ?.map((e) => (e as num).toInt())
              .toList() ??
          [],
      jobTitle: json['jobTitle'] as String?,
      mbti: json['mbti'] as String?,
      name: json['name'] as String?,
      password: json['password'] as String?,
      position: json['position'] as String?,
      teamIds:
          (json['teamIds'] as List<dynamic>?)
              ?.map((e) => (e as num).toInt())
              .toList() ??
          [],
    );

Map<String, dynamic> _$UpdateUserRequestToJson(UpdateUserRequest instance) =>
    <String, dynamic>{
      'age': instance.age,
      'avatarUrl': instance.avatarUrl,
      'departmentIds': instance.departmentIds,
      'jobTitle': instance.jobTitle,
      'mbti': instance.mbti,
      'name': instance.name,
      'password': instance.password,
      'position': instance.position,
      'teamIds': instance.teamIds,
    };

UserSummary _$UserSummaryFromJson(Map<String, dynamic> json) => UserSummary(
  age: (json['age'] as num?)?.toInt(),
  avatarUrl: json['avatarUrl'] as String?,
  departments:
      (json['departments'] as List<dynamic>?)
          ?.map((e) => NamedRef.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
  id: (json['id'] as num?)?.toInt(),
  jobTitle: json['jobTitle'] as String?,
  mbti: json['mbti'] as String?,
  name: json['name'] as String?,
  position: json['position'] as String?,
  recordStatus: json['recordStatus'] as String?,
  teams:
      (json['teams'] as List<dynamic>?)
          ?.map((e) => NamedRef.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
  username: json['username'] as String?,
);

Map<String, dynamic> _$UserSummaryToJson(UserSummary instance) =>
    <String, dynamic>{
      'age': instance.age,
      'avatarUrl': instance.avatarUrl,
      'departments': instance.departments?.map((e) => e.toJson()).toList(),
      'id': instance.id,
      'jobTitle': instance.jobTitle,
      'mbti': instance.mbti,
      'name': instance.name,
      'position': instance.position,
      'recordStatus': instance.recordStatus,
      'teams': instance.teams?.map((e) => e.toJson()).toList(),
      'username': instance.username,
    };
