import 'package:pandora_actions/core/people_lookup/people_lookup_repository.dart';
import 'package:flutter/widgets.dart';
import 'package:pandora_actions/core/auth/auth.dart';
import 'package:pandora_actions/core/time/business_time.dart';
import 'package:pandora_actions/field/api/field_data_sources.dart';
import 'package:pandora_actions/field/features/ai/ai_analysis_repository.dart';
import 'package:pandora_actions/field/features/calendar/calendar_repository.dart';
import 'package:pandora_actions/field/features/daily_plans/daily_plans_repository.dart';
import 'package:pandora_actions/field/features/holiday/holiday_store.dart';
import 'package:pandora_actions/field/features/home/home_repository.dart';
import 'package:pandora_actions/field/features/home/pending_review_probe.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_repository.dart';
import 'package:pandora_actions/field/features/person_calendar/person_calendar_overview.dart';
import 'package:pandora_actions/field/features/personal_top_tasks/personal_top_tasks_repository.dart';
import 'package:pandora_actions/field/features/profile/profile_repository.dart';
import 'package:pandora_actions/field/features/task_detail/task_detail_repository.dart';
import 'package:pandora_actions/core/avatar/avatar_repository.dart';
import 'package:pandora_actions/field/navigation/auth_session_profile_port.dart';

/// 路由交给页面的依赖包。
///
/// 类型全部来自 `core/auth`（`frontend--client-entrypoints` 的公共契约）：
/// 本规格**不自造**鉴权类型、不自造 DTO、不猜端点。字段可空仅用于
/// 「独立 widget 测试里没有 RuntimeScope」这一种情形；生产路径上
/// `FieldApp` 一定用真实 [RuntimeScope] 的会话填充它。
class FieldPageDependencies {
  const FieldPageDependencies({
    this.sessionController,
    this.authRepository,
    this.session,
    this.profileSession,
    this.dataSources,
    this.businessTime,
    this.avatarRepositoryOverride,
  });

  /// 本入口的会话控制器（登录、退出、失效处理的唯一入口）。
  final AuthSessionController? sessionController;

  /// 鉴权端口；未连接时是 `UnavailableAuthRepository`（登录会如实失败）。
  final AuthRepository? authRepository;

  /// 当前会话快照；未登录时为 `null`（**不是**「已登录的空会话」）。
  final AuthSession? session;

  /// 「我的」页需要的会话端口（服务端撤销 + 清本机凭据）。
  final ProfileSessionPort? profileSession;

  /// 当前会话的真实后端适配器；独立 widget 测试没有运行时，保持 null。
  final FieldDataSources? dataSources;

  /// 本次构建的业务时区；独立 widget 测试没有运行时为 null（页面回退到
  /// 编译期 `PANDORA_TIME_ZONE`）。
  final BusinessTime? businessTime;

  /// 独立 widget 测试可显式注入的头像端口；生产仍优先真实数据源。
  final AvatarRepository? avatarRepositoryOverride;

  FieldHomeRepository? get homeRepository => dataSources?.homeRepository;

  /// 首页待审核入口的轻量资格探针。
  ///
  /// 未连接真实数据源时返回显式失败端口；它仍会走“失败但禁用”的呈现，
  /// 不会被当成 0 条待审核。
  PendingReviewProbe get pendingReviewProbe =>
      dataSources?.pendingReviewProbe ?? const UnavailablePendingReviewProbe();

  FieldCalendarRepository? get calendarRepository =>
      dataSources?.calendarRepository;

  /// 首页每日事项端口；未接真实数据源时使用显式失败实现。
  DailyPlansRepository get dailyPlansRepository =>
      dataSources?.dailyPlansRepository ??
      const UnavailableDailyPlansRepository();

  /// 四处月历共享的公共节假日缓存；未接真实数据源时为 null（不显示标记）。
  HolidayCalendarStore? get holidayCalendarStore =>
      dataSources?.holidayCalendarStore;

  /// 目标员工的只读任务读取（必须由调用方传入人员 id）。
  FieldCalendarRepository? personCalendarRepository(String personId) =>
      dataSources?.personCalendarRepository?.call(personId);

  JournalRepository? get journalRepository => dataSources?.journalRepository;

  /// 目标员工日志月历读取；未连接真实适配器时为 null。
  JournalMonthForPersonRepository? get personJournalMonthRepository =>
      dataSources?.personJournalMonthRepository;

  /// 目标员工月概览读取；未连接真实适配器时为 null。
  PersonCalendarOverviewRepository? get personCalendarOverviewRepository =>
      dataSources?.personCalendarOverviewRepository;

  PersonalTopTasksRepository? get personalTopTasksRepository =>
      dataSources?.personalTopTasksRepository;

  TaskDetailRepository? get taskDetailRepository =>
      dataSources?.taskDetailRepository;

  PeopleLookupRepository? get assigneeDirectory =>
      dataSources?.assigneeDirectory;

  AiAnalysisRepository? get aiRepository => dataSources?.aiRepository;

  ProfileRepository? get profileRepository => dataSources?.profileRepository;

  /// 统一认证头像端口；未连接真实数据源时为 null（组件回退文字）。
  AvatarRepository? get avatarRepository =>
      dataSources?.avatarRepository ?? avatarRepositoryOverride;

  /// 由运行时会话控制器与鉴权端口组装。
  ///
  /// [authRepository] 省略时取 [AuthSessionController.repository]
  /// （控制器持有的就是本入口的鉴权端口，二者必须同端）。
  static FieldPageDependencies fromRuntime({
    required AuthSessionController sessionController,
    AuthRepository? authRepository,
    FieldDataSources? dataSources,
    BusinessTime? businessTime,
  }) => FieldPageDependencies(
    sessionController: sessionController,
    authRepository: authRepository ?? sessionController.repository,
    session: sessionController.state.session,
    profileSession: AuthSessionProfilePort(sessionController),
    dataSources: dataSources,
    businessTime: businessTime,
  );

  /// 什么都没有的默认值：仅用于独立 widget 测试。
  ///
  /// 它**不代表已登录**：[session] 为 `null`，需要登录态的页面必须如实报告不可用。
  static const FieldPageDependencies none = FieldPageDependencies();

  /// 当前会话用户；未登录时为 `null`。
  SessionUser? get user => session?.user;

  /// 是否持有会话快照。页面不得把它当作服务端授权结论。
  bool get isSignedIn => session != null;

  /// 读取当前依赖包；没有 scope 时返回 [none]，不抛异常。
  static FieldPageDependencies of(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<FieldPageDependenciesScope>()
          ?.dependencies ??
      none;
}

/// [FieldPageDependencies] 的继承载体，由 `FieldApp` 放在路由之上。
class FieldPageDependenciesScope extends InheritedWidget {
  const FieldPageDependenciesScope({
    super.key,
    required this.dependencies,
    required super.child,
  });

  final FieldPageDependencies dependencies;

  @override
  bool updateShouldNotify(FieldPageDependenciesScope oldWidget) =>
      oldWidget.dependencies != dependencies;
}

/// 页面读取当前员工端会话的便捷入口。
///
/// 与 `FieldPageActions` 同样的取用方式：没有 scope 时返回 `null` / [none]，
/// 不抛异常，页面据此如实报告会话不可用，而不是假装已登录。
class FieldSessionScope {
  const FieldSessionScope._();

  static FieldPageDependencies of(BuildContext context) =>
      FieldPageDependencies.of(context);

  static AuthSessionController? controllerOf(BuildContext context) =>
      FieldPageDependencies.of(context).sessionController;

  static SessionUser? userOf(BuildContext context) =>
      FieldPageDependencies.of(context).user;
}
