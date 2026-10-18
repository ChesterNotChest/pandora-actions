import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/organization/widgets/organization_common.dart';
import 'package:pandora_actions/admin/shell/admin_long_text.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';

/// 组织架构页对 `frontend--admin-shell` 共享长文本组件的**使用契约**：
/// 单行放不下时，鼠标悬停**或键盘焦点**都能读到同一份完整原文；
/// 未溢出时不给任何「还能读更多」的提示。组件本身由 admin-shell owner 实现与测试，
/// 这里只验证本页依赖的行为，不复制其内部实现，也不另写只支持悬停的第二套提示。
void main() {
  const String longName = '研发部组织架构与人员关系维护示例超长部门名称用于验证完整阅读';
  const String shortName = '研发部';
  final Finder overlayFinder = find.byKey(AdminFullTextOverlay.overlayKey);

  Future<void> pumpAnchor(
    WidgetTester tester,
    String text, {
    FocusNode? focusNode,
    double width = 120,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: width,
              child: OrganizationEllipsisText(text, focusNode: focusNode),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> hoverOver(WidgetTester tester, Finder finder) async {
    final TestGesture gesture = await tester.createGesture(
      kind: PointerDeviceKind.mouse,
    );
    await gesture.addPointer(location: Offset.zero);
    addTearDown(gesture.removePointer);
    await tester.pump();
    await gesture.moveTo(tester.getCenter(finder));
    await tester.pumpAndSettle();
  }

  String overlayText(WidgetTester tester) => tester
      .widget<SelectableText>(
        find.descendant(
          of: overlayFinder,
          matching: find.byType(SelectableText),
        ),
      )
      .data!;

  testWidgets('放不下的单行文本可由键盘焦点读到完整原文并可用 Escape 关闭', (tester) async {
    final FocusNode focusNode = FocusNode(debugLabel: 'org-long-text-keyboard');
    addTearDown(focusNode.dispose);
    await pumpAnchor(tester, longName, focusNode: focusNode);

    expect(overlayFinder, findsNothing, reason: '未悬停也未聚焦时不展示浮层');
    expect(
      tester.widget<Text>(find.byKey(AdminOverflowText.anchorTextKey)).data,
      longName,
      reason: '锚点保留完整原文数据，只在显示层省略',
    );

    focusNode.requestFocus();
    await tester.pumpAndSettle();

    expect(focusNode.hasFocus, isTrue);
    expect(overlayFinder, findsOneWidget, reason: '键盘焦点到达即可读全文，不要求鼠标');
    expect(overlayText(tester), longName);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    expect(overlayFinder, findsNothing, reason: 'Escape 关闭浮层');
  });

  testWidgets('悬停是键盘之外的等价入口', (tester) async {
    await pumpAnchor(tester, longName);

    await hoverOver(tester, find.byKey(AdminOverflowText.anchorTextKey));

    expect(overlayFinder, findsOneWidget);
    expect(overlayText(tester), longName);
  });

  testWidgets('未溢出的文本不给「还能读更多」的提示', (tester) async {
    final FocusNode focusNode = FocusNode(debugLabel: 'org-long-text-short');
    addTearDown(focusNode.dispose);
    await pumpAnchor(tester, shortName, focusNode: focusNode, width: 400);

    focusNode.requestFocus();
    await tester.pumpAndSettle();
    expect(overlayFinder, findsNothing);

    await hoverOver(tester, find.byKey(AdminOverflowText.anchorTextKey));
    expect(overlayFinder, findsNothing);
  });
}
