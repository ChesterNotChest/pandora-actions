import 'package:flutter/material.dart';

/// Outline symbols for the light admin workspace. All geometry is drawn in
/// logical coordinates so that Web zoom never scales a bitmap.
enum EditorialGlyph {
  target,
  upload,
  people,
  organization,
  document,
  history,
  archive,
  plus,
  minus,
  close,
  back,
  right,
  left,
  down,
  up,
  search,
  handle,
  filter,
  sort,
  check,
  more,
  vertical,
  edit,
  calendar,
  save,
  lock,
  logout,
  eye,
  eyeOff,
  person,
  bell,
  info,
  warning,
  refresh,
  home,
  list,
  spark,
}

class EditorialIcon extends StatelessWidget {
  const EditorialIcon(
    this.glyph, {
    super.key,
    required this.color,
    this.size = 16,
    this.semanticLabel,
  });
  final EditorialGlyph glyph;
  final Color color;
  final double size;
  final String? semanticLabel;
  @override
  Widget build(BuildContext context) {
    final icon = CustomPaint(
      size: Size.square(size),
      painter: EditorialIconPainter(glyph, color),
    );
    return semanticLabel == null
        ? icon
        : Semantics(label: semanticLabel, image: true, child: icon);
  }
}

class EditorialIconPainter extends CustomPainter {
  const EditorialIconPainter(this.glyph, this.color);
  final EditorialGlyph glyph;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint()..color = color;
    canvas.save();
    canvas.scale(size.width / 16, size.height / 16);
    void line(double x, double y, double u, double v) =>
        canvas.drawLine(Offset(x, y), Offset(u, v), pen);
    void box(double x, double y, double w, double h) =>
        canvas.drawRect(Rect.fromLTWH(x, y, w, h), pen);
    void circle(double x, double y, double r) =>
        canvas.drawCircle(Offset(x, y), r, pen);
    void dot(double x, double y, [double r = 1]) =>
        canvas.drawCircle(Offset(x, y), r, fill);
    void path(List<double> points) {
      final p = Path()..moveTo(points[0], points[1]);
      for (int i = 2; i < points.length; i += 2) {
        p.lineTo(points[i], points[i + 1]);
      }
      canvas.drawPath(p, pen);
    }

    switch (glyph) {
      case EditorialGlyph.target:
        circle(8, 8, 6);
        dot(8, 8, 2.1);
        line(.5, 8, 2.5, 8);
        line(13.5, 8, 15.5, 8);
        line(8, .5, 8, 2.5);
        line(8, 13.5, 8, 15.5);
      case EditorialGlyph.people:
        circle(5.4, 5, 2.5);
        circle(12.3, 6.1, 1.9);
        canvas.drawPath(
          Path()
            ..moveTo(1, 13.5)
            ..quadraticBezierTo(5.4, 7.2, 9.8, 13.5)
            ..moveTo(10.2, 12.3)
            ..quadraticBezierTo(13, 9.2, 15.5, 13.5),
          pen,
        );
      case EditorialGlyph.organization:
        box(5.3, 1.4, 5.4, 4);
        line(8, 5.4, 8, 8.6);
        path([2.6, 11.5, 2.6, 8.6, 13.4, 8.6, 13.4, 11.5]);
        box(1, 11.5, 3.2, 2.8);
        box(11.8, 11.5, 3.2, 2.8);
      case EditorialGlyph.upload:
        path([3.7, 8, 3.7, 14, 12.3, 14, 12.3, 8]);
        line(8, 1, 8, 9);
        path([4.5, 4.7, 8, 1, 11.5, 4.7]);
      case EditorialGlyph.document:
        box(2.5, 1.2, 11, 13.6);
        line(5, 5, 11, 5);
        line(5, 8, 11, 8);
        line(5, 11, 9, 11);
      case EditorialGlyph.history:
        circle(8.4, 8.4, 6.1);
        path([8.4, 4.7, 8.4, 8.4, 12, 9.9]);
        line(1, 4, 4, 1);
      case EditorialGlyph.archive:
        box(1.5, 2, 13, 3);
        box(2.8, 5, 10.4, 9);
        line(6, 8, 10, 8);
      case EditorialGlyph.check:
        path([2, 8, 6, 12, 14, 4]);
      case EditorialGlyph.close:
        line(3, 3, 13, 13);
        line(13, 3, 3, 13);
      case EditorialGlyph.handle:
        for (final y in [4.5, 8.0, 11.5]) {
          line(2.5, y, 13.5, y);
        }
      case EditorialGlyph.plus:
        line(3, 8, 13, 8);
        line(8, 3, 8, 13);
      case EditorialGlyph.minus:
        line(3, 8, 13, 8);
      case EditorialGlyph.filter:
        path([1.5, 2, 14.5, 2, 9.5, 8, 9.5, 12, 6.5, 14, 6.5, 8, 1.5, 2]);
      case EditorialGlyph.sort:
        path([4, 6, 8, 1.7, 12, 6]);
        path([4, 10, 8, 14.3, 12, 10]);
      case EditorialGlyph.search:
        circle(6.5, 6.5, 4.8);
        line(10, 10, 14.5, 14.5);
      case EditorialGlyph.right:
        path([5.5, 3, 11, 8, 5.5, 13]);
      case EditorialGlyph.left:
        path([10.5, 3, 5, 8, 10.5, 13]);
      case EditorialGlyph.down:
        path([3, 5.5, 8, 11, 13, 5.5]);
      case EditorialGlyph.up:
        path([3, 10.5, 8, 5, 13, 10.5]);
      case EditorialGlyph.back:
        path([7, 3, 2, 8, 7, 13]);
        line(2, 8, 15, 8);
      case EditorialGlyph.more:
        for (final x in [3.0, 8.0, 13.0]) {
          dot(x, 8);
        }
      case EditorialGlyph.vertical:
        for (final y in [3.0, 8.0, 13.0]) {
          dot(8, y);
        }
      case EditorialGlyph.edit:
        path([2, 14, 3, 10, 11.5, 1.5, 14.5, 4.5, 6, 13, 2, 14]);
        line(9.5, 3.5, 12.5, 6.5);
      case EditorialGlyph.calendar:
        box(2, 3.5, 12, 10.5);
        line(2, 7, 14, 7);
        line(5, 1, 5, 5);
        line(11, 1, 11, 5);
      case EditorialGlyph.save:
        box(2, 2, 12, 12);
        box(5, 2, 6, 4);
        box(5, 9, 6, 5);
      case EditorialGlyph.person:
        circle(8, 5, 3);
        canvas.drawPath(
          Path()
            ..moveTo(2, 14)
            ..quadraticBezierTo(8, 5.5, 14, 14),
          pen,
        );
      case EditorialGlyph.lock:
        box(3, 7, 10, 7);
        canvas.drawPath(
          Path()
            ..moveTo(5, 7)
            ..lineTo(5, 4)
            ..cubicTo(5, 0, 11, 0, 11, 4)
            ..lineTo(11, 7),
          pen,
        );
        line(8, 9, 8, 12);
      case EditorialGlyph.logout:
        path([8, 2, 2, 2, 2, 14, 8, 14]);
        line(6, 8, 15, 8);
        path([11, 4, 15, 8, 11, 12]);
      case EditorialGlyph.eye || EditorialGlyph.eyeOff:
        canvas.drawPath(
          Path()
            ..moveTo(1, 8)
            ..quadraticBezierTo(8, -1, 15, 8)
            ..quadraticBezierTo(8, 17, 1, 8),
          pen,
        );
        circle(8, 8, 2);
        if (glyph == EditorialGlyph.eyeOff) line(2, 1, 14, 15);
      case EditorialGlyph.info:
        circle(8, 8, 6.5);
        dot(8, 5, .8);
        line(8, 7, 8, 12);
      case EditorialGlyph.warning:
        path([8, 1, 15, 14, 1, 14, 8, 1]);
        dot(8, 11.5, .8);
        line(8, 6, 8, 9.5);
      case EditorialGlyph.refresh:
        canvas.drawArc(const Rect.fromLTWH(2, 2, 12, 12), .1, 5.5, false, pen);
        path([9, 5, 13, 5, 13, 1]);
      case EditorialGlyph.home:
        path([1, 7, 8, 1, 15, 7, 13, 7, 13, 14, 3, 14, 3, 7, 1, 7]);
      case EditorialGlyph.list:
        for (final y in [3.5, 8.0, 12.5]) {
          dot(2.5, y, .8);
          line(5, y, 14, y);
        }
      case EditorialGlyph.bell:
        canvas.drawPath(
          Path()
            ..moveTo(2, 12)
            ..cubicTo(5, 10, 1, 2, 8, 2)
            ..cubicTo(15, 2, 11, 10, 14, 12)
            ..close(),
          pen,
        );
        line(6, 14.5, 10, 14.5);
      case EditorialGlyph.spark:
        path([8, 1, 10, 6, 15, 8, 10, 10, 8, 15, 6, 10, 1, 8, 6, 6, 8, 1]);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(EditorialIconPainter oldDelegate) =>
      oldDelegate.glyph != glyph || oldDelegate.color != color;
}
