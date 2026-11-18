import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'cheerful_art.dart';

Color stationeryTint(BuildContext context) {
  final c = AppTheme.colors(context);
  final accent = CheerfulPanel.of(context)?.accent;
  if (accent != null) {
    return switch (accent) {
      CheerfulAccent.sky => c.sky,
      CheerfulAccent.mint => c.mint,
      CheerfulAccent.lilac => c.lilac,
      CheerfulAccent.butter => c.butter,
      CheerfulAccent.coral => c.coral,
    };
  }
  return switch (CheerfulArtScope.of(context)) {
    CheerfulMotif.checklist => c.mint,
    CheerfulMotif.journal => c.sky,
    CheerfulMotif.envelope => c.coral,
    CheerfulMotif.bulb => c.butter,
    CheerfulMotif.coffee => c.lilac,
    CheerfulMotif.calendar => c.coral,
    CheerfulMotif.cat || CheerfulMotif.ruler => c.sky,
    CheerfulMotif.portrait || CheerfulMotif.bookmark => c.lilac,
    CheerfulMotif.signpost || CheerfulMotif.letter => c.coral,
    CheerfulMotif.pencil => c.butter,
    CheerfulMotif.leaf => c.mint,
  };
}

/// Existing business content retains its callbacks; the illustration has a separate slot.
class CheerfulIllustratedRow extends StatelessWidget {
  const CheerfulIllustratedRow({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    if (!CheerfulSkin.enabled(context)) return child;
    return LayoutBuilder(
      builder: (context, box) {
        final show =
            MediaQuery.sizeOf(context).width >= 360 &&
            MediaQuery.textScalerOf(context).scale(1) <= 1.3 &&
            box.maxWidth >= 240 &&
            (!box.maxHeight.isFinite || box.maxHeight >= 48);
        if (!show) return child;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(child: child),
            const SizedBox(width: 12),
            CheerfulArt(
              key: const ValueKey('cheerful-content-art'),
              size:
                  box.maxWidth >= 320 &&
                      (!box.maxHeight.isFinite || box.maxHeight >= 60)
                  ? const Size(80, 60)
                  : const Size(64, 48),
            ),
          ],
        );
      },
    );
  }
}

/// A short highlighter band sits behind a heading, never over business text.
class CheerfulMarker extends StatelessWidget {
  const CheerfulMarker({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => !CheerfulSkin.enabled(context)
      ? child
      : Align(
          alignment: AlignmentDirectional.centerStart,
          widthFactor: 1,
          heightFactor: 1,
          child: CustomPaint(
            painter: _MarkerPainter(stationeryTint(context)),
            child: child,
          ),
        );
}

class _MarkerPainter extends CustomPainter {
  const _MarkerPainter(this.tint);
  final Color tint;
  @override
  bool? hitTest(Offset position) => false;
  @override
  void paint(Canvas canvas, Size size) {
    if (size.height < 10) return;
    canvas.drawPath(
      Path()
        ..moveTo(0, size.height - 7)
        ..lineTo(size.width, size.height - 9)
        ..lineTo(size.width - 2, size.height - 1)
        ..lineTo(1, size.height)
        ..close(),
      Paint()..color = tint,
    );
  }

  @override
  bool shouldRepaint(_MarkerPainter old) => old.tint != tint;
}

/// Explicit panel trims occupy only the existing padded card margin.
/// Unassigned cards remain plain, preventing repeated tape/stars on long pages.
class CheerfulCardTrim extends StatelessWidget {
  const CheerfulCardTrim({super.key, required this.child, this.enabled = true});
  final Widget child;
  final bool enabled;
  @override
  Widget build(BuildContext context) {
    final panel = CheerfulPanel.of(context);
    final show =
        enabled &&
        CheerfulSkin.enabled(context) &&
        panel != null &&
        MediaQuery.sizeOf(context).width >= 360 &&
        MediaQuery.textScalerOf(context).scale(1) <= 1.3;
    return CustomPaint(
      key: const ValueKey('cheerful-card-trim'),
      painter: show
          ? _PanelTrimPainter(
              stationeryTint(context),
              AppTheme.colors(context).ink,
              panel.edgeTreatment,
            )
          : null,
      child: child,
    );
  }
}

class _PanelTrimPainter extends CustomPainter {
  const _PanelTrimPainter(this.tint, this.ink, this.edge);
  final Color tint, ink;
  final CheerfulEdge edge;
  @override
  bool? hitTest(Offset position) => false;
  @override
  void paint(Canvas canvas, Size size) {
    if (size.width < 80 || size.height < 32) return;
    final p = Paint()
      ..color = tint
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    switch (edge) {
      case CheerfulEdge.bookmark:
        final flag = Path()
          ..moveTo(size.width - 52, 0)
          ..lineTo(size.width - 30, 0)
          ..lineTo(size.width - 30, 13)
          ..lineTo(size.width - 41, 9)
          ..lineTo(size.width - 52, 13)
          ..close();
        canvas.drawPath(flag, p);
        canvas.drawPath(
          flag,
          Paint()
            ..color = ink.withValues(alpha: .65)
            ..style = PaintingStyle.stroke
            ..strokeWidth = .9,
        );
      case CheerfulEdge.underline:
        canvas.drawLine(
          Offset(24, size.height - 7),
          Offset(65, size.height - 7),
          p,
        );
      case CheerfulEdge.corners:
        p
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3;
        canvas.drawPath(
          Path()
            ..moveTo(size.width - 30, 7)
            ..lineTo(size.width - 8, 7)
            ..lineTo(size.width - 8, 20),
          p,
        );
      case CheerfulEdge.tape:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(size.width - 72, 0, 42, 10),
            const Radius.circular(2),
          ),
          p,
        );
      case CheerfulEdge.stitches:
        for (var x = 24.0; x < 62; x += 8) {
          canvas.drawLine(
            Offset(x, size.height - 7),
            Offset(x + 3, size.height - 7),
            p,
          );
        }
    }
  }

  @override
  bool shouldRepaint(_PanelTrimPainter old) =>
      old.tint != tint || old.ink != ink || old.edge != edge;
}

class CheerfulRuledPaper extends StatelessWidget {
  const CheerfulRuledPaper({
    super.key,
    required this.child,
    required this.lineHeight,
  });
  final Widget child;
  final double lineHeight;
  @override
  Widget build(BuildContext context) => !CheerfulSkin.enabled(context)
      ? child
      : CustomPaint(
          painter: _RulePainter(AppTheme.colors(context).hairline, lineHeight),
          child: child,
        );
}

class _RulePainter extends CustomPainter {
  const _RulePainter(this.color, this.height);
  final Color color;
  final double height;
  @override
  bool? hitTest(Offset position) => false;
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color.withValues(alpha: .16)
      ..strokeWidth = .6;
    for (var y = height; y < size.height; y += height) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), p);
    }
  }

  @override
  bool shouldRepaint(_RulePainter old) =>
      old.color != color || old.height != height;
}

/// Small stationery marks in an independent gap, never in a business row.
class CheerfulDoodleDivider extends StatelessWidget {
  const CheerfulDoodleDivider({super.key});
  @override
  Widget build(BuildContext context) {
    if (!CheerfulSkin.enabled(context) ||
        MediaQuery.sizeOf(context).width < 360 ||
        MediaQuery.textScalerOf(context).scale(1) > 1.3) {
      return const SizedBox.shrink();
    }
    return ExcludeSemantics(
      child: IgnorePointer(
        child: SizedBox(
          height: 12,
          width: double.infinity,
          child: CustomPaint(
            key: const ValueKey('cheerful-doodle-divider'),
            painter: _DoodlePainter(
              stationeryTint(context),
              AppTheme.colors(context).hairline,
              CheerfulArtScope.of(context),
            ),
          ),
        ),
      ),
    );
  }
}

class _DoodlePainter extends CustomPainter {
  const _DoodlePainter(this.tint, this.ink, this.motif);
  final Color tint, ink;
  final CheerfulMotif motif;
  @override
  bool? hitTest(Offset position) => false;
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final p = Paint()
      ..color = ink.withValues(alpha: .35)
      ..strokeWidth = .7
      ..strokeCap = StrokeCap.round;
    for (var x = 14.0; x < size.width - 14; x += 7) {
      if ((x - center.dx).abs() < 15) continue;
      canvas.drawLine(Offset(x, 6), Offset(x + 2, 6), p);
    }
    final accent = Paint()
      ..color = tint
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      center + const Offset(-8, 1),
      center + const Offset(0, -1),
      accent,
    );
    canvas.drawLine(
      center + const Offset(4, 1),
      center + const Offset(9, 0),
      accent,
    );
  }

  @override
  bool shouldRepaint(_DoodlePainter old) =>
      old.tint != tint || old.ink != ink || old.motif != motif;
}
