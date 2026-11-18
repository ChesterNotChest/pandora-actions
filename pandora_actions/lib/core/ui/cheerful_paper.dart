import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'cheerful_art.dart';
import 'cheerful_scene.dart';
import 'cheerful_sketch_border.dart';

/// Local, static paper fibres. Paint stays behind content and never affects layout.
class CheerfulPaper extends StatelessWidget {
  const CheerfulPaper({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.colors(context);
    // Stable wrapper even in classic mode, preserving form/controller identity.
    return CustomPaint(
      painter: CheerfulSkin.enabled(context)
          ? _BackdropPainter(
              colors,
              CheerfulScene.forMotif(CheerfulArtScope.of(context)),
              compact:
                  MediaQuery.sizeOf(context).width < 360 ||
                  MediaQuery.textScalerOf(context).scale(1) > 1.3,
            )
          : null,
      child: child,
    );
  }
}

class _BackdropPainter extends CustomPainter {
  const _BackdropPainter(this.colors, this.scene, {required this.compact});
  final AppColors colors;
  final CheerfulScene scene;
  final bool compact;
  @override
  bool? hitTest(Offset position) => false;
  @override
  void paint(Canvas canvas, Size size) {
    CheerfulPaperPainter(
      colors.ink,
      dark: colors.brightness == Brightness.dark,
    ).paint(canvas, size);
    CheerfulScenePainter(colors, scene, compact: compact).paint(canvas, size);
  }

  @override
  bool shouldRepaint(_BackdropPainter old) =>
      old.colors != colors || old.scene != scene || old.compact != compact;
}

class CheerfulPaperPainter extends CustomPainter {
  const CheerfulPaperPainter(this.ink, {required this.dark});
  final Color ink;
  final bool dark;
  static const double spacing = 28;
  static const int seed = 17;
  double get textureAlpha => dark ? .025 : .035;
  @override
  bool? hitTest(Offset position) => false;
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = ink.withValues(alpha: textureAlpha)
      ..strokeWidth = 1.05
      ..strokeCap = StrokeCap.round;
    for (var row = 0; row * spacing < size.height; row++) {
      for (var col = 0; col * spacing < size.width; col++) {
        // Fixed arithmetic seed; no clock, randomness or animation.
        final dx = ((row * 7 + col * 11 + seed) % 13).toDouble();
        final dy = ((row * 11 + col * 3 + seed) % 9).toDouble();
        final a = Offset(col * spacing + dx, row * spacing + dy);
        final length = 8.0 + (row + col + seed) % 5;
        canvas.drawPath(
          Path()
            ..moveTo(a.dx, a.dy)
            ..quadraticBezierTo(
              a.dx + length / 2,
              a.dy - 1.2,
              a.dx + length,
              a.dy + 1.5,
            ),
          p,
        );
      }
    }
    // Abstract torn-paper contours, never repeated subject illustrations.
    if (size.width >= 360 && size.height >= 180) {
      p
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2;
      canvas.drawPath(
        Path()
          ..moveTo(0, 40)
          ..cubicTo(17, 32, 9, 66, 18, 76)
          ..cubicTo(29, 89, 5, 107, 0, 124),
        p,
      );
      canvas.drawPath(
        Path()
          ..moveTo(size.width, size.height - 160)
          ..cubicTo(
            size.width - 20,
            size.height - 145,
            size.width - 8,
            size.height - 125,
            size.width - 19,
            size.height - 108,
          )
          ..quadraticBezierTo(
            size.width - 30,
            size.height - 88,
            size.width,
            size.height - 76,
          ),
        p,
      );
    }
  }

  @override
  bool shouldRepaint(CheerfulPaperPainter old) =>
      old.ink != ink || old.dark != dark;
}

/// Outer work frame: no clipping, added padding or changes to data geometry.
class CheerfulWorkFrame extends StatelessWidget {
  const CheerfulWorkFrame({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    if (!CheerfulSkin.enabled(context)) return child;
    final c = AppTheme.colors(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(12),
      ),
      child: CustomPaint(
        foregroundPainter: _WorkEdge(c.hairline, c.mint),
        child: child,
      ),
    );
  }
}

class _WorkEdge extends CustomPainter {
  const _WorkEdge(this.ink, this.tint);
  final Color ink, tint;
  @override
  bool? hitTest(Offset position) => false;
  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    paintCheerfulSketch(
      canvas,
      rect,
      ink,
      12,
      style: CheerfulFrameStyle.stitched,
    );
    // Colour only the existing boundary; nothing enters a data cell.
    if (size.width >= 240) {
      canvas.drawLine(
        Offset(18, 0),
        Offset(42, 0),
        Paint()
          ..color = tint
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(_WorkEdge old) => old.ink != ink || old.tint != tint;
}
