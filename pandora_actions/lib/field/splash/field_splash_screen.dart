import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

const Duration fieldSplashMinimumDuration = Duration(seconds: 3);

Duration remainingSplashDelay({
  required DateTime startedAt,
  required DateTime now,
  required Duration minimum,
}) {
  final elapsed = now.difference(startedAt);
  return elapsed >= minimum ? Duration.zero : minimum - elapsed;
}

/// 与员工端纸张、手绘边框及柔和配色一致的开屏；动画有限，不循环等待网络。
class FieldSplashScreen extends StatefulWidget {
  const FieldSplashScreen({super.key, this.showProgress = true});
  final bool showProgress;
  @override
  State<FieldSplashScreen> createState() => _FieldSplashScreenState();
}

class _FieldSplashScreenState extends State<FieldSplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animation = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  );
  bool _started = false;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _animation.value = 1;
    } else if (!_started) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !MediaQuery.disableAnimationsOf(context)) {
          _animation.forward();
        }
      });
    }
    _started = true;
  }

  @override
  void dispose() {
    _animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.colors(context);
    final theme = Theme.of(context);
    return Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              colors.sky.withValues(alpha: .4),
              colors.paper,
              colors.butter.withValues(alpha: .3),
            ],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
              child: Semantics(
                label: 'Pandora Actions 正在启动',
                container: true,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ExcludeSemantics(
                      child: AnimatedBuilder(
                        animation: _animation,
                        builder: (context, _) => SizedBox(
                          width: 280,
                          height: 260,
                          child: CustomPaint(
                            painter: _PlannerPainter(colors, _animation.value),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      'Pandora Actions',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        color: colors.ink,
                        fontWeight: FontWeight.w800,
                        letterSpacing: .2,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      '把今天，安排得刚刚好',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: colors.inkMuted,
                        height: 1.5,
                      ),
                    ),
                    if (widget.showProgress) ...[
                      const SizedBox(height: 30),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: colors.surface,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: colors.hairline.withValues(alpha: .45),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            ExcludeSemantics(
                              child: Icon(
                                Icons.auto_awesome_rounded,
                                size: 16,
                                color: colors.inkMuted,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                '正在准备…',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: colors.inkMuted,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PlannerPainter extends CustomPainter {
  _PlannerPainter(this.colors, this.progress);
  final AppColors colors;
  final double progress;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 280, size.height / 260);
    final ink = Paint()
      ..color = colors.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    void oval(Rect rect, Color color) =>
        canvas.drawOval(rect, Paint()..color = color);
    void rounded(Rect rect, double radius, Color color, {bool border = true}) {
      final shape = RRect.fromRectAndRadius(rect, Radius.circular(radius));
      canvas.drawRRect(shape, Paint()..color = color);
      if (border) canvas.drawRRect(shape, ink);
    }

    void star(Offset center, double radius, Color color) {
      final path = Path();
      for (var i = 0; i < 8; i++) {
        final angle = -math.pi / 2 + i * math.pi / 4;
        final r = i.isEven ? radius : radius * .32;
        final point = center + Offset(math.cos(angle) * r, math.sin(angle) * r);
        if (i == 0) {
          path.moveTo(point.dx, point.dy);
        } else {
          path.lineTo(point.dx, point.dy);
        }
      }
      path.close();
      canvas.drawPath(path, Paint()..color = color);
      canvas.drawPath(path, ink);
    }

    oval(
      const Rect.fromLTWH(33, 219, 217, 22),
      colors.ink.withValues(alpha: .08),
    );
    final enter = Curves.easeOutBack.transform((progress * 2).clamp(0, 1));
    canvas.translate(0, (1 - enter) * 22);
    star(const Offset(237, 40), 15, colors.butter);
    star(const Offset(32, 150), 10, colors.coral);
    oval(const Rect.fromLTWH(24, 50, 10, 10), colors.mint);
    oval(const Rect.fromLTWH(245, 178, 9, 9), colors.sky);
    // 纸张背面和露出的圆太阳。
    oval(const Rect.fromLTWH(34, 20, 78, 78), colors.butter);
    canvas.drawArc(
      const Rect.fromLTWH(34, 20, 78, 78),
      math.pi,
      math.pi,
      false,
      ink,
    );
    for (var i = 0; i < 3; i++) {
      final x = 44.0 + i * 27;
      canvas.drawLine(Offset(x, 17), Offset(x - 3, 9), ink);
    }
    canvas.save();
    canvas.translate(143, 137);
    canvas.rotate(-.075 + math.sin(progress * math.pi * 2) * .016);
    rounded(const Rect.fromLTWH(-83, -91, 166, 183), 19, colors.mint);
    canvas.translate(-8, -6);
    rounded(const Rect.fromLTWH(-83, -91, 166, 183), 19, colors.surface);
    rounded(const Rect.fromLTWH(-27, -100, 54, 24), 9, colors.sky);
    // 笑脸和逐一勾选的三条清单。
    oval(const Rect.fromLTWH(-15, -55, 5, 7), colors.ink);
    oval(const Rect.fromLTWH(15, -55, 5, 7), colors.ink);
    canvas.drawArc(
      const Rect.fromLTWH(-7, -50, 20, 14),
      0,
      math.pi,
      false,
      ink,
    );
    oval(const Rect.fromLTWH(-30, -43, 13, 6), colors.coral);
    oval(const Rect.fromLTWH(24, -43, 13, 6), colors.coral);
    for (var i = 0; i < 3; i++) {
      final y = -10.0 + 30 * i;
      rounded(
        Rect.fromLTWH(-57, y, 19, 19),
        6,
        [colors.butter, colors.mint, colors.coral][i],
      );
      canvas.drawLine(
        Offset(-23, y + 6),
        Offset(51.0 - i * 8, y + 6),
        ink..color = colors.ink.withValues(alpha: .7),
      );
      canvas.drawLine(
        Offset(-23, y + 14),
        Offset(23.0 - i * 5, y + 14),
        ink..color = colors.ink.withValues(alpha: .2),
      );
      ink.color = colors.ink;
      final t = ((progress - .18 - i * .19) / .18).clamp(0.0, 1.0);
      final tick = Path()
        ..moveTo(-53, y + 9)
        ..lineTo(-49, y + 13)
        ..lineTo(-42, y + 5);
      final metric = tick.computeMetrics().first;
      canvas.drawPath(metric.extractPath(0, metric.length * t), ink);
    }
    canvas.restore();
    // 侧边铅笔保持完整轮廓，沿纸张轻轻落位。
    canvas.save();
    canvas.translate(225, 132);
    canvas.rotate(.32);
    rounded(const Rect.fromLTWH(-8, -40, 16, 88), 5, colors.butter);
    rounded(const Rect.fromLTWH(-8, -48, 16, 15), 4, colors.coral);
    final tip = Path()
      ..moveTo(-8, 48)
      ..lineTo(0, 64)
      ..lineTo(8, 48)
      ..close();
    canvas.drawPath(tip, Paint()..color = colors.surface);
    canvas.drawPath(tip, ink);
    canvas.drawLine(const Offset(0, 57), const Offset(0, 63), ink);
    canvas.restore();
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PlannerPainter oldDelegate) =>
      progress != oldDelegate.progress || colors != oldDelegate.colors;
}
