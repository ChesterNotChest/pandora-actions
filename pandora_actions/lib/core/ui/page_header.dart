import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'paper_icon.dart';
import 'cheerful_art.dart';
import 'paper_icon_button.dart';

/// 页眉中的一个页级动作。
///
/// 动作集合**只来自页面已定义的业务**：不编造功能、不保留占位，
/// 也**不包含刷新** —— 刷新统一由下拉手势执行。
@immutable
class HeaderAction {
  const HeaderAction({
    required this.glyph,
    required this.semanticLabel,
    this.label,
    this.tooltip,
    this.onPressed,
    this.enabled = true,
    this.isContext = false,
  });

  /// 由业务上下文（具体任务名、阅读对象、常驻日期等）生成的纯文本书签。
  ///
  /// 它不是栏目名，也不是「任务详情」这类页面类型标题；仅用于需要常驻标识的场景。
  factory HeaderAction.context(String text) => HeaderAction(
    glyph: PaperGlyph.info,
    semanticLabel: text,
    onPressed: null,
    enabled: false,
    isContext: true,
  );

  final PaperGlyph glyph;

  /// 准确的无障碍名称。
  final String semanticLabel;

  /// 按钮底部的可见短标签；为空时只显示图标。
  ///
  /// 只在页眉开启 [PageHeader.showActionLabels] 时呈现，典型值为「返回」。
  final String? label;

  /// 图形含义不明确时提供的、可发现的简短文字说明。
  final String? tooltip;

  final VoidCallback? onPressed;
  final bool enabled;

  /// 是否是纯上下文（不可操作，只承载具体名称或日期）。
  final bool isContext;
}

/// 员工端页眉。
///
/// - 仅承载必要返回导航、已确认需常驻的业务上下文与页级动作；
/// - **不**重复显示「主页」「我的」「任务详情」等栏目或页面类型标题，
///   classic不以栏目图标或标志填空；cheerful可在独立留白槽位放无语义装饰；
/// - **不**提供刷新图标、刷新文字或把刷新藏进更多菜单；
/// - 沿用页面纸面底色，无底部分割线、栏框或投影；
/// - 没有上下文或动作时仍保留**标准高度的真实页眉区域**，只留纸面留白，
///   不再压缩成 4 / 0（页眉是页面结构，不是有内容才出现的装饰）。
class PageHeader extends StatelessWidget implements PreferredSizeWidget {
  const PageHeader({
    super.key,
    this.contextLabel,
    this.contextWidget,
    this.showBack = false,
    this.onBack,
    this.leadingAction,
    this.actions = const <HeaderAction>[],
    this.bottom,
    this.bottomHeight = 56,
    this.automaticallyImplyLeading = true,
    this.denseWhenEmpty = true,
    this.showCheerfulArt = true,
    this.showActionLabels = true,
    this.backLabel = '返回',
  }) : assert(contextLabel == null || contextWidget == null);

  /// 页眉内容区的稳定高度（不含状态栏安全区）。
  ///
  /// 52 是页眉内图标动作（48 命中范围）与一行上下文共用的标准触点档位；
  /// 另加 [AppSpace.xs] 的顶部留白。空页眉与有内容页眉使用同一高度，
  /// 数据从加载到就绪时不会因页眉高度变化而跳动。
  static const double contentHeight = 52;

  /// 页眉的标准总高度（不含状态栏安全区）。
  static const double standardHeight = contentHeight + AppSpace.xs;

  /// 具体任务名称、阅读对象或常驻日期等业务上下文；
  /// 不是「任务详情」这类页面类型标题。
  final String? contextLabel;

  /// 已确认的交互上下文，例如日历的年月选择与翻月动作。
  /// 使用正常页眉高度，不在正文重复绘制一条工具栏。
  final Widget? contextWidget;

  /// 仅按进入路径保留的必要返回导航。
  final bool showBack;

  final VoidCallback? onBack;

  /// Explicit return action retains its original semantics and callback.
  final HeaderAction? leadingAction;

  /// 页级动作（页面已定义业务的那些）。
  final List<HeaderAction> actions;

  /// 已确认需要固定在页眉下方的补充内容。
  ///
  /// 月视图的年月选择与翻月使用 [contextWidget]，不在此处重复绘制。
  /// 给出高度以便页眉上报 [preferredSize]。
  final Widget? bottom;

  /// [bottom] 的高度，用于计算 [preferredSize]。
  final double bottomHeight;

  final bool automaticallyImplyLeading;

  /// 是否在页眉图标动作下方显示一行小字。
  ///
  /// 页眉仍保持 [standardHeight]，小字与图标共用 48 的命中范围，不额外
  /// 增高。默认开启，现有页面均显示；如未来确有同屏重名，须在页面规格
  /// 说明原因，不得静默退回纯图标。
  final bool showActionLabels;

  /// 返回动作的可见小字；仅在 [showActionLabels] 为真时显示。
  ///
  /// 个别页面已有正文「返回」动作时可用「上一页」等短标签避免同屏重名。
  final String backLabel;

  /// 兼容旧调用保留；**不再控制高度**。
  ///
  /// 空页眉同样保留 [standardHeight]，不允许收成 4 / 0。旧页面若显式传
  /// `false` 也不会改变高度；不要再用它表达「移除页眉」。
  final bool denseWhenEmpty;
  final bool showCheerfulArt;

  /// 页眉永不提供刷新动作（供集成断言）。
  static const bool exposesRefreshAction = false;

  @override
  Size get preferredSize =>
      Size.fromHeight(standardHeight + (bottom == null ? 0 : bottomHeight));

  bool get _isEmpty =>
      contextWidget == null &&
      (contextLabel == null || contextLabel!.trim().isEmpty) &&
      actions.isEmpty &&
      !showBack &&
      leadingAction == null;

  /// 页眉动作的可见短标签。
  ///
  /// 优先使用动作显式给出的 [HeaderAction.label]；没有时只在 tooltip 或
  /// 无障碍名称本身就是两到四个字的动作词时沿用，避免把整句说明塞进
  /// 48 像素宽的按钮底部。日历等页面的长动作可由所属页面补短标签。
  static String? _labelFor(HeaderAction action) {
    final String? explicit = action.label?.trim();
    if (explicit != null && explicit.isNotEmpty) return explicit;
    for (final String? candidate in <String?>[
      action.tooltip,
      action.semanticLabel,
    ]) {
      final String text = candidate?.trim() ?? '';
      if (text.isEmpty || text.runes.length > 4) continue;
      if (text.contains('：') ||
          text.contains(':') ||
          text.contains('，') ||
          text.contains(',')) {
        continue;
      }
      return text;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    final bool actionLabels =
        showActionLabels && !CheerfulSkin.enabled(context);
    final bool hasLabel =
        contextLabel != null && contextLabel!.trim().isNotEmpty;

    final List<Widget> leading = <Widget>[
      if (leadingAction case final action?)
        PaperIconButton(
          glyph: action.glyph,
          semanticLabel: action.semanticLabel,
          tooltip: action.tooltip,
          enabled: action.enabled,
          onPressed: action.onPressed,
        )
      else if (showBack)
        PaperIconButton(
          glyph: PaperGlyph.back,
          semanticLabel: '返回',
          label: actionLabels ? backLabel : null,
          tooltip: '返回上一页',
          onPressed: onBack ?? () => Navigator.of(context).maybePop(),
        )
      else if (automaticallyImplyLeading &&
          Navigator.of(context).canPop() &&
          !_isEmpty)
        PaperIconButton(
          glyph: PaperGlyph.back,
          semanticLabel: '返回',
          label: actionLabels ? backLabel : null,
          tooltip: '返回上一页',
          onPressed: () => Navigator.of(context).maybePop(),
        ),
    ];

    final Widget content = LayoutBuilder(
      builder: (context, constraints) {
        final showArt =
            showCheerfulArt &&
            CheerfulSkin.enabled(context) &&
            constraints.maxWidth >= 352 &&
            MediaQuery.textScalerOf(context).scale(1) <= 1.3 &&
            contextWidget == null &&
            !actions.any((action) => action.isContext) &&
            actions.length <= 2;
        return Row(
          children: <Widget>[
            ...leading,
            if (contextWidget != null)
              Expanded(child: contextWidget!)
            else if (hasLabel)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(
                    left: AppSpace.xxs,
                    right: AppSpace.xs,
                  ),
                  child: Semantics(
                    header: true,
                    child: Text(
                      contextLabel!,
                      style: text.body.copyWith(fontWeight: FontWeight.w600),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              )
            else
              const Spacer(),
            if (showArt)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 8),
                child: CheerfulArt(
                  key: ValueKey('cheerful-header-art'),
                  size: Size(48, 36),
                ),
              ),
            for (final HeaderAction action in actions)
              if (action.isContext)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs),
                  child: Center(
                    child: Text(action.semanticLabel, style: text.dense),
                  ),
                )
              else
                PaperIconButton(
                  glyph: action.glyph,
                  semanticLabel: action.semanticLabel,
                  label: actionLabels ? _labelFor(action) : null,
                  tooltip: action.tooltip,
                  enabled: action.enabled,
                  onPressed: action.onPressed,
                ),
          ],
        );
      },
    );

    return Material(
      // 页眉与页面共用纸面底色：无底部分割线、独立栏框或投影。
      color: CheerfulSkin.enabled(context) || colors.isFieldLight
          ? Colors.transparent
          : colors.paper,
      elevation: 0,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: EdgeInsets.only(
            left: AppSpace.xxs,
            right: AppSpace.xxs,
            top: AppSpace.xs,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              SizedBox(height: contentHeight, child: content),
              ?bottom,
            ],
          ),
        ),
      ),
    );
  }
}
