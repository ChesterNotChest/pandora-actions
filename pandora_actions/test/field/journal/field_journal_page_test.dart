import 'dart:async';
import 'dart:ui' show SemanticsAction, Tristate;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/annotations/annotation_repository.dart';

import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_day.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_draft.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_draft_store.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_entry.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_failure.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_task_ref.dart';
import 'package:pandora_actions/field/features/journal/journal_navigator.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_compact_action_button.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_layout.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_task_picker_page.dart';
import 'package:pandora_actions/field/navigation/field_page_visibility.dart';
import 'package:pandora_actions/field/navigation/journal_face.dart';
import 'package:pandora_actions/field/navigation/journal_faces_host.dart';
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
      JournalEditorPage(
        repository: repository,
        navigator: navigator,
        clock: clock ?? TestJournalClock(journalTestInstant),
        draftStore: draftStore ?? InMemoryJournalDraftStore(),
      ),
      theme: theme,
    ),
  );
  if (settle) {
    await tester.pumpAndSettle();
    return;
  }
  await pumpRouteFrames(tester);
}

/// 带真实顶部安全区、可调字号和双面作用域的日志主页宿主。
///
/// 页眉断言需要这两项：状态栏安全区与「日志 / 个人十大任务」切换作用域。
Future<void> pumpJournalScopedPage(
  WidgetTester tester, {
  required FakeJournalRepository repository,
  Size surface = const Size(390, 844),
  double textScale = 1.3,
  ThemeData? theme,
  JournalFaceController? face,
  FieldPageVisibilityController? visibility,
  JournalClock? clock,
  JournalDraftStore? draftStore,
}) async {
  tester.view.physicalSize = surface * 3.0;
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);

  Widget page = JournalEditorPage(
    repository: repository,
    clock: clock ?? TestJournalClock(journalTestInstant),
    draftStore: draftStore ?? InMemoryJournalDraftStore(),
  );
  if (face != null) {
    page = FieldJournalFaceScope(
      controller: face,
      face: JournalFace.journal,
      child: page,
    );
  }
  if (visibility != null) {
    page = FieldPageScope(
      controller: visibility,
      isVisible: visibility.isVisible,
      child: page,
    );
  }

  await tester.pumpWidget(
    MaterialApp(
      theme: theme ?? AppTheme.light(),
      builder: (BuildContext context, Widget? child) {
        final MediaQueryData media = MediaQuery.of(context);
        return MediaQuery(
          data: media.copyWith(
            textScaler: TextScaler.linear(textScale),
            padding: const EdgeInsets.only(top: 24),
            viewPadding: const EdgeInsets.only(top: 24),
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: Scaffold(body: page),
    ),
  );
  await pumpRouteFrames(tester);
}

Finder bodyField() => find.byKey(const Key('journal-body-field'));

Finder saveButton() => find.byKey(const Key('journal-save-button'));

Finder cancelButton() => find.byKey(const Key('journal-cancel-changes-button'));

Future<void> pumpRouteFrames(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 150));
  await tester.pump(const Duration(milliseconds: 150));
  await tester.pump(const Duration(milliseconds: 150));
}

Future<void> tapSave(WidgetTester tester) async {
  await tester.tap(saveButton());
  await pumpRouteFrames(tester);
}

void main() {
  group('当天编辑主页面', () {
    testWidgets('独立编辑页保留正文引用与保存，不显示月历历史入口', (tester) async {
      final FakeJournalRepository repository = FakeJournalRepository(
        todayEntry: sampleEntry(
          body: '正文内容',
          references: <JournalTaskRef>[sampleTask('t1', title: '任务一')],
        ),
      );

      await pumpJournalPage(tester, repository: repository);

      final double bodyHeight = tester
          .getSize(find.byKey(const Key('journal-body')))
          .height;
      final double editorHeight = tester
          .getSize(find.byKey(const Key('journal-editor-area')))
          .height;

      expect(bodyHeight, greaterThan(300));
      expect(editorHeight, greaterThan(100));
      expect(editorHeight, lessThan(bodyHeight));

      expect(find.text('历史日志 · 查看全部'), findsNothing);
      expect(find.byKey(const Key('journal-history-list')), findsNothing);
      expect(find.text('已引用任务'), findsOneWidget);
      expect(repository.historyCallCount, 0);

      expect(find.text('保存'), findsOneWidget);
      expect(find.byKey(const Key('journal-save-circle')), findsNothing);
      expect(tester.getSize(saveButton()).width, greaterThanOrEqualTo(48));
      expect(tester.getSize(saveButton()).height, greaterThanOrEqualTo(48));

      // “引用任务”是紧凑次要胶囊：约 32dp 视觉高、无图标，48dp 命中区。
      final Finder pickButton = find.byKey(
        const Key('journal-pick-references-button'),
      );
      expect(tester.getSize(pickButton).height, greaterThanOrEqualTo(48));
      expect(
        tester
            .getSize(find.byKey(const Key('journal-pick-references-pill')))
            .height,
        closeTo(32, 2),
      );
      expect(
        find.descendant(of: pickButton, matching: find.byType(PaperIcon)),
        findsNothing,
      );
    });

    testWidgets('日期只出现一次且实际位于页眉，正文只有一个输入区', (tester) async {
      final JournalFaceController face = JournalFaceController();
      addTearDown(face.dispose);
      await pumpJournalScopedPage(
        tester,
        repository: FakeJournalRepository(),
        face: face,
      );

      expect(find.text(journalTestBusinessDateLabel), findsOneWidget);
      final Finder headerDate = find.byKey(const Key('journal-header-date'));
      expect(headerDate, findsOneWidget);
      expect(
        find.descendant(of: find.byType(PageHeader), matching: headerDate),
        findsOneWidget,
        reason: '当天日期必须是真实 PageHeader 的内容',
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('journal-body')),
          matching: headerDate,
        ),
        findsNothing,
        reason: '正文不再重复日期',
      );
      expect(find.byKey(const Key('journal-date-bar')), findsNothing);
      expect(find.text('当天工作'), findsNothing);
      expect(find.text('后续计划'), findsNothing);
      expect(bodyField(), findsOneWidget);
      expect(find.text('正文'), findsOneWidget);
    });

    testWidgets('页眉仍是共享 PageHeader：只有当天日期，不放刷新入口，也不放「个人十大任务」入口', (
      tester,
    ) async {
      final JournalFaceController face = JournalFaceController();
      addTearDown(face.dispose);
      await pumpJournalScopedPage(
        tester,
        repository: FakeJournalRepository(),
        face: face,
      );

      final Finder header = find.byType(PageHeader);
      expect(header, findsOneWidget);
      expect(find.byIcon(Icons.refresh), findsNothing);
      expect(find.text('刷新'), findsNothing);
      expect(find.text('日志'), findsNothing);
      expect(PageHeader.exposesRefreshAction, isFalse);

      final Finder date = find.byKey(const Key('journal-header-date'));
      expect(find.descendant(of: header, matching: date), findsOneWidget);
      // 入口已移到视图页眉：日志页眉不再提供翻转动作。
      expect(
        find.byTooltip('切换到个人十大任务'),
        findsNothing,
        reason: '「个人十大任务」入口只在视图页眉',
      );
      expect(find.byTooltip('个人十大任务'), findsNothing, reason: '页眉里没有该入口的提示或命中区');
      final Rect dateRect = tester.getRect(date);
      expect(dateRect.top, greaterThanOrEqualTo(tester.getRect(header).top));
      expect(dateRect.bottom, lessThanOrEqualTo(tester.getRect(header).bottom));
      expect(tester.takeException(), isNull);
    });

    testWidgets('360/420 宽、1.3 字号：页眉日期不溢出且仍在页眉内', (tester) async {
      final JournalFaceController face = JournalFaceController();
      addTearDown(face.dispose);
      for (final double width in <double>[360, 420]) {
        await pumpJournalScopedPage(
          tester,
          repository: FakeJournalRepository(),
          surface: Size(width, width == 360 ? 800 : 900),
          face: face,
        );
        expect(
          tester.takeException(),
          isNull,
          reason: '${width.toInt()} 宽不得溢出',
        );

        final Finder header = find.byType(PageHeader);
        expect(header, findsOneWidget, reason: '${width.toInt()} 宽仍使用共享页眉');
        expect(
          tester.getSize(header).height,
          PageHeader.standardHeight + 24,
          reason: '${width.toInt()} 宽保留状态栏安全区与标准页眉高度',
        );
        final Finder date = find.byKey(const Key('journal-header-date'));
        expect(find.descendant(of: header, matching: date), findsOneWidget);
        expect(
          find.byTooltip('切换到个人十大任务'),
          findsNothing,
          reason: '${width.toInt()} 宽日志页眉也不再提供入口',
        );
        expect(find.text(journalTestBusinessDateLabel), findsOneWidget);
        expect(date.hitTestable(), findsOneWidget);
        expect(
          tester.getRect(date).bottom,
          lessThanOrEqualTo(tester.getRect(header).bottom + 0.5),
        );
      }
    });

    testWidgets('深色主题同样渲染单一正文与保存勾', (tester) async {
      await pumpJournalPage(
        tester,
        repository: FakeJournalRepository(todayEntry: sampleEntry()),
        theme: AppTheme.dark(),
      );

      expect(bodyField(), findsOneWidget);
      expect(saveButton(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('保存勾的启用与保存结果', () {
    testWidgets('保存语义动作遵守禁用及提交互斥，并实际保存正文', (tester) async {
      final semantics = tester.ensureSemantics();

      final gate = Completer<void>();
      final repository = FakeJournalRepository(
        todayEntry: sampleEntry(body: '原文'),
        saveGate: gate,
      );
      await pumpJournalPage(tester, repository: repository);
      final save = find.bySemanticsLabel('保存日志');
      expect(
        tester.getSemantics(save).getSemanticsData().flagsCollection.isButton,
        isTrue,
      );
      expect(
        tester
                .getSemantics(save)
                .getSemanticsData()
                .flagsCollection
                .isEnabled ==
            Tristate.isTrue,
        isFalse,
      );
      expect(
        tester
            .getSemantics(save)
            .getSemanticsData()
            .hasAction(SemanticsAction.tap),
        isFalse,
      );
      await tester.enterText(bodyField(), '语义保存正文');
      await tester.pump();
      final node = tester.getSemantics(save);
      expect(
        node.getSemanticsData().flagsCollection.isEnabled == Tristate.isTrue,
        isTrue,
      );
      expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
      node.owner!.performAction(node.id, SemanticsAction.tap);
      await tester.pump();
      expect(repository.saveCount, 1);
      final busy = tester.getSemantics(find.bySemanticsLabel('正在保存日志'));
      expect(
        busy.getSemanticsData().flagsCollection.isEnabled == Tristate.isTrue,
        isFalse,
      );
      expect(busy.getSemanticsData().hasAction(SemanticsAction.tap), isFalse);
      gate.complete();
      await pumpRouteFrames(tester);
      expect(repository.todayEntry?.body, '语义保存正文');
      expect(
        tester
            .getSemantics(save)
            .getSemanticsData()
            .hasAction(SemanticsAction.tap),
        isFalse,
      );
      expect(repository.saveCount, 1);
      semantics.dispose();
    });
    testWidgets('初始无改动时保存禁用，输入后启用，改回原文再次禁用', (tester) async {
      final FakeJournalRepository repository = FakeJournalRepository(
        todayEntry: sampleEntry(body: '已保存正文'),
      );
      await pumpJournalPage(tester, repository: repository);

      final JournalCompactActionButton initialButton = tester
          .widget<JournalCompactActionButton>(saveButton());
      expect(initialButton.label, '保存');
      expect(initialButton.onPressed, isNull);
      expect(repository.saveCount, 0);

      await tester.tap(saveButton());
      await pumpRouteFrames(tester);
      expect(repository.saveCount, 0);

      await tester.enterText(bodyField(), '修改后的正文');
      await tester.pump();
      final JournalCompactActionButton enabledButton = tester
          .widget<JournalCompactActionButton>(saveButton());
      expect(enabledButton.onPressed, isNotNull);
      expect(enabledButton.tooltip, '保存日志');

      await tester.enterText(bodyField(), '已保存正文');
      await tester.pump();
      final JournalCompactActionButton revertedButton = tester
          .widget<JournalCompactActionButton>(saveButton());
      expect(revertedButton.onPressed, isNull);
      await tester.tap(saveButton());
      await pumpRouteFrames(tester);
      expect(repository.saveCount, 0);
    });

    testWidgets('输入新正文并保存：同一条生效，成功后保存勾禁用', (tester) async {
      final FakeJournalRepository repository = FakeJournalRepository();
      await pumpJournalPage(tester, repository: repository);

      await tester.enterText(bodyField(), '完成日志页\n补齐测试');
      await tester.pump();
      await tapSave(tester);

      expect(repository.saveCount, 1);
      expect(repository.storedEntryCount, 1);
      expect(repository.todayEntry?.body, '完成日志页\n补齐测试');
      expect(find.text('日志已保存。'), findsOneWidget);

      final JournalCompactActionButton savedButton = tester
          .widget<JournalCompactActionButton>(saveButton());
      expect(savedButton.onPressed, isNull);
      await tester.tap(saveButton());
      await pumpRouteFrames(tester);
      expect(repository.saveCount, 1);
    });

    testWidgets('保存中显示进度并禁止重复提交', (tester) async {
      final FakeJournalRepository repository = FakeJournalRepository(
        saveDelay: const Duration(milliseconds: 120),
      );
      await pumpJournalPage(tester, repository: repository);
      await tester.enterText(bodyField(), '保存中的正文');
      await tester.pump();

      await tester.tap(saveButton());
      await tester.pump();
      expect(find.text('保存中…'), findsOneWidget);
      await tester.tap(saveButton(), warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 200));
      await pumpRouteFrames(tester);

      expect(repository.saveCount, 1);
      expect(repository.todayEntry?.body, '保存中的正文');
    });

    testWidgets('保存等待中仍可输入；旧响应不覆盖后输入，保存勾重新启用', (tester) async {
      final Completer<void> gate = Completer<void>();
      final FakeJournalRepository repository = FakeJournalRepository(
        saveGate: gate,
      );
      await pumpJournalPage(tester, repository: repository);
      await tester.enterText(bodyField(), '提交时的正文');
      await tester.pump();

      await tester.tap(saveButton());
      await tester.pump();
      expect(repository.saveCount, 1);
      expect(find.text('保存中…'), findsOneWidget);

      // 等待期间输入并未被禁用。
      await tester.enterText(bodyField(), '保存期间继续输入的正文');
      await tester.pump();
      expect(find.text('保存期间继续输入的正文'), findsOneWidget);

      gate.complete();
      await pumpRouteFrames(tester);

      expect(repository.todayEntry?.body, '提交时的正文');
      expect(find.text('保存期间继续输入的正文'), findsOneWidget);
      expect(find.textContaining('仍有未保存修改'), findsOneWidget);
      final JournalCompactActionButton save = tester
          .widget<JournalCompactActionButton>(saveButton());
      expect(save.onPressed, isNotNull);
    });

    testWidgets('服务端字段拒绝：显示正文错误并保留可再次保存的草稿', (tester) async {
      final FakeJournalRepository repository = FakeJournalRepository(
        saveFailure: const JournalFailure(
          JournalFailureKind.validationFailed,
          '正文不符合要求。',
          fieldMessages: <JournalField, String>{JournalField.body: '请检查正文内容'},
        ),
      );
      await pumpJournalPage(tester, repository: repository);
      await tester.enterText(bodyField(), '我写的内容');
      await tester.pump();
      await tapSave(tester);

      expect(repository.saveCount, 1);
      expect(find.text('请检查正文内容'), findsOneWidget);
      expect(find.text('我写的内容'), findsOneWidget);
      final JournalCompactActionButton button = tester
          .widget<JournalCompactActionButton>(saveButton());
      expect(button.onPressed, isNotNull);
    });

    testWidgets('报告失败但原文已保存：分别反馈且不保留 dirty', (tester) async {
      final FakeJournalRepository repository = FakeJournalRepository(
        reportStateAfterSave: JournalReportState.failed,
        reportMessageAfterSave: '模型输出不合格',
      );
      await pumpJournalPage(tester, repository: repository);
      await tester.enterText(bodyField(), '完成日志页');
      await tester.pump();
      await tapSave(tester);

      expect(find.textContaining('日志已保存'), findsWidgets);
      expect(find.textContaining('模型输出不合格'), findsOneWidget);
      expect(repository.storedEntryCount, 1);
      await tester.tap(saveButton());
      await pumpRouteFrames(tester);
      expect(repository.saveCount, 1);
    });

    testWidgets('报告生成中但原文已保存：正文保留，保存勾灰显并提示生成中', (tester) async {
      final FakeJournalRepository repository = FakeJournalRepository(
        reportStateAfterSave: JournalReportState.generating,
      );
      await pumpJournalPage(tester, repository: repository);
      await tester.enterText(bodyField(), '完成日志页\n等待报告');
      await tester.pump();
      await tapSave(tester);

      expect(find.textContaining('日志已保存'), findsWidgets);
      expect(find.textContaining('AI 报告正在生成'), findsOneWidget);
      expect(find.text('完成日志页\n等待报告'), findsOneWidget);
      expect(repository.storedEntryCount, 1);
      final JournalCompactActionButton savedButton = tester
          .widget<JournalCompactActionButton>(saveButton());
      expect(savedButton.onPressed, isNull);
      await tester.tap(saveButton(), warnIfMissed: false);
      await pumpRouteFrames(tester);
      expect(repository.saveCount, 1);
    });

    testWidgets('未注入 repository 时如实报未连接，不显示空正文或假保存', (tester) async {
      tester.view.physicalSize = const Size(1200, 2700);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(journalTestHost(const JournalEditorPage()));
      await tester.pumpAndSettle();

      expect(find.textContaining('暂时无法读取'), findsWidgets);
      expect(bodyField(), findsNothing);
      expect(saveButton(), findsNothing);
      expect(find.byType(PaperButton), findsWidgets);
    });

    testWidgets('无权限时呈现权限态而不是空白正文', (tester) async {
      final FakeJournalRepository repository = FakeJournalRepository(
        todayFailure: const JournalFailure(
          JournalFailureKind.permissionDenied,
          '当前账号无权查看该日志',
        ),
      );
      await pumpJournalPage(tester, repository: repository);

      expect(find.text('当前账号无权查看该日志'), findsOneWidget);
      expect(bodyField(), findsNothing);
    });
  });

  group('移除取消入口后保存与草稿保持有效', () {
    testWidgets('无取消按钮；编辑正文与引用可保存同一记录', (tester) async {
      final store = InMemoryJournalDraftStore();
      final repository = FakeJournalRepository(
        todayEntry: sampleEntry(
          body: '已保存正文',
          references: [sampleTask('t1'), sampleTask('t2')],
        ),
      );
      await pumpJournalPage(tester, repository: repository, draftStore: store);
      expect(cancelButton(), findsNothing);
      await tester.enterText(bodyField(), '新正文');
      await tester.ensureVisible(
        find.byKey(const ValueKey<String>('journal-reference-remove-t2')),
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('journal-reference-remove-t2')),
      );
      await tester.pump();
      expect(store.entryCount, 1);
      expect(cancelButton(), findsNothing);
      expect(find.text('新正文'), findsOneWidget);
      await tester.ensureVisible(saveButton());
      await tapSave(tester);
      expect(repository.saveCount, 1);
      expect(repository.todayEntry?.body, '新正文');
      expect(repository.todayEntry?.references.map((t) => t.taskId), ['t1']);
      expect(store.entryCount, 0);
    });
    testWidgets('保存中无取消入口且不重复提交；保存后的新草稿仍保留', (tester) async {
      final gate = Completer<void>();
      final repository = FakeJournalRepository(saveGate: gate);
      await pumpJournalPage(tester, repository: repository);
      await tester.enterText(bodyField(), '提交中的正文');
      await tester.pump();
      await tester.tap(saveButton());
      await tester.pump();
      expect(find.text('保存中…'), findsOneWidget);
      expect(cancelButton(), findsNothing);
      await tester.tap(saveButton());
      expect(repository.saveCount, 1);
      gate.complete();
      await pumpRouteFrames(tester);
      expect(repository.todayEntry?.body, '提交中的正文');
      await tester.enterText(bodyField(), '保存后的新草稿');
      await tester.pump();
      expect(find.text('保存后的新草稿'), findsOneWidget);
      expect(cancelButton(), findsNothing);
      expect(repository.saveCount, 1);
    });
    testWidgets('保存失败保留正文与引用草稿，重新打开仍可继续', (tester) async {
      final store = InMemoryJournalDraftStore();
      final repository = FakeJournalRepository(
        todayEntry: sampleEntry(
          body: '已保存正文',
          references: [sampleTask('t1'), sampleTask('t2')],
        ),
        saveFailure: journalBackendUnavailable,
      );
      await pumpJournalPage(tester, repository: repository, draftStore: store);
      await tester.enterText(bodyField(), '保存失败的草稿');
      await tester.ensureVisible(
        find.byKey(const ValueKey<String>('journal-reference-remove-t1')),
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('journal-reference-remove-t1')),
      );
      await tester.pump();
      await tester.ensureVisible(saveButton());
      await tapSave(tester);
      expect(repository.saveCount, 1);
      expect(store.entryCount, 1);
      expect(cancelButton(), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      await pumpJournalPage(tester, repository: repository, draftStore: store);
      expect(find.text('保存失败的草稿'), findsOneWidget);
      expect(find.byKey(const Key('journal-reference-t1')), findsNothing);
      expect(find.byKey(const Key('journal-reference-t2')), findsOneWidget);
      expect(repository.saveCount, 1);
    });
    testWidgets('跨日仍保留原业务日和另一业务日草稿，不提供取消入口', (tester) async {
      final clock = TestJournalClock(journalTestInstant);
      final store = InMemoryJournalDraftStore();
      store.write(
        'anonymous',
        journalNextBusinessDate,
        const JournalDraft(body: '今天的草稿'),
      );
      final repository = FakeJournalRepository();
      await pumpJournalPage(
        tester,
        repository: repository,
        clock: clock,
        draftStore: store,
      );
      clock.instant = journalTestInstant.add(const Duration(hours: 16));
      await tester.enterText(bodyField(), '昨天补充');
      await tester.pump();
      expect(find.textContaining('已跨过当天零点'), findsWidgets);
      expect(cancelButton(), findsNothing);
      expect(store.read('anonymous', journalTestBusinessDate)?.body, '昨天补充');
      expect(store.read('anonymous', journalNextBusinessDate)?.body, '今天的草稿');
      expect(find.text(journalTestBusinessDateLabel), findsOneWidget);
      expect(repository.saveCount, 0);
    });
  });

  group('引用任务选择与草稿', () {
    testWidgets('引用任务打开全屏选择页；取消不改草稿，确认只更新草稿', (tester) async {
      final FakeJournalRepository repository = FakeJournalRepository(
        tasks: <JournalTaskRef>[
          sampleTask('t1', title: '整理需求', status: TaskStatus.ongoing),
          sampleTask('t2', title: '联调接口', status: TaskStatus.pendingReview),
        ],
      );
      await pumpJournalPage(tester, repository: repository);
      await tester.enterText(bodyField(), '正文已写');
      await tester.pump();

      await tester.tap(find.byKey(const Key('journal-pick-references-button')));
      await pumpRouteFrames(tester);
      expect(find.byType(JournalTaskPickerPage), findsOneWidget);
      expect(find.text('引用到当日日志'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(JournalTaskPickerPage),
          matching: find.byType(PageHeader),
        ),
        findsOneWidget,
      );

      await tester.tap(
        find.byKey(const ValueKey<String>('journal-task-option-t1')),
      );
      await pumpRouteFrames(tester);
      expect(find.text('已选 1 项'), findsWidgets);
      expect(find.text('确认引用 (1)'), findsOneWidget);

      // 取消 = 系统返回/页眉返回，结果 null；不写回引用草稿。
      Navigator.of(tester.element(find.byType(JournalTaskPickerPage)))
          .pop<List<JournalTaskRef>?>(null);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(JournalTaskPickerPage), findsNothing);
      expect(repository.saveCount, 0);
      expect(find.byKey(const Key('journal-reference-t1')), findsNothing);

      await tester.tap(find.byKey(const Key('journal-pick-references-button')));
      await pumpRouteFrames(tester);
      await tester.tap(
        find.byKey(const ValueKey<String>('journal-task-option-t1')),
      );
      await pumpRouteFrames(tester);
      await tester.tap(find.byKey(const Key('journal-task-picker-confirm')));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(find.byType(JournalTaskPickerPage), findsNothing);
      expect(find.byKey(const Key('journal-reference-t1')), findsOneWidget);
      expect(repository.saveCount, 0);

      await tapSave(tester);
      expect(repository.todayEntry?.references.single.taskId, 't1');
      expect(repository.todayEntry?.body, '正文已写');
    });

    testWidgets('引用 Tag 长名可横向查看，移除按钮有语义与足够命中', (tester) async {
      const String longTitle = '跨部门联调与验收：检查日志引用任务在窄屏和放大字号下的完整可读性';
      final FakeJournalRepository repository = FakeJournalRepository(
        todayEntry: sampleEntry(
          body: '正文',
          references: <JournalTaskRef>[
            sampleTask('t1', title: longTitle, status: TaskStatus.ongoing),
            sampleTask('t2', title: '短任务'),
          ],
        ),
      );
      await pumpJournalPage(tester, repository: repository, settle: false);

      final Finder tag = find.byKey(
        const ValueKey<String>('journal-reference-t1'),
      );
      expect(tag, findsOneWidget);
      final ScrollableState inner = tester.state<ScrollableState>(
        find.descendant(of: tag, matching: find.byType(Scrollable)).first,
      );
      expect(inner.position.maxScrollExtent, greaterThan(0));
      expect(
        tester.getSize(tag).width,
        lessThanOrEqualTo(JournalLayout.referenceTagMaxWidth),
      );

      final Finder remove = find.byKey(
        const ValueKey<String>('journal-reference-remove-t1'),
      );
      final PaperIconButton removeButton = tester.widget<PaperIconButton>(
        remove,
      );
      expect(removeButton.hitSize, greaterThanOrEqualTo(44));
      expect(removeButton.semanticLabel, '移除引用：$longTitle');
      await tester.tap(remove);
      await pumpRouteFrames(tester);
      expect(tag, findsNothing);
      expect(repository.saveCount, 0);
    });

    testWidgets('引用很多时 Tag 区限高并可滚动，正文卡和保存勾仍在', (tester) async {
      final List<JournalTaskRef> refs = <JournalTaskRef>[
        for (int i = 1; i <= 8; i++)
          sampleTask('t$i', title: '任务 $i 的标题足够长以形成多行 Tag 区域'),
      ];
      final FakeJournalRepository repository = FakeJournalRepository(
        todayEntry: sampleEntry(body: '正文', references: refs),
      );
      await pumpJournalPage(tester, repository: repository);

      final Finder tagsScroll = find.byKey(
        const Key('journal-reference-tags-scroll'),
      );
      final Rect cloud = tester.getRect(tagsScroll);
      expect(
        cloud.height,
        lessThanOrEqualTo(JournalLayout.referenceTagAreaMaxHeight),
      );
      final ScrollableState scroll = tester.state<ScrollableState>(
        find
            .descendant(of: tagsScroll, matching: find.byType(Scrollable))
            .first,
      );
      expect(scroll.position.maxScrollExtent, greaterThan(0));
      expect(bodyField(), findsOneWidget);
      expect(saveButton(), findsOneWidget);
    });
  });

  group('刷新与草稿恢复', () {
    testWidgets('下拉刷新保留未保存正文，不隐式保存', (tester) async {
      final FakeJournalRepository repository = FakeJournalRepository(
        todayEntry: sampleEntry(body: '服务端正文'),
      );
      await pumpJournalPage(tester, repository: repository);

      await tester.enterText(bodyField(), '我正在写的内容');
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

    testWidgets('页面被路由销毁重建后恢复未保存草稿', (tester) async {
      final InMemoryJournalDraftStore store = InMemoryJournalDraftStore();
      final FakeJournalRepository repository = FakeJournalRepository(
        todayEntry: sampleEntry(id: 'jrn-1', body: '服务端正文'),
      );
      await pumpJournalPage(tester, repository: repository, draftStore: store);

      await tester.enterText(bodyField(), '未保存的正文');
      await tester.pump();
      expect(store.entryCount, 1);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await pumpJournalPage(tester, repository: repository, draftStore: store);

      expect(find.text('未保存的正文'), findsOneWidget);
      expect(find.textContaining('已恢复上次未保存的内容'), findsOneWidget);
      expect(find.textContaining('本机'), findsNothing);
      expect(repository.saveCount, 0);
    });

    testWidgets('离开再返回可见范围会刷新，页眉日期仍是唯一且正确', (tester) async {
      final FakeJournalRepository repository = FakeJournalRepository(
        todayEntry: sampleEntry(body: '服务端正文'),
      );
      final FieldPageVisibilityController visibility =
          FieldPageVisibilityController(visible: true);
      addTearDown(visibility.dispose);
      final InMemoryJournalDraftStore store = InMemoryJournalDraftStore();

      await pumpJournalScopedPage(
        tester,
        repository: repository,
        visibility: visibility,
        draftStore: store,
        textScale: 1.0,
      );
      expect(repository.todayLoadCount, 1);
      final Finder header = find.byType(PageHeader);
      expect(
        find.descendant(
          of: header,
          matching: find.text(journalTestBusinessDateLabel),
        ),
        findsOneWidget,
      );

      visibility.markHidden();
      await pumpJournalScopedPage(
        tester,
        repository: repository,
        visibility: visibility,
        draftStore: store,
        textScale: 1.0,
      );
      expect(repository.todayLoadCount, 1);

      visibility.markVisible();
      await pumpJournalScopedPage(
        tester,
        repository: repository,
        visibility: visibility,
        draftStore: store,
        textScale: 1.0,
      );
      await pumpRouteFrames(tester);

      expect(repository.todayLoadCount, 2, reason: '返回可见范围后刷新当天日志');
      expect(
        find.descendant(
          of: find.byType(PageHeader),
          matching: find.text(journalTestBusinessDateLabel),
        ),
        findsOneWidget,
      );
      expect(find.text(journalTestBusinessDateLabel), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('跨日、小屏与长文本', () {
    testWidgets('跨日时页眉日期仍与编辑器一致，载入今天后随编辑器更新', (tester) async {
      final TestJournalClock clock = TestJournalClock(journalTestInstant);
      final JournalFaceController face = JournalFaceController();
      addTearDown(face.dispose);
      final FakeJournalRepository repository = FakeJournalRepository();
      await pumpJournalScopedPage(
        tester,
        repository: repository,
        clock: clock,
        face: face,
      );

      Finder headerDateText(String label) => find.descendant(
        of: find.byType(PageHeader),
        matching: find.text(label),
      );

      expect(headerDateText(journalTestBusinessDateLabel), findsOneWidget);
      expect(find.text(journalTestBusinessDateLabel), findsOneWidget);

      clock.instant = journalTestInstant.add(const Duration(hours: 16));
      await tester.enterText(bodyField(), '昨天的补充');
      await tester.pump();

      // 编辑器仍锚定昨天：页眉日期继续显示昨天，不擅自跳到系统今天。
      expect(headerDateText(journalTestBusinessDateLabel), findsOneWidget);
      expect(
        headerDateText(AppDate.day(journalNextBusinessDate)),
        findsNothing,
      );
      expect(find.textContaining('已跨过当天零点'), findsWidgets);
      expect(find.textContaining('东八区'), findsNothing);

      await tester.tap(find.text('载入今天'));
      await pumpRouteFrames(tester);
      expect(find.text('确认载入今天'), findsOneWidget);
      await tester.tap(find.text('确认载入今天'));
      await tester.pumpAndSettle();

      // 载入今天后，页眉与编辑器采用同一新业务日，且没有重复日期。
      expect(
        headerDateText(AppDate.day(journalNextBusinessDate)),
        findsOneWidget,
      );
      expect(headerDateText(journalTestBusinessDateLabel), findsNothing);
      expect(find.text(AppDate.day(journalNextBusinessDate)), findsOneWidget);
      expect(repository.saveCount, 0);
    });

    testWidgets('跨日但创建未满24小时仍编辑原日志，不新建今天记录', (tester) async {
      final TestJournalClock clock = TestJournalClock(journalTestInstant);
      final FakeJournalRepository repository = FakeJournalRepository(
        todayEntry: sampleEntry(
          id: 'jrn-8',
          body: '昨天正文',
          createdAt: journalTestInstant,
        ),
      );
      await pumpJournalPage(tester, repository: repository, clock: clock);

      clock.instant = journalTestInstant.add(const Duration(hours: 16));
      await tester.enterText(bodyField(), '昨天的补充');
      await tester.pump();

      final JournalCompactActionButton button = tester
          .widget<JournalCompactActionButton>(saveButton());
      expect(button.onPressed, isNotNull);

      await tester.tap(saveButton());
      await pumpRouteFrames(tester);
      expect(repository.saveCount, 1);
      expect(repository.rewrittenIds, ['jrn-8']);
      expect(
        repository.storedEntries.single.businessDate,
        journalTestBusinessDate,
      );
      expect(repository.storedEntries.single.createdAt, journalTestInstant);
      expect(find.textContaining('已跨过当天零点'), findsNothing);
      expect(find.textContaining('东八区'), findsNothing);
      expect(find.text('载入今天'), findsNothing);
    });

    testWidgets('小屏 + 字号放大：正文与保存勾仍完整可达', (tester) async {
      tester.view.physicalSize = const Size(960, 1560);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);

      final FakeJournalRepository repository = FakeJournalRepository(
        todayEntry: sampleEntry(body: '已有正文'),
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Builder(
            builder: (BuildContext context) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(1.6)),
              child: Scaffold(
                body: JournalEditorPage(
                  repository: repository,
                  clock: TestJournalClock(journalTestInstant),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(bodyField(), findsOneWidget);
      expect(saveButton(), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(
        saveButton(),
        120,
        scrollable: find.byType(Scrollable).first,
      );
      expect(saveButton().hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('编辑器内切到昨天已有日志时载入对应正文', (tester) async {
      final repository = FakeJournalRepository(
        entries: [
          JournalEntry(
            id: '101',
            businessDate: journalTestBusinessDate.subtract(
              const Duration(days: 1),
            ),
            createdAt: journalTestInstant.subtract(const Duration(hours: 2)),
            body: '窗口内已有正文',
            isOwn: true,
          ),
          JournalEntry(
            id: '102',
            businessDate: journalTestBusinessDate.subtract(
              const Duration(days: 2),
            ),
            createdAt: journalTestInstant.subtract(const Duration(hours: 25)),
            body: '超窗已有正文',
            isOwn: true,
          ),
        ],
      );
      await tester.pumpWidget(
        journalTestHost(
          JournalEditorPage(
            repository: repository,
            clock: TestJournalClock(journalTestInstant),
            businessDate: journalTestBusinessDate,
            annotationRepository: FakeAnnotationRepository(
              selected: const [TagLabel(1, '研发', '#AABBCC')],
              editable: true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('journal-day-tab-yesterday')));
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(bodyField()).controller?.text, '窗口内已有正文');
      expect(saveButton(), findsOneWidget);
      expect(find.byTooltip('添加标签'), findsOneWidget);
      await tester.tap(
        find.byKey(const Key('journal-day-tab-before-yesterday')),
      );
      await tester.pumpAndSettle();
      expect(find.text('超窗已有正文'), findsOneWidget);
      expect(bodyField(), findsNothing);
      expect(find.textContaining('研发'), findsOneWidget);
      expect(find.byTooltip('添加标签'), findsNothing);
      expect(repository.saveCount, 0);
    });

    testWidgets('编辑器内三日切换只换目标日且保留今天草稿', (tester) async {
      tester.view.physicalSize = const Size(1200, 2700);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);
      final FakeJournalRepository repository = FakeJournalRepository();
      await tester.pumpWidget(
        journalTestHost(
          JournalEditorPage(
            repository: repository,
            clock: TestJournalClock(journalTestInstant),
            businessDate: journalTestBusinessDate,
          ),
        ),
      );
      await tester.pumpAndSettle();

      String headerText() => tester
          .widgetList<Text>(
            find.descendant(
              of: find.byKey(const Key('journal-header-date')),
              matching: find.byType(Text),
            ),
          )
          .map((Text text) => text.data ?? '')
          .join('|');

      final String todayHeader = headerText();
      await tester.enterText(bodyField(), '今天草稿');
      await tester.pumpAndSettle();

      await tester.ensureVisible(
        find.byKey(const Key('journal-day-tab-yesterday')),
      );
      await tester.tap(find.byKey(const Key('journal-day-tab-yesterday')));
      await tester.pumpAndSettle();

      expect(repository.saveCount, 0);
      expect(headerText(), isNot(todayHeader));
      expect(tester.widget<TextField>(bodyField()).controller?.text, isEmpty);

      await tester.tap(find.byKey(const Key('journal-day-tab-today')));
      await tester.pumpAndSettle();

      expect(headerText(), todayHeader);
      expect(tester.widget<TextField>(bodyField()).controller?.text, '今天草稿');
      expect(repository.saveCount, 0);
    });
  });
}
