/// 日历画布的**几何档位**与测试可见的稳定 Key。
///
/// 这些是日历自己的版面几何（格子、任务行、任务条），不是配色或字级：
/// 颜色、字级、圆角、轮廓一律引用 `core/theme/app_theme.dart` 与 `core/ui/paper_ui.dart`，
/// 本文件不新增任何视觉基线取值。
///
/// 几何按当前文字缩放计算：字体放大时格子同步变高，不裁剪、不重排；
/// 同一状态下的格子高度只由本文件决定，因此「加载中 / 失败 / 有数据」三态完全一致。
/// 月格高度另由可用视口按周数平分（见 `calendar_month_view.dart`），
/// 但只由「周数 + 视口 + 文字缩放」决定，与任务条数无关。
library;

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/paper_ui.dart';
import 'calendar_layout.dart';
import 'calendar_models.dart';

/// 日历版面几何。
class CalendarMetrics {
  const CalendarMetrics._();

  /// 月格水平内边距。窄屏下 7 列每列只有约 46dp，横向留白必须尽量小。
  static const double monthCellPaddingX = 4;

  /// 月格纵向内边距。
  static const double monthCellPaddingY = 2;

  /// 月格任务行间距（紧凑档：任务行按条目自上而下紧排）。
  static const double monthRowGap = 0;

  /// 日期格日号行高度（按文字缩放）。
  static double dayNumberHeight(BuildContext context) =>
      _scaled(context, AppDims.navSize) * AppDims.navHeight;

  /// 一个月格任务行的高度。
  ///
  /// 与 `dense` 字级完全一致（`14 / 400 / 1.5`）：不为塞下 6 周而压行高。
  static double monthTaskRowHeight(BuildContext context) =>
      _scaled(context, AppDims.denseSize) * AppDims.denseHeight;

  /// 省略号提示行高度（与 dense 行高一致，省略号图标也按此尺寸绘制）。
  static double monthHintRowHeight(BuildContext context) =>
      _scaled(context, AppDims.denseSize);

  /// 月格内容所需的最小高度：日号 + 3 个任务行 + 省略号行 + 上下留白。
  ///
  /// 360×800 下约 `19.6 + 3 × 21 + 14 + 4 = 100.6`；6 周月为 603.6，
  /// 仍在底部导航之上的可用高度内。视口更高时每个格子按周数平分剩余高度。
  static double monthCellMinHeight(BuildContext context) =>
      monthCellPaddingY * 2 +
      dayNumberHeight(context) +
      MonthCellSummary.maxRows * (monthTaskRowHeight(context) + monthRowGap) +
      monthHintRowHeight(context);

  /// 月格固定总高（最小高度）。
  ///
  /// 月视图实际使用「视口可用高度 ÷ 周数」，但绝不低于本值；两者都只由
  /// 周数、视口与文字缩放决定，加载/失败/有数据不会改变格子位置。
  static double monthCellHeight(BuildContext context) =>
      monthCellMinHeight(context);

  /// 周视图固定日期轴高度（七个自然日，每列两行：日号 + 星期）。
  ///
  /// 日期轴使用紧凑可视标签（`17` / `周一`），完整
  /// `YYYY.MM.DD 周X` 保留在周范围行与语义标签中，避免 7 列互相覆盖。
  static double weekAxisHeight(BuildContext context) =>
      2 * AppSpace.xxs +
      _scaled(context, AppDims.navSize) * AppDims.navHeight +
      _scaled(context, AppDims.denseSize) * AppDims.denseHeight;

  /// 周视图任务条高度 —— 足以看清单行任务名，不为多塞行而压扁。
  static double weekBarHeight(BuildContext context) =>
      _scaled(context, AppDims.denseSize) * AppDims.denseHeight + AppSpace.sm;

  /// 周视图任务条间距。
  static const double weekBarGap = 4;

  /// 周视图任务条堆叠区的每行高度。
  static double weekStackHeight(BuildContext context) =>
      weekBarHeight(context) + weekBarGap;

  /// 周视图任务条与日期列的页面边距。
  ///
  /// 周视图是 7 列密集数据，采用间距档位中的紧凑档 `8`（普通页面边距仍为 16）：
  /// 窄屏 `DD` 日号与 `周X` 仍完整落在列内，不靠缩字或相互覆盖。
  static const double weekContentPadding = AppSpace.xs;

  /// 任务条与日期列边界之间的内缩，避免相邻日期条首尾相贴。
  static const double weekBarInset = 2;

  /// 日视图任务卡之间的间距。
  static const double dayCardGap = AppSpace.xs;

  static double _scaled(BuildContext context, double size) =>
      MediaQuery.textScalerOf(context).scale(size);
}

/// 日历界面的稳定 Key —— 供交互测试与集成断言定位真实控件（不靠文案猜）。
class CalendarKeys {
  const CalendarKeys._();

  /// 月视图年月标题（可点击打开年月面板）。
  static const Key monthTitle = ValueKey<String>('calendar-month-title');

  /// 月视图整月网格。
  static const Key monthGrid = ValueKey<String>('calendar-month-grid');

  /// 状态条（加载 / 失败 / 未全部载入）。
  static const Key statusStrip = ValueKey<String>('calendar-status-strip');

  /// 前一个月 / 后一个月。
  static const Key previousMonth = ValueKey<String>('calendar-previous-month');
  static const Key nextMonth = ValueKey<String>('calendar-next-month');

  /// 「回到本月」（按需出现）。
  static const Key backToCurrentMonth = ValueKey<String>(
    'calendar-back-to-current-month',
  );

  /// 年月面板。
  static const Key monthPicker = ValueKey<String>('calendar-month-picker');
  static const Key monthPickerConfirm = ValueKey<String>(
    'calendar-month-picker-confirm',
  );
  static const Key monthPickerCancel = ValueKey<String>(
    'calendar-month-picker-cancel',
  );
  static const Key monthPickerPreviousYear = ValueKey<String>(
    'calendar-month-picker-previous-year',
  );
  static const Key monthPickerNextYear = ValueKey<String>(
    'calendar-month-picker-next-year',
  );
  static Key monthPickerMonth(int month) =>
      ValueKey<String>('calendar-month-picker-month-$month');

  /// 月视图的一个日期格。
  static Key dayCell(DateTime day) =>
      ValueKey<String>('calendar-cell-${AppDate.dayShort(day)}');

  /// 月格中的一条任务行（同一条跨天任务在不同日期格里各有一个）。
  static Key monthTaskRow(String taskId, DateTime day) =>
      ValueKey<String>('calendar-row-$taskId-${AppDate.dayShort(day)}');

  /// 月格中的省略号提示（还有未显示的任务）。
  static Key hiddenHint(DateTime day) =>
      ValueKey<String>('calendar-hidden-${AppDate.dayShort(day)}');

  /// 周视图的一个日期表头。
  static Key weekDayHeader(DateTime day) =>
      ValueKey<String>('calendar-week-day-${AppDate.dayShort(day)}');

  /// 周视图范围标题（完整日粒度日期）。
  static const Key weekRange = ValueKey<String>('calendar-week-range');

  /// 周视图的一条任务条。
  static Key weekBar(String taskId) =>
      ValueKey<String>('calendar-week-bar-$taskId');

  /// 周视图任务条堆叠区。
  static const Key weekStack = ValueKey<String>('calendar-week-stack');

  /// 周视图空状态。
  static const Key weekEmpty = ValueKey<String>('calendar-week-empty');

  /// 日视图的一条任务项。
  static Key dayTaskItem(String taskId) =>
      ValueKey<String>('calendar-day-task-$taskId');

  /// 日视图列表。
  static const Key dayList = ValueKey<String>('calendar-day-list');

  /// 日视图空状态。
  static const Key dayEmpty = ValueKey<String>('calendar-day-empty');
}

/// 任务行 / 任务条的着色 —— 与 `core` 的 [TaskColor] **同一算法**。
///
/// `AppColors` 实现了 `TaskColors`，低饱和半透明（`0.60` 叠加于内容表面）
/// 由它统一计算；本页只取用，不另写配色常量。
/// 未知状态不伪装成四状态之一：用内容表面 + 轻轮廓，并如实显示后端原文。
class CalendarTaskTint {
  const CalendarTaskTint._();

  static Color fill(BuildContext context, CalendarTask task) {
    final AppColors colors = AppTheme.colors(context);
    final TaskStatus? status = task.status;
    return status == null ? colors.surface : colors.taskTint(status);
  }

  static Color border(BuildContext context, CalendarTask task) {
    final AppColors colors = AppTheme.colors(context);
    return task.status == null ? colors.hairline : colors.taskBorder;
  }

  static Color ink(BuildContext context, CalendarTask task) {
    final AppColors colors = AppTheme.colors(context);
    final TaskStatus? status = task.status;
    return status == null ? colors.ink : colors.taskInk(status);
  }

  /// 该任务的状态是否无法识别（界面据此额外给出文字标记）。
  static bool isUnknown(CalendarTask task) => task.status == null;
}
