import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'gesture_arbitration.dart';
import 'paper_hint.dart';

/// 容器内**纵向堆叠**的条目超出可用高度时，按住上下拖动查看全部条目。
///
/// - 不以「只呈现前几条 + 一句计数」作为唯一手段（那让后面几条永远看不到）；
/// - 「还能拖」的提示按该容器**此刻是否真的还有内容**按需出现，到端即撤；
/// - 没有溢出的容器不强制可滑动、不出现同款提示；
/// - 纵向滚动条外观不常驻，滚动能力仍可用；
/// - 月视图日期格不适用本条（按 `frontend--field-calendar` 用「最多 3 行 + 省略号」）。
class OverflowStack extends StatefulWidget {
  const OverflowStack({
    super.key,
    required this.children,
    this.maxHeight,
    this.spacing = AppSpace.xs,
    this.hint = OverflowHint.edgeFadeOnDemand,
    this.padding,
    this.controller,
    this.dragEnabled = true,
    this.semanticLabel,
  });

  final List<Widget> children;

  /// `null` → 按内容撑开（由外层给高度上限时才会出现溢出）。
  final double? maxHeight;

  final double spacing;
  final OverflowHint hint;
  final EdgeInsetsGeometry? padding;
  final ScrollController? controller;

  /// 触摸按住上下拖动即可查看；设为 `false` 时只保留滚轮/键盘等非触摸方式。
  final bool dragEnabled;

  final String? semanticLabel;

  @override
  State<OverflowStack> createState() => _OverflowStackState();
}

class _OverflowStackState extends State<OverflowStack> {
  ScrollController? _owned;

  ScrollController get _controller =>
      widget.controller ?? (_owned ??= ScrollController());

  @override
  void initState() {
    super.initState();
    // 滚动中重建：提示按当前位置随滚随变。
    _controller.addListener(_onScroll);
  }

  @override
  void didUpdateWidget(OverflowStack oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      _controller.removeListener(_onScroll);
      _owned?.dispose();
      _owned = null;
      _controller.addListener(_onScroll);
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_onScroll);
    _owned?.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final Widget column = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (int i = 0; i < widget.children.length; i++) ...<Widget>[
          if (i > 0) SizedBox(height: widget.spacing),
          widget.children[i],
        ],
      ],
    );

    final Widget body = widget.padding == null
        ? column
        : Padding(padding: widget.padding!, child: column);

    // 使用标准 sliver viewport，使刷新仲裁能识别本列表的真实滚动位置。
    // SingleChildScrollView 的私有 viewport 不继承 RenderViewportBase，
    // 旧实现会把列表中段的下拉误判成整页刷新，连其他栏目也一起下移。
    final Widget scroller = CustomScrollView(
      controller: _controller,
      primary: false,
      shrinkWrap: true,
      physics: widget.dragEnabled
          ? const ClampingScrollPhysics()
          : const NeverScrollableScrollPhysics(),
      slivers: <Widget>[SliverToBoxAdapter(child: body)],
    );

    // 有滚动余量的格内堆叠是独立滚动区：在顶部、中段、末尾拖动都只滚本条，
    // 不把整页一起下移。内容不足一屏时标记不生效，仍可从空白处下拉刷新。
    final Widget interactive = widget.dragEnabled
        ? IndependentScrollRegion(child: scroller)
        : scroller;

    final Widget sized = widget.maxHeight == null
        ? interactive
        : SizedBox(height: widget.maxHeight, child: interactive);

    // 溢出状态在 build 当帧同步算出：首帧就正确，不依赖帧回调。
    final ScrollOverflow overflow = scrollOverflowOf(_controller);

    final Widget faded = OverflowEdgeFade(
      axis: Axis.vertical,
      controller: _controller,
      hint: widget.hint,
      child: sized,
    );

    return Semantics(
      container: true,
      label: widget.semanticLabel,
      hint: overflow.canForward ? '按住可上下拖动查看全部条目' : null,
      child: faded,
    );
  }
}
