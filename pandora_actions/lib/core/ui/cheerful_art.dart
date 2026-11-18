import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'cheerful_sketch_border.dart';

enum CheerfulMotif {
  cat,
  checklist,
  journal,
  envelope,
  bulb,
  coffee,
  calendar,
  portrait,
  signpost,
  pencil,
  bookmark,
  leaf,
  ruler,
  letter,
}

/// Stable semantic presets: independent of ordering, titles, data and rebuilds.
enum CheerfulPanelStyle {
  aiTasks(CheerfulMotif.checklist, CheerfulAccent.sky, CheerfulEdge.bookmark),
  aiJournal(
    CheerfulMotif.calendar,
    CheerfulAccent.mint,
    CheerfulEdge.underline,
  ),
  aiPortrait(
    CheerfulMotif.portrait,
    CheerfulAccent.lilac,
    CheerfulEdge.corners,
  ),
  aiAdvice(CheerfulMotif.bulb, CheerfulAccent.butter, CheerfulEdge.tape),
  aiCareer(CheerfulMotif.signpost, CheerfulAccent.coral, CheerfulEdge.stitches),
  taskProgress(
    CheerfulMotif.signpost,
    CheerfulAccent.sky,
    CheerfulEdge.bookmark,
  ),
  taskDescription(
    CheerfulMotif.journal,
    CheerfulAccent.mint,
    CheerfulEdge.underline,
  ),
  taskPeople(
    CheerfulMotif.portrait,
    CheerfulAccent.lilac,
    CheerfulEdge.corners,
  ),
  taskTime(CheerfulMotif.calendar, CheerfulAccent.coral, CheerfulEdge.stitches),
  profileIdentity(
    CheerfulMotif.coffee,
    CheerfulAccent.lilac,
    CheerfulEdge.corners,
  ),
  profileActivity(
    CheerfulMotif.leaf,
    CheerfulAccent.mint,
    CheerfulEdge.underline,
  ),
  taskCreate(CheerfulMotif.pencil, CheerfulAccent.sky, CheerfulEdge.bookmark),
  profileEdit(
    CheerfulMotif.portrait,
    CheerfulAccent.lilac,
    CheerfulEdge.corners,
  ),
  profilePassword(
    CheerfulMotif.bookmark,
    CheerfulAccent.mint,
    CheerfulEdge.stitches,
  ),
  journalBody(CheerfulMotif.pencil, CheerfulAccent.sky, CheerfulEdge.underline),
  journalTags(
    CheerfulMotif.bookmark,
    CheerfulAccent.coral,
    CheerfulEdge.corners,
  ),
  profileWorkload(
    CheerfulMotif.ruler,
    CheerfulAccent.sky,
    CheerfulEdge.bookmark,
  );

  const CheerfulPanelStyle(
    this.illustrationId,
    this.accent,
    this.edgeTreatment,
  );
  final CheerfulMotif illustrationId;
  final CheerfulAccent accent;
  final CheerfulEdge edgeTreatment;
  CheerfulFrameStyle get frameVariant => switch (this) {
    aiTasks ||
    taskProgress ||
    profilePassword ||
    profileWorkload => CheerfulFrameStyle.ticket,
    aiJournal || profileActivity || journalTags => CheerfulFrameStyle.notebook,
    aiPortrait || taskPeople || profileIdentity => CheerfulFrameStyle.scalloped,
    aiAdvice || taskTime || profileEdit => CheerfulFrameStyle.stitched,
    aiCareer ||
    taskDescription ||
    taskCreate ||
    journalBody => CheerfulFrameStyle.folded,
  };
}

enum CheerfulAccent { sky, mint, lilac, butter, coral }

enum CheerfulEdge { bookmark, underline, corners, tape, stitches }

class CheerfulPanel extends InheritedWidget {
  const CheerfulPanel({super.key, required this.style, required super.child});
  final CheerfulPanelStyle style;
  static CheerfulPanelStyle? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CheerfulPanel>()?.style;
  @override
  bool updateShouldNotify(CheerfulPanel oldWidget) => oldWidget.style != style;
}

/// 通用视觉参数；由功能入口显式设置，不推断路由或业务文字。
class CheerfulArtScope extends InheritedWidget {
  const CheerfulArtScope({
    super.key,
    required this.motif,
    required super.child,
  });
  final CheerfulMotif motif;
  static CheerfulMotif of(BuildContext context) =>
      CheerfulPanel.of(context)?.illustrationId ??
      context.dependOnInheritedWidgetOfExactType<CheerfulArtScope>()?.motif ??
      CheerfulMotif.cat;
  @override
  bool updateShouldNotify(CheerfulArtScope oldWidget) =>
      oldWidget.motif != motif;
}

/// 本地原创手账装饰，不承载业务信息、命中或读屏语义。
class CheerfulArt extends StatelessWidget {
  const CheerfulArt({
    super.key,
    this.size = const Size(96, 72),
    this.notebook = true,
    this.starsOnly = false,
    this.motif,
  });
  final Size size;
  final bool notebook;
  final bool starsOnly;
  final CheerfulMotif? motif;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: IgnorePointer(
      child: CustomPaint(
        key: const ValueKey('cheerful-cat-notebook-art'),
        size: size,
        painter:
            starsOnly ||
                (motif ?? CheerfulArtScope.of(context)) == CheerfulMotif.cat
            ? _CatNotebookPainter(AppTheme.colors(context), notebook, starsOnly)
            : _StationeryPainter(
                AppTheme.colors(context),
                motif ?? CheerfulArtScope.of(context),
              ),
      ),
    ),
  );
}

class _CatNotebookPainter extends CustomPainter {
  const _CatNotebookPainter(this.colors, this.notebook, this.starsOnly);
  final AppColors colors;
  final bool notebook;
  final bool starsOnly;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 96, size.height / 72);
    final fill = Paint();
    final line = Paint()
      ..color = colors.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.35
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    void shape(Path path, Color color) {
      canvas.drawPath(path, fill..color = color);
      canvas.drawPath(path, line);
    }

    void star(double x, double y, double r) {
      shape(
        Path()
          ..moveTo(x, y - r)
          ..lineTo(x + r * .32, y - r * .3)
          ..lineTo(x + r, y - r * .25)
          ..lineTo(x + r * .5, y + r * .2)
          ..lineTo(x + r * .6, y + r)
          ..lineTo(x, y + r * .6)
          ..lineTo(x - r * .6, y + r)
          ..lineTo(x - r * .5, y + r * .2)
          ..lineTo(x - r, y - r * .25)
          ..lineTo(x - r * .32, y - r * .3)
          ..close(),
        colors.butter,
      );
    }

    if (starsOnly) {
      star(47, 32, 23);
      star(79, 56, 8);
      canvas.restore();
      return;
    }
    canvas.drawOval(
      const Rect.fromLTWH(8, 62, 78, 5),
      fill..color = colors.sky,
    );
    star(15, 14, 5);
    star(84, 37, 3);
    canvas.drawCircle(const Offset(80, 13), 6, fill..color = colors.butter);
    for (final pair in <(Offset, Offset)>[
      (const Offset(80, 3), const Offset(80, 1)),
      (const Offset(89, 13), const Offset(92, 13)),
      (const Offset(87, 6), const Offset(89, 4)),
    ]) {
      canvas.drawLine(pair.$1, pair.$2, line..color = colors.coralAccent);
    }
    line.color = colors.ink;
    // A soft, asymmetric silhouette keeps the illustration hand drawn.
    final cat = Path()
      ..moveTo(42, 54)
      ..quadraticBezierTo(36, 44, 42, 34)
      ..lineTo(42, 21)
      ..lineTo(53, 27)
      ..quadraticBezierTo(60, 24, 67, 28)
      ..lineTo(76, 22)
      ..lineTo(75, 39)
      ..quadraticBezierTo(84, 53, 74, 62)
      ..quadraticBezierTo(58, 68, 42, 61)
      ..close();
    shape(cat, colors.surface);
    canvas.drawPath(
      Path()
        ..moveTo(43, 24)
        ..lineTo(50, 28)
        ..lineTo(44, 32)
        ..close(),
      fill..color = colors.coral,
    );
    canvas.drawPath(
      Path()
        ..moveTo(68, 29)
        ..lineTo(74, 25)
        ..lineTo(73, 36)
        ..close(),
      fill..color = colors.coralAccent,
    );
    canvas.drawOval(
      const Rect.fromLTWH(69, 47, 8, 11),
      fill..color = colors.coralAccent,
    );
    canvas.drawCircle(const Offset(51, 38), 1.2, fill..color = colors.ink);
    canvas.drawCircle(const Offset(65, 38), 1.2, fill);
    canvas.drawPath(
      Path()
        ..moveTo(56, 43)
        ..quadraticBezierTo(58, 46, 60, 43),
      line,
    );
    canvas.drawLine(const Offset(43, 41), const Offset(48, 42), line);
    canvas.drawLine(const Offset(68, 42), const Offset(74, 40), line);
    canvas.drawPath(
      Path()
        ..moveTo(75, 60)
        ..cubicTo(93, 61, 92, 44, 86, 46),
      line,
    );
    if (notebook) {
      shape(
        Path()
          ..moveTo(10, 42)
          ..lineTo(39, 39)
          ..lineTo(43, 64)
          ..lineTo(13, 67)
          ..close(),
        colors.sky,
      );
      shape(
        Path()
          ..moveTo(16, 43)
          ..lineTo(37, 41)
          ..lineTo(39, 60)
          ..lineTo(18, 62)
          ..close(),
        colors.surface,
      );
      canvas.drawLine(const Offset(21, 48), const Offset(33, 47), line);
      canvas.drawLine(const Offset(22, 53), const Offset(35, 52), line);
      for (final y in [46.0, 52.0, 58.0]) {
        canvas.drawLine(Offset(8, y), Offset(14, y - 1), line);
      }
      star(32, 32, 5);
    } else {
      canvas.drawPath(
        Path()
          ..moveTo(49, 57)
          ..lineTo(49, 62)
          ..moveTo(64, 57)
          ..lineTo(64, 63),
        line,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CatNotebookPainter old) =>
      old.colors != colors ||
      old.notebook != notebook ||
      old.starsOnly != starsOnly;
}

class _StationeryPainter extends CustomPainter {
  const _StationeryPainter(this.c, this.motif);
  final AppColors c;
  final CheerfulMotif motif;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 96, size.height / 72);
    final fill = Paint();
    final line = Paint()
      ..color = c.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    void path(Path p, Color color) {
      canvas.drawPath(p, fill..color = color);
      canvas.drawPath(p, line);
    }

    void box(Rect r, Color color, {double radius = 5}) {
      final rr = RRect.fromRectAndRadius(r, Radius.circular(radius));
      canvas.drawRRect(rr, fill..color = color);
      canvas.drawRRect(rr, line);
    }

    void stroke(double x, double y, double xx, double yy) =>
        canvas.drawLine(Offset(x, y), Offset(xx, yy), line);
    void face(double x, double y) {
      canvas.drawCircle(Offset(x - 6, y), 1.2, fill..color = c.ink);
      canvas.drawCircle(Offset(x + 6, y), 1.2, fill);
      canvas.drawPath(
        Path()
          ..moveTo(x - 3, y + 5)
          ..quadraticBezierTo(x, y + 8, x + 3, y + 5),
        line,
      );
    }

    void spark(double x, double y) {
      stroke(x - 3, y, x + 3, y);
      stroke(x, y - 3, x, y + 3);
    }

    canvas.drawOval(const Rect.fromLTWH(10, 60, 76, 7), fill..color = c.sky);
    switch (motif) {
      case CheerfulMotif.checklist:
        box(const Rect.fromLTWH(20, 12, 48, 51), c.mint);
        box(const Rect.fromLTWH(24, 16, 40, 43), c.surface, radius: 3);
        box(const Rect.fromLTWH(34, 8, 20, 10), c.sky, radius: 3);
        face(46, 26);
        for (final y in [42.0, 52.0]) {
          canvas.drawPath(
            Path()
              ..moveTo(29, y)
              ..lineTo(32, y + 3)
              ..lineTo(37, y - 3),
            line,
          );
          stroke(42, y, 57, y);
        }
        path(
          Path()
            ..moveTo(70, 29)
            ..lineTo(78, 32)
            ..lineTo(66, 60)
            ..lineTo(59, 65)
            ..lineTo(59, 56)
            ..close(),
          c.coral,
        );
        stroke(60, 56, 66, 60);
        spark(12, 25);
      case CheerfulMotif.journal:
        path(
          Path()
            ..moveTo(20, 15)
            ..lineTo(65, 10)
            ..lineTo(72, 59)
            ..lineTo(26, 64)
            ..close(),
          c.sky,
        );
        path(
          Path()
            ..moveTo(29, 19)
            ..lineTo(62, 15)
            ..lineTo(67, 54)
            ..lineTo(34, 58)
            ..close(),
          c.surface,
        );
        for (final y in [25.0, 35.0, 45.0, 55.0]) {
          stroke(16, y, 27, y - 1);
        }
        box(const Rect.fromLTWH(38, 28, 19, 13), c.butter, radius: 3);
        face(47, 47);
        path(
          Path()
            ..moveTo(74, 22)
            ..lineTo(80, 24)
            ..lineTo(72, 49)
            ..lineTo(67, 54)
            ..lineTo(67, 47)
            ..close(),
          c.coral,
        );
        spark(80, 10);
      case CheerfulMotif.envelope:
        box(const Rect.fromLTWH(14, 30, 68, 33), c.coral, radius: 5);
        box(const Rect.fromLTWH(28, 11, 41, 37), c.surface, radius: 3);
        stroke(36, 21, 58, 21);
        stroke(36, 27, 52, 27);
        path(
          Path()
            ..moveTo(14, 33)
            ..lineTo(48, 51)
            ..lineTo(82, 33)
            ..lineTo(82, 60)
            ..quadraticBezierTo(48, 65, 14, 60)
            ..close(),
          c.sky,
        );
        stroke(16, 60, 36, 44);
        stroke(80, 60, 60, 44);
        face(48, 53);
        spark(15, 15);
        spark(82, 23);
      case CheerfulMotif.bulb:
        final bulb = Path()
          ..moveTo(36, 45)
          ..cubicTo(15, 25, 33, 6, 49, 8)
          ..cubicTo(72, 7, 80, 29, 60, 46)
          ..lineTo(58, 51)
          ..lineTo(38, 51)
          ..close();
        path(bulb, c.butter);
        face(48, 29);
        box(const Rect.fromLTWH(38, 49, 21, 11), c.sky, radius: 3);
        stroke(41, 54, 56, 54);
        stroke(44, 64, 53, 64);
        for (final p in <(Offset, Offset)>[
          (const Offset(14, 25), const Offset(7, 23)),
          (const Offset(78, 25), const Offset(86, 23)),
          (const Offset(25, 9), const Offset(21, 3)),
          (const Offset(70, 9), const Offset(75, 3)),
        ]) {
          canvas.drawLine(p.$1, p.$2, line);
        }
      case CheerfulMotif.coffee:
        canvas.drawOval(
          const Rect.fromLTWH(17, 55, 63, 9),
          fill..color = c.lilac,
        );
        canvas.drawOval(const Rect.fromLTWH(62, 29, 18, 20), line);
        path(
          Path()
            ..moveTo(23, 27)
            ..lineTo(67, 27)
            ..lineTo(63, 53)
            ..quadraticBezierTo(45, 63, 27, 53)
            ..close(),
          c.surface,
        );
        canvas.drawOval(
          const Rect.fromLTWH(23, 23, 44, 10),
          fill..color = c.butter,
        );
        canvas.drawOval(const Rect.fromLTWH(23, 23, 44, 10), line);
        face(45, 40);
        for (final x in [35.0, 47.0, 57.0]) {
          canvas.drawPath(
            Path()
              ..moveTo(x, 19)
              ..cubicTo(x - 5, 14, x + 5, 11, x, 6),
            line,
          );
        }
        canvas.drawCircle(const Offset(82, 54), 7, fill..color = c.coral);
        canvas.drawCircle(const Offset(82, 54), 7, line);
        canvas.drawCircle(const Offset(80, 52), 1, fill..color = c.ink);
        canvas.drawCircle(const Offset(84, 56), 1, fill);
      case CheerfulMotif.calendar:
        box(const Rect.fromLTWH(16, 17, 65, 46), c.surface);
        path(
          Path()
            ..moveTo(16, 24)
            ..lineTo(16, 19)
            ..quadraticBezierTo(16, 16, 22, 16)
            ..lineTo(75, 16)
            ..quadraticBezierTo(81, 16, 81, 22)
            ..lineTo(81, 29)
            ..lineTo(16, 29)
            ..close(),
          c.coral,
        );
        stroke(30, 10, 30, 21);
        stroke(65, 10, 65, 21);
        for (final y in [39.0, 51.0]) {
          for (final x in [30.0, 47.0, 64.0]) {
            box(
              Rect.fromCenter(center: Offset(x, y), width: 7, height: 6),
              x == 47 && y == 39 ? c.butter : c.sky,
              radius: 2,
            );
          }
        }
        spark(86, 12);
      case CheerfulMotif.portrait:
        box(const Rect.fromLTWH(21, 9, 54, 54), c.lilac, radius: 4);
        box(const Rect.fromLTWH(27, 15, 42, 40), c.surface, radius: 2);
        canvas.drawCircle(const Offset(48, 29), 9, fill..color = c.coral);
        canvas.drawCircle(const Offset(48, 29), 9, line);
        path(
          Path()
            ..moveTo(33, 51)
            ..quadraticBezierTo(34, 38, 48, 40)
            ..quadraticBezierTo(62, 38, 63, 51)
            ..close(),
          c.mint,
        );
        stroke(39, 59, 57, 59);
      case CheerfulMotif.signpost:
        box(const Rect.fromLTWH(44, 10, 7, 53), c.surface, radius: 2);
        path(
          Path()
            ..moveTo(19, 17)
            ..lineTo(69, 17)
            ..lineTo(80, 27)
            ..lineTo(69, 36)
            ..lineTo(19, 36)
            ..close(),
          c.coral,
        );
        path(
          Path()
            ..moveTo(71, 39)
            ..lineTo(26, 39)
            ..lineTo(15, 47)
            ..lineTo(26, 55)
            ..lineTo(71, 55)
            ..close(),
          c.mint,
        );
        stroke(32, 26, 62, 26);
        stroke(32, 47, 58, 47);
      case CheerfulMotif.pencil:
        path(
          Path()
            ..moveTo(26, 51)
            ..lineTo(61, 12)
            ..lineTo(73, 23)
            ..lineTo(38, 61)
            ..lineTo(21, 67)
            ..close(),
          c.butter,
        );
        stroke(56, 19, 67, 30);
        stroke(26, 51, 38, 61);
        stroke(45, 63, 77, 63);
      case CheerfulMotif.bookmark:
        path(
          Path()
            ..moveTo(31, 9)
            ..lineTo(66, 9)
            ..lineTo(66, 64)
            ..lineTo(49, 53)
            ..lineTo(31, 64)
            ..close(),
          c.lilac,
        );
        face(49, 25);
        stroke(40, 44, 58, 44);
      case CheerfulMotif.leaf:
        path(
          Path()
            ..moveTo(47, 57)
            ..cubicTo(13, 45, 25, 18, 47, 11)
            ..cubicTo(70, 22, 83, 45, 47, 57)
            ..close(),
          c.mint,
        );
        stroke(47, 64, 47, 24);
        stroke(47, 45, 34, 32);
        stroke(47, 38, 59, 28);
      case CheerfulMotif.ruler:
        path(
          Path()
            ..moveTo(14, 44)
            ..lineTo(71, 16)
            ..lineTo(82, 39)
            ..lineTo(26, 66)
            ..close(),
          c.sky,
        );
        for (var i = 0; i < 6; i++) {
          final x = 26.0 + i * 8;
          stroke(x, 39 - i * 4, x + 4, 47 - i * 4);
        }
      case CheerfulMotif.letter:
        box(const Rect.fromLTWH(23, 8, 50, 55), c.surface, radius: 4);
        box(const Rect.fromLTWH(54, 15, 12, 14), c.coral, radius: 2);
        stroke(31, 22, 45, 22);
        stroke(31, 37, 63, 37);
        stroke(31, 45, 62, 45);
        stroke(31, 53, 52, 53);
      case CheerfulMotif.cat:
        break;
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_StationeryPainter old) =>
      old.c != c || old.motif != motif;
}
