/// 日历画布的**几何档位**与测试可见的稳定 Key。
///
/// 这些是日历自己的版面几何（周行、栏位、任务条、日期轴），不是配色或字级：
/// 颜色、字级、圆角、轮廓一律引用 `core/theme/app_theme.dart` 与 `core/ui/paper_ui.dart`，
/// 本文件不新增任何视觉基线取值。
///
/// 月视图采用「固定周行高 + 连续跨天条」：一周行高由日号行、3 个任务 lane
/// 与省略号行组成，不随任务条数变化；6 周月或大字号下由整张网格滚动。
library;

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/paper_ui.dart';
import 'calendar_layout.dart';
import 'calendar_models.dart';

/// 日历版面几何。
class CalendarMetrics {
  const CalendarMetrics._();

  // ---- 月视图 -----------------------------------------------------------

  /// 月格任务 lane 数（每日期最多 3 条可见任务）。
  static const int monthLaneCount = MonthCellSummary.maxRows;

  /// 月视图页面左右边距。
  static const double monthPagePadding = AppSpace.fieldPage;

  /// 周行顶部留白。
  static double monthWeekTopPadding(BuildContext context) =>
      _scaled(context, 4);

  /// 日号行高度（今日/所选日期圆形的直径也是这个值）。
  static double monthDateRowHeight(BuildContext context) =>
      _scaled(context, 28);

  /// 单个任务 lane 的高度。
  static double monthLaneHeight(BuildContext context) => _scaled(context, 24);

  /// 任务条高度（连续条、跨天同一条）。
  static double monthBarHeight(BuildContext context) => _scaled(context, 22);

  /// 省略号提示行高度。
  static double monthHintRowHeight(BuildContext context) =>
      _scaled(context, 16);

  /// 一周行总高：顶部留白 + 日号行 + 3 lane + 省略号行。
  static double monthWeekHeight(BuildContext context) =>
      monthWeekTopPadding(context) +
      monthDateRowHeight(context) +
      monthLaneCount * monthLaneHeight(context) +
      monthHintRowHeight(context);

  /// 连续条在日期列内的左右内缩：条跨列时保持一个整体轮廓。
  static double monthBarInset(BuildContext context) => _scaled(context, 1);

  // ---- 周视图 -----------------------------------------------------------

  /// 周视图日期轴高度（日号 20 + 星期 14，另留上下呼吸）。
  static double weekAxisHeight(BuildContext context) => _scaled(context, 56);

  /// 周视图任务条高度 —— 足以看清单行任务名，不为多塞行而压扁。
  static double weekBarHeight(BuildContext context) => _scaled(context, 36);

  /// 周视图任务条竖向间距。
  static double weekBarGap(BuildContext context) => _scaled(context, 12);

  /// 单个任务条 lane 的占位高度。
  static double weekStackHeight(BuildContext context) =>
      weekBarHeight(context) + weekBarGap(context);

  /// 周视图是 7 列密集数据，沿用页面 16dp 边距；列宽约 51dp。
  static const double weekContentPadding = AppSpace.fieldPage;

  /// 任务条与日期列边界之间的内缩。
  static double weekBarInset(BuildContext context) => _scaled(context, 1);

  // ---- 日视图 -----------------------------------------------------------

  /// 日视图任务卡之间的间距。
  static const double dayCardGap = AppSpace.sm;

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

  /// 一条连续月任务条。键取该 segment 的首个可见日期，
  /// 同一条跨周任务在不同周各有独立 segment，不会按天碎片化。
  static Key monthTaskBar(String taskId, DateTime firstVisibleDay) =>
      ValueKey<String>(
        'calendar-month-bar-$taskId-${AppDate.dayShort(firstVisibleDay)}',
      );

  /// 兼容旧命名的单日任务行键（等价于 [monthTaskBar] 的首个可见日期）。
  static Key monthTaskRow(String taskId, DateTime firstVisibleDay) =>
      monthTaskBar(taskId, firstVisibleDay);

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
