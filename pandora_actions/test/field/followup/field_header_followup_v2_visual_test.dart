import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/calendar/calendar_day_view.dart';
import 'package:pandora_actions/field/features/calendar/calendar_metrics.dart';
import 'package:pandora_actions/field/features/calendar/calendar_models.dart';
import 'package:pandora_actions/field/features/calendar/calendar_week_view.dart';
import 'package:pandora_actions/field/features/profile/profile_overview.dart';
import 'package:pandora_actions/field/navigation/field_page_actions.dart';
import 'package:pandora_actions/field/navigation/field_tab.dart';
import 'package:pandora_actions/field/navigation/field_tabs.dart';
import 'package:pandora_actions/field/pages/field_calendar_page.dart';
import 'package:pandora_actions/field/pages/field_profile_page.dart';

import '../calendar/calendar_test_support.dart';
import '../calendar/calendar_visual_support.dart';
import '../profile/profile_test_doubles.dart' as profile_doubles;

/// v2 页眉追加验收：我的概览紧凑顶部 + 周视图日期进入实际 PageHeader。
///
/// 生产 Widget、真实导航外壳、内嵌 NotoSansSC/MaterialIcons；覆盖 360/390/420、
/// 1.3 字号、亮暗。PNG 写到 `.cache/ui-audit/field-header-followup-v2/`，报告写
/// 同目录 `REPORT.md`。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const List<Size> viewports = <Size>[
    Size(360, 800),
    Size(390, 844),
    Size(420, 900),
  ];
  const List<Brightness> brightnesses = <Brightness>[
    Brightness.light,
    Brightness.dark,
  ];

  setUpAll(loadNotoSansScForTests);

  for (final Size viewport in viewports) {
    for (final Brightness brightness in brightnesses) {
      final String token =
          '${viewport.width.toInt()}x${viewport.height.toInt()}-scale-1.3-'
          '${brightness == Brightness.dark ? 'dark' : 'light'}';

      testWidgets('我的概览 $token：无完整空页眉，24 留白，子页返回栏保留', (
        WidgetTester tester,
      ) async {
        await _pumpProfileAudit(
          tester,
          viewport: viewport,
          brightness: brightness,
        );

        expect(tester.takeException(), isNull);
        expect(find.byType(PageHeader), findsNothing);
        final Finder topWhitespace = find.byKey(
          FieldProfilePage.topWhitespaceKey,
        );
        expect(topWhitespace, findsOneWidget);
        final Rect topRect = tester.getRect(topWhitespace);
        expect(topRect.top, closeTo(24, 0.5), reason: 'SafeArea 顶部 24 保留');
        expect(topRect.height, 24, reason: '与首页一致的紧凑留白');
        expect(
          tester
              .getRect(find.byKey(ProfileOverviewSection.identityRegionKey))
              .top,
          greaterThanOrEqualTo(topRect.bottom),
        );
        expect(find.byType(PullToRefresh), findsOneWidget);
        expect(find.byType(PageHeader), findsNothing);

        String path = await _captureAudit(
          tester,
          'profile-overview-$token.png',
        );
        debugPrint('FIELD_HEADER_FOLLOWUP_V2 $path');

        // 子页恢复真实 PageHeader：返回 + 本人上下文，不保留概览紧凑留白。
        await tester.tap(find.byKey(ProfileOverviewSection.editEntryKey));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final Finder header = find.byType(PageHeader);
        expect(header, findsOneWidget);
        expect(
          tester.getSize(header).height,
          PageHeader.standardHeight + 24,
          reason: '子页返回栏保留且消费系统安全区',
        );
        expect(find.byTooltip('返回上一页'), findsOneWidget);
        expect(
          find.descendant(of: header, matching: find.text('张三')),
          findsOneWidget,
        );
        expect(find.byKey(FieldProfilePage.topWhitespaceKey), findsNothing);

        path = await _captureAudit(tester, 'profile-edit-$token.png');
        debugPrint('FIELD_HEADER_FOLLOWUP_V2 $path');

        await tester.tap(find.byTooltip('返回上一页'));
        await tester.pumpAndSettle();
        expect(find.byType(PageHeader), findsNothing);
        expect(find.byKey(FieldProfilePage.topWhitespaceKey), findsOneWidget);
      });

      testWidgets('周视图 $token：完整周范围在实际 PageHeader，不占正文日期栏', (
        WidgetTester tester,
      ) async {
        int creates = 0;
        await _pumpCalendarAudit(
          tester,
          viewport: viewport,
          brightness: brightness,
          repository: FakeCalendarRepository(weekVisualTasks()),
          businessToday: visualDate(2026, 10, 18),
          onCreate: () => creates++,
        );

        final Finder monthCell = find.byKey(
          CalendarKeys.dayCell(visualDate(2026, 10, 15)),
        );
        await tester.ensureVisible(monthCell);
        await tester.tapAt(
          tester.getRect(monthCell).topLeft + const Offset(8, 8),
        );
        await settleCalendarVisual(tester);

        expect(tester.takeException(), isNull);
        final Finder header = find.byType(PageHeader);
        expect(header, findsOneWidget);
        // 窄屏周页眉把总表入口放在 PageHeader 的独立动作行，避免周范围
        // 与新建入口之外再挤入第二个 48px 触点而截断完整日期。
        expect(
          tester.getSize(header).height,
          PageHeader.standardHeight + 24 + 48,
        );
        final Finder range = find.byKey(CalendarKeys.weekRange);
        expect(range, findsOneWidget);
        expect(
          find.descendant(of: header, matching: range),
          findsOneWidget,
          reason: '周范围必须位于实际页眉',
        );
        expect(find.text('2026.10.12—2026.10.18'), findsOneWidget);
        final RenderParagraph paragraph = tester.renderObject<RenderParagraph>(
          range,
        );
        expect(
          paragraph.didExceedMaxLines,
          isFalse,
          reason: '360/390/420 与 1.3 字号下周范围不得截断',
        );
        expect(
          find.descendant(of: header, matching: find.byType(CalendarWeekRange)),
          findsOneWidget,
        );
        expect(
          find.descendant(of: header, matching: find.byTooltip('新建任务')),
          findsOneWidget,
        );
        final Rect rangeRect = tester.getRect(range);
        final Rect createRect = tester.getRect(find.byTooltip('新建任务'));
        expect(rangeRect.right, lessThanOrEqualTo(createRect.left + 0.5));
        expect(createRect.width, greaterThanOrEqualTo(48));
        expect(createRect.height, greaterThanOrEqualTo(48));
        expect(
          find.descendant(of: header, matching: find.byTooltip('授权任务总表')),
          findsOneWidget,
        );
        expect(find.byTooltip('返回上一页'), findsOneWidget);

        final String path = await _captureAudit(
          tester,
          'calendar-week-$token.png',
        );
        debugPrint('FIELD_HEADER_FOLLOWUP_V2 $path');

        // 页眉加号仍走同一个新建入口。
        await tester.tap(find.byTooltip('新建任务'));
        expect(creates, 1);

        // 周日日期格仍进入该日的日视图。
        final DateTime sunday = visualDate(2026, 10, 18);
        await tester.tap(find.byKey(CalendarKeys.weekDayHeader(sunday)));
        await settleCalendarVisual(tester);
        expect(find.byType(CalendarDayView), findsOneWidget);
        expect(tester.takeException(), isNull);
        expect(
          find.descendant(
            of: find.byType(PageHeader),
            matching: find.text(AppDate.day(sunday)),
          ),
          findsOneWidget,
        );

        // 日 → 周 → 月逐级返回，页眉返回仍可用。
        await tester.tap(find.byTooltip('返回上一页'));
        await settleCalendarVisual(tester);
        expect(find.byType(CalendarWeekView), findsOneWidget);
        await tester.tap(find.byTooltip('返回上一页'));
        await settleCalendarVisual(tester);
        expect(find.byKey(CalendarKeys.monthGrid), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }

  for (final Brightness brightness in brightnesses) {
    testWidgets('跨年周 ${brightness == Brightness.dark ? 'dark' : 'light'}：'
        '完整年份进入页眉且不截断', (WidgetTester tester) async {
      final DateTime today = visualDate(2026, 12, 31);
      await _pumpCalendarAudit(
        tester,
        viewport: const Size(360, 800),
        brightness: brightness,
        repository: FakeCalendarRepository(<CalendarTask>[
          calendarTask(
            'cross-year',
            '跨年交付',
            visualDate(2026, 12, 28),
            end: visualDate(2027, 1, 3),
            status: TaskStatus.ongoing,
          ),
        ]),
        businessToday: today,
        onCreate: () {},
      );

      final Finder monthCell = find.byKey(CalendarKeys.dayCell(today));
      // 连续月历按周懒加载；先像用户一样滚动，才能找到尚未构建的月末日期。
      await tester.scrollUntilVisible(
        monthCell,
        200,
        scrollable: find.descendant(
          of: find.byKey(CalendarKeys.monthGrid),
          matching: find.byType(Scrollable),
        ),
      );
      await tester.ensureVisible(monthCell);
      await tester.tapAt(
        tester.getRect(monthCell).topLeft + const Offset(8, 8),
      );
      await settleCalendarVisual(tester);

      expect(tester.takeException(), isNull);
      expect(find.text('2026.12.28—2027.01.03'), findsOneWidget);
      final RenderParagraph paragraph = tester.renderObject<RenderParagraph>(
        find.byKey(CalendarKeys.weekRange),
      );
      expect(paragraph.didExceedMaxLines, isFalse);
      expect(
        find.descendant(
          of: find.byType(PageHeader),
          matching: find.byKey(CalendarKeys.weekRange),
        ),
        findsOneWidget,
      );

      final String path = await _captureAudit(
        tester,
        'calendar-cross-year-360x800-scale-1.3-'
        '${brightness == Brightness.dark ? 'dark' : 'light'}.png',
      );
      debugPrint('FIELD_HEADER_FOLLOWUP_V2 $path');
    });
  }
}

const Key _auditBoundaryKey = Key('field-header-followup-v2-boundary');

Future<void> _pumpProfileAudit(
  WidgetTester tester, {
  required Size viewport,
  required Brightness brightness,
}) async {
  tester.view.physicalSize = viewport;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: brightness == Brightness.dark
          ? ThemeMode.dark
          : ThemeMode.light,
      builder: (BuildContext context, Widget? child) {
        final MediaQueryData media = MediaQuery.of(context);
        return MediaQuery(
          data: media.copyWith(
            textScaler: const TextScaler.linear(1.3),
            padding: const EdgeInsets.only(top: 24),
            viewPadding: const EdgeInsets.only(top: 24),
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: RepaintBoundary(
        key: _auditBoundaryKey,
        child: Scaffold(
          body: FieldProfilePage(
            repository: profile_doubles.FakeProfileRepository(),
            clock: profile_doubles.fixedClock(),
          ),
          bottomNavigationBar: _navigationBar(selectedIndex: 4),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _pumpCalendarAudit(
  WidgetTester tester, {
  required Size viewport,
  required Brightness brightness,
  required FakeCalendarRepository repository,
  required DateTime businessToday,
  required VoidCallback onCreate,
}) async {
  tester.view.physicalSize = viewport;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: brightness == Brightness.dark
          ? ThemeMode.dark
          : ThemeMode.light,
      builder: (BuildContext context, Widget? child) {
        final MediaQueryData media = MediaQuery.of(context);
        return MediaQuery(
          data: media.copyWith(
            textScaler: const TextScaler.linear(1.3),
            padding: const EdgeInsets.only(top: 24),
            viewPadding: const EdgeInsets.only(top: 24),
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: RepaintBoundary(
        key: _auditBoundaryKey,
        child: Scaffold(
          body: FieldPageActionsScope(
            actions: FieldPageActions(
              openTaskDetail: (_) {},
              openJournalDetail: (_) {},
              setJournalFace: (_) {},
              goToBranch: (_) {},
              openTaskCreate: onCreate,
            ),
            child: FieldCalendarPage(
              repository: repository,
              clock: fixedClock(businessToday),
            ),
          ),
          bottomNavigationBar: _navigationBar(selectedIndex: 1),
        ),
      ),
    ),
  );
  await settleCalendarVisual(tester);
}

NavigationBar _navigationBar({required int selectedIndex}) => NavigationBar(
  height: 64,
  selectedIndex: selectedIndex,
  onDestinationSelected: (_) {},
  destinations: <Widget>[
    for (final FieldTabDescriptor descriptor in FieldTabRegistry.descriptors)
      NavigationDestination(
        icon: PaperIcon(descriptor.glyph, size: descriptor.iconSize),
        selectedIcon: PaperIcon(descriptor.glyph, size: descriptor.iconSize),
        label: descriptor.label,
        tooltip: descriptor.tooltip,
      ),
  ],
);

Future<String> _captureAudit(WidgetTester tester, String name) async {
  final RenderRepaintBoundary boundary = tester
      .renderObject<RenderRepaintBoundary>(find.byKey(_auditBoundaryKey));
  final String? path = await tester.runAsync<String>(() async {
    final Directory output = _outputDirectory();
    final ui.Image image = await boundary.toImage(pixelRatio: 3);
    final ByteData? data = await image.toByteData(
      format: ui.ImageByteFormat.png,
    );
    image.dispose();
    if (data == null) {
      throw StateError('无法编码页眉追加审计截图：$name');
    }
    final File file = File('${output.path}${Platform.pathSeparator}$name');
    await file.writeAsBytes(data.buffer.asUint8List(), flush: true);
    return file.path;
  });
  if (path == null) {
    throw StateError('页眉追加截图未能在真实异步中完成：$name');
  }
  return path;
}

Directory _outputDirectory() {
  Directory current = Directory.current.absolute;
  while (true) {
    if (File('${current.path}/pandora_actions/pubspec.yaml').existsSync() &&
        File('${current.path}/scripts/ci/run_checks.py').existsSync()) {
      final Directory output = Directory(
        '${current.path}/.cache/ui-audit/field-header-followup-v2',
      )..createSync(recursive: true);
      return output;
    }
    final Directory parent = current.parent;
    if (parent.path == current.path) {
      throw StateError('找不到仓库根目录');
    }
    current = parent;
  }
}
