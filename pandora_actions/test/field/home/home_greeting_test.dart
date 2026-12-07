import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/auth/auth.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/page_header.dart';
import 'package:pandora_actions/field/features/home/home_greeting_header.dart';
import 'package:pandora_actions/field/features/home/home_grid.dart';
import 'package:pandora_actions/field/features/home/home_models.dart';
import 'package:pandora_actions/field/navigation/field_page_actions.dart';
import 'package:pandora_actions/field/navigation/field_page_dependencies.dart';
import 'package:pandora_actions/field/pages/field_home_page.dart';
import 'package:pandora_actions/field/features/notifications/notification_bell.dart';
import 'package:pandora_actions/core/avatar/avatar_repository.dart';
import 'package:pandora_actions/core/avatar/user_avatar.dart';

import '../../support/avatar_test_support.dart';
import '../daily_plans/support.dart';
import 'home_test_support.dart';

class _MutableClock extends FieldHomeClock {
  _MutableClock(this.current);

  DateTime current;

  @override
  DateTime now() => current;
}

class _GatedAvatarRepository implements AvatarRepository {
  final Map<String, Uint8List?> data = <String, Uint8List?>{};
  final Map<String, Completer<Uint8List?>> gates =
      <String, Completer<Uint8List?>>{};
  final ChangeNotifier _updates = ChangeNotifier();

  @override
  Listenable get updates => _updates;

  @override
  Future<Uint8List?> read(String userId, {bool refresh = false}) {
    final Completer<Uint8List?>? gate = gates[userId];
    if (gate != null) return gate.future;
    return Future<Uint8List?>.value(data[userId]);
  }

  @override
  Future<Uint8List> uploadOwn(Uint8List bytes) async => bytes;

  @override
  void put(String userId, Uint8List bytes) {
    data[userId] = bytes;
    _updates.notifyListeners();
  }

  @override
  void invalidate(String userId) {
    data.remove(userId);
    gates.remove(userId);
    _updates.notifyListeners();
  }
}

class _SessionHost extends StatefulWidget {
  const _SessionHost({
    super.key,
    required this.avatarRepository,
    required this.first,
    required this.second,
  });

  final AvatarRepository avatarRepository;
  final SessionUser first;
  final SessionUser second;

  @override
  State<_SessionHost> createState() => _SessionHostState();
}

class _SessionHostState extends State<_SessionHost> {
  late SessionUser _user;
  final FieldHomeClock _clock = TestHomeClock(DateTime.utc(2026, 11, 5, 2));

  @override
  void initState() {
    super.initState();
    _user = widget.first;
  }

  void switchToSecond() => setState(() => _user = widget.second);

  @override
  Widget build(BuildContext context) {
    final FieldPageDependencies dependencies = FieldPageDependencies(
      session: testAuthSession(_user),
      avatarRepositoryOverride: widget.avatarRepository,
      businessTime: testBusinessTime,
    );
    return MaterialApp(
      theme: AppTheme.fieldLight(),
      home: FieldPageDependenciesScope(
        dependencies: dependencies,
        child: FieldHomePage(
          repository: readyHomeRepository(),
          dailyPlansRepository: FakeDailyPlansRepository(),
          clock: _clock,
          businessTime: testBusinessTime,
          sessionKey: _user.id,
          notificationRepository: FixedNotificationRepository(0),
        ),
      ),
    );
  }
}

DateTime _instantAt(int hour, int minute) =>
    testBusinessTime.toInstant(DateTime.utc(2026, 11, 5, hour, minute));

void main() {
  testWidgets('问候使用会话真实姓名、头像首字与本人 ID', (WidgetTester tester) async {
    final FakeAvatarRepository avatars = FakeAvatarRepository();
    await pumpHome(
      tester,
      user: testUser(name: '顾言'),
      avatarRepository: avatars,
      clock: _MutableClock(_instantAt(10, 0)),
      withDownloads: true,
    );

    expect(avatars.readIds, isNotEmpty);
    expect(avatars.readIds.first, startsWith('user-a:'));
    expect(find.text('顾言，早上好'), findsOneWidget);
    expect(find.text('顾'), findsOneWidget);
    expect(find.text('ID user-a'), findsOneWidget);
    final Rect id = tester.getRect(find.byKey(HomeGreetingHeader.idKey));
    expect(id.left, closeTo(16, .5));
    expect(id.top, closeTo(64, .5));
    final Rect avatar = tester.getRect(find.byType(UserAvatar));
    expect(avatar.center, const Offset(39, 39));
    expect(avatar.size, const Size(46, 46));
    final Finder name = find.byKey(HomeGreetingHeader.nameKey);
    expect(tester.getRect(name).left, closeTo(77, .5));
    final Text text = tester.widget<Text>(name);
    expect(text.style?.fontSize, 23);
    expect(text.style?.fontWeight, FontWeight.w600);
    expect(text.style?.fontFamily, AppTheme.fontFamily);
    final Finder baselineWidget = find
        .ancestor(of: name, matching: find.byType(Baseline))
        .first;
    expect(
      tester.getRect(baselineWidget).top +
          tester.widget<Baseline>(baselineWidget).baseline,
      closeTo(46, .5),
    );
  });

  testWidgets('本人上传新头像后首页问候立即刷新，无需重建页面', (WidgetTester tester) async {
    final FakeAvatarRepository avatars = FakeAvatarRepository();
    await pumpHome(
      tester,
      user: testUser(name: '顾言'),
      avatarRepository: avatars,
      clock: _MutableClock(_instantAt(10, 0)),
    );

    final Finder avatarImage = find.descendant(
      of: find.byType(UserAvatar),
      matching: find.byType(Image),
    );
    expect(avatarImage, findsNothing);
    expect(find.text('顾'), findsOneWidget);

    // 换头像发生在「我的」页：端口写入新字节并广播，首页保持挂载也要换图。
    avatars.put('user-a', testAvatarPng());
    await tester.pump();
    await tester.pump();

    expect(avatarImage, findsOneWidget);
    expect(find.text('顾'), findsNothing);
  });

  testWidgets('时段在 04-59-05-00-11-00-13-00-18-00 边界切换', (
    WidgetTester tester,
  ) async {
    const List<(int, int, String)> cases = <(int, int, String)>[
      (4, 59, '晚上好'),
      (5, 0, '早上好'),
      (10, 59, '早上好'),
      (11, 0, '中午好'),
      (12, 59, '中午好'),
      (13, 0, '下午好'),
      (17, 59, '下午好'),
      (18, 0, '晚上好'),
      (23, 59, '晚上好'),
    ];
    for (final (int hour, int minute, String expected) in cases) {
      await pumpHome(
        tester,
        user: testUser(name: '顾言'),
        avatarRepository: FakeAvatarRepository(),
        clock: _MutableClock(_instantAt(hour, minute)),
      );
      expect(
        find.text('顾言，$expected'),
        findsOneWidget,
        reason: '$hour:$minute',
      );
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets('跨时段边界与前台恢复更新且销毁取消定时器', (WidgetTester tester) async {
    final _MutableClock clock = _MutableClock(_instantAt(10, 59));
    await pumpHome(
      tester,
      user: testUser(name: '顾言'),
      avatarRepository: FakeAvatarRepository(),
      clock: clock,
    );
    expect(find.text('顾言，早上好'), findsOneWidget);

    clock.current = _instantAt(11, 0);
    await tester.pump(const Duration(minutes: 1));
    expect(find.text('顾言，中午好'), findsOneWidget);

    clock.current = _instantAt(13, 5);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(find.text('顾言，下午好'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(hours: 2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('安全区下问候与下拉刷新', (WidgetTester tester) async {
    final TestHomeRepository repository = readyHomeRepository();
    await pumpHome(
      tester,
      repository: repository,
      user: testUser(name: '顾言'),
      avatarRepository: FakeAvatarRepository(),
      padding: const EdgeInsets.only(top: 24),
      withDownloads: true,
    );
    expect(find.byType(PageHeader), findsNothing);
    final Rect greeting = tester.getRect(find.byType(HomeGreetingHeader));
    expect(greeting.top, closeTo(24, .5));
    expect(greeting.height, closeTo(84, .5));
    expect(tester.getRect(find.byType(HomeSummaryStrip)).top, closeTo(108, .5));
    final Rect entry = tester.getRect(
      find.byKey(HomeGreetingHeader.profileEntryKey),
    );
    expect(entry.bottom, lessThanOrEqualTo(108));
    final int goalsBefore = repository.goalsCalls;
    await tester.dragFrom(const Offset(200, 30), const Offset(0, 180));
    await tester.pumpAndSettle();
    expect(repository.goalsCalls, greaterThan(goalsBefore));
    expect(find.text('顾言，早上好'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });


  testWidgets('点击头像或本人 ID 进入我的，铃铛不触发', (WidgetTester tester) async {
    int opened = 0;
    int notifications = 0;
    int taskCreates = 0;
    final FieldPageActions actions = FieldPageActions(
      openTaskDetail: (_) {},
      openJournalDetail: (_) {},
      setJournalFace: (_) {},
      goToBranch: (_) {},
      openTaskCreate: () => taskCreates++,
      openNotifications: () async {
        notifications++;
      },
    );
    await pumpHome(
      tester,
      user: testUser(name: '顾言'),
      withDownloads: true,
      onOpenProfile: () => opened++,
      actions: actions,
    );

    final Finder entry = find.byKey(HomeGreetingHeader.profileEntryKey);
    expect(entry, findsOneWidget);
    final Finder avatar = find.byKey(
      const ValueKey<String>('home-greeting-avatar-user-a'),
    );
    await tester.tap(avatar);
    expect(opened, 1);
    expect(notifications, 0);
    expect(taskCreates, 0);

    await tester.tap(find.byKey(HomeGreetingHeader.idKey));
    expect(opened, 2);
    expect(notifications, 0);
    expect(taskCreates, 0);

    // 铃铛是独立的 48×48 trailing，不属于身份命中区。
    expect(tester.getRect(entry).width, closeTo(60, .5));
    final Finder bell = find.byType(NotificationBell);
    expect(bell, findsOneWidget);
    expect(tester.getRect(bell).size, const Size(48, 48));
    expect(
      tester.getRect(entry).right,
      lessThan(tester.getRect(bell).left),
    );
    await tester.tap(bell);
    await tester.pump();
    expect(opened, 2, reason: '点击铃铛不应触发资料入口');
    expect(notifications, 1, reason: '点击铃铛应触发通知入口');
    expect(taskCreates, 0);
  });

  testWidgets('无会话只显示你好且不渲染假头像', (WidgetTester tester) async {
    await pumpHome(tester, user: null, withDownloads: true);
    expect(find.text('你好'), findsOneWidget);
    expect(find.byType(UserAvatar), findsNothing);
    expect(find.byKey(HomeGreetingHeader.idKey), findsNothing);
    expect(find.byKey(HomeGreetingHeader.profileEntryKey), findsNothing);
    expect(find.textContaining('user-'), findsNothing);
    expect(find.textContaining('顾言'), findsNothing);
  });

  testWidgets('A到B头像pending不显示A图片或姓名', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await loadHomeTestFont();

    final Uint8List bytes = testAvatarPng();
    final _GatedAvatarRepository avatars = _GatedAvatarRepository()
      ..data['user-a'] = bytes
      ..data['user-b'] = bytes;
    final GlobalKey<_SessionHostState> host = GlobalKey<_SessionHostState>();
    await tester.pumpWidget(
      _SessionHost(
        key: host,
        avatarRepository: avatars,
        first: testUser(id: 'user-a', name: '顾言'),
        second: testUser(id: 'user-b', name: '李四'),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(find.text('顾言，早上好'), findsOneWidget);
    expect(find.text('ID user-a'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(UserAvatar),
        matching: find.byType(Image),
      ),
      findsOneWidget,
    );

    avatars.gates['user-b'] = Completer<Uint8List?>();
    host.currentState!.switchToSecond();
    await tester.pump();
    expect(find.text('顾言，早上好'), findsNothing);
    expect(find.text('ID user-a'), findsNothing);
    expect(find.text('李四，早上好'), findsOneWidget);
    expect(find.text('ID user-b'), findsOneWidget);
    expect(find.text('李'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(UserAvatar),
        matching: find.byType(Image),
      ),
      findsNothing,
    );

    avatars.gates['user-b']!.complete(bytes);
    await tester.pump();
    await tester.pump();
    expect(find.text('李四，早上好'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(UserAvatar),
        matching: find.byType(Image),
      ),
      findsOneWidget,
    );
    expect(find.text('顾言，早上好'), findsNothing);
    expect(find.text('ID user-a'), findsNothing);
    expect(find.text('ID user-b'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
