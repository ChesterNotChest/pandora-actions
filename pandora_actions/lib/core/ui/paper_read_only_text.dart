import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'gesture_arbitration.dart';
import 'paper_hint.dart';

/// 以段落/文本块呈现的多行内容：独立的纵向可滚动区域，完整可读。
///
/// - 超出可用高度时放在独立纵向滚动区域内，**不**以「限制行数 + 省略号」截断；
/// - 纵向滚动条外观不常驻（隐藏外观不等于取消滚动能力）；
/// - 悬停时才出现的细滚动条是桌面端「还能滚」的额外发现性提示，不遮挡文字；
/// - 贴边渐隐只在真的还有内容的那一侧出现，无溢出时什么也不给；
/// - 鼠标与键盘都可完整阅读（`SelectableText` + 滚动视图可聚焦、可滚动）。
class ReadOnlyText extends StatefulWidget {
  const ReadOnlyText(
    this.text, {
    super.key,
    this.style,
    this.maxHeight,
    this.selectable = true,
    this.padding,
    this.hint = OverflowHint.edgeFadeOnDemand,
    this.semanticsLabel,
  });

  final String text;
  final TextStyle? style;

  /// `null` → 按内容撑开（在无高度上限的场景下不截断）。
  final double? maxHeight;

  final bool selectable;
  final EdgeInsetsGeometry? padding;
  final OverflowHint hint;
  final String? semanticsLabel;

  @override
  State<ReadOnlyText> createState() => _ReadOnlyTextState();
}

class _ReadOnlyTextState extends State<ReadOnlyText> {
  final ScrollController _controller = ScrollController();

  @override
  void initState() {
    super.initState();
    // 滚动中重建：渐隐提示按当前位置随滚随变（不算溢出，只重绘）。
    _controller.addListener(_onScroll);
  }

  @override
  void didUpdateWidget(ReadOnlyText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text) {
      // 文本变了要重新量高度；位置读取本身是同步的，这里只保证下一帧能反映新尺寸。
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_onScroll);
    _controller.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final AppTextStyles text = AppTheme.text(context);
    final TextStyle style = widget.style ?? text.body;

    final Widget content = widget.selectable
        ? SelectableText(
            widget.text,
            style: style,
            // 文本块完整可读，不截断。
          )
        : Text(widget.text, style: style);

    Widget body = content;
    if (widget.padding != null) {
      body = Padding(padding: widget.padding!, child: body);
    }

    final Widget scroller = Scrollbar(
      controller: _controller,
      thickness: AppSpace.xxs,
      radius: const Radius.circular(AppRadius.chip),
      thumbVisibility: false,
      child: SingleChildScrollView(
        controller: _controller,
        primary: false,
        physics: const ClampingScrollPhysics(),
        child: body,
      ),
    );

    final Widget independent = IndependentScrollRegion(
      controller: _controller,
      child: scroller,
    );
    final Widget sized = widget.maxHeight == null
        ? independent
        : SizedBox(height: widget.maxHeight, child: independent);

    // 溢出状态在 build 当帧同步算出：首帧就正确，不依赖帧回调。
    final ScrollOverflow overflow = scrollOverflowOf(_controller);

    final Widget faded = OverflowEdgeFade(
      axis: Axis.vertical,
      controller: _controller,
      hint: widget.hint,
      child: sized,
    );

    if (widget.semanticsLabel != null) {
      // 显式指定朗读文本时才接管：否则完整正文由内部文本节点提供。
      return Semantics(
        container: true,
        label: widget.semanticsLabel,
        hint: overflow.canForward ? '可上下滚动阅读全文' : null,
        excludeSemantics: true,
        child: faded,
      );
    }

    return Semantics(
      container: true,
      hint: overflow.canForward ? '可上下滚动阅读全文' : null,
      child: faded,
    );
  }
}
