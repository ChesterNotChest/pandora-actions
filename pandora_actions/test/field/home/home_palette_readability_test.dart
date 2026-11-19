import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';

double contrast(Color a, Color b) {
  final double x = a.computeLuminance();
  final double y = b.computeLuminance();
  return ((x > y ? x : y) + .05) / ((x < y ? x : y) + .05);
}

void main() {
  test('深色首页相邻月日期在卡面上保持可读', () {
    for (final Color background in <Color>[
      HomePalette.dark.backgroundStart,
      HomePalette.dark.backgroundMid,
      HomePalette.dark.backgroundEnd,
    ]) {
      final Color card = Color.alphaBlend(HomePalette.dark.card, background);
      expect(
        contrast(HomePalette.dark.inkFaint, card),
        greaterThanOrEqualTo(4.5),
      );
    }
  });

  for (final AppColors colors in <AppColors>[
    AppColors.fieldLight,
    AppColors.dark,
  ]) {
    test('首页标签原色保留且极端标签颜色上的标题和状态可读 ${colors.brightness}', () {
      final HomePalette palette = colors.brightness == Brightness.dark
          ? HomePalette.dark
          : HomePalette.light;
      for (final String hex in <String>[
        '#000000',
        '#FFFFFF',
        '#FF0000',
        '#00FF00',
        '#0000FF',
      ]) {
        final Color fill = colors.tagTint(hex);
        for (final Color preferred in <Color>[
          palette.ink,
          palette.taskPreviewInk,
        ]) {
          final Color ink = AppColors.readableInk(fill, preferred);
          expect(contrast(ink, fill), greaterThanOrEqualTo(4.5), reason: hex);
          if (contrast(preferred, fill) >= 4.5) expect(ink, preferred);
          expect(
            HomePalette.readableInk(fill, preferred),
            ink,
            reason: '旧首页入口必须转发到公共算法',
          );
        }
      }
    });
  }
}
