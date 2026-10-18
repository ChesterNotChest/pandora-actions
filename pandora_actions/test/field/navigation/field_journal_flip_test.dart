import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/navigation/field_branch.dart';
import 'package:pandora_actions/field/navigation/field_page_actions.dart';
import 'package:pandora_actions/field/navigation/field_routes.dart';
import 'package:pandora_actions/field/navigation/field_shell.dart';
import 'package:pandora_actions/field/navigation/journal_face.dart';

import 'support/field_navigation_harness.dart';

/// 覆盖 `frontend--field-navigation` 的「日志页与个人十大任务面互为两面，
/// 可翻转切换」Requirement 的全部 Scenario。
///
/// 日志页与个人十大任务面的**内容**分别归 `frontend--field-journal` 与
/// `frontend--field-personal-top-tasks`；这里只验证两面关系与翻转控件本身：
/// 用两个内容不同的探测页代表两个面，翻转后必须换成另一个面。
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

  group('日志入口两面的翻转', () {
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

    testWidgets('点击右下角翻转控件在两面之间切换', (tester) async {
      final harness = FieldNavigationHarness(pageFor: twoFaces);
      addTearDown(harness.dispose);
      await harness.pump(tester);

      await harness.tapTab(tester, '日志');
      await tester.tap(find.byType(JournalFlipButton));
      await pumpFrames(tester);

      expect(
        harness.shellState.activeJournalFace,
        JournalFace.personalTopTasks,
      );
      expect(find.text('面:个人十大任务').hitTestable(), findsOneWidget);
      expect(find.text('面:日志').hitTestable(), findsNothing);

      await tester.tap(find.byType(JournalFlipButton));
      await pumpFrames(tester);
      expect(harness.shellState.activeJournalFace, JournalFace.journal);
      expect(find.text('面:日志').hitTestable(), findsOneWidget);
    });

    testWidgets('翻转不换路由：另一面的页面留在树里（草稿不丢）', (tester) async {
      final harness = FieldNavigationHarness(pageFor: twoFaces);
      addTearDown(harness.dispose);
      await harness.pump(tester);

      await harness.go(tester, FieldRoutes.journal);
      final journalState = harness.probe<BranchProbeState>('/journal');
      expect(
        harness.isPageMounted(FieldRoutes.journalPersonalTopTasks),
        isFalse,
        reason: '还没翻过去的那一面不应构建',
      );

      await tester.tap(find.byType(JournalFlipButton));
      await pumpFrames(tester);

      expect(
        harness.isPageMounted(FieldRoutes.journalPersonalTopTasks),
        isTrue,
      );
      expect(
        harness.probe<BranchProbeState>('/journal'),
        same(journalState),
        reason: '翻转只改可见面，日志面 State 不得重建',
      );
    });

    testWidgets('翻转控件有文字说明，指出切换后到达的面，且两面文案不同', (tester) async {
      final harness = FieldNavigationHarness(pageFor: twoFaces);
      addTearDown(harness.dispose);
      await harness.pump(tester);

      await harness.go(tester, FieldRoutes.journal);

      Tooltip flipTooltip() => tester.widget<Tooltip>(
        find.descendant(
          of: find.byType(JournalFlipButton),
          matching: find.byType(Tooltip),
        ),
      );
      expect(flipTooltip().message, '切换到个人十大任务');
      expect(
        find.descendant(
          of: find.byType(JournalFlipButton),
          matching: find.byType(Semantics),
        ),
        findsWidgets,
      );

      await tester.tap(find.byType(JournalFlipButton));
      await pumpFrames(tester);
      expect(flipTooltip().message, '切换到日志');

      expect(
        JournalFlipButton.tooltipFor(JournalFace.journal),
        isNot(JournalFlipButton.tooltipFor(JournalFace.personalTopTasks)),
        reason: '两面文案必须互不相同',
      );
      final probeController = JournalFaceController();
      addTearDown(probeController.dispose);
      expect(
        probeController.flipTooltip,
        JournalFlipButton.tooltipFor(JournalFace.journal),
        reason: '动作控制器与控件必须给出同一份文案，避免两处文案漂移',
      );
    });

    testWidgets('通过 FieldPageActions 翻转与直接点控件等价', (tester) async {
      final harness = FieldNavigationHarness(pageFor: twoFaces);
      addTearDown(harness.dispose);
      await harness.pump(tester);
      await harness.go(tester, FieldRoutes.journal);

      // 页面 owner 用同一动作翻转，不必自己拼路径、也不换路由。
      final context = tester.element(find.byType(JournalFlipButton));
      FieldPageActions.of(context).setJournalFace(JournalFace.personalTopTasks);
      await pumpFrames(tester);

      expect(
        harness.shellState.activeJournalFace,
        JournalFace.personalTopTasks,
      );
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
        find.byType(JournalFlipButton),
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

    testWidgets('翻到另一面后切走再切回，仍停在那一面', (tester) async {
      final harness = FieldNavigationHarness(pageFor: twoFaces);
      addTearDown(harness.dispose);
      await harness.pump(tester);

      await harness.go(tester, FieldRoutes.journal);
      await tester.tap(find.byType(JournalFlipButton));
      await pumpFrames(tester);
      expect(
        harness.shellState.activeJournalFace,
        JournalFace.personalTopTasks,
      );

      // 切到别的栏再切回日志：导航回到该栏上次的位置，面不该被重置。
      await harness.tapTab(tester, '视图');
      await harness.tapTab(tester, '日志');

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

      await tester.tap(find.byType(JournalFlipButton));
      await pumpFrames(tester);
      expect(harness.visiblePage(), FieldRoutes.journalPersonalTopTasks);

      // 两个面都只呈现各自的页面；员工端顶层入口仍恰好五个。
      expect(harness.shellState.widget.tabs.length, 5);
      expect(FieldRoutes.topLevel.length, 5);
      expect(
        FieldRoutes.topLevel,
        isNot(contains('/journal/personal-top-tasks/picker')),
        reason: '任务选择是个人十大任务面的页内子流程，不是顶层入口也不是独立路由',
      );
    });

    testWidgets('翻转控件只在日志入口的两个面根出现，进入子页后隐藏', (tester) async {
      final harness = FieldNavigationHarness(pageFor: twoFaces);
      addTearDown(harness.dispose);
      await harness.pump(tester);

      await harness.go(tester, FieldRoutes.calendar);
      expect(find.byType(JournalFlipButton), findsNothing);

      await harness.go(tester, FieldRoutes.journal);
      expect(find.byType(JournalFlipButton), findsOneWidget);

      await harness.go(tester, FieldRoutes.journalPersonalTopTasks);
      expect(find.byType(JournalFlipButton), findsOneWidget);

      // 日志子路由（历史列表）没有：子页里没有「翻转日志」这回事。
      await harness.go(tester, FieldRoutes.journalHistory);
      expect(find.byType(JournalFlipButton), findsNothing);
      expect(harness.shellState.activeBranch, FieldBranch.journal);
    });
  });
}
