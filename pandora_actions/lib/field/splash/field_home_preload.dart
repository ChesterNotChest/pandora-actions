import '../../core/time/business_time.dart';
import '../api/field_data_sources.dart';
import '../features/calendar/calendar_date_math.dart';
import '../features/home/home_models.dart';
import '../features/home/home_repository.dart';
import '../features/daily_plans/daily_plan_models.dart';
import '../features/daily_plans/daily_plans_repository.dart';
import '../features/notifications/notification_repository.dart';

/// 仅当前校验成功的启动会话使用。首页首次读取领取相同Future，后续刷新直达原仓库。
/// 不缓存通知列表、不标读、不持久化；退出或切换会话时随数据源销毁。
class FieldHomePreload {
  FieldHomePreload(
    FieldDataSources original,
    BusinessTime time, {
    DateTime Function()? now,
  }) {
    final home = _Home(original.homeRepository);
    final daily = _Daily(
      original.dailyPlansRepository,
      time,
      now ?? DateTime.now,
    );
    final notifications = original.notificationRepository;
    _notifications = notifications == null
        ? null
        : _Notifications(notifications);
    sources = FieldDataSources(
      homeRepository: home,
      dailyPlansRepository: daily,
      notificationRepository: _notifications,
      customerRepository: original.customerRepository,
      calendarRepository: original.calendarRepository,
      taskOverviewRepository: original.taskOverviewRepository,
      holidayCalendarStore: original.holidayCalendarStore,
      personCalendarRepository: original.personCalendarRepository,
      journalRepository: original.journalRepository,
      personJournalMonthRepository: original.personJournalMonthRepository,
      personCalendarOverviewRepository:
          original.personCalendarOverviewRepository,
      personalTopTasksRepository: original.personalTopTasksRepository,
      taskDetailRepository: original.taskDetailRepository,
      assigneeDirectory: original.assigneeDirectory,
      aiRepository: original.aiRepository,
      profileRepository: original.profileRepository,
      avatarRepository: original.avatarRepository,
      annotationRepository: original.annotationRepository,
      peopleLookupRepository: original.peopleLookupRepository,
      pendingReviewProbe: original.pendingReviewProbe,
    );
  }
  late final FieldDataSources sources;
  _Notifications? _notifications;
  void dispose() => _notifications?.dispose();
}

/// 提前为错误安装处理器，页面领取时仍获得原失败，保留原区域的重试行为。
Future<T> _start<T>(Future<T> Function() read) {
  final future = Future<T>.sync(read);
  future.then<void>((_) {}, onError: (Object _, StackTrace _) {});
  return future;
}

class _Home implements FieldHomeRepository {
  _Home(this.original) {
    _goals = _start(original.loadCompanyGoals);
    _tasks = _start(original.loadCompanyTopTasks);
  }
  final FieldHomeRepository original;
  Future<List<HomeGoalSummary>>? _goals;
  Future<List<HomeTaskSummary>>? _tasks;
  @override
  Future<List<HomeGoalSummary>> loadCompanyGoals() {
    final value = _goals;
    _goals = null;
    return value ?? original.loadCompanyGoals();
  }

  @override
  Future<List<HomeTaskSummary>> loadCompanyTopTasks() {
    final value = _tasks;
    _tasks = null;
    return value ?? original.loadCompanyTopTasks();
  }
}

class _Daily implements DailyPlansRepository {
  _Daily(this.original, BusinessTime time, DateTime Function() now) {
    final day = time.today(now);
    final DateTime month = DateTime.utc(day.year, day.month);
    final DateTime firstVisibleMonth = CalendarDateMath.startOfMonth(
      CalendarDateMath.startOfWeek(month),
    );
    final DateTime firstActiveMonth = CalendarDateMath.addMonths(
      firstVisibleMonth,
      -1,
    );
    final DateTime lastActiveMonth = CalendarDateMath.addMonths(month, 1);
    for (
      DateTime cursor = firstActiveMonth;
      !cursor.isAfter(lastActiveMonth);
      cursor = CalendarDateMath.addMonths(cursor, 1)
    ) {
      final range = DailyPlanTimes.monthRange(time, cursor);
      _plans[range] = _start(
        () => original.readRange(start: range.start, end: range.end),
      );
    }
  }
  final DailyPlansRepository original;
  final Map<({DateTime start, DateTime end}), Future<List<DailyPlan>>> _plans =
      {};
  @override
  Future<List<DailyPlan>> readRange({
    required DateTime start,
    required DateTime end,
  }) {
    return _plans.remove((start: start, end: end)) ??
        original.readRange(start: start, end: end);
  }

  @override
  Future<DailyPlan> create({
    required String content,
    required DateTime startInstant,
    DateTime? endInstant,
  }) {
    _plans.clear();
    return original.create(
      content: content,
      startInstant: startInstant,
      endInstant: endInstant,
    );
  }

  @override
  Future<DailyPlan> update(
    int id, {
    String? content,
    DateTime? startInstant,
    DateTime? endInstant,
  }) {
    _plans.clear();
    return original.update(
      id,
      content: content,
      startInstant: startInstant,
      endInstant: endInstant,
    );
  }

  @override
  Future<void> delete(int id) {
    _plans.clear();
    return original.delete(id);
  }
}

class _Notifications extends NotificationRepository {
  _Notifications(this.original) {
    _unread = _start(original.unreadCount);
    original.addListener(_changed);
  }
  final NotificationRepository original;
  Future<int>? _unread;
  void _changed() {
    _unread = null;
    notifyListeners();
  }

  @override
  Future<int> unreadCount() {
    final value = _unread;
    _unread = null;
    return value ?? original.unreadCount();
  }

  @override
  Future<NotificationPageData> page(
    int page, {
    NotificationInboxFilter filter = NotificationInboxFilter.all,
    NotificationCategory category = NotificationCategory.all,
  }) => original.page(page, filter: filter, category: category);
  @override
  Future<NotificationItem> detail(int id) => original.detail(id);
  @override
  Future<void> markRead(int id) {
    _unread = null;
    return original.markRead(id);
  }

  @override
  Future<void> markUnread(int id) {
    _unread = null;
    return original.markUnread(id);
  }

  @override
  Future<void> delete(int id) {
    _unread = null;
    return original.delete(id);
  }

  @override
  void dispose() {
    original.removeListener(_changed);
    super.dispose();
  }
}
