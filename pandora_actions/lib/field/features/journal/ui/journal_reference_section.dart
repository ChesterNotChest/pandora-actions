import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import '../domain/journal_task_ref.dart';
import 'journal_layout.dart';

/// 主日志与引用选择页共用的“已引用任务”胶囊 Tag。
///
/// - 任务名单行呈现；放不下时由共用 [OverflowText] 自动滚动并支持按住横向拖动，
///   不缩字号、不以省略号为唯一手段。
/// - 移除按钮保留 44dp 命中区与准确语义名称。
class JournalReferenceTag extends StatelessWidget {
  const JournalReferenceTag({
    super.key,
    required this.reference,
    required this.onRemove,
    this.onOpenTask,
    this.maxWidth = JournalLayout.referenceTagMaxWidth,
  });

  final JournalTaskRef reference;
  final VoidCallback onRemove;
  final VoidCallback? onOpenTask;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    return Semantics(
      container: true,
      label: '引用任务：${reference.title}',
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: colors.butter.withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Flexible(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onOpenTask,
                  child: Padding(
                    padding: const EdgeInsets.only(
                      left: AppSpace.sm,
                      right: AppSpace.xxs,
                      top: AppSpace.xs,
                      bottom: AppSpace.xs,
                    ),
                    child: OverflowText(
                      reference.title,
                      style: text.nav,
                      semanticsLabel: '引用任务 ${reference.title}',
                    ),
                  ),
                ),
              ),
              PaperIconButton(
                key: ValueKey<String>(
                  'journal-reference-remove-${reference.taskId}',
                ),
                glyph: PaperGlyph.close,
                semanticLabel: '移除引用：${reference.title}',
                tooltip: '移除引用',
                onPressed: onRemove,
                size: 18,
                hitSize: 44,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 可换行、可纵向到达的引用 Tag 云。
///
/// 单个 Tag 有最大宽度，长标题只在 Tag 内横向滚动；整块 Tag 云有最大高度，
/// 引用很多时在区内上下滚动，不把正文编辑卡和保存动作挤出首屏。
class JournalReferenceTagCloud extends StatefulWidget {
  const JournalReferenceTagCloud({
    super.key,
    required this.references,
    required this.onRemove,
    this.onOpenTask,
    this.maxHeight = JournalLayout.referenceTagAreaMaxHeight,
    this.maxTagWidth = JournalLayout.referenceTagMaxWidth,
  });

  final List<JournalTaskRef> references;
  final ValueChanged<String> onRemove;
  final ValueChanged<String>? onOpenTask;
  final double maxHeight;
  final double maxTagWidth;

  @override
  State<JournalReferenceTagCloud> createState() =>
      _JournalReferenceTagCloudState();
}

class _JournalReferenceTagCloudState extends State<JournalReferenceTagCloud> {
  final ScrollController _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double available = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : widget.maxTagWidth;
        final double tagMaxWidth = math.min(widget.maxTagWidth, available);
        return Semantics(
          container: true,
          label: '已引用任务',
          hint: '引用较多时可在区域内上下拖动查看',
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: widget.maxHeight),
            child: SingleChildScrollView(
              key: const Key('journal-reference-tags-scroll'),
              controller: _scroll,
              primary: false,
              physics: const ClampingScrollPhysics(),
              child: Wrap(
                spacing: AppSpace.xs,
                runSpacing: AppSpace.xs,
                children: <Widget>[
                  for (final JournalTaskRef reference in widget.references)
                    JournalReferenceTag(
                      key: ValueKey<String>(
                        'journal-reference-${reference.taskId}',
                      ),
                      reference: reference,
                      maxWidth: tagMaxWidth,
                      onRemove: () => widget.onRemove(reference.taskId),
                      onOpenTask: widget.onOpenTask == null
                          ? null
                          : () => widget.onOpenTask!(reference.taskId),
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

/// 当天日志里的“已引用任务”区域。
///
/// 规格“可以关联任务”：日志支持通过引用把已有任务加入当天日志，并仍与原任务
/// 保持关联；引用不复制任务、不由 AI 自动建立。v3 版式在正文卡外以 Tag 展示。
class JournalReferenceSection extends StatelessWidget {
  const JournalReferenceSection({
    super.key,
    required this.references,
    required this.onRemove,
    this.onOpenTask,
    this.onPick,
  });

  /// 当前已引用任务。
  final List<JournalTaskRef> references;

  /// 移除一条引用（只解除日志里的引用，不删除任务本身）。
  final ValueChanged<String> onRemove;

  /// 打开任务的完整详情页。
  final ValueChanged<String>? onOpenTask;

  /// 打开引用任务选择流程。
  final VoidCallback? onPick;

  @override
  Widget build(BuildContext context) {
    final AppTextStyles text = AppTheme.text(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.xs),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpace.xs,
            runSpacing: AppSpace.xs,
            children: <Widget>[
              Semantics(
                header: true,
                child: Text('已引用任务', style: text.section),
              ),
              _CompactReferenceButton(
                key: const Key('journal-pick-references-button'),
                onPressed: onPick == null
                    ? null
                    : () {
                        onPick!();
                      },
              ),
            ],
          ),
        ),
        if (references.isEmpty)
          Text('尚未引用任务。引用后任务仍与本人有效关联。', style: text.dense)
        else
          JournalReferenceTagCloud(
            references: references,
            onRemove: onRemove,
            onOpenTask: onOpenTask,
          ),
      ],
    );
  }
}

/// 日志页局部使用的紧凑次要胶囊：视觉高约 32dp、左右 12dp、无图标。
///
/// 外层仍提供 48dp 透明命中与焦点/按压反馈；文字不设 maxLines，放大字号时
/// 胶囊随文字长高而不裁字，也不横向撑满整行。共享按钮组件不做全局改动。
class _CompactReferenceButton extends StatefulWidget {
  const _CompactReferenceButton({super.key, this.onPressed});

  final VoidCallback? onPressed;

  @override
  State<_CompactReferenceButton> createState() =>
      _CompactReferenceButtonState();
}

class _CompactReferenceButtonState extends State<_CompactReferenceButton> {
  bool _hovered = false;
  bool _pressed = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    final bool enabled = widget.onPressed != null;
    final Color foreground = enabled
        ? colors.ink
        : colors.inkMuted.withValues(alpha: 0.65);
    final Color border = !enabled
        ? colors.inkMuted.withValues(alpha: 0.5)
        : _focused
        ? colors.focus
        : colors.ink;
    final Color fill = !enabled
        ? colors.paper
        : _pressed
        ? colors.coralAccent.withValues(alpha: 0.18)
        : _hovered
        ? colors.butter.withValues(alpha: 0.22)
        : colors.paper;

    final Widget pill = AnimatedContainer(
      key: const Key('journal-pick-references-pill'),
      duration: const Duration(milliseconds: 90),
      curve: Curves.easeOut,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: border,
          width: _focused ? AppStroke.strong : AppStroke.hair,
        ),
      ),
      child: Text('引用任务', style: text.nav.copyWith(color: foreground)),
    );

    return Semantics(
      button: true,
      enabled: enabled,
      label: '引用任务',
      hint: '选择已有任务加入当天日志',
      child: Tooltip(
        message: '引用任务',
        child: FocusableActionDetector(
          enabled: enabled,
          onShowHoverHighlight: (bool value) {
            if (_hovered != value) setState(() => _hovered = value);
          },
          onShowFocusHighlight: (bool value) {
            if (_focused != value) setState(() => _focused = value);
          },
          actions: <Type, Action<Intent>>{
            ActivateIntent: CallbackAction<ActivateIntent>(
              onInvoke: (ActivateIntent intent) {
                widget.onPressed?.call();
                return null;
              },
            ),
          },
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
            onTapCancel: enabled
                ? () => setState(() => _pressed = false)
                : null,
            onTapUp: enabled ? (_) => setState(() => _pressed = false) : null,
            onTap: enabled ? widget.onPressed : null,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: AppIconSize.headerHit,
              ),
              child: Center(widthFactor: 1, child: pill),
            ),
          ),
        ),
      ),
    );
  }
}
