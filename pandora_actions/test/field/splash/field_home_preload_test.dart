import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/auth/auth.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/time/business_time.dart';
import 'package:pandora_actions/field/api/field_data_sources.dart';
import 'package:pandora_actions/field/features/daily_plans/daily_plan_models.dart';
import 'package:pandora_actions/field/features/home/home_models.dart';
import 'package:pandora_actions/field/field_app.dart';
import 'package:pandora_actions/field/splash/field_home_preload.dart';
import 'package:pandora_actions/field/splash/field_splash_screen.dart';
import 'package:pandora_actions/main_field.dart' as app;

import '../../core/auth/fakes.dart';
import '../people_entry_support.dart';
import '../home/home_test_support.dart';
import '../daily_plans/support.dart';

class _Notifications extends FixedNotificationRepository {
  _Notifications() : super(7);
  int calls = 0;
  @override
  Future<int> unreadCount() {
    calls++;
    return super.unreadCount();
  }
}

class _Fixture {
  final home = TestHomeRepository()..goals = [testGoal('startup')];
  final daily = FakeDailyPlansRepository();
  final notifications = _Notifications();
  late final sources = _sources();
  FieldDataSources _sources() {
    final base = FieldDataSources.fromApi(NoCallFieldApi());
    return FieldDataSources(
      homeRepository: home,
      dailyPlansRepository: daily,
      notificationRepository: notifications,
      calendarRepository: base.calendarRepository,
      journalRepository: base.journalRepository,
      personalTopTasksRepository: base.personalTopTasksRepository,
      taskDetailRepository: base.taskDetailRepository,
      assigneeDirectory: base.assigneeDirectory,
      aiRepository: base.aiRepository,
      profileRepository: base.profileRepository,
    );
  }

  void expectCalls(int count) {
    expect(home.goalsCalls, count);
    expect(home.companyTaskCalls, count);
    final month = DailyPlanTimes.monthRange(
      BusinessTime.defaults,
      DateTime.now(),
    );
    expect(
      daily.reads
          .where((r) => r.start == month.start && r.end == month.end)
          .length,
      count,
    );
    expect(notifications.calls, count);
  }
}

class _GatedAuth extends FakeAuthRepository {
  final confirmation = Completer<AuthSession>();
  @override
  Future<AuthSession> refreshSession(AuthSession session) {
    refreshCalls++;
    return confirmation.future;
  }
}

Future<void> _frames(WidgetTester tester, int count) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Set<({DateTime start, DateTime end})> _initialDailyRanges(
  BusinessTime time,
  DateTime day,
) {
  final int firstDelta =
      DateTime.utc(day.year, day.month).weekday == DateTime.monday ? -1 : -2;
  return {
    for (var delta = firstDelta; delta <= 1; delta++)
      DailyPlanTimes.monthRange(
        time,
        DateTime.utc(day.year, day.month + delta),
      ),
  };
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const time = BusinessTime.defaults;
  final now = DateTime.now().toUtc();
  final day = time.dateOfInstant(now);
  final range = DailyPlanTimes.monthRange(time, day);
  final initialDailyRanges = _initialDailyRanges(time, day);
  test('开屏并行启动首屏四项，首页首次读取复用，刷新重新请求', () async {
    final f = _Fixture();
    final warm = FieldHomePreload(f.sources, time, now: () => now);
    addTearDown(warm.dispose);
    f.expectCalls(1);
    expect(f.daily.reads.toSet(), initialDailyRanges);
    final s = warm.sources;
    expect(await s.homeRepository.loadCompanyGoals(), f.home.goals);
    await s.homeRepository.loadCompanyTopTasks();
    await s.dailyPlansRepository.readRange(start: range.start, end: range.end);
    expect(await s.notificationRepository!.unreadCount(), 7);
    f.expectCalls(1);
    await s.homeRepository.loadCompanyGoals();
    await s.homeRepository.loadCompanyTopTasks();
    await s.dailyPlansRepository.readRange(start: range.start, end: range.end);
    await s.notificationRepository!.unreadCount();
    f.expectCalls(2);
  });
  test('首屏请求未完成时复用同一在途结果', () async {
    final f = _Fixture();
    final gate = Completer<List<HomeGoalSummary>>();
    f.home.goalsGate = gate;
    final warm = FieldHomePreload(f.sources, time, now: () => now);
    addTearDown(warm.dispose);
    final result = warm.sources.homeRepository.loadCompanyGoals();
    expect(f.home.goalsCalls, 1);
    gate.complete([testGoal('delayed')]);
    expect((await result).single.text, '目标 delayed');
  });
  test('预加载失败留给首页区域，重试走真实仓库', () async {
    final f = _Fixture();
    f.home.goalsError = StateError('offline');
    final warm = FieldHomePreload(f.sources, time, now: () => now);
    addTearDown(warm.dispose);
    await expectLater(
      warm.sources.homeRepository.loadCompanyGoals(),
      throwsStateError,
    );
    f.home.goalsError = null;
    await warm.sources.homeRepository.loadCompanyGoals();
    expect(f.home.goalsCalls, 2);
    expect(await warm.sources.notificationRepository!.unreadCount(), 7);
  });
  test('每日事项写入与通知变动使未领取的首屏快照失效', () async {
    final f = _Fixture();
    final warm = FieldHomePreload(f.sources, time, now: () => now);
    addTearDown(warm.dispose);
    await warm.sources.dailyPlansRepository.create(
      content: '新事项',
      startInstant: now,
    );
    expect(
      (await warm.sources.dailyPlansRepository.readRange(
        start: range.start,
        end: range.end,
      )).single.content,
      '新事项',
    );
    expect(f.daily.reads.length, initialDailyRanges.length + 1);
    f.notifications.count = 3;
    f.notifications.notifyListeners();
    expect(await warm.sources.notificationRepository!.unreadCount(), 3);
    expect(f.notifications.calls, 2);
  });
  test('跨月进入首页按新月份读取', () async {
    final f = _Fixture();
    final warm = FieldHomePreload(f.sources, time, now: () => now);
    addTearDown(warm.dispose);
    final next = DailyPlanTimes.monthRange(
      time,
      DateTime.utc(now.year, now.month + 2),
    );
    await warm.sources.dailyPlansRepository.readRange(
      start: next.start,
      end: next.end,
    );
    expect(f.daily.reads.last.start, next.start);
    expect(f.daily.reads.length, initialDailyRanges.length + 1);
  });
  test('每日事项预加载覆盖首周跨上月时的前邻月，周一开局不额外预取', () async {
    final cross = DateTime.utc(2026, 11, 5, 2);
    final crossFixture = _Fixture();
    final crossWarm = FieldHomePreload(
      crossFixture.sources,
      time,
      now: () => cross,
    );
    addTearDown(crossWarm.dispose);
    expect(crossFixture.daily.reads.toSet(), {
      for (final month in [9, 10, 11, 12])
        DailyPlanTimes.monthRange(time, DateTime.utc(2026, month)),
    });
    final monday = DateTime.utc(2026, 6, 1, 2);
    final mondayFixture = _Fixture();
    final mondayWarm = FieldHomePreload(
      mondayFixture.sources,
      time,
      now: () => monday,
    );
    addTearDown(mondayWarm.dispose);
    expect(mondayFixture.daily.reads.toSet(), {
      for (final month in [5, 6, 7])
        DailyPlanTimes.monthRange(time, DateTime.utc(2026, month)),
    });
  });
  testWidgets('首页进入后不补发未预载的每日事项月份请求', (tester) async {
    final auth = _GatedAuth();
    final initial = fakeSession();
    final f = _Fixture();
    final runtime = await app.startFieldRuntime(
      repositoryFactory: (_) => auth,
      sessionStore: FailingSessionStore(initial: initial),
    );
    addTearDown(runtime.dispose);
    await tester.pumpWidget(
      app.fieldAppRoot(runtime, dataSourcesFactory: (_) => f.sources),
    );
    await _frames(tester, 1);
    auth.confirmation.complete(initial);
    await _frames(tester, 34);
    await tester.pumpAndSettle();
    expect(find.byType(FieldApp), findsOneWidget);
    expect(f.daily.reads.toSet(), initialDailyRanges);
    expect(f.daily.reads.length, initialDailyRanges.length);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  const channel = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');
  setUp(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) async => null),
  );
  tearDown(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null),
  );
  testWidgets('服务端确认之前不读业务，确认后开屏内预加载，进入首页不重复请求', (tester) async {
    final auth = _GatedAuth();
    final initial = fakeSession();
    final f = _Fixture();
    final runtime = await app.startFieldRuntime(
      repositoryFactory: (_) => auth,
      sessionStore: FailingSessionStore(initial: initial),
    );
    addTearDown(runtime.dispose);
    await tester.pumpWidget(
      app.fieldAppRoot(runtime, dataSourcesFactory: (_) => f.sources),
    );
    await _frames(tester, 5);
    expect(find.byType(FieldSplashScreen), findsOneWidget);
    f.expectCalls(0);
    auth.confirmation.complete(initial);
    await _frames(tester, 5);
    f.expectCalls(1);
    expect(find.byType(FieldApp), findsNothing);
    await _frames(tester, 15);
    expect(find.byType(FieldApp), findsNothing);
    await _frames(tester, 10);
    await tester.pumpAndSettle();
    expect(find.byType(FieldApp), findsOneWidget);
    expect(find.text('目标 startup'), findsOneWidget);
    f.expectCalls(1);
    expect(auth.refreshCalls, 1);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('未登录只展示开屏，不创建业务数据源', (tester) async {
    final auth = FakeAuthRepository();
    final f = _Fixture();
    var created = 0;
    final runtime = await app.startFieldRuntime(
      repositoryFactory: (_) => auth,
      sessionStore: FailingSessionStore(),
    );
    addTearDown(runtime.dispose);
    await tester.pumpWidget(
      app.fieldAppRoot(
        runtime,
        dataSourcesFactory: (_) {
          created++;
          return f.sources;
        },
      ),
    );
    await _frames(tester, 35);
    await tester.pumpAndSettle();
    expect(created, 0);
    f.expectCalls(0);
    expect(auth.refreshCalls, 0);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  for (final rejected in [false, true]) {
    testWidgets('会话校验未通过不预加载 rejected=$rejected', (tester) async {
      final auth = _GatedAuth();
      final f = _Fixture();
      final runtime = await app.startFieldRuntime(
        repositoryFactory: (_) => auth,
        sessionStore: FailingSessionStore(initial: fakeSession()),
      );
      addTearDown(runtime.dispose);
      await tester.pumpWidget(
        app.fieldAppRoot(runtime, dataSourcesFactory: (_) => f.sources),
      );
      await _frames(tester, 1);
      auth.confirmation.completeError(
        rejected ? AppFailure.unauthorized() : StateError('offline'),
      );
      await _frames(tester, 24);
      f.expectCalls(0);
      expect(find.byType(FieldSplashScreen), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await _frames(tester, 10);
    });
  }
  testWidgets('开屏期间换账号丢弃原账号预加载', (tester) async {
    final auth = _GatedAuth();
    final initial = fakeSession();
    final a = _Fixture();
    final b = _Fixture()..home.goals = [testGoal('B')];
    final runtime = await app.startFieldRuntime(
      repositoryFactory: (_) => auth,
      sessionStore: FailingSessionStore(initial: initial),
    );
    addTearDown(runtime.dispose);
    await tester.pumpWidget(
      app.fieldAppRoot(
        runtime,
        dataSourcesFactory: (r) =>
            r.session.user?.id == 'B' ? b.sources : a.sources,
      ),
    );
    await _frames(tester, 1);
    auth.confirmation.complete(initial);
    await _frames(tester, 4);
    a.expectCalls(1);
    await runtime.session.logout();
    auth.session = fakeSession(
      token: 'token-B',
      user: fakeUser(id: 'B'),
    );
    await runtime.session.login(username: 'B', password: 'password');
    await _frames(tester, 30);
    await tester.pumpAndSettle();
    expect(find.text('目标 B'), findsOneWidget);
    expect(find.text('目标 startup'), findsNothing);
    b.expectCalls(1);
    a.expectCalls(1);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  for (final stalled in [false, true]) {
    testWidgets('首屏读取失败或迟迟未返回均不延长开屏 stalled=$stalled', (tester) async {
      final auth = _GatedAuth();
      final initial = fakeSession();
      final f = _Fixture();
      final gate = Completer<List<HomeGoalSummary>>();
      if (stalled) {
        f.home.goalsGate = gate;
      } else {
        f.home.goalsError = StateError('offline');
      }
      final runtime = await app.startFieldRuntime(
        repositoryFactory: (_) => auth,
        sessionStore: FailingSessionStore(initial: initial),
      );
      addTearDown(runtime.dispose);
      await tester.pumpWidget(
        app.fieldAppRoot(runtime, dataSourcesFactory: (_) => f.sources),
      );
      await _frames(tester, 1);
      auth.confirmation.complete(initial);
      await _frames(tester, 34);
      expect(find.byType(FieldApp), findsOneWidget);
      expect(find.byType(FieldSplashScreen), findsNothing);
      expect(f.home.goalsCalls, 1);
      expect(f.notifications.calls, 1);
      await tester.pumpWidget(const SizedBox.shrink());
      gate.complete([testGoal('late')]);
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets('校验返回前换账号，旧校验不能触发任何预加载', (tester) async {
    final auth = _GatedAuth();
    final initial = fakeSession();
    final f = _Fixture();
    final runtime = await app.startFieldRuntime(
      repositoryFactory: (_) => auth,
      sessionStore: FailingSessionStore(initial: initial),
    );
    addTearDown(runtime.dispose);
    var created = 0;
    await tester.pumpWidget(
      app.fieldAppRoot(
        runtime,
        dataSourcesFactory: (_) {
          created++;
          return f.sources;
        },
      ),
    );
    await _frames(tester, 1);
    auth.session = fakeSession(
      token: 'token-B',
      user: fakeUser(id: 'B'),
    );
    await runtime.session.login(username: 'B', password: 'password');
    auth.confirmation.complete(initial);
    await _frames(tester, 20);
    expect(created, 0);
    f.expectCalls(0);
    await tester.pumpWidget(const SizedBox.shrink());
    await _frames(tester, 15);
  });
}
