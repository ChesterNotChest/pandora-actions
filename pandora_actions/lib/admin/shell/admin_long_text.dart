import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'admin_work_area.dart';

/// 管理端只读单行文本：保持列布局，放不下时显示省略号；鼠标悬停**或**键盘焦点
/// 到达该文本时，在工作区内给出同一份完整原文的阅读浮层。
///
/// 与员工端的区别（主规格明确要求）：管理端 SHALL NOT 套用员工端的自动滚动与
/// 触摸拖动；此处只提供浮层阅读。浮层：
/// - 限制在工作区矩形内，长内容纵向滚动到末尾；
/// - `Escape` 关闭；
/// - 位于锚点上方或下方，不覆盖当前焦点所在矩形。
///
/// 原文逐字符照原样呈现，不重排、不裁剪、不改变电话号码与前导零，也不显示后端
/// 未返回的字段。本组件只做只读展示：内部不含输入控件、不写剪贴板，
/// 不用于密码输入与一次性凭据交付。
class AdminOverflowText extends StatefulWidget {
  const AdminOverflowText({
    super.key,
    required this.text,
    this.style,
    this.semanticsLabel,
    this.focusNode,
    this.overlayMargin = 8,
    this.minOverlayWidth = 160,
    this.focusOnTap = false,
  });

  /// 完整原文。界面与浮层显示同一份字符串。
  final String text;

  /// 锚点单行文本的稳定 key（测试与集成检查使用）。
  static const Key anchorTextKey = Key('admin-overflow-text-anchor');

  /// 覆盖在 [DefaultTextStyle] 之上的样式。
  final TextStyle? style;

  /// 需要替代默认文本语义时提供（例如「电话号码 010-12345678」）。
  final String? semanticsLabel;

  /// 可注入的焦点节点；不提供时内部创建并释放。
  final FocusNode? focusNode;

  /// 浮层与锚点、工作区边界之间的间距。
  final double overlayMargin;

  /// 浮层最小宽度（列较窄时仍能完整阅读）。
  final double minOverlayWidth;

  /// 是否允许点击文本获得焦点（用于不可点击的行外场景，如导航栏页脚）。
  /// 列表行内保持 false，避免吞掉行本身的点击。
  final bool focusOnTap;

  @override
  State<AdminOverflowText> createState() => _AdminOverflowTextState();
}

class _AdminOverflowTextState extends State<AdminOverflowText> {
  final OverlayPortalController _overlay = OverlayPortalController();
  final GlobalKey _anchorKey = GlobalKey(debugLabel: 'admin-overflow-text');
  FocusNode? _ownedFocusNode;

  bool _hovered = false;
  bool _overlayHovered = false;
  bool _focused = false;
  bool _dismissed = false;
  bool _overflows = false;

  TextStyle? _effectiveStyle;
  GlobalKey? _workAreaKey;

  FocusNode get _focusNode =>
      widget.focusNode ??
      (_ownedFocusNode ??= FocusNode(debugLabel: 'AdminOverflowText'));

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_handleFocusChange);
  }

  @override
  void didUpdateWidget(covariant AdminOverflowText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      final oldEffective = oldWidget.focusNode ?? _ownedFocusNode;
      oldEffective?.removeListener(_handleFocusChange);
      _focusNode.addListener(_handleFocusChange);
    }
    if (oldWidget.text != widget.text) {
      _dismissed = false;
    }
  }

  @override
  void dispose() {
    (_ownedFocusNode ?? widget.focusNode)?.removeListener(_handleFocusChange);
    _ownedFocusNode?.dispose();
    _ownedFocusNode = null;
    super.dispose();
  }

  void _handleFocusChange() {
    final focused = _focusNode.hasFocus;
    if (focused == _focused) return;
    _focused = focused;
    if (focused) {
      _dismissed = false;
    }
    _syncOverlay();
  }

  /// 浮层可见性：溢出 且（悬停锚点、持有焦点或指针在浮层内）且未被 Escape 关闭。
  void _syncOverlay() {
    if (!mounted) return;
    final shouldShow =
        _overflows && (_hovered || _focused || _overlayHovered) && !_dismissed;
    if (shouldShow == _overlay.isShowing) return;
    if (shouldShow) {
      _overlay.show();
    } else {
      _overlay.hide();
      _overlayHovered = false;
    }
  }

  void _handleAnchorEnter() {
    _hovered = true;
    _syncOverlay();
  }

  void _handleAnchorExit() {
    _hovered = false;
    _dismissed = false;
    // 指针可能同时进入浮层；等本轮指针事件派发结束后再决定是否收起。
    // 指针事件本身不一定调度新帧，这里显式请求一帧，保证回调执行。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _syncOverlay();
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  void _handleOverlayHover(bool hovered) {
    _overlayHovered = hovered;
    _syncOverlay();
  }

  void _dismiss() {
    _dismissed = true;
    _syncOverlay();
  }

  void _requestFocus() {
    _focusNode.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    _workAreaKey = AdminWorkAreaScope.keyOf(context);
    final baseStyle = DefaultTextStyle.of(context).style;
    final style = baseStyle.merge(widget.style);
    _effectiveStyle = style;

    Widget content = CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.escape): _dismiss,
      },
      child: MouseRegion(
        onEnter: (_) => _handleAnchorEnter(),
        onExit: (_) => _handleAnchorExit(),
        child: Focus(
          focusNode: _focusNode,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final maxWidth = constraints.hasBoundedWidth
                  ? constraints.maxWidth
                  : null;
              final overflows = maxWidth == null
                  ? false
                  : _textExceedsSingleLine(
                      context: context,
                      text: widget.text,
                      style: style,
                      maxWidth: maxWidth,
                    );
              if (overflows != _overflows) {
                _overflows = overflows;
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted) _syncOverlay();
                });
              }
              return OverlayPortal(
                controller: _overlay,
                overlayChildBuilder: _buildOverlay,
                child: KeyedSubtree(key: _anchorKey, child: _buildAnchorText()),
              );
            },
          ),
        ),
      ),
    );

    if (widget.focusOnTap) {
      content = GestureDetector(onTap: _requestFocus, child: content);
    }

    final semanticsLabel = widget.semanticsLabel;
    if (semanticsLabel != null) {
      content = Semantics(
        label: semanticsLabel,
        child: ExcludeSemantics(child: content),
      );
    }
    return content;
  }

  Widget _buildAnchorText() {
    return Text(
      widget.text,
      key: AdminOverflowText.anchorTextKey,
      style: widget.style,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }

  Widget _buildOverlay(BuildContext overlayContext) {
    final anchorObject = _anchorKey.currentContext?.findRenderObject();
    final overlayState =
        Overlay.maybeOf(overlayContext) ??
        Overlay.maybeOf(_anchorKey.currentContext ?? overlayContext);
    final overlayObject = overlayState?.context.findRenderObject();
    if (anchorObject is! RenderBox ||
        !anchorObject.attached ||
        !anchorObject.hasSize) {
      return const SizedBox.shrink();
    }
    if (overlayObject is! RenderBox ||
        !overlayObject.attached ||
        !overlayObject.hasSize) {
      return const SizedBox.shrink();
    }

    final anchorRect = _globalRectIn(overlayObject, anchorObject);
    var bounds = Offset.zero & overlayObject.size;
    final workArea = AdminWorkAreaScope.rectOfKey(_workAreaKey);
    if (workArea != null) {
      final localWorkArea = Rect.fromPoints(
        overlayObject.globalToLocal(workArea.topLeft),
        overlayObject.globalToLocal(workArea.bottomRight),
      );
      final intersected = bounds.intersect(localWorkArea);
      if (!intersected.isEmpty) bounds = intersected;
    }

    final margin = widget.overlayMargin;
    final maxWidth = math.max(
      widget.minOverlayWidth,
      bounds.width - margin * 2,
    );
    final width = math.min(
      math.max(anchorRect.width, widget.minOverlayWidth),
      maxWidth,
    );
    final maxLeft = math.max(
      bounds.left + margin,
      bounds.right - margin - width,
    );
    final left = math.min(
      math.max(anchorRect.left, bounds.left + margin),
      maxLeft,
    );

    final belowTop = anchorRect.bottom + margin;
    final belowSpace = bounds.bottom - margin - belowTop;
    final aboveSpace = anchorRect.top - margin - (bounds.top + margin);
    final useBelow = belowSpace >= 96 || belowSpace >= aboveSpace;
    final availableSpace = useBelow ? belowSpace : aboveSpace;
    final maxHeight = math.min(
      math.max(availableSpace, 40.0),
      math.max(40.0, bounds.height - margin * 2),
    );

    final card = ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: AdminFullTextOverlay(
        key: AdminFullTextOverlay.overlayKey,
        text: widget.text,
        style: _effectiveStyle,
        onDismiss: _dismiss,
        onHoverChanged: _handleOverlayHover,
      ),
    );

    return SizedBox.fromSize(
      size: overlayObject.size,
      child: Stack(
        children: <Widget>[
          if (useBelow)
            Positioned(left: left, top: belowTop, width: width, child: card)
          else
            Positioned(
              left: left,
              width: width,
              bottom: math.max(
                0.0,
                overlayObject.size.height - (anchorRect.top - margin),
              ),
              child: card,
            ),
        ],
      ),
    );
  }

  static Rect _globalRectIn(RenderBox overlayBox, RenderBox target) {
    final topLeft = overlayBox.globalToLocal(target.localToGlobal(Offset.zero));
    final bottomRight = overlayBox.globalToLocal(
      target.localToGlobal(target.size.bottomRight(Offset.zero)),
    );
    return Rect.fromPoints(topLeft, bottomRight);
  }
}

/// 是否放不下：与锚点相同的单行省略号排版做一次测量。
bool _textExceedsSingleLine({
  required BuildContext context,
  required String text,
  required TextStyle style,
  required double maxWidth,
}) {
  if (text.isEmpty || maxWidth <= 0) return false;
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    maxLines: 1,
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
  )..layout(maxWidth: maxWidth);
  final exceeds = painter.didExceedMaxLines;
  painter.dispose();
  return exceeds;
}

/// 完整原文阅读浮层：信息卡片外观，长内容纵向滚动，`Escape` 关闭。
///
/// 由 [AdminOverflowText] 负责定位与限制在工作区内；本组件只负责内容与交互，
/// 因此也可被其它管理端列表复用。
class AdminFullTextOverlay extends StatefulWidget {
  const AdminFullTextOverlay({
    super.key,
    required this.text,
    this.style,
    this.onDismiss,
    this.onHoverChanged,
  });

  /// 浮层在测试与复用时使用的稳定 key。
  static const Key overlayKey = Key('admin-full-text-overlay');

  /// 与锚点完全相同的完整原文。
  final String text;

  final TextStyle? style;

  /// `Escape` 关闭时回调。
  final VoidCallback? onDismiss;

  /// 指针是否位于浮层内（锚点据此在指针移入浮层时保持展开）。
  final ValueChanged<bool>? onHoverChanged;

  @override
  State<AdminFullTextOverlay> createState() => _AdminFullTextOverlayState();
}

class _AdminFullTextOverlayState extends State<AdminFullTextOverlay> {
  final ScrollController _scrollController = ScrollController();
  bool _hovered = false;

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textStyle = widget.style ?? DefaultTextStyle.of(context).style;
    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.escape): () {
          widget.onDismiss?.call();
        },
      },
      child: Semantics(
        container: true,
        label: '完整原文',
        child: Material(
          color: scheme.surface,
          elevation: 2,
          borderRadius: BorderRadius.circular(12),
          child: DecoratedBox(
            decoration: BoxDecoration(
              border: Border.all(color: scheme.outlineVariant),
              borderRadius: BorderRadius.circular(12),
            ),
            child: MouseRegion(
              onEnter: (_) {
                setState(() => _hovered = true);
                widget.onHoverChanged?.call(true);
              },
              onExit: (_) {
                setState(() => _hovered = false);
                widget.onHoverChanged?.call(false);
              },
              child: Scrollbar(
                controller: _scrollController,
                thumbVisibility: _hovered,
                child: SingleChildScrollView(
                  controller: _scrollController,
                  padding: const EdgeInsets.all(12),
                  child: SelectableText(widget.text, style: textStyle),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 管理端只读多行段落：不限制行数、不裁切，超出可用高度时纵向滚动读到末尾。
class AdminScrollableText extends StatefulWidget {
  const AdminScrollableText({
    super.key,
    required this.text,
    this.style,
    this.maxHeight = 240,
    this.semanticsLabel,
  });

  final String text;
  final TextStyle? style;

  /// 阅读区最大高度；超出时在区域内滚动。
  final double maxHeight;

  final String? semanticsLabel;

  @override
  State<AdminScrollableText> createState() => _AdminScrollableTextState();
}

class _AdminScrollableTextState extends State<AdminScrollableText> {
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final baseStyle = DefaultTextStyle.of(context).style;
    final style = baseStyle.merge(widget.style);
    final content = SelectableText(widget.text, style: style);

    Widget result = LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.hasBoundedWidth
            ? constraints.maxWidth
            : null;
        final needsScroll =
            maxWidth != null &&
            _textHeight(
                  context: context,
                  text: widget.text,
                  style: style,
                  maxWidth: maxWidth,
                ) >
                widget.maxHeight;
        if (!needsScroll) {
          // 无溢出：不强制可滚动、不常驻滚动条。
          return content;
        }
        return ConstrainedBox(
          constraints: BoxConstraints(maxHeight: widget.maxHeight),
          child: Scrollbar(
            controller: _scrollController,
            child: SingleChildScrollView(
              controller: _scrollController,
              child: content,
            ),
          ),
        );
      },
    );

    final semanticsLabel = widget.semanticsLabel;
    if (semanticsLabel != null) {
      result = Semantics(
        label: semanticsLabel,
        child: ExcludeSemantics(child: result),
      );
    }
    return result;
  }

  static double _textHeight({
    required BuildContext context,
    required String text,
    required TextStyle style,
    required double maxWidth,
  }) {
    if (text.isEmpty) return 0;
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout(maxWidth: maxWidth);
    final height = painter.height;
    painter.dispose();
    return height;
  }
}
