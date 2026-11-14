import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'paper_icon.dart';

/// Explicit known actions only; unknown icons keep their original Material shape.
/// Parent buttons retain callbacks, tooltips, focus and semantics.
class CheerfulMaterialIcon extends StatelessWidget {
  const CheerfulMaterialIcon(
    this.icon, {
    super.key,
    this.size,
    this.color,
    this.semanticLabel,
  });
  final IconData? icon;
  final double? size;
  final Color? color;
  final String? semanticLabel;
  static final mappings = <IconData, PaperGlyph>{
    Icons.close: PaperGlyph.close,
    Icons.check: PaperGlyph.check,
    Icons.chevron_left: PaperGlyph.chevronLeft,
    Icons.chevron_right: PaperGlyph.chevronRight,
    Icons.keyboard_arrow_down: PaperGlyph.chevronDown,
    Icons.expand_more_rounded: PaperGlyph.chevronDown,
    Icons.today_outlined: PaperGlyph.calendar,
    Icons.error_outline: PaperGlyph.warning,
    Icons.assignment_outlined: PaperGlyph.journal,
    Icons.fact_check_outlined: PaperGlyph.tasks,
  };
  static final special = <IconData>{
    Icons.chat_bubble_outline_rounded,
    Icons.mark_email_unread_outlined,
    Icons.delete_outline_rounded,
  };
  @override
  Widget build(BuildContext context) {
    final fallback = Icon(
      icon,
      size: size,
      color: color,
      semanticLabel: semanticLabel,
    );
    if (!CheerfulSkin.enabled(context)) return fallback;
    final theme = IconTheme.of(context);
    final side = size ?? theme.size ?? 24;
    final base = color ?? theme.color ?? AppTheme.colors(context).ink;
    final ink = base.withValues(alpha: base.a * (theme.opacity ?? 1));
    final glyph = mappings[icon];
    if (glyph != null) {
      return PaperIcon(
        glyph,
        size: side,
        color: ink,
        fill: Colors.transparent,
        semanticLabel: semanticLabel,
      );
    }
    if (!special.contains(icon)) return fallback;
    final painted = SizedBox(
      width: side,
      height: side,
      child: CustomPaint(painter: _ActionPainter(icon!, ink)),
    );
    return semanticLabel == null
        ? ExcludeSemantics(child: painted)
        : Semantics(label: semanticLabel, image: true, child: painted);
  }
}

class _ActionPainter extends CustomPainter {
  const _ActionPainter(this.icon, this.ink);
  final IconData icon;
  final Color ink;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24, size.height / 24);
    final p = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    if (icon == Icons.delete_outline_rounded) {
      canvas.drawPath(
        Path()
          ..moveTo(6, 7)
          ..lineTo(7, 20)
          ..quadraticBezierTo(12, 21, 17, 20)
          ..lineTo(18, 7)
          ..moveTo(4, 6)
          ..lineTo(20, 6)
          ..moveTo(9, 6)
          ..lineTo(9, 3)
          ..lineTo(15, 3)
          ..lineTo(15, 6)
          ..moveTo(10, 10)
          ..lineTo(10, 17)
          ..moveTo(14, 10)
          ..lineTo(14, 17),
        p,
      );
    } else if (icon == Icons.chat_bubble_outline_rounded) {
      canvas.drawPath(
        Path()
          ..moveTo(6, 4)
          ..quadraticBezierTo(3, 4, 3, 7)
          ..lineTo(3, 15)
          ..quadraticBezierTo(3, 18, 6, 18)
          ..lineTo(6, 21)
          ..lineTo(11, 18)
          ..lineTo(18, 18)
          ..quadraticBezierTo(21, 18, 21, 15)
          ..lineTo(21, 7)
          ..quadraticBezierTo(21, 4, 18, 4)
          ..close(),
        p,
      );
      canvas.drawLine(const Offset(7, 9), const Offset(17, 9), p);
      canvas.drawLine(const Offset(7, 13), const Offset(14, 13), p);
    } else {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(3, 6, 18, 14),
          const Radius.circular(3),
        ),
        p,
      );
      canvas.drawPath(
        Path()
          ..moveTo(4, 8)
          ..lineTo(12, 14)
          ..lineTo(20, 8),
        p,
      );
      // Shape cue for unread mail; the actual notification unread dot stays server-driven.
      canvas.drawCircle(const Offset(19, 5), 3, Paint()..color = ink);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ActionPainter old) => old.icon != icon || old.ink != ink;
}
