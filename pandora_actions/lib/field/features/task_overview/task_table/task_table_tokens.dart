import 'package:flutter/material.dart';
import 'package:pandora_actions/core/theme/app_colors.dart';
import 'package:pandora_actions/core/theme/app_tokens.dart';

/// 任务数据表的列定义与视觉令牌。
///
/// 这个文件是任务列表的「小设计系统」：列顺序、列宽、行高、内边距、表头底色、
/// 行底色与截断行数都只在这里定义一次。表头与数据行都按 [TaskTableColumn.values]
/// 生成，因此不会出现「表头五列、数据行四列」或列宽各写一套的漂移。
///
/// 取值来自 `standard--frontend-visual-style` 的尺寸档位与色彩角色，不引入新的
/// 字面色值；颜色一律从 [AppColors] 计算，避免浅色值被带进深色页面。
enum TaskTableColumn {
  name('任务名称', 208),
  due('截止日期', 140),
  completion('完成情况', 92),
  progress('进度备注', 232),
  owner('负责人', 116);

  const TaskTableColumn(this.label, this.width);

  /// 表头文字；列顺序即飞书截图去掉「紧急程度」后的字段顺序。
  final String label;

  /// 固定列宽：屏宽不足时整表左右滑动，不压缩字段。
  final double width;

  /// 五列总宽，横向滚动的内容宽度。
  static double get totalWidth =>
      values.fold<double>(0, (sum, column) => sum + column.width);
}

/// 任务数据表的尺寸与色彩令牌。
abstract final class TaskTableSkin {
  const TaskTableSkin._();

  /// 单元格纵向内边距。
  static const double cellPaddingV = AppSpace.xs;

  /// 单元格横向内边距。
  static const double cellPaddingH = AppSpace.sm;

  /// 单元格最小内容高度；加内边距后约一行完成情况胶囊的高度。
  static const double cellMinHeight = 48;

  /// 行首置顶按钮的命中边长；小于行高，保证不同高度行都能垂直居中。
  static const double pinHitSize = 44;

  /// 操作区右侧留白，让按钮与数据表左边界之间有明显间隔。
  static const double pinRailGap = 4;

  /// 行左侧置顶操作区总宽：44 命中 + 4 间隔 = 48，不计入五列数据宽度。
  ///
  /// 操作区与数据表同处一条布局行，但不着行底色、画网格线，视觉上保持独立。
  static const double pinRailWidth = pinHitSize + pinRailGap;

  /// 紧凑标签区与任务名之间的间距；无标签时整段不占位。
  static const double tagGap = AppSpace.xxs / 2;

  /// 表头最小内容高度，加内边距后为 `40`。
  static const double headerMinHeight = 24;

  /// 进度备注最多显示的行数，超出以省略号结尾。
  ///
  /// 任务名称、截止日期与负责人保持完整换行；只有进度备注是「列表预览」，
  /// 完整正文在任务详情阅读，见本变更的设计决策 D5。
  static const int progressLines = 2;

  /// 行底色：首个有效标签色以该不透明度叠加在内容表面上的最终色。
  ///
  /// `standard--frontend-visual-style` 的「首标签准确原色」规则枚举的表面是首页、
  /// 日历月周日、详情与个人名单，任务列表不在此列；数据表整行铺满原色会让 14 号
  /// 正文压在主文字色上难以阅读，因此列表行改用低饱和叠加做区隔，标签胶囊本身
  /// 仍保留原色。若将来把任务列表也纳入该枚举，需要改标准而不是改这里。
  static const double rowTintOpacity = 0.16;

  /// 表头底色：主文字色极低不透明度叠加在内容表面上，两种主题都成立。
  static Color headerFill(AppColors colors) =>
      Color.alphaBlend(colors.ink.withValues(alpha: 0.05), colors.surface);

  /// 行底色；无有效标签色时返回内容表面，仍可读且不引入额外色相。
  static Color rowFill(AppColors colors, String? hex) {
    final int? value = hex != null && RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(hex)
        ? int.tryParse(hex.substring(1), radix: 16)
        : null;
    if (value == null) return colors.surface;
    return Color.alphaBlend(
      Color(0xFF000000 | value).withValues(alpha: rowTintOpacity),
      colors.surface,
    );
  }

  /// 表格网格线：比普通分隔更轻，避免每个格子都像重点轮廓。
  static Color grid(AppColors colors) => colors.hairline.withValues(alpha: 0.5);
}
