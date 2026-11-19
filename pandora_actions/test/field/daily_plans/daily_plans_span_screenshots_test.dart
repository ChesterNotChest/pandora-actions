import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/field/features/daily_plans/daily_plan_models.dart';
import 'package:pandora_actions/field/navigation/field_page_dependencies.dart';
import 'package:pandora_actions/field/navigation/field_routes.dart';
import 'package:pandora_actions/field/navigation/field_shell.dart';
import 'package:pandora_actions/field/pages/field_home_page.dart';

import '../home/home_test_support.dart';
import '../navigation/support/field_navigation_harness.dart';
import 'support.dart';

const Key _shellBoundaryKey = ValueKey<String>('daily-plan-span-shell');

/// 生成每日事项跨天条审核截图（390x844 浅/深、360x900 1.3 倍窄屏，
/// 以及一张包含真实 FieldShell/底栏的 390x844 渲染图）。
///
/// 输出目录按仓库约定放在 `.cache/daily-plan-span-20261119/`，不写任何
/// golden 基准图，也不参与 golden 比较。
void main() {
  testWidgets('生成每日事项跨天连续条浅深与窄屏截图', (WidgetTester tester) async {
    final Directory output = Directory('../.cache/daily-plan-span-20261119');
    output.createSync(recursive: true);

    await _capture(
      tester,
      output: output,
      file: 'daily-plan-span-390x844-light.png',
      brightness: Brightness.light,
    );
    await _capture(
      tester,
      output: output,
      file: 'daily-plan-span-390x844-dark.png',
      brightness: Brightness.dark,
    );
    await _capture(
      tester,
      output: output,
      file: 'daily-plan-span-360x900-1.3.png',
      brightness: Brightness.light,
      viewport: const Size(360, 900),
      textScale: 1.3,
    );

    for (final String name in <String>[
      'daily-plan-span-390x844-light.png',
      'daily-plan-span-390x844-dark.png',
      'daily-plan-span-360x900-1.3.png',
    ]) {
      expect(
        File('${output.path}${Platform.pathSeparator}$name').existsSync(),
        isTrue,
      );
    }
  });

  testWidgets('生成含真实FieldShell与视图标签的首页截图', (WidgetTester tester) async {
    final Directory output = Directory('../.cache/daily-plan-span-20261119');
    output.createSync(recursive: true);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await loadHomeTestFont();

    final FieldNavigationHarness harness = FieldNavigationHarness(
      pageFor: (BuildContext context, String path) {
        if (path != FieldRoutes.home) return const SizedBox.shrink();
        return FieldPageDependenciesScope(
          dependencies: FieldPageDependencies(
            session: testAuthSession(testUser()),
            businessTime: testBusinessTime,
          ),
          child: FieldHomePage(
            repository: readyHomeRepository(),
            dailyPlansRepository: FakeDailyPlansRepository(
              plans: _reviewPlans(),
            ),
            clock: TestHomeClock(DateTime.utc(2026, 11, 5, 2)),
            businessTime: testBusinessTime,
            sessionKey: 'user-a',
            notificationRepository: FixedNotificationRepository(0),
          ),
        );
      },
    );
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 200));
      harness.router.dispose();
    });

    await tester.pumpWidget(
      RepaintBoundary(
        key: _shellBoundaryKey,
        child: MaterialApp.router(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.fieldLight(),
          routerConfig: harness.router,
        ),
      ),
    );
    await harness.settle(tester, frames: 12);

    expect(find.byType(FieldShell), findsOneWidget);
    expect(find.text('视图'), findsOneWidget);
    expect(find.byKey(DailyPlansKeys.calendar), findsOneWidget);
    expect(
      find.byKey(DailyPlansKeys.barSegment(1, DateTime.utc(2026, 10, 26), 4)),
      findsOneWidget,
    );
    expect(find.text('+3'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await _saveBoundary(
      tester,
      boundaryKey: _shellBoundaryKey,
      output: output,
      file: 'daily-plan-span-390x844-shell.png',
    );
    expect(
      File(
        '${output.path}${Platform.pathSeparator}daily-plan-span-390x844-shell.png',
      ).existsSync(),
      isTrue,
    );
  });
}

List<DailyPlan> _reviewPlans() => <DailyPlan>[
  DailyPlan(
    id: 1,
    content: '跨月复盘',
    startInstant: testInstant(2026, 10, 30, 9, 0),
    endInstant: testInstant(2026, 11, 3, 18, 0),
  ),
  DailyPlan(
    id: 2,
    content: '跨天方案',
    startInstant: testInstant(2026, 11, 3, 9, 0),
    endInstant: testInstant(2026, 11, 6, 18, 0),
  ),
  DailyPlan(
    id: 6,
    content: '协作确认',
    startInstant: testInstant(2026, 11, 4, 8, 30),
    endInstant: testInstant(2026, 11, 5, 18, 0),
  ),
  DailyPlan(
    id: 3,
    content: '收件箱清零',
    startInstant: testInstant(2026, 11, 5, 10, 0),
    endInstant: testInstant(2026, 11, 5, 18, 0),
  ),
  DailyPlan(
    id: 4,
    content: '晚间读书',
    startInstant: testInstant(2026, 11, 5, 11, 0),
    endInstant: testInstant(2026, 11, 5, 18, 0),
  ),
  DailyPlan(
    id: 5,
    content: '明日安排',
    startInstant: testInstant(2026, 11, 5, 12, 0),
    endInstant: testInstant(2026, 11, 5, 18, 0),
  ),
];

Future<void> _capture(
  WidgetTester tester, {
  required Directory output,
  required String file,
  required Brightness brightness,
  Size viewport = const Size(390, 844),
  double textScale = 1,
}) async {
  await pumpHome(
    tester,
    brightness: brightness,
    viewport: viewport,
    textScale: textScale,
    dailyRepository: FakeDailyPlansRepository(plans: _reviewPlans()),
    withDownloads: true,
  );

  // 审核图同时包含周内跨天、跨周/跨月与 +3。
  expect(
    find.byKey(DailyPlansKeys.barSegment(1, DateTime.utc(2026, 10, 26), 4)),
    findsOneWidget,
  );
  expect(
    find.byKey(DailyPlansKeys.barSegment(1, DateTime.utc(2026, 11, 2), 0)),
    findsOneWidget,
  );
  expect(
    find.byKey(DailyPlansKeys.barSegment(2, DateTime.utc(2026, 11, 2), 1)),
    findsOneWidget,
  );
  expect(find.text('+3'), findsOneWidget);
  expect(tester.takeException(), isNull);

  await _saveBoundary(
    tester,
    boundaryKey: homeRootBoundaryKey,
    output: output,
    file: file,
  );
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
}

Future<void> _saveBoundary(
  WidgetTester tester, {
  required Key boundaryKey,
  required Directory output,
  required String file,
}) async {
  final Finder boundaryFinder = find.byKey(boundaryKey);
  expect(boundaryFinder, findsOneWidget);
  final RenderRepaintBoundary boundary = tester
      .renderObject<RenderRepaintBoundary>(boundaryFinder);
  await tester.runAsync(() async {
    final ui.Image image = await boundary.toImage(pixelRatio: 1);
    final ByteData? data = await image.toByteData(
      format: ui.ImageByteFormat.png,
    );
    expect(data, isNotNull);
    final File target = File('${output.path}${Platform.pathSeparator}$file');
    await target.writeAsBytes(data!.buffer.asUint8List(), flush: true);
    image.dispose();
  });
}
