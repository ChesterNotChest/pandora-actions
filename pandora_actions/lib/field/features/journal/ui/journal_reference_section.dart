import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import '../domain/journal_task_ref.dart';
import 'journal_layout.dart';

/// 主日志与引用选择页共用的“已引用任务”胶囊 Tag。
///
/// - 视觉高度按字号在 32–44dp 之间取紧凑值，不把字号缩到不可读；
/// - 外层固定 44dp 槽高，文字的打开动作与移除按钮都保留至少 44dp 触控区；
/// - 任务名单行呈现；放不下时由共用 [OverflowText] 自动滚动并支持按住横向拖动，
///   不缩字号、不以省略号为唯一手段；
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

    // 文字不缩小：紧凑感来自减少上下留白与装饰高度，而不是压小字号。
    final double lineHeight =
        MediaQuery.textScalerOf(context).scale(text.nav.fontSize ?? 14) *
        (text.nav.height ?? 1.2);
    final double visualHeight = (lineHeight + 10).clamp(
      32.0,
      JournalLayout.referenceTagSlotHeight,
    );

    return Semantics(
      container: true,
      label: '引用任务：${reference.title}',
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: SizedBox(
          height: JournalLayout.referenceTagSlotHeight,
          child: Stack(
            children: <Widget>[
              Positioned(
                left: 0,
                right: 0,
                top: (JournalLayout.referenceTagSlotHeight - visualHeight) / 2,
                height: visualHeight,
                child: DecoratedBox(
                  key: ValueKey<String>(
                    'journal-reference-pill-${reference.taskId}',
                  ),
                  decoration: BoxDecoration(
                    color: colors.butter.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Flexible(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: onOpenTask,
                      child: SizedBox(
                        height: JournalLayout.referenceTagSlotHeight,
                        child: Padding(
                          padding: const EdgeInsets.only(left: 10, right: 2),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            widthFactor: 1,
                            child: OverflowText(
                              reference.title,
                              style: text.nav,
                              semanticsLabel: '引用任务 ${reference.title}',
                            ),
                          ),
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
                    color: colors.inkMuted,
                    size: 16,
                    hitSize: JournalLayout.referenceTagSlotHeight,
                  ),
                ],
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
/// 单个 Tag 有最大宽度，长标题只在 Tag 内横向滚动；整块 Tag 云**固定高度**，
/// 不随引用条数撑高或收缩。引用很多时区内在真实滚动视图中上下滑动，
/// 不把正文编辑卡和保存动作挤出首屏。
///
/// 该区域用 [IndependentScrollRegion] 标记：只要区内确有滚动余量，从它内部
/// 开始的纵向拖动就整次归它，不会同时带动整页或触发下拉刷新。
class JournalReferenceTagCloud extends StatefulWidget {
  const JournalReferenceTagCloud({
    super.key,
    required this.references,
    required this.onRemove,
    this.onOpenTask,
    this.height,
    this.maxHeight = JournalLayout.referenceTagAreaMaxHeight,
    this.maxTagWidth = JournalLayout.referenceTagMaxWidth,
  });

  final List<JournalTaskRef> references;
  final ValueChanged<String> onRemove;
  final ValueChanged<String>? onOpenTask;

  /// 显式固定运行高度；为空时使用兼容参数 [maxHeight]。
  final double? height;

  /// 兼容参数：未给 [height] 时作为固定运行高度，而不是“最多这么高”。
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
    final double viewportHeight = widget.height ?? widget.maxHeight;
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
          child: SizedBox(
            height: viewportHeight,
            child: IndependentScrollRegion(
              child: OverflowEdgeFade(
                axis: Axis.vertical,
                controller: _scroll,
                fadeExtent: 18,
                hint: OverflowHint.edgeFadeOnDemand,
                // 使用标准 sliver viewport，让刷新仲裁读得到真实的滚动位置；
                // SingleChildScrollView 的私有 viewport 不继承 RenderViewportBase。
                child: CustomScrollView(
                  key: const Key('journal-reference-tags-scroll'),
                  controller: _scroll,
                  primary: false,
                  physics: const ClampingScrollPhysics(),
                  slivers: <Widget>[
                    SliverToBoxAdapter(
                      child: Wrap(
                        spacing: AppSpace.xs,
                        // Tag 槽自带上下留白，行距直接由 44dp 槽高给出。
                        runSpacing: 0,
                        children: <Widget>[
                          for (final JournalTaskRef reference
                              in widget.references)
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
                  ],
                ),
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
///
/// 空态与有引用时占**同一固定高度**：空态用友好说明填满，不新增按钮；
/// 有引用时在固定高度视口内上下滚动，区域高度不随条数变化。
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
    final AppColors colors = AppTheme.colors(context);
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
          SizedBox(
            key: const Key('journal-reference-empty'),
            height: JournalLayout.referenceAreaHeight,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpace.sm,
                  vertical: AppSpace.xs,
                ),
                child: Text(
                  '尚未引用任务',
                  textAlign: TextAlign.center,
                  style: text.dense.copyWith(color: colors.inkMuted),
                ),
              ),
            ),
          )
        else
          JournalReferenceTagCloud(
            height: JournalLayout.referenceAreaHeight,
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
