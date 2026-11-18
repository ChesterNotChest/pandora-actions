import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/paper_ui.dart';
import 'calendar_metrics.dart';

/// 年月选择面板 —— 年份 + 月份 + **确认 / 取消**。
///
/// 契约（`frontend--field-calendar`）：
/// * 选择在**确认后**才生效；未确认而关闭面板（取消、点遮罩、返回）不改变显示月份；
/// * 面板只切换月份与年份，不是新增的年视图；
/// * 打开时预选当前显示的年月。
/// 结果通过 [show] 的返回值给出：`DateTime` = 已确认的年月，`null` = 未确认。
class CalendarMonthPickerDialog extends StatefulWidget {
  const CalendarMonthPickerDialog({
    super.key,
    required this.initialMonth,
    this.today,
  });

  /// 打开面板时的显示月份（预选值）。
  final DateTime initialMonth;

  /// 业务今天，仅用于面板上的「今天」提示；可为 null。
  final DateTime? today;

  /// 打开面板；返回已确认的年月，未确认关闭时返回 `null`。
  static Future<DateTime?> show(
    BuildContext context, {
    required DateTime initialMonth,
    DateTime? today,
  }) {
    return showDialog<DateTime>(
      context: context,
      builder: (BuildContext context) =>
          CalendarMonthPickerDialog(initialMonth: initialMonth, today: today),
    );
  }

  @override
  State<CalendarMonthPickerDialog> createState() =>
      _CalendarMonthPickerDialogState();
}

class _CalendarMonthPickerDialogState extends State<CalendarMonthPickerDialog> {
  late int _year = widget.initialMonth.year;
  late int _month = widget.initialMonth.month;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    final DateTime? today = widget.today;

    return AlertDialog(
      key: CalendarKeys.monthPicker,
      backgroundColor: colors.surface,
      shape: RoundedRectangleBorder(borderRadius: AppRadius.cardBorder),
      title: Text('选择年月', style: text.section),
      content: SizedBox(
        width: 320,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  PaperIconButton(
                    key: CalendarKeys.monthPickerPreviousYear,
                    glyph: PaperGlyph.chevronLeft,
                    semanticLabel: '上一年',
                    label: '上一年',
                    tooltip: '上一年',
                    onPressed: () => setState(() => _year -= 1),
                  ),
                  Expanded(
                    child: Center(
                      child: Text(
                        '$_year 年',
                        style: text.section,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  PaperIconButton(
                    key: CalendarKeys.monthPickerNextYear,
                    glyph: PaperGlyph.chevronRight,
                    semanticLabel: '下一年',
                    label: '下一年',
                    tooltip: '下一年',
                    onPressed: () => setState(() => _year += 1),
                  ),
                ],
              ),
              const SizedBox(height: AppSpace.sm),
              Wrap(
                spacing: AppSpace.xs,
                runSpacing: AppSpace.xs,
                alignment: WrapAlignment.center,
                children: <Widget>[
                  for (int month = 1; month <= 12; month++)
                    _MonthOption(
                      month: month,
                      selected: month == _month,
                      onTap: () => setState(() => _month = month),
                    ),
                ],
              ),
              if (today != null) ...<Widget>[
                const SizedBox(height: AppSpace.sm),
                Text(
                  '今天是 ${AppDate.day(today)}',
                  style: text.dense,
                  textAlign: TextAlign.center,
                ),
              ],
            ],
          ),
        ),
      ),
      actions: <Widget>[
        PaperButton(
          key: CalendarKeys.monthPickerCancel,
          label: '取消',
          variant: PaperButtonVariant.secondary,
          height: 40,
          onPressed: () => Navigator.of(context).pop(),
        ),
        PaperButton(
          key: CalendarKeys.monthPickerConfirm,
          label: '确认',
          height: 40,
          onPressed: () => Navigator.of(context).pop(DateTime(_year, _month)),
        ),
      ],
    );
  }
}

/// 一个月份选项：尺寸随文案与字号自适应（**不设固定宽高**，不会因字体/缩放裁切或溢出）。
///
/// 选中标记不靠颜色单独表意：`2` 像素主文字色轮廓 + 加粗文字 + 无障碍 `selected`，
/// 底色只是附加提示。
class _MonthOption extends StatelessWidget {
  const _MonthOption({
    required this.month,
    required this.selected,
    required this.onTap,
  });

  final int month;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);

    return Semantics(
      button: true,
      selected: selected,
      label: '$month 月',
      child: GestureDetector(
        key: CalendarKeys.monthPickerMonth(month),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          // 高度固定、**宽度不固定**：宽度只取「文案 + 内边距」（至少 60），
          // 由 Wrap 负责换行；文案随字号/字体变化时既不裁切也不溢出。
          height: 40,
          constraints: const BoxConstraints(minWidth: 60),
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxs),
          decoration: BoxDecoration(
            color: selected ? colors.butter : colors.paper,
            borderRadius: AppRadius.chipBorder,
            border: Border.all(
              color: selected ? colors.ink : colors.hairline,
              width: selected ? AppStroke.strong : AppStroke.hair,
            ),
          ),
          // `mainAxisSize.min` + `center`：内容在「至少 60 宽、40 高」的格子内居中，
          // 超出可用宽度时由 Wrap 换行，不产生 RenderFlex 溢出。
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Flexible(
                child: Text(
                  '$month 月',
                  style: text.nav.copyWith(
                    fontWeight: selected ? FontWeight.w700 : AppDims.navWeight,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
