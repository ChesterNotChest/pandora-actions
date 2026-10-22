import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/navigation/field_branch.dart';
import 'package:pandora_actions/field/navigation/field_routes.dart';
import 'package:pandora_actions/field/navigation/journal_face.dart';
import 'package:pandora_actions/field/navigation/journal_face_header.dart';
import 'package:pandora_actions/field/navigation/journal_faces_host.dart';

import 'support/field_navigation_harness.dart';

/// 日志双面切换的导航专项回归：切换动作必须固定在各面根页面的正常页眉中，
/// 不再有右下角悬浮控件；切换不换路由，两面保持 `IndexedStack` 保活。
void main() {
  Widget facePage(
    BuildContext context,
    String path, {
    required String label,
    bool showSwitch = true,
    bool scrollable = false,
  }) {
    return _FaceProbe(
      key: ValueKey<String>('probe:$path'),
      label: label,
      showSwitch: showSwitch,
      scrollable: scrollable,
    );
  }

  Widget pagesFor(BuildContext context, String path) {
    switch (path) {
      case FieldRoutes.journal:
        return facePage(context, path, label: '面:日志', scrollable: true);
      case FieldRoutes.journalPersonalTopTasks:
        return facePage(context, path, label: '面:个人十大任务');
      case FieldRoutes.journalHistory:
        return facePage(context, path, label: '日志历史', showSwitch: false);
      default:
        // 本专项只进入日志栏；其它路径仍给一个可构建的探针，
        // 避免依赖生产页面或 null 回退。
        return BranchProbe(
          key: ValueKey<String>('probe:$path'),
          branch: FieldBranch.journal,
        );
    }
  }

  testWidgets('切换动作位于正常页眉内，两面文案互指且没有第二个悬浮入口', (tester) async {
    final harness = FieldNavigationHarness(pageFor: pagesFor);
    addTearDown(harness.dispose);
    await harness.pump(tester);
    await harness.go(tester, FieldRoutes.journal);

    expect(find.byType(PageHeader), findsOneWidget);
    final Finder toTop = find.byTooltip('切换到个人十大任务');
    expect(toTop, findsOneWidget);
    expect(
      find.descendant(of: find.byType(PageHeader), matching: toTop),
      findsOneWidget,
    );
    expect(
      find.byTooltip('切换到日志'),
      findsNothing,
      reason: '另一面的动作在不可见页面上，不应同时出现',
    );

    await tester.tap(toTop);
    await pumpFrames(tester);

    expect(harness.shellState.activeJournalFace, JournalFace.personalTopTasks);
    expect(find.text('面:个人十大任务').hitTestable(), findsOneWidget);
    expect(find.byTooltip('切换到日志'), findsOneWidget);
    expect(find.byTooltip('切换到个人十大任务'), findsNothing);
    expect(find.byType(PageHeader), findsOneWidget);

    // 页眉动作就是唯一入口：如果外壳还叠加了右下角悬浮控件，这里会找到两份
    // 同名 tooltip，或找到不在 PageHeader 内的切换控件。
    await tester.tap(find.byTooltip('切换到日志'));
    await pumpFrames(tester);
    expect(harness.shellState.activeJournalFace, JournalFace.journal);
    expect(
      find.descendant(
        of: find.byType(PageHeader),
        matching: find.byTooltip('切换到个人十大任务'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('页面正文滚动时页眉动作位置不变', (tester) async {
    final harness = FieldNavigationHarness(pageFor: pagesFor);
    addTearDown(harness.dispose);
    await harness.pump(tester);
    await harness.go(tester, FieldRoutes.journal);

    final Finder action = find.byTooltip('切换到个人十大任务');
    final Offset before = tester.getCenter(action);
    final Finder list = find.byKey(const Key('face-probe-scroll'));
    final ScrollController controller = tester
        .widget<ListView>(list)
        .controller!;

    await tester.drag(list, const Offset(0, -260));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(controller.offset, greaterThan(0));
    expect(tester.getCenter(action), before);
  });

  testWidgets('切换不改路由、按需构建另一面，并保留原面 State 与滚动位置', (tester) async {
    final harness = FieldNavigationHarness(pageFor: pagesFor);
    addTearDown(harness.dispose);
    await harness.pump(tester);
    await harness.go(tester, FieldRoutes.journal);

    final _FaceProbeState journalState = harness.probe<_FaceProbeState>(
      FieldRoutes.journal,
    );
    expect(
      harness.isPageMounted(FieldRoutes.journalPersonalTopTasks),
      isFalse,
      reason: '未翻到的面不应提前构建',
    );

    final ScrollController controller = tester
        .widget<ListView>(find.byKey(const Key('face-probe-scroll')))
        .controller!;
    await tester.drag(
      find.byKey(const Key('face-probe-scroll')),
      const Offset(0, -220),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    final double offset = controller.offset;
    expect(offset, greaterThan(0));

    await tester.tap(find.byTooltip('切换到个人十大任务'));
    await pumpFrames(tester);

    expect(harness.router.state.uri.toString(), FieldRoutes.journal);
    expect(harness.isPageMounted(FieldRoutes.journalPersonalTopTasks), isTrue);
    expect(
      harness.probe<_FaceProbeState>(FieldRoutes.journal),
      same(journalState),
      reason: '翻转只改可见面，日志面 State 不能重建',
    );
    expect(journalState.scrollOffset, offset, reason: '日志面的滚动位置必须保留');

    await tester.tap(find.byTooltip('切换到日志'));
    await pumpFrames(tester);

    expect(harness.router.state.uri.toString(), FieldRoutes.journal);
    expect(
      harness.probe<_FaceProbeState>(FieldRoutes.journal),
      same(journalState),
    );
    expect(journalState.scrollOffset, offset);
  });

  testWidgets('进入日志子页后不显示双面切换动作', (tester) async {
    final harness = FieldNavigationHarness(pageFor: pagesFor);
    addTearDown(harness.dispose);
    await harness.pump(tester);

    await harness.go(tester, FieldRoutes.journal);
    expect(find.byTooltip('切换到个人十大任务'), findsOneWidget);

    await harness.go(tester, FieldRoutes.journalHistory);
    expect(find.byTooltip('切换到个人十大任务'), findsNothing);
    expect(find.byTooltip('切换到日志'), findsNothing);
  });

  testWidgets('没有日志入口作用域时不生成页眉动作', (tester) async {
    // 独立控件测试/无外壳页面不应被塞入无目标的切换按钮。
    late List<HeaderAction> actions;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (BuildContext context) {
            actions = journalFaceHeaderActions(context);
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    expect(actions, isEmpty);
  });

  testWidgets('日志面页眉增加「查看下级日志」，十大任务面不出现', (tester) async {
    int opened = 0;
    late List<HeaderAction> onJournal;
    late List<HeaderAction> onTopTasks;

    Future<void> pumpFace(JournalFace face) async {
      final JournalFaceController controller = JournalFaceController(
        initial: face,
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: FieldJournalFaceScope(
            controller: controller,
            face: face,
            child: Builder(
              builder: (BuildContext context) {
                final List<HeaderAction> actions = journalFaceHeaderActions(
                  context,
                  onOpenSubordinates: () => opened++,
                );
                if (face == JournalFace.journal) {
                  onJournal = actions;
                } else {
                  onTopTasks = actions;
                }
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );
    }

    await pumpFace(JournalFace.journal);
    expect(onJournal.map((HeaderAction a) => a.tooltip), <String>[
      '查看下级日志',
      '切换到个人十大任务',
    ]);
    expect(onJournal.first.glyph, PaperGlyph.person);
    onJournal.first.onPressed!();
    expect(opened, 1);

    await pumpFace(JournalFace.personalTopTasks);
    expect(onTopTasks.map((HeaderAction a) => a.tooltip), <String>['切换到日志']);
  });
}

/// 最小探针页：页眉动作直接复用生产 helper，正文可滚动以观察固定位置与保活。
class _FaceProbe extends StatefulWidget {
  const _FaceProbe({
    super.key,
    required this.label,
    required this.showSwitch,
    required this.scrollable,
  });

  final String label;
  final bool showSwitch;
  final bool scrollable;

  @override
  State<_FaceProbe> createState() => _FaceProbeState();
}

class _FaceProbeState extends State<_FaceProbe> {
  ScrollController? _scrollController;

  ScrollController? get _controller => _scrollController ??= ScrollController();

  double get scrollOffset =>
      _controller?.hasClients == true ? _controller!.offset : 0;

  @override
  void dispose() {
    _scrollController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: PageHeader(
        actions: widget.showSwitch
            ? journalFaceHeaderActions(context)
            : const <HeaderAction>[],
      ),
      body: widget.scrollable
          ? ListView.builder(
              key: const Key('face-probe-scroll'),
              controller: _controller,
              itemCount: 40,
              itemBuilder: (BuildContext context, int index) => SizedBox(
                height: 48,
                child: Text('${widget.label} 第 ${index + 1} 行'),
              ),
            )
          : Center(child: Text(widget.label)),
    );
  }
}
