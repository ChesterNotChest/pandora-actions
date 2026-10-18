import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_day.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_draft.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_draft_store.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_entry.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_failure.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_task_ref.dart';
import 'package:pandora_actions/field/features/journal/journal_navigator.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_layout.dart';
import 'package:pandora_actions/field/pages/field_journal_page.dart';

import 'support/journal_test_support.dart';

Future<void> pumpJournalPage(
  WidgetTester tester, {
  required FakeJournalRepository repository,
  JournalNavigator? navigator,
  JournalClock? clock,
  ThemeData? theme,
  Size surface = const Size(400, 900),
  bool settle = true,
  JournalDraftStore? draftStore,
}) async {
  tester.view.physicalSize = surface * 3.0;
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    journalTestHost(
      FieldJournalPage(
        repository: repository,
        navigator: navigator,
        clock: clock ?? TestJournalClock(journalTestInstant),
        // 每个用例一份本机保存点：草稿的跨实例恢复属于被测行为，
        // 但不能让用例之间互相影响。
        draftStore: draftStore ?? InMemoryJournalDraftStore(),
      ),
      theme: theme,
    ),
  );
  if (settle) {
    await tester.pumpAndSettle();
    return;
  }
  // 放不下的单行文本会自动滚动（Timer 驱动），这类用例不用 pumpAndSettle，
  // 只用短时 pump 让微任务与首帧走完。
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 16));
  await tester.pump(const Duration(milliseconds: 16));
}

Finder workedField() => find.byType(PaperTextField).at(0);

Finder planField() => find.byType(PaperTextField).at(1);

/// 等一段**有限**帧：对话框 / 选择面板的开合不必等「静止」。
///
/// 页面里存在会持续出帧的东西（单行文本自动滚动、提交中的进度指示），
/// `pumpAndSettle` 只会等下去并超时，反而掩盖真正的行为断言。
Future<void> pumpRouteFrames(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 150));
  await tester.pump(const Duration(milliseconds: 150));
  await tester.pump(const Duration(milliseconds: 150));
}

void main() {
  group('当天编辑主页面：首屏结构', () {
    testWidgets('编辑区约占可用内容高度 70%，首屏底部露出「历史日志 · 查看全部」，主页面没有历史摘要列表', (
      WidgetTester tester,
    ) async {
      final FakeJournalRepository repository = FakeJournalRepository();

      await pumpJournalPage(tester, repository: repository);

      final double bodyHeight = tester
          .getSize(find.byKey(const Key('journal-body')))
          .height;
      final double editorHeight = tester
          .getSize(find.byKey(const Key('journal-editor-area')))
          .height;

      expect(bodyHeight, greaterThan(300));
      expect(
        editorHeight / bodyHeight,
        closeTo(JournalLayout.editorViewportFraction, 0.02),
      );

      final Rect body = tester.getRect(find.byKey(const Key('journal-body')));
      final Rect entry = tester.getRect(
        find.byKey(const Key('journal-history-entry')),
      );
      expect(entry.bottom, lessThanOrEqualTo(body.bottom + 0.5));
      expect(find.text('历史日志 · 查看全部'), findsOneWidget);

      // 主页面只显示当天编辑区与入口：不嵌入历史摘要列表、不混入任务列表。
      expect(find.byKey(const Key('journal-history-list')), findsNothing);
      // 未进入历史子视图：不预取历史数据。
      expect(repository.historyCallCount, 0);
    });

    testWidgets('正文日期栏按统一格式显示当天日期，右侧没有修改按钮', (WidgetTester tester) async {
      await pumpJournalPage(tester, repository: FakeJournalRepository());

      expect(find.text(journalTestBusinessDateLabel), findsOneWidget);
      // 日期栏右侧不保留「修改」按钮（修改与重写是编辑区动作）。
      expect(find.text('修改'), findsNothing);
    });

    testWidgets('页眉不放刷新入口，也不显示栏目名', (WidgetTester tester) async {
      await pumpJournalPage(tester, repository: FakeJournalRepository());

      expect(find.byIcon(Icons.refresh), findsNothing);
      expect(find.text('刷新'), findsNothing);
      expect(find.text('日志'), findsNothing);
      expect(PageHeader.exposesRefreshAction, isFalse);
    });

    testWidgets('深色主题下同样渲染当天编辑区', (WidgetTester tester) async {
      await pumpJournalPage(
        tester,
        repository: FakeJournalRepository(todayEntry: sampleEntry()),
        theme: AppTheme.dark(),
      );

      expect(find.byType(PaperTextField), findsNWidgets(2));
      expect(tester.takeException(), isNull);
    });
  });

  group('每人每天一条：进入当天已有日志', () {
    testWidgets('当天已有日志时进入该条并预填草稿，按钮为保存修改', (WidgetTester tester) async {
      final FakeJournalRepository repository = FakeJournalRepository(
        todayEntry: sampleEntry(id: 'jrn-9', worked: '已有原文', plan: '已有计划'),
      );

      await pumpJournalPage(tester, repository: repository);

      expect(find.text('已有原文'), findsOneWidget);
      expect(find.text('已有计划'), findsOneWidget);
      expect(find.text('保存修改'), findsOneWidget);
      expect(find.text('今天已有日志：保存会更新当天同一条，不会新建第二条。'), findsOneWidget);
      expect(repository.todayLoadCount, 1);
    });

    testWidgets('当天没有日志时是新建，不伪造内容', (WidgetTester tester) async {
      await pumpJournalPage(tester, repository: FakeJournalRepository());

      expect(find.text('保存日志'), findsOneWidget);
      expect(find.text('今天还没有日志：保存后创建当天这一条。'), findsOneWidget);
    });
  });

  group('保存与校验', () {
    testWidgets('填写两部分并保存：创建当天一条，按钮与提示更新', (WidgetTester tester) async {
      final FakeJournalRepository repository = FakeJournalRepository();
      await pumpJournalPage(tester, repository: repository);

      await tester.enterText(workedField(), '完成日志页');
      await tester.enterText(planField(), '明天补测试');
      await tester.pump();

      await tester.tap(find.byKey(const Key('journal-save-button')));
      await tester.pumpAndSettle();

      expect(repository.saveCount, 1);
      expect(repository.storedEntryCount, 1);
      expect(repository.todayEntry?.workedText, '完成日志页');
      expect(find.text('日志已保存。'), findsOneWidget);
      expect(find.text('保存修改'), findsOneWidget);
    });

    testWidgets('只填一部分也能保存（不强制两段都有内容）', (WidgetTester tester) async {
      final FakeJournalRepository repository = FakeJournalRepository();
      await pumpJournalPage(tester, repository: repository);

      // 后续计划留空，只填当天工作。
      await tester.enterText(workedField(), '只写了当天工作');
      await tester.tap(find.byKey(const Key('journal-save-button')));
      await tester.pumpAndSettle();

      expect(repository.saveCount, 1);
      expect(repository.todayEntry?.workedText, '只写了当天工作');
      expect(repository.todayEntry?.planText, isEmpty);
      expect(find.text('日志已保存。'), findsOneWidget);
    });

    testWidgets('原文按输入原样保存：不 trim、不改写', (WidgetTester tester) async {
      final FakeJournalRepository repository = FakeJournalRepository();
      await pumpJournalPage(tester, repository: repository);

      await tester.enterText(workedField(), '  有首尾空格的工作  ');
      await tester.enterText(planField(), '  有首尾空格的计划  ');
      await tester.tap(find.byKey(const Key('journal-save-button')));
      await tester.pumpAndSettle();

      expect(repository.savedDrafts.single.workedText, '  有首尾空格的工作  ');
      expect(repository.savedDrafts.single.planText, '  有首尾空格的计划  ');
      expect(repository.todayEntry?.workedText, '  有首尾空格的工作  ');
      expect(find.text('  有首尾空格的工作  '), findsOneWidget);
    });

    testWidgets('服务端字段拒绝：就地显示字段文字并保留草稿', (WidgetTester tester) async {
      final FakeJournalRepository repository = FakeJournalRepository(
        saveFailure: const JournalFailure(
          JournalFailureKind.validationFailed,
          '原文不符合要求。',
          fieldMessages: <JournalField, String>{
            JournalField.worked: '请检查当天工作内容',
          },
        ),
      );
      await pumpJournalPage(tester, repository: repository);

      await tester.enterText(workedField(), '我写的内容');
      await tester.enterText(planField(), '我的计划');
      await tester.tap(find.byKey(const Key('journal-save-button')));
      await tester.pumpAndSettle();

      expect(repository.saveCount, 1);
      expect(repository.storedEntryCount, 0);
      expect(find.text('原文不符合要求。'), findsOneWidget);
      expect(find.text('请检查当天工作内容'), findsOneWidget);
      expect(find.text('我写的内容'), findsOneWidget);
      expect(find.text('我的计划'), findsOneWidget);
    });

    testWidgets('报告生成失败：保存结果与报告失败分别反馈，原文不回滚', (WidgetTester tester) async {
      final FakeJournalRepository repository = FakeJournalRepository(
        reportStateAfterSave: JournalReportState.failed,
        reportMessageAfterSave: '模型输出不合格',
      );
      await pumpJournalPage(tester, repository: repository);

      await tester.enterText(workedField(), '完成日志页');
      await tester.enterText(planField(), '明天补测试');
      await tester.tap(find.byKey(const Key('journal-save-button')));
      await tester.pumpAndSettle();

      expect(find.textContaining('日志已保存'), findsWidgets);
      expect(find.textContaining('模型输出不合格'), findsOneWidget);
      expect(repository.storedEntryCount, 1);
      expect(find.text('保存修改'), findsOneWidget);
    });

    testWidgets('未注入 repository 时如实报未连接，不显示为空日志或假保存', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1200, 2700);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(journalTestHost(const FieldJournalPage()));
      await tester.pumpAndSettle();

      expect(find.textContaining('暂时无法读取'), findsWidgets);
      expect(find.byType(PaperTextField), findsNothing);
      expect(find.byKey(const Key('journal-save-button')), findsNothing);
      // 失败不是「空日志」：数据区提供重试入口。
      expect(find.byType(PaperButton), findsWidgets);
    });

    testWidgets('无权限时呈现权限态而不是空日志', (WidgetTester tester) async {
      final FakeJournalRepository repository = FakeJournalRepository(
        todayFailure: const JournalFailure(
          JournalFailureKind.permissionDenied,
          '当前账号无权查看该日志',
        ),
      );
      await pumpJournalPage(tester, repository: repository);

      expect(find.text('当前账号无权查看该日志'), findsOneWidget);
      expect(find.byType(PaperTextField), findsNothing);
    });
  });

  group('整篇重写与引用任务', () {
    testWidgets('整篇重写：确认后清空原文，保存覆盖当天同一条', (WidgetTester tester) async {
      final FakeJournalRepository repository = FakeJournalRepository(
        todayEntry: sampleEntry(id: 'jrn-7', worked: '旧原文', plan: '旧计划'),
      );
      await pumpJournalPage(tester, repository: repository);

      await tester.tap(find.byKey(const Key('journal-rewrite-button')));
      await pumpRouteFrames(tester);
      expect(find.text('整篇重写当天日志'), findsOneWidget);

      await tester.tap(find.text('确认重写'));
      await pumpRouteFrames(tester);

      expect(find.text('整篇重写当天日志'), findsNothing);
      expect(find.text('旧原文'), findsNothing);
      expect(repository.saveCount, 0);

      await tester.enterText(workedField(), '新原文');
      await tester.enterText(planField(), '新计划');
      await tester.tap(find.byKey(const Key('journal-save-button')));
      await pumpRouteFrames(tester);

      expect(repository.storedEntryCount, 1);
      expect(repository.todayEntry?.id, 'jrn-7');
      expect(repository.todayEntry?.workedText, '新原文');
    });

    testWidgets('整篇重写可取消：原文保持不变', (WidgetTester tester) async {
      final FakeJournalRepository repository = FakeJournalRepository(
        todayEntry: sampleEntry(worked: '旧原文', plan: '旧计划'),
      );
      await pumpJournalPage(tester, repository: repository);

      await tester.tap(find.byKey(const Key('journal-rewrite-button')));
      await pumpRouteFrames(tester);
      expect(find.text('整篇重写当天日志'), findsOneWidget);

      await tester.tap(find.text('取消'));
      await pumpRouteFrames(tester);

      expect(find.text('整篇重写当天日志'), findsNothing);
      expect(find.text('旧原文'), findsOneWidget);
      expect(repository.saveCount, 0);
    });

    testWidgets('手动引用任务：选择后进入当天草稿，可移除，保存时随原文提交', (WidgetTester tester) async {
      final FakeJournalRepository repository = FakeJournalRepository(
        tasks: <JournalTaskRef>[
          sampleTask('t1', title: '整理需求'),
          sampleTask('t2', title: '联调接口'),
        ],
      );
      await pumpJournalPage(tester, repository: repository);

      await tester.enterText(workedField(), '完成日志页');
      await tester.enterText(planField(), '明天补测试');
      await tester.pump();

      await tester.tap(find.text('引用任务'));
      await pumpRouteFrames(tester);

      expect(find.byKey(const Key('journal-task-option-t1')), findsOneWidget);
      await tester.tap(find.byKey(const Key('journal-task-option-t1')));
      await tester.pump();
      expect(find.text('已选 1 条'), findsOneWidget);

      await tester.tap(find.byKey(const Key('journal-task-picker-confirm')));
      await pumpRouteFrames(tester);

      // 确认只更新草稿，不代表已保存。
      expect(
        find.byKey(const ValueKey<String>('journal-reference-t1')),
        findsOneWidget,
      );
      expect(repository.saveCount, 0);

      await tester.tap(find.byKey(const Key('journal-save-button')));
      await pumpRouteFrames(tester);

      expect(repository.todayEntry?.references.single.taskId, 't1');
      expect(repository.todayEntry?.references.single.title, '整理需求');

      // 移除引用只影响草稿集合。
      await tester.tap(
        find.byKey(const ValueKey<String>('journal-reference-remove-t1')),
      );
      await pumpRouteFrames(tester);
      expect(
        find.byKey(const ValueKey<String>('journal-reference-t1')),
        findsNothing,
      );
    });

    testWidgets('引用任务选择可取消：不改变原有引用', (WidgetTester tester) async {
      final FakeJournalRepository repository = FakeJournalRepository(
        todayEntry: sampleEntry(
          references: <JournalTaskRef>[sampleTask('t1', title: '已有引用')],
        ),
        tasks: <JournalTaskRef>[sampleTask('t1', title: '已有引用')],
      );
      await pumpJournalPage(tester, repository: repository);

      await tester.tap(find.text('引用任务'));
      await pumpRouteFrames(tester);
      expect(find.text('已选 1 条'), findsOneWidget);

      await tester.tap(find.text('取消'));
      await pumpRouteFrames(tester);

      expect(
        find.byKey(const ValueKey<String>('journal-reference-t1')),
        findsOneWidget,
      );
      expect(find.text('已选 1 条'), findsNothing);
    });
  });

  group('刷新、草稿与取消', () {
    testWidgets('下拉刷新重新读取当天日志且不覆盖未保存草稿', (WidgetTester tester) async {
      final FakeJournalRepository repository = FakeJournalRepository(
        todayEntry: sampleEntry(worked: '服务端原文', plan: '服务端计划'),
      );
      await pumpJournalPage(tester, repository: repository);

      await tester.enterText(workedField(), '我正在写的内容');
      await tester.pump();

      await tester.drag(
        find.byKey(const Key('journal-body')),
        const Offset(0, 240),
      );
      await tester.pumpAndSettle();

      expect(repository.todayLoadCount, greaterThanOrEqualTo(2));
      expect(find.text('我正在写的内容'), findsOneWidget);
      expect(repository.saveCount, 0);
    });

    testWidgets('首次读取失败后可下拉刷新恢复', (WidgetTester tester) async {
      final FakeJournalRepository repository = FakeJournalRepository(
        todayFailure: journalBackendUnavailable,
        todayEntry: sampleEntry(worked: '服务端原文'),
      );
      await pumpJournalPage(tester, repository: repository);
      expect(find.textContaining('暂时无法读取'), findsWidgets);

      repository.todayFailure = null;
      await tester.drag(
        find.byKey(const Key('journal-body')),
        const Offset(0, 240),
      );
      await tester.pumpAndSettle();

      expect(find.text('服务端原文'), findsOneWidget);
      expect(find.text('保存修改'), findsOneWidget);
    });
  });

  group('东八区跨日', () {
    testWidgets('跨过业务日界后拒绝保存、给出说明并可载入今天', (WidgetTester tester) async {
      final TestJournalClock clock = TestJournalClock(journalTestInstant);
      final FakeJournalRepository repository = FakeJournalRepository(
        todayEntry: sampleEntry(id: 'jrn-8', worked: '昨天原文', plan: '昨天计划'),
      );
      await pumpJournalPage(tester, repository: repository, clock: clock);

      // 跨过东八区日界：业务日变为 2026-09-02。
      clock.instant = journalTestInstant.add(const Duration(hours: 16));
      await tester.enterText(workedField(), '昨天的补充');
      await tester.tap(find.byKey(const Key('journal-save-button')));
      await pumpRouteFrames(tester);

      expect(repository.saveCount, 0);
      expect(find.textContaining('已跨过当天零点'), findsWidgets);
      expect(find.text('载入今天'), findsOneWidget);

      // 载入今天：确认后按新业务日读取，旧草稿不再带入新的一天。
      repository.todayEntry = sampleEntry(
        id: 'jrn-today',
        businessDate: journalNextBusinessDate,
        worked: '今天的工作',
        plan: '今天的计划',
      );
      await tester.tap(find.text('载入今天'));
      await pumpRouteFrames(tester);
      expect(find.text('载入今天的日志'), findsOneWidget);

      await tester.tap(find.text('确认载入今天'));
      await pumpRouteFrames(tester);

      expect(find.text('今天的工作'), findsOneWidget);
      expect(find.textContaining('已跨过当天零点'), findsNothing);
    });
  });

  group('小屏、字号放大与长文本', () {
    testWidgets('小屏 + 字号放大：两部分结构与保存、重写动作仍完整可用', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(960, 1560);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);

      final FakeJournalRepository repository = FakeJournalRepository(
        todayEntry: sampleEntry(worked: '已有原文', plan: '已有计划'),
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: Builder(
              builder: (BuildContext context) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: const TextScaler.linear(1.6)),
                child: FieldJournalPage(repository: repository),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(PaperTextField), findsNWidgets(2));
      expect(tester.takeException(), isNull);

      await tester.scrollUntilVisible(
        find.byKey(const Key('journal-save-button')),
        120,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.byKey(const Key('journal-save-button')), findsOneWidget);
      expect(find.byKey(const Key('journal-rewrite-button')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('放不下的引用任务名仍可读，不改变所在行宽与位置', (WidgetTester tester) async {
      final String longTitle = '这是一个非常长的任务名称' * 6;
      final FakeJournalRepository repository = FakeJournalRepository(
        todayEntry: sampleEntry(
          references: <JournalTaskRef>[sampleTask('t1', title: longTitle)],
        ),
      );
      // 文本真的放不下时字符会自动滚动（Timer 驱动）：本用例改用短时 pump。
      await pumpJournalPage(tester, repository: repository, settle: false);

      final Finder row = find.byKey(
        const ValueKey<String>('journal-reference-t1'),
      );
      expect(row, findsOneWidget);
      final Rect before = tester.getRect(row);

      // 放不下：文字自身可横向滚动到末尾（按住拖动 / 自动滚动都只移动文字）。
      final ScrollableState inner = tester.state<ScrollableState>(
        find.descendant(of: row, matching: find.byType(Scrollable)).first,
      );
      expect(inner.position.maxScrollExtent, greaterThan(0));
      inner.position.jumpTo(inner.position.maxScrollExtent);
      await tester.pump(const Duration(milliseconds: 16));

      // 读到末尾不改变所在行的宽度与位置。
      expect(tester.getRect(row), before);
      expect(tester.takeException(), isNull);
    });
  });

  group('从子视图返回', () {
    testWidgets('进入历史列表再返回：未保存草稿、引用与页面位置保持不变', (WidgetTester tester) async {
      final FakeJournalRepository repository = FakeJournalRepository(
        todayEntry: sampleEntry(
          references: <JournalTaskRef>[sampleTask('t1', title: '已有引用')],
        ),
      );
      await pumpJournalPage(
        tester,
        repository: repository,
        navigator: const PushingJournalNavigator(),
      );

      await tester.enterText(workedField(), '未保存的工作');
      await tester.enterText(planField(), '未保存的计划');
      await tester.pump();

      await tester.tap(find.byKey(const Key('journal-history-entry')));
      await tester.pumpAndSettle();
      expect(find.text('历史列表子视图（测试）'), findsOneWidget);

      tester.state<NavigatorState>(find.byType(Navigator).last).pop();
      await tester.pumpAndSettle();

      expect(find.text('未保存的工作'), findsOneWidget);
      expect(find.text('未保存的计划'), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('journal-reference-t1')),
        findsOneWidget,
      );
      expect(repository.saveCount, 0);
      expect(repository.todayLoadCount, 1);
    });

    testWidgets('点「历史日志 · 查看全部」导航到历史列表子视图', (WidgetTester tester) async {
      final RecordingJournalNavigator navigator = RecordingJournalNavigator();
      await pumpJournalPage(
        tester,
        repository: FakeJournalRepository(),
        navigator: navigator,
      );

      await tester.tap(find.byKey(const Key('journal-history-entry')));
      await tester.pump();

      expect(navigator.calls, <String>['history']);
    });

    testWidgets('页面被路由销毁重建后恢复未保存草稿（从历史列表返回）', (WidgetTester tester) async {
      final InMemoryJournalDraftStore store = InMemoryJournalDraftStore();
      final FakeJournalRepository repository = FakeJournalRepository(
        todayEntry: sampleEntry(id: 'jrn-1', worked: '服务端原文', plan: '服务端计划'),
      );
      await pumpJournalPage(tester, repository: repository, draftStore: store);

      await tester.enterText(workedField(), '未保存的工作');
      await tester.enterText(planField(), '未保存的计划');
      await tester.pump();
      expect(store.entryCount, 1);
      expect(repository.saveCount, 0);

      // 模拟外壳在进入历史列表/只读全文时销毁并重建日志页：
      // 新页面实例 + 同一份本机保存点。
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await pumpJournalPage(tester, repository: repository, draftStore: store);

      expect(find.text('未保存的工作'), findsOneWidget);
      expect(find.text('未保存的计划'), findsOneWidget);
      expect(find.textContaining('已恢复本机未保存的草稿'), findsOneWidget);
      expect(repository.saveCount, 0);

      // 保存成功后清空本机草稿，且只更新当天同一条。
      await tester.tap(find.byKey(const Key('journal-save-button')));
      await tester.pumpAndSettle();

      expect(repository.storedEntryCount, 1);
      expect(repository.todayEntry?.id, 'jrn-1');
      expect(store.entryCount, 0);
      expect(find.text('日志已保存。'), findsOneWidget);
    });
  });
}
