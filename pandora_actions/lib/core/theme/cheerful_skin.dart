import 'package:flutter/material.dart';

/// 通用的视觉变体参数；不承载页面、会话或业务状态。
@immutable
class CheerfulSkin extends ThemeExtension<CheerfulSkin> {
  const CheerfulSkin({
    required this.primary,
    required this.onPrimary,
    required this.navInk,
  });
  final Color primary;
  final Color onPrimary;
  final Color navInk;
  static CheerfulSkin? maybeOf(BuildContext context) =>
      Theme.of(context).extension<CheerfulSkin>();
  static bool enabled(BuildContext context) => maybeOf(context) != null;
  @override
  CheerfulSkin copyWith({Color? primary, Color? onPrimary, Color? navInk}) =>
      CheerfulSkin(
        primary: primary ?? this.primary,
        onPrimary: onPrimary ?? this.onPrimary,
        navInk: navInk ?? this.navInk,
      );
  @override
  CheerfulSkin lerp(covariant CheerfulSkin? other, double t) => other == null
      ? this
      : CheerfulSkin(
          primary: Color.lerp(primary, other.primary, t)!,
          onPrimary: Color.lerp(onPrimary, other.onPrimary, t)!,
          navInk: Color.lerp(navInk, other.navInk, t)!,
        );
}
