import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'paper_icon.dart';

/// 发现性提示的形态。
///
/// 提示**只在「此刻真的还有内容」的那一侧出现**，到端即撤；不常驻、不遮挡文字，
/// 也不只靠颜色区分（渐隐是形状/明度的变化，可另加图标）。
enum OverflowHint {
  /// 不呈现任何提示（内容未溢出时必须用这个）。
  none,

  /// 贴边渐隐：仅在还有内容的那一侧淡出，到端即撤。
  edgeFadeOnDemand,

  /// 贴边渐隐 + 一个小箭头图标（同时给出形状与位置上的区分）。
  iconOnDemand,
}

/// 从滚动位置读出的溢出状态。
///
/// 同步计算（不做任何 setState / 帧回调），因此调用方在 build 当帧就能拿到真实结果。
typedef ScrollOverflow = ({bool canForward, bool canBackward});

/// 读取某个滚动控制器的溢出状态；没有挂载/没有位置时返回两个 `false`。
///
/// 这是「提示只在真的还有内容时出现」的唯一判定来源。
ScrollOverflow scrollOverflowOf(ScrollController? controller) {
  final ScrollPosition? position = (controller != null && controller.hasClients)
      ? controller.position
      : null;
  if (position == null) {
    return (canForward: false, canBackward: false);
  }
  return (
    canForward: position.pixels < position.maxScrollExtent - 0.5,
    canBackward: position.pixels > position.minScrollExtent + 0.5,
  );
}

/// 内容溢出提示 —— 由「此刻是否真的还有内容」驱动。
///
/// 两种用法，二选一：
/// - **[controller]**：推荐。溢出状态由滚动位置算出，并在**首帧布局完成后**
///   自动再判一次（build 阶段读到的是上一次布局的结果，首帧 `hasClients` 还是 false），
///   之后随滚动实时更新。调用方不需要自己维护 `setState`。
/// - **[canScrollForward] / [canScrollBackward]**：调用方自己判定并传入（兼容用法）。
///
/// 没有溢出时不产生视觉提示，保持相同树形以保留内容滚动状态。
/// 滚到尽头时提示立即撤销（「到端即撤」）。
class OverflowEdgeFade extends StatefulWidget {
  const OverflowEdgeFade({
    super.key,
    required this.child,
    required this.axis,
    this.controller,
    this.canScrollForward = false,
    this.canScrollBackward = false,
    this.hint = OverflowHint.edgeFadeOnDemand,
    this.fadeExtent = 24,
  });

  final Widget child;

  /// 滚动轴：`Axis.horizontal` 用于单行文本，`Axis.vertical` 用于堆叠条目与文本块。
  final Axis axis;

  /// 承载内容的滚动控制器；给出时以它的实时位置为准。
  final ScrollController? controller;

  /// 还能朝末尾方向滚动（还有未显示内容）。未给 [controller] 时使用。
  final bool canScrollForward;

  /// 还能朝起点方向滚动（往回还有内容）。未给 [controller] 时使用。
  final bool canScrollBackward;

  final OverflowHint hint;

  /// 渐隐带的宽度（逻辑像素）。
  final double fadeExtent;

  @override
  State<OverflowEdgeFade> createState() => _OverflowEdgeFadeState();
}

class _OverflowEdgeFadeState extends State<OverflowEdgeFade> {
  @override
  void initState() {
    super.initState();
    widget.controller?.addListener(_onScroll);
    // build 阶段读到的是**上一次**布局的结果：首帧 hasClients 还是 false，
    // 因此布局完成后再判一次，保证首屏就给出正确提示。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void didUpdateWidget(OverflowEdgeFade oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller?.removeListener(_onScroll);
      widget.controller?.addListener(_onScroll);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
    }
  }

  @override
  void dispose() {
    widget.controller?.removeListener(_onScroll);
    super.dispose();
  }

  void _onScroll() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final ScrollOverflow overflow = widget.controller == null
        ? (
            canForward: widget.canScrollForward,
            canBackward: widget.canScrollBackward,
          )
        : scrollOverflowOf(widget.controller);
    final bool showHint =
        widget.hint != OverflowHint.none && overflow.canForward;

    final Color opaque = colors.surface.withValues(alpha: 1);
    final Color clear = colors.surface.withValues(alpha: 0);

    final Widget faded = ShaderMask(
      shaderCallback: (Rect bounds) {
        final double fraction = _fadeFraction(_sideOf(bounds));
        return LinearGradient(
          begin: widget.axis == Axis.horizontal
              ? Alignment.centerLeft
              : Alignment.topCenter,
          end: widget.axis == Axis.horizontal
              ? Alignment.centerRight
              : Alignment.bottomCenter,
          // colors 与 stops 成对给出、长度恒等 —— 长度不等会让绘制期直接抛错。
          colors: <Color>[opaque, clear],
          stops: <double>[1 - fraction, 1],
        ).createShader(bounds);
      },
      // dst 完整保留原画面；不切换包裹层，避免滚动状态被重建。
      blendMode: showHint ? BlendMode.dstIn : BlendMode.dst,
      child: widget.child,
    );

    if (widget.hint != OverflowHint.iconOnDemand) return faded;

    // 形状提示：固定在还有内容的那一侧，与渐隐一起表达「这边还能看」。
    return Stack(
      children: <Widget>[
        faded,
        if (showHint)
          Positioned(
            right: 0,
            top: 0,
            bottom: 0,
            child: IgnorePointer(
              child: Center(
                child: PaperIcon(
                  widget.axis == Axis.horizontal
                      ? PaperGlyph.overflowHorizontal
                      : PaperGlyph.overflowVertical,
                  size: AppSpace.md,
                  color: colors.inkMuted,
                ),
              ),
            ),
          ),
      ],
    );
  }

  double _sideOf(Rect bounds) =>
      widget.axis == Axis.horizontal ? bounds.width : bounds.height;

  /// 渐隐占可用长度的比例。
  ///
  /// 下限保证非零尺寸下也能看见提示；上限 [kMaxEdgeFadeFraction] 保证
  /// `stops` 落在 `[0, 1]` 内，不会产生非法渐变。
  double _fadeFraction(double side) {
    if (side <= 0) return 0.08;
    return (widget.fadeExtent / side).clamp(0.05, kMaxEdgeFadeFraction);
  }
}

/// 单侧渐隐允许的最大比例（保证 stops 不越界）。
const double kMaxEdgeFadeFraction = 0.4;

/// 兼容旧名：等价于 [kMaxEdgeFadeFraction]。
const double kMaxBothSidesFadeFraction = kMaxEdgeFadeFraction;
