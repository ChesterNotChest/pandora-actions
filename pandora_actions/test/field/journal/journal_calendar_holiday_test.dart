import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/field/features/calendar/calendar_metrics.dart';
import 'package:pandora_actions/field/features/holiday/holiday_models.dart';
import 'package:pandora_actions/field/features/holiday/holiday_store.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_entry.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_calendar_page.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_day_marker.dart';

import '../holiday/support.dart';
import 'support/journal_test_support.dart';

Color? _markerDateColor(WidgetTester tester, Key markerKey, int day) => tester
    .widget<Text>(
      find.descendant(of: find.byKey(markerKey), matching: find.text('$day')),
    )
    .style
    ?.color;

BoxDecoration _markerDecoration(WidgetTester tester, Key markerKey) {
  final Finder decoration = find.descendant(
    of: find.byKey(markerKey),
    matching: find.byType(DecoratedBox),
  );
  return tester.widget<DecoratedBox>(decoration).decoration! as BoxDecoration;
}

Future<void> _pump(
  WidgetTester tester, {
  required FakeJournalRepository repository,
  required HolidayCalendarStore store,
  required RecordingJournalNavigator navigator,
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.fieldLight(),
      home: Scaffold(
        body: JournalCalendarPage(
          repository: repository,
          navigator: navigator,
          clock: TestJournalClock(DateTime.utc(2026, 10, 25, 4)),
          holidayCalendarStore: store,
          editorBuilder: (_) => const SizedBox.shrink(),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('日志月历同时保留已写填充/今天边框并显示休/班', (WidgetTester tester) async {
    final DateTime rest = DateTime.utc(2026, 10, 1);
    final DateTime makeup = DateTime.utc(2026, 10, 10);
    final DateTime today = DateTime.utc(2026, 10, 25);
    final repository = FakeJournalRepository(
      history: <JournalSummary>[
        sampleSummary('j-rest', rest, preview: '国庆日志'),
        sampleSummary('j-today', today, preview: '今天日志'),
      ],
    );
    final store = HolidayCalendarStore(
      repository: FakeHolidayCalendarRepository(
        days: <DateTime, HolidayCalendarDay>{
          rest: holidayDay(rest, HolidayCalendarKind.holidayRest, name: '国庆节'),
          makeup: holidayDay(makeup, HolidayCalendarKind.makeupWork),
          today: holidayDay(today, HolidayCalendarKind.holidayRest),
        },
      ),
    );
    addTearDown(store.dispose);
    await store.ensureRange(DateTime.utc(2026, 10), DateTime.utc(2026, 11));
    final navigator = RecordingJournalNavigator();

    await _pump(
      tester,
      repository: repository,
      store: store,
      navigator: navigator,
    );

    expect(find.byKey(CalendarKeys.holidayBadge(rest)), findsOneWidget);
    expect(find.text('休'), findsWidgets);
    expect(find.byKey(CalendarKeys.holidayBadge(makeup)), findsOneWidget);
    expect(find.text('班'), findsOneWidget);
    final BuildContext context = tester.element(
      find.byType(JournalCalendarPage),
    );
    final Text saturdayNumber = tester.widget<Text>(
      find.descendant(
        of: find.byKey(const ValueKey('journal-day-marker-10')),
        matching: find.text('10'),
      ),
    );
    final AppColors colors = AppTheme.colors(context);
    expect(saturdayNumber.style?.color, colors.inkMuted);
    expect(
      _markerDateColor(tester, const ValueKey('journal-day-marker-11'), 11),
      colors.inkMuted,
    );
    expect(
      _markerDateColor(tester, const ValueKey('journal-day-marker-1'), 1),
      colors.ink,
    );
    expect(
      find.byKey(CalendarKeys.holidayBadge(DateTime.utc(2026, 10, 11))),
      findsNothing,
    );

    final JournalDayMarker todayMarker = tester.widget<JournalDayMarker>(
      find.byKey(const ValueKey('journal-day-marker-25')),
    );
    expect(todayMarker.hasJournal, isTrue);
    expect(todayMarker.isToday, isTrue);
    expect(find.byKey(CalendarKeys.holidayBadge(today)), findsOneWidget);

    // marker 的 hasJournal/isToday 只是输入；这里直接检查装饰，确认休息日
    // 仍保留日志填充、今天仍有描边，且徽标没有替换这些状态。
    final BoxDecoration restDecoration = _markerDecoration(
      tester,
      const ValueKey('journal-day-marker-1'),
    );
    expect(restDecoration.color, colors.mint);
    expect(restDecoration.border, isNull);
    final BoxDecoration todayDecoration = _markerDecoration(
      tester,
      const ValueKey('journal-day-marker-25'),
    );
    expect(todayDecoration.color, colors.mint);
    expect(todayDecoration.border, isNotNull);
    expect((todayDecoration.border! as Border).top.color, colors.ink);

    await tester.tap(find.byKey(const ValueKey('journal-calendar-day-1')));
    await tester.pumpAndSettle();
    expect(navigator.calls, contains('read:j-rest'));
  });

  testWidgets('日志日期语义包含休息日而非独立休按钮', (WidgetTester tester) async {
    final DateTime rest = DateTime.utc(2026, 10, 1);
    final repository = FakeJournalRepository(
      history: <JournalSummary>[sampleSummary('j-rest', rest)],
    );
    final store = HolidayCalendarStore(
      repository: FakeHolidayCalendarRepository(
        days: <DateTime, HolidayCalendarDay>{
          rest: holidayDay(rest, HolidayCalendarKind.holidayRest),
        },
      ),
    );
    addTearDown(store.dispose);
    await store.ensureRange(DateTime.utc(2026, 10), DateTime.utc(2026, 11));
    final SemanticsHandle semantics = tester.ensureSemantics();
    await _pump(
      tester,
      repository: repository,
      store: store,
      navigator: RecordingJournalNavigator(),
    );

    expect(find.bySemanticsLabel(RegExp('休息日')), findsWidgets);
    expect(find.bySemanticsLabel(RegExp(r'^休$')), findsNothing);
    semantics.dispose();
  });

  testWidgets('公共日历读取失败不阻塞日志月历且不显示臆测标记', (WidgetTester tester) async {
    final DateTime rest = DateTime.utc(2026, 10, 1);
    final repository = FakeJournalRepository(
      history: <JournalSummary>[sampleSummary('j-rest', rest)],
    );
    final store = HolidayCalendarStore(
      repository: FakeHolidayCalendarRepository(failure: StateError('offline')),
    );
    addTearDown(store.dispose);
    final navigator = RecordingJournalNavigator();

    await _pump(
      tester,
      repository: repository,
      store: store,
      navigator: navigator,
    );

    expect(find.byKey(CalendarKeys.holidayBadge(rest)), findsNothing);
    expect(
      find.byKey(const ValueKey('journal-calendar-day-1')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('journal-day-marker-1')), findsOneWidget);
    expect(find.text('日志'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
