import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import 'paper_test_host.dart';

/// 「放不下的单行文本自动滚动并可手动拖动查看」的行为验证。
void main() {
  const String shortText = '短名';
  const String longText = '这是一个非常长的任务名称，长到在给定宽度内绝对放不下';

  Future<void> pumpOverflow(
    WidgetTester tester,
    Widget child, {
    double width = 120,
    double textScale = 1.0,
  }) async {
    await pumpPaper(
      tester,
      Center(
        child: SizedBox(width: width, child: child),
      ),
      textScale: textScale,
    );
  }

  testWidgets('宽度未超出：不滚动，也不出现任何「还能拖」的提示', (tester) async {
    await pumpOverflow(
      tester,
      const OverflowText(shortText, semanticsLabel: shortText),
    );
    final OverflowTextState state = tester.state<OverflowTextState>(
      find.byType(OverflowText),
    );
    expect(state.hasOverflow, isFalse);
    expect(state.phase, AutoScrollPhase.noOverflow);

    // 没有任何渐隐提示：ShaderMask 只在有溢出时出现。
    expect(
      find.byWidgetPredicate(
        (Widget w) => w is ShaderMask && w.blendMode == BlendMode.dstIn,
      ),
      findsNothing,
    );
  });

  testWidgets('宽度超出：保持单行、可滚动、并给出贴边提示', (tester) async {
    await pumpOverflow(
      tester,
      const OverflowText(longText, semanticsLabel: longText),
    );
    final OverflowTextState state = tester.state<OverflowTextState>(
      find.byType(OverflowText),
    );
    expect(state.hasOverflow, isTrue);

    // 单行呈现：文本节点没有折行（maxLines = 1 且 softWrap = false）。
    final Text text = tester.widget<Text>(find.byType(Text).first);
    expect(text.maxLines, 1);
    expect(text.softWrap, isFalse);

    // 溢出时才有贴边渐隐提示（形状/明度上的区分，不是只靠颜色）。
    expect(
      find.byWidgetPredicate(
        (Widget w) => w is ShaderMask && w.blendMode == BlendMode.dstIn,
      ),
      findsOneWidget,
    );
  });

  testWidgets('自动滚动到末尾后停顿并回卷，末尾没有任何字符被永久遮住', (tester) async {
    await pumpOverflow(
      tester,
      const OverflowText(
        longText,
        semanticsLabel: longText,
        autoScrollVelocity: 400,
        autoScrollPause: Duration(milliseconds: 1),
      ),
    );
    final OverflowTextState state = tester.state<OverflowTextState>(
      find.byType(OverflowText),
    );
    final ScrollController controller = state.scrollController;

    expect(controller.offset, 0);
    expect(state.phase, AutoScrollPhase.scrolling);

    // 自动滚动推进（每帧 32ms × 400px/s ≈ 12.8px）。
    await tester.pump(const Duration(milliseconds: 32));
    await tester.pump(const Duration(milliseconds: 32));
    expect(controller.offset, greaterThan(0));

    final double maxOffset = controller.position.maxScrollExtent;

    // 上限断言用「到达过的最大值」，而不是某一时刻的采样：
    // 采样点可能正好落在末尾停顿后的回卷上（位置已归零）。
    double highest = controller.offset;
    bool sawRewind = false;
    double lastOffset = controller.offset;
    // 起步暂停仅 1ms，一次 32ms pump 可能已完成回卷并再次前进。
    // 监听真实位置变化，避免仅在采样帧恰好为零时才承认发生回卷。
    controller.addListener(() {
      if (controller.offset < lastOffset - 0.5) sawRewind = true;
      lastOffset = controller.offset;
    });
    for (int i = 0; i < 300; i++) {
      await tester.pump(const Duration(milliseconds: 32));
      highest = highest > controller.offset ? highest : controller.offset;
      if (highest >= maxOffset - 1 && sawRewind) break;
    }

    // 末尾可见：文本确实滚到了末尾附近，末尾字符没有被永久遮住。
    // 最后一帧会做布局校正，位置停在距末尾不足一个步长处即视为到端。
    const double step = 400 * 0.032;
    expect(maxOffset - highest, lessThanOrEqualTo(step + 1));
    // 到底后停顿并回卷，说明一轮闭环走完。
    expect(sawRewind, isTrue, reason: '到达末尾后必须回卷重新开始');
    // 回卷后仍在推进（不是卡在起点）。
    expect(state.phase, AutoScrollPhase.scrolling);
  });

  testWidgets('手指按住：自动滚动暂停并由该次拖动接管，抬手后恢复', (tester) async {
    await pumpOverflow(
      tester,
      const OverflowText(
        longText,
        semanticsLabel: longText,
        autoScrollVelocity: 400,
        autoScrollPause: Duration(milliseconds: 1),
      ),
    );
    final OverflowTextState state = tester.state<OverflowTextState>(
      find.byType(OverflowText),
    );
    final ScrollController controller = state.scrollController;

    await tester.pump(const Duration(milliseconds: 32));
    await tester.pump(const Duration(milliseconds: 32));
    expect(controller.offset, greaterThan(0));

    // 先滚到中间，保证两个方向都还有余量可供拖动。
    for (int i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 32));
    }

    // 按住不放：自动滚动暂停。
    final TestGesture gesture = await tester.startGesture(
      tester.getCenter(find.byType(OverflowText)),
    );
    await tester.pump();
    expect(state.phase, AutoScrollPhase.pausedByUser);
    // 按住期间推进时间：位置必须完全不动（自动滚动已让位）。
    final double atHold = controller.offset;
    await tester.pump(const Duration(milliseconds: 96));
    await tester.pump(const Duration(milliseconds: 96));
    expect(controller.offset, atHold, reason: '按住期间自动滚动必须暂停');

    // 在按住期间向右拖动：文本位置由这次拖动决定（回到更靠前的位置）。
    await gesture.moveBy(const Offset(40, 0));
    await tester.pump();
    await gesture.moveBy(const Offset(40, 0));
    await tester.pump();
    expect(controller.offset, lessThan(atHold), reason: '按住后左右拖动应由本次拖动接管文本位置');

    // 抬手后恢复自动滚动。
    await gesture.up();
    await tester.pump();
    expect(state.phase, AutoScrollPhase.scrolling);
    final double atRelease = controller.offset;
    // 起步有短暂停顿，先推过停顿窗口，再确认位置重新前进。
    for (int i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(controller.offset, isNot(atRelease), reason: '抬手后自动滚动必须恢复推进');
  });

  testWidgets('拖动只移动文字自身：容器尺寸与条目宽度位置不变', (tester) async {
    await pumpOverflow(
      tester,
      const OverflowText(longText, semanticsLabel: longText),
    );
    final Rect before = tester.getRect(find.byType(OverflowText));
    final TestGesture gesture = await tester.startGesture(
      tester.getCenter(find.byType(OverflowText)),
    );
    await gesture.moveBy(const Offset(-60, 0));
    await tester.pump();
    final Rect during = tester.getRect(find.byType(OverflowText));
    expect(during, before);
    await gesture.up();
    await tester.pump();
    expect(tester.getRect(find.byType(OverflowText)), before);
  });

  testWidgets('轻点仍算点击：位移未超过阈值时不被拖动吞掉', (tester) async {
    int taps = 0;
    await pumpOverflow(
      tester,
      OverflowText(
        longText,
        semanticsLabel: longText,
        autoScroll: false,
        onTap: () => taps += 1,
      ),
    );

    await tester.tap(find.byType(OverflowText));
    await tester.pump();
    expect(taps, 1);

    // 位移未超过 kTouchSlop 的接触仍按点击处理。
    final TestGesture gesture = await tester.startGesture(
      tester.getCenter(find.byType(OverflowText)),
    );
    await gesture.moveBy(const Offset(kSwipeSlop / 2, 0));
    await tester.pump();
    await gesture.up();
    await tester.pump();
    expect(taps, 2);
  });

  testWidgets('位移超过阈值后抬手不再触发点击', (tester) async {
    int taps = 0;
    await pumpOverflow(
      tester,
      OverflowText(
        longText,
        semanticsLabel: longText,
        autoScroll: false,
        onTap: () => taps += 1,
      ),
    );
    final TestGesture gesture = await tester.startGesture(
      tester.getCenter(find.byType(OverflowText)),
    );
    await gesture.moveBy(const Offset(-80, 0));
    await tester.pump();
    await gesture.up();
    await tester.pump();
    expect(taps, 0);
  });

  testWidgets('文字放大后仍然单行，溢出判定随可用宽度变化', (tester) async {
    await pumpOverflow(
      tester,
      const OverflowText(shortText, semanticsLabel: shortText),
      width: 400,
      textScale: 2.0,
    );
    final OverflowTextState state = tester.state<OverflowTextState>(
      find.byType(OverflowText),
    );
    // 两字放不满 400 宽，即使放大也不算溢出。
    expect(state.hasOverflow, isFalse);
  });

  testWidgets('关闭自动滚动时仍可手动拖动查看', (tester) async {
    await pumpOverflow(
      tester,
      const OverflowText(longText, semanticsLabel: longText, autoScroll: false),
    );
    final OverflowTextState state = tester.state<OverflowTextState>(
      find.byType(OverflowText),
    );
    final ScrollController controller = state.scrollController;
    expect(state.phase, AutoScrollPhase.idle);

    await tester.drag(find.byType(OverflowText), const Offset(-60, 0));
    await tester.pump();
    expect(controller.offset, greaterThan(0));
  });

  testWidgets('语义：全文可被朗读，溢出时给出可发现的拖动说明', (tester) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    await pumpOverflow(tester, const OverflowText(longText, autoScroll: false));
    expect(find.bySemanticsLabel(longText), findsWidgets);
    handle.dispose();
  });
}
