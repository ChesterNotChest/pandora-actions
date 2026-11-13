import 'package:flutter/material.dart';

/// 纸面色板 —— `standard--frontend-visual-style` 的色板基线。
///
/// 页面 **不得** 自己写颜色常量：一律经 [AppTheme.colors] 取当前主题的语义角色。
/// 这里只放基线取值，不放业务语义（浅绿不等于「已完成」，珊瑚粉不等于「紧急」）。
class AppPalette {
  const AppPalette._();

  static const Color seed = Color(0xFF24231F);

  /// 纸面底色：页面框架、导航背景、柔和底层。
  static const Color paperLight = Color(0xFFFFFCF2);
  static const Color paperDark = Color(0xFF211F1B);

  /// 内容表面：正文、表单与信息承载区域。
  static const Color surfaceLight = Color(0xFFFFFFFF);
  static const Color surfaceDark = Color(0xFF2C2924);

  /// 主文字与关键轮廓。
  static const Color inkLight = Color(0xFF24231F);
  static const Color inkDark = Color(0xFFF7F0E3);

  /// 次要文字（仍须满足对比度）。
  static const Color inkMutedLight = Color(0xFF605D55);
  static const Color inkMutedDark = Color(0xFFC9C0AF);

  /// 柔和黄：局部重点、选择背景、重点信息底色。
  static const Color butterLight = Color(0xFFFFE59A);
  static const Color butterDark = Color(0xFF75602F);

  /// 珊瑚粉：辅助色块、轻量插画填色。
  static const Color coralLight = Color(0xFFF7D9CF);
  static const Color coralDark = Color(0xFF704C46);

  /// 浅绿：辅助信息与卡片底色。
  static const Color mintLight = Color(0xFFEAF2D0);
  static const Color mintDark = Color(0xFF4D623B);

  /// 浅蓝：辅助信息与卡片底色。
  static const Color skyLight = Color(0xFFD9EEF2);
  static const Color skyDark = Color(0xFF3E5C66);

  /// 淡紫：辅助信息与卡片底色。
  static const Color lilacLight = Color(0xFFEEE8F7);
  static const Color lilacDark = Color(0xFF5F506F);

  /// 珊瑚强调色：仅小面积装饰填色，不单独承担操作识别。
  static const Color coralAccentLight = Color(0xFFE98273);
  static const Color coralAccentDark = Color(0xFFD99A8A);

  /// 失败与危险色：必须同时有明确文字。
  static const Color dangerLight = Color(0xFFA52A2A);
  static const Color dangerDark = Color(0xFFF2B8AD);
}

/// 维度基线与排版基线中使用的精确档位（页面通过这些常量命名取值）。
class AppDims {
  const AppDims._();

  /// 字体层级：逻辑字号 / 字重 / 行高倍数。
  static const double pageTitleSize = 28;
  static const FontWeight pageTitleWeight = FontWeight.w700;
  static const double pageTitleHeight = 1.25;

  static const double sectionSize = 20;
  static const FontWeight sectionWeight = FontWeight.w600;
  static const double sectionHeight = 1.3;

  static const double bodySize = 16;
  static const FontWeight bodyWeight = FontWeight.w400;
  static const double bodyHeight = 1.5;

  static const double denseSize = 14;
  static const FontWeight denseWeight = FontWeight.w400;
  static const double denseHeight = 1.5;

  static const double navSize = 14;
  static const FontWeight navWeight = FontWeight.w600;
  static const double navHeight = 1.4;

  /// 图标动作底部的可见小字：`10 / 600 / 1.1`。
  ///
  /// 小字与图标共用同一命中范围，不把页眉或图标按钮撑高。它只补充
  /// 图形含义，完整操作名称仍由无障碍标签承担。
  static const double iconLabelSize = 10;
  static const FontWeight iconLabelWeight = FontWeight.w600;
  static const double iconLabelHeight = 1.1;

  /// 紧凑触点（小于 48）与四字标签使用的字号。
  static const double iconLabelCompactSize = 9;

  /// 小字允许跟随系统放大的上限；超过后仍保留完整无障碍名称与提示。
  static const double iconLabelMaxScale = 1.5;
  static const double iconLabelCompactMaxScale = 1.3;
}

/// 间距档位 `4 / 8 / 12 / 16 / 24 / 32`。
class AppSpace {
  const AppSpace._();

  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;

  /// 图标与文字间距。
  static const double iconText = 8;

  /// 表单行间距。
  static const double formRow = 12;

  /// 卡片内边距与员工端页面边距。
  static const double fieldPage = 16;

  /// 管理端工作区边距及区块间距。
  static const double adminWork = 24;
}

/// 圆角档位 `8 / 12 / 20` 与按钮胶囊。
class AppRadius {
  const AppRadius._();

  /// 状态标签。
  static const double chip = 8;

  /// 输入框。
  static const double field = 12;

  /// 信息卡片。
  static const double card = 20;

  /// 胶囊：圆角半径固定为按钮高度的一半。
  static const double pill = 999;

  static BorderRadius get chipBorder => BorderRadius.circular(chip);
  static BorderRadius get fieldBorder => BorderRadius.circular(field);
  static BorderRadius get cardBorder => BorderRadius.circular(card);

  /// 文字动作按钮的胶囊外形（随高度取一半）。
  static BorderRadius pillOf(double height) =>
      BorderRadius.circular(height / 2);
}

/// 普通与重点轮廓：`1 / 2`。
class AppStroke {
  const AppStroke._();

  static const double hair = 1;
  static const double strong = 2;

  /// 图标笔画按其视觉尺寸校准。
  static double glyphStroke(double size) => size * (2 / 24);
}

/// 图标视觉尺寸档位 `24 / 28`。
class AppIconSize {
  const AppIconSize._();

  /// 页面操作图标。
  static const double action = 24;

  /// 顶层导航图标。
  static const double navigation = 28;

  /// 页眉图标动作的最小命中范围（不把装饰轮廓当作命中边界）。
  static const double headerHit = 48;
}
