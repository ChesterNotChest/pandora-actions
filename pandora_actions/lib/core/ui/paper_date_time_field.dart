import 'dart:async';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'paper_button.dart';
import 'paper_icon.dart';
import 'paper_icon_button.dart';

/// 紧凑日期时间选择器的滚轮视口高度（逻辑像素）。
///
/// 只保留当前行和上下邻项的露出部分；不得随系统字号或页面高度放大。
const double kPaperDateTimeWheelHeight = 50;

/// 滚轮单行高度。当前行完整可见，上下各露出约 10 逻辑像素的邻项。
const double _kWheelRowHeight = 30;

/// 滚轮上下邻项的渐隐带高度；只作用于边缘邻项，不遮挡当前行。
const double _kWheelFadeHeight = 10;

/// 年份直选网格与六周月份日历保持同一内容高度。
const double _kCalendarBodyHeight = 280;

/// 只读日期时间值格式：`YYYY.MM.DD 周X HH:mm`。
///
/// 新建任务入口与任务详情时间区共用同一格式，定义收敛在 [AppDate.dateTime]。
String paperDateTimeText(DateTime value) => AppDate.dateTime(value);

/// 把选中的日历日与 24 小时制小时、分钟组合回 [current]。
///
/// - 只写回年月日与时分，秒/毫秒/微秒归零；
/// - 保留 [current] 的 UTC 标记，业务墙钟不会被设备本地时区重新解释；
/// - 小时超出 `00–23` 或分钟超出 `00–59` 是调用错误，直接抛出而不是静默裁剪。
DateTime applySelectedDateTime(
  DateTime current,
  DateTime selectedDate,
  int hour,
  int minute,
) {
  if (hour < 0 || hour > 23) {
    throw ArgumentError.value(hour, 'hour', '小时须在 0..23');
  }
  if (minute < 0 || minute > 59) {
    throw ArgumentError.value(minute, 'minute', '分钟须在 0..59');
  }
  if (current.isUtc) {
    return DateTime.utc(
      selectedDate.year,
      selectedDate.month,
      selectedDate.day,
      hour,
      minute,
    );
  }
  return DateTime(
    selectedDate.year,
    selectedDate.month,
    selectedDate.day,
    hour,
    minute,
  );
}

/// 打开一个日历与小时/分钟滚轮共用的中文日期时间弹窗。
///
/// 日期、小时与分钟在弹窗内先组成临时选择；只有点「确定」才返回组合后的
/// 完整值。取消、点遮罩或系统返回都返回 `null`，不会产生只改日期或只改
/// 时分的半次提交。小时固定为 24 小时制，分钟粒度为 1 分钟。
Future<DateTime?> showPaperDateTimePicker({
  required BuildContext context,
  required DateTime initialDateTime,
  String helpText = '日期与时间',
  DateTime? firstDate,
  DateTime? lastDate,
  DateTime? minimumDateTime,
}) {
  final minimum = minimumDateTime == null
      ? null
      : minimumDateTime
            .add(const Duration(minutes: 1))
            .subtract(
              Duration(
                seconds: minimumDateTime.second,
                milliseconds: minimumDateTime.millisecond,
                microseconds: minimumDateTime.microsecond,
              ),
            );
  final lower =
      minimumDateTime != null &&
          minimumDateTime.second == 0 &&
          minimumDateTime.millisecond == 0 &&
          minimumDateTime.microsecond == 0
      ? minimumDateTime
      : minimum;
  if (lower != null && initialDateTime.isBefore(lower)) {
    initialDateTime = lower;
  }
  final DateTime date = _dateOnly(initialDateTime);
  DateTime first = _dateOnly(firstDate ?? DateTime.utc(2000));
  DateTime last = _dateOnly(lastDate ?? DateTime.utc(2100, 12, 31));
  // 既有数据超出调用方默认范围时，至少先让原值可选，避免选择器无法打开。
  if (date.isBefore(first)) first = date;
  if (date.isAfter(last)) last = date;
  if (lower != null && first.isBefore(_dateOnly(lower))) {
    first = _dateOnly(lower);
  }

  return showDialog<DateTime>(
    context: context,
    builder: (BuildContext context) {
      return _PaperDateTimePickerDialog(
        initialDateTime: initialDateTime,
        firstDate: first,
        lastDate: last,
        helpText: helpText,
        minimumDateTime: lower,
      );
    },
  );
}

/// 只读日期时间字段：显示完整业务墙钟，点按后打开同一个日期+时分弹窗。
///
/// - 字段本身不可自由输入，也不接受文本键盘；
/// - 只有弹窗中「确定」才写回完整日期与时分；取消保持原值；
/// - [enabled] 为 `false` 时不响应点按，弹窗等待期间进入提交态也不会写回。
class PaperDateTimeField extends StatefulWidget {
  const PaperDateTimeField({
    super.key,
    required this.dateTime,
    required this.onChanged,
    this.label,
    this.helperText,
    this.errorText,
    this.enabled = true,
    this.firstDate,
    this.lastDate,
  });

  /// 当前业务墙钟；只读取年月日时分显示。
  final DateTime dateTime;

  /// 确认日期与时分后调用，UTC 标记跟随 [dateTime]，秒及以下归零。
  final ValueChanged<DateTime> onChanged;

  final String? label;
  final String? helperText;
  final String? errorText;
  final bool enabled;
  final DateTime? firstDate;
  final DateTime? lastDate;

  @override
  State<PaperDateTimeField> createState() => _PaperDateTimeFieldState();
}

class _PaperDateTimeFieldState extends State<PaperDateTimeField> {
  late final TextEditingController _controller = TextEditingController(
    text: paperDateTimeText(widget.dateTime),
  );

  @override
  void didUpdateWidget(PaperDateTimeField oldWidget) {
    super.didUpdateWidget(oldWidget);
    final String text = paperDateTimeText(widget.dateTime);
    if (_controller.text != text) _controller.text = text;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _openPicker() async {
    if (!widget.enabled) return;
    final DateTime? picked = await showPaperDateTimePicker(
      context: context,
      initialDateTime: widget.dateTime,
      helpText: widget.label ?? '日期与时间',
      firstDate: widget.firstDate,
      lastDate: widget.lastDate,
    );
    // 弹窗等待期间页面可能已销毁或进入提交中；此时不得再写回。
    if (!mounted || !widget.enabled || picked == null) return;
    if (_sameMinute(widget.dateTime, picked)) return;
    widget.onChanged(picked);
  }

  static bool _sameMinute(DateTime a, DateTime b) =>
      a.year == b.year &&
      a.month == b.month &&
      a.day == b.day &&
      a.hour == b.hour &&
      a.minute == b.minute;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);

    return Semantics(
      button: true,
      enabled: widget.enabled,
      child: TextFormField(
        controller: _controller,
        enabled: widget.enabled,
        readOnly: true,
        showCursor: false,
        enableInteractiveSelection: false,
        keyboardType: TextInputType.none,
        style: text.body,
        cursorColor: colors.ink,
        onTap: widget.enabled
            ? () {
                unawaited(_openPicker());
              }
            : null,
        decoration: InputDecoration(
          labelText: widget.label,
          helperText: widget.helperText,
          helperMaxLines: 3,
          errorText: widget.errorText,
          errorMaxLines: 3,
          suffixIcon: Padding(
            padding: const EdgeInsets.only(
              left: AppSpace.xs,
              right: AppSpace.sm,
            ),
            child: PaperIcon(
              PaperGlyph.calendar,
              color: widget.enabled
                  ? colors.inkMuted
                  : colors.inkMuted.withValues(alpha: 0.5),
            ),
          ),
          suffixIconConstraints: const BoxConstraints(
            minWidth: 0,
            minHeight: 0,
          ),
        ),
      ),
    );
  }
}

class _PaperDateTimePickerDialog extends StatefulWidget {
  const _PaperDateTimePickerDialog({
    required this.initialDateTime,
    required this.firstDate,
    required this.lastDate,
    required this.helpText,
    this.minimumDateTime,
  });

  final DateTime initialDateTime;
  final DateTime firstDate;
  final DateTime lastDate;
  final String helpText;
  final DateTime? minimumDateTime;

  @override
  State<_PaperDateTimePickerDialog> createState() =>
      _PaperDateTimePickerDialogState();
}

class _PaperDateTimePickerDialogState
    extends State<_PaperDateTimePickerDialog> {
  late DateTime _selectedDate;
  late DateTime _visibleMonth;
  late int _hour;
  late int _minute;
  bool _selectingYear = false;

  DateTime get _minMonth =>
      DateTime.utc(widget.firstDate.year, widget.firstDate.month);

  DateTime get _maxMonth =>
      DateTime.utc(widget.lastDate.year, widget.lastDate.month);

  @override
  void initState() {
    super.initState();
    _selectedDate = _dateOnly(widget.initialDateTime);
    _visibleMonth = DateTime.utc(_selectedDate.year, _selectedDate.month);
    _hour = widget.initialDateTime.hour;
    _minute = widget.initialDateTime.minute;
  }

  bool _canSelectDate(DateTime date) =>
      !date.isBefore(widget.firstDate) && !date.isAfter(widget.lastDate);

  bool get _canGoPreviousMonth => _visibleMonth.isAfter(_minMonth);

  bool get _canGoNextMonth => _visibleMonth.isBefore(_maxMonth);

  void _shiftMonth(int delta) {
    final DateTime target = DateTime.utc(
      _visibleMonth.year,
      _visibleMonth.month + delta,
    );
    if (target.isBefore(_minMonth) || target.isAfter(_maxMonth)) return;
    setState(() {
      _visibleMonth = target;
    });
  }

  void _toggleYearPicker() {
    setState(() {
      _selectingYear = !_selectingYear;
    });
  }

  /// 选年只改变正在浏览的月份；不选具体日期就不改变草稿值。
  void _selectYear(DateTime yearDate) {
    DateTime target = DateTime.utc(yearDate.year, _visibleMonth.month);
    if (target.isBefore(_minMonth)) target = _minMonth;
    if (target.isAfter(_maxMonth)) target = _maxMonth;
    setState(() {
      _visibleMonth = target;
      _selectingYear = false;
    });
  }

  void _selectDate(DateTime date) {
    if (!_canSelectDate(date)) return;
    setState(() {
      _selectedDate = date;
      _clampTime();
    });
  }

  void _selectHour(int hour) {
    if (hour < _minimumHour) return;
    if (hour == _hour) return;
    setState(() {
      _hour = hour;
      _clampTime();
    });
  }

  void _selectMinute(int minute) {
    if (minute < _minimumMinute) return;
    if (minute == _minute) return;
    setState(() {
      _minute = minute;
    });
  }

  bool get _isMinimumDay =>
      widget.minimumDateTime != null &&
      _selectedDate == _dateOnly(widget.minimumDateTime!);
  int get _minimumHour => _isMinimumDay ? widget.minimumDateTime!.hour : 0;
  int get _minimumMinute =>
      _isMinimumDay && _hour == widget.minimumDateTime!.hour
      ? widget.minimumDateTime!.minute
      : 0;
  void _clampTime() {
    if (_hour < _minimumHour) _hour = _minimumHour;
    if (_minute < _minimumMinute) _minute = _minimumMinute;
  }

  void _confirm() {
    Navigator.of(context).pop(
      applySelectedDateTime(
        widget.initialDateTime,
        _selectedDate,
        _hour,
        _minute,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final double maxHeight = MediaQuery.sizeOf(context).height - 48;

    return Dialog(
      key: const Key('paper-date-time-picker'),
      insetPadding: const EdgeInsets.symmetric(
        horizontal: AppSpace.md,
        vertical: AppSpace.lg,
      ),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: AppRadius.cardBorder),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 360, maxHeight: maxHeight),
        child: SizedBox(
          width: double.infinity,
          child: Semantics(
            scopesRoute: true,
            explicitChildNodes: true,
            namesRoute: true,
            label: widget.helpText,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpace.lg,
                      AppSpace.md,
                      AppSpace.lg,
                      AppSpace.xs,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        _buildHeader(context),
                        const SizedBox(height: AppSpace.sm),
                        Divider(height: AppStroke.hair, color: colors.hairline),
                        const SizedBox(height: AppSpace.sm),
                        _buildCalendar(context),
                        const SizedBox(height: AppSpace.xs),
                        Divider(height: AppStroke.hair, color: colors.hairline),
                        const SizedBox(height: AppSpace.sm),
                        _buildWheels(context),
                      ],
                    ),
                  ),
                ),
                Divider(height: AppStroke.hair, color: colors.hairline),
                _buildActions(context),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    final DateTime value = applySelectedDateTime(
      widget.initialDateTime,
      _selectedDate,
      _hour,
      _minute,
    );
    final TextStyle summaryStyle = text.section.copyWith(height: 1.1);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(widget.helpText, style: text.dense),
        const SizedBox(height: AppSpace.xxs),
        Row(
          children: <Widget>[
            Expanded(
              child: SizedBox(
                height: 34,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    _summaryDate(value),
                    key: const Key('paper-date-time-picker-summary-date'),
                    maxLines: 1,
                    style: summaryStyle,
                  ),
                ),
              ),
            ),
            const SizedBox(width: AppSpace.sm),
            Text(
              '${_two(_hour)}:${_two(_minute)}',
              key: const Key('paper-date-time-picker-summary-time'),
              maxLines: 1,
              style: summaryStyle.copyWith(color: colors.ink),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildCalendar(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    final DateTime firstOfMonth = DateTime.utc(
      _visibleMonth.year,
      _visibleMonth.month,
    );
    final int dayCount = DateTime.utc(
      _visibleMonth.year,
      _visibleMonth.month + 1,
      0,
    ).day;
    final int leading = firstOfMonth.weekday - DateTime.monday;
    final int weekCount = ((leading + dayCount) / 7).ceil();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _buildCalendarHeader(context),
        if (_selectingYear)
          SizedBox(
            height: _kCalendarBodyHeight,
            child: YearPicker(
              key: const Key('paper-date-time-picker-year-picker'),
              firstDate: DateTime.utc(widget.firstDate.year),
              lastDate: DateTime.utc(widget.lastDate.year, 12, 31),
              selectedDate: DateTime.utc(
                _visibleMonth.year,
                _visibleMonth.month,
              ),
              onChanged: _selectYear,
            ),
          )
        else ...<Widget>[
          SizedBox(
            height: 28,
            child: Row(
              children: <Widget>[
                for (final String weekday in const <String>[
                  '一',
                  '二',
                  '三',
                  '四',
                  '五',
                  '六',
                  '日',
                ])
                  Expanded(
                    child: Center(
                      child: Text(
                        weekday,
                        style: text.dense.copyWith(
                          color: colors.inkMuted,
                          height: 1.0,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          for (int week = 0; week < weekCount; week++)
            SizedBox(
              height: 42,
              child: Row(
                children: <Widget>[
                  for (int weekday = 0; weekday < 7; weekday++)
                    Expanded(
                      child: _buildDayCell(
                        context,
                        week * 7 + weekday - leading + 1,
                      ),
                    ),
                ],
              ),
            ),
        ],
      ],
    );
  }

  Widget _buildCalendarHeader(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    final String monthLabel = '${_visibleMonth.year}年${_visibleMonth.month}月';

    return Row(
      children: <Widget>[
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: Semantics(
              button: true,
              label: _selectingYear ? '返回月份' : '$monthLabel，选择年份',
              child: InkWell(
                key: const Key('paper-date-time-picker-year-toggle'),
                onTap: _toggleYearPicker,
                borderRadius: AppRadius.fieldBorder,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpace.xxs,
                    vertical: AppSpace.xxs,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        monthLabel,
                        key: const Key('paper-date-time-picker-month'),
                        style: text.nav,
                      ),
                      const SizedBox(width: AppSpace.xxs),
                      PaperIcon(
                        _selectingYear
                            ? PaperGlyph.chevronLeft
                            : PaperGlyph.chevronDown,
                        size: 18,
                        color: colors.inkMuted,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        if (!_selectingYear) ...<Widget>[
          PaperIconButton(
            key: const Key('paper-date-time-picker-previous-month'),
            glyph: PaperGlyph.chevronLeft,
            semanticLabel: '上个月',
            label: '上月',
            tooltip: '上个月',
            hitSize: 40,
            enabled: _canGoPreviousMonth,
            onPressed: _canGoPreviousMonth ? () => _shiftMonth(-1) : null,
          ),
          PaperIconButton(
            key: const Key('paper-date-time-picker-next-month'),
            glyph: PaperGlyph.chevronRight,
            semanticLabel: '下个月',
            label: '下月',
            tooltip: '下个月',
            hitSize: 40,
            enabled: _canGoNextMonth,
            onPressed: _canGoNextMonth ? () => _shiftMonth(1) : null,
          ),
        ],
      ],
    );
  }

  Widget _buildDayCell(BuildContext context, int day) {
    if (day < 1) return const SizedBox.shrink();
    final int dayCount = DateTime.utc(
      _visibleMonth.year,
      _visibleMonth.month + 1,
      0,
    ).day;
    if (day > dayCount) return const SizedBox.shrink();

    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    final DateTime date = DateTime.utc(
      _visibleMonth.year,
      _visibleMonth.month,
      day,
    );
    final bool enabled = _canSelectDate(date);
    final bool selected =
        date.year == _selectedDate.year &&
        date.month == _selectedDate.month &&
        date.day == _selectedDate.day;

    return Semantics(
      container: true,
      button: true,
      enabled: enabled,
      selected: selected,
      label: AppDate.day(date),
      excludeSemantics: true,
      child: InkResponse(
        key: Key(_dayKey(date)),
        onTap: enabled ? () => _selectDate(date) : null,
        containedInkWell: true,
        highlightShape: BoxShape.circle,
        radius: 20,
        child: Center(
          child: Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: selected
                ? BoxDecoration(color: colors.ink, shape: BoxShape.circle)
                : null,
            child: Text(
              '$day',
              maxLines: 1,
              style: text.body.copyWith(
                height: 1.0,
                color: selected
                    ? colors.surface
                    : enabled
                    ? colors.ink
                    : colors.inkMuted.withValues(alpha: 0.45),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildWheels(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    final TextStyle colonStyle = text.section.copyWith(
      height: 1.0,
      color: colors.inkMuted,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Center(child: Text('小时', style: text.dense)),
            ),
            const SizedBox(width: 28),
            Expanded(
              child: Center(child: Text('分钟', style: text.dense)),
            ),
          ],
        ),
        const SizedBox(height: AppSpace.xxs),
        SizedBox(
          height: kPaperDateTimeWheelHeight,
          child: Stack(
            alignment: Alignment.center,
            children: <Widget>[
              Positioned(
                left: 0,
                right: 0,
                child: IgnorePointer(
                  child: Container(
                    height: _kWheelRowHeight,
                    decoration: BoxDecoration(
                      color: colors.butter.withValues(alpha: 0.55),
                      borderRadius: AppRadius.fieldBorder,
                    ),
                  ),
                ),
              ),
              Row(
                children: <Widget>[
                  Expanded(
                    child: _CompactWheel(
                      viewportKey: const Key('paper-date-time-picker-hour'),
                      label: '小时',
                      value: _hour,
                      max: 23,
                      min: _minimumHour,
                      onChanged: _selectHour,
                    ),
                  ),
                  SizedBox(
                    width: 28,
                    child: Center(child: Text(':', style: colonStyle)),
                  ),
                  Expanded(
                    child: _CompactWheel(
                      viewportKey: const Key('paper-date-time-picker-minute'),
                      label: '分钟',
                      value: _minute,
                      max: 59,
                      min: _minimumMinute,
                      onChanged: _selectMinute,
                    ),
                  ),
                ],
              ),
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                height: _kWheelFadeHeight,
                child: IgnorePointer(
                  child: DecoratedBox(
                    key: const Key('paper-date-time-picker-wheel-fade-top'),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: <Color>[
                          colors.surface,
                          colors.surface.withValues(alpha: 0),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: _kWheelFadeHeight,
                child: IgnorePointer(
                  child: DecoratedBox(
                    key: const Key('paper-date-time-picker-wheel-fade-bottom'),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.bottomCenter,
                        end: Alignment.topCenter,
                        colors: <Color>[
                          colors.surface,
                          colors.surface.withValues(alpha: 0),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildActions(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.md,
        AppSpace.sm,
        AppSpace.md,
        AppSpace.md,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: <Widget>[
          Flexible(
            child: PaperButton(
              key: const Key('paper-date-time-picker-cancel'),
              label: '取消',
              variant: PaperButtonVariant.secondary,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),
          const SizedBox(width: AppSpace.xs),
          Flexible(
            child: PaperButton(
              key: const Key('paper-date-time-picker-confirm'),
              label: '确定',
              onPressed: _confirm,
            ),
          ),
        ],
      ),
    );
  }

  static String _summaryDate(DateTime value) =>
      '${value.month}月${value.day}日${AppDate.weekdayLabel(value.weekday)}';

  static String _dayKey(DateTime date) =>
      'paper-date-time-picker-day-'
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}

class _CompactWheel extends StatefulWidget {
  const _CompactWheel({
    required this.viewportKey,
    required this.label,
    required this.value,
    required this.max,
    this.min = 0,
    required this.onChanged,
  });

  final Key viewportKey;
  final String label;
  final int value;
  final int max;
  final int min;
  final ValueChanged<int> onChanged;

  @override
  State<_CompactWheel> createState() => _CompactWheelState();
}

class _CompactWheelState extends State<_CompactWheel> {
  late final PageController _controller = PageController(
    initialPage: widget.value,
    viewportFraction: 0.6,
  );

  @override
  void didUpdateWidget(_CompactWheel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted &&
            _controller.hasClients &&
            (_controller.page! - widget.value).abs() > 0.01) {
          _controller.jumpToPage(widget.value);
        }
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onPageChanged(int index) {
    if (index < widget.min) return;
    if (index == widget.value) return;
    widget.onChanged(index);
  }

  void _step(int delta) {
    final int target = (widget.value + delta).clamp(widget.min, widget.max);
    if (target == widget.value || !_controller.hasClients) return;
    unawaited(
      _controller.animateToPage(
        target,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOutCubic,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);

    return Semantics(
      container: true,
      label: widget.label,
      value: _two(widget.value),
      hint: '上下滚动选择',
      increasedValue: widget.value < widget.max ? _two(widget.value + 1) : null,
      decreasedValue: widget.value > widget.min ? _two(widget.value - 1) : null,
      onIncrease: widget.value < widget.max ? () => _step(1) : null,
      onDecrease: widget.value > widget.min ? () => _step(-1) : null,
      excludeSemantics: true,
      child: SizedBox(
        key: widget.viewportKey,
        height: kPaperDateTimeWheelHeight,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (TapUpDetails details) {
            if (details.localPosition.dy <
                (kPaperDateTimeWheelHeight - _kWheelRowHeight) / 2) {
              _step(-1);
            } else if (details.localPosition.dy >
                kPaperDateTimeWheelHeight -
                    (kPaperDateTimeWheelHeight - _kWheelRowHeight) / 2) {
              _step(1);
            }
          },
          // 竖向 PageView 只呈现当前行与上下各约 10px 的邻项；它是带吸附的
          // 垂直滚动列表，不使用表盘或三维旋转。
          child: PageView.builder(
            controller: _controller,
            scrollDirection: Axis.vertical,
            physics: _MinimumPagePhysics(widget.min),
            onPageChanged: _onPageChanged,
            itemCount: widget.max + 1,
            itemBuilder: (BuildContext context, int index) {
              final bool selected = index == widget.value;
              final TextStyle style = (selected ? text.section : text.dense)
                  .copyWith(
                    height: 1.0,
                    color: index < widget.min
                        ? colors.inkMuted.withValues(alpha: 0.35)
                        : selected
                        ? colors.ink
                        : colors.inkMuted,
                  );
              // 上下邻项只有约 10px 进入视口：让它们的字形贴向中心，
              // 而不是把中心留在视口外只露出一点字底/字顶。
              final Alignment alignment = selected
                  ? Alignment.center
                  : index < widget.value
                  ? Alignment.bottomCenter
                  : Alignment.topCenter;
              return Align(
                alignment: alignment,
                child: ExcludeSemantics(
                  child: Text(_two(index), maxLines: 1, style: style),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _MinimumPagePhysics extends PageScrollPhysics {
  const _MinimumPagePhysics(this.minimumPage, {super.parent});
  final int minimumPage;

  @override
  _MinimumPagePhysics applyTo(ScrollPhysics? ancestor) =>
      _MinimumPagePhysics(minimumPage, parent: buildParent(ancestor));

  @override
  double applyBoundaryConditions(ScrollMetrics position, double value) {
    if (position is PageMetrics && position.page != null) {
      final lower =
          position.pixels +
          (minimumPage - position.page!) *
              position.viewportDimension *
              position.viewportFraction;
      if (value < lower && value < position.pixels) {
        return value - (position.pixels < lower ? position.pixels : lower);
      }
    }
    return super.applyBoundaryConditions(position, value);
  }
}

String _two(int value) => value.toString().padLeft(2, '0');

DateTime _dateOnly(DateTime value) =>
    DateTime.utc(value.year, value.month, value.day);
