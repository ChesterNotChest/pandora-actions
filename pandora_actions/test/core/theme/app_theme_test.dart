import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/task_status.dart';

/// 色板与主题基线 —— `standard--frontend-visual-style` 的可测断言。
void main() {
  test('所有 Material 文字槽位使用内嵌字体与规定字号，包含登录标题', () {
    for (final theme in <ThemeData>[AppTheme.light(), AppTheme.dark()]) {
      final text = theme.textTheme;
      for (final style in <TextStyle?>[
        text.displayLarge,
        text.displayMedium,
        text.displaySmall,
        text.headlineLarge,
        text.headlineMedium,
        text.headlineSmall,
        text.titleLarge,
        text.titleMedium,
        text.titleSmall,
        text.bodyLarge,
        text.bodyMedium,
        text.bodySmall,
        text.labelLarge,
        text.labelMedium,
        text.labelSmall,
      ]) {
        expect(style, isNotNull);
        expect(style!.fontFamily, AppTheme.fontFamily);
        expect(<double>{14, 16, 20, 28}, contains(style.fontSize));
      }
    }
  });

  group('纸面色板（两主题同一组语义角色）', () {
    test('浅色色板与规格基线逐值一致', () {
      const AppColors c = AppColors.light;
      expect(c.paper, const Color(0xFFFFFCF2));
      expect(c.surface, const Color(0xFFFFFFFF));
      expect(c.ink, const Color(0xFF24231F));
      expect(c.inkMuted, const Color(0xFF605D55));
      expect(c.butter, const Color(0xFFFFE59A));
      expect(c.coral, const Color(0xFFF7D9CF));
      expect(c.mint, const Color(0xFFEAF2D0));
      expect(c.sky, const Color(0xFFD9EEF2));
      expect(c.lilac, const Color(0xFFEEE8F7));
      expect(c.coralAccent, const Color(0xFFE98273));
      expect(c.danger, const Color(0xFFA52A2A));
    });

    test('深色色板与规格基线逐值一致', () {
      const AppColors c = AppColors.dark;
      expect(c.paper, const Color(0xFF211F1B));
      expect(c.surface, const Color(0xFF2C2924));
      expect(c.ink, const Color(0xFFF7F0E3));
      expect(c.inkMuted, const Color(0xFFC9C0AF));
      expect(c.butter, const Color(0xFF75602F));
      expect(c.coral, const Color(0xFF704C46));
      expect(c.mint, const Color(0xFF4D623B));
      expect(c.sky, const Color(0xFF3E5C66));
      expect(c.lilac, const Color(0xFF5F506F));
      expect(c.coralAccent, const Color(0xFFD99A8A));
      expect(c.danger, const Color(0xFFF2B8AD));
    });

    test('深浅主题的角色一一对应，不混用', () {
      const AppColors light = AppColors.light;
      const AppColors dark = AppColors.dark;
      expect(light.brightness, Brightness.light);
      expect(dark.brightness, Brightness.dark);
      for (final Color value in <Color>[
        light.paper,
        light.surface,
        light.ink,
        light.inkMuted,
        light.butter,
        light.coral,
        light.mint,
        light.sky,
        light.lilac,
        light.coralAccent,
        light.danger,
      ]) {
        expect(dark.paper == value && light.paper == value, isFalse);
      }
      // 两套色板在亮度上确实相反：深色纸面比浅色纸面暗得多。
      expect(
        dark.paper.computeLuminance() < light.paper.computeLuminance(),
        isTrue,
      );
    });
  });

  group('主题构图', () {
    test('主题带出内嵌中文字体与纸面底色', () {
      for (final ThemeData theme in <ThemeData>[
        AppTheme.light(),
        AppTheme.dark(),
      ]) {
        expect(theme.textTheme.bodyMedium?.fontFamily, AppTheme.fontFamily);
        expect(theme.textTheme.bodyLarge?.fontFamily, AppTheme.fontFamily);
        expect(theme.colorScheme.surfaceTint, Colors.transparent);
        final AppColors colors = theme.extension<AppColors>()!;
        expect(theme.scaffoldBackgroundColor, colors.paper);
        expect(theme.appBarTheme.backgroundColor, colors.paper);
        // 页眉无分割线/投影。
        expect(theme.appBarTheme.elevation, 0);
        expect(theme.appBarTheme.scrolledUnderElevation, 0);
      }
      expect(AppTheme.light().brightness, Brightness.light);
      expect(AppTheme.dark().brightness, Brightness.dark);
    });

    test('文字动作按钮为胶囊：圆角随高度取一半', () {
      final ThemeData theme = AppTheme.light();
      final ShapeBorder? shape = theme.filledButtonTheme.style?.shape?.resolve(
        <WidgetState>{},
      );
      expect(shape, isA<RoundedRectangleBorder>());
      final RoundedRectangleBorder border = shape! as RoundedRectangleBorder;
      expect(border.borderRadius, AppRadius.pillOf(48));
      expect(border.borderRadius, BorderRadius.circular(24));
      // 三种角色（主要/次要/危险）遵循同一几何规则。
      for (final ButtonStyle? style in <ButtonStyle?>[
        theme.filledButtonTheme.style,
        theme.outlinedButtonTheme.style,
        theme.textButtonTheme.style,
      ]) {
        final ShapeBorder? s = style?.shape?.resolve(<WidgetState>{});
        if (s is RoundedRectangleBorder) {
          expect(s.borderRadius, BorderRadius.circular(24));
        }
      }
    });

    test('输入框圆角 12，聚焦用 2 像素主文字色轮廓', () {
      final ThemeData theme = AppTheme.light();
      const AppColors colors = AppColors.light;
      final InputDecorationThemeData input = theme.inputDecorationTheme;
      expect(
        (input.enabledBorder! as OutlineInputBorder).borderRadius,
        AppRadius.fieldBorder,
      );
      final OutlineInputBorder focused =
          input.focusedBorder! as OutlineInputBorder;
      expect(focused.borderSide.width, AppStroke.strong);
      expect(focused.borderSide.color, colors.ink);
      final OutlineInputBorder idle =
          input.enabledBorder! as OutlineInputBorder;
      expect(idle.borderSide.width, AppStroke.hair);
      expect(idle.borderSide.color, colors.inkMuted);
    });

    test('两主题的角色取值随主题切换而不是另生成第三套', () {
      final AppColors light = AppTheme.of(Brightness.light)
          .extension<AppColors>()!;
      final AppColors dark = AppTheme.of(Brightness.dark)
          .extension<AppColors>()!;
      expect(light, AppColors.light);
      expect(dark, AppColors.dark);
      expect(AppTheme.colorsExtension(Brightness.dark), AppColors.dark);
    });
  });

  group('文字层级', () {
    test('字号/字重/行高逐档与规格一致', () {
      final AppTextStyles t = AppTextStyles.of(AppColors.light);
      expect(t.pageTitle.fontSize, 28);
      expect(t.pageTitle.fontWeight, FontWeight.w700);
      expect(t.pageTitle.height, 1.25);
      expect(t.section.fontSize, 20);
      expect(t.section.fontWeight, FontWeight.w600);
      expect(t.section.height, 1.3);
      expect(t.body.fontSize, 16);
      expect(t.body.fontWeight, FontWeight.w400);
      expect(t.body.height, 1.5);
      expect(t.dense.fontSize, 14);
      expect(t.dense.height, 1.5);
      expect(t.nav.fontSize, 14);
      expect(t.nav.fontWeight, FontWeight.w600);
      expect(t.nav.height, 1.4);
    });

    test('两主题的字级完全相同，只有颜色不同', () {
      final AppTextStyles light = AppTextStyles.of(AppColors.light);
      final AppTextStyles dark = AppTextStyles.of(AppColors.dark);
      expect(light.body.fontSize, dark.body.fontSize);
      expect(light.body.fontWeight, dark.body.fontWeight);
      expect(light.body.height, dark.body.height);
      expect(light.pageTitle.fontSize, dark.pageTitle.fontSize);
      expect(light.body.color, isNot(dark.body.color));
      expect(light.dense.color, AppColors.light.inkMuted);
      expect(dark.dense.color, AppColors.dark.inkMuted);
      expect(light.body.fontFamily, AppTheme.fontFamily);
      expect(dark.pageTitle.fontFamily, AppTheme.fontFamily);
    });
  });

  group('尺寸档位只有限的几档', () {
    test('间距 / 圆角 / 轮廓 / 图标', () {
      expect(
        <double>[
          AppSpace.xxs,
          AppSpace.xs,
          AppSpace.sm,
          AppSpace.md,
          AppSpace.lg,
          AppSpace.xl,
        ],
        <double>[4, 8, 12, 16, 24, 32],
      );
      expect(AppSpace.iconText, 8);
      expect(AppSpace.formRow, 12);
      expect(AppSpace.fieldPage, 16);
      expect(AppSpace.adminWork, 24);
      expect(
        <double>[AppRadius.chip, AppRadius.field, AppRadius.card],
        <double>[8, 12, 20],
      );
      expect(AppRadius.pillOf(48), BorderRadius.circular(24));
      expect(<double>[AppStroke.hair, AppStroke.strong], <double>[1, 2]);
      expect(
        <double>[AppIconSize.action, AppIconSize.navigation],
        <double>[24, 28],
      );
      // 图标笔画按尺寸校准：24 单位栅格上 2 单位。
      expect(AppStroke.glyphStroke(24), 2);
    });
  });

  group('日期与星期格式统一', () {
    test('日粒度 YYYY.MM.DD 周X，星期按真实日期计算', () {
      // 规格给出的示例：2026-09-01 是周二。
      final String formatted = AppDate.day(DateTime(2026, 9, 1));
      expect(formatted, '2026.09.01 周二');
      expect(DateTime(2026, 9, 1).weekday, DateTime.tuesday);
      expect(AppDate.day(DateTime(2026, 1, 4)), '2026.01.04 周日');
      expect(AppDate.day(DateTime(2026, 1, 5)), '2026.01.05 周一');
      expect(AppDate.day(DateTime(2026, 12, 31)), '2026.12.31 周四');
    });

    test('月粒度 YYYY.MM', () {
      expect(AppDate.month(DateTime(2026, 9, 1)), '2026.09');
      expect(AppDate.month(DateTime(2026, 12, 31)), '2026.12');
      expect(AppDate.month(DateTime(2027, 1, 1)), '2027.01');
    });

    test('不并存连字符或缺星期的第二套写法', () {
      final String day = AppDate.day(DateTime(2026, 9, 1));
      expect(day.contains('-'), isFalse);
      expect(day.contains('/'), isFalse);
      expect(day.contains('周'), isTrue);
      expect(AppDate.month(DateTime(2026, 9, 1)).contains('周'), isFalse);
    });

    test('星期名与周边界', () {
      expect(AppDate.weekdayLabel(1), '周一');
      expect(AppDate.weekdayLabel(7), '周日');
      expect(AppDate.weekdayLabels.length, 7);
      expect(AppDate.weekdayLabels.first, '周一');
      expect(() => AppDate.weekdayLabel(0), throwsArgumentError);
      expect(() => AppDate.weekdayLabel(8), throwsArgumentError);
      // 周视图按周一开始。
      expect(
        AppDate.startOfWeek(DateTime(2026, 9, 3)),
        DateTime.utc(2026, 8, 31),
      );
      expect(
        AppDate.startOfWeek(DateTime(2026, 9, 6)),
        DateTime.utc(2026, 8, 31),
      );
      expect(
        AppDate.startOfWeek(DateTime(2026, 9, 7)),
        DateTime.utc(2026, 9, 7),
      );
      expect(
        AppDate.startOfMonth(DateTime(2026, 9, 17)),
        DateTime.utc(2026, 9, 1),
      );
    });

    test('dateOnly / isSameDay 忽略时刻', () {
      final DateTime withTime = DateTime(2026, 9, 1, 23, 59, 59);
      expect(AppDate.dateOnly(withTime), DateTime.utc(2026, 9, 1));
      expect(
        AppDate.isSameDay(withTime, DateTime(2026, 9, 1, 0, 0, 1)),
        isTrue,
      );
      expect(AppDate.isSameDay(withTime, DateTime(2026, 9, 2)), isFalse);
    });
  });

  group('任务状态着色（低饱和半透明，各处一致）', () {
    test('四状态各自的色板角色与不透明度 0.60', () {
      const AppColors c = AppColors.light;
      expect(AppColors.taskTintOpacity, 0.60);
      expect(c.taskRole(TaskStatus.pendingReview), c.butter);
      expect(c.taskRole(TaskStatus.ongoing), c.sky);
      expect(c.taskRole(TaskStatus.rejected), c.coral);
      expect(c.taskRole(TaskStatus.closed), c.lilac);

      for (final TaskStatus status in TaskStatus.values) {
        final Color expected = Color.alphaBlend(
          c.taskRole(status).withValues(alpha: 0.60),
          c.surface,
        );
        expect(c.taskTint(status), expected);
        // 已合成：最终底色不透明，不靠叠加层数变化。
        expect(c.taskTint(status).a, 1.0);
      }
    });

    test('不是高饱和实心色块，且四状态互相可分辨', () {
      const AppColors c = AppColors.light;
      final Set<Color> tints = TaskStatus.values
          .map((TaskStatus s) => c.taskTint(s))
          .toSet();
      expect(tints.length, 4);
      for (final TaskStatus status in TaskStatus.values) {
        expect(c.taskTint(status), isNot(c.taskRole(status)));
        // 最终底色比原始色板亮（与白面合成后被提亮）。
        expect(
          c.taskTint(status).computeLuminance() >=
              c.taskRole(status).computeLuminance() - 0.001,
          isTrue,
        );
      }
    });

    test('深色主题按当前色板计算，文字仍取主文字色', () {
      const AppColors c = AppColors.dark;
      for (final TaskStatus status in TaskStatus.values) {
        expect(
          c.taskTint(status),
          Color.alphaBlend(
            c.taskRole(status).withValues(alpha: 0.60),
            c.surface,
          ),
        );
        expect(c.taskInk(status), c.ink);
      }
      expect(
        TaskStatus.values.map((TaskStatus s) => c.taskTint(s)).toSet().length,
        4,
      );
    });

    test('TaskColor 与 AppColors 共用同一算法（不出现第二套）', () {
      const AppColors c = AppColors.light;
      for (final TaskStatus status in TaskStatus.values) {
        expect(TaskColor.tint(c, status), c.taskTint(status));
        expect(TaskColor.ink(c, status), c.taskInk(status));
        expect(TaskColor.border(c, status), c.taskBorder);
        expect(TaskColor.accessibleLabel(status), status.label);
      }
      expect(TaskColor.tintOpacity, 0.60);
    });

    test('文字在最终底色上保持足够对比（WCAG 4.5:1）', () {
      double contrast(Color a, Color b) {
        final double la = a.computeLuminance();
        final double lb = b.computeLuminance();
        final double hi = la > lb ? la : lb;
        final double lo = la > lb ? lb : la;
        return (hi + 0.05) / (lo + 0.05);
      }

      for (final AppColors c in <AppColors>[AppColors.light, AppColors.dark]) {
        for (final TaskStatus status in TaskStatus.values) {
          expect(
            contrast(c.taskInk(status), c.taskTint(status)),
            greaterThanOrEqualTo(4.5),
            reason: '${c.brightness} / ${status.label} 文字与底色对比不足',
          );
        }
      }
    });

    test('次要文字与墨色在各自纸面/内容面上达到 4.5:1', () {
      double contrast(Color a, Color b) {
        final double la = a.computeLuminance();
        final double lb = b.computeLuminance();
        final double hi = la > lb ? la : lb;
        final double lo = la > lb ? lb : la;
        return (hi + 0.05) / (lo + 0.05);
      }

      for (final AppColors c in <AppColors>[AppColors.light, AppColors.dark]) {
        expect(contrast(c.ink, c.paper), greaterThanOrEqualTo(4.5));
        expect(contrast(c.ink, c.surface), greaterThanOrEqualTo(4.5));
        expect(contrast(c.inkMuted, c.surface), greaterThanOrEqualTo(4.5));
        expect(contrast(c.inkMuted, c.paper), greaterThanOrEqualTo(4.5));
        expect(contrast(c.danger, c.surface), greaterThanOrEqualTo(4.5));
      }
    });
  });
}
