import 'package:flutter/material.dart';

import '../ui/task_status.dart';
import 'app_tokens.dart';

/// 当前主题的语义色板。
///
/// 页面只引用角色名，不直接写字面色值：浅色值带进深色页面是本规格明确禁止的。
@immutable
class AppColors extends ThemeExtension<AppColors> implements TaskColors {
  const AppColors({
    required this.brightness,
    required this.paper,
    required this.surface,
    required this.ink,
    required this.inkMuted,
    required this.butter,
    required this.coral,
    required this.mint,
    required this.sky,
    required this.lilac,
    required this.coralAccent,
    required this.danger,
    this.isAdmin = false,
    this.exactTagColors = false,
    this.hairlineColor,
  });

  final Brightness brightness;

  /// 显式控制标签原色，避免用新主题纸面色猜测标签语义。
  final bool exactTagColors;
  final Color? hairlineColor;

  /// SVG-2 员工端浅色主题；管理端继续使用共享基线。
  bool get isFieldLight => paper == const Color(0xFFE5F4FC);

  LinearGradient? get pageGradient => isFieldLight
      ? LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[paper, Colors.white, Colors.white],
          stops: const <double>[0, 0.42, 1],
        )
      : null;

  static final AppColors fieldLight = light.copyWith(
    exactTagColors: true,
    paper: const Color(0xFFE5F4FC),
    surface: const Color(0xFFFDFEFE),
    ink: const Color(0xFF3A3C3A),
    inkMuted: const Color(0xFF616661),
    butter: const Color(0xFFFFDAA1),
    coral: const Color(0xFFFFDAA1),
    mint: const Color(0xFFC8E9BC),
    sky: const Color(0xFFE5E8E5),
    lilac: const Color(0xFFE5E8E5),
    coralAccent: const Color(0xFFE98273),
  );

  /// 轮廓由使用端决定，深色主题的色值仍与员工端共享。
  final bool isAdmin;
  bool get isAdminLight => isAdmin && brightness == Brightness.light;

  static final AppColors adminLight = light.copyWith(
    isAdmin: true,
    paper: const Color(0xFFF4F4F4),
    surface: Colors.white,
    ink: const Color(0xFF111111),
    inkMuted: const Color(0xFF545856),
    butter: const Color(0xFFF6F0E4),
    coral: const Color(0xFFF7EDED),
    mint: const Color(0xFFECF3ED),
    sky: const Color(0xFFEAF1F5),
    lilac: const Color(0xFFF1EEF6),
    coralAccent: const Color(0xFFA64934),
    danger: const Color(0xFF9C3829),
    hairlineColor: const Color(0xFFDEDEDE),
  );

  // Reference inks are for decorative markers. Interactive marks use the
  // stronger shades so they stay legible on white and the pale selection tint.
  Color get blueMark => isAdminLight ? const Color(0xff6f8fa8) : sky;
  Color get greenMark => isAdminLight ? const Color(0xff7a9a84) : mint;
  Color get ochreMark => isAdminLight ? const Color(0xffb8955e) : butter;
  Color get violetMark => isAdminLight ? const Color(0xff9486b0) : lilac;
  Color get redMark => isAdminLight ? const Color(0xffb77b7b) : coral;
  Color get blueIcon => isAdminLight ? const Color(0xff547994) : ink;
  Color get greenIcon => isAdminLight ? const Color(0xff557d62) : ink;
  Color get ochreIcon => isAdminLight ? const Color(0xff957039) : ink;
  Color get violetIcon => isAdminLight ? const Color(0xff796a99) : ink;
  Color get redIcon => isAdminLight ? const Color(0xffa65d5d) : ink;
  Color get rule => isAdminLight ? ink.withValues(alpha: .32) : hairline;
  BorderRadius panelRadius(BorderRadius fallback) =>
      isAdmin ? BorderRadius.zero : fallback;

  final Color paper;

  /// 内容表面：正文、表单与信息承载区域。
  final Color surface;

  /// 主文字与关键轮廓。
  final Color ink;

  /// 次要文字（仍满足对比度）。
  final Color inkMuted;

  /// 柔和黄：局部重点、选择背景。
  final Color butter;

  /// 珊瑚粉：辅助色块。
  final Color coral;

  /// 浅绿：辅助信息与卡片底色。
  final Color mint;

  /// 浅蓝：辅助信息与卡片底色。
  final Color sky;

  /// 淡紫：辅助信息与卡片底色。
  final Color lilac;

  /// 珊瑚强调色：仅小面积装饰填色。
  final Color coralAccent;

  /// 失败与危险色：必须同时有明确文字。
  final Color danger;

  /// 标签/状态底色上唯一的前景可读性算法。
  ///
  /// 保留调用方首选的前景色；只有它对**最终合成底色**的对比度不足 `4.5`
  /// 时才改用黑或白。调用方必须先按自身实际层级把半透明底色
  /// `Color.alphaBlend` 成不透明色再传入，不能用主题字符色代替最终底色。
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

  /// 任务状态底色叠加到内容表面时使用的不透明度（标准规定 `0.60`）。
  static const double taskTintOpacity = 0.60;

  /// 任务状态底色的原始色板角色。
  Color taskRole(TaskStatus status) {
    switch (status) {
      case TaskStatus.toBeClosed:
      case TaskStatus.pendingReview:
        return butter;
      case TaskStatus.ongoing:
        return sky;
      case TaskStatus.rejected:
        return coral;
      case TaskStatus.closed:
        return lilac;
    }
  }

  /// 半透明叠加到内容表面之后的**最终**底色 —— 各处引用同一计算，避免页面各算一套。
  @override
  Color taskTint(TaskStatus status) => tagTint(null);

  /// SVG-2 保留首标签准确原色；其他主题沿用低饱和混色，不按状态取色。
  Color tagTint(String? hex) {
    final value = hex != null && RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(hex)
        ? int.tryParse(hex.substring(1), radix: 16)
        : null;
    if (value == null) {
      if (isFieldLight || exactTagColors) return const Color(0xFFE5E8E5);
      return Color.alphaBlend(ink.withValues(alpha: 0.06), surface);
    }
    if (isFieldLight || exactTagColors) return Color(0xFF000000 | value);
    final hue = HSLColor.fromColor(Color(0xFF000000 | value));
    final tint = hue
        .withSaturation(hue.saturation.clamp(0.0, 0.25))
        .withLightness(surface.computeLuminance() > 0.5 ? 0.86 : 0.22)
        .toColor();
    return Color.alphaBlend(tint.withValues(alpha: taskTintOpacity), surface);
  }

  /// 叠加底色上的任务文字色。低饱和底色可能吞掉次要文字，这里回升到主文字色。
  @override
  Color taskInk(TaskStatus status) => ink;

  /// 重叠任务条赖以分辨的细边界。
  @override
  Color get taskBorder => ink;

  /// 普通列表分隔、表格网格与日历辅助线的轻视觉重量。
  Color get hairline =>
      hairlineColor ?? ink.withValues(alpha: isFieldLight ? 0.42 : 0.18);

  /// 键盘焦点轮廓（`2` 像素重点轮廓）。
  Color get focus =>
      brightness == Brightness.dark ? const Color(0xFFFFE59A) : ink;

  static const AppColors light = AppColors(
    brightness: Brightness.light,
    paper: AppPalette.paperLight,
    surface: AppPalette.surfaceLight,
    ink: AppPalette.inkLight,
    inkMuted: AppPalette.inkMutedLight,
    butter: AppPalette.butterLight,
    coral: AppPalette.coralLight,
    mint: AppPalette.mintLight,
    sky: AppPalette.skyLight,
    lilac: AppPalette.lilacLight,
    coralAccent: AppPalette.coralAccentLight,
    danger: AppPalette.dangerLight,
  );

  static const AppColors dark = AppColors(
    brightness: Brightness.dark,
    paper: AppPalette.paperDark,
    surface: AppPalette.surfaceDark,
    ink: AppPalette.inkDark,
    inkMuted: AppPalette.inkMutedDark,
    butter: AppPalette.butterDark,
    coral: AppPalette.coralDark,
    mint: AppPalette.mintDark,
    sky: AppPalette.skyDark,
    lilac: AppPalette.lilacDark,
    coralAccent: AppPalette.coralAccentDark,
    danger: AppPalette.dangerDark,
  );

  static AppColors of(Brightness brightness) =>
      brightness == Brightness.dark ? dark : light;

  @override
  AppColors copyWith({
    Brightness? brightness,
    Color? paper,
    Color? surface,
    Color? ink,
    Color? inkMuted,
    Color? butter,
    Color? coral,
    Color? mint,
    Color? sky,
    Color? lilac,
    Color? coralAccent,
    Color? danger,
    bool? isAdmin,
    bool? exactTagColors,
    Color? hairlineColor,
  }) {
    return AppColors(
      brightness: brightness ?? this.brightness,
      paper: paper ?? this.paper,
      surface: surface ?? this.surface,
      ink: ink ?? this.ink,
      inkMuted: inkMuted ?? this.inkMuted,
      butter: butter ?? this.butter,
      coral: coral ?? this.coral,
      mint: mint ?? this.mint,
      sky: sky ?? this.sky,
      lilac: lilac ?? this.lilac,
      coralAccent: coralAccent ?? this.coralAccent,
      danger: danger ?? this.danger,
      isAdmin: isAdmin ?? this.isAdmin,
      exactTagColors: exactTagColors ?? this.exactTagColors,
      hairlineColor: hairlineColor ?? this.hairlineColor,
    );
  }

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) return this;
    return AppColors(
      brightness: t < 0.5 ? brightness : other.brightness,
      paper: Color.lerp(paper, other.paper, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      inkMuted: Color.lerp(inkMuted, other.inkMuted, t)!,
      butter: Color.lerp(butter, other.butter, t)!,
      coral: Color.lerp(coral, other.coral, t)!,
      mint: Color.lerp(mint, other.mint, t)!,
      sky: Color.lerp(sky, other.sky, t)!,
      lilac: Color.lerp(lilac, other.lilac, t)!,
      coralAccent: Color.lerp(coralAccent, other.coralAccent, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      isAdmin: t < .5 ? isAdmin : other.isAdmin,
      exactTagColors: t < .5 ? exactTagColors : other.exactTagColors,
      hairlineColor: Color.lerp(hairlineColor, other.hairlineColor, t),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AppColors &&
        other.brightness == brightness &&
        other.paper == paper &&
        other.surface == surface &&
        other.ink == ink &&
        other.inkMuted == inkMuted &&
        other.butter == butter &&
        other.coral == coral &&
        other.mint == mint &&
        other.sky == sky &&
        other.lilac == lilac &&
        other.coralAccent == coralAccent &&
        other.danger == danger &&
        other.isAdmin == isAdmin &&
        other.exactTagColors == exactTagColors &&
        other.hairlineColor == hairlineColor;
  }

  @override
  int get hashCode => Object.hash(
    brightness,
    paper,
    surface,
    ink,
    inkMuted,
    butter,
    coral,
    mint,
    sky,
    lilac,
    coralAccent,
    danger,
    isAdmin,
    exactTagColors,
    hairlineColor,
  );
}

/// 文字层级：字号 / 字重 / 行高倍数，浅深主题与两端一致。
@immutable
class AppTextStyles {
  const AppTextStyles({
    required this.pageTitle,
    required this.section,
    required this.body,
    required this.dense,
    required this.nav,
    this.fontFamilyFallback = const <String>[],
  });

  /// Ordered fallback families injected only by the admin Web font theme.
  ///
  /// The employee theme keeps the default empty list, so admin shard families
  /// never leak into the field entrypoint.
  final List<String> fontFamilyFallback;

  /// 业务规格需要呈现的页面标题：`28 / 700 / 1.25`。
  final TextStyle pageTitle;

  /// 区块标题：`20 / 600 / 1.3`。
  final TextStyle section;

  /// 正文：`16 / 400 / 1.5`。
  final TextStyle body;

  /// 密集数据及说明：`14 / 400 / 1.5`。
  final TextStyle dense;

  /// 导航与标签：`14 / 600 / 1.4`。
  final TextStyle nav;

  /// 图标动作底部的可见小字：`10 / 600 / 1.1`。
  ///
  /// 只用于图标按钮内的短标签；默认跟随当前主题的主文字色，调用方可按
  /// 动作状态覆写颜色。完整语义仍由图标按钮的无障碍名称承担。
  TextStyle get iconLabel => TextStyle(
    fontFamily: AppThemeFont.family,
    fontFamilyFallback: fontFamilyFallback,
    fontSize: AppDims.iconLabelSize,
    fontWeight: AppDims.iconLabelWeight,
    height: AppDims.iconLabelHeight,
    color: body.color,
  );

  factory AppTextStyles.of(
    AppColors colors, {
    List<String> fontFamilyFallback = const <String>[],
  }) {
    const family = AppThemeFont.family;
    TextStyle layered(
      double size,
      FontWeight weight,
      double height,
      Color color,
    ) => TextStyle(
      fontFamily: family,
      fontFamilyFallback: fontFamilyFallback,
      fontSize: size,
      fontWeight: weight,
      height: height,
      color: color,
    );
    return AppTextStyles(
      pageTitle: layered(
        AppDims.pageTitleSize,
        AppDims.pageTitleWeight,
        AppDims.pageTitleHeight,
        colors.ink,
      ),
      section: layered(
        AppDims.sectionSize,
        AppDims.sectionWeight,
        AppDims.sectionHeight,
        colors.ink,
      ),
      body: layered(
        AppDims.bodySize,
        AppDims.bodyWeight,
        AppDims.bodyHeight,
        colors.ink,
      ),
      dense: layered(
        AppDims.denseSize,
        AppDims.denseWeight,
        AppDims.denseHeight,
        colors.inkMuted,
      ),
      nav: layered(
        AppDims.navSize,
        AppDims.navWeight,
        AppDims.navHeight,
        colors.ink,
      ),
      fontFamilyFallback: fontFamilyFallback,
    );
  }

  /// 把层级映射到 Material 的 [TextTheme]，让未显式取样的 Material 组件也停在同一条基线上。
  TextTheme applyTo(TextTheme base) {
    return base
        .apply(
          fontFamily: AppThemeFont.family,
          fontFamilyFallback: fontFamilyFallback,
        )
        .copyWith(
          displayLarge: pageTitle,
          displayMedium: pageTitle,
          displaySmall: pageTitle,
          headlineLarge: pageTitle,
          headlineMedium: pageTitle,
          headlineSmall: section,
          titleLarge: section,
          titleMedium: nav,
          titleSmall: nav,
          bodyLarge: body,
          bodyMedium: body,
          bodySmall: dense,
          labelLarge: nav,
          labelMedium: nav,
          labelSmall: dense,
        );
  }
}

/// 字体族名，供主题与文本层级共用，避免两处字符串不同步。
class AppThemeFont {
  const AppThemeFont._();

  /// 内嵌中文字体族名，须与 pubspec.yaml 中的声明一致。
  static const String family = 'NotoSansSC';
}
