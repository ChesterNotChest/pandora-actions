import 'dart:math' as math;
import 'dart:ui' show PathMetric;

import 'package:flutter/material.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

/// 已选名单滚动区末尾的「添加任务」条目。
///
/// 规格要求它**位于名单同一滚动区的末尾**，用虚线轮廓 + 加号呈现，不另做页底
/// 固定大按钮，也不伪装成任务行：
///
/// * 由 `ReorderableListView.footer` 承载，不参与排序、不计入任务数量；
/// * 点击进入既有的任务选择流程（勾选 + 确认），不是创建任务；
/// * 空名单时同样渲染，编辑空名单仍可进入选择；
/// * 文案与图标同时表意，并提供 tooltip / 无障碍名称与 48 以上命中高度。
class PersonalTopTasksAddTile extends StatelessWidget {
  const PersonalTopTasksAddTile({super.key, required this.onPressed});

  /// 打开任务选择列表（不是创建任务）。
  final VoidCallback onPressed;

  /// 固定 key：行为测试与用户操作都以这个条目为准。
  static const Key tileKey = Key('personal-top-tasks-add');

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    return Semantics(
      button: true,
      label: '添加任务',
      hint: '进入任务选择列表，勾选并确认；不会创建新任务',
      child: Tooltip(
        message: '添加任务：从本人关联任务中选择',
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            key: tileKey,
            borderRadius: AppRadius.cardBorder,
            onTap: onPressed,
            child: CustomPaint(
              foregroundPainter: _DashedRoundedBorderPainter(
                color: colors.inkMuted,
                radius: AppRadius.card,
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: AppIconSize.headerHit,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpace.md,
                    vertical: AppSpace.sm,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      PaperIcon(
                        PaperGlyph.plus,
                        size: AppIconSize.action,
                        color: colors.ink,
                      ),
                      const SizedBox(width: AppSpace.iconText),
                      Flexible(
                        child: Text(
                          '添加任务',
                          style: text.body.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 只画虚线圆角轮廓，不改变子控件布局或命中范围。
class _DashedRoundedBorderPainter extends CustomPainter {
  const _DashedRoundedBorderPainter({
    required this.color,
    required this.radius,
  });

  final Color color;
  final double radius;

  static const double _dash = 7;
  static const double _gap = 5;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final RRect outline = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    );
    final Paint paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = AppStroke.hair
      ..strokeCap = StrokeCap.round
      ..color = color
      ..isAntiAlias = true;
    canvas.drawPath(_dashPath(Path()..addRRect(outline)), paint);
  }

  Path _dashPath(Path source) {
    final Path dashed = Path();
    for (final PathMetric metric in source.computeMetrics()) {
      double distance = 0;
      while (distance < metric.length) {
        final double end = math.min(distance + _dash, metric.length);
        dashed.addPath(metric.extractPath(distance, end), Offset.zero);
        distance = end + _gap;
      }
    }
    return dashed;
  }

  @override
  bool shouldRepaint(_DashedRoundedBorderPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.radius != radius;
}
