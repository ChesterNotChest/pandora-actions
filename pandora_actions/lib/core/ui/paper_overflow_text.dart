import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'paper_hint.dart';

/// 框架触摸滑动阈值 `kTouchSlop` 的显示名 —— 方向仲裁与「轻点仍算点击」共用它。
const double kSwipeSlop = kTouchSlop;

/// 自动滚动的运行状态，供测试断言「按住暂停、抬手恢复」。
enum AutoScrollPhase { idle, scrolling, pausedByUser, noOverflow }

/// 放不下的**单行**文本：自动滚动 + 手指按住左右拖动查看。
///
/// - 宽度未超出时不滚动、不出现任何「还能拖」的提示；
/// - 超出时保持单行，自动滚动到末尾，停顿后回卷；
/// - 手指按住 → 自动滚动暂停并由该次手动拖动接管，抬手后恢复；
/// - 两种方式都只移动文本自身：**不改变容器尺寸与该条目的宽度、位置**
///   （日历任务条据此保证不移动任务条、不改覆盖日期）；
/// - 横向拖动与点击按 [kSwipeSlop] 区分，未超过阈值的接触仍按点击处理。
class OverflowText extends StatefulWidget {
  const OverflowText(
    this.text, {
    super.key,
    this.style,
    this.textAlign = TextAlign.start,
    this.maxLines = 1,
    this.autoScroll = true,
    this.autoScrollVelocity = 22,
    this.autoScrollPause = const Duration(milliseconds: 900),
    this.autoScrollEndPause = const Duration(milliseconds: 1200),
    this.manualDragEnabled = true,
    this.showEdgeHint = true,
    this.semanticsLabel,
    this.onTap,
  });

  final String text;
  final TextStyle? style;
  final TextAlign textAlign;

  /// 单行呈现 —— 折行会撑高容器、破坏等大定高瓦片，故不作为手段。
  final int maxLines;

  /// 仅在真的还有看不见内容时滚动。
  final bool autoScroll;

  /// 自动滚动速度（逻辑像素/秒）。
  final double autoScrollVelocity;

  /// 每轮起点停顿。
  final Duration autoScrollPause;

  /// 滚到末尾后的停顿，然后回卷。
  final Duration autoScrollEndPause;

  final bool manualDragEnabled;
  final bool showEdgeHint;

  /// 覆盖默认的朗读文本（默认直接朗读全文，末尾不会被永久遮住）。
  final String? semanticsLabel;

  /// 未构成拖动（位移未超过阈值）时按点击处理。
  final VoidCallback? onTap;

  @override
  State<OverflowText> createState() => OverflowTextState();
}

class OverflowTextState extends State<OverflowText> {
  static const Duration _frame = Duration(milliseconds: 32);

  final ScrollController _controller = ScrollController();
  Timer? _timer;
  AutoScrollPhase _phase = AutoScrollPhase.idle;
  bool _userOwning = false;
  bool _draggingByPointer = false;
  bool _autoscrollSuspended = false;

  /// 末尾停顿的结束时刻（调度器帧时间戳）；非空表示正在末尾停顿。

  /// 测试与页面可读的当前自动滚动状态。
  AutoScrollPhase get phase => _phase;

  /// 当前是否真的还有看不见的内容（同步读位置，build 当帧即为真）。
  bool get hasOverflow => scrollOverflowOf(_controller).canForward;

  /// 承载单行文本的滚动控制器（便于页面与测试观察/驱动文本自身位置）。
  ScrollController get scrollController => _controller;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onScrollChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) => _restart());
  }

  @override
  void didUpdateWidget(OverflowText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text ||
        oldWidget.autoScroll != widget.autoScroll ||
        oldWidget.autoScrollVelocity != widget.autoScrollVelocity) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _restart());
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.removeListener(_onScrollChanged);
    _controller.dispose();
    super.dispose();
  }

  /// 滚动位置变化：只做重绘，**不重置自动滚动的节奏**。
  void _onScrollChanged() {
    if (!mounted) return;
    setState(() {});
  }

  bool get _hasClients => _controller.hasClients;

  void _restart() {
    _timer?.cancel();
    _timer = null;
    if (!mounted || !_hasClients) {
      if (_phase != AutoScrollPhase.idle) {
        setState(() => _phase = AutoScrollPhase.idle);
      }
      return;
    }

    final bool overflow =
        _controller.position.maxScrollExtent >
        _controller.position.minScrollExtent + 0.5;

    if (!overflow) {
      setState(() => _phase = AutoScrollPhase.noOverflow);
      return;
    }

    // 有内容但被按住 / 被停用 → 不自动滚动。
    if (!widget.autoScroll || _userOwning) {
      setState(() {
        _phase = _userOwning
            ? AutoScrollPhase.pausedByUser
            : AutoScrollPhase.idle;
      });
      return;
    }

    setState(() => _phase = AutoScrollPhase.scrolling);
    // 只有「停在起点」才需要起步停顿；已经在途中就立刻继续推进，
    // 否则每次尺寸通知都会把节奏重置回起点停顿（表现为爬得极慢）。
    _scheduleNext(_pauseBeforeStart());
  }

  /// 排下一次推进。
  ///
  /// 用 **一次性回调 + 显式重排**，而不是周期性 Timer：
  /// 周期性 Timer 在 widget 测试的 FakeAsync 里一直有待触发的 tick，
  /// `pumpAndSettle` 会永远等不到「没有待处理帧」而超时。
  void _scheduleNext(Duration delay) {
    _timer = Timer(delay, _tick);
  }

  Duration _pauseBeforeStart() {
    if (!_hasClients) return widget.autoScrollPause;
    final ScrollPosition p = _controller.position;
    if (p.pixels <= p.minScrollExtent + 0.5) return widget.autoScrollPause;
    return Duration.zero;
  }

  void _tick() {
    if (!mounted || !_hasClients || _userOwning || !widget.autoScroll) return;
    final ScrollPosition p = _controller.position;

    // 末尾停顿中：到点才回卷，否则继续等。
    // 用调度器的帧时间戳（测试的 FakeAsync 也会推进它），而不是 DateTime.now()：
    // 后者的真实时钟在 widget 测试里几乎不动，会导致停顿判定失真。
    if (p.pixels >= p.maxScrollExtent - 0.5) {
      _controller.jumpTo(p.maxScrollExtent);
      _scheduleRewind();
      return;
    }

    if (_autoscrollSuspended) {
      // 手动拖动期间不推进，但保持「进行中」状态（尚未抬手）。
      _scheduleNext(_frame);
      return;
    }

    final double step =
        widget.autoScrollVelocity * (_frame.inMilliseconds / 1000);
    final double next = (p.pixels + step).clamp(
      p.minScrollExtent,
      p.maxScrollExtent,
    );
    _controller.jumpTo(next);
    setState(() {});
    _scheduleNext(_frame);
  }

  void _scheduleRewind() {
    _timer = Timer(widget.autoScrollEndPause, () {
      if (!mounted || !_hasClients || _userOwning || !widget.autoScroll) return;
      _controller.jumpTo(_controller.position.minScrollExtent);
      setState(() => _phase = AutoScrollPhase.scrolling);
      _scheduleNext(widget.autoScrollPause);
    });
  }

  void _onPointerDown() {
    if (!widget.manualDragEnabled) return;
    setState(() {
      _userOwning = true;
      _autoscrollSuspended = true;
      _phase = AutoScrollPhase.pausedByUser;
    });
    _timer?.cancel();
    _timer = null;
  }

  /// 抬手 / 指针被系统取消：结束手动接管并恢复自动滚动。
  ///
  /// 注意：文本**自己**的横向滚动不会走到这里 —— 吸附式拖动不会取消指针。
  /// 之前用额外的 VerticalDragGestureRecognizer 来判断「是否在拖动」，
  /// 它在与横向滚动视图竞争竞技场时会输并触发 onCancel，
  /// 导致按住期间被误判成抬手、自动滚动提前恢复。现改由滚动通知判断。
  void _onPointerUp() {
    if (!_userOwning) return;
    setState(() {
      _userOwning = false;
      _autoscrollSuspended = false;
    });
    // 抬手后恢复自动滚动。
    _restart();
  }

  /// 文本自身被手动拖动（横向滚动开始/结束）。
  void _onScrollNotification(ScrollNotification notification) {
    if (notification is ScrollStartNotification &&
        notification.dragDetails != null) {
      _draggingByPointer = true;
    } else if (notification is ScrollEndNotification) {
      _draggingByPointer = false;
    }
  }

  void _handleTap() {
    final VoidCallback? onTap = widget.onTap;
    if (onTap == null) return;
    // 位移超过阈值的接触已由滚动视图接管，不再当作点击。
    if (_draggingByPointer) return;
    onTap();
  }

  @override
  Widget build(BuildContext context) {
    final AppTextStyles text = AppTheme.text(context);
    final TextStyle style = widget.style ?? text.body;

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        // 单行文本必须在**无界宽度**下量自己的固有宽度，否则
        // `softWrap: false` 会退化成「收缩到可用宽度」，文字永远不溢出、
        // 横向滚动范围恒为 0（自动滚动与手动拖动都会失效）。
        // 因此这里刻意不给 Text 加宽度约束，由外层滚动视图提供无界宽度。
        final Widget content = Text(
          widget.text,
          style: style,
          textAlign: widget.textAlign,
          maxLines: widget.maxLines,
          softWrap: false,
          overflow: TextOverflow.visible,
        );

        final Widget scroller = Listener(
          onPointerDown: (_) => _onPointerDown(),
          onPointerUp: (_) => _onPointerUp(),
          onPointerCancel: (_) => _onPointerUp(),
          child: NotificationListener<ScrollNotification>(
            onNotification: (ScrollNotification notification) {
              _onScrollNotification(notification);
              return false;
            },
            child: ScrollConfiguration(
              // 单行文本只做横向查看，鼠标拖动留给选择与页面纵向滚动。
              behavior: const _OverflowScrollBehavior(),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                controller: _controller,
                physics: const ClampingScrollPhysics(),
                child: content,
              ),
            ),
          ),
        );

        final ScrollOverflow overflow = scrollOverflowOf(_controller);

        final Widget hints = OverflowEdgeFade(
          axis: Axis.horizontal,
          controller: widget.showEdgeHint ? _controller : null,
          canScrollForward: widget.showEdgeHint && overflow.canForward,
          canScrollBackward: widget.showEdgeHint && overflow.canBackward,
          hint: widget.showEdgeHint
              ? OverflowHint.edgeFadeOnDemand
              : OverflowHint.none,
          child: scroller,
        );

        final String label = widget.semanticsLabel ?? widget.text;
        return Semantics(
          container: true,
          label: label,
          // 自动滚动本身已表示「还有内容」，读全内容不依赖提示。
          hint: overflow.canForward ? '按住可左右拖动查看其余文字' : null,
          button: widget.onTap != null,
          onTap: widget.onTap == null ? null : _handleTap,
          child: GestureDetector(
            behavior: HitTestBehavior.deferToChild,
            onTap: widget.onTap == null ? null : _handleTap,
            child: hints,
          ),
        );
      },
    );
  }
}

/// 单行文本的滚动行为：触摸按住可横向拖动查看，鼠标拖动不夺走文本选择。
class _OverflowScrollBehavior extends ScrollBehavior {
  const _OverflowScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => const <PointerDeviceKind>{
    PointerDeviceKind.touch,
    PointerDeviceKind.stylus,
    PointerDeviceKind.invertedStylus,
    PointerDeviceKind.trackpad,
  };
}
