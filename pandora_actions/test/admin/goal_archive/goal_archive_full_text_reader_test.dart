import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/goal_archive/goal_archive_models.dart';
import 'package:pandora_actions/admin/features/goal_archive/goal_archive_repository.dart';
import 'package:pandora_actions/admin/pages/admin_goal_archive_page.dart';
import 'package:pandora_actions/admin/shell/admin_long_text.dart';
import 'package:pandora_actions/admin/shell/admin_work_area.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';

import 'goal_archive_test_doubles.dart';

/// 归档页长文本完整阅读的集成测试。
///
/// 归档页不自建浮层：行内单行只读文本复用 `frontend--admin-shell` 公布的
/// `AdminOverflowText`（鼠标悬停或键盘焦点在工作区内给出同一份完整原文）。
/// 这里验证的是**本页接得对**：列布局稳定、浮层内容与锚点一致、不越出工作区、
/// 指针移开后收起、键盘焦点到达时可用且 Escape 关闭。
const String longGoalText =
    '第一条很长的目标原文：把公司十大目标整理成可执行的季度计划，'
    '并在每个季度末复盘完成情况与偏差原因，形成下一季度的输入。'
    '第二条：继续推进跨部门协作机制，明确责任人、时间点与验收标准。'
    '第三条：完善数据口径，保证首页统计与各实体真实计数一致，不建立统计表。';

final DateTime editedAt = DateTime(2026, 9, 1, 10, 30);

Widget harness({bool withWorkArea = true}) {
  final ScriptedGoalArchiveRepository repository =
      ScriptedGoalArchiveRepository(<GoalArchiveReadResult>[
        readPage(
          <GoalSummary>[
            archivedGoal(
              'g-1',
              text: longGoalText,
              creatorName: '张三',
              lastEditedAt: editedAt,
            ),
          ],
          hasMore: false,
          total: 1,
        ),
      ]);
  final Widget page = AdminGoalArchivePage(repository: repository);
  return MaterialApp(
    theme: AppTheme.light(),
    home: withWorkArea ? AdminWorkArea(child: page) : page,
  );
}

Future<TestGesture> hoverAnchor(WidgetTester tester) async {
  final TestGesture gesture = await tester.createGesture(
    kind: PointerDeviceKind.mouse,
  );
  await gesture.addPointer(location: Offset.zero);
  addTearDown(gesture.removePointer);
  await tester.pump();
  await gesture.moveTo(
    tester.getCenter(find.byKey(AdminOverflowText.anchorTextKey).first),
  );
  await tester.pumpAndSettle();
  return gesture;
}

void main() {
  group('归档页行内长文本（复用管理端公共阅读件）', () {
    testWidgets('单行列布局稳定：原文单行省略，创建者与最近编辑列仍在', (WidgetTester tester) async {
      await tester.pumpWidget(harness());
      await tester.pumpAndSettle();

      final Text anchor = tester.widget<Text>(
        find.byKey(AdminOverflowText.anchorTextKey).first,
      );
      expect(anchor.data, longGoalText, reason: '单行呈现的仍是同一份原文');
      expect(anchor.maxLines, 1);
      expect(anchor.overflow, TextOverflow.ellipsis);
      expect(find.text('张三'), findsOneWidget);
      expect(find.text(AppDate.day(editedAt)), findsOneWidget);
    });

    testWidgets('悬停显示同一份完整原文浮层，且不越出工作区', (WidgetTester tester) async {
      await tester.pumpWidget(harness());
      await tester.pumpAndSettle();
      expect(find.byType(AdminFullTextOverlay), findsNothing);

      await hoverAnchor(tester);

      expect(find.byType(AdminFullTextOverlay), findsOneWidget);
      final AdminFullTextOverlay overlay = tester.widget<AdminFullTextOverlay>(
        find.byType(AdminFullTextOverlay),
      );
      expect(overlay.text, longGoalText, reason: '浮层显示同一份完整原文，不做改写');

      final Rect workArea = tester.getRect(find.byType(AdminWorkArea));
      final Rect overlayRect = tester.getRect(
        find.byType(AdminFullTextOverlay),
      );
      expect(workArea.contains(overlayRect.topLeft), isTrue);
      expect(
        workArea.contains(overlayRect.bottomRight - const Offset(0.5, 0.5)),
        isTrue,
        reason: '浮层整体限制在工作区矩形内',
      );
    });

    testWidgets('指针移开后浮层收起', (WidgetTester tester) async {
      await tester.pumpWidget(harness());
      await tester.pumpAndSettle();

      final TestGesture gesture = await hoverAnchor(tester);
      expect(find.byType(AdminFullTextOverlay), findsOneWidget);

      await gesture.moveTo(const Offset(790, 590));
      await tester.pumpAndSettle();
      expect(find.byType(AdminFullTextOverlay), findsNothing);
    });

    testWidgets('键盘焦点到达时显示完整原文，Escape 关闭', (WidgetTester tester) async {
      await tester.pumpWidget(harness());
      await tester.pumpAndSettle();
      expect(find.byType(AdminFullTextOverlay), findsNothing);

      bool shown = false;
      for (int i = 0; i < 6 && !shown; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        shown = find.byType(AdminFullTextOverlay).evaluate().isNotEmpty;
      }
      expect(shown, isTrue, reason: '键盘焦点到达目标原文时应显示完整原文');

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(AdminFullTextOverlay), findsNothing);
    });
  });
}
