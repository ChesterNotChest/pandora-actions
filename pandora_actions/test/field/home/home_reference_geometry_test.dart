import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/page_header.dart';
import 'package:pandora_actions/core/ui/task_status.dart';
import 'package:pandora_actions/field/features/calendar/calendar_continuous_month_view.dart';
import 'package:pandora_actions/field/features/calendar/calendar_month_view.dart';
import 'package:pandora_actions/field/features/daily_plans/daily_plan_models.dart';
import 'package:pandora_actions/field/features/home/home_greeting_header.dart';
import 'package:pandora_actions/field/features/home/home_grid.dart';
import 'package:pandora_actions/field/features/home/home_models.dart';
import 'package:pandora_actions/field/features/home/home_tiles.dart';
import 'package:pandora_actions/field/features/notifications/notification_bell.dart';
import 'package:pandora_actions/field/pages/field_home_page.dart';

import '../../support/avatar_test_support.dart';
import '../daily_plans/support.dart';
import 'home_test_support.dart';

Finder _weekRow(DateTime firstDay) => find.byWidgetPredicate(
  (Widget widget) =>
      widget is CalendarMonthWeekRow && widget.days.first == firstDay,
);

double _baseline(WidgetTester tester, Finder finder) {
  final Finder baseline = find
      .ancestor(of: finder, matching: find.byType(Baseline))
      .first;
  return tester.getRect(baseline).top +
      tester.widget<Baseline>(baseline).baseline;
}

TextStyle _style(WidgetTester tester, Finder finder) =>
    tester.widget<Text>(finder).style!;

BoxDecoration _decoration(WidgetTester tester, Finder root) {
  final Finder box = find
      .descendant(of: root, matching: find.byType(DecoratedBox))
      .first;
  return tester.widget<DecoratedBox>(box).decoration as BoxDecoration;
}

double _contrast(Color a, Color b) {
  final double la = a.computeLuminance();
  final double lb = b.computeLuminance();
  final double lighter = math.max(la, lb);
  final double darker = math.min(la, lb);
  return (lighter + .05) / (darker + .05);
}

HomeTaskSummary _taggedTask(String id, {String? tag}) => HomeTaskSummary(
  id: id,
  title: '任务 $id',
  status: TaskStatus.ongoing,
  dueAt: DateTime.utc(2026, 11, 8),
  tagColorHex: tag,
);

FakeDailyPlansRepository _fivePlans() => FakeDailyPlansRepository(
  plans: <DailyPlan>[
    testPlan(1, DateTime.utc(2026, 11, 5, 9), content: '上午整理计划'),
    testPlan(2, DateTime.utc(2026, 11, 5, 10), content: '下午复盘'),
    testPlan(3, DateTime.utc(2026, 11, 5, 11), content: '整理收件箱'),
    testPlan(4, DateTime.utc(2026, 11, 5, 12), content: '准备明日安排'),
    testPlan(5, DateTime.utc(2026, 11, 5, 13), content: '晚间读书'),
  ],
);

void main() {
  testWidgets('390x844 首页问候-摘要-每日事项三段几何', (WidgetTester tester) async {
    await pumpHome(
      tester,
      user: testUser(name: '顾言'),
      avatarRepository: FakeAvatarRepository(),
      withDownloads: true,
    );

    expect(find.byType(PageHeader), findsNothing);
    expect(
      tester.getRect(find.byType(FieldHomePage)),
      const Rect.fromLTWH(0, 0, 390, 844),
    );
    expect(
      tester.getRect(find.byType(HomeGreetingHeader)),
      const Rect.fromLTWH(16, 0, 358, 84),
    );
    expect(
      tester.getRect(find.byType(HomeSummaryStrip)),
      const Rect.fromLTWH(16, 84, 358, 126),
    );
    expect(
      tester.getRect(find.byKey(DailyPlansKeys.calendar)),
      const Rect.fromLTWH(16, 226, 358, 602),
    );
    expect(
      tester.getRect(find.byType(CalendarContinuousMonthView)),
      const Rect.fromLTWH(16, 338, 358, 490),
    );
    expect(tester.getRect(_weekRow(DateTime.utc(2026, 10, 26))).top, 378);
    expect(find.text('每日事项'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('390x844 摘要卡内部几何与右标题双行', (WidgetTester tester) async {
    await pumpHome(tester, user: testUser(name: '顾言'), withDownloads: true);

    final Rect divider = tester.getRect(
      find.byKey(HomeSummaryStrip.goalsDividerKey),
    );
    expect(divider.left, closeTo(190, .5));
    expect(divider.top, closeTo(100, .5));
    expect(divider.height, closeTo(94, .5));

    final Finder leftTitle = find.text('事件纪');
    final Finder rightTitle = find.text('任务看板');
    expect(tester.getRect(leftTitle).left, closeTo(32, .5));
    expect(tester.getRect(rightTitle).left, closeTo(205, .5));
    expect(_style(tester, leftTitle).fontSize, 17);
    expect(_style(tester, leftTitle).fontWeight, FontWeight.w600);
    expect(_baseline(tester, leftTitle), closeTo(112, .5));
    expect(_baseline(tester, rightTitle), closeTo(112, .5));
    expect(_style(tester, rightTitle).height, closeTo(24 / 17, .001));
    expect(tester.widget<Text>(rightTitle).maxLines, 2);

    // 三行压缩预览：行高 20、基线 15、字号 12.5，126 高的卡片不变。
    expect(
      tester.getRect(find.byType(HomeGoalTile)),
      const Rect.fromLTWH(32, 118, 142, 20),
    );
    expect(
      tester.getRect(find.byType(HomeTaskTile)),
      const Rect.fromLTWH(205, 118, 112, 20),
    );
    expect(_baseline(tester, find.text('目标 g1')), closeTo(133, .5));
    expect(_baseline(tester, find.text('任务 t1')), closeTo(133, .5));
    expect(_style(tester, find.text('目标 g1')).fontSize, 12.5);
    expect(_style(tester, find.text('任务 t1')).fontSize, 12.5);

    final Rect bell = tester.getRect(find.byType(NotificationBell));
    expect(bell.size, const Size(48, 48));
    expect(bell.center.dx, closeTo(350, .5));
    expect(bell.center.dy, closeTo(39, .5));
    final Rect summary = tester.getRect(find.byType(HomeSummaryStrip));
    final Rect header = tester.getRect(find.byType(HomeGreetingHeader));
    expect(header.contains(bell.center), isTrue);
    expect(bell.bottom, lessThanOrEqualTo(summary.top));
  });

  testWidgets('390x844 关键文本字号字重与基线', (WidgetTester tester) async {
    await pumpHome(
      tester,
      user: testUser(name: '顾言'),
      avatarRepository: FakeAvatarRepository(),
      dailyRepository: _fivePlans(),
      withDownloads: true,
    );

    final Finder name = find.byKey(HomeGreetingHeader.nameKey);
    expect(_style(tester, name).fontSize, 23);
    expect(_style(tester, name).fontWeight, FontWeight.w600);
    expect(_baseline(tester, name), closeTo(46, .5));

    expect(_style(tester, find.text('每日事项')).fontSize, 22);
    expect(_style(tester, find.text('每日事项')).fontWeight, FontWeight.w700);
    expect(_baseline(tester, find.text('每日事项')), closeTo(264, .5));
    expect(_style(tester, find.text('仅自己可见')).fontSize, 12);
    expect(_style(tester, find.text('仅自己可见')).fontWeight, FontWeight.w400);
    expect(_baseline(tester, find.text('仅自己可见')), closeTo(288, .5));
    expect(_style(tester, find.text('2026.11')).fontSize, 23);
    expect(_baseline(tester, find.text('2026.11')), closeTo(332, .5));

    for (final String label in <String>['一', '二', '三', '四', '五', '六', '日']) {
      final Finder weekday = find.descendant(
        of: find.byType(CalendarContinuousMonthView),
        matching: find.text(label),
      );
      expect(_style(tester, weekday).fontSize, 13);
      expect(_style(tester, weekday).fontWeight, FontWeight.w600);
      expect(_baseline(tester, weekday), closeTo(364, .5));
    }

    final Finder date26 = find.descendant(
      of: _weekRow(DateTime.utc(2026, 10, 26)),
      matching: find.text('26'),
    );
    final Finder date5 = find.descendant(
      of: _weekRow(DateTime.utc(2026, 11, 2)),
      matching: find.text('5'),
    );
    expect(_style(tester, date26).fontSize, 16);
    expect(_style(tester, date26).fontWeight, FontWeight.w400);
    expect(_baseline(tester, date26), closeTo(404, .5));
    expect(_style(tester, date5).fontSize, 16);
    expect(_style(tester, date5).fontWeight, FontWeight.w600);
    expect(_baseline(tester, date5), closeTo(536, .5));

    final Finder item = find.text('上午整理计划');
    expect(_style(tester, item).fontSize, 11.5);
    expect(_style(tester, item).fontWeight, FontWeight.w400);
    expect(_style(tester, find.text('+3')).fontSize, 12);
    expect(_style(tester, find.text('+3')).fontWeight, FontWeight.w600);
  });

  testWidgets('390x844 参考颜色令牌与 NotoSansSC', (WidgetTester tester) async {
    await pumpHome(tester, withDownloads: true);
    final HomePalette palette = HomePalette.light;
    expect(palette.card, const Color(0xE8FFFFFF));
    expect(palette.cardBorder, const Color(0xFFADB5B5));
    expect(palette.ink, const Color(0xFF303A3A));
    expect(palette.inkMuted, const Color(0xFF737C7B));
    expect(palette.inkFaint, const Color(0xFF89908F));
    expect(palette.rule, const Color(0xFFCCD2D2));
    expect(palette.itemFill, const Color(0xFFEDF0ED));
    expect(palette.itemBorder, const Color(0xFFDBE0DB));
    expect(palette.accent, const Color(0xFFFFDDA2));
    expect(palette.taskPreviewNoTag, const Color(0xFFE6EAE6));
    expect(palette.plusPill, const Color(0xFFF5E7CC));
    expect(AppTheme.fontFamily, 'NotoSansSC');
    expect(_style(tester, find.text('每日事项')).fontFamily, 'NotoSansSC');
    expect(find.byType(Image), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('真实标签优先且无标签首页#E6EAE6全局#E5E8E5', (WidgetTester tester) async {
    await pumpHome(
      tester,
      repository: TestHomeRepository()
        ..companyTasks = <HomeTaskSummary>[
          _taggedTask('tagged', tag: '#FF8800'),
        ],
      withDownloads: true,
    );
    final BoxDecoration tagged = _decoration(tester, find.byType(HomeTaskTile));
    expect(tagged.color, const Color(0xFFFF8800));
    expect(tagged.color, isNot(const Color(0xFFE6EAE6)));

    await pumpHome(
      tester,
      repository: TestHomeRepository()
        ..companyTasks = <HomeTaskSummary>[_taggedTask('plain')],
      withDownloads: true,
    );
    final BoxDecoration plain = _decoration(tester, find.byType(HomeTaskTile));
    expect(plain.color, const Color(0xFFE6EAE6));
    expect(AppColors.fieldLight.tagTint(null), const Color(0xFFE5E8E5));
    expect(plain.color, isNot(AppColors.fieldLight.tagTint(null)));
  });

  testWidgets('目标预览仅描边无填充', (WidgetTester tester) async {
    await pumpHome(tester, withDownloads: true);
    final BoxDecoration goal = _decoration(tester, find.byType(HomeGoalTile));
    expect(goal.color, isNull);
    expect(goal.border, isNotNull);
    expect(goal.border!.top.color, HomePalette.light.taskPreviewBorder);
    expect(goal.border!.top.width, HomePalette.previewBorderWidth);
    expect(goal.borderRadius, BorderRadius.circular(8));
  });

  testWidgets('摘要每栏最多三行预览，溢出计数为总数减三', (WidgetTester tester) async {
    final TestHomeRepository repository = TestHomeRepository()
      ..goals = <HomeGoalSummary>[
        for (int i = 1; i <= 5; i++) HomeGoalSummary(id: 'g$i', text: '目标 $i'),
      ]
      ..companyTasks = <HomeTaskSummary>[
        for (int i = 1; i <= 2; i++) _taggedTask('t$i'),
      ];
    await pumpHome(tester, repository: repository, withDownloads: true);

    final Finder goals = find.byType(HomeGoalTile);
    expect(goals, findsNWidgets(HomeSummaryStrip.previewLimit));
    final Finder overflow = find.byKey(const Key('home-overflow-label'));
    expect(overflow, findsOneWidget);
    expect(tester.widget<Text>(overflow).data, '+2');
    // 溢出计数在第三行之下，不与预览行重叠。
    expect(
      tester.getRect(overflow).top,
      greaterThan(tester.getRect(goals.at(2)).bottom),
    );
    // 任务看板只有两条：全部显示，不出现第二个溢出计数。
    expect(find.byType(HomeTaskTile), findsNWidgets(2));
    expect(overflow, findsOneWidget);
  });

  testWidgets('首页#737C7B/#89908F有界对比例外与完整语义', (WidgetTester tester) async {
    await pumpHome(tester, withDownloads: true);
    final Color card = Color.alphaBlend(
      HomePalette.light.card,
      HomePalette.light.backgroundMid,
    );
    expect(_contrast(HomePalette.light.inkMuted, card), closeTo(4.28, .1));
    expect(_contrast(HomePalette.light.inkFaint, card), closeTo(3.25, .1));
    expect(
      _style(tester, find.text('仅自己可见')).color,
      HomePalette.light.inkMuted,
    );
    final Finder date26 = find.descendant(
      of: _weekRow(DateTime.utc(2026, 10, 26)),
      matching: find.text('26'),
    );
    expect(_style(tester, date26).color, HomePalette.light.inkFaint);
    expect(find.text('仅自己可见'), findsOneWidget);
    expect(date26, findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('首页局部半径字级与52%渐变', (WidgetTester tester) async {
    await pumpHome(tester, withDownloads: true);
    final Rect summary = tester.getRect(find.byType(HomeSummaryStrip));
    final Finder dailyFinder = find.byKey(DailyPlansKeys.calendar);
    final Rect daily = tester.getRect(dailyFinder);
    final BoxDecoration summaryDecoration = _decoration(
      tester,
      find.byType(HomeSummaryStrip),
    );
    final BoxDecoration dailyDecoration =
        tester.widget<DecoratedBox>(dailyFinder).decoration as BoxDecoration;
    expect(summaryDecoration.borderRadius, BorderRadius.circular(23));
    expect(dailyDecoration.borderRadius, BorderRadius.circular(25));
    expect(summary.height, 126);
    expect(daily.height, 602);
    expect(
      HomePalette.gradientEndFor(const Size(390, 844)).dx,
      closeTo(455.98464, .01),
    );
    expect(
      HomePalette.gradientEndFor(const Size(390, 844)).dy,
      closeTo(602.01087, .01),
    );
    final HomeBackgroundGradient gradient =
        HomePalette.light.backgroundGradient as HomeBackgroundGradient;
    expect(gradient.start, const Color(0xFFE4F5FF));
    expect(gradient.mid, const Color(0xFFF3FAFF));
    expect(gradient.end, const Color(0xFFFFFFFF));
    expect(AppRadius.card, 20);
  });

  testWidgets('非首页不读取HomePalette且全局档位不变', (WidgetTester tester) async {
    expect(AppRadius.card, 20);
    expect(AppDims.sectionSize, 20);
    expect(AppDims.bodySize, 16);
    expect(AppColors.fieldLight.tagTint(null), const Color(0xFFE5E8E5));
    expect(AppTheme.light().scaffoldBackgroundColor, AppPalette.paperLight);
    expect(AppColors.light.isFieldLight, isFalse);
  });

  testWidgets('长内容与加载态仍保持126高', (WidgetTester tester) async {
    await pumpHome(
      tester,
      repository: TestHomeRepository()
        ..goals = <HomeGoalSummary>[
          HomeGoalSummary(id: 'long', text: '很长的公司目标文本' * 30),
        ]
        ..companyTasks = <HomeTaskSummary>[
          HomeTaskSummary(
            id: 'long-task',
            title: '很长的公司任务文本' * 30,
            status: TaskStatus.ongoing,
          ),
        ],
      withDownloads: true,
    );
    expect(tester.getRect(find.byType(HomeSummaryStrip)).height, 126);

    final TestHomeRepository loading = TestHomeRepository()
      ..goalsGate = Completer<List<HomeGoalSummary>>()
      ..companyTasksGate = Completer<List<HomeTaskSummary>>();
    await pumpHome(tester, repository: loading);
    expect(tester.getRect(find.byType(HomeSummaryStrip)).height, 126);
    loading.goalsGate!.complete(const <HomeGoalSummary>[]);
    loading.companyTasksGate!.complete(const <HomeTaskSummary>[]);
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('360x800 与 320x640 大字三段顺序和剩余高度', (WidgetTester tester) async {
    for (final Size size in <Size>[
      const Size(360, 800),
      const Size(320, 640),
    ]) {
      await pumpHome(
        tester,
        viewport: size,
        textScale: 1.3,
        withDownloads: true,
      );
      final Rect greeting = tester.getRect(find.byType(HomeGreetingHeader));
      final Rect summary = tester.getRect(find.byType(HomeSummaryStrip));
      final Rect daily = tester.getRect(find.byKey(DailyPlansKeys.calendar));
      expect(greeting.height, closeTo(84 * 1.3, .5), reason: '$size');
      expect(summary.top, closeTo(84 * 1.3, .5), reason: '$size');
      expect(summary.height, closeTo(126 * 1.3, .5), reason: '$size');
      expect(daily.top, closeTo(226 * 1.3, .5), reason: '$size');
      expect(daily.bottom, closeTo(size.height - 16, .5), reason: '$size');
      expect(daily.top, greaterThanOrEqualTo(summary.bottom), reason: '$size');
      expect(tester.takeException(), isNull, reason: '$size');
    }
  });

  testWidgets('360x800 1.3 深色三段无溢出且日历可滚动', (WidgetTester tester) async {
    await pumpHome(
      tester,
      viewport: const Size(360, 800),
      textScale: 1.3,
      brightness: Brightness.dark,
      withDownloads: true,
    );
    expect(find.byKey(DailyPlansKeys.calendar), findsOneWidget);
    expect(find.text('每日事项'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.drag(
      find.byType(CalendarContinuousMonthView),
      const Offset(0, -120),
    );
    await tester.pump(const Duration(milliseconds: 250));
    expect(tester.takeException(), isNull);
  });
}
