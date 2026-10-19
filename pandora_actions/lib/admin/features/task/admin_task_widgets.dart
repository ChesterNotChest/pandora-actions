import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import 'task_models.dart';

/// 来源文字：由创建者与当前用户的身份派生（两端一致），不由「在哪一端创建」决定。
String taskSourceText(TaskView task, String? viewerId) {
  if (viewerId == null || viewerId.isEmpty) {
    return '来源：尚未取得登录身份，暂无法判定';
  }
  return task.sourceFor(viewerId).label;
}

/// 起止/完成时间文字，统一使用 `YYYY.MM.DD 周X`。
String taskEndText(TaskView task) => '截止 ${AppDate.day(task.endAt)}';

String taskStartText(TaskView task) => '开始 ${AppDate.day(task.startAt)}';

String taskCompletedText(TaskView task) => task.completedAt == null
    ? '完成时间未记录'
    : '完成 ${AppDate.day(task.completedAt!)}';

String taskRelatedText(TaskView task) {
  if (task.relatedUsers.isEmpty) return '无关联人';
  final List<String> names = task.relatedUsers
      .map((TaskAssignee u) => u.name)
      .toList(growable: false);
  return '关联 ${names.join('、')}';
}

/// 管理端只读列表文本的完整阅读浮层。
///
/// `frontend--admin-shell`：列表中的只读单行文本超出列宽时保持列布局、可显示
/// 省略号，但**悬停或键盘焦点到达时必须给出同一份完整原文**，且不能只让鼠标
/// 用户读全。浮层限制在工作区内，长内容可纵向滚动，支持 `Escape` 关闭，
/// 不遮住当前焦点；**不套用**员工端的自动滚动与触摸拖动。
class AdminFullText extends StatefulWidget {
  const AdminFullText(
    this.text, {
    super.key,
    this.style,
    this.maxWidth = 460,
    this.semanticLabel,
  });

  /// 浮层内容的键，供测试与集成断言「读到了同一份完整原文」。
  static const Key overlayKey = Key('admin-full-text-overlay');

  final String text;
  final TextStyle? style;
  final double maxWidth;
  final String? semanticLabel;

  @override
  State<AdminFullText> createState() => _AdminFullTextState();
}

class _AdminFullTextState extends State<AdminFullText> {
  final OverlayPortalController _portal = OverlayPortalController();
  final LayerLink _link = LayerLink();
  final FocusNode _anchorFocus = FocusNode(debugLabel: 'AdminFullText');
  final FocusNode _overlayFocus = FocusNode(debugLabel: 'AdminFullTextOverlay');
  final GlobalKey _contentKey = GlobalKey(debugLabel: 'AdminFullTextContent');

  bool _open = false;
  bool _above = false;
  bool _growLeft = false;
  double _maxHeight = 220;
  double _maxWidth = 460;

  @override
  void dispose() {
    _anchorFocus.dispose();
    _overlayFocus.dispose();
    super.dispose();
  }

  void _measure() {
    final RenderObject? renderObject = context.findRenderObject();
    final Size screen = MediaQuery.sizeOf(context);
    if (renderObject is! RenderBox || !renderObject.hasSize) {
      _maxHeight = 220;
      _maxWidth = math.min(widget.maxWidth, screen.width - AppSpace.lg * 2);
      return;
    }
    final Offset topLeft = renderObject.localToGlobal(Offset.zero);
    final Rect rect = topLeft & renderObject.size;
    final double spaceBelow = screen.height - rect.bottom - AppSpace.md;
    final double spaceAbove = rect.top - AppSpace.md;
    _above = spaceBelow < 180.0 && spaceAbove > spaceBelow;
    final double vertical = _above ? spaceAbove : spaceBelow;
    _maxHeight = math.min(math.max(vertical, 120.0), screen.height * 0.6);

    final double spaceRight = screen.width - rect.left - AppSpace.md;
    final double spaceLeft = rect.right - AppSpace.md;
    _growLeft = math.max(spaceRight, 0.0) < 260.0 && spaceLeft > spaceRight;
    final double horizontal = _growLeft ? spaceLeft : spaceRight;
    _maxWidth = math.min(widget.maxWidth, math.max(horizontal, 220.0));
  }

  void _show() {
    if (_open) return;
    _measure();
    setState(() => _open = true);
    _portal.show();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_open) return;
      // 浮层获得焦点：`Escape` 才能关闭，键盘用户也能直接滚动阅读。
      _overlayFocus.requestFocus();
    });
  }

  void _hide() {
    if (!_open) return;
    setState(() => _open = false);
    _portal.hide();
  }

  bool _pointerInsideOverlay(Offset globalPosition) {
    final BuildContext? contentContext = _contentKey.currentContext;
    final RenderObject? renderObject = contentContext?.findRenderObject();
    if (renderObject is! RenderBox || !renderObject.hasSize) return false;
    final Rect rect =
        renderObject.localToGlobal(Offset.zero) & renderObject.size;
    return rect.inflate(AppSpace.xxs).contains(globalPosition);
  }

  bool _pointerInsideAnchor(Offset globalPosition) {
    final RenderObject? renderObject = context.findRenderObject();
    if (renderObject is! RenderBox || !renderObject.hasSize) return false;
    final Rect rect =
        renderObject.localToGlobal(Offset.zero) & renderObject.size;
    return rect.inflate(AppSpace.xxs).contains(globalPosition);
  }

  Alignment get _targetAnchor =>
      Alignment(_growLeft ? 1.0 : -1.0, _above ? -1.0 : 1.0);

  Alignment get _followerAnchor =>
      Alignment(_growLeft ? 1.0 : -1.0, _above ? 1.0 : -1.0);

  Alignment get _contentAlignment =>
      Alignment(_growLeft ? 1.0 : -1.0, _above ? 1.0 : -1.0);

  KeyEventResult _handleKey(FocusNode node, KeyEvent event) {
    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.escape) {
      _hide();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final AppTextStyles text = AppTheme.text(context);
    final TextStyle style = widget.style ?? text.body;

    return CompositedTransformTarget(
      link: _link,
      child: OverlayPortal(
        controller: _portal,
        overlayChildBuilder: (BuildContext context) {
          return CompositedTransformFollower(
            link: _link,
            showWhenUnlinked: false,
            targetAnchor: _targetAnchor,
            followerAnchor: _followerAnchor,
            offset: Offset(0, _above ? -AppSpace.xxs : AppSpace.xxs),
            child: Align(
              alignment: _contentAlignment,
              child: Focus(
                focusNode: _overlayFocus,
                onKeyEvent: _handleKey,
                onFocusChange: (bool hasFocus) {
                  // 焦点离开浮层且没有回到文本 → 收起，不留下常驻浮层。
                  if (!hasFocus && !_anchorFocus.hasFocus) _hide();
                },
                child: MouseRegion(
                  onExit: (PointerExitEvent event) {
                    if (!_pointerInsideAnchor(event.position)) _hide();
                  },
                  child: KeyedSubtree(
                    // 供测试与集成断言「浮层里的确是同一份完整原文」。
                    key: AdminFullText.overlayKey,
                    child: ConstrainedBox(
                      key: _contentKey,
                      constraints: BoxConstraints(
                        maxWidth: _maxWidth,
                        maxHeight: _maxHeight,
                      ),
                      child: PaperCard(
                        emphasized: true,
                        padding: const EdgeInsets.all(AppSpace.sm),
                        child: ReadOnlyText(
                          widget.text,
                          style: style,
                          semanticsLabel: '完整原文',
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
        child: Focus(
          focusNode: _anchorFocus,
          onKeyEvent: _handleKey,
          onFocusChange: (bool hasFocus) {
            if (hasFocus) {
              _show();
            } else if (!_overlayFocus.hasFocus) {
              // 焦点移入浮层本身时不收起（浮层在 Overlay 中，不是本节点的后代）。
              _hide();
            }
          },
          child: MouseRegion(
            onEnter: (PointerEnterEvent event) {
              // 从浮层移回文本：浮层保持打开，不闪烁。
              _show();
            },
            onExit: (PointerExitEvent event) {
              if (_pointerInsideOverlay(event.position)) return;
              _hide();
            },
            child: Semantics(
              label: widget.semanticLabel,
              child: Text(
                widget.text,
                style: style,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 页内提示条：图标（形状）+ 文字同时在场，不靠颜色单独表意。
class AdminNotice extends StatelessWidget {
  const AdminNotice.info(this.message, {super.key})
    : glyph = PaperGlyph.info,
      isError = false;

  const AdminNotice.error(this.message, {super.key})
    : glyph = PaperGlyph.warning,
      isError = true;

  final String message;
  final PaperGlyph glyph;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    final Color foreground = isError ? colors.danger : colors.ink;

    return Semantics(
      liveRegion: true,
      container: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpace.sm,
          vertical: AppSpace.xs,
        ),
        decoration: BoxDecoration(
          color: isError
              ? Color.alphaBlend(
                  colors.danger.withValues(alpha: 0.10),
                  colors.surface,
                )
              : Color.alphaBlend(
                  colors.butter.withValues(alpha: 0.35),
                  colors.surface,
                ),
          borderRadius: AppRadius.fieldBorder,
          border: Border.all(color: foreground, width: AppStroke.hair),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            PaperIcon(glyph, size: AppSpace.lg, color: foreground),
            const SizedBox(width: AppSpace.iconText),
            Expanded(
              child: Text(
                message,
                style: text.dense.copyWith(color: foreground),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 可选择的筛选片：选中同时有柔和黄底 + 重点轮廓 + 语义选中标记。
class AdminFilterChip extends StatelessWidget {
  const AdminFilterChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final bool selected;
  final VoidCallback? onSelected;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);

    return Semantics(
      selected: selected,
      button: true,
      label: label,
      child: PaperCard(
        onTap: onSelected,
        emphasized: selected,
        color: selected ? colors.butter : colors.surface,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpace.sm,
          vertical: AppSpace.xs,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (selected) ...<Widget>[
              PaperIcon(PaperGlyph.check, size: AppSpace.md, color: colors.ink),
              const SizedBox(width: AppSpace.iconText),
            ],
            Text(label, style: text.nav),
          ],
        ),
      ),
    );
  }
}

/// 页面动作按钮：禁用时**同时**给出可发现的文字原因（不只变灰）。
class AdminActionButton extends StatelessWidget {
  const AdminActionButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.disabledReason,
    this.danger = false,
    this.height = 40,
    this.icon,
    this.semanticHint,
  });

  final String label;
  final VoidCallback? onPressed;

  /// 不可用时的原因文字；有原因时按钮禁用并在悬停/聚焦时给出说明。
  final String? disabledReason;

  final bool danger;
  final double height;
  final PaperGlyph? icon;
  final String? semanticHint;

  @override
  Widget build(BuildContext context) {
    final bool enabled = onPressed != null && disabledReason == null;
    final Widget button = PaperButton(
      label: label,
      icon: icon,
      height: height,
      variant: danger
          ? PaperButtonVariant.danger
          : PaperButtonVariant.secondary,
      onPressed: enabled ? onPressed : null,
      semanticHint: enabled ? semanticHint : disabledReason,
    );
    if (enabled || disabledReason == null) return button;
    return Tooltip(message: disabledReason!, child: button);
  }
}

/// 任务行卡片：列表、候选与展示预览共用同一呈现。
///
/// 行内容只读；动作按钮由调用方按权限与状态给定（禁用时必须同时给出文字原因）。
class AdminTaskRow extends StatelessWidget {
  const AdminTaskRow({
    super.key,
    required this.task,
    required this.viewerId,
    this.trailing = const <Widget>[],
    this.leading,
    this.titleSuffix,
    this.dense = false,
    this.onTap,
  });

  final TaskView task;
  final String? viewerId;
  final List<Widget> trailing;
  final Widget? leading;

  /// 标题后的附加标记（如「主页顺序 3」）。
  final Widget? titleSuffix;

  final bool dense;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final AppTextStyles text = AppTheme.text(context);

    final Widget title = Row(
      children: <Widget>[
        Expanded(
          child: AdminFullText(
            task.name,
            style: text.body.copyWith(fontWeight: FontWeight.w600),
            semanticLabel: task.name,
          ),
        ),
        if (titleSuffix != null) ...<Widget>[
          const SizedBox(width: AppSpace.xs),
          titleSuffix!,
        ],
      ],
    );

    final Widget meta = Padding(
      padding: const EdgeInsets.only(top: AppSpace.xxs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            '${taskSourceText(task, viewerId)} · 创建者 ${task.creatorName}（${task.creatorPosition.label}）',
            style: text.dense,
          ),
          Text(
            dense
                ? taskEndText(task)
                : '${taskStartText(task)} · ${taskEndText(task)} · ${taskRelatedText(task)}',
            style: text.dense,
            maxLines: dense ? 1 : 2,
            overflow: TextOverflow.ellipsis,
          ),
          if (task.status == TaskStatus.closed)
            Text(taskCompletedText(task), style: text.dense),
        ],
      ),
    );

    return PaperCard(
      onTap: onTap,
      padding: const EdgeInsets.all(AppSpace.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              if (leading != null) ...<Widget>[
                leading!,
                const SizedBox(width: AppSpace.xs),
              ],
              Expanded(child: title),
              const SizedBox(width: AppSpace.xs),
              TaskStatusChip(status: task.status, dense: dense),
            ],
          ),
          meta,
          if (trailing.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: AppSpace.xs),
              child: Wrap(
                spacing: AppSpace.xs,
                runSpacing: AppSpace.xs,
                children: trailing,
              ),
            ),
        ],
      ),
    );
  }
}

/// 详情页的「标签 + 值」行；值为段落时用 [ReadOnlyText] 完整可读。
class AdminKeyValue extends StatelessWidget {
  const AdminKeyValue({
    super.key,
    required this.label,
    required this.value,
    this.paragraph = false,
    this.maxParagraphHeight = 220,
  });

  final String label;
  final String value;
  final bool paragraph;
  final double maxParagraphHeight;

  @override
  Widget build(BuildContext context) {
    final AppTextStyles text = AppTheme.text(context);

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(label, style: text.dense),
          const SizedBox(height: AppSpace.xxs),
          if (paragraph)
            ReadOnlyText(
              value,
              style: text.body,
              maxHeight: maxParagraphHeight,
              semanticsLabel: label,
            )
          else
            Text(value, style: text.body),
        ],
      ),
    );
  }
}
