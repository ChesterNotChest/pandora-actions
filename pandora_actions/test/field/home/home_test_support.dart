import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/auth/auth.dart';
import 'package:pandora_actions/core/runtime/client_endpoint.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/task_status.dart';
import 'package:pandora_actions/field/features/daily_plans/daily_plan_models.dart';
import 'package:pandora_actions/field/features/holiday/holiday_store.dart';
import 'package:pandora_actions/field/features/home/home_models.dart';
import 'package:pandora_actions/field/features/home/home_repository.dart';
import 'package:pandora_actions/field/features/notifications/notification_repository.dart';
import 'package:pandora_actions/field/navigation/field_page_actions.dart';
import 'package:pandora_actions/field/navigation/field_page_dependencies.dart';
import 'package:pandora_actions/field/pages/field_home_page.dart';
import 'package:pandora_actions/core/avatar/avatar_repository.dart';

import '../daily_plans/support.dart';

const Key homeAuditBoundaryKey = Key('field-home-audit-boundary');
const Key homeRootBoundaryKey = Key('field-home-root-boundary');
const Size homeStandardSize = Size(390, 844);

class TestHomeRepository implements FieldHomeRepository {
  List<HomeGoalSummary> goals = const <HomeGoalSummary>[];
  List<HomeTaskSummary> companyTasks = const <HomeTaskSummary>[];
  Object? goalsError;
  Object? companyTasksError;
  Completer<List<HomeGoalSummary>>? goalsGate;
  Completer<List<HomeTaskSummary>>? companyTasksGate;
  int goalsCalls = 0;
  int companyTaskCalls = 0;

  Future<List<T>> _answer<T>(
    List<T> data,
    Object? error,
    Completer<List<T>>? gate,
  ) {
    if (gate != null) return gate.future;
    if (error != null) return Future<List<T>>.error(error);
    return Future<List<T>>.value(data);
  }

  @override
  Future<List<HomeGoalSummary>> loadCompanyGoals() {
    goalsCalls++;
    return _answer<HomeGoalSummary>(goals, goalsError, goalsGate);
  }

  @override
  Future<List<HomeTaskSummary>> loadCompanyTopTasks() {
    companyTaskCalls++;
    return _answer<HomeTaskSummary>(
      companyTasks,
      companyTasksError,
      companyTasksGate,
    );
  }
}

class TestHomeClock extends FieldHomeClock {
  const TestHomeClock(this.fixed);

  final DateTime fixed;

  @override
  DateTime now() => fixed;
}

HomeGoalSummary testGoal(String id) => HomeGoalSummary(id: id, text: '目标 $id');

SessionUser testUser({
  String id = 'user-a',
  String name = '张伟',
  String username = 'zhangwei',
}) => SessionUser(id: id, username: username, displayName: name);

AuthSession testAuthSession(SessionUser user) => AuthSession(
  endpoint: ClientEndpoint.field,
  token: 'test-token',
  user: user,
  issuedAt: DateTime.utc(2026, 11, 5),
);

HomeTaskSummary testTask(
  String id, {
  TaskStatus status = TaskStatus.ongoing,
  DateTime? dueAt,
}) => HomeTaskSummary(
  id: id,
  title: '任务 $id',
  status: status,
  dueAt: dueAt ?? DateTime.utc(2026, 11, 8),
);

TestHomeRepository readyHomeRepository() => TestHomeRepository()
  ..goals = <HomeGoalSummary>[testGoal('g1')]
  ..companyTasks = <HomeTaskSummary>[
    testTask('t1', dueAt: DateTime(2026, 11, 8)),
  ];

TestHomeRepository failedHomeRepository() => TestHomeRepository()
  ..goalsError = const FieldHomeFailure(HomeFailureKind.unknown, '目标读取失败，请重试。')
  ..companyTasksError = const FieldHomeFailure(
    HomeFailureKind.unknown,
    '事项读取失败，请重试。',
  );

class FixedNotificationRepository extends NotificationRepository {
  FixedNotificationRepository(this.count);

  int count;

  @override
  Future<int> unreadCount() async => count;

  @override
  Future<NotificationPageData> page(
    int page, {
    NotificationInboxFilter filter = NotificationInboxFilter.all,
    NotificationCategory category = NotificationCategory.all,
    bool conditional = false,
  }) async => const NotificationPageData(<NotificationItem>[], true);

  @override
  Future<NotificationItem> detail(int id) async => throw UnimplementedError();

  @override
  Future<void> markRead(int id) async {}

  @override
  Future<void> markUnread(int id) async {}

  @override
  Future<void> delete(int id) async {}
}

bool _homeFontLoaded = false;

/// 加载产物内嵌中文字体，确保截图与真实布局使用同一字宽。
Future<void> loadHomeTestFont() async {
  if (_homeFontLoaded) return;
  final FontLoader loader = FontLoader(AppTheme.fontFamily);
  loader.addFont(rootBundle.load('assets/fonts/NotoSansSC-VF.ttf'));
  await loader.load();
  _homeFontLoaded = true;
}

Future<void> pumpHome(
  WidgetTester tester, {
  TestHomeRepository? repository,
  FakeDailyPlansRepository? dailyRepository,
  Size viewport = homeStandardSize,
  Brightness brightness = Brightness.light,
  double textScale = 1.0,
  NotificationRepository? notificationRepository,
  String sessionKey = 'user-a',
  bool withDownloads = false,
  SessionUser? user,
  AvatarRepository? avatarRepository,
  HolidayCalendarStore? holidayCalendarStore,
  FieldPageDependencies? dependencies,
  FieldHomeClock? clock,
  EdgeInsets padding = EdgeInsets.zero,
  VoidCallback? onOpenProfile,
  FieldPageActions? actions,
}) async {
  await loadHomeTestFont();
  tester.view.physicalSize = viewport;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final DateTime now = DateTime.utc(2026, 11, 5, 2);
  final FakeDailyPlansRepository daily =
      dailyRepository ??
      FakeDailyPlansRepository(
        plans: <DailyPlan>[
          testPlan(1, DateTime.utc(2026, 11, 5, 9), content: '上午整理计划'),
          testPlan(2, DateTime.utc(2026, 11, 5, 10), content: '下午复盘'),
        ],
      );
  final FieldPageDependencies deps =
      dependencies ??
      FieldPageDependencies(
        session: user == null ? null : testAuthSession(user),
        avatarRepositoryOverride: avatarRepository,
        businessTime: testBusinessTime,
      );
  final Widget page = FieldHomePage(
    onOpenProfile: onOpenProfile,
    repository: repository ?? readyHomeRepository(),
    dailyPlansRepository: daily,
    clock: clock ?? TestHomeClock(now),
    businessTime: testBusinessTime,
    sessionKey: sessionKey,
    notificationRepository:
        notificationRepository ?? FixedNotificationRepository(0),
    holidayCalendarStore: holidayCalendarStore,
  );
  await tester.pumpWidget(
    RepaintBoundary(
      key: homeRootBoundaryKey,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: brightness == Brightness.dark
            ? AppTheme.dark()
            : AppTheme.fieldLight(),
        darkTheme: AppTheme.dark(),
        themeMode: brightness == Brightness.dark
            ? ThemeMode.dark
            : ThemeMode.light,
        builder: (BuildContext context, Widget? child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
            padding: padding,
            viewPadding: padding,
          ),
          child: child ?? const SizedBox.shrink(),
        ),
        home: RepaintBoundary(
          key: homeAuditBoundaryKey,
          child: FieldPageDependenciesScope(
            dependencies: deps,
            child: actions == null
                ? page
                : FieldPageActionsScope(actions: actions, child: page),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 20));
  if (withDownloads) {
    await tester.pump(const Duration(milliseconds: 500));
  }
}
