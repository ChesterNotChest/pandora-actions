/// 首页顶部公司摘要卡：固定 126 高，分为左右两区。
///
/// 两区共享一张卡面，但读取、空/失败/权限状态与重试保持独立。任务预览优先
/// 使用真实首标签原色；无有效标签时才使用首页局部 #E6EAE6。
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/cheerful_art.dart';
import 'home_controller.dart';
import 'home_models.dart';
import 'home_tiles.dart';

/// 顶部公司摘要条：公司目标 | 公司十大重要事项。
class HomeSummaryStrip extends StatelessWidget {
  const HomeSummaryStrip({super.key, required this.controller, this.onExpand});

  static const Key goalsDividerKey = Key('field-home-goals-company-divider');

  /// 每区最多预览条数：多余条目折叠为 `+n`。
  static const int previewLimit = 3;

  final FieldHomeController controller;
  final ValueChanged<HomeSectionId>? onExpand;

  @override
  Widget build(BuildContext context) {
    final HomePalette palette = HomePalette.of(context);
    final double scale = MediaQuery.textScalerOf(context)
        .scale(1)
        .clamp(1.0, 1.3);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius: BorderRadius.circular(23 * scale),
        border: Border.all(color: palette.cardBorder, width: AppStroke.hair),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(23 * scale),
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final double width = constraints.maxWidth;
            final double dividerX = width * 174 / 358;
            return Stack(
              clipBehavior: Clip.none,
              children: <Widget>[
                Positioned(
                  left: 0,
                  top: 0,
                  bottom: 0,
                  width: dividerX,
                  child: _cell(context, HomeSectionId.companyGoals),
                ),
                Positioned(
                  left: dividerX,
                  top: 0,
                  bottom: 0,
                  right: 0,
                  child: _cell(context, HomeSectionId.companyTasks),
                ),
                Positioned(
                  left: dividerX,
                  top: 16 * scale,
                  height: 94 * scale,
                  child: Container(
                    key: goalsDividerKey,
                    width: AppStroke.hair,
                    color: palette.rule,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _cell(BuildContext context, HomeSectionId id) => HomeSectionCard(
    key: HomeSectionCard.keyFor(id),
    section: id,
    state: controller.stateOf(id),
    items: _itemsOf(id),
    onOpen: onExpand == null ? null : () => onExpand!(id),
    onRetry: () => controller.retry(id),
    compact: true,
  );

  List<Widget> _itemsOf(HomeSectionId id) {
    switch (id) {
      case HomeSectionId.companyGoals:
        return <Widget>[
          for (final HomeGoalSummary goal in controller.companyGoals.items)
            HomeGoalTile(goal: goal, summary: true),
        ];
      case HomeSectionId.companyTasks:
        return <Widget>[
          for (final HomeTaskSummary task in controller.companyTasks.items)
            HomeTaskTile(
              task: task,
              onOpen: () {},
              preview: true,
              compactPreview: true,
            ),
        ];
    }
  }
}

/// 一个固定公司摘要格：标题 + 该区读取状态 + 单条预览/准确 `+n`。
class HomeSectionCard extends StatelessWidget {
  const HomeSectionCard({
    super.key,
    required this.section,
    required this.state,
    required this.items,
    required this.onRetry,
    this.onRefreshAll,
    this.onOpen,
    this.compact = false,
  });

  final HomeSectionId section;
  final VoidCallback? onOpen;
  final HomeSectionState<Object?> state;
  final List<Widget> items;
  final Future<void> Function() onRetry;
  final VoidCallback? onRefreshAll;
  final bool compact;

  static ValueKey<String> keyFor(HomeSectionId id) =>
      ValueKey<String>('field-home-section-${id.name}');

  @override
  Widget build(BuildContext context) {
    final HomePalette palette = HomePalette.of(context);
    final double scale = MediaQuery.textScalerOf(context)
        .scale(1)
        .clamp(1.0, 1.3);
    final bool left = section == HomeSectionId.companyGoals;
    return Semantics(
      label: '展开${section.title}',
      button: onOpen != null,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onOpen,
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              final double inset = (left ? 16 : 15) * scale;
              final double previewWidth = (constraints.maxWidth - 2 * inset)
                  .clamp(0.0, 9999.0);
              return Stack(
                clipBehavior: Clip.none,
                children: <Widget>[
                  if (CheerfulSkin.enabled(context) &&
                      MediaQuery.sizeOf(context).width >= 360 &&
                      MediaQuery.textScalerOf(context).scale(1) <= 1.3 &&
                      state.status == HomeSectionStatus.ready &&
                      !state.refreshFailed &&
                      items.length <= 2)
                    Positioned(
                      right: inset,
                      bottom: 8,
                      child: CheerfulArt(
                        key: ValueKey('home-preview-art-${section.name}'),
                        size: const Size(32, 24),
                        motif: left
                            ? CheerfulMotif.journal
                            : CheerfulMotif.checklist,
                      ),
                    ),
                  Positioned(
                    left: inset,
                    top: 0,
                    right: inset,
                    child: Baseline(
                      baseline: 28 * scale,
                      baselineType: TextBaseline.alphabetic,
                      child: Semantics(
                        header: true,
                        child: Text(
                          section.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: AppTheme.fontFamily,
                            fontSize: 17,
                            height: 1,
                            fontWeight: FontWeight.w600,
                            color: palette.ink,
                          ),
                        ),
                      ),
                    ),
                  ),
                  // 三行压缩预览：标题基线以下到 `+n` 之上，每行 20 高、单行省略。
                  Positioned(
                    left: inset,
                    top: _rowsTop * scale,
                    width: previewWidth,
                    height: _rowsHeight * scale,
                    child: _preview(context, palette, scale, items),
                  ),
                  if (state.status == HomeSectionStatus.ready &&
                      items.length > HomeSummaryStrip.previewLimit)
                    Positioned(
                      top: 100 * scale,
                      right: constraints.maxWidth - inset - previewWidth,
                      height: 18 * scale,
                      child: Text(
                        '+${items.length - HomeSummaryStrip.previewLimit}',
                        key: const Key('home-overflow-label'),
                        maxLines: 1,
                        style: TextStyle(
                          fontFamily: AppTheme.fontFamily,
                          fontSize: 12,
                          height: 1,
                          fontWeight: FontWeight.w600,
                          color: palette.inkMuted,
                        ),
                      ),
                    ),
                  if (state.status == HomeSectionStatus.ready &&
                      state.refreshFailed)
                    Positioned(
                      top: 102 * scale,
                      left: inset,
                      height: 18 * scale,
                      right: constraints.maxWidth - inset - previewWidth + 32,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => unawaited(onRetry()),
                        child: Text(
                          '刷新失败 · 重试',
                          maxLines: 1,
                          overflow: TextOverflow.clip,
                          style: TextStyle(
                            fontFamily: AppTheme.fontFamily,
                            fontSize: 11,
                            height: 18 / 11,
                            color: AppTheme.colors(context).danger,
                          ),
                        ),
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

  /// 预览区起点与高度（卡内坐标）：标题基线 28 之下留 6，三行 20 加两处 1 的间隙。
  static const double _rowsTop = 34;
  static const double _rowsHeight = 62;
  static const double _rowHeight = 20;
  static const double _rowGap = 1;

  Widget _preview(
    BuildContext context,
    HomePalette palette,
    double scale,
    List<Widget> items,
  ) {
    switch (state.status) {
      case HomeSectionStatus.idle:
      case HomeSectionStatus.loading:
        return Align(
          alignment: Alignment.topLeft,
          child: _loading(context, palette),
        );
      case HomeSectionStatus.empty:
        return _message(section.emptyMessage, palette.inkMuted, maxLines: 3);
      case HomeSectionStatus.denied:
        return _message(
          state.errorMessage ?? '没有查看权限。',
          palette.inkMuted,
          maxLines: 3,
        );
      case HomeSectionStatus.failed:
        return Align(
          alignment: Alignment.topLeft,
          child: _failed(context, palette, scale),
        );
      case HomeSectionStatus.ready:
        if (items.isEmpty) {
          return _message(section.emptyMessage, palette.inkMuted, maxLines: 3);
        }
        final int count = math.min(items.length, HomeSummaryStrip.previewLimit);
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            for (int i = 0; i < count; i++) ...<Widget>[
              if (i > 0) const SizedBox(height: _rowGap),
              SizedBox(height: _rowHeight, child: items[i]),
            ],
          ],
        );
    }
  }

  Widget _loading(BuildContext context, HomePalette palette) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 14,
            height: 14,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: palette.inkMuted,
            ),
          ),
          SizedBox(width: 6),
          Expanded(
            child: Text(
              '正在读取',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: AppTheme.fontFamily,
                fontSize: 12,
                height: 1,
                color: palette.inkMuted,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _message(String text, Color color, {required int maxLines}) {
    return Align(
      alignment: Alignment.topLeft,
      child: Text(
        text,
        maxLines: maxLines,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontFamily: AppTheme.fontFamily,
          fontSize: 12,
          height: 1.35,
          color: color,
        ),
      ),
    );
  }

  Widget _failed(BuildContext context, HomePalette palette, double scale) {
    final TextStyle style = TextStyle(
      fontFamily: AppTheme.fontFamily,
      fontSize: 11.5,
      height: 1.3,
      color: AppTheme.colors(context).danger,
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        Expanded(
          child: Text(
            '${section.failureTitle}：${state.errorMessage ?? '请稍后重试。'}',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: style,
          ),
        ),
        TextButton(
          style: TextButton.styleFrom(
            minimumSize: const Size(0, 24),
            padding: const EdgeInsets.symmetric(horizontal: 4),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            visualDensity: VisualDensity.compact,
          ),
          onPressed: () => unawaited(onRetry()),
          child: Text(
            '重新读取',
            style: TextStyle(
              fontFamily: AppTheme.fontFamily,
              fontSize: 11.5,
              color: palette.ink,
            ),
          ),
        ),
      ],
    );
  }
}
