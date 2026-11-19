import 'package:flutter/material.dart';

import 'package:pandora_actions/core/theme/app_theme.dart';

import 'annotation_repository.dart';

/// Read-only labels from the resource response, in selection order.
class TagLabels extends StatelessWidget {
  const TagLabels({
    super.key,
    required this.tags,
    this.compact = false,
    this.background,
  });
  final List<TagLabel> tags;

  /// 密集数据场景（任务列表）使用的紧凑尺寸：字号、内边距、圆点与间距一起收紧。
  ///
  /// 默认 `false` 保持首页、日历、日志和详情等处的既有标签尺寸。
  final bool compact;

  /// 标签胶囊所叠加的父级最终底色；为空时沿用所在页面的文字样式。
  ///
  /// 传入后按「标签原色 12% 叠加父级底色」的实际合成色计算文字对比度，
  /// 不把主题主文字色误当作胶囊底色。圆点与描边仍保留标签原色。
  final Color? background;

  @override
  Widget build(BuildContext context) {
    final _TagLabelMetrics metrics = _TagLabelMetrics.of(
      context,
      compact: compact,
    );
    final Color preferredInk = AppTheme.colors(context).ink;
    return Wrap(
      spacing: metrics.spacing,
      runSpacing: metrics.runSpacing,
      children: [
        for (final tag in tags)
          Builder(
            builder: (BuildContext context) {
              final Color tagColor = _color(tag.hex);
              final Color pillFill = background == null
                  ? tagColor.withValues(alpha: .12)
                  : Color.alphaBlend(
                      tagColor.withValues(alpha: .12),
                      background!,
                    );
              final TextStyle? textStyle = background == null
                  ? metrics.textStyle
                  : (metrics.textStyle ?? const TextStyle()).copyWith(
                      color: AppColors.readableInk(pillFill, preferredInk),
                    );
              return Container(
                padding: metrics.padding,
                decoration: BoxDecoration(
                  color: tagColor.withValues(alpha: .12),
                  borderRadius: AppRadius.chipBorder,
                  border: Border.all(color: tagColor.withValues(alpha: .5)),
                ),
                child: Text.rich(
                  TextSpan(
                    children: [
                      WidgetSpan(
                        alignment: PlaceholderAlignment.middle,
                        child: Padding(
                          padding: EdgeInsets.only(right: metrics.iconGap),
                          child: Icon(
                            Icons.circle,
                            size: metrics.iconSize,
                            color: tagColor,
                          ),
                        ),
                      ),
                      TextSpan(text: tag.content),
                    ],
                  ),
                  style: textStyle,
                ),
              );
            },
          ),
      ],
    );
  }

  static Color _color(String hex) =>
      Color(int.parse('FF${hex.substring(1)}', radix: 16));
}

/// 标签胶囊的尺寸组合；默认一组与紧凑一组都只在这里维护。
class _TagLabelMetrics {
  const _TagLabelMetrics({
    this.textStyle,
    required this.spacing,
    required this.runSpacing,
    required this.padding,
    required this.iconSize,
    required this.iconGap,
  });

  factory _TagLabelMetrics.of(BuildContext context, {required bool compact}) {
    if (!compact) {
      return const _TagLabelMetrics(
        spacing: 8,
        runSpacing: 6,
        padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        iconSize: 10,
        iconGap: 6,
      );
    }
    return _TagLabelMetrics(
      textStyle: AppTheme.text(context).dense.copyWith(
        fontSize: 12,
        height: 1.3,
        fontWeight: FontWeight.w500,
        color: AppTheme.colors(context).ink,
      ),
      spacing: 4,
      runSpacing: 2,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      iconSize: 8,
      iconGap: 4,
    );
  }

  final TextStyle? textStyle;
  final double spacing;
  final double runSpacing;
  final EdgeInsets padding;
  final double iconSize;
  final double iconGap;
}
