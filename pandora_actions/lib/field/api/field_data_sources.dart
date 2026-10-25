import 'package:pandora_actions/core/time/business_time.dart';
import 'package:pandora_actions/shared/people_lookup/people_lookup_repository.dart';
import 'package:pandora_actions/shared/people_lookup/people_lookup_api_repository.dart';

import '../features/ai/ai_analysis_repository.dart';
import '../features/ai/api/ai_analysis_api_repository.dart';
import '../features/calendar/api/calendar_api_repository.dart';
import '../features/calendar/calendar_repository.dart';
import '../features/home/api/home_api_repository.dart';
import '../features/home/api/pending_review_api_probe.dart';
import '../features/home/home_models.dart';
import '../features/home/home_repository.dart';
import '../features/home/pending_review_probe.dart';
import '../features/journal/api/journal_api_repository.dart';
import '../features/journal/domain/journal_repository.dart';
import '../features/personal_top_tasks/api/personal_top_tasks_api_repository.dart';
import '../features/personal_top_tasks/personal_top_tasks_repository.dart';
import '../features/profile/api/profile_api_repository.dart';
import '../features/profile/profile_repository.dart';
import '../features/task_detail/api/task_detail_api_repository.dart';
import '../features/task_detail/task_detail_repository.dart';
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
    required this.calendarRepository,
    required this.journalRepository,
    required this.personalTopTasksRepository,
    required this.taskDetailRepository,
    required this.assigneeDirectory,
    required this.aiRepository,
    required this.profileRepository,
    this.annotationRepository,
    this.peopleLookupRepository,
    this.pendingReviewProbe = const UnavailablePendingReviewProbe(),
  });

  final TaskOverviewRepository? taskOverviewRepository;
  final FieldHomeRepository homeRepository;
  final FieldCalendarRepository calendarRepository;
  final JournalRepository journalRepository;
  final PersonalTopTasksRepository personalTopTasksRepository;
  final TaskDetailRepository taskDetailRepository;
  final TaskAssigneeDirectory assigneeDirectory;
  final AiAnalysisRepository aiRepository;
  final ProfileRepository profileRepository;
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
    return FieldDataSources(
      taskOverviewRepository: TaskOverviewApiRepository(api, businessTime),
      homeRepository: HomeApiRepository(
        api,
        clock: FieldHomeClock.withTime(businessTime),
      ),
      calendarRepository: CalendarApiRepository(api, time: businessTime),
      journalRepository: JournalApiRepository(
        api,
        clock: now,
        time: businessTime,
      ),
      personalTopTasksRepository: PersonalTopTasksApiRepository(api),
      taskDetailRepository: taskDetail,
      assigneeDirectory: taskDetail,
      aiRepository: AiAnalysisApiRepository(api, time: businessTime),
      profileRepository: ProfileApiRepository(api),
      annotationRepository: AnnotationApiRepository(api),
      peopleLookupRepository: PeopleLookupApiRepository(
        api.invoke,
        currentUserId: () => api.currentUserId,
      ),
      pendingReviewProbe: PendingReviewApiProbe(api),
    );
  }
}
