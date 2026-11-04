import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// 仅首页使用的语义色与首页专属背景渐变。
///
/// 不替换 [AppColors]：全局圆角、字级、任务标签与共享日历默认色保持不变。
/// 首页通过 [HomePalette.of] 取用；其他页面不应读取本扩展。
@immutable
class HomePalette extends ThemeExtension<HomePalette> {
  const HomePalette({
    required this.backgroundStart,
    required this.backgroundMid,
    required this.backgroundEnd,
    required this.card,
    required this.cardBorder,
    required this.ink,
    required this.inkMuted,
    required this.inkFaint,
    required this.rule,
    required this.itemFill,
    required this.itemBorder,
    required this.accent,
    required this.taskPreviewNoTag,
    required this.taskPreviewInk,
    required this.taskPreviewBorder,
    required this.plusPill,
    required this.bellFill,
  });

  final Color backgroundStart;
  final Color backgroundMid;
  final Color backgroundEnd;

  /// 0.91 alpha 的卡面；深色单独映射，不能把浅色卡面带进深色。
  final Color card;
  final Color cardBorder;
  final Color ink;
  final Color inkMuted;
  final Color inkFaint;
  final Color rule;
  final Color itemFill;
  final Color itemBorder;
  final Color accent;

  /// 无有效标签时首页任务预览的局部 fallback；全局仍用 #E5E8E5。
  final Color taskPreviewNoTag;
  final Color taskPreviewInk;
  final Color taskPreviewBorder;
  final Color plusPill;

  /// 首页通知铃铛的鲑鱼填充；其他页面仍使用共享 PaperIcon。
  final Color bellFill;

  static const double cardOpacity = .91;
  static const double itemBorderOpacity = .6;
  static const double previewBorderWidth = .9;

  static const HomePalette light = HomePalette(
    backgroundStart: Color(0xFFE4F5FF),
    backgroundMid: Color(0xFFF3FAFF),
    backgroundEnd: Color(0xFFFFFFFF),
    card: Color(0xE8FFFFFF),
    cardBorder: Color(0xFFADB5B5),
    ink: Color(0xFF303A3A),
    inkMuted: Color(0xFF737C7B),
    inkFaint: Color(0xFF89908F),
    rule: Color(0xFFCCD2D2),
    itemFill: Color(0xFFEDF0ED),
    itemBorder: Color(0xFFDBE0DB),
    accent: Color(0xFFFFDDA2),
    taskPreviewNoTag: Color(0xFFE6EAE6),
    taskPreviewInk: Color(0xFF53605B),
    taskPreviewBorder: Color(0xFFB5BCBC),
    plusPill: Color(0xFFF5E7CC),
    bellFill: Color(0xFFEFAC98),
  );

  static const HomePalette dark = HomePalette(
    backgroundStart: Color(0xFF1E2528),
    backgroundMid: Color(0xFF242A2B),
    backgroundEnd: Color(0xFF2A2F2F),
    card: Color(0xF02C3131),
    cardBorder: Color(0xFF6A7474),
    ink: Color(0xFFECF2F1),
    inkMuted: Color(0xFFAEB8B7),
    inkFaint: Color(0xFF919C9B),
    rule: Color(0xFF46504F),
    itemFill: Color(0xFF343B3A),
    itemBorder: Color(0xFF4C5654),
    accent: Color(0xFF7A6334),
    taskPreviewNoTag: Color(0xFF3A4443),
    taskPreviewInk: Color(0xFFAEB8B7),
    taskPreviewBorder: Color(0xFF6A7474),
    plusPill: Color(0xFF5E4F2F),
    bellFill: Color(0xFFD99A8A),
  );

  static HomePalette of(BuildContext context) =>
      Theme.of(context).extension<HomePalette>() ??
      (Theme.of(context).brightness == Brightness.dark ? dark : light);

  /// 保留标签原色，只在原有文字颜色不可读时切换前景色。
  static Color readableInk(Color background, Color preferred) {
    double contrast(Color foreground) {
      final double a = foreground.computeLuminance();
      final double b = background.computeLuminance();
      return ((a > b ? a : b) + .05) / ((a < b ? a : b) + .05);
    }

    if (contrast(preferred) >= 4.5) return preferred;
    return contrast(Colors.black) >= contrast(Colors.white)
        ? Colors.black
        : Colors.white;
  }

  Gradient get backgroundGradient => HomeBackgroundGradient(
    start: backgroundStart,
    mid: backgroundMid,
    end: backgroundEnd,
  );

  /// SVG `linearGradient` 的 objectBoundingBox 等价物理终点。
  ///
  /// 归一化投影 `t=(0.35*x/w+y/h)/1.1225` 不能写成 `(0.35w,h)`。
  static Offset gradientEndFor(Size size) {
    if (size.width <= 0 || size.height <= 0) return Offset.zero;
    const double norm = 1.1225;
    final double kx = .35 / (norm * size.width);
    final double ky = 1 / (norm * size.height);
    final double q = kx * kx + ky * ky;
    return Offset(kx / q, ky / q);
  }

  @override
  HomePalette copyWith({
    Color? backgroundStart,
    Color? backgroundMid,
    Color? backgroundEnd,
    Color? card,
    Color? cardBorder,
    Color? ink,
    Color? inkMuted,
    Color? inkFaint,
    Color? rule,
    Color? itemFill,
    Color? itemBorder,
    Color? accent,
    Color? taskPreviewNoTag,
    Color? taskPreviewInk,
    Color? taskPreviewBorder,
    Color? plusPill,
    Color? bellFill,
  }) => HomePalette(
    backgroundStart: backgroundStart ?? this.backgroundStart,
    backgroundMid: backgroundMid ?? this.backgroundMid,
    backgroundEnd: backgroundEnd ?? this.backgroundEnd,
    card: card ?? this.card,
    cardBorder: cardBorder ?? this.cardBorder,
    ink: ink ?? this.ink,
    inkMuted: inkMuted ?? this.inkMuted,
    inkFaint: inkFaint ?? this.inkFaint,
    rule: rule ?? this.rule,
    itemFill: itemFill ?? this.itemFill,
    itemBorder: itemBorder ?? this.itemBorder,
    accent: accent ?? this.accent,
    taskPreviewNoTag: taskPreviewNoTag ?? this.taskPreviewNoTag,
    taskPreviewInk: taskPreviewInk ?? this.taskPreviewInk,
    taskPreviewBorder: taskPreviewBorder ?? this.taskPreviewBorder,
    plusPill: plusPill ?? this.plusPill,
    bellFill: bellFill ?? this.bellFill,
  );

  @override
  HomePalette lerp(ThemeExtension<HomePalette>? other, double t) {
    if (other is! HomePalette) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return HomePalette(
      backgroundStart: mix(backgroundStart, other.backgroundStart),
      backgroundMid: mix(backgroundMid, other.backgroundMid),
      backgroundEnd: mix(backgroundEnd, other.backgroundEnd),
      card: mix(card, other.card),
      cardBorder: mix(cardBorder, other.cardBorder),
      ink: mix(ink, other.ink),
      inkMuted: mix(inkMuted, other.inkMuted),
      inkFaint: mix(inkFaint, other.inkFaint),
      rule: mix(rule, other.rule),
      itemFill: mix(itemFill, other.itemFill),
      itemBorder: mix(itemBorder, other.itemBorder),
      accent: mix(accent, other.accent),
      taskPreviewNoTag: mix(taskPreviewNoTag, other.taskPreviewNoTag),
      taskPreviewInk: mix(taskPreviewInk, other.taskPreviewInk),
      taskPreviewBorder: mix(taskPreviewBorder, other.taskPreviewBorder),
      plusPill: mix(plusPill, other.plusPill),
      bellFill: mix(bellFill, other.bellFill),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is HomePalette &&
      other.backgroundStart == backgroundStart &&
      other.backgroundMid == backgroundMid &&
      other.backgroundEnd == backgroundEnd &&
      other.card == card &&
      other.cardBorder == cardBorder &&
      other.ink == ink &&
      other.inkMuted == inkMuted &&
      other.inkFaint == inkFaint &&
      other.rule == rule &&
      other.itemFill == itemFill &&
      other.itemBorder == itemBorder &&
      other.accent == accent &&
      other.taskPreviewNoTag == taskPreviewNoTag &&
      other.taskPreviewInk == taskPreviewInk &&
      other.taskPreviewBorder == taskPreviewBorder &&
      other.plusPill == plusPill &&
      other.bellFill == bellFill;

  @override
  int get hashCode => Object.hashAll(<Object>[
    backgroundStart,
    backgroundMid,
    backgroundEnd,
    card,
    cardBorder,
    ink,
    inkMuted,
    inkFaint,
    rule,
    itemFill,
    itemBorder,
    accent,
    taskPreviewNoTag,
    taskPreviewInk,
    taskPreviewBorder,
    plusPill,
    bellFill,
  ]);
}

/// 首页参考 SVG 的 objectBoundingBox 渐变在真实矩形上的线性 shader。
class HomeBackgroundGradient extends Gradient {
  const HomeBackgroundGradient({
    required this.start,
    required this.mid,
    required this.end,
  }) : super(colors: const <Color>[], stops: _stops);

  final Color start;
  final Color mid;
  final Color end;

  static const List<double> _stops = <double>[0, .52, 1];

  List<Color> get gradientColors => <Color>[start, mid, end];

  @override
  Shader createShader(Rect rect, {TextDirection? textDirection}) {
    final Offset delta = HomePalette.gradientEndFor(rect.size);
    return ui.Gradient.linear(
      rect.topLeft,
      rect.topLeft + delta,
      gradientColors,
      _stops,
      TileMode.clamp,
    );
  }

  @override
  HomeBackgroundGradient scale(double factor) => HomeBackgroundGradient(
    start: Color.lerp(null, start, factor)!,
    mid: Color.lerp(null, mid, factor)!,
    end: Color.lerp(null, end, factor)!,
  );

  @override
  HomeBackgroundGradient withOpacity(double opacity) => HomeBackgroundGradient(
    start: start.withValues(alpha: opacity),
    mid: mid.withValues(alpha: opacity),
    end: end.withValues(alpha: opacity),
  );

  @override
  bool operator ==(Object other) =>
      other is HomeBackgroundGradient &&
      other.start == start &&
      other.mid == mid &&
      other.end == end;

  @override
  int get hashCode => Object.hash(start, mid, end);
}
