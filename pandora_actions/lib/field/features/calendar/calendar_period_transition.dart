import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import 'calendar_controller.dart';

/// 月/周/日横向翻页的动效参数与稳定 Key。
///
/// 动效只表达「同一视图类型翻到相邻日期范围」这一件事：
/// * 正文整页横移，方向与手势一致（左滑下一页从右侧进入，右滑上一页从左侧进入）；
/// * 页眉不参与横移，只在页眉内部做轻量文字淡入淡出；
/// * 系统关闭动画（reduce motion）时直接落到目标页，不产生中间位移。
class CalendarPeriodMotion {
  const CalendarPeriodMotion._();

  /// 正文翻页时长（200–300ms）。
  static const Duration duration = Duration(milliseconds: 260);

  /// 页眉日期文字的旧值退场时长。
  ///
  /// 新值始终在旧值下方，旧值快速淡出后才移除；页眉不横向移动，也不会在中间帧
  /// 出现两套半透明日期长期叠在一起。
  static const Duration headerDuration = Duration(milliseconds: 140);

  /// 未达到翻页阈值的横拖回弹时长。
  static const Duration dragReturnDuration = Duration(milliseconds: 160);

  /// 触发翻页的距离阈值。
  static const double swipeCommitDistance = 48;

  /// 高速轻扫时要求的最小距离与速度。
  static const double swipeInertiaDistance = 24;
  static const double swipeCommitVelocity = 300;

  /// 拖动时页面最多跟手移动的比例；超出后仍可继续累积翻页距离。
  static const double maxDragFraction = 0.42;

  /// 正文位移曲线：起手快、落位稳，避免线性匀速的机械感。
  static const Curve curve = Curves.easeOutCubic;
}

/// 动效测试与截图定位用的稳定 Key。
class CalendarPeriodKeys {
  const CalendarPeriodKeys._();

  /// 整块可横滑正文。
  static const Key deck = ValueKey<String>('calendar-period-deck');

  /// 某一个月/周/日页面（动效中间帧可能同时存在前后两页）。
  static Key page(CalendarLevel level, DateTime anchor) => ValueKey<String>(
    'calendar-period-page-${level.name}-${AppDate.dayShort(anchor)}',
  );
}

/// 一页在横向轨道上的位置与内容。
@immutable
class CalendarPeriodFrameView {
  const CalendarPeriodFrameView({
    required this.slot,
    required this.level,
    required this.anchor,
    required this.child,
  });

  /// 轨道坐标：同一时刻 `position` 接近哪个 slot，哪一页就在视口中央。
  final int slot;

  final CalendarLevel level;
  final DateTime anchor;
  final Widget child;
}

/// 把若干整页内容排成一条轨道。
///
/// * 月视图的轨道是纵向的（上下翻月），周与日视图仍是横向；
/// * 每页自带纸面底色，滑动时不会透出上一页的文字或任务条；
/// * 只有当前页接收指针与语义，动画中的旧页/新页不会误触，也不会被读屏当作重复内容；
/// * 页眉在所有情况下都不在这个组件里，因此不会跟着正文飞。
class CalendarPeriodSlideDeck extends StatelessWidget {
  const CalendarPeriodSlideDeck({
    super.key,
    required this.position,
    required this.activeSlot,
    required this.busy,
    required this.pages,
    this.axis = Axis.horizontal,
  });

  /// 轨道的排布方向：纵向用于月视图翻月，横向用于周与日视图翻页。
  final Axis axis;

  /// 当前视口中心对应的轨道坐标（可为小数）。
  final double position;

  final int activeSlot;

  /// 拖动或动画期间为 true：整块正文不响应点击/滚动，避免半途误触。
  final bool busy;

  final List<CalendarPeriodFrameView> pages;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final List<CalendarPeriodFrameView> sorted =
        List<CalendarPeriodFrameView>.of(pages)..sort(
          (CalendarPeriodFrameView a, CalendarPeriodFrameView b) =>
              a.slot.compareTo(b.slot),
        );

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double extent = axis == Axis.vertical
            ? constraints.maxHeight
            : constraints.maxWidth;
        return IgnorePointer(
          ignoring: busy,
          child: SizedBox.expand(
            key: CalendarPeriodKeys.deck,
            child: ClipRect(
              child: Stack(
                fit: StackFit.expand,
                clipBehavior: Clip.hardEdge,
                children: <Widget>[
                  for (final CalendarPeriodFrameView page in sorted)
                    Positioned.fill(
                      child: Transform.translate(
                        offset: axis == Axis.vertical
                            ? Offset(0, (page.slot - position) * extent)
                            : Offset((page.slot - position) * extent, 0),
                        child: ExcludeSemantics(
                          excluding: busy || page.slot != activeSlot,
                          child: RepaintBoundary(
                            key: CalendarPeriodKeys.page(
                              page.level,
                              page.anchor,
                            ),
                            child: ColoredBox(
                              color: colors.isFieldLight
                                  ? Colors.transparent
                                  : colors.paper,
                              child: page.child,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// 页眉中的日期/范围文字：只做页眉内部的淡换并带极小竖向漂移。
///
/// 页眉本体、返回与「+」不参与动画；文字不横向位移，避免固定页眉随正文横飞。
/// 旧文字在淡出期间不进入语义树，读屏只读新范围。
class CalendarPeriodHeaderText extends StatefulWidget {
  const CalendarPeriodHeaderText({
    super.key,
    required this.text,
    this.style,
    this.textKey,
    this.textAlign = TextAlign.start,
    this.maxLines = 1,
    this.softWrap = true,
    this.overflow = TextOverflow.ellipsis,
  });

  final String text;
  final TextStyle? style;

  /// 放在**新文字**上的 Key；旧文字不会占用该 Key。
  final Key? textKey;

  final TextAlign textAlign;
  final int maxLines;
  final bool softWrap;
  final TextOverflow overflow;

  @override
  State<CalendarPeriodHeaderText> createState() =>
      _CalendarPeriodHeaderTextState();
}

class _CalendarPeriodHeaderTextState extends State<CalendarPeriodHeaderText>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final CurvedAnimation _ease;
  late final Animation<double> _fadeOut;

  String? _previousText;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: CalendarPeriodMotion.headerDuration,
      value: 1,
    )..addStatusListener(_onStatus);
    _ease = CurvedAnimation(
      parent: _controller,
      curve: CalendarPeriodMotion.curve,
    );
    _fadeOut = ReverseAnimation(_ease);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 页眉淡换途中系统开启减少动画：立即结束旧值，不再保留残影。
    final bool reduceMotion =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (!reduceMotion || !_controller.isAnimating) return;
    _previousText = null;
    _controller
      ..stop()
      ..value = 1;
  }

  @override
  void didUpdateWidget(CalendarPeriodHeaderText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text == widget.text) return;
    final bool reduceMotion =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduceMotion) {
      _previousText = null;
      _controller
        ..stop()
        ..value = 1;
      return;
    }
    _previousText = oldWidget.text;
    _controller.forward(from: 0);
  }

  void _onStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed || !mounted) return;
    if (_previousText == null) return;
    setState(() => _previousText = null);
  }

  @override
  void dispose() {
    _controller
      ..removeStatusListener(_onStatus)
      ..dispose();
    _ease.dispose();
    super.dispose();
  }

  Widget _text(String value, {bool legacy = false}) => Text(
    value,
    key: legacy ? null : widget.textKey,
    style: widget.style,
    textAlign: widget.textAlign,
    maxLines: widget.maxLines,
    softWrap: legacy ? false : widget.softWrap,
    overflow: legacy ? TextOverflow.visible : widget.overflow,
  );

  @override
  Widget build(BuildContext context) {
    final Widget current = _text(widget.text);
    final String? previous = _previousText;
    if (previous == null) return current;

    return ClipRect(
      child: Stack(
        alignment: Alignment.centerLeft,
        children: <Widget>[
          // 新值立即铺在旧值下方；旧值仍然覆盖其上并快速退场。
          // 这样起手时页眉看起来还是旧日期，落位时只剩新日期，不会出现
          // 「新值半透明 + 旧值半透明」的长期重影。
          current,
          Positioned.fill(
            child: IgnorePointer(
              child: ExcludeSemantics(
                child: FadeTransition(
                  opacity: _fadeOut,
                  child: AnimatedBuilder(
                    animation: _controller,
                    builder: (context, child) => Transform.translate(
                      offset: Offset(0, -4 * _controller.value),
                      child: child,
                    ),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: _text(previous, legacy: true),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
