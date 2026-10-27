import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_failure.dart';
import 'package:pandora_actions/field/features/journal/journal_navigator.dart';
import 'package:pandora_actions/field/features/journal/state/journal_editor_controller.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_day_marker.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_history_page.dart';
import 'package:pandora_actions/field/navigation/field_page_visibility.dart';
import 'package:pandora_actions/field/pages/field_journal_page.dart';

import 'support/journal_test_support.dart';

Widget historyHost(
  Widget page,
  FieldPageVisibilityController controller,
  bool visible,
) {
  return journalTestHost(
    FieldPageScope(controller: controller, isVisible: visible, child: page),
  );
}

Future<void> pumpHistoryPage(
  WidgetTester tester, {
  required FakeJournalRepository repository,
  JournalNavigator? navigator,
  bool visible = true,
  Size surface = const Size(400, 900),
}) async {
  tester.view.physicalSize = surface * 3.0;
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
  final FieldPageVisibilityController controller =
      FieldPageVisibilityController(visible: visible);
  addTearDown(controller.dispose);
  await tester.pumpWidget(
    historyHost(
      JournalHistoryPage(repository: repository, navigator: navigator),
      controller,
      visible,
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('独立历史列表子视图', () {
    testWidgets('进入后才读取，按日期倒序展示统一格式日期', (WidgetTester tester) async {
      final FakeJournalRepository repository = FakeJournalRepository(
        history: sampleHistory(count: 3),
      );

      await pumpHistoryPage(tester, repository: repository);

      expect(repository.historyCallCount, 1);
      expect(find.text('历史日志'), findsOneWidget);
      expect(find.text('2026.09.01 周二'), findsOneWidget);
      expect(find.text('2026.08.31 周一'), findsOneWidget);
      expect(find.text('2026.08.30 周日'), findsOneWidget);

      final Rect newest = tester.getRect(find.text('2026.09.01 周二'));
      final Rect older = tester.getRect(find.text('2026.08.31 周一'));
      expect(newest.top, lessThan(older.top));
    });

    testWidgets('historyOpensReadOnlyFullText', (WidgetTester tester) async {
      final RecordingJournalNavigator navigator = RecordingJournalNavigator();
      final FakeJournalRepository repository = FakeJournalRepository(
        history: sampleHistory(count: 2),
      );

      await pumpHistoryPage(
        tester,
        repository: repository,
        navigator: navigator,
      );

      await tester.tap(find.text('2026.09.01 周二'));
      await tester.pump();

      expect(navigator.calls, <String>['read:jrn-h0']);
    });

    testWidgets('不提供搜索、筛选或统计功能', (WidgetTester tester) async {
      final FakeJournalRepository repository = FakeJournalRepository(
        history: sampleHistory(count: 3),
      );

      await pumpHistoryPage(tester, repository: repository);

      expect(find.byType(TextField), findsNothing);
      expect(find.byType(PaperTextField), findsNothing);
      expect(find.text('搜索'), findsNothing);
      expect(find.text('筛选'), findsNothing);
      expect(find.text('统计'), findsNothing);
    });

    testWidgets('页眉按进入路径保留返回导航并接上「返回来源」', (WidgetTester tester) async {
      final RecordingJournalNavigator navigator = RecordingJournalNavigator();
      await pumpHistoryPage(
        tester,
        repository: FakeJournalRepository(history: sampleHistory(count: 1)),
        navigator: navigator,
      );

      final PageHeader header = tester.widget<PageHeader>(
        find.byType(PageHeader),
      );
      expect(header.showBack, isTrue);
      expect(header.onBack, isNotNull);
      header.onBack!();

      expect(navigator.calls, contains('back'));
    });
  });

  group('空、失败与结束', () {
    testWidgets('空结果呈现真实空态，不填占位条目', (WidgetTester tester) async {
      await pumpHistoryPage(tester, repository: FakeJournalRepository());

      expect(find.text('还没有历史日志'), findsOneWidget);
      expect(
        find.byKey(const PageStorageKey<String>('journal-history-list')),
        findsNothing,
      );
    });

    testWidgets('首取失败：如实失败并可重试成功', (WidgetTester tester) async {
      final FakeJournalRepository repository = FakeJournalRepository(
        history: sampleHistory(count: 2),
        historyFailure: journalBackendUnavailable,
      );

      await pumpHistoryPage(tester, repository: repository);
      expect(find.textContaining('暂时无法读取'), findsWidgets);

      repository.historyFailure = null;
      await tester.tap(find.byType(PaperButton).first);
      await pumpFrames(tester);

      expect(find.text('2026.09.01 周二'), findsOneWidget);
    });

    testWidgets('已到末尾呈现结束状态', (WidgetTester tester) async {
      await pumpHistoryPage(
        tester,
        repository: FakeJournalRepository(history: sampleHistory(count: 2)),
      );

      expect(find.text('没有更多历史日志了'), findsOneWidget);
    });

    testWidgets('下一页失败：保留已加载内容、不显示为已到末尾', (WidgetTester tester) async {
      final FakeJournalRepository repository = FakeJournalRepository(
        history: sampleHistory(count: 45),
      );
      await pumpHistoryPage(tester, repository: repository);
      expect(repository.historyCallCount, 1);

      repository.historyFailure = const JournalFailure(
        JournalFailureKind.unexpected,
        '第二页失败',
      );
      await scrollHistoryToEnd(tester);

      expect(repository.historyCallCount, greaterThanOrEqualTo(2));
      // 失败有明确文字与重试入口，且不显示为已到末尾。
      expect(find.textContaining('第二页失败'), findsOneWidget);
      expect(find.text('没有更多历史日志了'), findsNothing);
      // 已加载的首批内容保持（第 20 条仍在列表里）。
      expect(
        find.byKey(const ValueKey<String>('journal-history-item-jrn-h19')),
        findsOneWidget,
      );

      // 恢复后点重试：继续加载下一页，不从头重来，失败提示消失。
      repository.historyFailure = null;
      await tester.tap(find.text('重新加载'));
      await pumpFrames(tester);

      expect(repository.historyOffsets, contains(20));
      expect(find.textContaining('第二页失败'), findsNothing);
      expect(find.text('没有更多历史日志了'), findsNothing);
    });
    testWidgets('historyEmptyFailureAndEndAreDistinct', (
      WidgetTester tester,
    ) async {
      await pumpHistoryPage(tester, repository: FakeJournalRepository());
      expect(find.text('还没有历史日志'), findsOneWidget);
      expect(find.text('没有更多历史日志了'), findsNothing);
      expect(find.textContaining('暂时无法读取'), findsNothing);

      await pumpHistoryPage(
        tester,
        repository: FakeJournalRepository(
          history: sampleHistory(count: 2),
          historyFailure: journalBackendUnavailable,
        ),
      );
      expect(find.textContaining('暂时无法读取'), findsWidgets);
      expect(find.text('还没有历史日志'), findsNothing);
      expect(find.text('没有更多历史日志了'), findsNothing);

      await pumpHistoryPage(
        tester,
        repository: FakeJournalRepository(history: sampleHistory(count: 2)),
      );
      expect(find.text('没有更多历史日志了'), findsOneWidget);
      expect(find.text('还没有历史日志'), findsNothing);
      expect(find.textContaining('暂时无法读取'), findsNothing);
    });
  });

  group('分页与可见性', () {
    testWidgets('historyPagesToEndWithoutDuplicates', (
      WidgetTester tester,
    ) async {
      final FakeJournalRepository repository = FakeJournalRepository(
        history: sampleHistory(count: 45),
      );

      await pumpHistoryPage(tester, repository: repository);
      expect(repository.historyOffsets, <int>[0]);
      // 首批 20 条：第 21 条尚未请求，列表里也不存在。
      expect(
        find.byKey(const ValueKey<String>('journal-history-item-jrn-h20')),
        findsNothing,
      );

      await scrollHistoryToEnd(tester);

      expect(repository.historyOffsets, <int>[0, 20, 40]);
      expect(
        find.byKey(const ValueKey<String>('journal-history-item-jrn-h44')),
        findsOneWidget,
      );
      expect(find.text('没有更多历史日志了'), findsOneWidget);
    });

    testWidgets('向上拖动列表可滚动（起点不在行内单行文本上）', (WidgetTester tester) async {
      final FakeJournalRepository repository = FakeJournalRepository(
        history: sampleHistory(count: 45),
      );
      await pumpHistoryPage(tester, repository: repository);

      final ScrollController controller = historyScrollController(tester);
      expect(controller.offset, 0);

      await tester.drag(
        find.byKey(const Key('journal-history-title')),
        const Offset(0, -240),
      );
      await pumpFrames(tester);

      expect(controller.offset, greaterThan(0));
    });

    testWidgets('下拉刷新以当前查询重建首批', (WidgetTester tester) async {
      final FakeJournalRepository repository = FakeJournalRepository(
        history: sampleHistory(count: 3),
      );

      await pumpHistoryPage(tester, repository: repository);
      // 起点取区块标题（列表起点处的非文本区域）：在起点继续下拉由共用刷新组件接收。
      await tester.drag(
        find.byKey(const Key('journal-history-title')),
        const Offset(0, 300),
      );
      await pumpFrames(tester, frames: 10);

      expect(repository.historyCallCount, greaterThanOrEqualTo(2));
      expect(repository.historyOffsets.last, 0);
    });

    testWidgets('被覆盖再返回：列表位置保留、不重新取首批', (WidgetTester tester) async {
      final FakeJournalRepository repository = FakeJournalRepository(
        history: sampleHistory(count: 45),
      );
      await pumpHistoryPage(tester, repository: repository);
      await scrollHistoryToEnd(tester);

      final ScrollController controller = historyScrollController(tester);
      final double offsetBefore = controller.offset;
      expect(offsetBefore, greaterThan(0));
      final int callsBefore = repository.historyCallCount;

      // 压一个不透明路由（等价于详情/只读全文 overlay）：页面被遮挡。
      final NavigatorState navigator = tester.state<NavigatorState>(
        find.byType(Navigator).first,
      );
      navigator
          .push<void>(
            MaterialPageRoute<void>(
              builder: (BuildContext context) =>
                  const Scaffold(body: Center(child: Text('覆盖页（测试）'))),
            ),
          )
          .ignore();
      await tester.pumpAndSettle();
      expect(find.text('覆盖页（测试）'), findsOneWidget);

      // 返回来源：位置保留（PageStorageKey 恢复被重建列表的滚动位置），且不重取首批。
      navigator.pop();
      await tester.pumpAndSettle();

      expect(historyScrollController(tester).offset, offsetBefore);
      expect(repository.historyCallCount, callsBefore);
      expect(repository.historyOffsets.last, isNot(0));
    });

    testWidgets('homeDoesNotPrefetchHistory', (WidgetTester tester) async {
      final FakeJournalRepository repository = FakeJournalRepository(
        history: sampleHistory(count: 3),
      );

      await pumpHistoryPage(tester, repository: repository, visible: false);

      expect(repository.historyCallCount, 0);
      expect(find.byType(AsyncRegion), findsNothing);
      expect(
        find.byKey(const PageStorageKey<String>('journal-history-list')),
        findsNothing,
      );

      // 首页同样不预取历史；切换月份仍不得触发历史列表读取。
      await tester.pumpWidget(
        journalTestHost(
          FieldJournalPage(
            repository: repository,
            clock: TestJournalClock(journalTestInstant),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(repository.historyCallCount, 0);
      expect(find.byKey(const Key('journal-history-button')), findsNothing);
      await tester.tap(find.byTooltip('上个月'));
      await tester.pumpAndSettle();
      expect(find.text('2026年8月'), findsOneWidget);
      expect(repository.historyCallCount, 0);
    });

    testWidgets('切回可见后才读取首批', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1200, 2700);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);

      final FakeJournalRepository repository = FakeJournalRepository(
        history: sampleHistory(count: 3),
      );
      final FieldPageVisibilityController controller =
          FieldPageVisibilityController(visible: false);
      addTearDown(controller.dispose);
      final JournalHistoryPage page = JournalHistoryPage(
        repository: repository,
      );

      await tester.pumpWidget(historyHost(page, controller, false));
      await tester.pumpAndSettle();
      expect(repository.historyCallCount, 0);

      await tester.pumpWidget(historyHost(page, controller, true));
      await tester.pumpAndSettle();

      expect(repository.historyCallCount, 1);
      expect(find.text('2026.09.01 周二'), findsOneWidget);
    });
  });

  testWidgets('newTodayJournalAppearsOnlyTodayEditable', (
    WidgetTester tester,
  ) async {
    final FakeJournalRepository repository = FakeJournalRepository();
    final JournalEditorController editor = JournalEditorController(
      repository: repository,
      clock: TestJournalClock(journalTestInstant),
    );
    await editor.load();
    expect(editor.hasExistingEntry, isFalse);
    editor.updateBody('新日志正文');
    expect(editor.canSubmit, isTrue);
    final JournalSubmitOutcome outcome = await editor.submit();
    expect(outcome.status, JournalSubmitStatus.saved);
    expect(editor.canSubmit, isFalse);
    final saved = repository.todayEntry!;
    editor.dispose();

    await tester.pumpWidget(
      journalTestHost(
        FieldJournalPage(
          repository: repository,
          clock: TestJournalClock(journalTestInstant),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final JournalDayMarker monthMarker = tester.widget<JournalDayMarker>(
      find.byKey(const ValueKey<String>('journal-day-marker-1')),
    );
    expect(monthMarker.hasJournal, isTrue);
    expect(repository.historyCallCount, 0);

    repository.addHistorySummary(
      sampleSummary(saved.id, saved.businessDate, preview: saved.body),
    );
    final RecordingJournalNavigator navigator = RecordingJournalNavigator();
    await pumpHistoryPage(tester, repository: repository, navigator: navigator);
    final Finder historyItem = find.byKey(
      ValueKey<String>('journal-history-item-${saved.id}'),
    );
    expect(historyItem, findsOneWidget);
    await tester.tap(historyItem);
    await tester.pump();
    expect(navigator.calls, contains('read:${saved.id}'));

    final JournalEditorController today = JournalEditorController(
      repository: repository,
      clock: TestJournalClock(journalTestInstant),
    );
    await today.load();
    expect(today.hasExistingEntry, isTrue);
    expect(today.canSubmit, isFalse);
    today.updateBody('今天仍可编辑');
    expect(today.canSubmit, isTrue);
    today.dispose();
  });
}
