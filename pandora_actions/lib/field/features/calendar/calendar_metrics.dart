/// 日历画布的**几何档位**与测试可见的稳定 Key。
///
/// 这些是日历自己的版面几何（周行、栏位、任务条、日期轴），不是配色或字级：
/// 颜色、字级、圆角、轮廓一律引用 `core/theme/app_theme.dart` 与 `core/ui/paper_ui.dart`，
/// 本文件不新增任何视觉基线取值。
///
/// 月视图采用「固定周行高 + 连续跨天条」：一周行高由日号行、3 个任务 lane
/// 与 `+n` 提示行组成，不随任务条数变化；6 周月或大字号下由整张网格滚动。
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/paper_ui.dart';
import 'calendar_layout.dart';
import 'calendar_models.dart';

/// 日历版面几何。
/// 月视图可选几何/样式覆盖（仅每日事项显式传入）。
///
/// 为 null 时共享日历完全沿用 [CalendarMetrics]，任务/人员月历默认不变。
@immutable
class CalendarWeekGeometry {
  const CalendarWeekGeometry({
    required this.weekHeight,
    this.topPadding = 2,
    this.dateRowHeight = 36,
    this.markerDiameter = 32,
    this.dateFontSize = 16,
    this.dateBaseline = 26,
    this.ruleColor = const Color(0xFFCCD2D2),
    this.dateColor = const Color(0xFF303A3A),
    this.adjacentDateColor = const Color(0xFF89908F),
    this.weekendDateColor,
    this.adjacentWeekendDateColor,
    this.selectedFill = const Color(0xFFFFDDA2),
  });

  final double weekHeight;
  final double topPadding;
  final double dateRowHeight;
  final double markerDiameter;
  final double dateFontSize;
  final double dateBaseline;
  final Color ruleColor;
  final Color dateColor;
  final Color adjacentDateColor;

  /// 本月周六/周日的日期文字色；null 时由共享日期格回退到主题的次要文字色。
  ///
  /// 只按 `day.weekday` 取值，与节假日「休／班」状态无关。
  final Color? weekendDateColor;

  /// 相邻月份周六/周日的日期文字色；null 时回退到相邻月文字色。
  final Color? adjacentWeekendDateColor;
  final Color selectedFill;
}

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

  /// `+n` 提示行高度。
  static double monthHintRowHeight(BuildContext context) =>
      _scaled(context, 16);

  /// 一周行总高：顶部留白 + 日号行 + 可配置 lane 数 + `+n` 提示行。
  ///
  /// 任务月历使用默认 3 lane；每日事项显式传 2，保证两天条 + 底部计数。
  static double monthWeekHeight(
    BuildContext context, {
    int laneCount = monthLaneCount,
  }) =>
      monthWeekTopPadding(context) +
      monthDateRowHeight(context) +
      laneCount * monthLaneHeight(context) +
      monthHintRowHeight(context);

  /// 连续条在日期列内的左右内缩：条跨列时保持一个整体轮廓。
  static double monthBarInset(BuildContext context) => _scaled(context, 1);

  // ---- 目标人员详情 compact 月视图（仅目标页显式启用） ----------------

  static const double compactMonthPagePadding = 6;
  static const double compactMonthTaskFontSize = 11;
  static const double compactMonthDateFontSize = 11;
  static const double compactMonthWeekdayFontSize = 10;
  static const double compactMonthHintFontSize = 10;

  static double compactMonthWeekTopPadding(BuildContext context) =>
      _scaled(context, 2);

  static double compactMonthDateRowHeight(BuildContext context) =>
      _scaled(context, 22);

  static double compactMonthLaneHeight(BuildContext context) =>
      _scaled(context, 18);

  static double compactMonthBarHeight(BuildContext context) =>
      _scaled(context, 18);

  static double compactMonthHintRowHeight(BuildContext context) =>
      _scaled(context, 10);

  /// 2 + 22 + 3×18 + 10 = 88dp（1.0 字号）。
  static double compactMonthWeekHeight(
    BuildContext context, {
    int laneCount = monthLaneCount,
  }) =>
      compactMonthWeekTopPadding(context) +
      compactMonthDateRowHeight(context) +
      laneCount * compactMonthLaneHeight(context) +
      compactMonthHintRowHeight(context);

  // ---- 周视图 -----------------------------------------------------------

  /// 周视图日期轴高度（日号 + 星期，另留上下呼吸）。
  static double weekAxisHeight(BuildContext context) => _scaled(context, 56);

  /// 一小时泳道的纵向高度。
  ///
  /// 从 72 缩短为 36；24 小时画布高度为 864。随 textScaler 缩放，
  /// 短任务点击区域仍由最小块高度及重叠布局共同保障。
  static double weekHourHeight(BuildContext context) => _scaled(context, 36);

  /// 周视图泳道任务标题基线字号（设计定值，不改变全局 AppDims）。
  static const double weekLaneTitleFontSize = 12;

  /// 周视图顶部固定全天横条标题基线字号。
  static const double weekAllDayTitleFontSize = 12;

  /// 周视图 `+n` 聚合块中央计数与全天 `+N` 提示字号。
  static const double weekOverlapMarkerFontSize = 12;

  /// 同日重叠的列数上限；1/2/3 条使用实际条数，4 条以上固定三列。
  static const int weekOverlapColumnCount = 3;

  /// 4 条以上时仍直显的任务列数，第三列留给总数 `+n`。
  static const int weekOverlapDirectColumnCount = 2;

  /// `+n` 聚合块色标辅助条的厚度。
  static const double weekOverlapTabThickness = 2;

  /// 小时刻度文字与日期列之间的少量间距。
  static double weekHourLabelGap(BuildContext context) => _scaled(context, 3);

  /// 刻度左侧呼吸位；不把第一个 `07` 贴到屏幕边缘。
  static double weekHourLabelLeading(BuildContext context) =>
      _scaled(context, 3);

  /// 用实际字体/字号测量两位小时 `HH` 的宽度，不靠固定宽度猜。
  ///
  /// 参考图的小时轴只写 `07` / `08`，完整 `07:00` 留给语义与读屏；这样
  /// 窄屏不必为 `:00` 让出约两个汉字宽的日期列。
  static double weekHourLabelWidth(BuildContext context) =>
      _measureTextWidth(context, '00');

  /// 顶部「全天」区左侧标签宽度；与小时刻度共用同一条左侧留白。
  static double weekAllDayLabelWidth(BuildContext context) =>
      _measureTextWidth(context, '全天');

  static double _measureTextWidth(BuildContext context, String text) {
    final TextPainter painter = TextPainter(
      text: TextSpan(text: text, style: AppTheme.text(context).dense),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final double width = painter.width;
    painter.dispose();
    return width;
  }

  /// 左侧小时刻度 gutter 的宽度，与日期轴和全天区左侧空档共用。
  ///
  /// 取两位小时与「全天」标签中更宽者；仍远窄于旧的 `HH:mm` 刻度，
  /// 七列横向几何严格对齐，且不会因固定值浪费窄屏列宽。
  static double weekGutterWidth(BuildContext context) =>
      weekHourLabelLeading(context) +
      math.max(weekHourLabelWidth(context), weekAllDayLabelWidth(context)) +
      weekHourLabelGap(context);

  /// 短任务与零时长标记的最小可见/点击高度。
  static double weekMinBlockHeight(BuildContext context) =>
      _scaled(context, 30);

  /// 最小可见高度换算成的分钟数；只用于高度例外，不改变真实起止。
  static double weekMinBlockMinutes(BuildContext context) =>
      weekMinBlockHeight(context) * 60 / weekHourHeight(context);

  /// 周视图正文直接铺满可用宽度：页边距、刻度与块内边距都不再重复吃列宽。
  ///
  /// 参考图的主体是无横向滚动的七列日期轴；窄屏上每一像素都会变成
  /// 名称的可读宽度，因此这里不保留普通页面的 8dp 外边距。
  static const double weekContentPadding = 0;

  /// 任务块与日期列边界之间的内缩；只留半个像素的相邻块间隙。
  static double weekBarInset(BuildContext context) => _scaled(context, 0.5);

  /// 顶部全天区固定展示的行数。
  static const int weekAllDayVisibleLaneCount = 1;

  /// 顶部全天区的单行横条高度。
  static double weekAllDayRowHeight(BuildContext context) =>
      _scaled(context, 26);

  /// 顶部全天区的行距。
  static double weekAllDayRowGap(BuildContext context) => _scaled(context, 2);

  /// 顶部全天区的上下呼吸位。
  static double weekAllDayBandPadding(BuildContext context) =>
      _scaled(context, 3);

  /// 顶部全天区底部的 `+N` 计数行高度。
  static double weekAllDayCountHeight(BuildContext context) =>
      _scaled(context, 14);

  /// 顶部全天区总高度：横条行 + 底部计数行。
  static double weekAllDayBandHeight(BuildContext context) =>
      weekAllDayBandPadding(context) * 2 +
      weekAllDayVisibleLaneCount * weekAllDayRowHeight(context) +
      (weekAllDayVisibleLaneCount - 1) * weekAllDayRowGap(context) +
      weekAllDayCountHeight(context);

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

  static Key monthWeekRow(int week) =>
      ValueKey<String>('calendar-month-week-$week');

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

  /// 日期旁的「休／班」徽标；未知、普通日或普通周末不渲染。
  static Key holidayBadge(DateTime day) =>
      ValueKey<String>('calendar-holiday-${AppDate.dayShort(day)}');

  /// 目标员工月视图中作为独立动作的日志日号。
  static Key journalDay(DateTime day) =>
      ValueKey<String>('calendar-journal-day-${AppDate.dayShort(day)}');

  /// 一条连续月任务条。键取该 segment 的首个可见日期，
  /// 同一条跨周任务在不同周各有独立 segment，不会按天碎片化。
  static Key monthTaskBar(String taskId, DateTime firstVisibleDay) =>
      ValueKey<String>(
        'calendar-month-bar-$taskId-${AppDate.dayShort(firstVisibleDay)}',
      );

  /// 兼容旧命名的单日任务行键（等价于 [monthTaskBar] 的首个可见日期）。
  static Key monthTaskRow(String taskId, DateTime firstVisibleDay) =>
      monthTaskBar(taskId, firstVisibleDay);

  /// 月格中的 `+n` 提示（还有未显示的任务）。
  static Key hiddenHint(DateTime day) =>
      ValueKey<String>('calendar-hidden-${AppDate.dayShort(day)}');

  /// 周视图的一个日期表头。
  static Key weekDayHeader(DateTime day) =>
      ValueKey<String>('calendar-week-day-${AppDate.dayShort(day)}');

  static Key weekDayJournal(DateTime day) =>
      ValueKey<String>('calendar-week-journal-${AppDate.dayShort(day)}');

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

  /// 周视图中的一个任务片段（兼容旧测试：同任务只挂第一段）。
  static Key weekSegment(String taskId, DateTime day) => ValueKey<String>(
    'calendar-week-segment-$taskId-${AppDate.dayShort(day)}',
  );

  /// 周视图中的一个全宽普通块；同任务同日多段靠开始分钟区分。
  static Key weekTaskPiece(String taskId, DateTime day, int startMinute) =>
      ValueKey<String>(
        'calendar-week-piece-$taskId-${AppDate.dayShort(day)}-$startMinute',
      );

  /// 周视图中的一个 `+n` 聚合块；用真实开始分钟稳定定位。
  static Key weekOverlapBlock(DateTime day, int startMinute) =>
      ValueKey<String>(
        'calendar-week-overlap-${AppDate.dayShort(day)}-$startMinute',
      );

  /// 重叠段锚定浮窗根节点。
  static const Key weekOverlapPopover = ValueKey<String>(
    'calendar-week-overlap-popover',
  );

  /// 第三列 `+n` 聚合块底部的多标签色标条。
  static Key weekOverlapTabs(DateTime day, int startMinute) => ValueKey<String>(
    'calendar-week-overlap-tabs-${AppDate.dayShort(day)}-$startMinute',
  );

  /// 聚合块色标条中的单条任务色标。
  static Key weekOverlapTab(
    String taskId,
    DateTime day,
    int startMinute,
  ) => ValueKey<String>(
    'calendar-week-overlap-tab-$taskId-${AppDate.dayShort(day)}-$startMinute',
  );

  /// 浮窗中的一条任务入口。
  static Key weekOverlapPopoverItem(String taskId) =>
      ValueKey<String>('calendar-week-overlap-item-$taskId');

  /// 浮窗关闭动作。
  static const Key weekOverlapPopoverClose = ValueKey<String>(
    'calendar-week-overlap-popover-close',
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

  /// 顶部固定全天区。
  static const Key weekAllDayBand = ValueKey<String>(
    'calendar-week-all-day-band',
  );

  /// 顶部全天区中的一条连续整日横条；键取该条的首个日期。
  static Key weekAllDayBar(String taskId, DateTime firstDay) =>
      ValueKey<String>(
        'calendar-week-all-day-$taskId-${AppDate.dayShort(firstDay)}',
      );

  /// 顶部全天区的日期点击区（与下方时间轴日期列分开，避免重复 Key）。
  static Key weekAllDayColumn(DateTime day) =>
      ValueKey<String>('calendar-week-all-day-column-${AppDate.dayShort(day)}');

  /// 顶部全天区某日被两行上限隐藏的任务数提示。
  static Key weekAllDayHiddenCount(DateTime day) =>
      ValueKey<String>('calendar-week-all-day-hidden-${AppDate.dayShort(day)}');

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
    return colors.tagTint(task.tagColorHex);
  }

  /// 冲突聚合块窄色标的可辨认颜色：优先使用标签原始 HEX；缺失时用弱化
  /// 主文字色，不猜测标签名称，也不新增后端字段。
  static Color accent(BuildContext context, CalendarTask task) {
    final AppColors colors = AppTheme.colors(context);
    final String? hex = task.tagColorHex;
    if (hex != null && RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(hex)) {
      final int? value = int.tryParse(hex.substring(1), radix: 16);
      if (value != null) return Color(0xFF000000 | value);
    }
    return colors.inkMuted.withValues(alpha: 0.72);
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
