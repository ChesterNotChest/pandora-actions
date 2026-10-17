import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../theme/app_theme.dart';
import 'gesture_arbitration.dart';
import 'paper_icon.dart';
import 'refresh_control.dart';

/// 下拉刷新的共用触发阈值（逻辑像素）。
///
/// 触发阈值与反馈形态由本组件**唯一**定义：各页面只接入数据读取，
/// 不分别定义阈值、不叠加第二个刷新容器。
const double kPullToRefreshThreshold = 72;

/// 统一下拉刷新容器。
///
/// 手势边界（`frontend--design-language`）：
/// - 只接收「页面主内容已在纵向起点之后的继续下拉」；
/// - 手势起始时若命中内层内容且该内层仍能向纵向起点滚动，本次手势**只由内层消费**，
///   滚到起点后也不在同一次手势中改为刷新；
/// - 主内容与命中的内层均已在起点时，新的下拉手势由本组件接收
///   （触点位于卡片内同样有效，不要求只能在空白处下拉）；
/// - 未达阈值释放 → 撤回提示且**不发请求**；
/// - 内容不足一屏 / 空结果 / 首取失败同样可触发（空内容也能接收手势）；
/// - 排序把手用 [DragHandleGate] 声明独占时，本组件让位。
///
/// 刷新失败保留已有内容与本地编辑；无论成功、失败、超时或页面离开，
/// 反馈都会结束或作废，不留下常驻加载态。
class PullToRefresh extends StatefulWidget {
  const PullToRefresh({
    super.key,
    required this.child,
    this.onRefresh,
    this.controller,
    this.triggerOffset = kPullToRefreshThreshold,
    this.isVisible = true,
    this.enabled = true,
    this.indicatorBuilder,
    this.semanticsLabel = '下拉刷新',
    this.onStateChanged,
  });

  final Widget child;

  /// 真实刷新动作；同一轮的多数据源可在这里分别读取。
  final Future<void> Function()? onRefresh;

  final RefreshController? controller;

  /// 共用触发阈值；页面不覆写。
  final double triggerOffset;

  /// 页面不可见时不请求、不呈现加载态。
  final bool isVisible;

  final bool enabled;

  final Widget Function(BuildContext context, RefreshState state)?
  indicatorBuilder;

  final String semanticsLabel;

  final ValueChanged<RefreshState>? onStateChanged;

  /// 共用触发阈值。
  static double get threshold => kPullToRefreshThreshold;

  @override
  State<PullToRefresh> createState() => _PullToRefreshState();
}

class _PullToRefreshState extends State<PullToRefresh>
    with SingleTickerProviderStateMixin
    implements RefreshHost {
  late final AnimationController _flight;
  double _offset = 0;
  bool _armed = false;
  bool _refreshing = false;
  Object? _lastError;

  /// 本次手势已触发过刷新 —— 保证一次手势只触发一次。
  bool _triggeredThisGesture = false;
  int? _pointer;
  Offset? _pointerOrigin;
  bool _deferGesture = false;
  bool _pulling = false;
  int _generation = 0;

  bool get _active =>
      widget.onRefresh != null && widget.enabled && widget.isVisible;

  @override
  bool get isRefreshing => _refreshing;

  double get dragOffset => _offset;

  bool get armed => _armed;

  @override
  RefreshState get state => RefreshState(
    dragOffset: _offset,
    armed: _armed,
    isRefreshing: _refreshing,
    lastError: _lastError,
  );

  @override
  void initState() {
    super.initState();
    _flight = AnimationController.unbounded(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    )..addListener(_onFlightTick);
    widget.controller?.attach(this);
  }

  @override
  void didUpdateWidget(PullToRefresh oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller?.detach(this);
      widget.controller?.attach(this);
    }
    if (!_active) {
      _generation++;
      _pointer = null;
      _pointerOrigin = null;
      _pulling = false;
      _refreshing = false;
      _armed = false;
      _offset = 0;
      _flight.stop();
    }
  }

  @override
  void dispose() {
    widget.controller?.detach(this);
    _flight.removeListener(_onFlightTick);
    _flight.dispose();
    super.dispose();
  }

  void _onFlightTick() {
    if (!mounted) return;
    setState(() => _offset = _flight.value);
    _emit();
  }

  void _emit() => widget.onStateChanged?.call(state);

  /// 更新拉动位移与「已达阈值」标记 —— 反馈文案随 armed 变化。
  void _setOffset(double value) {
    if (_offset == value && _armed == (value >= widget.triggerOffset)) return;
    setState(() {
      _offset = value;
      _armed = value >= widget.triggerOffset;
    });
    _emit();
  }

  void _animateTo(double target) {
    // 卸载后不再驱动动画（回调可能在页面离开之后才落地）。
    if (!mounted) return;
    // 从当前位置续接到目标值（框架内部按当前值起算）。
    _flight.value = _offset;
    _flight.animateTo(
      target,
      duration: Duration(milliseconds: (80 + (_offset - target).abs()).round()),
      curve: Curves.easeOut,
    );
  }

  Future<void> _doRefresh() async {
    final Future<void> Function()? action = widget.onRefresh;
    if (action == null) return;

    final int generation = ++_generation;
    setState(() {
      _refreshing = true;
      _lastError = null;
      _armed = false;
      _offset = widget.triggerOffset * 0.8;
    });
    _emit();

    try {
      await action();
    } catch (e) {
      // 失败：保留已有内容与本地编辑，给出可识别的失败并可再次尝试。
      if (generation == _generation) _lastError = e;
    } finally {
      if (mounted && generation == _generation) {
        setState(() => _refreshing = false);
        _emit();
        _animateTo(0);
      }
    }
  }

  /// 只观察原始指针，不加入内层滚动与点击的手势竞技场。
  /// 起点条件在按下时固定，同次手势从中途滚回顶部也不触发刷新。
  void _onPointerDown(PointerDownEvent event) {
    if (_pointer != null) {
      // A second touch cancels refresh observation, leaving pinch/selection alone.
      _deferGesture = true;
      _setOffset(0);
      return;
    }
    if (!_active ||
        _refreshing ||
        event.kind == PointerDeviceKind.mouse ||
        event.buttons != kPrimaryButton) {
      return;
    }
    final HitTestResult result = HitTestResult();
    GestureBinding.instance.hitTestInView(result, event.position, event.viewId);
    _pointer = event.pointer;
    _pointerOrigin = event.position;
    _triggeredThisGesture = false;
    _pulling = false;
    _deferGesture =
        DragHandleClaim.instance.isClaimed ||
        hasScrollableThatCanMoveTowardOrigin(result.path, event.position);
    _flight.stop();
  }

  void _onPointerMove(PointerMoveEvent event) {
    if (event.pointer != _pointer || _pointerOrigin == null) return;
    if (!_active || _refreshing || DragHandleClaim.instance.isClaimed) {
      _deferGesture = true;
      _setOffset(0);
      return;
    }
    if (_deferGesture) return;
    final Offset delta = event.position - _pointerOrigin!;
    if (!_pulling) {
      final DragIntent intent = resolveDragIntent(delta);
      if (intent == DragIntent.tap) return;
      if (intent != DragIntent.vertical || delta.dy <= 0) {
        _deferGesture = true;
        return;
      }
      _pulling = true;
    }
    _setOffset(delta.dy.clamp(0.0, 320.0));
  }

  void _onPointerUp(PointerUpEvent event) {
    if (event.pointer != _pointer) return;
    final bool release =
        _pulling &&
        !_deferGesture &&
        _active &&
        !DragHandleClaim.instance.isClaimed;
    _pointer = null;
    _pointerOrigin = null;
    _pulling = false;
    if (release) {
      _finishPull();
    } else if (!_refreshing) {
      _setOffset(0);
    }
  }

  void _onPointerCancel(PointerCancelEvent event) {
    if (event.pointer != _pointer) return;
    _pointer = null;
    _pointerOrigin = null;
    _pulling = false;
    _deferGesture = true;
    if (!_refreshing) {
      _armed = false;
      _animateTo(0);
    }
  }

  /// 松手：达到阈值就刷新，否则撤回提示（不发起请求）。
  void _finishPull() {
    if (!_armed || _triggeredThisGesture) {
      // 未达到触发阈值：不发起刷新请求，反馈回到未触发状态。
      if (mounted) setState(() => _armed = false);
      _emit();
      _animateTo(0);
      return;
    }
    _triggeredThisGesture = true;
    unawaited(triggerRefresh());
  }

  /// 触发一次刷新。与下拉手势、页面切回及数据区重试复用同一协调。
  @override
  Future<void> triggerRefresh() async {
    if (_refreshing) return;
    final Future<void> Function()? action = widget.onRefresh;
    if (action == null || !widget.isVisible || !widget.enabled) {
      if (mounted) {
        setState(() => _armed = false);
        _emit();
        _animateTo(0);
      }
      return;
    }
    await _doRefresh();
  }

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);

    final Widget indicator =
        widget.indicatorBuilder?.call(context, state) ??
        DefaultRefreshIndicator(state: state);

    final double reveal = (_offset / widget.triggerOffset).clamp(0.0, 1.0);

    final Widget stack = Stack(
      children: <Widget>[
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: ClipRect(
            child: Align(
              alignment: Alignment.bottomCenter,
              heightFactor: reveal <= 0 ? 0 : reveal,
              child: Offstage(offstage: _offset <= 0, child: indicator),
            ),
          ),
        ),
        _DraggableContent(offset: _offset, child: widget.child),
      ],
    );

    // Listener observes raw pointers without entering the gesture arena.
    // Keep this tree stable across refresh and visibility changes so drafts,
    // scroll positions and child recognizers retain their State.
    final Widget observable = Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: _onPointerDown,
      onPointerMove: _onPointerMove,
      onPointerUp: _onPointerUp,
      onPointerCancel: _onPointerCancel,
      child: stack,
    );

    // 等价于下拉刷新的可访问操作。框架未提供 refresh 语义动作，
    // 故用自定义语义动作（读屏在本地上下文菜单里可发现并触发）。
    final Map<CustomSemanticsAction, VoidCallback> customActions =
        widget.onRefresh == null
        ? const <CustomSemanticsAction, VoidCallback>{}
        : <CustomSemanticsAction, VoidCallback>{
            refreshSemanticsAction: () => unawaited(triggerRefresh()),
          };

    return Semantics(
      container: true,
      label: widget.semanticsLabel,
      hint: '在内容起点继续下拉并释放可刷新',
      customSemanticsActions: customActions,
      child: ColoredBox(color: colors.paper, child: observable),
    );
  }
}

/// 刷新语义动作的稳定身份：同一标签的 [CustomSemanticsAction] 相等，
/// 因此可以在重建之间复用同一动作而不产生重复条目。
const CustomSemanticsAction refreshSemanticsAction = CustomSemanticsAction(
  label: '刷新本页数据',
);

/// 主内容随拉动位移下移；松手后回到原位，不改动内容自身布局。
class _DraggableContent extends StatelessWidget {
  const _DraggableContent({required this.offset, required this.child});

  final double offset;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Transform.translate(offset: Offset(0, offset), child: child);
  }
}

/// 统一刷新反馈，包含动作说明、进行中状态与等价读屏提示。
class DefaultRefreshIndicator extends StatefulWidget {
  const DefaultRefreshIndicator({super.key, required this.state});

  final RefreshState state;

  @override
  State<DefaultRefreshIndicator> createState() =>
      _DefaultRefreshIndicatorState();
}

class _DefaultRefreshIndicatorState extends State<DefaultRefreshIndicator> {
  bool? _announcedArmed;
  bool _announcedRefreshing = false;

  String _labelFor(RefreshState state) {
    if (state.isRefreshing) return '正在刷新';
    return state.armed ? '松开即可刷新' : '下拉可刷新';
  }

  /// 状态变化时给出读屏提示；无辅助技术时不产生副作用。
  void _announceIfNeeded(RefreshState state) {
    final String next = _labelFor(state);
    if (state.isRefreshing) {
      if (_announcedRefreshing) return;
      _announcedRefreshing = true;
      _announcedArmed = state.armed;
      _announce(next);
      return;
    }
    if (_announcedRefreshing) {
      // 刷新结束：回到拉动语义，下次跨阈值重新提示。
      _announcedRefreshing = false;
      _announcedArmed = null;
      return;
    }
    if (_announcedArmed == state.armed) return;
    _announcedArmed = state.armed;
    _announce(next);
  }

  void _announce(String message) {
    // 用未废弃的多窗口安全版本，并显式指定所属视图。
    unawaited(
      SemanticsService.sendAnnouncement(
        View.of(context),
        message,
        Directionality.of(context),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    final RefreshState state = widget.state;
    _announceIfNeeded(state);

    return Semantics(
      liveRegion: state.isRefreshing,
      label: _labelFor(state),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            if (state.isRefreshing)
              const SizedBox(
                width: AppSpace.md,
                height: AppSpace.md,
                child: CircularProgressIndicator(strokeWidth: AppStroke.strong),
              )
            else
              PaperIcon(
                state.armed
                    ? PaperGlyph.overflowVertical
                    : PaperGlyph.refreshHint,
                size: AppSpace.md,
                color: colors.inkMuted,
              ),
            const SizedBox(width: AppSpace.iconText),
            Flexible(child: Text(_labelFor(state), style: text.dense)),
          ],
        ),
      ),
    );
  }
}

/// 把刷新句柄交给子树（数据区「重试」与辅助技术操作复用同一协调）。
class RefreshScope extends InheritedWidget {
  const RefreshScope({
    super.key,
    required this.controller,
    required super.child,
  });

  final RefreshController controller;

  static RefreshController? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<RefreshScope>()?.controller;

  @override
  bool updateShouldNotify(RefreshScope oldWidget) =>
      oldWidget.controller != controller;
}
