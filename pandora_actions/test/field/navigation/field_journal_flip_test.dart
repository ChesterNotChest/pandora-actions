import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/navigation/field_branch.dart';
import 'package:pandora_actions/field/navigation/field_page_actions.dart';
import 'package:pandora_actions/field/navigation/field_routes.dart';

import 'support/field_navigation_harness.dart';

/// 覆盖 `frontend--field-navigation`「个人十大任务归视图栏」的导航结构。
///
/// 页面内容归 `frontend--field-personal-top-tasks`；这里只验证入口方向、
/// 视图栏承载、返回落点、系统返回与旧日志深链兼容。
void main() {
  Widget probes(BuildContext context, String path) => BranchProbe(
    key: ValueKey<String>('probe:$path'),
    branch: FieldRoutes.branchOf(path) ?? FieldBranch.calendar,
    child: Text('面:$path'),
  );

  Future<FieldNavigationHarness> pumpHarness(WidgetTester tester) async {
    final harness = FieldNavigationHarness(pageFor: probes);
    addTearDown(harness.dispose);
    await harness.pump(tester);
    return harness;
  }

  group('个人十大任务：视图栏入口方向', () {
    testWidgets('入口在视图页眉：push 视图栏子路由，底部仍选视图', (tester) async {
      final harness = await pumpHarness(tester);

      final BuildContext context = tester.element(find.text('视图').last);
      FieldPageActions.of(context).openJournalPersonalTopTasks!();
      await pumpFrames(tester);

      expect(
        harness.router.state.uri.path,
        FieldRoutes.calendarPersonalTopTasks,
      );
      expect(harness.shellState.activeBranch, FieldBranch.calendar);
      expect(
        harness.isPageVisible(FieldRoutes.calendarPersonalTopTasks),
        isTrue,
      );
      expect(harness.isPageVisible(FieldRoutes.calendar), isFalse);
    });

    testWidgets('系统返回/页眉返回都落回 /calendar，十大任务页仍保活', (tester) async {
      final harness = await pumpHarness(tester);

      final BuildContext context = tester.element(find.text('视图').last);
      FieldPageActions.of(context).openJournalPersonalTopTasks!();
      await pumpFrames(tester);
      final topTasksState = harness.probe<BranchProbeState>(
        FieldRoutes.calendarPersonalTopTasks,
      );

      expect(harness.router.canPop(), isTrue);
      await harness.pop(tester);

      expect(harness.router.state.uri.path, FieldRoutes.calendar);
      expect(harness.shellState.activeBranch, FieldBranch.calendar);
      expect(harness.isPageVisible(FieldRoutes.calendar), isTrue);
      expect(
        harness.isPageMounted(FieldRoutes.calendarPersonalTopTasks),
        isTrue,
        reason: '返回视图只隐藏保活页，不销毁草稿 State',
      );
      expect(
        harness.probe<BranchProbeState>(FieldRoutes.calendarPersonalTopTasks),
        same(topTasksState),
      );

      // 再次进入仍是同一份页面 State，未保存草稿可恢复。
      FieldPageActions.of(tester.element(find.text('视图').last))
          .openJournalPersonalTopTasks!();
      await pumpFrames(tester);
      expect(
        harness.router.state.uri.path,
        FieldRoutes.calendarPersonalTopTasks,
      );
      expect(
        harness.probe<BranchProbeState>(FieldRoutes.calendarPersonalTopTasks),
        same(topTasksState),
      );
    });

    testWidgets('切到日志再从底部回视图，落在 /calendar 且草稿页仍保活', (tester) async {
      final harness = await pumpHarness(tester);

      FieldPageActions.of(tester.element(find.text('视图').last))
          .openJournalPersonalTopTasks!();
      await pumpFrames(tester);
      final topTasksState = harness.probe<BranchProbeState>(
        FieldRoutes.calendarPersonalTopTasks,
      );

      await harness.tapTab(tester, '日志');
      expect(harness.router.state.uri.path, FieldRoutes.journal);
      expect(harness.shellState.activeBranch, FieldBranch.journal);

      await harness.tapTab(tester, '视图');
      expect(harness.router.state.uri.path, FieldRoutes.calendar);
      expect(harness.shellState.activeBranch, FieldBranch.calendar);
      expect(harness.isPageVisible(FieldRoutes.calendar), isTrue);
      expect(
        harness.isPageMounted(FieldRoutes.calendarPersonalTopTasks),
        isTrue,
      );
      expect(
        harness.probe<BranchProbeState>(FieldRoutes.calendarPersonalTopTasks),
        same(topTasksState),
      );

      // 从视图页眉重新进入，仍是同一份保活 State。
      FieldPageActions.of(tester.element(find.text('视图').last))
          .openJournalPersonalTopTasks!();
      await pumpFrames(tester);
      expect(
        harness.probe<BranchProbeState>(FieldRoutes.calendarPersonalTopTasks),
        same(topTasksState),
      );
    });

    testWidgets('旧日志深链重定向到视图栏新路径并选中视图', (tester) async {
      final harness = await pumpHarness(tester);

      await harness.go(tester, FieldRoutes.legacyJournalPersonalTopTasks);

      expect(
        harness.router.state.uri.path,
        FieldRoutes.calendarPersonalTopTasks,
      );
      expect(harness.shellState.activeBranch, FieldBranch.calendar);
      expect(
        harness.isPageVisible(FieldRoutes.calendarPersonalTopTasks),
        isTrue,
      );
    });

    testWidgets('日志栏不再承载十大任务，也不再提供日志面切换', (tester) async {
      final harness = await pumpHarness(tester);

      await harness.go(tester, FieldRoutes.journal);
      expect(harness.shellState.activeBranch, FieldBranch.journal);
      expect(
        find.byTooltip(RegExp(r'^切换到')),
        findsNothing,
        reason: '日志页眉不再有双面切换动作',
      );

      // 日志栏内没有旧的个人十大任务路由；旧路径会重定向到视图栏。
      await harness.go(tester, FieldRoutes.legacyJournalPersonalTopTasks);
      expect(harness.shellState.activeBranch, FieldBranch.calendar);
      expect(
        harness.router.state.uri.path,
        FieldRoutes.calendarPersonalTopTasks,
      );
    });

    testWidgets('个人十大任务不是第六个底部入口', (tester) async {
      final harness = await pumpHarness(tester);

      await harness.go(tester, FieldRoutes.calendarPersonalTopTasks);

      expect(harness.shellState.widget.tabs.length, 5);
      expect(FieldRoutes.topLevel.length, 5);
      expect(
        FieldRoutes.topLevel,
        isNot(contains(FieldRoutes.calendarPersonalTopTasks)),
      );
      expect(
        FieldRoutes.topLevel,
        isNot(contains(FieldRoutes.legacyJournalPersonalTopTasks)),
      );
    });
  });
}
