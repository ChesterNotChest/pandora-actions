import 'dart:async';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'paper_density.dart';
import 'paper_icon.dart';

/// 按钮的视觉角色。页面按业务语义选用，**不得互换**主要与次要的外观。
enum PaperButtonVariant {
  /// 主要按钮：主文字色实心背景、纸面色文字。
  primary,

  /// 次要按钮：纸面底色、主文字色文字与 `1` 像素轮廓。
  secondary,

  /// 危险按钮：失败与危险色实心背景，保留明确动作文字。
  danger,
}

/// 提交中状态的对外句柄，供页面把「同一动作不重复提交」接到别处（例如手势或快捷键）。
class PaperButtonController extends ChangeNotifier {
  bool _busy = false;

  /// `true` 表示该按钮正在提交，此时忽略新的触发。
  bool get busy => _busy;

  void begin() {
    if (_busy) return;
    _busy = true;
    notifyListeners();
  }

  void end() {
    if (!_busy) return;
    _busy = false;
    notifyListeners();
  }
}

/// 文字动作按钮 —— 随主题使用胶囊或共享紧凑卡通外观。
///
/// 状态契约（`standard--frontend-visual-style` 组件状态）：
/// - 按下 → 即时视觉反馈；
/// - [onPressed] 返回 `Future` → 显示进度并**禁止重复提交**；
/// - [onPressed] 为 `null` → 禁用，不接收操作；
/// - 键盘焦点 → `2` 像素主文字色焦点轮廓；
/// - 失败 → 由调用方给出错误文字（按钮不吞错误，也不用珊瑚色代替说明）。
class PaperButton extends StatefulWidget {
  const PaperButton({
    super.key,
    required this.label,
    this.onPressed,
    this.variant = PaperButtonVariant.primary,
    this.cartoon = false,
    this.icon,
    this.expand = false,
    this.height = defaultHeight,
    this.autoHeight,
    this.minTouchTarget,
    this.onLongPress,
    this.autofocus = false,
    this.focusNode,
    this.semanticHint,
    this.controller,
  });

  static const double defaultHeight = 48;

  /// 卡通外观的常规视觉高度。
  static const double cartoonHeight = 44;

  /// 卡通外观的最小点击区域；视觉按钮更矮，命中区域不缩小。
  static const double cartoonMinTouchTarget = 48;

  /// 必须有明确动作文字。
  final String label;

  /// 同步或异步动作。返回 `Future` 时按钮进入提交中。
  final FutureOr<void> Function()? onPressed;

  final PaperButtonVariant variant;

  /// 在办公主题中显式启用紧凑卡通外观；卡通主题自动启用。
  ///
  /// 只改变视觉参数，不改变异步、键盘、焦点、语义或长按合同。
  final bool cartoon;

  final PaperGlyph? icon;
  final bool expand;

  /// 既有外观的固定高度；对卡通外观是视觉最小高度，默认使用
  /// [cartoonHeight]。文字放大时允许自动增高。
  final double height;
  final bool? autoHeight;
  final double? minTouchTarget;
  final VoidCallback? onLongPress;
  final bool autofocus;
  final FocusNode? focusNode;
  final String? semanticHint;

  /// 传入外部句柄可让页面共享同一「提交中」状态；不传则内部自建。
  final PaperButtonController? controller;

  @override
  State<PaperButton> createState() => PaperButtonState();
}

class PaperButtonState extends State<PaperButton> {
  static const double _cartoonRadius = 12;
  static const double _cartoonStroke = 1.5;
  static const double _cartoonShadowOffset = 3;

  PaperButtonController? _ownedController;
  Completer<void>? _pending;
  bool _focused = false;
  bool _pressed = false;

  PaperButtonController get _controller =>
      widget.controller ?? (_ownedController ??= PaperButtonController());

  /// 该按钮此刻是否正在提交。
  bool get busy => _controller.busy;

  /// 等待当前提交结束（测试与串联流程用；失败已在内部消化，不会变成未处理异常）。
  Future<void> get settled => _pending?.future ?? Future<void>.value();

  @override
  void initState() {
    super.initState();
    if (widget.controller != null) {
      widget.controller!.addListener(_onBusyChanged);
    }
  }

  @override
  void didUpdateWidget(PaperButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller?.removeListener(_onBusyChanged);
      widget.controller?.addListener(_onBusyChanged);
    }
  }

  @override
  void dispose() {
    widget.controller?.removeListener(_onBusyChanged);
    _ownedController?.dispose();
    super.dispose();
  }

  void _onBusyChanged() {
    if (mounted) setState(() {});
  }

  void _setPressed(bool pressed) {
    if (_pressed == pressed || !mounted) return;
    setState(() => _pressed = pressed);
  }

  Future<void> _handlePressed() async {
    final FutureOr<void> Function()? action = widget.onPressed;
    if (action == null || _controller.busy) return;

    // 提交中：显示进度并忽略重复触发。
    final controller = _controller;
    controller.begin();
    final Completer<void> completer = Completer<void>();
    _pending = completer;
    if (mounted) setState(() {});

    try {
      await action();
    } catch (_) {
      // 失败提示由调用方给出文字；这里只保证不产生未处理异常、不卡在提交中。
    } finally {
      if (mounted || controller != _ownedController) controller.end();
      if (mounted) setState(() {});
      if (!completer.isCompleted) completer.complete();
      if (identical(_pending, completer)) _pending = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final CheerfulSkin? skin = CheerfulSkin.maybeOf(context);
    final AppTextStyles text = AppTheme.text(context);
    final bool cartoon = widget.cartoon || skin != null;
    final bool disabled = widget.onPressed == null;
    final bool busy = _controller.busy;

    late final Color background;
    late final Color foreground;
    BorderSide? side;
    if (cartoon) {
      switch (widget.variant) {
        case PaperButtonVariant.primary:
          background = colors.butter;
        case PaperButtonVariant.secondary:
          background = colors.sky;
        case PaperButtonVariant.danger:
          background = colors.danger;
      }
      foreground = widget.variant == PaperButtonVariant.danger
          ? (colors.brightness == Brightness.dark
                ? AppPalette.surfaceDark
                : AppPalette.surfaceLight)
          : AppColors.readableInk(background, colors.ink);
      side = BorderSide(color: colors.ink, width: _cartoonStroke);
    } else {
      switch (widget.variant) {
        case PaperButtonVariant.primary:
          background = skin?.primary ?? colors.ink;
          foreground =
              skin?.onPrimary ??
              (colors.isAdminLight ? colors.surface : colors.paper);
        case PaperButtonVariant.secondary:
          background = colors.isAdminLight ? colors.surface : colors.paper;
          foreground = colors.ink;
          side = BorderSide(color: colors.ink, width: AppStroke.hair);
        case PaperButtonVariant.danger:
          if (colors.isAdminLight) {
            background = colors.surface;
            foreground = colors.danger;
            side = BorderSide(color: colors.redMark, width: AppStroke.hair);
            break;
          }
          background = colors.danger;
          // 危险按钮上的纸面色文字：浅色取白、深色取暖炭，保证实心底上可读。
          foreground = colors.brightness == Brightness.dark
              ? AppPalette.surfaceDark
              : AppPalette.surfaceLight;
      }
    }

    final Color effectiveBackground = disabled
        ? background.withValues(alpha: 0.4)
        : background;
    final Color effectiveForeground = disabled
        ? foreground.withValues(alpha: 0.7)
        : foreground;

    final BorderRadius radius = cartoon
        ? BorderRadius.circular(_cartoonRadius)
        : colors.isAdminLight
        ? BorderRadius.zero
        : AppRadius.pillOf(widget.height);

    final density = PaperDensityScope.maybeOf(context);
    final double visualHeight =
        density != null && widget.height > density.controlHeight
        ? density.controlHeight
        : widget.height;
    final bool autoHeight = widget.autoHeight ?? (density != null && !cartoon);
    final double touchHeight =
        widget.minTouchTarget ?? density?.minTouchTarget ?? visualHeight;

    final double spinnerSize = cartoon ? 16 : visualHeight * 0.42;
    final Widget child = busy
        ? SizedBox(
            width: spinnerSize,
            height: spinnerSize,
            child: CircularProgressIndicator(
              strokeWidth: AppStroke.strong,
              color: effectiveForeground,
              semanticsLabel: '正在提交',
            ),
          )
        : Row(
            mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              if (widget.icon != null) ...<Widget>[
                PaperIcon(
                  widget.icon!,
                  size: cartoon ? 18 : AppSpace.md + AppSpace.xs,
                  color: effectiveForeground,
                ),
                SizedBox(width: cartoon ? AppSpace.xs : AppSpace.iconText),
              ],
              Flexible(
                child: Text(
                  widget.label,
                  style: text.nav.copyWith(color: effectiveForeground),
                  textAlign: cartoon ? TextAlign.center : TextAlign.start,
                  softWrap: cartoon || autoHeight,
                  overflow: cartoon || autoHeight
                      ? TextOverflow.visible
                      : TextOverflow.ellipsis,
                  maxLines: cartoon || autoHeight ? null : 1,
                ),
              ),
            ],
          );

    final List<BoxShadow>? boxShadow = !cartoon
        ? null
        : disabled
        ? <BoxShadow>[
            BoxShadow(
              color: colors.ink.withValues(alpha: 0.22),
              offset: const Offset(0, 2),
              blurRadius: 0,
            ),
          ]
        : _pressed
        ? const <BoxShadow>[]
        : <BoxShadow>[
            BoxShadow(
              color: colors.ink,
              offset: const Offset(0, _cartoonShadowOffset),
              blurRadius: 0,
            ),
          ];

    final double cartoonMinHeight = widget.height == PaperButton.defaultHeight
        ? PaperButton.cartoonHeight
        : widget.height;

    Widget surface = AnimatedContainer(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 90),
      curve: Curves.easeOut,
      height: cartoon || autoHeight ? null : visualHeight,
      constraints: cartoon
          ? BoxConstraints(minHeight: cartoonMinHeight)
          : autoHeight
          ? BoxConstraints(minHeight: visualHeight)
          : null,
      width: widget.expand ? double.infinity : null,
      padding: cartoon
          ? const EdgeInsets.symmetric(
              horizontal: AppSpace.sm,
              vertical: AppSpace.xs,
            )
          : EdgeInsets.symmetric(
              horizontal: density == null ? AppSpace.md : AppSpace.xs,
            ),
      transform: cartoon && _pressed && !disabled
          ? Matrix4.translationValues(0, _cartoonShadowOffset, 0)
          : null,
      transformAlignment: Alignment.center,
      decoration: BoxDecoration(
        color: colors.isAdminLight && _pressed && !disabled
            ? Color.alphaBlend(
                effectiveForeground.withValues(alpha: .14),
                effectiveBackground,
              )
            : effectiveBackground,
        borderRadius: radius,
        border: side == null
            ? null
            : Border.fromBorderSide(
                disabled
                    ? BorderSide(
                        color: side.color.withValues(alpha: 0.6),
                        width: side.width,
                      )
                    : side,
              ),
        boxShadow: boxShadow,
      ),
      child: Center(widthFactor: 1, child: child),
    );

    if (_focused && !disabled) {
      surface = DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius: radius,
          border: Border.all(
            color: colors.isAdminLight ? effectiveForeground : colors.focus,
            width: AppStroke.strong,
          ),
        ),
        child: surface,
      );
    }

    // 卡通外观的视觉高度可以小于 48，但外层触点和键盘焦点范围保持至少 48。
    final Widget target = cartoon
        ? ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: PaperButton.cartoonMinTouchTarget,
              minWidth: PaperButton.cartoonMinTouchTarget,
            ),
            child: Center(
              widthFactor: widget.expand ? null : 1,
              heightFactor: 1,
              child: surface,
            ),
          )
        : touchHeight > visualHeight
        ? ConstrainedBox(
            constraints: BoxConstraints(minHeight: touchHeight),
            child: Center(
              widthFactor: widget.expand ? null : 1,
              heightFactor: 1,
              child: surface,
            ),
          )
        : surface;

    return Semantics(
      button: true,
      enabled: !disabled && !busy,
      label: widget.label,
      hint: busy ? '正在提交' : widget.semanticHint,
      child: FocusableActionDetector(
        enabled: !disabled,
        focusNode: widget.focusNode,
        autofocus: widget.autofocus,
        onShowFocusHighlight: (bool value) {
          if (_focused != value) setState(() => _focused = value);
        },
        // 键盘激活与点击走同一提交路径（提交中同样被忽略）。
        actions: <Type, Action<Intent>>{
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (ActivateIntent intent) {
              unawaited(_handlePressed());
              return null;
            },
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: disabled || (!cartoon && !colors.isAdminLight)
              ? null
              : (_) => _setPressed(true),
          onTapUp: disabled || (!cartoon && !colors.isAdminLight)
              ? null
              : (_) => _setPressed(false),
          onTapCancel: disabled || (!cartoon && !colors.isAdminLight)
              ? null
              : () => _setPressed(false),
          onTap: disabled ? null : () => unawaited(_handlePressed()),
          onLongPress: disabled ? null : widget.onLongPress,
          child: target,
        ),
      ),
    );
  }
}
