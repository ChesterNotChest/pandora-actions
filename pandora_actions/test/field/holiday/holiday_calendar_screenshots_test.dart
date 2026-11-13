// 截图专用测试：只渲染真实生产页面，不修改业务代码、测试替身或断言。
//
// 数据优先读取仓库内已核验的 `pandora_server/src/resources/holiday-calendar/
// snapshot.json`；在没有服务端目录的干净 checkout 中退回同值的内置夹具。
// 设置 `HOLIDAY_RENDER_REQUIRE_SNAPSHOT=1` 时缺少真实快照会直接失败，避免把
// 内置夹具冒充成真实快照。
//
// 输出目录可用 `HOLIDAY_SCREENSHOT_DIR` 指定；默认写入
// `pandora_actions/build/holiday-calendar-screenshots/`。截图和 manifest 都只
// 是审核证据，不进入生产入口。
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/task_status.dart';
import 'package:pandora_actions/field/features/calendar/calendar_metrics.dart';
import 'package:pandora_actions/field/features/calendar/calendar_models.dart';
import 'package:pandora_actions/field/features/daily_plans/daily_plan_models.dart';
import 'package:pandora_actions/field/features/holiday/holiday_models.dart';
import 'package:pandora_actions/field/features/holiday/holiday_store.dart';
import 'package:pandora_actions/field/features/home/home_models.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_entry.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_calendar_page.dart';
import 'package:pandora_actions/field/features/person_calendar/field_person_calendar_page.dart';
import 'package:pandora_actions/field/navigation/field_page_actions.dart';
import 'package:pandora_actions/field/navigation/field_page_dependencies.dart';
import 'package:pandora_actions/field/navigation/field_page_visibility.dart';
import 'package:pandora_actions/field/pages/field_calendar_page.dart';
import 'package:pandora_actions/field/pages/field_home_page.dart';

import '../calendar/calendar_test_support.dart';
import '../calendar/calendar_visual_support.dart';
import '../daily_plans/support.dart';
import '../home/home_test_support.dart';
import '../journal/support/journal_test_support.dart';
import '../person_calendar/support/person_calendar_support.dart';
import 'support.dart';

const Size _viewport = Size(390, 844);
final DateTime _today = DateTime.utc(2026, 10, 15);
final DateTime _restDay = DateTime.utc(2026, 10, 1);
final DateTime _makeupDay = DateTime.utc(2026, 10, 10);
final DateTime _ordinaryWeekend = DateTime.utc(2026, 10, 11);

late Directory _outputDir;
late _HolidayFixture _fixture;
final List<Map<String, Object?>> _screens = <Map<String, Object?>>[];

class _HolidayFixture {
  _HolidayFixture({
    required this.overrides,
    required this.snapshotPath,
    required this.snapshotSha256,
  });

  final Map<DateTime, HolidayCalendarDay> overrides;
  final String snapshotPath;
  final String snapshotSha256;
}

Directory _createOutputDirectory() {
  final String? override = Platform.environment['HOLIDAY_SCREENSHOT_DIR'];
  final String path = override == null || override.trim().isEmpty
      ? 'build/holiday-calendar-screenshots'
      : override;
  return Directory(path)..createSync(recursive: true);
}

Future<_HolidayFixture> _loadHolidayFixture() async {
  final String? explicit = Platform.environment['HOLIDAY_SNAPSHOT_PATH'];
  final List<String> candidates = <String>[
    if (explicit != null && explicit.trim().isNotEmpty) explicit,
    '../pandora_server/src/resources/holiday-calendar/snapshot.json',
    'pandora_server/src/resources/holiday-calendar/snapshot.json',
  ];

  for (final String path in candidates) {
    final File file = File(path);
    if (!file.existsSync()) continue;
    final String text = await file.readAsString();
    final Map<String, dynamic> raw = jsonDecode(text) as Map<String, dynamic>;
    final Map<DateTime, HolidayCalendarDay> overrides =
        <DateTime, HolidayCalendarDay>{};
    for (final Object? item in (raw['entries'] as List<dynamic>? ?? const [])) {
      final Map<String, dynamic> entry = item! as Map<String, dynamic>;
      final DateTime date = DateTime.utc(
        int.parse((entry['date'] as String).substring(0, 4)),
        int.parse((entry['date'] as String).substring(5, 7)),
        int.parse((entry['date'] as String).substring(8, 10)),
      );
      final HolidayCalendarKind? kind = switch (entry['type']) {
        'HOLIDAY_REST' => HolidayCalendarKind.holidayRest,
        'MAKEUP_WORK' => HolidayCalendarKind.makeupWork,
        _ => null,
      };
      if (kind == null) continue;
      overrides[date] = HolidayCalendarDay(
        date: date,
        kind: kind,
        name: entry['name'] as String?,
      );
    }
    if (overrides[_restDay]?.kind != HolidayCalendarKind.holidayRest ||
        overrides[_makeupDay]?.kind != HolidayCalendarKind.makeupWork) {
      throw StateError('节假日快照缺少 2026-10-01 休息或 2026-10-10 补班：$path');
    }
    final String digest = sha256.convert(utf8.encode(text)).toString();
    // 证书/路径不是秘密；这里只打印可复现的来源与哈希。
    debugPrint('HOLIDAY_SNAPSHOT path=${file.absolute.path} sha256=$digest');
    return _HolidayFixture(
      overrides: overrides,
      snapshotPath: file.absolute.path,
      snapshotSha256: digest,
    );
  }

  if (Platform.environment['HOLIDAY_RENDER_REQUIRE_SNAPSHOT'] == '1') {
    throw StateError(
      '找不到真实节假日快照；候选路径：${candidates.join(', ')}。'
      '可用 HOLIDAY_SNAPSHOT_PATH 指定。',
    );
  }
  debugPrint('HOLIDAY_SNAPSHOT_FALLBACK 使用内置 2026-10 夹具；未读取真实快照。');
  return _HolidayFixture(
    overrides: _fallbackOverrides(),
    snapshotPath: '<embedded fallback>',
    snapshotSha256: '',
  );
}

Map<DateTime, HolidayCalendarDay> _fallbackOverrides() {
  final Map<DateTime, HolidayCalendarDay> days =
      <DateTime, HolidayCalendarDay>{};
  for (int day = 1; day <= 7; day++) {
    final DateTime date = DateTime.utc(2026, 10, day);
    days[date] = HolidayCalendarDay(
      date: date,
      kind: HolidayCalendarKind.holidayRest,
      name: '国庆节',
    );
  }
  days[_makeupDay] = HolidayCalendarDay(
    date: _makeupDay,
    kind: HolidayCalendarKind.makeupWork,
    name: '国庆节',
  );
  return days;
}

Future<HolidayCalendarStore> _store() async {
  final HolidayCalendarStore store = HolidayCalendarStore(
    repository: FakeHolidayCalendarRepository(days: _fixture.overrides),
  );
  await store.ensureRange(DateTime.utc(2026, 9), DateTime.utc(2026, 11));
  return store;
}

Future<GlobalKey> _pumpPage(
  WidgetTester tester,
  Widget page, {
  bool wrapInScaffold = false,
}) async {
  tester.view.physicalSize = _viewport;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final GlobalKey key = GlobalKey();
  await tester.pumpWidget(
    RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.fieldLight(),
        home: MediaQuery(
          data: const MediaQueryData(
            size: _viewport,
            devicePixelRatio: 1,
            padding: EdgeInsets.only(top: 24),
            viewPadding: EdgeInsets.only(top: 24),
          ),
          child: wrapInScaffold ? Scaffold(body: page) : page,
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump();
  return key;
}

FakeCalendarRepository _taskFixtures() => FakeCalendarRepository(<CalendarTask>[
  calendarTask(
    'rest-shift',
    '国庆值班安排',
    DateTime.utc(2026, 10, 1, 9),
    end: DateTime.utc(2026, 10, 2, 18),
    status: TaskStatus.ongoing,
    tagColorHex: '#7299C4',
  ),
  calendarTask(
    'makeup-review',
    '补班需求评审',
    DateTime.utc(2026, 10, 10, 9),
    end: DateTime.utc(2026, 10, 10, 11),
    status: TaskStatus.pendingReview,
    tagColorHex: '#D98B83',
  ),
  calendarTask(
    'release-check',
    '版本发布检查',
    DateTime.utc(2026, 10, 13),
    end: DateTime.utc(2026, 10, 16),
    status: TaskStatus.ongoing,
    tagColorHex: '#A9B96C',
  ),
  calendarTask(
    'today-followup',
    '今日客户回访',
    DateTime.utc(2026, 10, 15, 14),
    end: DateTime.utc(2026, 10, 15, 15),
    status: TaskStatus.ongoing,
    tagColorHex: '#AF8DBC',
  ),
]);

FakeCalendarRepository _personTasks() => FakeCalendarRepository(<CalendarTask>[
  calendarTask(
    'p-rest',
    '假期守护',
    DateTime.utc(2026, 10, 1),
    end: DateTime.utc(2026, 10, 7),
    status: TaskStatus.ongoing,
    tagColorHex: '#7299C4',
  ),
  calendarTask(
    'p-makeup',
    '补班联调',
    DateTime.utc(2026, 10, 10, 9),
    end: DateTime.utc(2026, 10, 10, 12),
    status: TaskStatus.ongoing,
    tagColorHex: '#D98B83',
  ),
  calendarTask(
    'p-release',
    '发布回归',
    DateTime.utc(2026, 10, 13),
    end: DateTime.utc(2026, 10, 16),
    status: TaskStatus.pendingReview,
    tagColorHex: '#A9B96C',
  ),
  calendarTask(
    'p-today',
    '人员页任务',
    DateTime.utc(2026, 10, 15, 10),
    status: TaskStatus.closed,
    tagColorHex: '#AF8DBC',
  ),
]);

FakeJournalRepository _journalRepository() => FakeJournalRepository(
  history: <JournalSummary>[
    sampleSummary('j-rest', _restDay, preview: '国庆值班记录'),
    sampleSummary('j-makeup', _makeupDay, preview: '补班日评审记录'),
    sampleSummary('j-today', _today, preview: '今日日志'),
  ],
);

FakePersonJournalRepository _personJournals() => FakePersonJournalRepository(
  months: <DateTime, List<JournalSummary>>{
    DateTime.utc(2026, 10): <JournalSummary>[
      targetJournal('p-j-rest', _restDay, preview: '假期日志'),
      targetJournal('p-j-makeup', _makeupDay, preview: '补班日志'),
      targetJournal('p-j-today', _today, preview: '今日日志'),
    ],
  },
);

FakeDailyPlansRepository _dailyPlans() => FakeDailyPlansRepository(
  plans: <DailyPlan>[
    testPlan(1, DateTime.utc(2026, 10, 10, 9), content: '补班日整理计划'),
    testPlan(2, DateTime.utc(2026, 10, 10, 10), content: '补班日复盘'),
    testPlan(3, DateTime.utc(2026, 10, 15, 9), content: '今日第一项'),
    testPlan(4, DateTime.utc(2026, 10, 15, 10), content: '今日第二项'),
  ],
);

TestHomeRepository _homeRepository() => TestHomeRepository()
  ..goals = <HomeGoalSummary>[testGoal('g1')]
  ..companyTasks = <HomeTaskSummary>[
    testTask('t1', dueAt: DateTime.utc(2026, 10, 20)),
  ];

void _expectBadges(WidgetTester tester) {
  expect(find.byKey(CalendarKeys.holidayBadge(_restDay)), findsOneWidget);
  expect(find.byKey(CalendarKeys.holidayBadge(_makeupDay)), findsOneWidget);
  expect(find.byKey(CalendarKeys.holidayBadge(_ordinaryWeekend)), findsNothing);
  expect(find.text('休'), findsWidgets);
  expect(find.text('班'), findsWidgets);
  expect(tester.takeException(), isNull);
}

/// 人员详情的紧凑月历会先滚到「今天」附近；向上滚回月初，让 10-01 的
/// 休息徽标进入可见/已构建范围，避免截图只覆盖今天附近的三周。
Future<void> _revealPersonMonthStart(WidgetTester tester) async {
  final Finder grid = find.byKey(CalendarKeys.monthGrid);
  for (int attempt = 0; attempt < 5; attempt++) {
    if (find.byKey(CalendarKeys.holidayBadge(_restDay)).evaluate().isNotEmpty) {
      return;
    }
    // 只向上退一周左右；一次拖太多会让页面可见月变成 9 月。
    await tester.drag(grid, const Offset(0, 88));
    await tester.pumpAndSettle();
  }
  fail('无法把人员详情月历滚回 2026-10-01');
}

Color? _journalDateColor(WidgetTester tester, int day) {
  final Finder marker = find
      .byKey(ValueKey<String>('journal-day-marker-$day'))
      .first;
  final Finder text = find.descendant(of: marker, matching: find.text('$day'));
  return tester.widget<Text>(text).style?.color;
}

Future<void> _capture(
  WidgetTester tester,
  GlobalKey key,
  String fileName,
) async {
  final RenderObject? object = key.currentContext?.findRenderObject();
  if (object is! RenderRepaintBoundary) {
    throw StateError('截图根节点不是 RepaintBoundary：$fileName');
  }
  await tester.runAsync(() async {
    final ui.Image image = await object.toImage(pixelRatio: 2);
    try {
      final ByteData? data = await image.toByteData(
        format: ui.ImageByteFormat.png,
      );
      if (data == null) throw StateError('截图编码失败：$fileName');
      final File target = File('${_outputDir.path}/$fileName');
      await target.writeAsBytes(data.buffer.asUint8List(), flush: true);
      final int bytes = await target.length();
      final String digest = sha256
          .convert(await target.readAsBytes())
          .toString();
      _screens.add(<String, Object?>{
        'file': fileName,
        'path': target.absolute.path,
        'bytes': bytes,
        'sha256': digest,
      });
      debugPrint(
        'HOLIDAY_SCREENSHOT file=$fileName path=${target.absolute.path} '
        'bytes=$bytes sha256=$digest',
      );
    } finally {
      image.dispose();
    }
  });
}

Future<void> _writeManifest() async {
  final Map<String, Object?> manifest = <String, Object?>{
    'capturedAt': DateTime.now().toUtc().toIso8601String(),
    'runId': Platform.environment['HOLIDAY_RENDER_RUN_ID'] ?? 'local',
    'source': Platform.environment['HOLIDAY_RENDER_SOURCE'] ?? 'working-tree',
    'dartVersion': Platform.version,
    'flutterVersion': Platform.environment['HOLIDAY_FLUTTER_VERSION'] ?? '',
    'snapshot': <String, Object?>{
      'path': _fixture.snapshotPath,
      'sha256': _fixture.snapshotSha256,
    },
    'screenshots': _screens,
  };
  final File file = File('${_outputDir.path}/manifest.json');
  await file.writeAsString(
    const JsonEncoder.withIndent('  ').convert(manifest),
    flush: true,
  );
  debugPrint(
    'HOLIDAY_MANIFEST path=${file.absolute.path} screens=${_screens.length}',
  );
}

void main() {
  setUpAll(() async {
    await loadNotoSansScForTests();
    _outputDir = _createOutputDirectory();
    _fixture = await _loadHolidayFixture();
  });

  tearDownAll(() async {
    await _writeManifest();
  });

  testWidgets('任务月视图 2026-10 休班与周末颜色截图', (WidgetTester tester) async {
    final HolidayCalendarStore store = await _store();
    addTearDown(store.dispose);
    final FieldPageVisibilityController visibility =
        FieldPageVisibilityController(visible: true);
    addTearDown(visibility.dispose);
    final FieldPageActions actions = FieldPageActions(
      openTaskCreate: () {},
      openTaskDetail: (_) {},
      openJournalDetail: (_) {},
      setJournalFace: (_) {},
      goToBranch: (_) {},
    );
    final GlobalKey key = await _pumpPage(
      tester,
      FieldPageScope(
        controller: visibility,
        isVisible: true,
        child: FieldPageActionsScope(
          actions: actions,
          child: FieldCalendarPage(
            repository: _taskFixtures(),
            clock: fixedClock(_today),
            holidayCalendarStore: store,
          ),
        ),
      ),
    );
    _expectBadges(tester);
    await _capture(tester, key, '01-task-month-2026-10.png');
  });

  testWidgets('日志月历 2026-10 休班与周末颜色截图', (WidgetTester tester) async {
    final HolidayCalendarStore store = await _store();
    addTearDown(store.dispose);
    final GlobalKey key = await _pumpPage(
      tester,
      JournalCalendarPage(
        repository: _journalRepository(),
        navigator: RecordingJournalNavigator(),
        clock: TestJournalClock(DateTime.utc(2026, 10, 15, 4)),
        holidayCalendarStore: store,
        editorBuilder: (_) => const SizedBox.shrink(),
      ),
      wrapInScaffold: true,
    );
    _expectBadges(tester);
    final BuildContext context = tester.element(
      find.byType(JournalCalendarPage),
    );
    expect(_journalDateColor(tester, 10), AppTheme.colors(context).inkMuted);
    expect(_journalDateColor(tester, 12), AppTheme.colors(context).ink);
    await _capture(tester, key, '02-journal-month-2026-10.png');
  });

  testWidgets('首页每日事项 2026-10 休班与周末颜色截图', (WidgetTester tester) async {
    final HolidayCalendarStore store = await _store();
    addTearDown(store.dispose);
    final FieldPageDependencies dependencies = FieldPageDependencies(
      session: testAuthSession(testUser()),
      businessTime: testBusinessTime,
    );
    final GlobalKey key = await _pumpPage(
      tester,
      FieldPageDependenciesScope(
        dependencies: dependencies,
        child: FieldHomePage(
          repository: _homeRepository(),
          dailyPlansRepository: _dailyPlans(),
          clock: TestHomeClock(DateTime.utc(2026, 10, 15, 2)),
          businessTime: testBusinessTime,
          sessionKey: 'user-a',
          notificationRepository: FixedNotificationRepository(0),
          holidayCalendarStore: store,
        ),
      ),
    );
    _expectBadges(tester);
    await _capture(tester, key, '03-home-daily-2026-10.png');
  });

  testWidgets('人员详情月历 2026-10 休班与周末颜色截图', (WidgetTester tester) async {
    final HolidayCalendarStore store = await _store();
    addTearDown(store.dispose);
    final GlobalKey key = await _pumpPage(
      tester,
      FieldPersonCalendarPage(
        personId: '77',
        person: targetPerson,
        calendarRepository: _personTasks(),
        journalMonthRepository: _personJournals(),
        overviewRepository: FakePersonOverviewRepository(
          overview: sampleOverview(completed: 2, executable: 3),
        ),
        onOpenJournal: (_) {},
        onOpenTask: (_) {},
        clock: fixedClock(_today),
        holidayCalendarStore: store,
      ),
    );
    await _revealPersonMonthStart(tester);
    expect(
      tester
          .widget<Text>(find.byKey(const Key('person-calendar-period-label')))
          .data,
      '2026.10',
    );
    _expectBadges(tester);
    await _capture(tester, key, '04-person-detail-month-2026-10.png');
  });
}
