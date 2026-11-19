import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../theme/app_theme.dart';
import 'paper_icon.dart';
import 'paper_overflow_text.dart' show kSwipeSlop;

export 'paper_overflow_text.dart' show kSwipeSlop;

/// 手势仲裁 —— 内容查看的横向/纵向分工，由共用交互层唯一定义。
///
/// 页面**不**独立覆写阈值：方向判定一律引用框架触摸滑动阈值 [kSwipeSlop]
/// （= `kTouchSlop`），下拉刷新的触发阈值另由 `PullToRefresh` 定义。
enum DragIntent {
  /// 位移未超过阈值 —— 仍按点击处理。
  tap,

  /// 横向占优 —— 交给条内单行文字查看全名。
  horizontal,

  /// 纵向占优 —— 交给纵向滚动查看全部条目。
  vertical,
}

/// 按本次手势的**主位移方向**仲裁，两个方向不互相替代、不同时生效。
///
/// 用主位移方向（|dx| 与 |dy| 比较）而不是「先超过谁」：嵌套容器里斜向手势
/// 只触发一边，不会一边滚一边把文字拖走。
DragIntent resolveDragIntent(Offset delta, {double slop = kSwipeSlop}) {
  if (delta.dx.abs() < slop && delta.dy.abs() < slop) return DragIntent.tap;
  return delta.dx.abs() > delta.dy.abs()
      ? DragIntent.horizontal
      : DragIntent.vertical;
}

/// 应用级「本次手势已被排序把手独占」标记。
///
/// 把手在按下时占有、抬手/取消时释放；嵌套的滚动视图与下拉刷新据此让位。
/// 用应用级标记而不是逐帧命中测试：命中测试会为每次指针事件重建整棵树的命中路径，
/// 在长列表里代价明显，而把手是否被按住本来就是全局唯一的事实。
class DragHandleClaim extends ChangeNotifier {
  DragHandleClaim._();

  static final DragHandleClaim instance = DragHandleClaim._();

  int _holders = 0;

  /// 此刻是否有把手正在独占手势。
  bool get isClaimed => _holders > 0;

  void claim() {
    _holders += 1;
    if (_holders == 1) notifyListeners();
  }

  void release() {
    if (_holders == 0) return;
    _holders -= 1;
    if (_holders == 0) notifyListeners();
  }

  /// 仅供测试：把标记强制复位，避免用例之间互相污染。
  @visibleForTesting
  void resetForTesting() {
    _holders = 0;
  }
}

/// 「本组件独占本次手势」的作用域。
///
/// 名单编辑区的排序把手用它声明：从把手发起的拖动连**点击**都不产生
/// （不触发任务详情跳转），只由重排逻辑接收。嵌套的下拉刷新据此让位。
class DragHandleGate extends InheritedWidget {
  const DragHandleGate({
    super.key,
    required this.claimed,
    required super.child,
  });

  /// 当前是否有把手正在独占手势。
  final bool claimed;

  /// 读取最近的把手状态；不在把手作用域内时为 `false`。
  static bool isClaimed(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<DragHandleGate>()?.claimed ??
      false;

  @override
  bool updateShouldNotify(DragHandleGate oldWidget) =>
      oldWidget.claimed != claimed;
}

/// 命中路径上是否存在**活的**滚动视图。
///
/// 接受 [HitTestResult.path] 的迭代器形态，避免调用方为了类型再复制一份列表。
bool hasLiveScrollableInPath(Iterable<HitTestEntry<HitTestTarget>> path) {
  for (final HitTestEntry<HitTestTarget> entry in path) {
    final Object target = entry.target;
    if (target is RenderViewportBase && target.offset.hasPixels) return true;
  }
  return false;
}

/// 页面内**独立消费纵向拖动**的内容区边界。
///
/// 页面主内容仍然负责「起点继续下拉 → 刷新」；但落在本区域内的手势应完全
/// 由区域自己的滚动视图处理，即使它当前就在起点也不让整页下移或触发刷新。
/// 典型用法是日志引用 Tag 云、格内任务堆叠等**固定高度、可独立滑动**的区块。
///
/// 只标记「确实有滚动余量」的区域：区域内的内容不足一屏时，下拉仍按空白/短页
/// 处理，可以由 [PullToRefresh] 接收。判断由
/// [hasIndependentScrollWithExtentInPath] 根据真实命中路径与滚动位置完成，
/// 不靠全局 [NeverScrollableScrollPhysics] 或抢先注册 pointer 识别器。
class IndependentScrollRegion extends SingleChildRenderObjectWidget {
  const IndependentScrollRegion({
    super.key,
    required super.child,
    this.controller,
  });

  /// 非 sliver 滚动视图（如长文本与输入框）可直接提供滚动位置。
  final ScrollController? controller;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderIndependentScrollRegion(controller);

  @override
  void updateRenderObject(
    BuildContext context,
    covariant RenderObject renderObject,
  ) {
    (renderObject as _RenderIndependentScrollRegion).controller = controller;
  }
}

class _RenderIndependentScrollRegion extends RenderProxyBox {
  _RenderIndependentScrollRegion(this.controller);

  ScrollController? controller;
  // 命中自己只是为了把边界写进 HitTestResult 供刷新仲裁读取；
  // 不参与手势竞技场，不吞点击，也不改变子树的布局与滚动。
  @override
  bool hitTestSelf(Offset position) => true;
}

/// 命中路径上是否有「带可滚动余量的独立滚动区域」。
///
/// 命中路径由深到浅排列：区域内的滚动视图一定先于区域边界出现，外层页面
/// 滚动视图则在其后。因此只累计区域边界**之前**的纵向滚动余量，避免把外层
/// 页面的滚动范围误算成区域内可滚动，导致短内容区域永远无法下拉刷新。
bool hasIndependentScrollWithExtentInPath(
  Iterable<HitTestEntry<HitTestTarget>> path,
) {
  bool hasVerticalScrollExtent = false;
  for (final HitTestEntry<HitTestTarget> entry in path) {
    final Object target = entry.target;
    if (target is _RenderIndependentScrollRegion) {
      if (target.controller?.hasClients ?? false) {
        for (final ScrollPosition position in target.controller!.positions) {
          if (position.hasContentDimensions &&
              position.axis == Axis.vertical &&
              position.physics.shouldAcceptUserOffset(position) &&
              position.maxScrollExtent > position.minScrollExtent + 0.5) {
            return true;
          }
        }
      }
      return hasVerticalScrollExtent;
    }
    if (target is! RenderViewportBase) continue;
    final ViewportOffset offset = target.offset;
    if (offset is! ScrollPosition ||
        !offset.hasPixels ||
        !offset.hasContentDimensions ||
        offset.axis != Axis.vertical) {
      continue;
    }
    if (offset.maxScrollExtent > offset.minScrollExtent + 0.5) {
      hasVerticalScrollExtent = true;
    }
  }
  return false;
}

/// 命中路径上是否有滚动视图**仍能朝自己的纵向起点滚动**。
///
/// 判据只有一条：该滚动视图自身还能向起点方向移动（`pixels > minScrollExtent`）。
/// **不能**把触点位置算进去 —— 那样「列表已在起点、但手指按在起点下方」
/// 也会被当成「内层还能滚」，于是下拉刷新永远让位、完全不触发。
///
/// 横向轴（单行文本的条内查看）的余量不拦纵向下拉，否则「文字还能往左拖」
/// 会让整页失去刷新能力。
bool hasScrollableThatCanMoveTowardOrigin(
  Iterable<HitTestEntry<HitTestTarget>> path,
  Offset position,
) {
  for (final HitTestEntry<HitTestTarget> entry in path) {
    final Object target = entry.target;
    if (target is! RenderViewportBase) continue;
    final ViewportOffset offset = target.offset;
    if (offset is! ScrollPosition ||
        !offset.hasPixels ||
        !offset.hasContentDimensions) {
      continue;
    }
    final ScrollPosition p = offset;
    if (p.axis != Axis.vertical) continue;
    if (p.axisDirection == AxisDirection.up) {
      // 反向轴（内容从下往上）：起点在 maxScrollExtent 一侧。
      if (p.pixels < p.maxScrollExtent - 0.5) return true;
    } else {
      if (p.pixels > p.minScrollExtent + 0.5) return true;
    }
  }
  return false;
}

/// 排序把手 —— 三横线图标 + 明确无障碍名称。
///
/// - 命中范围独立于装饰轮廓（[hitSize]）；
/// - 悬停、按压、焦点与禁用状态可辨识；
/// - 提供「拖动排序」说明，可通过悬停、聚焦或长按发现，不常驻显示中文按钮文字；
/// - 从把手开始的拖动**独占**本次手势：不触发下拉刷新、文字拖动或标题跳转。
class ReorderHandle extends StatefulWidget {
  const ReorderHandle({
    super.key,
    required this.index,
    this.enabled = true,
    this.semanticLabel = '拖动排序',
    this.onClaimChanged,
    this.focusNode,
    this.iconSize = AppIconSize.action,
    this.hitSize = 44,
    this.color,
  });

  /// 所在行的位置，供重排回调识别。
  final int index;

  final bool enabled;

  /// 准确的无障碍名称。
  final String semanticLabel;

  /// 独占状态变化（供外层把横向/纵向手势让位给重排）。
  final ValueChanged<bool>? onClaimChanged;

  final FocusNode? focusNode;

  final double iconSize;
  final double hitSize;

  /// 所在行有实际着色背景时的可读图标色；为空时沿用主题主文字色。
  final Color? color;

  @override
  State<ReorderHandle> createState() => ReorderHandleState();
}

class ReorderHandleState extends State<ReorderHandle> {
  bool _claimed = false;
  bool _hovered = false;
  bool _pressed = false;
  bool _focused = false;

  /// 该把手此刻是否独占手势。
  bool get claimed => _claimed;

  void _claim(bool value) {
    if (_claimed == value) return;
    // 指针回调可能在组件已卸载后才被派发（手势中途被移出树），
    // 因此 setState 前必须确认仍然挂载；独占标记本身照常维护。
    if (mounted) {
      setState(() => _claimed = value);
    } else {
      _claimed = value;
    }
    if (value) {
      DragHandleClaim.instance.claim();
    } else {
      DragHandleClaim.instance.release();
    }
    widget.onClaimChanged?.call(value);
  }

  @override
  void dispose() {
    // 组件在手势中途被移除时也要释放独占，避免刷新被永久挡住。
    // 直接释放（不走 setState 路径）：dispose 后 State 已不可重建。
    if (_claimed) {
      _claimed = false;
      DragHandleClaim.instance.release();
      widget.onClaimChanged?.call(false);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final Color idle = widget.enabled
        ? widget.color ?? colors.ink
        : colors.inkMuted.withValues(alpha: 0.4);
    final Color background = !widget.enabled
        ? Colors.transparent
        : _pressed
        ? colors.coralAccent.withValues(alpha: 0.30)
        : _hovered
        ? colors.butter.withValues(alpha: 0.45)
        : Colors.transparent;

    // 长按即进入独占拖动：真正的重排由外层列表（ReorderableListView 一类）承担。
    return DragHandleGate(
      claimed: _claimed,
      child: Semantics(
        label: widget.semanticLabel,
        hint: '按住后上下拖动调整顺序',
        enabled: widget.enabled,
        child: MouseRegion(
          cursor: widget.enabled
              ? SystemMouseCursors.grab
              : SystemMouseCursors.forbidden,
          // 指针回调可能在组件已卸载后才被派发（例如手势中途把手被移出树），
          // 因此每个 setState 前都要确认仍然挂载，否则会抛「setState called after dispose」。
          onEnter: (_) {
            if (mounted) setState(() => _hovered = true);
          },
          onExit: (_) {
            if (mounted) setState(() => _hovered = false);
          },
          child: Listener(
            onPointerDown: (_) {
              if (!widget.enabled) return;
              if (mounted) setState(() => _pressed = true);
              _claim(true);
            },
            onPointerUp: (_) {
              // 先释放独占：即使组件已卸载，也不能把刷新永久挡住。
              _claim(false);
              if (!widget.enabled) return;
              if (mounted) setState(() => _pressed = false);
            },
            onPointerCancel: (_) {
              _claim(false);
              if (!widget.enabled) return;
              if (mounted) setState(() => _pressed = false);
            },
            child: FocusableActionDetector(
              enabled: widget.enabled,
              focusNode: widget.focusNode,
              onShowFocusHighlight: (bool value) {
                if (_focused != value && mounted) {
                  setState(() => _focused = value);
                }
              },
              child: Container(
                width: widget.hitSize,
                height: widget.hitSize,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: background,
                  borderRadius: BorderRadius.circular(AppRadius.field),
                  border: _focused && widget.enabled
                      ? Border.all(color: colors.focus, width: AppStroke.strong)
                      : null,
                ),
                child: PaperIcon(
                  PaperGlyph.dragHandle,
                  size: widget.iconSize,
                  color: idle,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
