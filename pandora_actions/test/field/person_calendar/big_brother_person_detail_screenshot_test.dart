import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/core/ui/task_status.dart';
import 'package:pandora_actions/field/features/calendar/calendar_day_view.dart';
import 'package:pandora_actions/field/features/calendar/calendar_metrics.dart';
import 'package:pandora_actions/field/features/calendar/calendar_models.dart';
import 'package:pandora_actions/field/features/calendar/calendar_month_view.dart';
import 'package:pandora_actions/field/features/calendar/calendar_week_view.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_entry.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_day_marker.dart';
import 'package:pandora_actions/field/features/person_calendar/field_person_calendar_page.dart';
import 'package:pandora_actions/shared/people_lookup/people_lookup_repository.dart';

import '../calendar/calendar_test_support.dart';
import '../calendar/calendar_visual_support.dart';
import 'support/person_calendar_support.dart';

const String _outputDir = '.cache/big-brother-person-detail-fidelity-actual';
final DateTime fixtureToday = DateTime.utc(2026, 10, 25);
const LookupPerson fixturePerson = LookupPerson(
  id: '77',
  name: '林知远',
  username: 'zhiyuan.lin',
  position: '员工',
);

FakeCalendarRepository detailTasks() => FakeCalendarRepository(<CalendarTask>[
  // Raw tag colors from TagColors.recommended, rendered through shared tagTint.
  calendarTask(
    'member',
    '会员页改版',
    DateTime.utc(2026, 10, 5, 9),
    end: DateTime.utc(2026, 10, 9, 18),
    status: TaskStatus.ongoing,
    tagColorHex: '#7299C4',
  ),
  calendarTask(
    'guide',
    '新版引导流程',
    DateTime.utc(2026, 10, 12, 9),
    end: DateTime.utc(2026, 10, 16, 18),
    status: TaskStatus.ongoing,
    tagColorHex: '#AF8DBC',
  ),
  calendarTask(
    'q4',
    'Q4需求评审',
    DateTime.utc(2026, 10, 19),
    end: DateTime.utc(2026, 10, 22),
    status: TaskStatus.ongoing,
    tagColorHex: '#A9B96C',
  ),
  calendarTask(
    'release',
    '发布检查清单',
    DateTime.utc(2026, 10, 22),
    end: DateTime.utc(2026, 10, 26),
    status: TaskStatus.ongoing,
    tagColorHex: '#D98B83',
  ),
  calendarTask(
    'overlap-a',
    '联调 A',
    DateTime.utc(2026, 10, 21, 9),
    end: DateTime.utc(2026, 10, 21, 11),
    status: TaskStatus.ongoing,
    tagColorHex: '#D98B83',
  ),
  calendarTask(
    'overlap-b',
    '联调 B',
    DateTime.utc(2026, 10, 21, 9, 30),
    end: DateTime.utc(2026, 10, 21, 11, 30),
    status: TaskStatus.ongoing,
    tagColorHex: '#7299C4',
  ),
  calendarTask(
    'overlap-c',
    '联调 C',
    DateTime.utc(2026, 10, 21, 10),
    end: DateTime.utc(2026, 10, 21, 12),
    status: TaskStatus.ongoing,
    tagColorHex: '#AF8DBC',
  ),
  calendarTask(
    'release-1',
    '发布检查',
    DateTime.utc(2026, 10, 25, 9),
    end: DateTime.utc(2026, 10, 25, 10),
    status: TaskStatus.ongoing,
    tagColorHex: '#D98B83',
  ),
  calendarTask(
    'release-2',
    '回归验证',
    DateTime.utc(2026, 10, 25, 10, 30),
    end: DateTime.utc(2026, 10, 25, 11, 30),
    status: TaskStatus.closed,
    tagColorHex: '#A9B96C',
  ),
  calendarTask(
    'release-3',
    '上线确认',
    DateTime.utc(2026, 10, 25, 14, 30),
    end: DateTime.utc(2026, 10, 25, 15, 30),
    status: TaskStatus.ongoing,
    tagColorHex: '#7299C4',
  ),
  calendarTask(
    'aug-span',
    '八月迭代收尾',
    DateTime.utc(2026, 8, 17),
    end: DateTime.utc(2026, 8, 21),
    status: TaskStatus.ongoing,
    tagColorHex: '#A9B96C',
  ),
  for (int i = 1; i <= 3; i++)
    calendarTask(
      'aug-$i',
      <String>['八月评审', '八月回归', '八月发布'][i - 1],
      DateTime.utc(2026, 8, 20, 8 + i),
      status: i == 3 ? TaskStatus.closed : TaskStatus.ongoing,
      tagColorHex: i == 3 ? '#AF8DBC' : '#D98B83',
    ),
]);

FakePersonJournalRepository detailJournals() => FakePersonJournalRepository(
  months: <DateTime, List<JournalSummary>>{
    DateTime.utc(2026, 10): <JournalSummary>[
      targetJournal(
        'j-25',
        fixtureToday,
        preview: '完成 Q4 需求评审，明确下一迭代只保留范围与校验两项。',
      ),
      targetJournal(
        'j-23',
        DateTime.utc(2026, 10, 23),
        preview: '完成版本发布检查与回归测试，风险项已写入发布记录。',
      ),
      targetJournal(
        'j-21',
        DateTime.utc(2026, 10, 21),
        preview: '确认新版引导流程范围，补齐埋点与验收标准。',
      ),
    ],
    DateTime.utc(2026, 8): <JournalSummary>[
      targetJournal(
        'j-aug-20',
        DateTime.utc(2026, 8, 20),
        preview: '八月迭代收尾，完成发布与回归确认。',
      ),
    ],
  },
);

Future<GlobalKey> pumpCaptured(
  WidgetTester tester, {
  Size size = const Size(390, 844),
  double textScale = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final GlobalKey key = GlobalKey();
  await tester.pumpWidget(
    RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        home: MediaQuery(
          data: MediaQueryData(
            size: size,
            devicePixelRatio: 1,
            padding: const EdgeInsets.only(top: 24),
            viewPadding: const EdgeInsets.only(top: 24),
            textScaler: TextScaler.linear(textScale),
          ),
          child: Scaffold(
            body: FieldPersonCalendarPage(
              personId: '77',
              person: fixturePerson,
              calendarRepository: detailTasks(),
              journalMonthRepository: detailJournals(),
              overviewRepository: FakePersonOverviewRepository(
                overview: sampleOverview(
                  completed: 21,
                  executable: 24,
                  name: '林知远',
                  phone: '13800002026',
                  email: 'zhiyuan.lin@pandora.example',
                ),
              ),
              onOpenJournal: (_) {},
              onOpenTask: (_) {},
              clock: fixedClock(fixtureToday),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 24));
  await tester.pumpAndSettle();
  return key;
}

Future<void> switchMode(WidgetTester tester, String mode) async {
  await tester.tap(find.byKey(ValueKey<String>('person-calendar-mode-$mode')));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadNotoSansScForTests);

  testWidgets('person detail month week day 390 png', (tester) async {
    final GlobalKey key = await pumpCaptured(tester);

    expect(
      find.byKey(const Key('person-contact-completion-card')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('person-calendar-card')), findsOneWidget);
    final Size cardSize = tester.getSize(
      find.byKey(const Key('person-calendar-card')),
    );
    expect(cardSize.height, 396);
    expect(cardSize.width, lessThanOrEqualTo(358));
    expect(
      tester
          .getTopLeft(find.byKey(const Key('person-contact-completion-card')))
          .dy,
      lessThan(
        tester.getTopLeft(find.byKey(const Key('person-calendar-card'))).dy,
      ),
    );
    expect(find.byType(CalendarMonthView), findsOneWidget);
    expect(
      find.byKey(
        CalendarKeys.monthTaskBar('release-1', DateTime.utc(2026, 10, 25)),
      ),
      findsOneWidget,
    );
    expect(find.text('3 天'), findsOneWidget);
    expect(
      find.byKey(const Key('person-calendar-journal-list')),
      findsOneWidget,
    );
    expect(
      tester
          .widget<JournalDayMarker>(
            find.byKey(const ValueKey('person-calendar-day-marker-25')),
          )
          .hasJournal,
      isTrue,
    );
    expect(
      tester
          .widget<JournalDayMarker>(
            find.byKey(const ValueKey('person-calendar-day-marker-23')),
          )
          .hasJournal,
      isTrue,
    );
    expect(find.text('88%'), findsOneWidget);
    expect(find.text('2026年10月 · 完成率'), findsOneWidget);
    expect(find.text('21/24'), findsOneWidget);
    expect(find.text('林知远'), findsOneWidget);
    expect(find.text('姓名'), findsNothing);
    expect(tester.takeException(), isNull);

    await captureCalendarPngTo(
      tester,
      key,
      _outputDir,
      'person-detail-month-390x844.png',
    );

    await switchMode(tester, 'week');
    expect(find.byType(CalendarWeekView), findsOneWidget);
    expect(find.byType(CalendarWeekView), findsOneWidget);
    expect(
      find.byKey(CalendarKeys.weekDayJournal(fixtureToday)),
      findsOneWidget,
    );
    expect(
      find.byKey(CalendarKeys.weekAllDayBar('q4', DateTime.utc(2026, 10, 19))),
      findsOneWidget,
    );
    expect(
      find.byKey(
        CalendarKeys.weekAllDayBar('release', DateTime.utc(2026, 10, 22)),
      ),
      findsOneWidget,
    );
    expect(
      tester.getSize(find.byKey(const Key('person-calendar-card'))).height,
      396,
    );
    expect(tester.takeException(), isNull);
    await captureCalendarPngTo(
      tester,
      key,
      _outputDir,
      'person-detail-week-390x844.png',
    );

    await switchMode(tester, 'day');
    expect(find.byType(CalendarDayView), findsOneWidget);
    expect(
      find.byKey(const Key('person-calendar-day-journal')),
      findsOneWidget,
    );
    expect(find.textContaining('已记录'), findsOneWidget);
    expect(find.text('09:00–10:00'), findsOneWidget);
    expect(find.text('10:30–11:30'), findsOneWidget);
    expect(find.text('14:30–15:30'), findsOneWidget);
    expect(find.byKey(CalendarKeys.dayTaskItem('release-1')), findsOneWidget);
    expect(find.byKey(CalendarKeys.dayTaskItem('release-2')), findsOneWidget);
    expect(find.byKey(CalendarKeys.dayTaskItem('release-3')), findsOneWidget);
    final PaperCard compactDayCard = tester.widget<PaperCard>(
      find.byKey(CalendarKeys.dayTaskItem('release-1')),
    );
    expect(compactDayCard.color, AppColors.light.tagTint('#D98B83'));
    expect(
      tester.getSize(find.byKey(const Key('person-calendar-card'))).height,
      396,
    );
    expect(tester.takeException(), isNull);
    await captureCalendarPngTo(
      tester,
      key,
      _outputDir,
      'person-detail-day-390x844.png',
    );
  });

  testWidgets('person detail month 360 text130 png', (tester) async {
    final GlobalKey key = await pumpCaptured(
      tester,
      size: const Size(360, 800),
      textScale: 1.3,
    );
    expect(
      tester.getSize(find.byKey(const Key('person-calendar-card'))).height,
      396,
    );
    expect(
      tester
          .getSize(find.byKey(const Key('person-contact-completion-card')))
          .height,
      greaterThanOrEqualTo(112),
    );
    expect(find.text('2026年10月 · 完成率'), findsOneWidget);
    expect(find.text('21/24'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await captureCalendarPngTo(
      tester,
      key,
      _outputDir,
      'person-detail-month-360x800-1.3.png',
    );
    await switchMode(tester, 'week');
    expect(find.byType(CalendarWeekView), findsOneWidget);
    expect(tester.takeException(), isNull);
    await captureCalendarPngTo(
      tester,
      key,
      _outputDir,
      'person-detail-week-360x800-1.3.png',
    );
    await switchMode(tester, 'day');
    expect(find.byType(CalendarDayView), findsOneWidget);
    expect(tester.takeException(), isNull);
    await captureCalendarPngTo(
      tester,
      key,
      _outputDir,
      'person-detail-day-360x800-1.3.png',
    );
  });

  testWidgets('person detail six week month png', (tester) async {
    final GlobalKey key = await pumpCaptured(tester);
    await tester.tap(find.byKey(CalendarKeys.previousMonth));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(CalendarKeys.previousMonth));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<Text>(find.byKey(const Key('person-calendar-period-label')))
          .data,
      '2026.08',
    );
    expect(
      tester.getSize(find.byKey(const Key('person-calendar-card'))).height,
      396,
    );
    expect(tester.takeException(), isNull);
    await captureCalendarPngTo(
      tester,
      key,
      _outputDir,
      'person-detail-month-6weeks-390x844.png',
    );
  });
}
