import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_tokens.dart';
import 'home_palette.dart';

export 'app_colors.dart';
export 'cheerful_skin.dart';
export 'app_tokens.dart';
export 'home_palette.dart';

/// 员工端与管理端共用的主题 —— `standard--frontend-visual-style` 的实现入口。
///
/// ⚠️ `fontFamily` 必须显式指定为内嵌的 NotoSansSC。
///
/// Flutter Web 不内嵌 CJK 字体。若不指定，运行时遇到中文字符会向
/// fonts.gstatic.com 请求 Noto 回退字体（实测约 17 个分片）。在内网或
/// 中国网络环境下该域名不可达，届时**页面中文将永久显示为豆腐块**。
///
/// 该字体经 pubspec.yaml 的 fonts 段落打包进产物，不产生任何外部请求。
/// 见 openspec/changes/archive/2026-09-19-bootstrap-scaffold/design.md 技术验证结论 3.10。
///
/// 色板、字级、间距与圆角全部来自 [AppColors] / [AppTextStyles] / [AppSpace] /
/// [AppRadius]：页面引用角色名，**不自行选择近似颜色或新档位**。
class AppTheme {
  const AppTheme._();

  /// 内嵌中文字体族名，须与 pubspec.yaml 中的声明一致。
  static const String fontFamily = AppThemeFont.family;

  static ThemeData light({
    List<String> fontFamilyFallback = const <String>[],
  }) => of(Brightness.light, fontFamilyFallback: fontFamilyFallback);

  static ThemeData dark({
    List<String> fontFamilyFallback = const <String>[],
    bool admin = false,
  }) =>
      of(Brightness.dark, fontFamilyFallback: fontFamilyFallback, admin: admin);

  static ThemeData fieldLight() =>
      of(Brightness.light, palette: AppColors.fieldLight);

  static ThemeData of(
    Brightness brightness, {
    AppColors? palette,
    bool admin = false,
    List<String> fontFamilyFallback = const <String>[],
  }) {
    final AppColors colors = palette ?? AppColors.of(brightness);
    final AppTextStyles text = AppTextStyles.of(
      colors,
      fontFamilyFallback: fontFamilyFallback,
    );
    final ColorScheme scheme = _scheme(colors);
    final compact = admin || colors.isAdminLight;

    InputBorder inputBorder(Color color, double width) {
      final side = BorderSide(color: color, width: width);
      return colors.isAdminLight
          ? UnderlineInputBorder(
              borderRadius: BorderRadius.zero,
              borderSide: side,
            )
          : OutlineInputBorder(
              borderRadius: AppRadius.fieldBorder,
              borderSide: side,
            );
    }

    final focusedBorder = inputBorder(colors.ink, AppStroke.strong);
    final idleBorder = inputBorder(
      colors.isAdminLight ? colors.rule : colors.inkMuted,
      AppStroke.hair,
    );
    final errorBorder = inputBorder(colors.danger, AppStroke.strong);

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: fontFamily,
      fontFamilyFallback: fontFamilyFallback,
      colorScheme: scheme,
      scaffoldBackgroundColor: colors.paper,
      canvasColor: colors.paper,
      dividerColor: colors.hairline,
      splashFactory: InkSparkle.splashFactory,
      extensions: <ThemeExtension<dynamic>>[
        colors,
        brightness == Brightness.dark ? HomePalette.dark : HomePalette.light,
      ],
      textTheme: text.applyTo(
        (brightness == Brightness.dark ? ThemeData.dark() : ThemeData.light())
            .textTheme,
      ),
      dividerTheme: DividerThemeData(
        color: colors.hairline,
        thickness: AppStroke.hair,
        space: AppSpace.md,
      ),
      appBarTheme: AppBarTheme(
        // 页眉与页面共用纸面底色：无底部分割线、独立栏框或投影。
        backgroundColor: colors.paper,
        foregroundColor: colors.ink,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: text.body.copyWith(fontWeight: FontWeight.w600),
        iconTheme: IconThemeData(color: colors.ink, size: AppIconSize.action),
      ),
      cardTheme: CardThemeData(
        color: colors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: colors.panelRadius(AppRadius.cardBorder),
          side: BorderSide(color: colors.hairline, width: AppStroke.hair),
        ),
      ),
      iconTheme: IconThemeData(color: colors.ink, size: AppIconSize.action),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: colors.ink),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: colors.ink,
          borderRadius: BorderRadius.circular(AppRadius.chip),
        ),
        textStyle: text.dense.copyWith(color: colors.paper),
      ),
      // 文字动作按钮统一胶囊外形；页面按语义选用主要/次要/危险，不互换视觉角色。
      filledButtonTheme: FilledButtonThemeData(
        style: _primaryStyle(colors, text, compact),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: _primaryStyle(colors, text, compact),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: _secondaryStyle(colors, text, compact),
      ),
      textButtonTheme: TextButtonThemeData(
        style: ButtonStyle(
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.disabled)) {
              return colors.inkMuted.withValues(alpha: 0.6);
            }
            return colors.ink;
          }),
          textStyle: WidgetStatePropertyAll(text.nav),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: colors.isAdminLight
                  ? BorderRadius.zero
                  : AppRadius.pillOf(48),
            ),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colors.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpace.sm,
          vertical: AppSpace.sm,
        ),
        border: idleBorder,
        enabledBorder: idleBorder,
        disabledBorder: idleBorder.copyWith(
          borderSide: BorderSide(
            color: colors.inkMuted.withValues(alpha: 0.5),
            width: AppStroke.hair,
          ),
        ),
        focusedBorder: focusedBorder,
        errorBorder: errorBorder,
        focusedErrorBorder: errorBorder,
        labelStyle: text.dense,
        hintStyle: text.dense.copyWith(color: colors.inkMuted),
        helperStyle: text.dense,
        errorStyle: text.dense.copyWith(color: colors.danger),
      ),
      checkboxTheme: CheckboxThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.chip / 2),
        ),
        side: BorderSide(color: colors.inkMuted, width: AppStroke.hair),
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return colors.ink;
          return Colors.transparent;
        }),
        checkColor: WidgetStatePropertyAll(colors.paper),
        overlayColor: WidgetStatePropertyAll(
          colors.butter.withValues(alpha: 0.5),
        ),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return colors.ink;
          return colors.inkMuted;
        }),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return colors.ink;
          return colors.surface;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return colors.butter;
          return colors.hairline;
        }),
        trackOutlineColor: WidgetStatePropertyAll(colors.inkMuted),
      ),
      dropdownMenuTheme: DropdownMenuThemeData(
        menuStyle: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(colors.surface),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: colors.panelRadius(AppRadius.fieldBorder),
            ),
          ),
        ),
        // DropdownMenuThemeData.textStyle 要的是 TextStyle，不是状态属性包装。
        textStyle: text.body,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: colors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: colors.panelRadius(AppRadius.fieldBorder),
          side: BorderSide(color: colors.hairline, width: AppStroke.hair),
        ),
        textStyle: text.body,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: colors.panelRadius(AppRadius.cardBorder),
        ),
        titleTextStyle: text.section,
        contentTextStyle: text.body,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppRadius.card),
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: colors.ink,
        contentTextStyle: text.body.copyWith(color: colors.paper),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.field),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: colors.isFieldLight ? colors.surface : colors.paper,
        surfaceTintColor: Colors.transparent,
        indicatorColor: colors.isFieldLight ? colors.sky : colors.butter,
        elevation: 0,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return text.nav;
          }
          return text.nav.copyWith(color: colors.inkMuted);
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return IconThemeData(
              color: colors.ink,
              size: AppIconSize.navigation,
            );
          }
          return IconThemeData(
            color: colors.inkMuted,
            size: AppIconSize.navigation,
          );
        }),
      ),
      scrollbarTheme: ScrollbarThemeData(
        thickness: const WidgetStatePropertyAll(0),
        radius: const Radius.circular(0),
        thumbColor: WidgetStatePropertyAll(colors.inkMuted),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: colors.ink,
        textColor: colors.ink,
        titleTextStyle: text.body,
        subtitleTextStyle: text.dense,
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: colors.ink,
        selectionColor: colors.butter.withValues(alpha: 0.6),
        selectionHandleColor: colors.ink,
      ),
    );
  }

  /// 取当前主题的语义色板 —— 页面取色的唯一入口。
  static AppColors colors(BuildContext context) =>
      Theme.of(context).extension<AppColors>() ??
      AppColors.of(Theme.of(context).brightness);

  /// 取当前主题的文字层级 —— 页面取字级的唯一入口。
  ///
  /// 管理端 Web 的 manifest fallback 挂在 [ThemeData.textTheme] 上；这里重建
  /// 字级时必须沿用当前主题已生效的 fallback 顺序，否则控件会退回无 fallback
  /// 的空列表。员工端主题没有注入 fallback，取到的仍是空列表。
  static AppTextStyles text(BuildContext context) {
    final List<String> fallback =
        Theme.of(context).textTheme.bodyMedium?.fontFamilyFallback ??
        const <String>[];
    return AppTextStyles.of(colors(context), fontFamilyFallback: fallback);
  }

  /// 供 `MaterialApp.theme` 之外的场景（测试、导出）直接取扩展。
  static ThemeExtension<AppColors> colorsExtension(Brightness brightness) =>
      AppColors.of(brightness);

  /// 由纸面色板推导的 Material 配色，不使用默认种子色另外生成第三套外观。
  static ColorScheme _scheme(AppColors colors) {
    final bool isDark = colors.brightness == Brightness.dark;
    return ColorScheme(
      brightness: colors.brightness,
      primary: colors.ink,
      onPrimary: colors.isAdminLight ? colors.surface : colors.paper,
      primaryContainer: colors.butter,
      onPrimaryContainer: colors.ink,
      secondary: colors.coral,
      onSecondary: colors.ink,
      secondaryContainer: colors.coral,
      onSecondaryContainer: colors.ink,
      tertiary: colors.lilac,
      onTertiary: colors.ink,
      tertiaryContainer: colors.lilac,
      onTertiaryContainer: colors.ink,
      error: colors.danger,
      onError: isDark ? AppPalette.surfaceDark : AppPalette.surfaceLight,
      errorContainer: colors.coral,
      onErrorContainer: colors.danger,
      surface: colors.surface,
      onSurface: colors.ink,
      surfaceContainerLowest: colors.paper,
      surfaceContainerLow: colors.paper,
      surfaceContainer: colors.surface,
      surfaceContainerHigh: colors.surface,
      surfaceContainerHighest: colors.surface,
      onSurfaceVariant: colors.inkMuted,
      outline: colors.inkMuted,
      outlineVariant: colors.hairline,
      shadow: Colors.black,
      scrim: Colors.black,
      inverseSurface: colors.ink,
      onInverseSurface: colors.paper,
      inversePrimary: colors.butter,
      surfaceTint: Colors.transparent,
    );
  }

  static ButtonStyle _primaryStyle(
    AppColors colors,
    AppTextStyles text,
    bool compact,
  ) => _pillStyle(
    colors,
    text,
    compact: compact,
    background: colors.ink,
    foreground: colors.isAdminLight ? colors.surface : colors.paper,
  );

  static ButtonStyle _secondaryStyle(
    AppColors colors,
    AppTextStyles text,
    bool compact,
  ) => _pillStyle(
    colors,
    text,
    compact: compact,
    background: colors.isAdminLight ? colors.surface : colors.paper,
    foreground: colors.ink,
    side: BorderSide(color: colors.ink, width: AppStroke.hair),
  );

  static ButtonStyle _pillStyle(
    AppColors colors,
    AppTextStyles text, {
    required bool compact,
    required Color background,
    required Color foreground,
    BorderSide? side,
  }) {
    return ButtonStyle(
      backgroundColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.disabled)) {
          return background.withValues(alpha: 0.4);
        }
        if (states.contains(WidgetState.pressed)) {
          return Color.alphaBlend(
            colors.coralAccent.withValues(alpha: 0.25),
            background,
          );
        }
        return background;
      }),
      foregroundColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.disabled)) {
          return foreground.withValues(alpha: 0.7);
        }
        return foreground;
      }),
      overlayColor: WidgetStatePropertyAll(
        colors.coralAccent.withValues(alpha: 0.18),
      ),
      textStyle: WidgetStatePropertyAll(text.nav),
      padding: const WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: AppSpace.md),
      ),
      minimumSize: WidgetStatePropertyAll(Size(0, compact ? 28 : 48)),
      side: WidgetStatePropertyAll(side),
      // 胶囊：圆角半径固定为按钮高度的一半。
      shape: WidgetStatePropertyAll(
        RoundedRectangleBorder(
          borderRadius: colors.isAdminLight
              ? BorderRadius.zero
              : AppRadius.pillOf(48),
        ),
      ),
    );
  }
}

/// 日粒度 / 月粒度的统一日期格式。
///
/// 员工端各处（当天日志日期栏、历史日志摘要、日视图与周视图表头、月视图标题）
/// 只用这里的两种写法，不并存连字符日期或缺星期的第二套写法。
class AppDate {
  const AppDate._();

  static const List<String> _weekdayLabels = <String>[
    '周一',
    '周二',
    '周三',
    '周四',
    '周五',
    '周六',
    '周日',
  ];

  /// 日粒度统一格式：`YYYY.MM.DD 周X`。例：`2026.09.01 周二`。
  static String day(DateTime date) =>
      '${dayShort(date)} ${weekdayLabel(date.weekday)}';

  /// 完整业务墙钟统一格式：`YYYY.MM.DD 周X HH:mm`。例：`2026.09.01 周二 14:30`。
  ///
  /// 24 小时制、分钟粒度，只用年月日与时分组件；调用方负责先把 UTC 时刻
  /// 换算成业务墙钟，本方法不做时区转换。
  static String dateTime(DateTime value) =>
      '${day(value)} ${_twoDigits(value.hour)}:${_twoDigits(value.minute)}';

  static String _twoDigits(int value) => value.toString().padLeft(2, '0');

  /// 日粒度但不带星期：`YYYY.MM.DD`。紧凑表头仍推荐 [day]。
  static String dayShort(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}.'
      '${date.month.toString().padLeft(2, '0')}.'
      '${date.day.toString().padLeft(2, '0')}';

  /// 月粒度统一格式：`YYYY.MM`。例：`2026.09`。
  static String month(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}.'
      '${date.month.toString().padLeft(2, '0')}';

  /// 单字星期名，`DateTime.weekday` 为 1..7（周一..周日）。
  static String weekdayLabel(int weekday) {
    if (weekday < DateTime.monday || weekday > DateTime.sunday) {
      throw ArgumentError.value(weekday, 'weekday', '取值须在 1..7');
    }
    return _weekdayLabels[weekday - 1];
  }

  /// 全部星期名，按周一开始 —— 周视图表头直接取用。
  static List<String> get weekdayLabels =>
      List<String>.unmodifiable(_weekdayLabels);

  /// 去掉时间部分，返回 UTC 标记的业务日历日。
  ///
  /// 日历日只比较年月日组件，不携带时刻，也不能被 `toLocal()` 重新解释。
  /// 日期加减一律重新构造年月日，避免夏令时造成 23/25 小时误差。
  static DateTime dateOnly(DateTime value) =>
      DateTime.utc(value.year, value.month, value.day);

  /// 两个时刻是否同一自然日（只比较年月日组件）。
  static bool isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  /// 该日期所在周的周一（业务日历日）。
  static DateTime startOfWeek(DateTime value) {
    final DateTime date = dateOnly(value);
    return DateTime.utc(
      date.year,
      date.month,
      date.day - (date.weekday - DateTime.monday),
    );
  }

  /// 该日期所在月的 1 日（业务日历日）。
  static DateTime startOfMonth(DateTime value) =>
      DateTime.utc(value.year, value.month);
}
