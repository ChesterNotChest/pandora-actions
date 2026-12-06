import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Five silhouettes, plus a clipped-corner fallback for small or dense content.
enum CheerfulFrameStyle { scalloped, ticket, notebook, stitched, folded, safe }

/// A sequence of inward scallops. All control points stay inside the margin.
void _waveEdge(Path path, Offset from, Offset to, Offset inward, double depth) {
  final count = math.max(1, ((to - from).distance / 18).ceil());
  final step = (to - from) / count.toDouble();
  for (var i = 0; i < count; i++) {
    final a = from + step * i.toDouble(), b = a + step;
    final mid = (a + b) / 2 + inward * depth;
    final c1 = a + step * .22, c2 = mid - step * .22;
    final c3 = mid + step * .22, c4 = b - step * .22;
    path
      ..cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, mid.dx, mid.dy)
      ..cubicTo(c3.dx, c3.dy, c4.dx, c4.dy, b.dx, b.dy);
  }
}

Path _framePath(
  Rect r,
  CheerfulFrameStyle style, {
  double cornerSpace = 18,
  double? ticketGapCenterY,
}) {
  final l = r.left, t = r.top, rr = r.right, b = r.bottom;
  final c = math.min(
    style == CheerfulFrameStyle.safe ? 2.0 : 6.0,
    math.min(r.width, r.height) / 4,
  );
  final p = Path()..moveTo(l + c, t);
  if (style == CheerfulFrameStyle.scalloped) {
    _waveEdge(p, Offset(l + c, t), Offset(rr - c, t), const Offset(0, 1), 2.8);
    p.lineTo(rr, t + c);
    _waveEdge(
      p,
      Offset(rr, t + c),
      Offset(rr, b - c),
      const Offset(-1, 0),
      2.8,
    );
    p.lineTo(rr - c, b);
    _waveEdge(p, Offset(rr - c, b), Offset(l + c, b), const Offset(0, -1), 2.8);
    p.lineTo(l, b - c);
    _waveEdge(p, Offset(l, b - c), Offset(l, t + c), const Offset(1, 0), 2.8);
  } else if (style == CheerfulFrameStyle.ticket) {
    final y = (ticketGapCenterY ?? r.center.dy)
        .clamp(r.top + 4, r.bottom - 4)
        .toDouble();
    p
      ..lineTo(rr - c, t)
      ..lineTo(rr, t + c)
      ..lineTo(rr, y - 4)
      ..cubicTo(rr - 2.8, y - 4, rr - 2.8, y + 4, rr, y + 4)
      ..lineTo(rr, b - c)
      ..lineTo(rr - c, b)
      ..lineTo(l + c, b)
      ..lineTo(l, b - c)
      ..lineTo(l, y + 4)
      ..cubicTo(l + 2.8, y + 4, l + 2.8, y - 4, l, y - 4)
      ..lineTo(l, t + c);
  } else if (style == CheerfulFrameStyle.folded) {
    final fold = math.max(
      0.0,
      math.min(
        17.0,
        math.min(cornerSpace - .7, math.min(r.width, r.height) / 4),
      ),
    );
    p
      ..lineTo(rr - fold, t)
      ..lineTo(rr, t + fold)
      ..lineTo(rr, b - c)
      ..lineTo(rr - c, b)
      ..lineTo(l + c, b)
      ..lineTo(l, b - c)
      ..lineTo(l, t + c);
  } else {
    p
      ..lineTo(rr - c, t)
      ..lineTo(rr, t + c)
      ..lineTo(rr, b - c)
      ..lineTo(rr - c, b)
      ..lineTo(l + c, b)
      ..lineTo(l, b - c)
      ..lineTo(l, t + c);
  }
  return p..close();
}

/// Resolves the ticket notch center from the card bounds, not the inset paint rect.
double _ticketGapY(Rect bounds, Rect painted, double? gapOffset) {
  if (gapOffset == null) return painted.center.dy;
  final minY = painted.top + 4;
  final maxY = painted.bottom - 4;
  if (maxY <= minY) return painted.center.dy;
  return (bounds.top + gapOffset).clamp(minY, maxY).toDouble();
}

/// Shape is drawn only: the old layout, padding, clip and hit regions are untouched.
void paintCheerfulSketch(
  Canvas canvas,
  Rect bounds,
  Color ink,
  double radius, {
  CheerfulFrameStyle style = CheerfulFrameStyle.scalloped,
  Color? fillColor,
  Color? accent,
  double cornerSpace = 18,
  double? gapOffset,
}) {
  if (bounds.width < 8 || bounds.height < 8) return;
  if (bounds.width < 96 || bounds.height < 56) style = CheerfulFrameStyle.safe;
  final rect = bounds.deflate(.7);
  final path = _framePath(
    rect,
    style,
    cornerSpace: cornerSpace,
    ticketGapCenterY: _ticketGapY(bounds, rect, gapOffset),
  );
  if (fillColor != null) canvas.drawPath(path, Paint()..color = fillColor);
  final line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.25
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..color = ink;
  canvas.drawPath(path, line);
  final detail = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = .85
    ..strokeCap = StrokeCap.round
    ..color = ink.withValues(alpha: ink.a * .7);
  switch (style) {
    case CheerfulFrameStyle.stitched:
      // Four-side seams are confined to the existing >=8dp padded margin.
      for (var x = rect.left + 12; x < rect.right - 12; x += 9) {
        canvas.drawLine(
          Offset(x, rect.top + 4.3),
          Offset(x + 3, rect.top + 4.3),
          detail,
        );
        canvas.drawLine(
          Offset(x, rect.bottom - 4.3),
          Offset(x + 3, rect.bottom - 4.3),
          detail,
        );
      }
      for (var y = rect.top + 14; y < rect.bottom - 14; y += 9) {
        canvas.drawLine(
          Offset(rect.left + 4.3, y),
          Offset(rect.left + 4.3, y + 3),
          detail,
        );
        canvas.drawLine(
          Offset(rect.right - 4.3, y),
          Offset(rect.right - 4.3, y + 3),
          detail,
        );
      }
    case CheerfulFrameStyle.notebook:
      for (var y = rect.top + 18; y < rect.bottom - 12; y += 19) {
        canvas.drawCircle(
          Offset(rect.left + 4.2, y),
          1.2,
          Paint()..color = accent ?? ink.withValues(alpha: .2),
        );
        canvas.drawPath(
          Path()
            ..moveTo(rect.left + .4, y - 2)
            ..quadraticBezierTo(rect.left + 6.5, y - 5, rect.left + 6.5, y)
            ..quadraticBezierTo(rect.left + 6.5, y + 3, rect.left + 2.5, y + 2),
          detail,
        );
      }
    case CheerfulFrameStyle.folded:
      final fold = math.max(
        0.0,
        math.min(
          17.0,
          math.min(cornerSpace - .7, math.min(rect.width, rect.height) / 4),
        ),
      );
      final corner = Path()
        ..moveTo(rect.right - fold, rect.top)
        ..lineTo(rect.right - fold, rect.top + fold)
        ..lineTo(rect.right, rect.top + fold)
        ..close();
      if (accent != null) {
        canvas.drawPath(corner, Paint()..color = accent.withValues(alpha: .65));
      }
      canvas.drawPath(
        Path()
          ..moveTo(rect.right - fold, rect.top)
          ..lineTo(rect.right - fold, rect.top + fold)
          ..lineTo(rect.right, rect.top + fold),
        detail,
      );
    case CheerfulFrameStyle.ticket:
      // Perforation bars stay at the outside edge, clear of content and status.
      for (
        var x = rect.left + 16;
        x < rect.left + 48 && x < rect.right - 12;
        x += 5
      ) {
        canvas.drawLine(
          Offset(x, rect.bottom - 4.5),
          Offset(x, rect.bottom - 2),
          detail,
        );
      }
    case CheerfulFrameStyle.scalloped:
    case CheerfulFrameStyle.safe:
      break;
  }
}

class CheerfulSketchFramePainter extends CustomPainter {
  const CheerfulSketchFramePainter(
    this.ink, {
    this.radius = 20,
    this.style = CheerfulFrameStyle.scalloped,
    this.cornerSpace = 18,
    this.fillColor,
    this.accent,
  });
  final Color ink;
  final double radius;
  final double cornerSpace;
  final CheerfulFrameStyle style;
  final Color? fillColor, accent;
  @override
  bool? hitTest(Offset position) => false;
  @override
  void paint(Canvas canvas, Size size) => paintCheerfulSketch(
    canvas,
    Offset.zero & size,
    ink,
    radius,
    style: style,
    cornerSpace: cornerSpace,
    fillColor: fillColor,
    accent: accent,
  );
  @override
  bool shouldRepaint(CheerfulSketchFramePainter old) =>
      old.ink != ink ||
      old.radius != radius ||
      old.cornerSpace != cornerSpace ||
      old.style != style ||
      old.fillColor != fillColor ||
      old.accent != accent;
}

/// Material paints the floating-label gap. The second stroke never crosses the top.
class CheerfulInputBorder extends OutlineInputBorder {
  const CheerfulInputBorder({
    super.borderSide,
    super.borderRadius,
    super.gapPadding,
  });
  @override
  CheerfulInputBorder copyWith({
    BorderSide? borderSide,
    BorderRadius? borderRadius,
    double? gapPadding,
  }) => CheerfulInputBorder(
    borderSide: borderSide ?? this.borderSide,
    borderRadius: borderRadius ?? this.borderRadius,
    gapPadding: gapPadding ?? this.gapPadding,
  );
  @override
  CheerfulInputBorder scale(double t) => CheerfulInputBorder(
    borderSide: borderSide.scale(t),
    borderRadius: borderRadius * t,
    gapPadding: gapPadding * t,
  );
  @override
  ShapeBorder? lerpFrom(ShapeBorder? a, double t) => a is OutlineInputBorder
      ? CheerfulInputBorder(
          borderSide: BorderSide.lerp(a.borderSide, borderSide, t),
          borderRadius: BorderRadius.lerp(a.borderRadius, borderRadius, t)!,
          gapPadding: a.gapPadding + (gapPadding - a.gapPadding) * t,
        )
      : super.lerpFrom(a, t);
  @override
  ShapeBorder? lerpTo(ShapeBorder? b, double t) => b is OutlineInputBorder
      ? CheerfulInputBorder(
          borderSide: BorderSide.lerp(borderSide, b.borderSide, t),
          borderRadius: BorderRadius.lerp(borderRadius, b.borderRadius, t)!,
          gapPadding: gapPadding + (b.gapPadding - gapPadding) * t,
        )
      : super.lerpTo(b, t);
  @override
  void paint(
    Canvas canvas,
    Rect rect, {
    double? gapStart,
    double gapExtent = 0,
    double gapPercentage = 0,
    TextDirection? textDirection,
  }) {
    if (rect.width < 120 ||
        rect.height < 44 ||
        borderSide.style == BorderStyle.none ||
        borderSide.width <= 0) {
      super.paint(
        canvas,
        rect,
        gapStart: gapStart,
        gapExtent: gapExtent,
        gapPercentage: gapPercentage,
        textDirection: textDirection,
      );
      return;
    }
    final topBand = math.min(
      borderRadius.topLeft.y + borderSide.width + 1,
      rect.height / 2,
    );
    canvas.save();
    canvas.clipRect(
      Rect.fromLTRB(
        rect.left - 2,
        rect.top - 2,
        rect.right + 2,
        rect.top + topBand,
      ),
    );
    super.paint(
      canvas,
      rect,
      gapStart: gapStart,
      gapExtent: gapExtent,
      gapPercentage: gapPercentage,
      textDirection: textDirection,
    );
    canvas.restore();
    final r = rect.deflate(borderSide.width / 2);
    if (r.isEmpty) return;
    final radius = math.min(borderRadius.topLeft.y, r.height / 2);
    final depth = math.max(0.0, math.min(1.4, 2 - borderSide.width / 2));
    final p = Path()..moveTo(r.left, r.top + radius);
    _waveEdge(
      p,
      Offset(r.left, r.top + radius),
      Offset(r.left, r.bottom - 5),
      const Offset(1, 0),
      depth,
    );
    p.lineTo(r.left + 5, r.bottom);
    _waveEdge(
      p,
      Offset(r.left + 5, r.bottom),
      Offset(r.right - 5, r.bottom),
      const Offset(0, -1),
      depth,
    );
    p.lineTo(r.right, r.bottom - 5);
    _waveEdge(
      p,
      Offset(r.right, r.bottom - 5),
      Offset(r.right, r.top + radius),
      const Offset(-1, 0),
      depth,
    );
    canvas.drawPath(
      p,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = borderSide.width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = borderSide.color,
    );
  }
}

/// Material Card uses the same sketch as PaperCard, retaining the original shape metrics.
class CheerfulCardShape extends RoundedRectangleBorder {
  const CheerfulCardShape({
    super.side,
    super.borderRadius,
    this.style = CheerfulFrameStyle.ticket,
    this.fillColor,
    this.accent,
    this.gapOffset,
  });
  final CheerfulFrameStyle style;
  final Color? fillColor, accent;

  /// Distance from the card top to the ticket notch center; null keeps it centered.
  final double? gapOffset;

  @override
  CheerfulCardShape copyWith({
    BorderSide? side,
    BorderRadiusGeometry? borderRadius,
    CheerfulFrameStyle? style,
    Color? fillColor,
    Color? accent,
    double? gapOffset,
  }) => CheerfulCardShape(
    side: side ?? this.side,
    borderRadius: borderRadius ?? this.borderRadius,
    style: style ?? this.style,
    fillColor: fillColor ?? this.fillColor,
    accent: accent ?? this.accent,
    gapOffset: gapOffset ?? this.gapOffset,
  );
  @override
  CheerfulCardShape scale(double t) => CheerfulCardShape(
    side: side.scale(t),
    borderRadius: borderRadius * t,
    style: style,
    fillColor: fillColor,
    accent: accent,
    gapOffset: gapOffset == null ? null : gapOffset! * t,
  );

  static double? _lerpGapOffset(double? a, double? b, double t) {
    if (a == null) return b;
    if (b == null) return a;
    return a + (b - a) * t;
  }

  @override
  ShapeBorder? lerpFrom(ShapeBorder? a, double t) => a is RoundedRectangleBorder
      ? CheerfulCardShape(
          side: BorderSide.lerp(a.side, side, t),
          borderRadius: BorderRadiusGeometry.lerp(
            a.borderRadius,
            borderRadius,
            t,
          )!,
          style: style,
          fillColor: fillColor,
          accent: accent,
          gapOffset: a is CheerfulCardShape
              ? _lerpGapOffset(a.gapOffset, gapOffset, t)
              : gapOffset,
        )
      : super.lerpFrom(a, t);
  @override
  ShapeBorder? lerpTo(ShapeBorder? b, double t) => b is RoundedRectangleBorder
      ? CheerfulCardShape(
          side: BorderSide.lerp(side, b.side, t),
          borderRadius: BorderRadiusGeometry.lerp(
            borderRadius,
            b.borderRadius,
            t,
          )!,
          style: b is CheerfulCardShape ? b.style : style,
          fillColor: b is CheerfulCardShape
              ? Color.lerp(fillColor, b.fillColor, t)
              : fillColor,
          accent: b is CheerfulCardShape
              ? Color.lerp(accent, b.accent, t)
              : accent,
          gapOffset: b is CheerfulCardShape
              ? _lerpGapOffset(gapOffset, b.gapOffset, t)
              : gapOffset,
        )
      : super.lerpTo(b, t);
  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    if (side.style == BorderStyle.none || side.width <= 0) return;
    paintCheerfulSketch(
      canvas,
      rect,
      side.color,
      borderRadius.resolve(textDirection).topLeft.x,
      style: style,
      fillColor: fillColor,
      accent: accent,
      gapOffset: gapOffset,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is CheerfulCardShape &&
      other.side == side &&
      other.borderRadius == borderRadius &&
      other.style == style &&
      other.fillColor == fillColor &&
      other.accent == accent &&
      other.gapOffset == gapOffset;
  @override
  int get hashCode =>
      Object.hash(side, borderRadius, style, fillColor, accent, gapOffset);
}
