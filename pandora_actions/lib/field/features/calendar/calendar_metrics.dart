/// 日历画布的**几何档位**与测试可见的稳定 Key。
///
/// 这些是日历自己的版面几何（格子、任务行、任务条），不是配色或字级：
/// 颜色、字级、圆角、轮廓一律引用 `core/theme/app_theme.dart` 与 `core/ui/paper_ui.dart`，
/// 本文件不新增任何视觉基线取值。
///
/// 几何按当前文字缩放计算：字体放大时格子同步变高，不裁剪、不重排；
/// 同一状态下的格子高度只由本文件决定，因此「加载中 / 失败 / 有数据」三态完全一致。
library;

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/paper_ui.dart';
import 'calendar_layout.dart';
import 'calendar_models.dart';

/// 日历版面几何。
class CalendarMetrics {
  const CalendarMetrics._();

  /// 状态条固定高度：加载、失败、就绪三态**同一高度**，网格不因状态变化重排。
  static const double statusStripHeight = 44;

  /// 月格内边距。
  static const double monthCellPadding = 4;

  /// 月格内的行间距。
  static const double monthRowGap = 2;

  /// 日期格日号行高度。
  static double dayNumberHeight(BuildContext context) =>
      _scaled(context, AppDims.navSize) * AppDims.navHeight + AppSpace.xxs;

  /// 一个月格任务行的高度（一个任务条目 = 一行，标题折行不改变计数）。
  static double monthTaskRowHeight(BuildContext context) =>
      _scaled(context, AppDims.denseSize) * AppDims.denseHeight + AppSpace.xxs;

  /// 省略号提示行高度。
  static double monthHintRowHeight(BuildContext context) =>
      _scaled(context, AppDims.denseSize) + AppSpace.xxs;

  /// 月格固定总高：日号行 + 3 个任务行 + 省略号行。
  ///
  /// 固定高度是「加载与失败时保持整月平铺、数据到达后不变形」的实现基础：
  /// 任务多少都不改变格子尺寸，也不在格内纵向滚动。
  static double monthCellHeight(BuildContext context) =>
      monthCellPadding * 2 +
      dayNumberHeight(context) +
      MonthCellSummary.maxRows * (monthTaskRowHeight(context) + monthRowGap) +
      monthHintRowHeight(context);

  /// 周视图日期轴高度（七个自然日，按 `YYYY.MM.DD` / `周X` 两行呈现）。
  ///
  /// 「今天」标记占固定高度的一行：某天是不是今天都不改变日期轴高度，
  /// 因此日期轴与下方任务条区的位置在三态与各周之间保持一致。
  static double weekAxisHeight(BuildContext context) =>
      weekTodaySlotHeight(context) +
      _scaled(context, AppDims.denseSize) * AppDims.denseHeight +
      _scaled(context, AppDims.navSize) * AppDims.navHeight +
      AppSpace.xs;

  /// 日期轴里「今天」标记那一行的高度（每列都预留）。
  static double weekTodaySlotHeight(BuildContext context) =>
      _scaled(context, AppDims.denseSize) * AppDims.denseHeight + AppSpace.xxs;

  /// 周视图任务条高度 —— 足以看清单行任务名，不为多塞行而压扁。
  static double weekBarHeight(BuildContext context) =>
      _scaled(context, AppDims.denseSize) * AppDims.denseHeight + AppSpace.xs;

  /// 周视图任务条间距。
  static const double weekBarGap = 4;

  /// 周视图任务条堆叠区的总高。
  static double weekStackHeight(BuildContext context) =>
      weekBarHeight(context) + weekBarGap;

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

  /// 周视图的一条任务条。
  static Key weekBar(String taskId) =>
      ValueKey<String>('calendar-week-bar-$taskId');

  /// 周视图任务条堆叠区。
  static const Key weekStack = ValueKey<String>('calendar-week-stack');

  /// 日视图的一条任务项。
  static Key dayTaskItem(String taskId) =>
      ValueKey<String>('calendar-day-task-$taskId');

  /// 日视图列表。
  static const Key dayList = ValueKey<String>('calendar-day-list');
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
