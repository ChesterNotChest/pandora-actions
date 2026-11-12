import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/calendar/calendar_continuous_month_view.dart';
import 'package:pandora_actions/field/features/calendar/calendar_month_view.dart';
import 'package:pandora_actions/field/features/daily_plans/daily_plan_models.dart';
import 'package:pandora_actions/field/features/daily_plans/daily_plans_section.dart';
import 'package:pandora_actions/field/features/home/home_grid.dart';
import 'package:pandora_actions/field/features/home/home_tiles.dart';
import 'package:pandora_actions/field/features/notifications/notification_bell.dart';
import 'package:pandora_actions/field/pages/field_home_page.dart';

import '../../support/avatar_test_support.dart';
import '../daily_plans/support.dart';
import 'home_test_support.dart';

const List<(int x, int y, int r, int g, int b)> _backgroundSamples =
    <(int, int, int, int, int)>[
      (0, 0, 228, 245, 255),
      (389, 0, 237, 248, 255),
      (0, 200, 234, 247, 255),
      (389, 200, 244, 251, 255),
      (0, 420, 240, 249, 255),
      (389, 420, 249, 253, 255),
      (0, 843, 252, 254, 255),
      (389, 843, 255, 255, 255),
    ];

FakeDailyPlansRepository referenceDailyPlans() => FakeDailyPlansRepository(
  plans: <DailyPlan>[
    testPlan(1, DateTime.utc(2026, 11, 5, 9), content: '上午整理计划'),
    testPlan(2, DateTime.utc(2026, 11, 5, 10), content: '下午复盘'),
    testPlan(3, DateTime.utc(2026, 11, 5, 11), content: '整理收件箱'),
    testPlan(4, DateTime.utc(2026, 11, 5, 12), content: '准备明日安排'),
    testPlan(5, DateTime.utc(2026, 11, 5, 13), content: '晚间读书'),
  ],
);

Directory _screenshotDirectory() {
  final Directory cache = Directory(
    '${Directory.current.parent.parent.path}${Platform.pathSeparator}'
    'home-style-review',
  );
  if (cache.existsSync()) return cache;
  final Directory build = Directory(
    '${Directory.current.path}${Platform.pathSeparator}build'
    '${Platform.pathSeparator}home-render',
  )..createSync(recursive: true);
  return build;
}

Future<ui.Image> _capture(WidgetTester tester, {double pixelRatio = 1}) async {
  final RenderRepaintBoundary boundary = tester
      .renderObject<RenderRepaintBoundary>(find.byKey(homeAuditBoundaryKey));
  final ui.Image? image = await tester.runAsync<ui.Image>(
    () => boundary.toImage(pixelRatio: pixelRatio),
  );
  if (image == null) throw StateError('无法生成真实 Flutter 渲染图');
  return image;
}

Future<String> _savePng(
  WidgetTester tester,
  String name, {
  double pixelRatio = 1,
}) async {
  final ui.Image image = await _capture(tester, pixelRatio: pixelRatio);
  final ByteData? data = await tester.runAsync<ByteData?>(
    () => image.toByteData(format: ui.ImageByteFormat.png),
  );
  image.dispose();
  if (data == null) throw StateError('无法编码首页截图 $name');
  final Directory output = _screenshotDirectory();
  final File file = File('${output.path}${Platform.pathSeparator}$name.png');
  // 磁盘 IO 必须同步完成：widget 测试的 fake async 不会推进真实 Future。
  file.writeAsBytesSync(data.buffer.asUint8List(), flush: true);
  return file.path;
}

Future<List<int>> _pixelAt(
  WidgetTester tester,
  ui.Image image,
  int x,
  int y,
) async {
  final ByteData? data = await tester.runAsync<ByteData?>(
    () => image.toByteData(format: ui.ImageByteFormat.rawRgba),
  );
  if (data == null) throw StateError('无法读取渲染像素');
  final int offset = (y * image.width + x) * 4;
  final Uint8List bytes = data.buffer.asUint8List();
  return <int>[bytes[offset], bytes[offset + 1], bytes[offset + 2]];
}

void _expectNear(List<int> actual, int r, int g, int b, int x, int y) {
  expect(actual[0], closeTo(r, 1), reason: '背景 ($x,$y) R');
  expect(actual[1], closeTo(g, 1), reason: '背景 ($x,$y) G');
  expect(actual[2], closeTo(b, 1), reason: '背景 ($x,$y) B');
}

void main() {
  testWidgets('390x844 实际渲染采样并输出对照截图', (WidgetTester tester) async {
    await pumpHome(
      tester,
      viewport: const Size(390, 844),
      textScale: 1.0,
      dailyRepository: referenceDailyPlans(),
      user: testUser(name: '顾言'),
      avatarRepository: FakeAvatarRepository(),
      withDownloads: true,
    );

    final ui.Image image = await _capture(tester);
    for (final (int x, int y, int r, int g, int b) in _backgroundSamples) {
      _expectNear(await _pixelAt(tester, image, x, y), r, g, b, x, y);
    }
    image.dispose();

    final String path = await _savePng(tester, 'actual-home-greeting-light');
    expect(File(path).existsSync(), isTrue);
    expect(File(path).lengthSync(), greaterThan(1000));

    // 关键盒子几何与基线，作为渲染对照的可复核断言。
    final Rect greeting = tester.getRect(find.byType(FieldHomePage));
    expect(greeting.width, closeTo(390, .5));
    expect(greeting.height, closeTo(844, .5));
    expect(find.text('顾言，早上好'), findsOneWidget);
    expect(find.text('顾'), findsOneWidget);
    expect(find.text('+3'), findsOneWidget);
    expect(find.byKey(DailyPlansKeys.bar(1)), findsOneWidget);
    expect(find.byKey(DailyPlansKeys.bar(2)), findsOneWidget);
    expect(find.byKey(DailyPlansKeys.bar(3)), findsNothing);

    expect(tester.getRect(find.byType(HomeSummaryStrip)).top, closeTo(84, .5));
    expect(
      tester.getRect(find.byType(HomeSummaryStrip)).height,
      closeTo(126, .5),
    );
    // 三行压缩预览：首行 20 高，起点在标题基线之下。
    final Rect goalPreview = tester.getRect(find.byType(HomeGoalTile).first);
    expect(goalPreview.left, closeTo(32, .5));
    expect(goalPreview.top, closeTo(118, .5));
    expect(goalPreview.width, closeTo(142, .5));
    expect(goalPreview.height, closeTo(20, .5));
    final Rect taskPreview = tester.getRect(find.byType(HomeTaskTile).first);
    expect(taskPreview.left, closeTo(205, .5));
    expect(taskPreview.top, closeTo(118, .5));
    expect(taskPreview.width, closeTo(112, .5));
    expect(taskPreview.height, closeTo(20, .5));

    final Rect bell = tester.getRect(find.byType(NotificationBell));
    expect(bell.size, const Size(48, 48));
    expect(bell.right, lessThanOrEqualTo(374));
    expect(bell.center.dx, closeTo(348, .5));
    expect(bell.center.dy, closeTo(115, .5));

    expect(
      tester.getRect(find.byType(DailyPlansSection)).top,
      closeTo(226, .5),
    );
    expect(
      tester.getRect(find.byType(DailyPlansSection)).height,
      closeTo(602, .5),
    );
    expect(
      tester.getRect(find.byKey(DailyPlansKeys.calendar)).top,
      closeTo(226, .5),
    );
    expect(
      tester.getRect(find.byType(CalendarContinuousMonthView)).top,
      closeTo(338, .5),
    );
    expect(
      tester.getRect(find.byType(CalendarContinuousMonthView)).height,
      closeTo(490, .5),
    );
    final Finder firstWeek = find.byWidgetPredicate(
      (Widget widget) =>
          widget is CalendarMonthWeekRow &&
          widget.days.first == DateTime.utc(2026, 10, 26),
    );
    expect(firstWeek, findsOneWidget);
    expect(tester.getRect(firstWeek).top, closeTo(378, .5));
    const List<double> weekdayCenters = <double>[
      55.286,
      101.857,
      148.429,
      195,
      241.571,
      288.143,
      334.714,
    ];
    const List<String> weekdayLabels = <String>[
      '一',
      '二',
      '三',
      '四',
      '五',
      '六',
      '日',
    ];
    for (int i = 0; i < weekdayLabels.length; i++) {
      final Rect label = tester.getRect(
        find.descendant(
          of: find.byType(CalendarContinuousMonthView),
          matching: find.text(weekdayLabels[i]),
        ),
      );
      expect(label.center.dx, closeTo(weekdayCenters[i], .5));
    }
    final Rect selectedDate = tester.getRect(
      find.descendant(
        of: find.byWidgetPredicate(
          (Widget widget) =>
              widget is CalendarMonthWeekRow &&
              widget.days.first == DateTime.utc(2026, 11, 2),
        ),
        matching: find.text('5'),
      ),
    );
    expect(selectedDate.center.dx, closeTo(195, .5));
    expect(find.textContaining('张伟'), findsNothing);
  });

  testWidgets('390x844 1.0 dense 与 dark 实际截图', (WidgetTester tester) async {
    await pumpHome(
      tester,
      viewport: const Size(390, 844),
      textScale: 1.0,
      dailyRepository: referenceDailyPlans(),
      user: testUser(name: '顾言'),
      avatarRepository: FakeAvatarRepository(),
      withDownloads: true,
    );
    expect(await _savePng(tester, 'actual-home-greeting-dense'), isNotEmpty);
    expect(tester.takeException(), isNull);

    await pumpHome(
      tester,
      viewport: const Size(390, 844),
      brightness: Brightness.dark,
      dailyRepository: referenceDailyPlans(),
      user: testUser(name: '顾言'),
      avatarRepository: FakeAvatarRepository(),
      withDownloads: true,
    );
    expect(await _savePng(tester, 'actual-home-greeting-dark'), isNotEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('390x844 大字实际截图', (WidgetTester tester) async {
    await pumpHome(
      tester,
      viewport: const Size(390, 844),
      textScale: 1.3,
      dailyRepository: referenceDailyPlans(),
      user: testUser(name: '顾言'),
      avatarRepository: FakeAvatarRepository(),
      withDownloads: true,
    );
    expect(await _savePng(tester, 'actual-home-greeting-large'), isNotEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('360x800 1.3 窄屏实际截图', (WidgetTester tester) async {
    await pumpHome(
      tester,
      viewport: const Size(360, 800),
      textScale: 1.3,
      dailyRepository: referenceDailyPlans(),
      user: testUser(name: '顾言'),
      avatarRepository: FakeAvatarRepository(),
      withDownloads: true,
    );
    expect(await _savePng(tester, 'actual-home-greeting-narrow'), isNotEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('320x640 1.3 标题与铃铛不重叠且无溢出', (WidgetTester tester) async {
    await pumpHome(
      tester,
      viewport: const Size(320, 640),
      textScale: 1.3,
      dailyRepository: referenceDailyPlans(),
      user: testUser(name: '顾言'),
      avatarRepository: FakeAvatarRepository(),
      withDownloads: true,
    );
    final Rect rightTitle = tester.getRect(find.text('任务看板'));
    final Rect bell = tester.getRect(find.byType(NotificationBell));
    debugPrint('320 right title: $rightTitle bell: $bell');
    expect(rightTitle.overlaps(bell), isFalse);
    expect(bell.right, lessThanOrEqualTo(304));
    expect(find.byKey(DailyPlansKeys.calendar), findsOneWidget);
    expect(find.text('每日事项'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
