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
import 'package:pandora_actions/field/features/journal/ui/journal_layout.dart';
import 'package:pandora_actions/field/features/journal/ui/journal_task_picker_page.dart';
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

Finder bodyField() => find.byKey(const Key('journal-body-field'));

Finder saveButton() => find.byKey(const Key('journal-save-button'));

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

    testWidgets('日期只出现一次，正文只有一个输入区', (tester) async {
      await pumpJournalPage(tester, repository: FakeJournalRepository());

      expect(find.text(journalTestBusinessDateLabel), findsOneWidget);
      expect(find.text('当天工作'), findsNothing);
      expect(find.text('后续计划'), findsNothing);
      expect(bodyField(), findsOneWidget);
      expect(find.text('正文'), findsOneWidget);
    });

    testWidgets('页眉仍是共享 PageHeader，不放刷新入口或栏目标题', (tester) async {
      await pumpJournalPage(tester, repository: FakeJournalRepository());

      expect(find.byType(PageHeader), findsOneWidget);
      expect(find.byIcon(Icons.refresh), findsNothing);
      expect(find.text('刷新'), findsNothing);
      expect(find.text('日志'), findsNothing);
      expect(PageHeader.exposesRefreshAction, isFalse);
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
      expect(find.textContaining('已恢复本机未保存的草稿'), findsOneWidget);
      expect(repository.saveCount, 0);
    });
  });

  group('跨日、小屏与长文本', () {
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
}
