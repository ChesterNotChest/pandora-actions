import 'package:flutter/material.dart';

/// 首页参考图里的通知铃铛：墨色描边 + 鲑鱼填充。
///
/// 只作为 [NotificationBell] 的可选图标传入首页；共享默认图标不变。
class HomeBellIcon extends StatelessWidget {
  const HomeBellIcon({
    super.key,
    required this.size,
    required this.color,
    required this.fill,
  });

  final double size;
  final Color color;
  final Color fill;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _HomeBellPainter(color: color, fill: fill),
  );
}

class _HomeBellPainter extends CustomPainter {
  const _HomeBellPainter({required this.color, required this.fill});

  final Color color;
  final Color fill;

  @override
  void paint(Canvas canvas, Size size) {
    final double unit = size.width / 24;
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(unit);

    final Paint stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.7
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final Paint bodyFill = Paint()
      ..color = fill
      ..style = PaintingStyle.fill;

    final Path body = Path()
      ..moveTo(-8, 4)
      ..lineTo(8, 4)
      ..lineTo(6, 1)
      ..lineTo(6, -4)
      ..cubicTo(6, -9.3, -6, -9.3, -6, -4)
      ..lineTo(-6, 1)
      ..close();
    canvas.drawPath(body, bodyFill);
    canvas.drawPath(body, stroke);
    canvas.drawLine(const Offset(0, -12), const Offset(0, -10), stroke);
    final Path clapper = Path()
      ..moveTo(-2, 7)
      ..quadraticBezierTo(0, 9.2, 2, 7);
    canvas.drawPath(clapper, stroke);

    canvas.restore();
  }

  @override
  bool shouldRepaint(_HomeBellPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.fill != fill;
}
