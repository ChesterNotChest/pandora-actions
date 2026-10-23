import 'dart:ui' show Tristate;

import 'package:chopper/chopper.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/api/generated/client_index.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/task_status.dart';
import 'package:pandora_actions/field/api/field_api.dart';
import 'package:pandora_actions/field/api/field_data_sources.dart';
import 'package:pandora_actions/field/features/calendar/calendar_metrics.dart';
import 'package:pandora_actions/field/features/calendar/calendar_models.dart';
import 'package:pandora_actions/field/navigation/field_branch.dart';
import 'package:pandora_actions/field/navigation/field_page_actions.dart';
import 'package:pandora_actions/field/navigation/field_page_dependencies.dart';
import 'package:pandora_actions/field/navigation/field_page_visibility.dart';
import 'package:pandora_actions/field/navigation/journal_face.dart';
import 'package:pandora_actions/field/pages/field_calendar_page.dart';
import 'package:pandora_actions/field/pages/field_task_detail_page.dart';

import '../task_detail/fakes.dart';
import 'calendar_test_support.dart';

/// 周视图冲突标记与浮窗的 RED 测试。
///
/// 这里先钉住实现必须提供的稳定 Key（实现时请加到 [CalendarKeys]，
/// 字符串保持不变）：
/// * `calendar-week-overlap-<YYYY.MM.DD>-<startMinute>` —— 一个冲突区段；
/// * `calendar-week-overlap-popover` —— 锚定浮窗根节点；
/// * `calendar-week-overlap-item-<taskId>` —— 浮窗中的任务行。
///
/// 同时钉住用户已经澄清的计数口径：`+n` 的 n 是该精确时间段内的任务总数；
/// 两条完全重叠只显示 `+2`，而不是“额外隐藏 1 条”的 `+1`。
void main() {
  final DateTime selected = DateTime.utc(2026, 9, 14);
  final DateTime today = defaultBusinessToday; // 2026-09-15
  final DateTime day = DateTime.utc(2026, 9, 10);

  DateTime at(DateTime value, int hour, [int minute = 0]) =>
      DateTime.utc(value.year, value.month, value.day, hour, minute);

  CalendarTask taskOn(
    DateTime value,
    String id,
    String title,
    int hour,
    int minute,
    int endHour,
    int endMinute, {
    String? tagColorHex,
    DateTime? createdAt,
  }) => calendarTask(
    id,
    title,
    at(value, hour, minute),
    end: at(value, endHour, endMinute),
    status: TaskStatus.ongoing,
    tagColorHex: tagColorHex,
    createdAt: createdAt,
  );

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
  }

  Future<void> openWeek(WidgetTester tester, DateTime value) async {
    final Rect cell = tester.getRect(find.byKey(CalendarKeys.dayCell(value)));
    await tester.tapAt(cell.topLeft + const Offset(8, 8));
    await settle(tester);
  }

  Key overlapKey(DateTime value, int startMinute) => ValueKey<String>(
    'calendar-week-overlap-${AppDate.dayShort(value)}-$startMinute',
  );

  Key pieceKey(String taskId, DateTime value, int startMinute) =>
      ValueKey<String>(
        'calendar-week-piece-$taskId-${AppDate.dayShort(value)}-$startMinute',
      );

  const Key popoverKey = ValueKey<String>('calendar-week-overlap-popover');
  Key popoverItemKey(String taskId) =>
      ValueKey<String>('calendar-week-overlap-item-$taskId');

  testWidgets('部分重叠：10:00 显示 +2，B 无普通条，标记占满泳道宽', (WidgetTester tester) async {
    await pumpCalendarPage(
      tester,
      repository: FakeCalendarRepository(<CalendarTask>[
        taskOn(day, 'a', '长任务 A', 9, 0, 14, 0),
        taskOn(day, 'b', '被覆盖 B', 10, 0, 11, 0),
      ]),
      recorder: RecordingPageActions(),
      size: const Size(390, 844),
    );
    await openWeek(tester, day);

    final Finder marker = find.byKey(overlapKey(day, 600));
    expect(marker, findsOneWidget);
    expect(
      find.descendant(of: marker, matching: find.text('+2')),
      findsOneWidget,
    );
    expect(
      find.byKey(CalendarKeys.weekSegment('b', day)),
      findsNothing,
      reason: 'B 10:00–11:00 完全被覆盖，只出现在 +2 中',
    );

    final Rect column = tester.getRect(
      find.byKey(CalendarKeys.weekDayColumn(day)),
    );
    final Rect markerRect = tester.getRect(marker);
    expect(markerRect.width, closeTo(column.width - 1, 2));
    expect(markerRect.left, greaterThanOrEqualTo(column.left));
    expect(markerRect.right, lessThanOrEqualTo(column.right + 0.5));
    final double hourHeight = CalendarMetrics.weekHourHeight(
      tester.element(find.byKey(CalendarKeys.weekTimeScroll)),
    );
    expect(
      markerRect.height,
      closeTo(hourHeight, 1.5),
      reason: '10:00–11:00 的真实分钟高度不得被并排或压缩改写',
    );

    final Finder aBefore = find.byKey(pieceKey('a', day, 540));
    final Finder aAfter = find.byKey(pieceKey('a', day, 660));
    expect(aBefore, findsOneWidget);
    expect(aAfter, findsOneWidget);
    final Rect beforeRect = tester.getRect(aBefore);
    final Rect afterRect = tester.getRect(aAfter);
    expect(beforeRect.width, closeTo(column.width - 1, 2));
    expect(afterRect.width, closeTo(column.width - 1, 2));
    expect(
      beforeRect.left,
      closeTo(afterRect.left, 0.5),
      reason: '普通条与冲突标记同列全宽，不能横向错开',
    );
    expect(
      beforeRect.bottom,
      closeTo(markerRect.top, 0.5),
      reason: '9–10 普通条在 10:00 与 +2 自然衔接',
    );
    expect(
      afterRect.top,
      closeTo(markerRect.bottom, 0.5),
      reason: '11:00 从 +2 自然接回普通条',
    );
  });

  testWidgets('多个冲突各自 +n：12:00 +2、12:30 +3，11–12 仍保留 A', (
    WidgetTester tester,
  ) async {
    await pumpCalendarPage(
      tester,
      repository: FakeCalendarRepository(<CalendarTask>[
        taskOn(day, 'a', '长任务 A', 9, 0, 14, 0),
        taskOn(day, 'b', '冲突 B', 10, 0, 11, 0),
        taskOn(day, 'c', '冲突 C', 12, 0, 13, 0),
        taskOn(day, 'd', '冲突 D', 12, 30, 13, 0),
      ]),
      recorder: RecordingPageActions(),
      size: const Size(390, 844),
    );
    await openWeek(tester, day);

    for (final (int start, String count) in <(int, String)>[
      (600, '+2'),
      (720, '+2'),
      (750, '+3'),
    ]) {
      final Finder marker = find.byKey(overlapKey(day, start));
      expect(marker, findsOneWidget, reason: '$start 分钟处应有冲突区段');
      expect(
        find.descendant(of: marker, matching: find.text(count)),
        findsOneWidget,
        reason: '$start 分钟处的聚合计数应为 $count',
      );
    }
    expect(
      find.byKey(overlapKey(day, 660)),
      findsNothing,
      reason: '11:00–12:00 只有 A，不能把两个冲突连通合并',
    );

    final Finder canvas = find.byKey(CalendarKeys.weekTimeCanvas);
    expect(
      find.descendant(of: canvas, matching: find.text('长任务 A')),
      findsNWidgets(3),
      reason: '9–10、11–12、13–14 三段普通条都必须保留',
    );
  });

  testWidgets('完全相同的时段只有 +2，不画任一任务普通条', (WidgetTester tester) async {
    await pumpCalendarPage(
      tester,
      repository: FakeCalendarRepository(<CalendarTask>[
        taskOn(day, 'a', '完全重叠 A', 9, 0, 10, 0),
        taskOn(day, 'b', '完全重叠 B', 9, 0, 10, 0),
      ]),
      recorder: RecordingPageActions(),
      size: const Size(390, 844),
    );
    await openWeek(tester, day);

    final Finder marker = find.byKey(overlapKey(day, 540));
    expect(marker, findsOneWidget);
    expect(
      find.descendant(of: marker, matching: find.text('+2')),
      findsOneWidget,
    );
    expect(find.byKey(CalendarKeys.weekSegment('a', day)), findsNothing);
    expect(find.byKey(CalendarKeys.weekSegment('b', day)), findsNothing);
    expect(
      find.descendant(
        of: find.byKey(CalendarKeys.weekTimeCanvas),
        matching: find.text('完全重叠 A'),
      ),
      findsNothing,
    );
  });

  testWidgets('点击 +2 打开锚定浮窗，列出两条任务，点击行打开详情', (WidgetTester tester) async {
    final RecordingPageActions recorder = RecordingPageActions();
    await pumpCalendarPage(
      tester,
      repository: FakeCalendarRepository(<CalendarTask>[
        taskOn(day, 'a', '长任务 A', 9, 0, 14, 0),
        taskOn(day, 'b', '被覆盖 B', 10, 0, 11, 0),
      ]),
      recorder: recorder,
      size: const Size(390, 844),
    );
    await openWeek(tester, day);

    final Finder marker = find.byKey(overlapKey(day, 600));
    await tester.tap(marker);
    await settle(tester);

    expect(find.byKey(popoverKey), findsOneWidget);
    expect(find.byKey(popoverItemKey('a')), findsOneWidget);
    expect(find.byKey(popoverItemKey('b')), findsOneWidget);
    expect(
      find.descendant(of: find.byKey(popoverKey), matching: find.text('长任务 A')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: find.byKey(popoverKey), matching: find.text('被覆盖 B')),
      findsOneWidget,
    );
    final Material card = tester.widget<Material>(find.byKey(popoverKey));
    expect(card.elevation, lessThanOrEqualTo(3));
    final RoundedRectangleBorder cardShape =
        card.shape! as RoundedRectangleBorder;
    expect(cardShape.side.color, AppColors.light.hairline);
    expect(cardShape.side.width, AppStroke.hair);
    expect(
      find.descendant(of: find.byKey(popoverKey), matching: find.text('重叠任务')),
      findsNothing,
      reason: '标题行下方不再重复副标题',
    );

    final Rect markerRect = tester.getRect(marker);
    final Rect popoverRect = tester.getRect(find.byKey(popoverKey));
    final bool above = popoverRect.bottom <= markerRect.top + 8;
    final bool below = popoverRect.top >= markerRect.bottom - 8;
    expect(above || below, isTrue, reason: '浮窗必须锚定在冲突区段的上方或下方');
    expect(popoverRect.overlaps(markerRect), isFalse);

    await tester.tap(find.byKey(popoverItemKey('a')));
    await settle(tester);
    expect(recorder.openedTaskIds, <String>['a']);
    expect(find.byKey(popoverKey), findsNothing);
    expect(find.byKey(CalendarKeys.weekStack), findsOneWidget);
  });

  testWidgets('点击浮窗外关闭并回到周视图，不误进日视图', (WidgetTester tester) async {
    await pumpCalendarPage(
      tester,
      repository: FakeCalendarRepository(<CalendarTask>[
        taskOn(day, 'a', '长任务 A', 9, 0, 14, 0),
        taskOn(day, 'b', '被覆盖 B', 10, 0, 11, 0),
      ]),
      recorder: RecordingPageActions(),
      size: const Size(390, 844),
    );
    await openWeek(tester, day);
    await tester.tap(find.byKey(overlapKey(day, 600)));
    await settle(tester);
    expect(find.byKey(popoverKey), findsOneWidget);

    await tester.tapAt(const Offset(4, 4));
    await settle(tester);
    expect(find.byKey(popoverKey), findsNothing);
    expect(find.byKey(CalendarKeys.weekStack), findsOneWidget);
    expect(find.byKey(CalendarKeys.dayList), findsNothing);
  });

  testWidgets('浮窗任务行打开详情，返回后仍是周视图', (WidgetTester tester) async {
    final GlobalKey<NavigatorState> navigator = GlobalKey<NavigatorState>();
    await pumpCalendarWithDetailRoute(
      tester,
      navigatorKey: navigator,
      repository: FakeCalendarRepository(<CalendarTask>[
        taskOn(day, 'a', '长任务 A', 9, 0, 14, 0),
        taskOn(day, 'b', '被覆盖 B', 10, 0, 11, 0),
      ]),
    );
    await openWeek(tester, day);
    await tester.tap(find.byKey(overlapKey(day, 600)));
    await settle(tester);
    await tester.tap(find.byKey(popoverItemKey('b')));
    await settle(tester);

    expect(find.text('detail:b'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('detail:b'), findsNothing);
    expect(find.byKey(CalendarKeys.weekStack), findsOneWidget);
    expect(find.byKey(CalendarKeys.dayList), findsNothing);
    expect(find.byKey(popoverKey), findsNothing);
  });

  testWidgets('任务详情路由返回路径可用（浮窗前置 sanity）', (WidgetTester tester) async {
    final GlobalKey<NavigatorState> navigator = GlobalKey<NavigatorState>();
    await pumpCalendarWithDetailRoute(
      tester,
      navigatorKey: navigator,
      repository: FakeCalendarRepository(<CalendarTask>[
        taskOn(selected, 'sanity', '直接打开任务', 9, 0, 10, 0),
      ]),
    );
    await openWeek(tester, selected);
    await tester.tap(
      find
          .descendant(
            of: find.byKey(CalendarKeys.weekTimeCanvas),
            matching: find.text('直接打开任务'),
          )
          .first,
    );
    await settle(tester);
    expect(find.text('detail:sanity'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('detail:sanity'), findsNothing);
    expect(find.byKey(CalendarKeys.weekStack), findsOneWidget);
  });

  testWidgets('周视图去掉所选日黑色边框，今天仍为黄色，点击日期仍进日视图', (WidgetTester tester) async {
    await pumpCalendarPage(
      tester,
      repository: FakeCalendarRepository(<CalendarTask>[
        taskOn(selected, 'a', '任务 A', 9, 0, 10, 0),
      ]),
      recorder: RecordingPageActions(),
      size: const Size(390, 844),
    );
    await openWeek(tester, selected);

    final Finder selectedHeader = find.byKey(
      CalendarKeys.weekDayHeader(selected),
    );
    final Container selectedContainer = tester.widget<Container>(
      find
          .descendant(of: selectedHeader, matching: find.byType(Container))
          .first,
    );
    expect(
      selectedContainer.foregroundDecoration,
      isNull,
      reason: '所选日期不得再画黑色描边',
    );
    final BoxDecoration? selectedDecoration =
        selectedContainer.decoration as BoxDecoration?;
    expect(selectedDecoration?.color, isNull, reason: '所选日期非今天，不应有填充');

    final Container todayContainer = tester.widget<Container>(
      find
          .descendant(
            of: find.byKey(CalendarKeys.weekDayHeader(today)),
            matching: find.byType(Container),
          )
          .first,
    );
    final BoxDecoration todayDecoration =
        todayContainer.decoration! as BoxDecoration;
    expect(todayDecoration.color, AppColors.light.butter);

    final SemanticsHandle handle = tester.ensureSemantics();
    final SemanticsNode node = tester.getSemantics(selectedHeader);
    expect(
      node.getSemanticsData().flagsCollection.isSelected == Tristate.isTrue,
      isTrue,
      reason: 'selected 必须由语义 flag 表达',
    );
    expect(
      node.getSemanticsData().hasAction(SemanticsAction.tap),
      isTrue,
      reason: '周日期头读屏必须可激活',
    );
    node.owner!.performAction(node.id, SemanticsAction.tap);
    await settle(tester);
    expect(find.byKey(CalendarKeys.dayList), findsOneWidget);
    expect(find.byKey(CalendarKeys.weekStack), findsNothing);
    handle.dispose();
  });

  testWidgets('月视图去掉所选日黑色圆圈，今天仍为黄色，点击日期仍进周', (WidgetTester tester) async {
    await pumpCalendarPage(
      tester,
      repository: FakeCalendarRepository(<CalendarTask>[
        taskOn(selected, 'a', '任务 A', 9, 0, 10, 0),
      ]),
      recorder: RecordingPageActions(),
      size: const Size(390, 844),
    );
    await openWeek(tester, selected);
    await tester.tap(find.byTooltip('返回上一页').first);
    await settle(tester);
    expect(find.byKey(CalendarKeys.monthGrid), findsOneWidget);

    final Finder selectedCell = find.byKey(CalendarKeys.dayCell(selected));
    final Container selectedContainer = tester.widget<Container>(
      find.descendant(of: selectedCell, matching: find.byType(Container)).first,
    );
    final BoxDecoration? selectedDecoration =
        selectedContainer.decoration as BoxDecoration?;
    expect(selectedDecoration?.border, isNull, reason: '所选日期不得再画黑色圆圈');

    final Container todayContainer = tester.widget<Container>(
      find
          .descendant(
            of: find.byKey(CalendarKeys.dayCell(today)),
            matching: find.byType(Container),
          )
          .first,
    );
    final BoxDecoration todayDecoration =
        todayContainer.decoration! as BoxDecoration;
    expect(todayDecoration.color, AppColors.light.butter);

    final SemanticsHandle handle = tester.ensureSemantics();
    final SemanticsNode node = tester.getSemantics(selectedCell);
    expect(
      node.getSemanticsData().flagsCollection.isSelected == Tristate.isTrue,
      isTrue,
      reason: '月日期格的所选日期必须由语义 flag 表达',
    );
    expect(
      node.getSemanticsData().hasAction(SemanticsAction.tap),
      isTrue,
      reason: '月日期格读屏必须可激活',
    );
    node.owner!.performAction(node.id, SemanticsAction.tap);
    await settle(tester);
    expect(find.byKey(CalendarKeys.weekRange), findsOneWidget);
    expect(find.byKey(CalendarKeys.monthGrid), findsNothing);
    handle.dispose();
  });

  testWidgets('全天任务不参与 +n 计数：A/B 冲突仍为 +2', (WidgetTester tester) async {
    await pumpCalendarPage(
      tester,
      repository: FakeCalendarRepository(<CalendarTask>[
        calendarTask(
          'full',
          '全天任务',
          at(day, 0),
          end: at(day, 0).add(const Duration(days: 1)),
          status: TaskStatus.ongoing,
        ),
        taskOn(day, 'a', '冲突 A', 9, 0, 10, 0),
        taskOn(day, 'b', '冲突 B', 9, 0, 10, 0),
      ]),
      recorder: RecordingPageActions(),
      size: const Size(390, 844),
    );
    await openWeek(tester, day);

    expect(find.byKey(CalendarKeys.weekAllDayBar('full', day)), findsOneWidget);
    final Finder marker = find.byKey(overlapKey(day, 540));
    expect(marker, findsOneWidget);
    expect(
      find.descendant(of: marker, matching: find.text('+2')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: marker, matching: find.text('+3')),
      findsNothing,
      reason: '完整全天任务只进顶部全天区，不能计入下方冲突',
    );
  });

  testWidgets('外观参数：小时跨度 36，泳道与全天标题字号 12', (WidgetTester tester) async {
    await pumpCalendarPage(
      tester,
      repository: FakeCalendarRepository(<CalendarTask>[
        calendarTask(
          'full',
          '全天任务',
          at(day, 0),
          end: at(day, 0).add(const Duration(days: 1)),
          status: TaskStatus.ongoing,
        ),
        taskOn(day, 'a', '长任务 A', 9, 0, 14, 0),
        taskOn(day, 'b', '被覆盖 B', 10, 0, 11, 0),
      ]),
      recorder: RecordingPageActions(),
      size: const Size(390, 844),
    );
    await openWeek(tester, day);

    final BuildContext context = tester.element(
      find.byKey(CalendarKeys.weekTimeScroll),
    );
    expect(
      CalendarMetrics.weekHourHeight(context),
      36,
      reason: '一小时纵向跨度按设计值压到 36',
    );

    final Finder laneTitle = find
        .descendant(
          of: find.byKey(CalendarKeys.weekTimeCanvas),
          matching: find.text('长任务 A'),
        )
        .first;
    expect(tester.widget<Text>(laneTitle).style!.fontSize, 12);

    final Finder allDayTitle = find
        .descendant(
          of: find.byKey(CalendarKeys.weekAllDayBar('full', day)),
          matching: find.byType(Text),
        )
        .first;
    expect(tester.widget<Text>(allDayTitle).style!.fontSize, 12);
  });

  testWidgets('overlapBlock_narrowScale_showsColorTabs', (
    WidgetTester tester,
  ) async {
    await pumpCalendarPage(
      tester,
      repository: FakeCalendarRepository(<CalendarTask>[
        taskOn(day, 'a', '甲任务', 9, 0, 10, 0, tagColorHex: '#FF0000'),
        taskOn(day, 'b', '乙任务', 9, 0, 10, 0, tagColorHex: '#00FF00'),
        taskOn(day, 'c', '丙任务', 9, 0, 10, 0, tagColorHex: '#0000FF'),
      ]),
      recorder: RecordingPageActions(),
      size: const Size(360, 800),
      textScale: 1.3,
    );
    await openWeek(tester, day);

    final Finder marker = find.byKey(overlapKey(day, 540));
    expect(marker, findsOneWidget);
    expect(
      find.descendant(of: marker, matching: find.text('+3')),
      findsOneWidget,
    );
    final List<Color> tabs = tester
        .widgetList<ColoredBox>(
          find.descendant(of: marker, matching: find.byType(ColoredBox)),
        )
        .map((ColoredBox box) => box.color)
        .toList();
    expect(
      tabs,
      containsAll(<Color>[
        const Color(0xFFFF0000),
        const Color(0xFF00FF00),
        const Color(0xFF0000FF),
      ]),
    );
    expect(tabs, hasLength(3));
    expect(tester.takeException(), isNull);
  });

  testWidgets('overlapPopover_narrowScale_staysInSafeArea', (
    WidgetTester tester,
  ) async {
    await pumpCalendarPage(
      tester,
      repository: FakeCalendarRepository(<CalendarTask>[
        taskOn(day, 'a', '长任务 A', 9, 0, 14, 0),
        taskOn(day, 'b', '被覆盖 B', 10, 0, 11, 0),
      ]),
      recorder: RecordingPageActions(),
      size: const Size(360, 800),
      textScale: 1.3,
    );
    await openWeek(tester, day);
    await tester.tap(find.byKey(overlapKey(day, 600)));
    await settle(tester);

    final Finder popover = find.byKey(popoverKey);
    expect(popover, findsOneWidget);
    final Rect rect = tester.getRect(popover);
    expect(rect.left, greaterThanOrEqualTo(0));
    expect(rect.top, greaterThanOrEqualTo(0));
    expect(rect.right, lessThanOrEqualTo(360 + 0.5));
    expect(rect.bottom, lessThanOrEqualTo(800 + 0.5));
    expect(find.byKey(popoverItemKey('a')), findsOneWidget);
    expect(find.byKey(popoverItemKey('b')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'overlapPopover_crossSegmentTask_keepsRealStartEndOrderLongTitle',
    (WidgetTester tester) async {
      final String longTitle = '跨多个聚合段的超长任务名称需要在浮窗内自然换行且完整显示';
      await pumpCalendarPage(
        tester,
        repository: FakeCalendarRepository(<CalendarTask>[
          taskOn(
            day,
            'a',
            longTitle,
            9,
            0,
            14,
            0,
            createdAt: DateTime.utc(2026, 9, 3),
          ),
          taskOn(
            day,
            'b',
            '冲突 B',
            10,
            0,
            11,
            0,
            createdAt: DateTime.utc(2026, 9, 2),
          ),
          taskOn(
            day,
            'c',
            '冲突 C',
            12,
            0,
            13,
            0,
            createdAt: DateTime.utc(2026, 9, 1),
          ),
        ]),
        recorder: RecordingPageActions(),
        size: const Size(360, 800),
        textScale: 1.3,
      );
      await openWeek(tester, day);

      await tester.tap(find.byKey(overlapKey(day, 600)));
      await settle(tester);
      final Finder itemA = find.byKey(popoverItemKey('a'));
      final Finder itemB = find.byKey(popoverItemKey('b'));
      expect(itemA, findsOneWidget);
      expect(itemB, findsOneWidget);
      expect(
        find.descendant(
          of: itemA,
          matching: find.textContaining('09:00–14:00'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: itemB,
          matching: find.textContaining('10:00–11:00'),
        ),
        findsOneWidget,
      );
      expect(
        tester.getRect(itemA).top,
        lessThan(tester.getRect(itemB).top),
        reason: '浮窗按既有查询顺序排列 A/B',
      );
      final Finder longTitleFinder = find.descendant(
        of: itemA,
        matching: find.text(longTitle),
      );
      expect(longTitleFinder, findsOneWidget);
      expect(
        tester.getSize(longTitleFinder).height,
        greaterThan(20),
        reason: '长标题在浮窗内换行，而不是静态单行截断',
      );

      await tester.tap(find.byKey(CalendarKeys.weekOverlapPopoverClose));
      await settle(tester);
      await tester.tap(find.byKey(overlapKey(day, 720)));
      await settle(tester);
      expect(find.byKey(popoverItemKey('b')), findsNothing);
      expect(
        find.descendant(
          of: find.byKey(popoverItemKey('a')),
          matching: find.textContaining('09:00–14:00'),
        ),
        findsOneWidget,
        reason: 'A 在第二个浮窗中仍显示完整真实起止',
      );
      expect(
        find.descendant(
          of: find.byKey(popoverItemKey('c')),
          matching: find.textContaining('12:00–13:00'),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets('overlapPopover_excludesOutsideTasks', (
    WidgetTester tester,
  ) async {
    await pumpCalendarPage(
      tester,
      repository: FakeCalendarRepository(<CalendarTask>[
        taskOn(day, 'a', '冲突 A', 10, 0, 11, 0),
        taskOn(day, 'b', '冲突 B', 10, 0, 11, 0),
        taskOn(day, 'd', '段外 D', 12, 0, 13, 0),
      ]),
      recorder: RecordingPageActions(),
      size: const Size(390, 844),
    );
    await openWeek(tester, day);
    await tester.tap(find.byKey(overlapKey(day, 600)));
    await settle(tester);

    expect(find.byKey(popoverItemKey('a')), findsOneWidget);
    expect(find.byKey(popoverItemKey('b')), findsOneWidget);
    expect(find.byKey(popoverItemKey('d')), findsNothing);
    expect(
      find.descendant(of: find.byKey(popoverKey), matching: find.text('段外 D')),
      findsNothing,
    );
  });

  testWidgets('overlapPopover_a11y_focusSemantics48dp', (
    WidgetTester tester,
  ) async {
    final RecordingPageActions recorder = RecordingPageActions();
    await pumpCalendarPage(
      tester,
      repository: FakeCalendarRepository(<CalendarTask>[
        taskOn(day, 'a', '长任务 A', 9, 0, 14, 0),
        taskOn(day, 'b', '被覆盖 B', 10, 0, 11, 0),
      ]),
      recorder: recorder,
      size: const Size(390, 844),
    );
    await openWeek(tester, day);
    final SemanticsHandle handle = tester.ensureSemantics();
    expect(
      tester.getSemantics(find.byKey(overlapKey(day, 600))).label,
      contains('10:00–11:00'),
    );
    expect(
      tester.getSemantics(find.byKey(overlapKey(day, 600))).label,
      contains('2 条任务'),
    );

    await tester.tap(find.byKey(overlapKey(day, 600)));
    await settle(tester);
    final Finder close = find.byKey(CalendarKeys.weekOverlapPopoverClose);
    expect(close, findsOneWidget);
    expect(tester.widget<IconButton>(close).autofocus, isTrue);
    for (final String id in <String>['a', 'b']) {
      final Finder item = find.byKey(popoverItemKey(id));
      expect(item, findsOneWidget);
      expect(tester.getSize(item).height, greaterThanOrEqualTo(48));
      final SemanticsNode semantics = tester.getSemantics(item);
      expect(semantics.label, contains(id == 'a' ? '长任务 A' : '被覆盖 B'));
      expect(semantics.label, contains(id == 'a' ? '09:00' : '10:00'));
      expect(
        semantics.getSemanticsData().hasAction(SemanticsAction.tap),
        isTrue,
        reason: '浮窗任务行读屏必须可激活',
      );
    }

    final Finder itemA = find.byKey(popoverItemKey('a'));
    final SemanticsNode node = tester.getSemantics(itemA);
    node.owner!.performAction(node.id, SemanticsAction.tap);
    await settle(tester);
    expect(recorder.openedTaskIds, <String>['a'], reason: '语义 tap 只触发一次详情');
    expect(find.byKey(popoverKey), findsNothing);
    handle.dispose();
  });

  testWidgets(
    'overlapPopover_tagNameSemantics_readsMappedNameWithoutFabrication',
    (WidgetTester tester) async {
      await pumpCalendarPage(
        tester,
        repository: FakeCalendarRepository(<CalendarTask>[
          CalendarTask(
            id: 'a',
            title: '带标签任务 A',
            start: at(day, 9),
            end: at(day, 14),
            status: TaskStatus.ongoing,
            tagColorHex: '#AABBCC',
            tagName: ' 研发 ',
          ),
          taskOn(day, 'b', '被覆盖 B', 10, 0, 11, 0),
        ]),
        recorder: RecordingPageActions(),
        size: const Size(390, 844),
      );
      await openWeek(tester, day);
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.tap(find.byKey(overlapKey(day, 600)));
      await settle(tester);

      final SemanticsNode tagged = tester.getSemantics(
        find.byKey(popoverItemKey('a')),
      );
      final SemanticsNode untagged = tester.getSemantics(
        find.byKey(popoverItemKey('b')),
      );
      expect(tagged.label, contains('标签研发'), reason: '首个有效标签名称应进入任务行语义');
      expect(untagged.label, isNot(contains('标签')), reason: '无映射标签名时不得虚构标签语义');
      handle.dispose();
    },
  );

  testWidgets('weekGrid_zeroDurationMarkerStaysAtStart_semanticsClickable', (
    WidgetTester tester,
  ) async {
    final RecordingPageActions recorder = RecordingPageActions();
    await pumpCalendarPage(
      tester,
      repository: FakeCalendarRepository(<CalendarTask>[
        calendarTask('zero', '零时长任务', at(day, 9), status: TaskStatus.ongoing),
      ]),
      recorder: recorder,
      size: const Size(390, 844),
    );
    await openWeek(tester, day);
    final SemanticsHandle handle = tester.ensureSemantics();
    final Finder marker = find.byKey(pieceKey('zero', day, 540));
    expect(marker, findsOneWidget);
    final SemanticsNode semantics = tester.getSemantics(marker);
    expect(semantics.label, contains('零时长任务'));
    expect(semantics.label, contains('零时长'));
    await tester.tap(marker);
    await settle(tester);
    expect(recorder.openedTaskIds, <String>['zero']);
    handle.dispose();
  });

  testWidgets('weekGrid_oneMinuteEndpoints_notPlus2_semanticsLocatable', (
    WidgetTester tester,
  ) async {
    await pumpCalendarPage(
      tester,
      repository: FakeCalendarRepository(<CalendarTask>[
        taskOn(day, 'a', '第一分钟', 9, 0, 9, 1),
        taskOn(day, 'b', '第二分钟', 9, 1, 9, 2),
      ]),
      recorder: RecordingPageActions(),
      size: const Size(390, 844),
    );
    await openWeek(tester, day);
    final SemanticsHandle handle = tester.ensureSemantics();

    expect(find.byKey(overlapKey(day, 540)), findsNothing);
    final Finder a = find.byKey(pieceKey('a', day, 540));
    final Finder b = find.byKey(pieceKey('b', day, 541));
    expect(a, findsOneWidget);
    expect(b, findsOneWidget);
    expect(tester.getSemantics(a).label, contains('第一分钟'));
    expect(tester.getSemantics(b).label, contains('第二分钟'));
    handle.dispose();
  });

  testWidgets('calendarDateMarker_todaySelected_noDoubleOutline', (
    WidgetTester tester,
  ) async {
    await pumpCalendarPage(
      tester,
      repository: FakeCalendarRepository(),
      recorder: RecordingPageActions(),
      size: const Size(390, 844),
    );
    final SemanticsHandle handle = tester.ensureSemantics();
    final Container monthCell = tester.widget<Container>(
      find
          .descendant(
            of: find.byKey(CalendarKeys.dayCell(today)),
            matching: find.byType(Container),
          )
          .first,
    );
    final BoxDecoration monthDecoration =
        monthCell.decoration! as BoxDecoration;
    expect(monthDecoration.color, AppColors.light.butter);
    expect(monthDecoration.border, isNull);
    expect(find.bySemanticsLabel(RegExp('今天.*所选日期')), findsOneWidget);

    await openWeek(tester, today);
    final Container weekHeader = tester.widget<Container>(
      find
          .descendant(
            of: find.byKey(CalendarKeys.weekDayHeader(today)),
            matching: find.byType(Container),
          )
          .first,
    );
    expect(weekHeader.foregroundDecoration, isNull);
    expect(
      (weekHeader.decoration! as BoxDecoration).color,
      AppColors.light.butter,
    );
    expect(find.bySemanticsLabel(RegExp('今天.*所选日期')), findsOneWidget);
    handle.dispose();
  });

  testWidgets('calendarDateMarker_narrowScale_noOverflow', (
    WidgetTester tester,
  ) async {
    await pumpCalendarPage(
      tester,
      repository: FakeCalendarRepository(),
      recorder: RecordingPageActions(),
      size: const Size(360, 800),
      textScale: 1.3,
    );
    expect(tester.takeException(), isNull);
    final Finder monthNumber = find.descendant(
      of: find.byKey(CalendarKeys.dayCell(today)),
      matching: find.text('${today.day}'),
    );
    expect(monthNumber, findsOneWidget);
    final Rect monthCellRect = tester.getRect(
      find.byKey(CalendarKeys.dayCell(today)),
    );
    final Rect monthNumberRect = tester.getRect(monthNumber);
    expect(monthNumberRect.left, greaterThanOrEqualTo(monthCellRect.left));
    expect(monthNumberRect.right, lessThanOrEqualTo(monthCellRect.right));
    expect(monthNumberRect.top, greaterThanOrEqualTo(monthCellRect.top));
    expect(monthNumberRect.bottom, lessThanOrEqualTo(monthCellRect.bottom));

    await openWeek(tester, today);
    expect(tester.takeException(), isNull);
    final Finder weekNumber = find.descendant(
      of: find.byKey(CalendarKeys.weekDayHeader(today)),
      matching: find.text('${today.day}'),
    );
    expect(weekNumber, findsOneWidget);
    final Rect weekHeaderRect = tester.getRect(
      find.byKey(CalendarKeys.weekDayHeader(today)),
    );
    final Rect weekNumberRect = tester.getRect(weekNumber);
    expect(weekNumberRect.left, greaterThanOrEqualTo(weekHeaderRect.left));
    expect(weekNumberRect.right, lessThanOrEqualTo(weekHeaderRect.right));
    expect(weekNumberRect.top, greaterThanOrEqualTo(weekHeaderRect.top));
    expect(weekNumberRect.bottom, lessThanOrEqualTo(weekHeaderRect.bottom));
  });

  testWidgets('overlapPopover_detailUsesFieldPageActionsAndRealDeps', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final FakeTaskDetailRepository fakeDetail = FakeTaskDetailRepository(
      view: buildView(
        id: 'a',
        name: '真实详情：长任务 A',
        detail: '真实详情正文来自注入的 FakeTaskDetailRepository。',
        startAt: at(day, 9),
        deadline: at(day, 14),
      ),
    );
    final FieldDataSources base = FieldDataSources.fromApi(_NoCallFieldApi());
    final FieldDataSources sources = FieldDataSources(
      homeRepository: base.homeRepository,
      taskOverviewRepository: base.taskOverviewRepository,
      calendarRepository: base.calendarRepository,
      journalRepository: base.journalRepository,
      personalTopTasksRepository: base.personalTopTasksRepository,
      taskDetailRepository: fakeDetail,
      assigneeDirectory: FakeAssigneeDirectory(),
      aiRepository: base.aiRepository,
      profileRepository: base.profileRepository,
      annotationRepository: base.annotationRepository,
    );
    final FieldPageDependencies dependencies = FieldPageDependencies(
      dataSources: sources,
    );
    final GlobalKey<NavigatorState> navigator = GlobalKey<NavigatorState>();
    final FieldPageVisibilityController visibility =
        FieldPageVisibilityController(visible: true);
    addTearDown(visibility.dispose);

    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigator,
        theme: AppTheme.light(),
        home: FieldPageScope(
          controller: visibility,
          isVisible: true,
          child: _CalendarRealDepsHost(
            dependencies: dependencies,
            navigatorKey: navigator,
            repository: FakeCalendarRepository(<CalendarTask>[
              taskOn(day, 'a', '长任务 A', 9, 0, 14, 0),
              taskOn(day, 'b', '被覆盖 B', 10, 0, 11, 0),
            ]),
          ),
        ),
      ),
    );
    await tester.pump();
    await openWeek(tester, day);

    final SingleChildScrollView scroll = tester.widget<SingleChildScrollView>(
      find.byKey(CalendarKeys.weekTimeScroll),
    );
    final double hourHeight = CalendarMetrics.weekHourHeight(
      tester.element(find.byKey(CalendarKeys.weekTimeScroll)),
    );
    scroll.controller!.jumpTo(
      (hourHeight * 8).clamp(0.0, scroll.controller!.position.maxScrollExtent),
    );
    await tester.pump();
    final double offsetBefore = scroll.controller!.offset;

    await tester.tap(find.byKey(overlapKey(day, 600)));
    await settle(tester);
    await tester.tap(find.byKey(popoverItemKey('a')));
    await tester.pumpAndSettle();

    final Finder detail = find.byType(FieldTaskDetailPage);
    expect(detail, findsOneWidget);
    expect(ModalRoute.of(tester.element(detail))?.isCurrent, isTrue);
    expect(fakeDetail.loadCount, 1);
    expect(find.text('真实详情：长任务 A'), findsOneWidget);
    expect(find.text('真实详情正文来自注入的 FakeTaskDetailRepository。'), findsOneWidget);
    expect(
      FieldPageDependencies.of(tester.element(detail))
          .dataSources
          ?.taskDetailRepository,
      same(fakeDetail),
      reason: '详情必须拿到当前 FieldPageDependencies 快照',
    );

    Navigator.of(tester.element(detail)).pop();
    await tester.pumpAndSettle();
    expect(find.byKey(CalendarKeys.weekStack), findsOneWidget);
    expect(find.byKey(CalendarKeys.dayList), findsNothing);
    expect(find.byKey(popoverKey), findsNothing);
    expect(scroll.controller!.offset, closeTo(offsetBefore, 0.5));
  });
}

class _CalendarRealDepsHost extends StatelessWidget {
  const _CalendarRealDepsHost({
    required this.dependencies,
    required this.navigatorKey,
    required this.repository,
  });

  final FieldPageDependencies dependencies;
  final GlobalKey<NavigatorState> navigatorKey;
  final FakeCalendarRepository repository;

  @override
  Widget build(BuildContext context) {
    return FieldPageDependenciesScope(
      dependencies: dependencies,
      child: Builder(
        builder: (BuildContext inner) {
          final FieldPageActions actions = FieldPageActions(
            openTaskDetail: (String taskId) {
              final FieldPageDependencies snapshot = FieldPageDependencies.of(
                inner,
              );
              navigatorKey.currentState!.push(
                MaterialPageRoute<void>(
                  builder: (BuildContext context) => FieldPageDependenciesScope(
                    dependencies: snapshot,
                    child: FieldTaskDetailPage(
                      taskId: taskId,
                      repository: snapshot.taskDetailRepository,
                      assigneeDirectory: snapshot.assigneeDirectory,
                    ),
                  ),
                ),
              );
            },
            openJournalDetail: (String journalId) {},
            setJournalFace: (JournalFace face) {},
            goToBranch: (FieldBranch branch) {},
          );
          return FieldPageActionsScope(
            actions: actions,
            child: FieldCalendarPage(
              repository: repository,
              clock: fixedClock(defaultBusinessToday),
            ),
          );
        },
      ),
    );
  }
}

/// 不访问网络的 API 替身；只用于构造真实 FieldDataSources 与依赖快照。
class _NoCallFieldApi implements FieldApi {
  @override
  String? get authorization => 'Bearer test-token';

  @override
  String? get currentUserId => '42';

  @override
  Future<dynamic> invoke(
    Future<Response<dynamic>> Function(Openapi, String?) request,
  ) => throw StateError('no network in calendar overlap test');
}

/// 真实 Navigator 的页面壳：浮窗任务行必须能打开详情并从详情返回周视图。
///
/// 这是 widget 测试的本地导航替身，不进入生产路径，也不改 `FieldPageActions`。
Future<void> pumpCalendarWithDetailRoute(
  WidgetTester tester, {
  required GlobalKey<NavigatorState> navigatorKey,
  required FakeCalendarRepository repository,
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  final FieldPageVisibilityController visibility =
      FieldPageVisibilityController(visible: true);
  addTearDown(visibility.dispose);

  final FieldPageActions actions = FieldPageActions(
    openTaskDetail: (String taskId) {
      navigatorKey.currentState!.push(
        MaterialPageRoute<void>(
          builder: (BuildContext context) => Scaffold(
            appBar: AppBar(title: const Text('任务详情')),
            body: Center(child: Text('detail:$taskId')),
          ),
        ),
      );
    },
    openJournalDetail: (String journalId) {},
    setJournalFace: (JournalFace face) {},
    goToBranch: (FieldBranch branch) {},
  );

  await tester.pumpWidget(
    MaterialApp(
      navigatorKey: navigatorKey,
      theme: AppTheme.light(),
      home: FieldPageScope(
        controller: visibility,
        isVisible: true,
        child: FieldPageActionsScope(
          actions: actions,
          child: FieldCalendarPage(
            repository: repository,
            clock: fixedClock(defaultBusinessToday),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}
