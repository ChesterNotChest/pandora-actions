import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_entry.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_failure.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_day_marker.dart';
import 'package:pandora_actions/field/pages/field_journal_page.dart';

import 'support/journal_test_support.dart';

final DateTime policyToday = DateTime.utc(2026, 10, 25);
final DateTime policyYesterday = DateTime.utc(2026, 10, 24);
final DateTime policyDayBefore = DateTime.utc(2026, 10, 23);

Future<void> pumpPolicy(
  WidgetTester tester,
  FakeJournalRepository repository, {
  RecordingJournalNavigator? navigator,
  Size size = const Size(390, 844),
  double scale = 1,
  FakeAnnotationRepository? annotations,
}) async {
  repository.now = () => DateTime.utc(2026, 10, 25, 4);
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      builder: (BuildContext context, Widget? child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(scale),
          padding: const EdgeInsets.only(top: 24),
        ),
        child: child!,
      ),
      home: Scaffold(
        body: FieldJournalPage(
          repository: repository,
          clock: TestJournalClock(DateTime.utc(2026, 10, 25, 4)),
          navigator: navigator,
          annotationRepository: annotations,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Finder selectedCell() => find.byWidgetPredicate(
  (Widget widget) => widget is Semantics && widget.properties.selected == true,
);

JournalDayMarker marker(WidgetTester tester, int day) => tester
    .widget<JournalDayMarker>(find.byKey(ValueKey('journal-day-marker-$day')));

void main() {
  testWidgets('homeShowsMonthMarkersTodayBorderAndSelectedState', (
    tester,
  ) async {
    final RecordingJournalNavigator navigator = RecordingJournalNavigator();
    final repo = FakeJournalRepository(
      entries: [
        sampleEntry(id: 'written', businessDate: policyDayBefore, body: '已保存'),
      ],
    );
    await pumpPolicy(tester, repo, navigator: navigator);
    expect(repo.historyCallCount, 0);
    expect(marker(tester, 23).hasJournal, isTrue);
    expect(marker(tester, 23).isToday, isFalse);
    expect(marker(tester, 25).hasJournal, isFalse);
    expect(marker(tester, 25).isToday, isTrue);

    await tester.tap(find.byKey(const ValueKey('journal-calendar-day-23')));
    await tester.pumpAndSettle();
    expect(navigator.calls, contains('read:written'));
    expect(selectedCell(), findsOneWidget);
  });

  testWidgets('savedDateFillTodayBorderSelectedState', (tester) async {
    final RecordingJournalNavigator navigator = RecordingJournalNavigator();
    await pumpPolicy(
      tester,
      FakeJournalRepository(
        entries: <JournalEntry>[
          sampleEntry(id: 'today', businessDate: policyToday, body: '今天已保存'),
          sampleEntry(
            id: 'daybefore',
            businessDate: policyDayBefore,
            body: '前天已保存',
          ),
        ],
      ),
      navigator: navigator,
    );

    expect(marker(tester, 25).hasJournal, isTrue);
    expect(marker(tester, 25).isToday, isTrue);
    expect(marker(tester, 23).hasJournal, isTrue);
    expect(marker(tester, 23).isToday, isFalse);
    expect(marker(tester, 24).hasJournal, isFalse);
    expect(marker(tester, 24).isToday, isFalse);

    await tester.tap(find.byKey(const ValueKey('journal-calendar-day-23')));
    await tester.pumpAndSettle();
    expect(selectedCell(), findsOneWidget);
    expect(marker(tester, 25).isToday, isTrue);
    expect(navigator.calls, contains('read:daybefore'));

    // 今天无日志时仍显示今天边框；已有日志日继续填充。
    await pumpPolicy(
      tester,
      FakeJournalRepository(
        entries: <JournalEntry>[
          sampleEntry(
            id: 'written',
            businessDate: policyDayBefore,
            body: '已保存',
          ),
        ],
      ),
      navigator: navigator,
    );
    expect(marker(tester, 25).hasJournal, isFalse);
    expect(marker(tester, 25).isToday, isTrue);
    expect(marker(tester, 23).hasJournal, isTrue);
  });

  testWidgets('selectedDateKeepsSemanticsWithoutRoundedFrameAndKeepsMarkers', (
    tester,
  ) async {
    final RecordingJournalNavigator navigator = RecordingJournalNavigator();
    await pumpPolicy(
      tester,
      FakeJournalRepository(
        entries: <JournalEntry>[
          sampleEntry(
            id: 'written',
            businessDate: policyDayBefore,
            body: '已保存',
          ),
        ],
      ),
      navigator: navigator,
    );

    await tester.tap(find.byKey(const ValueKey('journal-calendar-day-23')));
    await tester.pumpAndSettle();
    expect(navigator.calls, contains('read:written'));
    expect(selectedCell(), findsOneWidget);

    final Finder selectedDay = find.byKey(
      const ValueKey('journal-calendar-day-23'),
    );
    final Iterable<DecoratedBox> decorated = tester.widgetList<DecoratedBox>(
      find.descendant(of: selectedDay, matching: find.byType(DecoratedBox)),
    );
    expect(decorated, isNotEmpty);
    for (final DecoratedBox box in decorated) {
      final BoxDecoration decoration = box.decoration as BoxDecoration;
      expect(decoration.borderRadius, isNull, reason: '选中日期不得再画圆角矩形框');
      expect(decoration.shape, BoxShape.circle);
    }

    final AppColors colors = AppTheme.colors(
      tester.element(find.byKey(const ValueKey('journal-day-marker-23'))),
    );
    final BoxDecoration written =
        tester
                .widget<DecoratedBox>(
                  find.descendant(
                    of: find.byKey(const ValueKey('journal-day-marker-23')),
                    matching: find.byType(DecoratedBox),
                  ),
                )
                .decoration
            as BoxDecoration;
    expect(written.color, colors.mint);

    final BoxDecoration today =
        tester
                .widget<DecoratedBox>(
                  find.descendant(
                    of: find.byKey(const ValueKey('journal-day-marker-25')),
                    matching: find.byType(DecoratedBox),
                  ),
                )
                .decoration
            as BoxDecoration;
    expect(today.border, isNotNull);
    expect(marker(tester, 25).isToday, isTrue);
  });

  testWidgets('dateTapFollowsTodayBackfillReadOnlyBranches', (tester) async {
    final RecordingJournalNavigator navigator = RecordingJournalNavigator();
    await pumpPolicy(
      tester,
      FakeJournalRepository(
        entries: <JournalEntry>[
          sampleEntry(id: 'today', businessDate: policyToday, body: '今天'),
          sampleEntry(
            id: 'yesterday',
            businessDate: policyYesterday,
            body: '昨天',
          ),
        ],
      ),
      navigator: navigator,
    );
    // 当天已有日志：直接进入编辑页，不再走只读全文。
    await tester.tap(find.byKey(const ValueKey('journal-calendar-day-25')));
    await tester.pumpAndSettle();
    expect(find.byType(JournalEditorPage), findsOneWidget);
    expect(navigator.calls, isNot(contains('read:today')));
    await tester.tap(find.byTooltip('返回上一页'));
    await tester.pumpAndSettle();

    // 昨天已有日志：只读全文。
    await tester.tap(find.byKey(const ValueKey('journal-calendar-day-24')));
    await tester.pumpAndSettle();
    expect(navigator.calls, contains('read:yesterday'));

    // 前天为空：可补写。
    await tester.tap(find.byKey(const ValueKey('journal-calendar-day-23')));
    await tester.pumpAndSettle();
    expect(find.byType(JournalEditorPage), findsOneWidget);
    await tester.tap(find.byTooltip('返回上一页'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('journal-calendar-day-22')));
    await tester.pumpAndSettle();
    expect(find.byType(JournalEditorPage), findsNothing);
    expect(find.textContaining('仅可补写今天、昨天和前天'), findsOneWidget);
  });

  testWidgets('dateTapFollowsTodayBackfillReadOnlyAndRefresh', (tester) async {
    final RecordingJournalNavigator navigator = RecordingJournalNavigator();
    final FakeJournalRepository repository = FakeJournalRepository(
      entries: <JournalEntry>[
        sampleEntry(
          id: 'daybefore',
          businessDate: policyDayBefore,
          body: '前天已有',
        ),
      ],
    );
    await pumpPolicy(tester, repository, navigator: navigator);
    expect(find.text('2026年10月'), findsOneWidget);

    final int firstReadCount = repository.monthReads.length;
    await tester.tap(find.byKey(const ValueKey('journal-calendar-day-25')));
    await tester.pumpAndSettle();
    expect(find.byType(JournalEditorPage), findsOneWidget);
    await tester.tap(find.byTooltip('返回上一页'));
    await tester.pumpAndSettle();
    expect(find.byType(JournalEditorPage), findsNothing);
    await tester.pump();
    expect(repository.monthReads.length, greaterThan(firstReadCount));
    expect(find.text('2026年10月'), findsOneWidget);
    expect(selectedCell(), findsOneWidget);

    final int secondReadCount = repository.monthReads.length;
    await tester.tap(find.byKey(const ValueKey('journal-calendar-day-24')));
    await tester.pumpAndSettle();
    expect(find.byType(JournalEditorPage), findsOneWidget);
    await tester.tap(find.byTooltip('返回上一页'));
    await tester.pumpAndSettle();
    expect(repository.monthReads.length, greaterThan(secondReadCount));
    expect(find.text('2026年10月'), findsOneWidget);
    expect(selectedCell(), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('journal-calendar-day-23')));
    await tester.pumpAndSettle();
    expect(find.byType(JournalEditorPage), findsNothing);
    expect(navigator.calls, contains('read:daybefore'));
    expect(selectedCell(), findsOneWidget);

    // 另一半分支：今天/昨天已有进入阅读，前天缺失进入补写。
    final FakeJournalRepository existingRepo = FakeJournalRepository(
      entries: <JournalEntry>[
        sampleEntry(id: 'today', businessDate: policyToday, body: '今天已有'),
        sampleEntry(
          id: 'yesterday',
          businessDate: policyYesterday,
          body: '昨天已有',
        ),
      ],
    );
    await pumpPolicy(tester, existingRepo, navigator: navigator);
    // 当天已有日志：直接编辑；返回后刷新月历。
    await tester.tap(find.byKey(const ValueKey('journal-calendar-day-25')));
    await tester.pumpAndSettle();
    expect(find.byType(JournalEditorPage), findsOneWidget);
    expect(navigator.calls, isNot(contains('read:today')));
    await tester.tap(find.byTooltip('返回上一页'));
    await tester.pumpAndSettle();
    // 昨天已有日志：只读全文。
    await tester.tap(find.byKey(const ValueKey('journal-calendar-day-24')));
    await tester.pumpAndSettle();
    expect(navigator.calls, contains('read:yesterday'));
    // 前天为空：可补写。
    await tester.tap(find.byKey(const ValueKey('journal-calendar-day-23')));
    await tester.pumpAndSettle();
    expect(find.byType(JournalEditorPage), findsOneWidget);
    await tester.tap(find.byTooltip('返回上一页'));
    await tester.pumpAndSettle();
    expect(selectedCell(), findsOneWidget);
  });

  testWidgets('emptyOutsideWindowHasNoCreate', (tester) async {
    await pumpPolicy(tester, FakeJournalRepository());
    await tester.tap(find.byKey(const ValueKey('journal-calendar-day-22')));
    await tester.pumpAndSettle();
    expect(find.byType(JournalEditorPage), findsNothing);
    expect(find.textContaining('仅可补写今天、昨天和前天'), findsOneWidget);
  });

  testWidgets('todayEditUpdatesSameJournal', (tester) async {
    final FakeJournalRepository repository = FakeJournalRepository(
      todayEntry: sampleEntry(
        id: 'same-id',
        businessDate: policyToday,
        body: '原正文',
      ),
    );
    await pumpPolicy(tester, repository);
    await tester.tap(find.byTooltip('创建日志'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('journal-body-field')), '更新正文');
    await tester.pump();
    await tester.tap(find.byKey(const Key('journal-save-button')));
    await tester.pumpAndSettle();
    expect(repository.todayEntry!.id, 'same-id');
    expect(repository.todayEntry!.body, '更新正文');
    expect(repository.storedEntryCount, 1);
  });

  testWidgets('returnKeepsMonthSelectedDateAndDraft', (tester) async {
    final FakeJournalRepository repository = FakeJournalRepository(
      todayEntry: sampleEntry(
        id: 'today',
        businessDate: policyToday,
        body: '今天原文',
      ),
    );
    await pumpPolicy(tester, repository);
    await tester.tap(find.byTooltip('创建日志'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('journal-body-field')),
      '未保存草稿',
    );
    await tester.pump();
    await tester.tap(find.byTooltip('返回上一页'));
    await tester.pumpAndSettle();
    expect(find.text('2026年10月'), findsOneWidget);
    expect(selectedCell(), findsOneWidget);

    await tester.tap(find.byTooltip('创建日志'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('journal-body-field')))
          .controller!
          .text,
      '未保存草稿',
    );
  });

  testWidgets('recentThreeDaySummaryUsesTodayBackfillReadOnlyBranches', (
    tester,
  ) async {
    final RecordingJournalNavigator navigator = RecordingJournalNavigator();
    await pumpPolicy(
      tester,
      FakeJournalRepository(
        entries: <JournalEntry>[
          sampleEntry(
            id: 'yesterday',
            businessDate: policyYesterday,
            body: '昨天',
          ),
          sampleEntry(
            id: 'daybefore',
            businessDate: policyDayBefore,
            body: '前天',
          ),
        ],
      ),
      navigator: navigator,
    );
    await tester.tap(find.byKey(const ValueKey('journal-recent-day-1')));
    await tester.pumpAndSettle();
    expect(navigator.calls, contains('read:yesterday'));
    await tester.tap(find.byKey(const ValueKey('journal-recent-day-2')));
    await tester.pumpAndSettle();
    expect(navigator.calls, contains('read:daybefore'));
    await tester.tap(find.byKey(const ValueKey('journal-recent-day-0')));
    await tester.pumpAndSettle();
    expect(find.byType(JournalEditorPage), findsOneWidget);
  });

  testWidgets('tappingYesterdayWithoutJournalOpensBackfillForm', (
    tester,
  ) async {
    await pumpPolicy(tester, FakeJournalRepository());
    await tester.tap(find.byKey(const ValueKey('journal-recent-day-1')));
    await tester.pumpAndSettle();
    expect(find.byType(JournalEditorPage), findsOneWidget);
  });

  testWidgets('smallScreenKeyboardAndTextScaleRemainReachable', (tester) async {
    await pumpPolicy(
      tester,
      FakeJournalRepository(),
      size: const Size(360, 800),
      scale: 1.3,
    );
    final ScrollableState scroll = tester.state<ScrollableState>(
      find
          .descendant(
            of: find.byKey(
              const PageStorageKey<String>('journal-calendar-scroll'),
            ),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(scroll.position.maxScrollExtent, greaterThan(0));
    for (var index = 0; index < 3; index++) {
      expect(find.byKey(ValueKey('journal-recent-day-$index')), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('monthFailureKeepsSkeletonAndRetry', (tester) async {
    final FakeJournalRepository repository = FakeJournalRepository(
      historyFailure: const JournalFailure(
        JournalFailureKind.backendUnavailable,
        '读取失败',
      ),
    );
    await pumpPolicy(tester, repository);
    expect(find.byType(GridView), findsOneWidget);
    expect(find.textContaining('读取失败'), findsWidgets);

    repository.historyFailure = null;
    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    expect(find.byType(GridView), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
