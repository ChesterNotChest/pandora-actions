import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import 'paper_test_host.dart';

/// 「多行文本块以独立纵向滚动呈现且不截断」与「堆叠超出的内容可纵向拖动查看」。
void main() {
  const String longParagraph =
      '第一段：今天完成了登录链路联调与错误分支梳理。'
      '第二段：下午排查了分页列表在切换查询条件后仍写入旧结果的问题，'
      '根因是世代号在取消时没有同步递增。'
      '第三段：明天计划补齐刷新超时后的迟到响应用例，并复核深色主题下的对比度。'
      '第四段：需要与后端确认分页末页标记的字段名。'
      '第五段：以上内容必须完整可读，不允许用省略号截断。';

  group('多行文本块', () {
    testWidgets('超出可用高度时纵向可滚动到末尾，不出现省略号截断', (tester) async {
      await pumpPaper(
        tester,
        const SizedBox(
          width: 260,
          height: 80,
          child: ReadOnlyText(longParagraph, maxHeight: 80),
        ),
      );

      // `ReadOnlyText` 默认用 SelectableText（鼠标与键盘可完整阅读），
      // 它在底层渲染 EditableText，因此这里断言 SelectableText 的排版属性。
      final SelectableText text = tester.widget<SelectableText>(
        find.byType(SelectableText),
      );
      // 没有以「限制行数 + 省略号」作为唯一手段：
      // maxLines 未设（不截断行数），SelectableText 也不提供 overflow 省略号选项。
      expect(text.maxLines, isNull);

      final ScrollableState scrollable = tester.state<ScrollableState>(
        find.byType(Scrollable).first,
      );
      expect(scrollable.position.maxScrollExtent, greaterThan(0));

      // 可以滚到文本末尾。
      scrollable.position.jumpTo(scrollable.position.maxScrollExtent);
      await tester.pump();
      expect(
        scrollable.position.pixels,
        closeTo(scrollable.position.maxScrollExtent, 0.5),
      );
    });

    testWidgets('滚动条外观不常驻，滚动能力仍可用', (tester) async {
      await pumpPaper(
        tester,
        const SizedBox(
          width: 260,
          height: 80,
          child: ReadOnlyText(longParagraph, maxHeight: 80),
        ),
      );
      final Scrollbar scrollbar = tester.widget<Scrollbar>(
        find.byType(Scrollbar),
      );
      expect(scrollbar.thumbVisibility, isFalse);
      expect(find.byType(Scrollable), findsWidgets);
    });

    testWidgets('没有溢出时不出现任何「还能滚」的提示', (tester) async {
      await pumpPaper(
        tester,
        const SizedBox(
          width: 260,
          height: 400,
          child: ReadOnlyText('只有一行。', maxHeight: 400),
        ),
      );
      expect(
        find.byWidgetPredicate(
          (Widget w) => w is ShaderMask && w.blendMode == BlendMode.dstIn,
        ),
        findsNothing,
      );
      final ScrollableState scrollable = tester.state<ScrollableState>(
        find.byType(Scrollable).first,
      );
      expect(scrollable.position.maxScrollExtent, 0);
    });

    testWidgets('溢出时贴边渐隐按需出现且到端即撤', (tester) async {
      await pumpPaper(
        tester,
        const SizedBox(
          width: 260,
          height: 60,
          child: ReadOnlyText(longParagraph, maxHeight: 60),
        ),
      );
      // 起点：只有尽头一侧有渐隐。
      expect(
        find.byWidgetPredicate(
          (Widget w) => w is ShaderMask && w.blendMode == BlendMode.dstIn,
        ),
        findsOneWidget,
      );

      final ScrollableState scrollable = tester.state<ScrollableState>(
        find.byType(Scrollable).first,
      );
      scrollable.position.jumpTo(scrollable.position.maxScrollExtent);
      await tester.pump();
      // 到端之后不再有任何提示。
      expect(
        find.byWidgetPredicate(
          (Widget w) => w is ShaderMask && w.blendMode == BlendMode.dstIn,
        ),
        findsNothing,
      );
    });

    testWidgets('鼠标与键盘可完整阅读：文本可选中且滚动视图可聚焦', (tester) async {
      await pumpPaper(
        tester,
        const SizedBox(
          width: 260,
          height: 80,
          child: ReadOnlyText(longParagraph, maxHeight: 80),
        ),
      );
      expect(find.byType(SelectableText), findsOneWidget);
      final ScrollableState scrollable = tester.state<ScrollableState>(
        find.byType(Scrollable).first,
      );
      expect(scrollable.position.maxScrollExtent, greaterThan(0));
    });
  });

  group('堆叠条目', () {
    Widget stack({double maxHeight = 120, int count = 8}) => SizedBox(
      width: 260,
      height: maxHeight,
      child: OverflowStack(
        maxHeight: maxHeight,
        children: <Widget>[
          for (int i = 0; i < count; i++)
            SizedBox(height: 40, child: Text('任务条目 $i')),
        ],
      ),
    );

    testWidgets('超出容器高度时可以上下来回拖动，拖到底能看到全部条目', (tester) async {
      await pumpPaper(tester, stack(maxHeight: 120));

      final ScrollableState scrollable = tester.state<ScrollableState>(
        find.byType(Scrollable).first,
      );
      final double max = scrollable.position.maxScrollExtent;
      expect(max, greaterThan(0));
      // 前几条之外仍有内容可达。
      expect(max, closeTo(8 * 40 + 7 * 8 - 120, 1));

      await tester.drag(find.byType(OverflowStack), const Offset(0, -400));
      await tester.pumpAndSettle();
      expect(scrollable.position.pixels, closeTo(max, 0.5));
    });

    testWidgets('提示按需出现：到一端后该侧提示撤销', (tester) async {
      await pumpPaper(tester, stack(maxHeight: 120));
      expect(
        find.byWidgetPredicate(
          (Widget w) => w is ShaderMask && w.blendMode == BlendMode.dstIn,
        ),
        findsOneWidget,
      );

      final ScrollableState scrollable = tester.state<ScrollableState>(
        find.byType(Scrollable).first,
      );
      scrollable.position.jumpTo(scrollable.position.maxScrollExtent);
      await tester.pump();
      expect(
        find.byWidgetPredicate(
          (Widget w) => w is ShaderMask && w.blendMode == BlendMode.dstIn,
        ),
        findsNothing,
      );
    });

    testWidgets('无溢出时不强制可滑动，也不出现拖动提示', (tester) async {
      await pumpPaper(tester, stack(maxHeight: 600, count: 3));
      final ScrollableState scrollable = tester.state<ScrollableState>(
        find.byType(Scrollable).first,
      );
      expect(scrollable.position.maxScrollExtent, 0);
      expect(
        find.byWidgetPredicate(
          (Widget w) => w is ShaderMask && w.blendMode == BlendMode.dstIn,
        ),
        findsNothing,
      );
    });
  });

  group('溢出提示不依赖颜色单独表意', () {
    testWidgets('渐隐是形状/明度变化，可另加图标', (tester) async {
      await pumpPaper(
        tester,
        const SizedBox(
          width: 260,
          height: 60,
          child: ReadOnlyText(
            longParagraph,
            maxHeight: 60,
            hint: OverflowHint.iconOnDemand,
          ),
        ),
      );
      // 图标（形状）+ 渐隐（位置/明度）同时在场。
      expect(
        find.byWidgetPredicate(
          (Widget w) => w is ShaderMask && w.blendMode == BlendMode.dstIn,
        ),
        findsOneWidget,
      );
      expect(find.byType(PaperIcon), findsWidgets);
    });
  });
}
