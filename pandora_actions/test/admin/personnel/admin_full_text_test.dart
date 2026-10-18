import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/shell/admin_long_text.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';

/// 本页对 `frontend--admin-shell` 共享长文本组件（[AdminOverflowText]）的**使用契约**：
/// 单行保持列布局、悬停与键盘焦点都读到同一份完整原文、Escape 关闭、
/// 电话号码逐字符保真（前导零与区号不丢）。组件本身由 admin-shell owner 实现与测试，
/// 这里只验证本页依赖的行为，不复制其内部实现。
void main() {
  const String longPhone = '+86 010-0000-1111-2222-3333-4444';
  final Finder overlayFinder = find.byKey(AdminFullTextOverlay.overlayKey);

  /// 有限帧推进：浮层出现/关闭与微任务在有限帧内完成，不使用无限 settle。
  Future<void> pumpFrames(WidgetTester tester, {int frames = 12}) async {
    for (int i = 0; i < frames; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> pumpCell(
    WidgetTester tester, {
    required String text,
    double width = 90,
    FocusNode? focusNode,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: width,
              child: AdminOverflowText(text: text, focusNode: focusNode),
            ),
          ),
        ),
      ),
    );
    await pumpFrames(tester);
  }

  Future<void> hoverOver(WidgetTester tester, Finder finder) async {
    final TestGesture gesture = await tester.createGesture(
      kind: PointerDeviceKind.mouse,
    );
    await gesture.addPointer(location: Offset.zero);
    addTearDown(gesture.removePointer);
    await tester.pump();
    await gesture.moveTo(tester.getCenter(finder));
    await pumpFrames(tester);
  }

  String overlayText(WidgetTester tester) => tester
      .widget<SelectableText>(
        find.descendant(
          of: overlayFinder,
          matching: find.byType(SelectableText),
        ),
      )
      .data!;

  testWidgets('未超出列宽时悬停不出现浮层', (WidgetTester tester) async {
    await pumpCell(tester, text: '张三', width: 400);

    await hoverOver(tester, find.byKey(AdminOverflowText.anchorTextKey));

    expect(overlayFinder, findsNothing);
  });

  testWidgets('超出列宽时悬停显示同一份完整原文', (WidgetTester tester) async {
    await pumpCell(tester, text: longPhone);

    expect(overlayFinder, findsNothing, reason: '未悬停时不出现浮层');
    expect(
      tester.widget<Text>(find.byKey(AdminOverflowText.anchorTextKey)).data,
      longPhone,
      reason: '单元格保留完整原文数据，只是显示层省略',
    );

    await hoverOver(tester, find.byKey(AdminOverflowText.anchorTextKey));

    expect(overlayFinder, findsOneWidget);
    expect(overlayText(tester), longPhone);
  });

  testWidgets('键盘焦点同样可读全文，Escape 关闭浮层', (WidgetTester tester) async {
    final FocusNode focusNode = FocusNode();
    addTearDown(focusNode.dispose);
    await pumpCell(tester, text: longPhone, focusNode: focusNode);

    focusNode.requestFocus();
    await pumpFrames(tester);

    expect(overlayFinder, findsOneWidget, reason: '焦点到达即可读全文');
    expect(overlayText(tester), longPhone);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await pumpFrames(tester);

    expect(overlayFinder, findsNothing, reason: 'Escape 关闭浮层');
  });

  testWidgets('电话号码按原值呈现，不丢前导零与区号', (WidgetTester tester) async {
    const String withLeadingZero = '0000-1234-5678-9012-3456-7890';
    await pumpCell(tester, text: withLeadingZero);

    await hoverOver(tester, find.byKey(AdminOverflowText.anchorTextKey));

    expect(overlayText(tester), withLeadingZero);
  });
}
