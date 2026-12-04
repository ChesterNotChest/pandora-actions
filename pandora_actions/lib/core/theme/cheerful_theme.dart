import 'package:flutter/material.dart';

import 'app_theme.dart';
import '../ui/cheerful_sketch_border.dart';

/// 卡通快乐主题。独立工厂不修改旧版/管理端的 Theme 或尺寸常量。
abstract final class CheerfulTheme {
  static const lightColors = AppColors(
    brightness: Brightness.light,
    paper: Color(0xFFFAFAF5),
    surface: Color(0xFFFFFDF8),
    ink: Color(0xFF353A38),
    inkMuted: Color(0xFF59615C),
    butter: Color(0xFFFBE7A1),
    coral: Color(0xFFF6DDDA),
    mint: Color(0xFFE5EEDB),
    sky: Color(0xFFDAEDF8),
    lilac: Color(0xFFE8E3F3),
    coralAccent: Color(0xFFE7A787),
    danger: Color(0xFFA52A2A),
    exactTagColors: true,
    hairlineColor: Color(0xFF868C87),
  );
  static const darkColors = AppColors(
    brightness: Brightness.dark,
    paper: Color(0xFF23282B),
    surface: Color(0xFF2E3436),
    ink: Color(0xFFF6F3EA),
    inkMuted: Color(0xFFC3CDC9),
    butter: Color(0xFF514A33),
    coral: Color(0xFF543F40),
    mint: Color(0xFF3A493B),
    sky: Color(0xFF344851),
    lilac: Color(0xFF454055),
    coralAccent: Color(0xFFC99B82),
    danger: Color(0xFFF2B8AD),
    hairlineColor: Color(0xFF7C8987),
  );
  static ThemeData of(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final colors = dark ? darkColors : lightColors;
    final primary = colors.ink;
    final navInk = dark ? const Color(0xFFB6D7EC) : const Color(0xFF38667F);
    final onPrimary = colors.paper;
    final base = AppTheme.of(brightness, palette: colors);
    InputBorder? sketch(InputBorder? border) => border is OutlineInputBorder
        ? CheerfulInputBorder(
            borderSide: border.borderSide,
            borderRadius: border.borderRadius,
            gapPadding: border.gapPadding,
          )
        : border;
    final skin = CheerfulSkin(
      primary: primary,
      onPrimary: onPrimary,
      navInk: navInk,
    );
    final home = (dark ? HomePalette.dark : HomePalette.light).copyWith(
      backgroundStart: colors.paper,
      backgroundMid: colors.paper,
      backgroundEnd: colors.paper,
      card: colors.surface,
      cardBorder: colors.hairline,
      ink: colors.ink,
      inkMuted: colors.inkMuted,
      inkFaint: colors.inkMuted,
      rule: colors.hairline,
      itemFill: colors.mint,
      itemBorder: colors.hairline,
      accent: colors.sky,
      taskPreviewInk: colors.inkMuted,
      taskPreviewBorder: colors.hairline,
      plusPill: colors.butter,
      bellFill: colors.coralAccent,
    );
    final button = _buttonStyle(colors, primary: true);
    final secondaryButton = _buttonStyle(colors, primary: false);
    return base.copyWith(
      extensions: [colors, home, skin],
      colorScheme: base.colorScheme.copyWith(
        primary: navInk,
        onPrimary: dark ? colors.paper : Colors.white,
        primaryContainer: colors.sky,
        onPrimaryContainer: colors.ink,
      ),
      filledButtonTheme: FilledButtonThemeData(style: button),
      elevatedButtonTheme: ElevatedButtonThemeData(style: button),
      outlinedButtonTheme: OutlinedButtonThemeData(style: secondaryButton),
      textButtonTheme: TextButtonThemeData(style: secondaryButton),
      cardTheme: base.cardTheme.copyWith(
        // 底色由 Material 在内容下方绘制，前景 shape 只画轮廓。
        color: colors.surface,
        shape: CheerfulCardShape(
          accent: colors.sky,
          borderRadius: AppRadius.cardBorder,
          side: BorderSide(color: colors.hairline, width: AppStroke.hair),
        ),
        elevation: 1,
        shadowColor: colors.ink.withValues(alpha: .06),
      ),
      inputDecorationTheme: base.inputDecorationTheme.copyWith(
        filled: true,
        fillColor: colors.surface,
        border: sketch(base.inputDecorationTheme.border),
        disabledBorder: sketch(base.inputDecorationTheme.disabledBorder),
        errorBorder: sketch(base.inputDecorationTheme.errorBorder),
        focusedErrorBorder: sketch(
          base.inputDecorationTheme.focusedErrorBorder,
        ),
        enabledBorder: CheerfulInputBorder(
          borderRadius: AppRadius.fieldBorder,
          borderSide: BorderSide(color: colors.hairline),
        ),
        focusedBorder: CheerfulInputBorder(
          borderRadius: AppRadius.fieldBorder,
          borderSide: BorderSide(color: navInk, width: 2),
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: colors.surface,
        selectedColor: colors.sky,
        side: BorderSide(color: colors.hairline),
        shape: const StadiumBorder(),
        labelStyle: AppTextStyles.of(colors).nav,
      ),
      navigationBarTheme: base.navigationBarTheme.copyWith(
        backgroundColor: colors.paper,
        indicatorColor: colors.sky,
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected)
                ? navInk
                : colors.inkMuted,
            size: 28,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => AppTextStyles.of(colors).nav.copyWith(
            color: states.contains(WidgetState.selected)
                ? navInk
                : colors.inkMuted,
          ),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.selected) ? navInk : colors.inkMuted,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? colors.sky
              : colors.surface,
        ),
        trackOutlineColor: WidgetStatePropertyAll(colors.hairline),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: primary,
        foregroundColor: onPrimary,
        shape: const CircleBorder(),
        elevation: 2,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: navInk),
    );
  }

  /// 原生文字按钮（含弹窗）与 PaperButton 使用同一紧凑卡通外观。
  /// 阴影的 3dp 留在 Material 内部，避免被其裁剪，也不扩大页面占位。
  static ButtonStyle _buttonStyle(AppColors colors, {required bool primary}) {
    final fill = primary ? colors.butter : colors.sky;
    final ink = AppColors.readableInk(fill, colors.ink);
    return ButtonStyle(
      backgroundColor: const WidgetStatePropertyAll(Colors.transparent),
      foregroundColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.disabled)
            ? ink.withValues(alpha: .7)
            : ink,
      ),
      textStyle: WidgetStatePropertyAll(AppTextStyles.of(colors).nav),
      padding: const WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
      ),
      minimumSize: const WidgetStatePropertyAll(Size(0, 47)),
      tapTargetSize: MaterialTapTargetSize.padded,
      visualDensity: VisualDensity.standard,
      iconSize: const WidgetStatePropertyAll(18),
      elevation: const WidgetStatePropertyAll(0),
      surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
      side: const WidgetStatePropertyAll(BorderSide.none),
      shape: WidgetStatePropertyAll(
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      backgroundBuilder: (context, states, child) {
        final disabled = states.contains(WidgetState.disabled);
        final pressed = states.contains(WidgetState.pressed) && !disabled;
        final focused = states.contains(WidgetState.focused) && !disabled;
        // 页面已有的危险/状态底色继续保留，不覆盖其业务语义。
        final button = context.widget as ButtonStyleButton;
        final background =
            button.style?.backgroundColor?.resolve(states) ?? fill;
        return Padding(
          padding: const EdgeInsets.only(bottom: 3),
          child: AnimatedContainer(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 90),
            curve: Curves.easeOut,
            transform: pressed ? Matrix4.translationValues(0, 3, 0) : null,
            decoration: BoxDecoration(
              color: disabled ? background.withValues(alpha: .4) : background,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: disabled
                    ? colors.ink.withValues(alpha: .6)
                    : focused
                    ? colors.focus
                    : colors.ink,
                width: focused ? AppStroke.strong : 1.5,
              ),
              boxShadow: pressed
                  ? const []
                  : [
                      BoxShadow(
                        color: disabled
                            ? colors.ink.withValues(alpha: .22)
                            : colors.ink,
                        offset: Offset(0, disabled ? 2 : 3),
                        blurRadius: 0,
                      ),
                    ],
            ),
            child: child,
          ),
        );
      },
    );
  }
}
