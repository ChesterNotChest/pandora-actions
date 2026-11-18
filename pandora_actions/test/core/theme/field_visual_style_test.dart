import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/theme/cheerful_theme.dart';
import 'package:pandora_actions/field/style/field_visual_style.dart';

double contrast(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return ((x > y ? x : y) + .05) / ((x < y ? x : y) + .05);
}

void main() {
  test('缺省新风格与显式新旧风格选择', () {
    expect(FieldVisualStyle.configured(), FieldVisualStyle.cheerful);
    expect(FieldVisualStyle.parse('classic'), FieldVisualStyle.classic);
    expect(FieldVisualStyle.parse('cheerful'), FieldVisualStyle.cheerful);
    final c = FieldVisualStyleController();
    expect(c.value, FieldVisualStyle.cheerful);
    c.value = FieldVisualStyle.classic;
    expect(c.value.theme(Brightness.light).extension<CheerfulSkin>(), isNull);
    c.value = FieldVisualStyle.cheerful;
    expect(
      c.value.theme(Brightness.light).extension<CheerfulSkin>(),
      isNotNull,
    );
    c.dispose();
  });
  test('未知风格在员工启动阶段明确失败', () {
    for (final value in ['', ' ', 'unknown', 'Classic']) {
      expect(() => FieldVisualStyle.parse(value), throwsArgumentError);
    }
  });
  test('新风格最终合成色文字与操作对比达标', () {
    for (final b in Brightness.values) {
      final theme = CheerfulTheme.of(b);
      final colors = theme.extension<AppColors>()!;
      final skin = theme.extension<CheerfulSkin>()!;
      for (final bg in [
        colors.paper,
        colors.surface,
        colors.mint,
        colors.butter,
        colors.coral,
        colors.sky,
        colors.lilac,
      ]) {
        for (final fg in [colors.ink, colors.inkMuted]) {
          expect(
            contrast(fg, bg),
            greaterThanOrEqualTo(4.5),
            reason: '$b $fg on $bg',
          );
        }
      }
      expect(contrast(skin.onPrimary, skin.primary), greaterThanOrEqualTo(4.5));
      expect(contrast(skin.primary, colors.paper), greaterThanOrEqualTo(3));
      expect(contrast(skin.primary, colors.surface), greaterThanOrEqualTo(3));
      expect(contrast(skin.navInk, colors.paper), greaterThanOrEqualTo(3));
      expect(contrast(skin.navInk, colors.sky), greaterThanOrEqualTo(4.5));
      final input =
          theme.inputDecorationTheme.focusedBorder as OutlineInputBorder;
      expect(
        contrast(input.borderSide.color, colors.surface),
        greaterThanOrEqualTo(3),
      );
      expect(theme.textTheme.bodyMedium!.fontFamily, AppTheme.fontFamily);
    }
  });
  test('classic主题与标签计算保持原定义', () {
    for (final b in Brightness.values) {
      final classic = FieldVisualStyle.classic.theme(b);
      final old = b == Brightness.dark
          ? AppTheme.dark()
          : AppTheme.fieldLight();
      expect(classic.extension<AppColors>(), old.extension<AppColors>());
      expect(classic.extension<HomePalette>(), old.extension<HomePalette>());
      expect(classic.extension<CheerfulSkin>(), isNull);
    }
    expect(
      CheerfulTheme.lightColors.tagTint('#C8E9BC'),
      const Color(0xFFC8E9BC),
    );
    expect(
      CheerfulTheme.lightColors.tagTint(null),
      AppColors.fieldLight.tagTint(null),
    );
    expect(
      CheerfulTheme.darkColors.tagTint('#C8E9BC'),
      isNot(const Color(0xFFC8E9BC)),
    );
  });
}
