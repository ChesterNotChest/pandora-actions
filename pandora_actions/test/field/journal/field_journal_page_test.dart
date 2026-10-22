import 'dart:async';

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
      FieldJournalPage(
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

  Widget page = FieldJournalPage(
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

Finder cancelPill() => find.byKey(const Key('journal-cancel-changes-pill'));

JournalCompactActionButton cancelWidget(WidgetTester tester) =>
    tester.widget<JournalCompactActionButton>(cancelButton());

Future<void> openCancelDialog(WidgetTester tester) async {
  await tester.tap(cancelButton());
  await pumpRouteFrames(tester);
}

Future<void> confirmCancelDialog(WidgetTester tester) async {
  await tester.tap(find.text('放弃修改'));
  await pumpRouteFrames(tester);
}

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
    testWidgets('正文卡占主要编辑空间，引用与历史入口在首屏，无历史摘要', (tester) async {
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
      expect(
        editorHeight / bodyHeight,
        closeTo(JournalLayout.bodyCardViewportFraction, 0.02),
      );

      final Rect body = tester.getRect(find.byKey(const Key('journal-body')));
      final Rect entry = tester.getRect(
        find.byKey(const Key('journal-history-entry')),
      );
      expect(entry.bottom, lessThanOrEqualTo(body.bottom + 0.5));
      expect(find.text('历史日志 · 查看全部'), findsOneWidget);
      expect(find.byKey(const Key('journal-history-list')), findsNothing);
      expect(find.text('已引用任务'), findsOneWidget);
      expect(repository.historyCallCount, 0);

      // 保存是清楚的圆形勾（36dp 视觉、48dp 命中），不是透明常态图标。
      expect(
        tester.getSize(find.byKey(const Key('journal-save-circle'))).width,
        36,
      );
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

    testWidgets('页眉仍是共享 PageHeader，日期与固定切换动作并置，不放刷新入口', (tester) async {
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
      final Finder toggle = find.byTooltip('切换到个人十大任务');
      expect(find.descendant(of: header, matching: date), findsOneWidget);
      expect(find.descendant(of: header, matching: toggle), findsOneWidget);
      final Rect dateRect = tester.getRect(date);
      final Rect toggleRect = tester.getRect(toggle);
      expect(
        dateRect.right,
        lessThanOrEqualTo(toggleRect.left),
        reason: '日期与切换动作同排并置，不互相覆盖',
      );
      expect(
        toggleRect.width,
        greaterThanOrEqualTo(48),
        reason: '切换动作命中区至少 48',
      );
      expect(
        toggleRect.height,
        greaterThanOrEqualTo(48),
        reason: '切换动作命中区至少 48',
      );
      expect(dateRect.top, greaterThanOrEqualTo(tester.getRect(header).top));
      expect(dateRect.bottom, lessThanOrEqualTo(tester.getRect(header).bottom));
      expect(tester.takeException(), isNull);
    });

    testWidgets('360/420 宽、1.3 字号：页眉日期与切换不溢出且都在页眉内', (tester) async {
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
        final Finder toggle = find.byTooltip('切换到个人十大任务');
        expect(find.descendant(of: header, matching: date), findsOneWidget);
        expect(find.descendant(of: header, matching: toggle), findsOneWidget);
        expect(find.text(journalTestBusinessDateLabel), findsOneWidget);
        expect(date.hitTestable(), findsOneWidget);
        expect(toggle.hitTestable(), findsOneWidget);
        expect(
          tester.getRect(date).right,
          lessThanOrEqualTo(tester.getRect(toggle).left),
          reason: '${width.toInt()} 宽日期不得压到切换动作',
        );
        expect(
          tester.getRect(toggle).bottom,
          lessThanOrEqualTo(tester.getRect(header).bottom + 0.5),
        );
        expect(
          tester.getRect(toggle).height,
          greaterThanOrEqualTo(48),
          reason: '${width.toInt()} 宽切换命中区仍至少 48',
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
    testWidgets('初始无改动时保存禁用，输入后启用，改回原文再次禁用', (tester) async {
      final FakeJournalRepository repository = FakeJournalRepository(
        todayEntry: sampleEntry(body: '已保存正文'),
      );
      await pumpJournalPage(tester, repository: repository);

      final PaperIconButton initialButton = tester.widget<PaperIconButton>(
        find.descendant(
          of: saveButton(),
          matching: find.byType(PaperIconButton),
        ),
      );
      expect(initialButton.semanticLabel, '保存日志');
      expect(initialButton.onPressed, isNull);
      expect(repository.saveCount, 0);

      await tester.tap(saveButton());
      await pumpRouteFrames(tester);
      expect(repository.saveCount, 0);

      await tester.enterText(bodyField(), '修改后的正文');
      await tester.pump();
      final PaperIconButton enabledButton = tester.widget<PaperIconButton>(
        find.descendant(
          of: saveButton(),
          matching: find.byType(PaperIconButton),
        ),
      );
      expect(enabledButton.onPressed, isNotNull);
      expect(enabledButton.tooltip, '保存日志');

      await tester.enterText(bodyField(), '已保存正文');
      await tester.pump();
      final PaperIconButton revertedButton = tester.widget<PaperIconButton>(
        find.descendant(
          of: saveButton(),
          matching: find.byType(PaperIconButton),
        ),
      );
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

      final PaperIconButton savedButton = tester.widget<PaperIconButton>(
        find.descendant(
          of: saveButton(),
          matching: find.byType(PaperIconButton),
        ),
      );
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
      expect(find.byType(CircularProgressIndicator), findsWidgets);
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
      expect(find.byType(CircularProgressIndicator), findsWidgets);

      // 等待期间输入并未被禁用。
      await tester.enterText(bodyField(), '保存期间继续输入的正文');
      await tester.pump();
      expect(find.text('保存期间继续输入的正文'), findsOneWidget);

      gate.complete();
      await pumpRouteFrames(tester);

      expect(repository.todayEntry?.body, '提交时的正文');
      expect(find.text('保存期间继续输入的正文'), findsOneWidget);
      expect(find.textContaining('仍有未保存修改'), findsOneWidget);
      final PaperIconButton save = tester.widget<PaperIconButton>(
        find.descendant(
          of: saveButton(),
          matching: find.byType(PaperIconButton),
        ),
      );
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
      final PaperIconButton button = tester.widget<PaperIconButton>(
        find.descendant(
          of: saveButton(),
          matching: find.byType(PaperIconButton),
        ),
      );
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
      final PaperIconButton savedButton = tester.widget<PaperIconButton>(
        find.descendant(
          of: saveButton(),
          matching: find.byType(PaperIconButton),
        ),
      );
      expect(savedButton.onPressed, isNull);
      await tester.tap(saveButton(), warnIfMissed: false);
      await pumpRouteFrames(tester);
      expect(repository.saveCount, 1);
    });

    testWidgets('未注入 repository 时如实报未连接，不显示空正文或假保存', (tester) async {
      tester.view.physicalSize = const Size(1200, 2700);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(journalTestHost(const FieldJournalPage()));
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

  group('取消变更', () {
    testWidgets('无改动禁用；确认后正文与引用一起回到基线且不挤占正文', (tester) async {
      final InMemoryJournalDraftStore store = InMemoryJournalDraftStore();
      final FakeJournalRepository repository = FakeJournalRepository(
        todayEntry: sampleEntry(
          body: '已保存正文',
          references: <JournalTaskRef>[sampleTask('t1'), sampleTask('t2')],
        ),
      );
      await pumpJournalPage(tester, repository: repository, draftStore: store);

      expect(cancelButton(), findsOneWidget);
      expect(find.text('取消变更'), findsOneWidget);
      expect(
        tester.getSize(cancelPill()).height,
        closeTo(32, 2.5),
        reason: '取消变更使用与引用入口一致的紧凑次要胶囊',
      );
      expect(
        tester.getSize(cancelButton()).height,
        greaterThanOrEqualTo(48),
        reason: '视觉精简但命中区仍至少 48',
      );
      expect(cancelWidget(tester).onPressed, isNull);
      expect(
        find.descendant(
          of: find.byKey(const Key('journal-editor-card')),
          matching: cancelButton(),
        ),
        findsOneWidget,
      );

      await tester.enterText(bodyField(), '未保存正文');
      await tester.tap(
        find.byKey(const ValueKey<String>('journal-reference-remove-t2')),
      );
      await tester.pump();
      expect(cancelWidget(tester).onPressed, isNotNull);
      expect(store.entryCount, 1);

      final Rect bodyRect = tester.getRect(bodyField());
      final Rect cancelRect = tester.getRect(cancelButton());
      expect(
        bodyRect.bottom,
        lessThanOrEqualTo(cancelRect.top + 0.5),
        reason: '取消变更位于正文下方动作行，不遮挡或挤占正文',
      );
      expect(
        tester.getSize(find.byKey(const Key('journal-save-circle'))).width,
        36,
        reason: '圆形保存入口保持原样',
      );

      // 先取消确认：草稿、引用与本机保存点都不变。
      await openCancelDialog(tester);
      expect(find.text('取消变更？'), findsOneWidget);
      await tester.tap(find.text('取消'));
      await pumpRouteFrames(tester);
      expect(find.text('未保存正文'), findsOneWidget);
      expect(find.byKey(const Key('journal-reference-t2')), findsNothing);
      expect(store.entryCount, 1);
      expect(cancelWidget(tester).onPressed, isNotNull);

      // 确认放弃：正文与引用一起恢复，保存勾重新灰显，且不写服务端。
      await openCancelDialog(tester);
      await confirmCancelDialog(tester);

      expect(find.text('已保存正文'), findsOneWidget);
      expect(find.text('未保存正文'), findsNothing);
      expect(find.byKey(const Key('journal-reference-t1')), findsOneWidget);
      expect(find.byKey(const Key('journal-reference-t2')), findsOneWidget);
      expect(store.entryCount, 0);
      expect(repository.saveCount, 0);
      expect(cancelWidget(tester).onPressed, isNull);
      final PaperIconButton save = tester.widget<PaperIconButton>(
        find.descendant(
          of: saveButton(),
          matching: find.byType(PaperIconButton),
        ),
      );
      expect(save.onPressed, isNull);
      expect(tester.takeException(), isNull);
    });

    testWidgets('保存中取消变更禁用且不打断保存；保存后可取消新草稿', (tester) async {
      final Completer<void> gate = Completer<void>();
      final FakeJournalRepository repository = FakeJournalRepository(
        saveGate: gate,
      );
      await pumpJournalPage(tester, repository: repository);
      await tester.enterText(bodyField(), '提交中的正文');
      await tester.pump();

      await tester.tap(saveButton());
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsWidgets);
      expect(cancelWidget(tester).onPressed, isNull);
      await tester.tap(cancelButton());
      await pumpRouteFrames(tester);
      expect(find.text('取消变更？'), findsNothing);
      expect(find.text('提交中的正文'), findsOneWidget);

      gate.complete();
      await pumpRouteFrames(tester);
      expect(repository.saveCount, 1);
      expect(repository.todayEntry?.body, '提交中的正文');
      expect(cancelWidget(tester).onPressed, isNull);

      await tester.enterText(bodyField(), '保存后的新草稿');
      await tester.pump();
      expect(cancelWidget(tester).onPressed, isNotNull);
      await openCancelDialog(tester);
      await confirmCancelDialog(tester);
      expect(find.text('提交中的正文'), findsOneWidget);
      expect(find.text('保存后的新草稿'), findsNothing);
      expect(repository.saveCount, 1);
    });

    testWidgets('保存失败后取消变更：正文与引用恢复，本机草稿同步清除', (tester) async {
      final InMemoryJournalDraftStore store = InMemoryJournalDraftStore();
      final FakeJournalRepository repository = FakeJournalRepository(
        todayEntry: sampleEntry(
          body: '已保存正文',
          references: <JournalTaskRef>[sampleTask('t1'), sampleTask('t2')],
        ),
        saveFailure: journalBackendUnavailable,
      );
      await pumpJournalPage(tester, repository: repository, draftStore: store);
      await tester.enterText(bodyField(), '保存失败的草稿');
      await tester.tap(
        find.byKey(const ValueKey<String>('journal-reference-remove-t1')),
      );
      await tester.pump();
      await tapSave(tester);

      expect(repository.saveCount, 1);
      expect(find.text('保存失败的草稿'), findsOneWidget);
      expect(store.entryCount, 1);
      expect(cancelWidget(tester).onPressed, isNotNull);

      await openCancelDialog(tester);
      await confirmCancelDialog(tester);

      expect(find.text('已保存正文'), findsOneWidget);
      expect(find.text('保存失败的草稿'), findsNothing);
      expect(find.byKey(const Key('journal-reference-t1')), findsOneWidget);
      expect(find.byKey(const Key('journal-reference-t2')), findsOneWidget);
      expect(store.entryCount, 0);
      expect(repository.saveCount, 1);
      expect(cancelWidget(tester).onPressed, isNull);
    });

    testWidgets('跨日时取消变更恢复上一业务日基线，不清另一业务日草稿', (tester) async {
      final TestJournalClock clock = TestJournalClock(journalTestInstant);
      final InMemoryJournalDraftStore store = InMemoryJournalDraftStore();
      store.write(
        'anonymous',
        journalNextBusinessDate,
        const JournalDraft(body: '今天的草稿'),
      );
      final FakeJournalRepository repository = FakeJournalRepository(
        todayEntry: sampleEntry(body: '昨天正文'),
      );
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
      expect(cancelWidget(tester).onPressed, isNotNull);

      await openCancelDialog(tester);
      await confirmCancelDialog(tester);

      expect(find.text('昨天正文'), findsOneWidget);
      expect(find.text('昨天补充'), findsNothing);
      expect(
        store.read('anonymous', journalTestBusinessDate),
        isNull,
        reason: '只清除当前编辑业务日的草稿',
      );
      expect(
        store.read('anonymous', journalNextBusinessDate)?.body,
        '今天的草稿',
        reason: '不误清另一业务日的本机草稿',
      );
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
      final FakeJournalRepository repository = FakeJournalRepository(
        todayEntry: sampleEntry(id: 'jrn-8', body: '昨天正文'),
      );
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

    testWidgets('跨过东八区日界后保存勾禁用，并给出载入今天入口', (tester) async {
      final TestJournalClock clock = TestJournalClock(journalTestInstant);
      final FakeJournalRepository repository = FakeJournalRepository(
        todayEntry: sampleEntry(id: 'jrn-8', body: '昨天正文'),
      );
      await pumpJournalPage(tester, repository: repository, clock: clock);

      clock.instant = journalTestInstant.add(const Duration(hours: 16));
      await tester.enterText(bodyField(), '昨天的补充');
      await tester.pump();

      final PaperIconButton button = tester.widget<PaperIconButton>(
        find.descendant(
          of: saveButton(),
          matching: find.byType(PaperIconButton),
        ),
      );
      expect(button.onPressed, isNull);
      expect(button.tooltip, '已跨日，当前不可保存');

      await tester.tap(saveButton());
      await pumpRouteFrames(tester);
      expect(repository.saveCount, 0);
      expect(find.textContaining('已跨过当天零点'), findsWidgets);
      expect(find.textContaining('东八区'), findsNothing);
      expect(find.text('载入今天'), findsOneWidget);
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
              child: Scaffold(body: FieldJournalPage(repository: repository)),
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
  });

  group('页眉的下级日志入口', () {
    testWidgets('日志页页眉出现「查看下级日志」，点击进入下级列表', (tester) async {
      final RecordingJournalNavigator navigator = RecordingJournalNavigator();
      await pumpJournalPage(
        tester,
        repository: FakeJournalRepository(todayEntry: sampleEntry()),
        navigator: navigator,
      );

      final Finder entry = find.byTooltip('查看下级日志');
      expect(entry, findsOneWidget);
      expect(
        find.descendant(of: find.byType(PageHeader), matching: entry),
        findsOneWidget,
        reason: '入口在真实页眉内，不叠加悬浮按钮',
      );

      await tester.tap(entry);
      await tester.pump();

      expect(navigator.calls, contains('subordinates'));
      // 入口只跳转，不改当天的编辑状态。
      expect(bodyField(), findsOneWidget);
    });
  });
}
