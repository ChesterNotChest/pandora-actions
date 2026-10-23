import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/navigation/field_branch.dart';
import 'package:pandora_actions/field/navigation/field_page_actions.dart';
import 'package:pandora_actions/field/navigation/field_routes.dart';
import 'package:pandora_actions/field/navigation/journal_face.dart';

import 'support/field_navigation_harness.dart';

/// 覆盖 `frontend--field-navigation`「日志入口的两个面与入口方向」Requirement
/// 的全部 Scenario。
///
/// 日志页与个人十大任务面的**内容**分别归 `frontend--field-journal` 与
/// `frontend--field-personal-top-tasks`；这里只验证两面关系与入口方向：
/// 入口在视图页眉（按路由换面），日志页眉没有入口，十大任务面根保留一条
/// 回到日志的回落动作。
void main() {
  /// 两个面用不同文字，确保断言的是「换了面」而不是「同一页被复用」。
  Widget twoFaces(BuildContext context, String path) {
    switch (path) {
      case FieldRoutes.journal:
        return const BranchProbe(
          key: ValueKey<String>('probe:/journal'),
          branch: FieldBranch.journal,
          child: Text('面:日志'),
        );
      case FieldRoutes.journalPersonalTopTasks:
        return const BranchProbe(
          key: ValueKey<String>('probe:/journal/personal-top-tasks'),
          branch: FieldBranch.journal,
          child: Text('面:个人十大任务'),
        );
      default:
        return BranchProbe(
          key: ValueKey<String>('probe:$path'),
          branch: FieldBranch.journal,
        );
    }
  }

  group('日志入口两面的入口方向', () {
    testWidgets('从底部导航进入日志入口时呈现两个面其中之一', (tester) async {
      final harness = FieldNavigationHarness(pageFor: twoFaces);
      addTearDown(harness.dispose);
      await harness.pump(tester);

      await harness.tapTab(tester, '日志');
      expect(harness.shellState.activeBranch, FieldBranch.journal);
      expect(
        harness.shellState.activeJournalFace,
        JournalFace.journal,
        reason: '从底部导航进入应落在日志面',
      );
      expect(find.text('面:日志').hitTestable(), findsOneWidget);
    });

    testWidgets('入口在视图页眉：从视图进入落在十大任务面，且不换路由', (tester) async {
      final harness = FieldNavigationHarness(pageFor: twoFaces);
      addTearDown(harness.dispose);
      await harness.pump(tester);

      // 外壳把「个人十大任务」动作交给视图页眉；这里直接调用同一个动作，
      // 断言它切栏并改面，而不是换路由销毁日志栏宿主。
      final BuildContext context = tester.element(find.text('视图').last);
      FieldPageActions.of(context).openJournalPersonalTopTasks!();
      await pumpFrames(tester);

      expect(harness.router.state.uri.toString(), FieldRoutes.journal);
      expect(harness.shellState.activeBranch, FieldBranch.journal);
      expect(
        harness.shellState.activeJournalFace,
        JournalFace.personalTopTasks,
      );
      expect(find.text('面:个人十大任务').hitTestable(), findsOneWidget);
      expect(find.text('面:日志').hitTestable(), findsNothing);
    });

    testWidgets('日志页眉没有切换入口，十大任务面只保留回到日志', (tester) async {
      final harness = FieldNavigationHarness(pageFor: twoFaces);
      addTearDown(harness.dispose);
      await harness.pump(tester);

      await harness.tapTab(tester, '日志');
      expect(find.byTooltip(RegExp(r'^切换到')), findsNothing);

      await harness.go(tester, FieldRoutes.journalPersonalTopTasks);
      expect(find.byTooltip('切换到日志'), findsOneWidget);
      expect(find.byTooltip('切换到个人十大任务'), findsNothing);
    });

    testWidgets('从十大任务面回到日志：只改面不换路由，两面宿主都保活', (tester) async {
      final harness = FieldNavigationHarness(pageFor: twoFaces);
      addTearDown(harness.dispose);
      await harness.pump(tester);

      await harness.go(tester, FieldRoutes.journalPersonalTopTasks);
      expect(
        harness.isPageMounted(FieldRoutes.journal),
        isFalse,
        reason: '未进入的日志面不应提前构建',
      );

      await tester.tap(find.byTooltip('切换到日志'));
      await pumpFrames(tester);

      expect(
        harness.router.state.uri.toString(),
        FieldRoutes.journalPersonalTopTasks,
        reason: '回落到日志面只改面，不换路由',
      );
      expect(harness.shellState.activeJournalFace, JournalFace.journal);
      expect(find.text('面:日志').hitTestable(), findsOneWidget);
      expect(
        harness.isPageMounted(FieldRoutes.journalPersonalTopTasks),
        isTrue,
        reason: '十大任务面的 State 仍在同一宿主里保活，草稿不会随回落销毁',
      );
    });

    testWidgets('翻转控件有文字说明，指出切换后到达的面，且两面文案不同', (tester) async {
      final harness = FieldNavigationHarness(pageFor: twoFaces);
      addTearDown(harness.dispose);
      await harness.pump(tester);

      await harness.go(tester, FieldRoutes.journalPersonalTopTasks);

      expect(find.byTooltip('切换到日志'), findsOneWidget);
      expect(
        find.ancestor(
          of: find.byTooltip('切换到日志'),
          matching: find.byType(Semantics),
        ),
        findsWidgets,
      );

      await tester.tap(find.byTooltip('切换到日志'));
      await pumpFrames(tester);
      expect(find.byTooltip(RegExp(r'^切换到')), findsNothing);

      expect(
        JournalFaceTooltip.forFace(JournalFace.journal),
        isNot(JournalFaceTooltip.forFace(JournalFace.personalTopTasks)),
        reason: '两面文案必须互不相同',
      );
      final probeController = JournalFaceController();
      addTearDown(probeController.dispose);
      expect(
        probeController.flipTooltip,
        JournalFaceTooltip.forFace(JournalFace.journal),
        reason: '动作控制器与控件必须给出同一份文案，避免两处文案漂移',
      );
    });

    testWidgets('FieldPageActions 仍可把面重置为日志（首页写日志入口使用）', (tester) async {
      final harness = FieldNavigationHarness(pageFor: twoFaces);
      addTearDown(harness.dispose);
      await harness.pump(tester);
      await harness.go(tester, FieldRoutes.journalPersonalTopTasks);

      final BuildContext context = tester.element(find.text('面:个人十大任务'));
      FieldPageActions.of(context).setJournalFace(JournalFace.journal);
      await pumpFrames(tester);

      expect(harness.shellState.activeJournalFace, JournalFace.journal);
    });

    testWidgets('从个人十大任务面进任务详情再返回，仍在同一面', (tester) async {
      final harness = FieldNavigationHarness(pageFor: twoFaces);
      addTearDown(harness.dispose);
      await harness.pump(tester);

      await harness.go(tester, FieldRoutes.journalPersonalTopTasks);
      expect(
        harness.shellState.activeJournalFace,
        JournalFace.personalTopTasks,
      );
      final topTasksState = harness.probe<BranchProbeState>(
        '/journal/personal-top-tasks',
      );

      // 详情是根 Navigator 上的 overlay：push 后外壳与日志栏都留在下面。
      await harness.push(tester, FieldRoutes.taskDetailPath('t-1'));
      expect(harness.shellState.activeBranch, FieldBranch.journal);
      expect(
        find.byTooltip(RegExp(r'^切换到(个人十大任务|日志)$')),
        findsNothing,
        reason: '详情页不是日志面根，不呈现翻转控件',
      );

      await harness.pop(tester);
      expect(
        harness.shellState.activeJournalFace,
        JournalFace.personalTopTasks,
        reason: '返回后应仍停在离开前的那一面',
      );
      expect(find.text('面:个人十大任务').hitTestable(), findsOneWidget);
      expect(
        harness.probe<BranchProbeState>('/journal/personal-top-tasks'),
        same(topTasksState),
        reason: '返回同一面不应重建该面',
      );
    });

    testWidgets('从十大任务面切走再切回，仍停在那一面', (tester) async {
      final harness = FieldNavigationHarness(pageFor: twoFaces);
      addTearDown(harness.dispose);
      await harness.pump(tester);

      await harness.go(tester, FieldRoutes.journalPersonalTopTasks);
      expect(
        harness.shellState.activeJournalFace,
        JournalFace.personalTopTasks,
      );

      // 切到别的栏再切回日志：导航回到该栏上次的位置，面不该被重置。
      await harness.tapTab(tester, '视图');
      await harness.tapTab(tester, '日志');

      expect(
        harness.router.state.uri.toString(),
        FieldRoutes.journalPersonalTopTasks,
      );
      expect(
        harness.shellState.activeJournalFace,
        JournalFace.personalTopTasks,
      );
      expect(find.text('面:个人十大任务').hitTestable(), findsOneWidget);
    });

    testWidgets('日志入口的两个面不出现全任务列表、全任务过滤或创建入口', (tester) async {
      final harness = FieldNavigationHarness(pageFor: twoFaces);
      addTearDown(harness.dispose);
      await harness.pump(tester);

      await harness.go(tester, FieldRoutes.journal);
      expect(harness.visiblePage(), FieldRoutes.journal);

      final BuildContext context = tester.element(find.text('面:日志'));
      FieldPageActions.of(context).openJournalPersonalTopTasks!();
      await pumpFrames(tester);
      expect(harness.router.state.uri.toString(), FieldRoutes.journal);
      expect(
        harness.shellState.activeJournalFace,
        JournalFace.personalTopTasks,
      );
      expect(find.text('面:个人十大任务').hitTestable(), findsOneWidget);

      // 两个面都只呈现各自的页面；员工端顶层入口仍恰好五个。
      expect(harness.shellState.widget.tabs.length, 5);
      expect(FieldRoutes.topLevel.length, 5);
      expect(
        FieldRoutes.topLevel,
        isNot(contains('/journal/personal-top-tasks/picker')),
        reason: '任务选择是个人十大任务面的页内子流程，不是顶层入口也不是独立路由',
      );
    });

    testWidgets('回落动作只在十大任务面根出现，其它页面与子页都没有', (tester) async {
      final harness = FieldNavigationHarness(pageFor: twoFaces);
      addTearDown(harness.dispose);
      await harness.pump(tester);

      await harness.go(tester, FieldRoutes.journal);
      expect(find.byTooltip(RegExp(r'^切换到')), findsNothing);

      await harness.go(tester, FieldRoutes.journalPersonalTopTasks);
      expect(find.byTooltip('切换到日志'), findsOneWidget);

      // 日志子路由（历史列表）没有：子页里没有「翻转日志」这回事。
      await harness.go(tester, FieldRoutes.journalHistory);
      expect(find.byTooltip(RegExp(r'^切换到')), findsNothing);

      // 其它栏也没有该入口。
      await harness.go(tester, FieldRoutes.calendar);
      expect(find.byTooltip(RegExp(r'^切换到')), findsNothing);
      expect(harness.shellState.activeBranch, FieldBranch.calendar);
    });
  });
}
