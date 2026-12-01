import '../features/notifications/api/notification_api_repository.dart';
import '../features/notifications/notification_repository.dart';

import 'package:pandora_actions/core/time/business_time.dart';
import 'package:pandora_actions/core/avatar/avatar_repository.dart';
import 'package:pandora_actions/shared/avatar/avatar_transport.dart';
import 'package:pandora_actions/core/people_lookup/people_lookup_repository.dart';
import 'package:pandora_actions/shared/people_lookup/people_lookup_api_repository.dart';

import '../features/ai/ai_analysis_repository.dart';
import '../features/ai/api/ai_analysis_api_repository.dart';
import '../features/customer/api/customer_api_repository.dart';
import '../features/customer/customer_repository.dart';
import '../features/calendar/api/calendar_api_repository.dart';
import '../features/calendar/calendar_repository.dart';
import '../features/daily_plans/daily_plans_repository.dart';
import '../features/daily_plans/api/daily_plans_api_repository.dart';
import '../features/holiday/api/holiday_api_repository.dart';
import '../features/holiday/holiday_store.dart';
import '../features/home/api/home_api_repository.dart';
import '../features/home/api/pending_review_api_probe.dart';
import '../features/home/home_repository.dart';
import '../features/home/pending_review_probe.dart';
import '../features/journal/api/journal_api_repository.dart';
import '../features/journal/domain/journal_repository.dart';
import '../features/personal_top_tasks/api/personal_top_tasks_api_repository.dart';
import '../features/person_calendar/api/person_calendar_overview_api_repository.dart';
import '../features/person_calendar/person_calendar_overview.dart';
import '../features/personal_top_tasks/personal_top_tasks_repository.dart';
import '../features/profile/api/profile_api_repository.dart';
import '../features/profile/profile_repository.dart';
import '../features/task_detail/api/task_detail_api_repository.dart';
import '../features/task_detail/task_detail_repository.dart';
import 'avatar_api_repository.dart';
import 'field_api.dart';
import '../features/annotations/annotation_repository.dart';
import '../features/annotations/api/annotation_api_repository.dart';
import '../features/task_overview/task_overview_repository.dart';
import '../features/task_overview/api/task_overview_api_repository.dart';

/// 一次登录会话内共享的真实数据适配器集合。
///
/// 页面/路由只依赖这个集合里的领域端口；具体请求、生成 DTO 与错误解码都
/// 收在各 feature 的 `api/` 适配器里。没有 API（独立 widget 测试）时保持
/// null，页面回落到显式不可用端口，不会发请求或伪造数据。
class FieldDataSources {
  const FieldDataSources({
    required this.homeRepository,
    this.taskOverviewRepository,
    this.notificationRepository,
    this.customerRepository,
    required this.calendarRepository,
    this.dailyPlansRepository = const UnavailableDailyPlansRepository(),
    this.holidayCalendarStore,
    this.personCalendarRepository,
    required this.journalRepository,
    this.personJournalMonthRepository,
    this.personCalendarOverviewRepository,
    required this.personalTopTasksRepository,
    required this.taskDetailRepository,
    required this.assigneeDirectory,
    required this.aiRepository,
    required this.profileRepository,
    this.avatarRepository,
    this.annotationRepository,
    this.peopleLookupRepository,
    this.pendingReviewProbe = const UnavailablePendingReviewProbe(),
  });

  final TaskOverviewRepository? taskOverviewRepository;
  final NotificationRepository? notificationRepository;
  final CustomerRepository? customerRepository;
  final FieldHomeRepository homeRepository;
  final FieldCalendarRepository calendarRepository;
  final DailyPlansRepository dailyPlansRepository;

  /// 四处月历共享的公共节假日缓存；生产装配注入真实 API 适配器。
  final HolidayCalendarStore? holidayCalendarStore;

  /// 目标员工的任务读取：按人员 id 构造，强制带 `associatedUserId`。
  final FieldCalendarRepository Function(String personId)?
  personCalendarRepository;

  final JournalRepository journalRepository;

  /// 目标员工的日志月历读取；仅为同一真实日志适配器的目标月份能力。
  final JournalMonthForPersonRepository? personJournalMonthRepository;

  /// 目标员工月概览（姓名/电话/邮箱与 completed/executable/applicable）。
  final PersonCalendarOverviewRepository? personCalendarOverviewRepository;
  final PersonalTopTasksRepository personalTopTasksRepository;
  final TaskDetailRepository taskDetailRepository;
  final PeopleLookupRepository assigneeDirectory;
  final AiAnalysisRepository aiRepository;
  final ProfileRepository profileRepository;
  final AvatarRepository? avatarRepository;
  final AnnotationRepository? annotationRepository;
  final PeopleLookupRepository? peopleLookupRepository;
  final PendingReviewProbe pendingReviewProbe;

  /// 从共享后端边界构造全部员工端适配器。
  ///
  /// [now] 只供测试固定“业务今天”，不改变服务端排序与判定；[time] 是本次
  /// 构建的业务时区，省略时读取 `PANDORA_TIME_ZONE`。
  factory FieldDataSources.fromApi(
    FieldApi api, {
    DateTime Function()? now,
    BusinessTime? time,
  }) {
    final BusinessTime businessTime = time ?? BusinessTime.fromEnvironment();
    final TaskDetailApiRepository taskDetail = TaskDetailApiRepository(
      api,
      time: businessTime,
    );
    final JournalApiRepository journal = JournalApiRepository(
      api,
      clock: now,
      time: businessTime,
    );
    final HolidayCalendarStore holidayCalendarStore = HolidayCalendarStore(
      repository: HolidayCalendarApiRepository(api, time: businessTime),
    );
    final AvatarRepository? avatars = api is AvatarTransport
        ? AvatarApiRepository(api as AvatarTransport)
        : null;
    return FieldDataSources(
      taskOverviewRepository: TaskOverviewApiRepository(api, businessTime),
      notificationRepository: NotificationApiRepository(api),
      customerRepository: CustomerApiRepository(api),
      homeRepository: HomeApiRepository(api, time: businessTime),
      calendarRepository: CalendarApiRepository(api, time: businessTime),
      dailyPlansRepository: DailyPlansApiRepository(api, time: businessTime),
      holidayCalendarStore: holidayCalendarStore,
      personCalendarRepository: (String personId) => CalendarApiRepository(
        api,
        time: businessTime,
        personScopeId: personId,
      ),
      journalRepository: journal,
      personJournalMonthRepository: journal,
      personCalendarOverviewRepository: PersonCalendarOverviewApiRepository(
        api,
        time: businessTime,
      ),
      personalTopTasksRepository: PersonalTopTasksApiRepository(api),
      taskDetailRepository: taskDetail,
      assigneeDirectory: taskDetail.peopleLookupRepository,
      aiRepository: AiAnalysisApiRepository(api, time: businessTime),
      profileRepository: ProfileApiRepository(api, avatars: avatars),
      avatarRepository: avatars,
      annotationRepository: AnnotationApiRepository(api),
      peopleLookupRepository: PeopleLookupApiRepository(
        api.invoke,
        currentUserId: () => api.currentUserId,
        time: businessTime,
      ),
      pendingReviewProbe: PendingReviewApiProbe(api),
    );
  }
}
