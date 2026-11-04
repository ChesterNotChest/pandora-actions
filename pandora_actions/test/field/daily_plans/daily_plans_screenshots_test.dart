import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/daily_plans/daily_plan_models.dart';

import '../home/home_test_support.dart';
import 'support.dart';

void main() {
  testWidgets('生成390x844浅深与窄屏及密集浮窗截图', (WidgetTester tester) async {
    final Directory output = Directory('build/daily-plans-screenshots');
    output.createSync(recursive: true);

    await _capture(
      tester,
      output: output,
      file: 'home-390x844-light.png',
      brightness: Brightness.light,
      viewport: const Size(390, 844),
      textScale: 1,
    );
    await _capture(
      tester,
      output: output,
      file: 'home-390x844-dark.png',
      brightness: Brightness.dark,
      viewport: const Size(390, 844),
      textScale: 1,
    );
    await _capture(
      tester,
      output: output,
      file: 'home-360x800-narrow.png',
      brightness: Brightness.light,
      viewport: const Size(360, 800),
      textScale: 1.3,
    );
    final List<DailyPlan> densePlans = <DailyPlan>[
      testPlan(1, DateTime.utc(2026, 11, 5, 9), content: '上午整理计划'),
      testPlan(2, DateTime.utc(2026, 11, 5, 10), content: '下午复盘'),
      testPlan(3, DateTime.utc(2026, 11, 5, 11), content: '整理收件箱'),
      testPlan(4, DateTime.utc(2026, 11, 5, 12), content: '准备明日安排'),
      testPlan(5, DateTime.utc(2026, 11, 5, 13), content: '晚间读书'),
    ];
    await _capture(
      tester,
      output: output,
      file: 'home-390x844-dense.png',
      brightness: Brightness.light,
      viewport: const Size(390, 844),
      textScale: 1,
      plans: densePlans,
    );
    await _capture(
      tester,
      output: output,
      file: 'home-390x844-hidden-menu.png',
      brightness: Brightness.light,
      viewport: const Size(390, 844),
      textScale: 1,
      plans: densePlans,
      openHiddenMenu: true,
    );
  });
}

Future<void> _capture(
  WidgetTester tester, {
  required Directory output,
  required String file,
  required Brightness brightness,
  required Size viewport,
  required double textScale,
  List<DailyPlan>? plans,
  bool openHiddenMenu = false,
}) async {
  await pumpHome(
    tester,
    brightness: brightness,
    viewport: viewport,
    textScale: textScale,
    dailyRepository: plans == null
        ? null
        : FakeDailyPlansRepository(plans: plans),
    withDownloads: true,
  );
  if (openHiddenMenu) {
    final Finder hint = find.byKey(
      DailyPlansKeys.hiddenHint(DateTime.utc(2026, 11, 5)),
    );
    expect(hint, findsOneWidget);
    await tester.tap(hint);
    await tester.pumpAndSettle();
    expect(find.byKey(DailyPlansKeys.hiddenMenu), findsOneWidget);
  }
  final Finder boundaryFinder = find.byKey(homeRootBoundaryKey);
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
    expect(target.existsSync(), isTrue);
    image.dispose();
  });
  expect(tester.takeException(), isNull);
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
}
