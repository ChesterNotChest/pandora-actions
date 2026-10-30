/// 参考图主体结构的真实 Flutter 视觉回归：七列日期轴 + 紧凑小时轴 +
/// 按真实业务时刻定位的浅色时间块。
///
/// 本轮只盯参考图中可迁移的主体：日期列尽可能宽、小时刻度只占必要宽度、
/// 名称按整列宽度自然换行、块轮廓与内边距克制。不引入会员、广告、底部栏目
/// 或任何参考图中的业务文案。
library;

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/calendar/calendar_metrics.dart';
import 'package:pandora_actions/field/features/calendar/calendar_models.dart';

import 'calendar_test_support.dart';
import 'calendar_visual_support.dart';

/// 2026.10.12 周一 — 2026.10.18 周日；今天周日，所选周四。
final DateTime _today = visualDate(2026, 10, 18);
final DateTime _selected = visualDate(2026, 10, 15);

DateTime _at(int day, int hour, [int minute = 0]) =>
    DateTime.utc(2026, 10, day, hour, minute);

CalendarTask _task(
  String id,
  String title,
  int day,
  int hour,
  int minute,
  int endHour,
  int endMinute, {
  TaskStatus status = TaskStatus.ongoing,
}) => calendarTask(
  id,
  title,
  _at(day, hour, minute),
  end: _at(day, endHour, endMinute),
  status: status,
  createdAt: DateTime.utc(2026, 10, 1),
);

/// 连续整日任务：从 startDay 00:00 到 endDayExclusive 00:00。
CalendarTask _fullDayTask(
  String id,
  String title,
  int startDay,
  int endDayExclusive, {
  TaskStatus status = TaskStatus.ongoing,
}) => calendarTask(
  id,
  title,
  _at(startDay, 0),
  end: _at(endDayExclusive, 0),
  status: status,
  createdAt: DateTime.utc(2026, 10, 1),
);

/// 06:00–13:00 的真实分布：早餐、专注块、会议、重叠、午休与长名称。
///
/// 最早可见片段为 06:00，因此首屏对齐 06:00；不再被 00:00 或 05:00 的
/// 旧夹具拉走，也不需要靠扩大空档来“显得宽松”。
List<CalendarTask> _referenceWeekTasks() {
  return <CalendarTask>[
    _task(
      'ref-mon-breakfast',
      '早餐与浏览当日新闻',
      12,
      6,
      0,
      7,
      0,
      status: TaskStatus.ongoing,
    ),
    _task(
      'ref-mon-focus',
      '专注工作：处理本周最重要任务',
      12,
      9,
      0,
      10,
      30,
      status: TaskStatus.pendingReview,
    ),
    _task(
      'ref-mon-lunch',
      '午餐 & 午休',
      12,
      12,
      0,
      13,
      0,
      status: TaskStatus.closed,
    ),
    _task(
      'ref-tue-breakfast',
      '早餐 & 浏览当日新闻',
      13,
      6,
      0,
      7,
      0,
      status: TaskStatus.ongoing,
    ),
    _task(
      'ref-tue-focus',
      '深度工作：专注项目，避免打扰',
      13,
      9,
      0,
      10,
      30,
      status: TaskStatus.pendingReview,
    ),
    _task(
      'ref-tue-lunch',
      '午餐 & 午休',
      13,
      12,
      0,
      13,
      0,
      status: TaskStatus.closed,
    ),
    _task(
      'ref-wed-breakfast',
      '早餐 & 浏览当日新闻',
      14,
      6,
      0,
      7,
      0,
      status: TaskStatus.ongoing,
    ),
    _fullDayTask(
      'ref-all-day-workshop',
      '跨部门全天工作坊',
      14,
      16,
      status: TaskStatus.pendingReview,
    ),
    _fullDayTask(
      'ref-all-day-audit',
      '季度合规检查',
      15,
      17,
      status: TaskStatus.closed,
    ),
    _fullDayTask(
      'ref-all-day-summit',
      '全员安全培训',
      15,
      17,
      status: TaskStatus.ongoing,
    ),
    _task(
      'ref-wed-meeting',
      '部门周会',
      14,
      9,
      0,
      10,
      0,
      status: TaskStatus.pendingReview,
    ),
    _task(
      'ref-wed-cross-team',
      '与跨部门同事讨论项目方案',
      14,
      10,
      0,
      11,
      30,
      status: TaskStatus.ongoing,
    ),
    _task(
      'ref-wed-plan',
      '规划下周初步安排',
      14,
      11,
      30,
      12,
      0,
      status: TaskStatus.closed,
    ),
    _task(
      'ref-wed-lunch',
      '午餐 & 午休',
      14,
      12,
      0,
      13,
      0,
      status: TaskStatus.closed,
    ),
    _task(
      'ref-thu-breakfast',
      '早餐 & 浏览当日新闻',
      15,
      6,
      0,
      7,
      0,
      status: TaskStatus.ongoing,
    ),
    _task(
      'ref-thu-review',
      '上午需求评审与方案确认',
      15,
      9,
      0,
      10,
      30,
      status: TaskStatus.ongoing,
    ),
    _task(
      'ref-thu-client',
      '客户方案确认',
      15,
      10,
      0,
      11,
      0,
      status: TaskStatus.rejected,
    ),
    _task(
      'ref-thu-personal',
      '处理个人事务',
      15,
      11,
      0,
      12,
      0,
      status: TaskStatus.ongoing,
    ),
    _task(
      'ref-thu-lunch',
      '午餐 & 午休',
      15,
      12,
      0,
      13,
      0,
      status: TaskStatus.closed,
    ),
    _task(
      'ref-fri-breakfast',
      '早餐 & 浏览当日新闻',
      16,
      6,
      0,
      7,
      0,
      status: TaskStatus.ongoing,
    ),
    _task(
      'ref-fri-meeting',
      '部门周会',
      16,
      9,
      0,
      10,
      0,
      status: TaskStatus.pendingReview,
    ),
    _task(
      'ref-fri-cross-team',
      '与跨部门同事讨论项目方案',
      16,
      9,
      30,
      11,
      0,
      status: TaskStatus.ongoing,
    ),
    _task(
      'ref-fri-lunch',
      '午餐 & 午休',
      16,
      12,
      0,
      13,
      0,
      status: TaskStatus.closed,
    ),
    _task(
      'ref-sat-shopping',
      '超市采购（下周物资）',
      17,
      9,
      0,
      10,
      30,
      status: TaskStatus.closed,
    ),
    _task(
      'ref-sat-sleep',
      '睡得自然醒',
      17,
      10,
      30,
      12,
      0,
      status: TaskStatus.ongoing,
    ),
    _task(
      'ref-sat-lunch',
      '午餐 & 午休',
      17,
      12,
      0,
      13,
      0,
      status: TaskStatus.closed,
    ),
    _task(
      'ref-sun-breakfast',
      '早餐 & 浏览当日新闻',
      18,
      6,
      0,
      7,
      0,
      status: TaskStatus.ongoing,
    ),
    _task(
      'ref-sun-personal',
      '处理个人事务',
      18,
      9,
      0,
      10,
      30,
      status: TaskStatus.ongoing,
    ),
    _task(
      'ref-sun-walk',
      '运动与散步',
      18,
      10,
      0,
      11,
      30,
      status: TaskStatus.pendingReview,
    ),
    _task(
      'ref-sun-lunch',
      '午餐 & 午休',
      18,
      12,
      0,
      13,
      0,
      status: TaskStatus.closed,
    ),
  ];
}

List<CalendarTask> _referenceDefaultSevenTasks() => <CalendarTask>[
  for (final CalendarTask task in _referenceWeekTasks())
    if (task.start.hour >= 7) task,
];

Future<void> _openWeek(WidgetTester tester, DateTime day) async {
  final Finder cell = find.byKey(CalendarKeys.dayCell(day));
  await tester.ensureVisible(cell);
  final Rect rect = tester.getRect(cell);
  await tester.tapAt(rect.topLeft + const Offset(8, 8));
  await settleCalendarVisual(tester);
  await tester.pump(const Duration(milliseconds: 200));
  await tester.pump();
  expect(find.byKey(CalendarKeys.weekStack), findsOneWidget);
}

/// 读取整页截图在 [point] 处的像素，用于断言泳道背景没有被逐小时网格线打断。
Future<Color> _pixelAt(
  WidgetTester tester,
  GlobalKey captureKey,
  Offset point,
) async {
  final RenderObject? renderObject = captureKey.currentContext
      ?.findRenderObject();
  if (renderObject is! RenderRepaintBoundary) {
    throw StateError('截图根节点不是 RepaintBoundary');
  }
  late Color color;
  await tester.runAsync(() async {
    final ui.Image image = await renderObject.toImage(pixelRatio: 1);
    try {
      final ByteData? data = await image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      );
      if (data == null) throw StateError('读取截图像素失败');
      final Uint8List bytes = data.buffer.asUint8List();
      final int x = point.dx.round().clamp(0, image.width - 1);
      final int y = point.dy.round().clamp(0, image.height - 1);
      final int offset = (y * image.width + x) * 4;
      color = Color.fromARGB(
        bytes[offset + 3],
        bytes[offset],
        bytes[offset + 1],
        bytes[offset + 2],
      );
    } finally {
      image.dispose();
    }
  });
  return color;
}

void main() {
  setUpAll(loadNotoSansScForTests);

  group('参考图主体：紧凑小时轴与全宽七列', () {
    testWidgets('weekReference_compactHourLabels_leaveWidthToDateColumns', (
      WidgetTester tester,
    ) async {
      await pumpCalendarVisual(
        tester,
        config: CalendarVisualConfig(
          size: const Size(390, 844),
          dark: false,
          textScale: 1.3,
          businessToday: _today,
        ),
        repository: FakeCalendarRepository(_referenceWeekTasks()),
      );
      await _openWeek(tester, _selected);

      final Finder ruler = find.byKey(CalendarKeys.weekHourRuler);
      expect(ruler, findsOneWidget);
      // 可见刻度只画两位小时，完整 HH:00 留给语义与读屏。
      for (int hour = 0; hour < 24; hour++) {
        expect(
          find.descendant(
            of: ruler,
            matching: find.text(hour.toString().padLeft(2, '0')),
          ),
          findsOneWidget,
          reason: '小时轴缺少两位小时 $hour',
        );
      }
      expect(
        find.descendant(of: ruler, matching: find.textContaining(':')),
        findsNothing,
        reason: '小时轴不再绘制 00:00 这类五字符刻度',
      );

      final SemanticsHandle handle = tester.ensureSemantics();
      expect(
        find.bySemanticsLabel('07:00'),
        findsOneWidget,
        reason: '视觉压缩后完整时刻仍可由读屏取得',
      );
      handle.dispose();

      await disposeCalendarPage(tester);
    });

    testWidgets('weekReference_fullWidthSevenColumns_360And390', (
      WidgetTester tester,
    ) async {
      for (final double width in <double>[360, 390]) {
        await pumpCalendarVisual(
          tester,
          config: CalendarVisualConfig(
            size: Size(width, width == 360 ? 800 : 844),
            dark: false,
            textScale: 1.3,
            businessToday: _today,
          ),
          repository: FakeCalendarRepository(_referenceWeekTasks()),
        );
        await _openWeek(tester, _selected);

        final BuildContext context = tester.element(
          find.byKey(CalendarKeys.weekTimeScroll),
        );
        expect(
          CalendarMetrics.weekGutterWidth(context),
          lessThanOrEqualTo(46),
          reason: '$width 宽的小时轴与「全天」标签只保留必要左侧栏宽',
        );

        final Rect axis = tester.getRect(find.byKey(CalendarKeys.weekAxis));
        expect(axis.left, lessThanOrEqualTo(0.5), reason: '正文不再让页边距吃列宽');
        expect(axis.width, closeTo(width, 0.5), reason: '日期轴铺满正文可用宽度');

        final Rect column = tester.getRect(
          find.byKey(CalendarKeys.weekDayColumn(_selected)),
        );
        expect(
          column.width,
          greaterThanOrEqualTo(width == 360 ? 45 : 49),
          reason: '$width 宽、1.3 字号下七列仍等分到最大宽度',
        );

        await disposeCalendarPage(tester);
      }
    });
    testWidgets('weekReference_hourLaneHeight_matchesReference', (
      WidgetTester tester,
    ) async {
      for (final double textScale in <double>[1.0, 1.3]) {
        await pumpCalendarVisual(
          tester,
          config: CalendarVisualConfig(
            size: const Size(390, 844),
            dark: false,
            textScale: textScale,
            businessToday: _today,
          ),
          repository: FakeCalendarRepository(_referenceWeekTasks()),
        );
        await _openWeek(tester, _selected);
        final double hourHeight = CalendarMetrics.weekHourHeight(
          tester.element(find.byKey(CalendarKeys.weekTimeScroll)),
        );
        expect(
          hourHeight / textScale,
          closeTo(36, 0.01),
          reason: '一小时泳道纵向高度采用设计值 36dp，随 textScaler 缩放',
        );
        await disposeCalendarPage(tester);
      }
    });

    testWidgets('weekReference_noHourGridLines_leaveCleanSwimlanes', (
      WidgetTester tester,
    ) async {
      final GlobalKey captureKey = await pumpCalendarVisual(
        tester,
        config: CalendarVisualConfig(
          size: const Size(390, 844),
          dark: false,
          textScale: 1,
          businessToday: _today,
        ),
        repository: FakeCalendarRepository(_referenceWeekTasks()),
      );
      await _openWeek(tester, _selected);

      final Finder scrollFinder = find.byKey(CalendarKeys.weekTimeScroll);
      final Rect viewport = tester.getRect(scrollFinder);
      final SingleChildScrollView scroll = tester.widget<SingleChildScrollView>(
        scrollFinder,
      );
      final BuildContext context = tester.element(scrollFinder);
      final double hourHeight = CalendarMetrics.weekHourHeight(context);
      final double gutter = CalendarMetrics.weekGutterWidth(context);
      final double dayWidth = (viewport.width - gutter) / 7;
      // 周日 08:00 是空泳道；此时时间刻度仍是 08，但不应出现横贯七列的格线。
      final double y =
          viewport.top + 8 * hourHeight - scroll.controller!.offset;
      final double x = viewport.left + gutter + dayWidth * 6.5;
      expect(y, greaterThan(viewport.top + 4));
      expect(y, lessThan(viewport.bottom - 4));

      for (int delta = -1; delta <= 1; delta++) {
        final Color pixel = await _pixelAt(
          tester,
          captureKey,
          Offset(x, y + delta),
        );
        expect(
          pixel,
          AppColors.light.paper,
          reason: '08:00 处不应再绘制横贯日期列的深色小时格线',
        );
      }
      await disposeCalendarPage(tester);
    });

    testWidgets('weekReference_weekBlockIsPlainRectangularFill', (
      WidgetTester tester,
    ) async {
      await pumpCalendarVisual(
        tester,
        config: CalendarVisualConfig(
          size: const Size(390, 844),
          dark: false,
          textScale: 1.3,
          businessToday: _today,
        ),
        repository: FakeCalendarRepository(_referenceWeekTasks()),
      );
      await _openWeek(tester, _selected);

      final Finder block = find.byKey(
        CalendarKeys.weekSegment('ref-thu-review', _selected),
      );
      final DecoratedBox box = tester.widget<DecoratedBox>(
        find.descendant(of: block, matching: find.byType(DecoratedBox)).first,
      );
      final BoxDecoration decoration = box.decoration as BoxDecoration;
      expect(decoration.border, isNull, reason: '时间块只用浅色矩形填充，不再画通用描边');
      expect(decoration.borderRadius, isNull, reason: '时间块不再引用通用圆角');
      expect(
        decoration.color,
        AppColors.light.taskTint(TaskStatus.ongoing),
        reason: '状态底色仍沿用既有低饱和 taskTint',
      );

      await disposeCalendarPage(tester);
    });
  });

  group('参考图主体：克制块轮廓与名称让宽', () {
    testWidgets('weekReference_continuationMarkDoesNotConsumeNameWidth', (
      WidgetTester tester,
    ) async {
      final DateTime monday = visualDate(2026, 10, 12);
      await pumpCalendarVisual(
        tester,
        config: CalendarVisualConfig(
          size: const Size(390, 844),
          dark: false,
          textScale: 1.3,
          businessToday: _today,
        ),
        repository: FakeCalendarRepository(<CalendarTask>[
          calendarTask(
            'ref-handover',
            '跨周发布值守与故障处理',
            DateTime.utc(2026, 10, 11, 20),
            end: _at(12, 9, 30),
            status: TaskStatus.rejected,
          ),
        ]),
      );
      await _openWeek(tester, monday);

      final Finder block = find.byKey(
        CalendarKeys.weekSegment('ref-handover', monday),
      );
      expect(block, findsOneWidget);
      expect(
        find.descendant(of: block, matching: find.byType(PaperIcon)),
        findsNothing,
        reason: '续接标记贴在块边缘，不再用内嵌箭头挤占名称宽度',
      );
      final Finder title = find
          .descendant(of: block, matching: find.byType(Text))
          .first;
      final Rect blockRect = tester.getRect(block);
      final Rect textRect = tester.getRect(title);
      expect(
        textRect.width,
        greaterThanOrEqualTo(blockRect.width - 6),
        reason: '块的可用宽度几乎全部留给名称',
      );

      final SemanticsHandle handle = tester.ensureSemantics();
      expect(
        tester.getSemantics(block).label,
        contains('从上一周延续'),
        reason: '压缩的是视觉箭头，不是续接语义',
      );
      handle.dispose();

      await disposeCalendarPage(tester);
    });
  });

  group('参考图主体截图 · 06:00–13:00 真实分布', () {
    const String outputDir = '.cache/week-reference-followup';

    for (final (Size size, bool dark, double textScale, String suffix)
        in <(Size, bool, double, String)>[
          (const Size(390, 844), false, 1.3, '390x844-light-1.3'),
          (const Size(390, 844), true, 1.3, '390x844-dark-1.3'),
          (const Size(360, 800), false, 1.3, '360x800-light-1.3'),
          (const Size(360, 800), true, 1.3, '360x800-dark-1.3'),
          (const Size(390, 844), false, 1.0, '390x844-light-1.0'),
          (const Size(360, 800), false, 1.0, '360x800-light-1.0'),
        ]) {
      testWidgets('weekReference_capture_$suffix', (WidgetTester tester) async {
        final GlobalKey shotKey = await pumpCalendarVisual(
          tester,
          config: CalendarVisualConfig(
            size: size,
            dark: dark,
            textScale: textScale,
            businessToday: _today,
          ),
          repository: FakeCalendarRepository(_referenceWeekTasks()),
        );
        await _openWeek(tester, _selected);
        expect(tester.takeException(), isNull);
        expect(find.byKey(CalendarKeys.weekAllDayBand), findsOneWidget);
        final Finder allDayBars = find.byWidgetPredicate((Widget widget) {
          final Key? key = widget.key;
          return key is ValueKey<String> &&
              key.value.startsWith('calendar-week-all-day-') &&
              key.value != 'calendar-week-all-day-band' &&
              !key.value.contains('-column-') &&
              !key.value.contains('-hidden-');
        });
        expect(
          allDayBars,
          findsNWidgets(2),
          reason: '单行容量下：工作坊占周三周四，合规检查轮到周五，共两条可见横条',
        );
        expect(
          find.byKey(CalendarKeys.weekAllDayHiddenCount(_at(15, 0))),
          findsOneWidget,
          reason: '周四折叠了两条（合规检查、安全培训）',
        );
        expect(
          find.byKey(CalendarKeys.weekAllDayHiddenCount(_at(16, 0))),
          findsOneWidget,
          reason: '周五仍有一条被折叠',
        );

        await captureCalendarPngTo(
          tester,
          shotKey,
          outputDir,
          'week-reference-$suffix-0600-1300.png',
        );
        await disposeCalendarPage(tester);
      });
    }

    testWidgets('weekReference_capture_allDayCapacityRecovery', (
      WidgetTester tester,
    ) async {
      final GlobalKey shotKey = await pumpCalendarVisual(
        tester,
        config: CalendarVisualConfig(
          size: const Size(390, 844),
          dark: false,
          textScale: 1,
          businessToday: _today,
        ),
        repository: FakeCalendarRepository(<CalendarTask>[
          _fullDayTask('recovery-a', '周一短任务', 12, 13),
          _fullDayTask('recovery-b', '周一周二任务', 12, 14),
          _fullDayTask('recovery-c', '三天任务', 12, 15),
        ]),
      );
      await _openWeek(tester, visualDate(2026, 10, 12));
      expect(find.byKey(CalendarKeys.weekAllDayBand), findsOneWidget);
      expect(
        find.byKey(CalendarKeys.weekAllDayHiddenCount(_at(12, 0))),
        findsOneWidget,
        reason: '周一三条只有一行，折叠两条',
      );
      expect(
        find.byKey(CalendarKeys.weekAllDayHiddenCount(_at(13, 0))),
        findsOneWidget,
        reason: '周二轮到 B，C 仍被折叠',
      );
      expect(
        find.byKey(CalendarKeys.weekAllDayHiddenCount(_at(14, 0))),
        findsNothing,
        reason: '周三只剩 C 一条可见，不得出现 +N',
      );
      expect(
        find.byKey(CalendarKeys.weekAllDayBar('recovery-c', _at(12, 0))),
        findsNothing,
        reason: 'C 周一被折叠时不能画跨折叠日的连接',
      );
      expect(
        find.byKey(CalendarKeys.weekAllDayBar('recovery-c', _at(14, 0))),
        findsOneWidget,
        reason: 'C 轮到周三才显示',
      );

      await captureCalendarPngTo(
        tester,
        shotKey,
        outputDir,
        'week-reference-390x844-light-1.0-all-day-recovery.png',
      );
      await disposeCalendarPage(tester);
    });

    testWidgets('weekReference_capture_default0700', (
      WidgetTester tester,
    ) async {
      final GlobalKey shotKey = await pumpCalendarVisual(
        tester,
        config: CalendarVisualConfig(
          size: const Size(390, 844),
          dark: false,
          textScale: 1.3,
          businessToday: _today,
        ),
        repository: FakeCalendarRepository(_referenceDefaultSevenTasks()),
      );
      await _openWeek(tester, _selected);
      expect(tester.takeException(), isNull);
      expect(
        find.byKey(CalendarKeys.weekAllDayBand),
        findsNothing,
        reason: '该夹具没有完整整日片段，全天区不占正文',
      );

      final SingleChildScrollView scroll = tester.widget<SingleChildScrollView>(
        find.byKey(CalendarKeys.weekTimeScroll),
      );
      final double hourHeight = CalendarMetrics.weekHourHeight(
        tester.element(find.byKey(CalendarKeys.weekTimeScroll)),
      );
      expect(
        scroll.controller!.offset,
        closeTo(hourHeight * 7, 0.5),
        reason: '没有早于 07:00 的可见片段时首屏仍从 07:00 开始',
      );

      await captureCalendarPngTo(
        tester,
        shotKey,
        outputDir,
        'week-reference-390x844-light-1.3-default-0700.png',
      );
      await disposeCalendarPage(tester);
    });
  });
}
