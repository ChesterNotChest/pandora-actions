import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_draft_store.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_task_ref.dart';
import 'package:pandora_actions/field/features/journal/journal_navigator.dart';
import 'package:pandora_actions/field/navigation/journal_face.dart';
import 'package:pandora_actions/field/navigation/journal_face_header.dart';
import 'package:pandora_actions/field/navigation/journal_faces_host.dart';
import 'package:pandora_actions/field/pages/field_journal_page.dart';

import 'support/journal_test_support.dart';

void main() {
  testWidgets('页眉切换双面：草稿保活、从详情返回后仍在日志面', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final FakeJournalRepository repository = FakeJournalRepository(
      todayEntry: sampleEntry(
        body: '已有正文',
        references: <JournalTaskRef>[sampleTask('t1', title: '关联任务')],
      ),
    );
    final _FlipHarness harness = _FlipHarness(
      repository: repository,
      navigator: const PushingJournalNavigator(),
    );

    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.light(), home: harness),
    );
    await tester.pumpAndSettle();

    final Finder toTop = find.byTooltip('切换到个人十大任务');
    expect(toTop, findsOneWidget);
    expect(
      find.descendant(of: find.byType(PageHeader), matching: toTop),
      findsOneWidget,
      reason: '切换必须在正常页眉，而不是右下角浮动控件',
    );

    await tester.enterText(
      find.byKey(const Key('journal-body-field')),
      '跨面保留的草稿',
    );
    await tester.pump();

    // 从引用 Tag 进入任务详情并返回，仍应在日志面且草稿不丢。
    await tester.tap(find.text('关联任务'));
    await tester.pumpAndSettle();
    expect(find.text('任务详情 t1（测试）'), findsOneWidget);
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pumpAndSettle();
    expect(find.text('跨面保留的草稿'), findsOneWidget);
    expect(find.byType(FieldJournalPage), findsOneWidget);

    // 页眉动作切到另一面。
    await tester.tap(find.byTooltip('切换到个人十大任务'));
    await tester.pumpAndSettle();
    expect(find.text('个人十大任务面'), findsOneWidget);
    expect(find.byTooltip('切换到日志'), findsOneWidget);
    expect(find.byTooltip('切换到个人十大任务'), findsNothing);
    expect(
      find.byType(FieldJournalPage, skipOffstage: false),
      findsOneWidget,
      reason: '切换不重建、不销毁日志面',
    );

    // 切回后草稿仍在。
    await tester.tap(find.byTooltip('切换到日志'));
    await tester.pumpAndSettle();
    expect(find.text('跨面保留的草稿'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(PageHeader),
        matching: find.byTooltip('切换到个人十大任务'),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}

class _FlipHarness extends StatefulWidget {
  const _FlipHarness({required this.repository, required this.navigator});

  final FakeJournalRepository repository;
  final JournalNavigator navigator;

  @override
  State<_FlipHarness> createState() => _FlipHarnessState();
}

class _FlipHarnessState extends State<_FlipHarness> {
  final JournalFaceController _face = JournalFaceController();
  final InMemoryJournalDraftStore _draftStore = InMemoryJournalDraftStore();

  @override
  void dispose() {
    _face.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _face,
      builder: (BuildContext context, Widget? child) => FieldJournalFaceScope(
        controller: _face,
        face: _face.value,
        child: JournalFacesHost(
          initialFace: JournalFace.journal,
          buildJournal: () => FieldJournalPage(
            repository: widget.repository,
            navigator: widget.navigator,
            clock: TestJournalClock(journalTestInstant),
            draftStore: _draftStore,
          ),
          buildPersonalTopTasks: () => const _PersonalTopTasksProbe(),
        ),
      ),
    );
  }
}

class _PersonalTopTasksProbe extends StatelessWidget {
  const _PersonalTopTasksProbe();

  @override
  Widget build(BuildContext context) {
    return FieldPageFrame(
      header: PageHeader(actions: journalFaceHeaderActions(context)),
      child: const Center(child: Text('个人十大任务面')),
    );
  }
}
