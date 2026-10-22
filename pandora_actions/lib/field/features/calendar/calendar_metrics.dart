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

  /// 周视图日期轴高度（日号 + 星期，另留上下呼吸）。
  static double weekAxisHeight(BuildContext context) => _scaled(context, 56);

  /// 小时时间画布每小时的高度（纵向滚动的基本单位）。
  static double weekHourHeight(BuildContext context) => _scaled(context, 56);

  /// 小时刻度文字与日期列之间的少量间距。
  static double weekHourLabelGap(BuildContext context) => _scaled(context, 4);

  /// 用实际字体/字号测量 `HH:mm` 的宽度，不靠固定 46dp 猜。
  static double weekHourLabelWidth(BuildContext context) {
    final TextPainter painter = TextPainter(
      text: TextSpan(text: '00:00', style: AppTheme.text(context).dense),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final double width = painter.width;
    painter.dispose();
    return width;
  }

  /// 左侧小时刻度 gutter 的宽度，与日期轴左侧空档共用。
  ///
  /// 实测文字宽度 + 少量间距 + 1dp 轮廓余量；时间画布与日期轴调用同一函数，
  /// 因此七列横向几何严格对齐，且不会因固定值浪费窄屏列宽。
  static double weekGutterWidth(BuildContext context) =>
      weekHourLabelWidth(context) + weekHourLabelGap(context) + 1;

  /// 短任务与零时长标记的最小可见/点击高度。
  static double weekMinBlockHeight(BuildContext context) =>
      _scaled(context, 30);

  /// 最小可见高度换算成的分钟数；只用于高度例外，不改变真实起止。
  static double weekMinBlockMinutes(BuildContext context) =>
      weekMinBlockHeight(context) * 60 / weekHourHeight(context);

  /// 周视图是 7 列密集数据，使用比普通页面更小的 8dp 边距，为日期列让宽。
  static const double weekContentPadding = 8;

  /// 任务块与日期列边界之间的内缩。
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

  /// 周视图日期轴（固定，不随时间画布滚动）。
  static const Key weekAxis = ValueKey<String>('calendar-week-axis');

  /// 周视图二十四小时网格（含小时线与日期列线）。
  static const Key weekGrid = ValueKey<String>('calendar-week-grid');

  /// 左侧小时刻度。
  static const Key weekHourRuler = ValueKey<String>('calendar-week-hour-ruler');

  /// 唯一纵向滚动的小时时间画布。
  static const Key weekTimeScroll = ValueKey<String>(
    'calendar-week-time-scroll',
  );

  /// 时间画布内容（`00:00–24:00` 全量）。
  static const Key weekTimeCanvas = ValueKey<String>(
    'calendar-week-time-canvas',
  );

  /// 周视图范围标题（完整日粒度日期）。
  static const Key weekRange = ValueKey<String>('calendar-week-range');

  /// 周视图中的一个任务片段（跨天任务按日各有一个唯一 Key）。
  static Key weekSegment(String taskId, DateTime day) => ValueKey<String>(
    'calendar-week-segment-$taskId-${AppDate.dayShort(day)}',
  );

  /// 周视图任务片段的第一段（兼容旧测试：同任务只挂一次）。
  static Key weekBar(String taskId) =>
      ValueKey<String>('calendar-week-bar-$taskId');

  /// 极窄重叠列放不下一个完整汉字时的静态省略/小标记。
  static Key weekNarrowMarker(String taskId, DateTime day) =>
      ValueKey<String>('calendar-week-narrow-$taskId-${AppDate.dayShort(day)}');

  /// 周视图的一列日期（点击进入该日日视图）。
  static Key weekDayColumn(DateTime day) =>
      ValueKey<String>('calendar-week-column-${AppDate.dayShort(day)}');

  /// 周视图任务区外框。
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
