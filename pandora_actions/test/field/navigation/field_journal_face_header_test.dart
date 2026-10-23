import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/navigation/field_branch.dart';
import 'package:pandora_actions/field/navigation/field_routes.dart';
import 'package:pandora_actions/field/navigation/journal_face.dart';
import 'package:pandora_actions/field/navigation/journal_face_header.dart';
import 'package:pandora_actions/field/navigation/journal_faces_host.dart';

import 'support/field_navigation_harness.dart';

/// 日志入口方向的导航专项回归：入口只在视图页眉，日志面根不再有切换动作，
/// 十大任务面根把「切换到日志」放在正常页眉内并按路由回落，没有悬浮控件。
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
        return facePage(context, path, label: '面:个人十大任务', scrollable: true);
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

  testWidgets('日志面根没有切换入口，十大任务面根只有一条回到日志的动作', (tester) async {
    final harness = FieldNavigationHarness(pageFor: pagesFor);
    addTearDown(harness.dispose);
    await harness.pump(tester);
    await harness.go(tester, FieldRoutes.journal);

    // 日志页眉：入口只在视图页眉，日志面根不再提供任何双面切换动作。
    expect(find.byType(PageHeader), findsOneWidget);
    expect(find.byTooltip('切换到个人十大任务'), findsNothing);
    expect(find.byTooltip('切换到日志'), findsNothing);

    // 十大任务面根：唯一可见动作是回到日志，且必须落在正常页眉内。
    await harness.go(tester, FieldRoutes.journalPersonalTopTasks);
    final Finder toJournal = find.byTooltip('切换到日志');
    expect(toJournal, findsOneWidget);
    expect(
      find.descendant(of: find.byType(PageHeader), matching: toJournal),
      findsOneWidget,
      reason: '回落动作必须在页眉内，而不是覆盖正文的悬浮控件',
    );
    expect(find.byTooltip('切换到个人十大任务'), findsNothing);

    await tester.tap(toJournal);
    await pumpFrames(tester);

    expect(
      harness.router.state.uri.toString(),
      FieldRoutes.journalPersonalTopTasks,
      reason: '回落只改面，不换路由',
    );
    expect(harness.shellState.activeJournalFace, JournalFace.journal);
    expect(find.textContaining('面:日志').hitTestable(), findsWidgets);
  });

  testWidgets('页面正文滚动时页眉回落动作位置不变', (tester) async {
    final harness = FieldNavigationHarness(pageFor: pagesFor);
    addTearDown(harness.dispose);
    await harness.pump(tester);
    await harness.go(tester, FieldRoutes.journalPersonalTopTasks);

    final Finder action = find.byTooltip('切换到日志');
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

  testWidgets('返回日志只改面，另一面在进入前不构建、进入后保活', (tester) async {
    final harness = FieldNavigationHarness(pageFor: pagesFor);
    addTearDown(harness.dispose);
    await harness.pump(tester);
    await harness.go(tester, FieldRoutes.journalPersonalTopTasks);

    expect(
      harness.isPageMounted(FieldRoutes.journal),
      isFalse,
      reason: '另一面按需构建，未进入前不应提前存在',
    );
    expect(
      harness.router.state.uri.toString(),
      FieldRoutes.journalPersonalTopTasks,
    );

    await tester.tap(find.byTooltip('切换到日志'));
    await pumpFrames(tester);

    expect(
      harness.router.state.uri.toString(),
      FieldRoutes.journalPersonalTopTasks,
      reason: '回落只改面，不换路由',
    );
    expect(harness.shellState.activeJournalFace, JournalFace.journal);
    expect(harness.isPageMounted(FieldRoutes.journal), isTrue);
    expect(
      harness.isPageMounted(FieldRoutes.journalPersonalTopTasks),
      isTrue,
      reason: '十大任务面仍在同一宿主里保活',
    );
    expect(find.textContaining('面:日志').hitTestable(), findsWidgets);
  });

  testWidgets('进入日志子页后不显示任何双面切换动作', (tester) async {
    final harness = FieldNavigationHarness(pageFor: pagesFor);
    addTearDown(harness.dispose);
    await harness.pump(tester);

    await harness.go(tester, FieldRoutes.journal);
    expect(find.byTooltip(RegExp('^切换到')), findsNothing);

    await harness.go(tester, FieldRoutes.journalPersonalTopTasks);
    expect(find.byTooltip('切换到日志'), findsOneWidget);

    await harness.go(tester, FieldRoutes.journalHistory);
    expect(find.byTooltip(RegExp('^切换到')), findsNothing);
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
    expect(onJournal.map((HeaderAction a) => a.tooltip), <String>['查看下级日志']);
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
