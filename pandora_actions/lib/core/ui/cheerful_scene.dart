import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'cheerful_art.dart';

/// One original local landscape per page, separate from foreground object art.
enum CheerfulScene {
  garden,
  river,
  post,
  cosmos,
  window;

  static CheerfulScene forMotif(CheerfulMotif motif) => switch (motif) {
    CheerfulMotif.cat => garden,
    CheerfulMotif.checklist ||
    CheerfulMotif.pencil ||
    CheerfulMotif.signpost ||
    CheerfulMotif.journal ||
    CheerfulMotif.calendar ||
    CheerfulMotif.bookmark => river,
    CheerfulMotif.envelope || CheerfulMotif.letter => post,
    CheerfulMotif.bulb || CheerfulMotif.portrait => cosmos,
    CheerfulMotif.coffee || CheerfulMotif.leaf || CheerfulMotif.ruler => window,
  };
}

/// Static background artwork: no images, timers, network, semantics or hit target.
class CheerfulScenePainter extends CustomPainter {
  const CheerfulScenePainter(this.colors, this.scene, {required this.compact});
  final AppColors colors;
  final CheerfulScene scene;
  final bool compact;
  @override
  bool? hitTest(Offset position) => false;
  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    final scale = size.width / 390;
    final height = size.height / scale;
    final dark = colors.brightness == Brightness.dark;
    final fill = Paint();
    final line = Paint()
      ..color = colors.ink.withValues(alpha: dark ? .12 : .18)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    Color tint(Color color) => color.withValues(alpha: dark ? .28 : .55);
    void shape(Path path, Color color) {
      canvas.drawPath(path, fill..color = tint(color));
      canvas.drawPath(path, line);
    }

    void oval(Rect rect, Color color) {
      canvas.drawOval(rect, fill..color = tint(color));
      canvas.drawOval(rect, line);
    }

    void stroke(double x, double y, double xx, double yy) =>
        canvas.drawLine(Offset(x, y), Offset(xx, yy), line);
    void cloud(double x, double y) => shape(
      Path()
        ..moveTo(x, y + 20)
        ..cubicTo(x - 10, y + 10, x + 2, y, x + 13, y + 6)
        ..cubicTo(x + 18, y - 13, x + 43, y - 8, x + 43, y + 6)
        ..cubicTo(x + 64, y + 1, x + 70, y + 23, x + 48, y + 25)
        ..lineTo(x + 8, y + 25)
        ..quadraticBezierTo(x, y + 25, x, y + 20),
      colors.sky,
    );
    void plant(double x, double y) {
      shape(
        Path()
          ..moveTo(x, y)
          ..lineTo(x + 29, y)
          ..lineTo(x + 24, y + 26)
          ..quadraticBezierTo(x + 14, y + 30, x + 5, y + 26)
          ..close(),
        colors.coral,
      );
      stroke(x + 14, y, x + 14, y - 40);
      shape(
        Path()
          ..moveTo(x + 14, y - 16)
          ..quadraticBezierTo(x - 11, y - 15, x - 8, y - 36)
          ..quadraticBezierTo(x + 12, y - 35, x + 14, y - 16)
          ..close(),
        colors.mint,
      );
      shape(
        Path()
          ..moveTo(x + 14, y - 26)
          ..quadraticBezierTo(x + 43, y - 25, x + 36, y - 47)
          ..quadraticBezierTo(x + 14, y - 45, x + 14, y - 26)
          ..close(),
        colors.mint,
      );
    }

    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.scale(scale);
    // Top-edge objects stay behind the real header and never become UI controls.
    if (scene == CheerfulScene.cosmos) {
      oval(const Rect.fromLTWH(291, 12, 53, 53), colors.lilac);
      canvas.drawOval(const Rect.fromLTWH(277, 29, 82, 24), line);
      stroke(263, 24, 269, 24);
      stroke(266, 21, 266, 27);
    } else if (scene == CheerfulScene.window) {
      shape(
        Path()
          ..moveTo(303, 0)
          ..lineTo(303, 64)
          ..lineTo(370, 64)
          ..lineTo(370, 0),
        colors.sky,
      );
      stroke(335, 0, 335, 64);
      stroke(303, 31, 370, 31);
      canvas.drawPath(
        Path()
          ..moveTo(298, 0)
          ..quadraticBezierTo(308, 25, 300, 49)
          ..moveTo(374, 0)
          ..quadraticBezierTo(364, 25, 375, 49),
        line,
      );
    } else {
      cloud(279, 14);
      oval(const Rect.fromLTWH(31, 25, 32, 32), colors.butter);
      stroke(21, 41, 15, 41);
      stroke(47, 15, 47, 9);
    }
    if (!compact && height >= 300) {
      final ground = height - 24;
      // One continuous landscape, not repeated tiles or reused header characters.
      shape(
        Path()
          ..moveTo(-10, ground + 24)
          ..lineTo(-10, ground - 60)
          ..cubicTo(63, ground - 117, 132, ground - 23, 196, ground - 54)
          ..cubicTo(270, ground - 105, 328, ground - 65, 402, ground - 90)
          ..lineTo(402, ground + 24)
          ..close(),
        colors.mint,
      );
      switch (scene) {
        case CheerfulScene.garden:
          shape(
            Path()
              ..moveTo(241, ground - 14)
              ..lineTo(241, ground - 76)
              ..lineTo(302, ground - 76)
              ..lineTo(302, ground - 14)
              ..close(),
            colors.surface,
          );
          shape(
            Path()
              ..moveTo(228, ground - 76)
              ..lineTo(271, ground - 111)
              ..lineTo(315, ground - 76)
              ..close(),
            colors.coral,
          );
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(258, ground - 51, 26, 36),
              const Radius.circular(12),
            ),
            line,
          );
          plant(33, ground - 26);
        case CheerfulScene.river:
          shape(
            Path()
              ..moveTo(91, ground + 24)
              ..cubicTo(79, ground - 3, 196, ground - 28, 132, ground - 60)
              ..cubicTo(190, ground - 39, 145, ground - 2, 236, ground + 24)
              ..close(),
            colors.sky,
          );
          shape(
            Path()
              ..moveTo(233, ground - 69)
              ..lineTo(278, ground - 69)
              ..lineTo(265, ground - 56)
              ..lineTo(244, ground - 56)
              ..close(),
            colors.coral,
          );
          shape(
            Path()
              ..moveTo(255, ground - 70)
              ..lineTo(255, ground - 103)
              ..lineTo(275, ground - 72)
              ..close(),
            colors.butter,
          );
          stroke(255, ground - 103, 235, ground - 72);
        case CheerfulScene.post:
          stroke(290, ground - 14, 290, ground - 67);
          shape(
            Path()
              ..moveTo(261, ground - 65)
              ..lineTo(261, ground - 95)
              ..cubicTo(262, ground - 118, 319, ground - 118, 320, ground - 95)
              ..lineTo(320, ground - 65)
              ..close(),
            colors.coral,
          );
          stroke(271, ground - 86, 307, ground - 86);
          stroke(319, ground - 94, 334, ground - 94);
          plant(29, ground - 22);
        case CheerfulScene.cosmos:
          shape(
            Path()
              ..moveTo(253, ground - 35)
              ..lineTo(242, ground - 101)
              ..quadraticBezierTo(261, ground - 132, 279, ground - 101)
              ..lineTo(270, ground - 35)
              ..close(),
            colors.surface,
          );
          oval(Rect.fromLTWH(250, ground - 97, 21, 21), colors.sky);
          shape(
            Path()
              ..moveTo(253, ground - 34)
              ..lineTo(260, ground - 12)
              ..lineTo(269, ground - 34)
              ..close(),
            colors.butter,
          );
          stroke(242, ground - 62, 230, ground - 35);
          stroke(280, ground - 62, 290, ground - 35);
        case CheerfulScene.window:
          plant(278, ground - 32);
          stroke(244, ground - 2, 338, ground - 2);
          stroke(249, ground, 245, ground + 20);
          stroke(333, ground, 337, ground + 20);
          shape(
            Path()
              ..moveTo(35, ground - 8)
              ..lineTo(35, ground - 26)
              ..lineTo(96, ground - 26)
              ..lineTo(96, ground - 8)
              ..close(),
            colors.lilac,
          );
          stroke(39, ground - 17, 91, ground - 17);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(CheerfulScenePainter old) =>
      old.colors != colors || old.scene != scene || old.compact != compact;
}
