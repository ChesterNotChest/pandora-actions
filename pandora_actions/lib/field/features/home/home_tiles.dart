/// 主页四区内的条目呈现。
///
/// 全部条目都**只读**：任务项点击进入完整详情页，日志摘要点击进入只读全文，
/// 目标只展示不提供编辑（本次不新增目标详情页）。页面内不就地展开、不弹窗、
/// 不出现编辑控件。
///
/// 首页局部例外：任务标题、目标原文与日志正文允许自然换行，不再依赖单行
/// 横向自动滚动；任务标题最多两行、超出明确省略并可在详情查看全文，目标原文
/// 完整换行，今天的日志完整换行并由日志区独立滚动。任务着色仍统一使用
/// [AppColors.taskTint] 与 [TaskColor]，不复制配色或另建状态表达。
library;

import 'package:flutter/material.dart';

import '../annotations/tag_labels.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/paper_ui.dart';
import 'home_models.dart';

/// 左上：一条公司目标（管理端配置的进行中目标，按配置顺序）。
///
/// 目标没有详情页，因此这里不截断原文：文本可完整换行，放不下时由所在区
/// 独立纵向滚动查看。每条目标只用一个圆角描边框分隔：使用统一
/// [AppRadius.chipBorder]、[AppStroke.hair] 与主题轻线，不新增底色，也不把
/// 整条目标做成可点击卡片。
class HomeGoalTile extends StatelessWidget {
  const HomeGoalTile({
    super.key,
    required this.goal,
    this.summary = false,
    this.contentPadding = const EdgeInsets.symmetric(
      horizontal: AppSpace.xs,
      vertical: AppSpace.xxs,
    ),
  });
  final EdgeInsetsGeometry contentPadding;

  /// 首页摘要卡内的单条预览：33 高、仅描边、基线 22。
  final bool summary;

  final HomeGoalSummary goal;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);

    if (summary) {
      final HomePalette palette = HomePalette.of(context);
      final double scale = MediaQuery.textScalerOf(context)
          .scale(1)
          .clamp(1.0, 1.3);
      // 三行压缩预览：单行 20 高、字号 12.5、基线 15，仍只描边不填充。
      return DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8 * scale),
          border: Border.all(
            color: palette.taskPreviewBorder,
            width: HomePalette.previewBorderWidth,
          ),
        ),
        child: Stack(
          children: <Widget>[
            Positioned(
              left: 8 * scale,
              top: 0,
              right: 5 * scale,
              child: Baseline(
                baseline: 15 * scale,
                baselineType: TextBaseline.alphabetic,
                child: Text(
                  goal.text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 12.5,
                    height: 1,
                    fontWeight: FontWeight.w400,
                    color: palette.ink,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: AppRadius.chipBorder,
          border: Border.all(color: colors.hairline, width: AppStroke.hair),
        ),
        child: Padding(
          padding: contentPadding,
          child: Text(
            goal.text,
            style: text.dense.copyWith(color: colors.ink),
            // 目标无详情：完整换行，不能用省略号丢失原文。
            softWrap: true,
          ),
        ),
      ),
    );
  }
}

/// 事件纪展开详情页的一条目标：带序号，超过两行时默认折叠并可展开/收起。
///
/// 序号只用于呈现，不写回原文或服务端数据；单条不超过两行时不出现切换控件。
/// 展开页有插画背景，每条目标采用当前主题内容表面 70% 不透明度，保留原色系
/// 与插画可见性；正文与展开/收起动作按该最终合成底色取可读前景。
class NumberedGoalTile extends StatefulWidget {
  const NumberedGoalTile({
    super.key,
    required this.goal,
    required this.ordinal,
    this.contentPadding = const EdgeInsets.all(AppSpace.xs),
  });

  /// 条目底色：当前主题内容表面 70% 不透明度，透出页面插画。
  static Color background(BuildContext context) =>
      AppTheme.colors(context).surface.withValues(alpha: .70);

  /// 叠在页面纸色上的实际最终底色，供文字对比计算与测试复核。
  static Color resolvedBackground(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    return Color.alphaBlend(
      colors.surface.withValues(alpha: .70),
      colors.paper,
    );
  }

  final HomeGoalSummary goal;

  /// 从 1 开始的显示序号，按配置顺序生成。
  final int ordinal;

  final EdgeInsetsGeometry contentPadding;

  @override
  State<NumberedGoalTile> createState() => _NumberedGoalTileState();
}

class _NumberedGoalTileState extends State<NumberedGoalTile> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    final Color fill = NumberedGoalTile.background(context);
    final Color resolvedFill = NumberedGoalTile.resolvedBackground(context);
    final Color ink = AppColors.readableInk(resolvedFill, colors.ink);
    final Color actionInk = AppColors.readableInk(
      resolvedFill,
      colors.inkMuted,
    );
    final TextStyle style = text.dense.copyWith(color: ink);
    final String prefix = '${widget.ordinal}. ';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: fill,
          borderRadius: AppRadius.chipBorder,
          border: Border.all(color: colors.hairline, width: AppStroke.hair),
        ),
        child: Padding(
          padding: widget.contentPadding,
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              // 先按两行试排：不超过两行就不提供展开控件，避免无意义切换。
              final TextPainter painter = TextPainter(
                text: TextSpan(
                  text: '$prefix${widget.goal.text}',
                  style: style,
                ),
                maxLines: 2,
                textDirection: Directionality.of(context),
                textScaler: MediaQuery.textScalerOf(context),
              )..layout(maxWidth: constraints.maxWidth);
              final bool overflows = painter.didExceedMaxLines;
              painter.dispose();

              final bool collapsed = overflows && !_expanded;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text.rich(
                    TextSpan(
                      children: <InlineSpan>[
                        TextSpan(
                          text: prefix,
                          style: style.copyWith(fontWeight: FontWeight.w600),
                        ),
                        TextSpan(text: widget.goal.text, style: style),
                      ],
                    ),
                    maxLines: collapsed ? 2 : null,
                    softWrap: true,
                    overflow: collapsed
                        ? TextOverflow.ellipsis
                        : TextOverflow.clip,
                  ),
                  if (overflows)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: () => setState(() => _expanded = !_expanded),
                        style: TextButton.styleFrom(
                          minimumSize: Size.zero,
                          padding: const EdgeInsets.only(top: AppSpace.xxs),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          foregroundColor: actionInk,
                          textStyle: text.dense,
                        ),
                        child: Text(_expanded ? '收起' : '展开全文'),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// 右上与左下：一条任务摘要（名称 + 真实状态；点击进入完整详情）。
///
/// 两区共用同一呈现：右上为本人有效关联、进行中且今天/未来到期的任务；
/// 左下为本人保存的「个人十大任务」手选名单中仅进行中的条目。取数口径由各自
/// repository 方法负责，本控件只呈现。
/// 四种状态都不显示可见状态字；真实状态由任务行底色与完整无障碍语义承载。
/// 任务名称最多两行，超出以省略号明确表示，完整名称在详情页可读。
class HomeTaskTile extends StatelessWidget {
  const HomeTaskTile({
    super.key,
    required this.task,
    required this.onOpen,
    this.preview = false,
    this.expanded = false,
    this.compactPreview = false,
    this.contentPadding = const EdgeInsets.symmetric(
      horizontal: AppSpace.xxs,
      vertical: AppSpace.xs,
    ),
  });
  final EdgeInsetsGeometry contentPadding;
  final bool preview;
  final bool expanded;

  /// 首页顶部 1/6 摘要条使用单行紧凑卡，避免日期把卡片撑到预览区外。
  final bool compactPreview;

  final HomeTaskSummary task;

  /// 打开该任务的**完整详情页**（不在主页内展开）。
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    final DateTime? dueAt = task.dueAt;
    if (compactPreview) {
      final HomePalette palette = HomePalette.of(context);
      final double scale = MediaQuery.textScalerOf(context)
          .scale(1)
          .clamp(1.0, 1.3);
      final bool validTag =
          task.tagColorHex != null &&
          RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(task.tagColorHex!);
      final Color fill = validTag
          ? colors.tagTint(task.tagColorHex)
          : palette.taskPreviewNoTag;
      final Color titleInk = validTag
          ? AppColors.readableInk(fill, palette.ink)
          : palette.ink;
      final Color statusInk = validTag
          ? AppColors.readableInk(fill, palette.taskPreviewInk)
          : palette.taskPreviewInk;
      return Semantics(
        label: '${task.title}，${TaskColor.accessibleLabel(task.status)}',
        hint: '展开任务看板',
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(8 * scale),
          ),
          child: Stack(
            children: <Widget>[
              Positioned(
                left: 6 * scale,
                top: 5 * scale,
                child: PaperIcon(
                  switch (task.status) {
                    TaskStatus.toBeClosed => PaperGlyph.warning,
                    TaskStatus.pendingReview => PaperGlyph.warning,
                    TaskStatus.rejected => PaperGlyph.close,
                    TaskStatus.ongoing => PaperGlyph.edit,
                    TaskStatus.closed => PaperGlyph.check,
                  },
                  size: 10 * scale,
                  color: statusInk,
                ),
              ),
              Positioned(
                left: 17 * scale,
                top: 0,
                right: 5 * scale,
                child: Baseline(
                  baseline: 15 * scale,
                  baselineType: TextBaseline.alphabetic,
                  child: Text(
                    task.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: AppTheme.fontFamily,
                      fontSize: 12.5,
                      height: 1,
                      fontWeight: FontWeight.w400,
                      color: titleInk,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }
    final Color fill = colors.tagTint(task.tagColorHex);
    final Color ink = AppColors.readableInk(fill, colors.ink);
    final Color mutedInk = AppColors.readableInk(fill, colors.inkMuted);
    return Semantics(
      button: !preview,
      label: '${task.title}，${TaskColor.accessibleLabel(task.status)}',
      hint: preview ? '展开任务板块' : '打开任务完整详情',
      child: Material(
        // 主体按标签取色；展开卡片独立显示状态，四格预览保持紧凑。
        color: fill,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.chipBorder,
          side: BorderSide(color: colors.hairline, width: AppStroke.hair),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onOpen,
          child: ConstrainedBox(
            // 只保证触控与内容呼吸，不是原版卡片的固定高度；标题变长时自然增高。
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              // 默认使用预览的紧凑值，展开页单独传入更宽松的内边距。
              padding: contentPadding,
              child: expanded
                  ? _ExpandedTaskSummary(task: task, background: fill)
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Align(
                          alignment: Alignment.centerLeft,
                          child: PaperIcon(
                            switch (task.status) {
                              TaskStatus.toBeClosed => PaperGlyph.warning,
                              TaskStatus.pendingReview => PaperGlyph.warning,
                              TaskStatus.rejected => PaperGlyph.close,
                              TaskStatus.ongoing => PaperGlyph.edit,
                              TaskStatus.closed => PaperGlyph.check,
                            },
                            size: 14,
                            color: ink,
                          ),
                        ),
                        Text(
                          task.title,
                          style: text.dense.copyWith(
                            color: ink,
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (dueAt != null) ...<Widget>[
                          const SizedBox(height: AppSpace.xxs),
                          Text(
                            // 既有日粒度格式；次要色不抢名称层级，仍完整可读。
                            AppDate.day(dueAt),
                            style: text.dense.copyWith(color: mutedInk),
                          ),
                        ],
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ExpandedTaskSummary extends StatelessWidget {
  const _ExpandedTaskSummary({required this.task, required this.background});
  final HomeTaskSummary task;

  /// 父级任务卡最终标签底色；内部仍按各自的最终底色二次取前景色。
  final Color background;

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.colors(context);
    final text = AppTheme.text(context);
    final ink = AppColors.readableInk(background, colors.ink);
    final mutedInk = AppColors.readableInk(background, colors.inkMuted);
    final statusFill = Color.alphaBlend(
      colors.surface.withValues(alpha: .75),
      background,
    );
    final statusInk = AppColors.readableInk(statusFill, colors.ink);
    final glyph = switch (task.status) {
      TaskStatus.toBeClosed => PaperGlyph.warning,
      TaskStatus.pendingReview => PaperGlyph.warning,
      TaskStatus.rejected => PaperGlyph.close,
      TaskStatus.ongoing => PaperGlyph.edit,
      TaskStatus.closed => PaperGlyph.check,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: PaperIcon(glyph, size: 16, color: ink),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                task.title,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: text.dense.copyWith(
                  color: ink,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: PaperIcon(
                PaperGlyph.chevronRight,
                size: 16,
                color: mutedInk,
              ),
            ),
          ],
        ),
        TagLabels(tags: task.tags, background: background),
        const SizedBox(height: 12),
        Wrap(
          spacing: 12,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: colors.surface.withValues(alpha: .75),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                TaskColor.accessibleLabel(task.status),
                style: text.dense.copyWith(color: statusInk),
              ),
            ),
            if (task.dueAt != null)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  PaperIcon(PaperGlyph.calendar, size: 14, color: mutedInk),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      '截止 ${AppDate.day(task.dueAt!)}',
                      style: text.dense.copyWith(color: mutedInk),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ],
    );
  }
}
