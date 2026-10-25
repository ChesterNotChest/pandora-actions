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
  testWidgets('两面保活：日志页眉不再有入口，从十大任务面切回后草稿仍在', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final FakeJournalRepository repository = FakeJournalRepository(
      todayEntry: sampleEntry(
        body: '已有正文',
        references: <JournalTaskRef>[sampleTask('t1', title: '关联任务')],
      ),
    );
    final JournalFaceController face = JournalFaceController();
    addTearDown(face.dispose);
    final _FlipHarness harness = _FlipHarness(
      repository: repository,
      navigator: const PushingJournalNavigator(),
      face: face,
    );

    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.light(), home: harness),
    );
    await tester.pumpAndSettle();

    // 入口已移到视图页眉：日志面根页眉不再提供「个人十大任务」动作。
    expect(find.byTooltip('切换到个人十大任务'), findsNothing);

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
    expect(find.byType(JournalEditorPage), findsOneWidget);

    // 视图页眉的入口在生产里由外壳按路由切面；这里直接驱动同一份面状态。
    face.show(JournalFace.personalTopTasks);
    await tester.pumpAndSettle();
    expect(find.text('个人十大任务面'), findsOneWidget);
    expect(
      find.byTooltip('切换到日志'),
      findsOneWidget,
      reason: '十大任务面仍保留一条回到日志的页眉动作',
    );
    expect(
      find.byType(JournalEditorPage, skipOffstage: false),
      findsOneWidget,
      reason: '切换不重建、不销毁日志面',
    );

    // 切回后草稿仍在。
    await tester.tap(find.byTooltip('切换到日志'));
    await tester.pumpAndSettle();
    expect(find.text('跨面保留的草稿'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

class _FlipHarness extends StatefulWidget {
  const _FlipHarness({
    required this.repository,
    required this.navigator,
    required this.face,
  });

  final FakeJournalRepository repository;
  final JournalNavigator navigator;
  final JournalFaceController face;

  @override
  State<_FlipHarness> createState() => _FlipHarnessState();
}

class _FlipHarnessState extends State<_FlipHarness> {
  final InMemoryJournalDraftStore _draftStore = InMemoryJournalDraftStore();

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.face,
      builder: (BuildContext context, Widget? child) => FieldJournalFaceScope(
        controller: widget.face,
        face: widget.face.value,
        child: JournalFacesHost(
          initialFace: JournalFace.journal,
          buildJournal: () => JournalEditorPage(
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
