import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../theme/app_theme.dart';
import 'paper_density.dart';
import 'paper_icon.dart';
import 'paper_icon_button.dart';

/// 日期选择器统一使用官方中文 Material 本地化。
///
/// 不依赖两端 App 根是否配置 `localizationsDelegates`，只在日期弹窗作用域内
/// 提供中文，避免让其它页面文案随根 locale 改变；也不手写翻译。
const Locale paperDatePickerLocale = Locale('zh', 'CN');

/// 打开统一的中文 Material 日期选择器。
///
/// 员工端与管理端都只调用本函数，页面不再各自配置 locale。
Future<DateTime?> showPaperDatePicker({
  required BuildContext context,
  required DateTime initialDate,
  required DateTime firstDate,
  required DateTime lastDate,
  String? helpText,
}) {
  // Material 只认识主机本地 DateTime；业务日期/墙钟只传入年月日组件，
  // 绝不把它当 UTC 瞬时参与比较。
  DateTime localDate(DateTime value) =>
      DateTime(value.year, value.month, value.day);
  return showDatePicker(
    context: context,
    initialDate: localDate(initialDate),
    firstDate: localDate(firstDate),
    lastDate: localDate(lastDate),
    initialEntryMode: DatePickerEntryMode.calendarOnly,
    helpText: helpText,
    builder: (BuildContext context, Widget? child) {
      return Localizations(
        locale: paperDatePickerLocale,
        delegates: GlobalMaterialLocalizations.delegates,
        child: child ?? const SizedBox.shrink(),
      );
    },
  );
}

/// 将 [selected] 的年月日应用到 [current] 上，保留 [current] 的时分秒。
///
/// 任务起止字段在界面上是**日粒度**，但既有记录可能带着业务时刻。日期选择器
/// 只改日历日，不应把未见过的时刻静默清零；UTC 值也保持 UTC。
DateTime applySelectedDate(DateTime current, DateTime selected) {
  if (current.isUtc) {
    return DateTime.utc(
      selected.year,
      selected.month,
      selected.day,
      current.hour,
      current.minute,
      current.second,
      current.millisecond,
      current.microsecond,
    );
  }
  return DateTime(
    selected.year,
    selected.month,
    selected.day,
    current.hour,
    current.minute,
    current.second,
    current.millisecond,
    current.microsecond,
  );
}

/// 可为空的日期字段：未填写时显示留空提示，点击后打开 Material 日期选择器。
///
/// 与 [PaperDateField] 的差别只有两点：值可以为 `null`（表示未登记），以及
/// [clearable] 为真时可显式清回未填写。用于生日这类「可留空、也可能不允许
/// 清除」的日期：清除语义由调用方按契约决定，控件不自行猜测。
///
/// - 只有确认选择才回调；取消、点遮罩或返回键都不改变原值；
/// - 选择后按日粒度回传，不带时分秒；
/// - [enabled] 为 `false` 时字段与实际点击都不可用（提交中）。
class PaperOptionalDateField extends StatefulWidget {
  const PaperOptionalDateField({
    super.key,
    required this.date,
    required this.onChanged,
    this.label,
    this.semanticLabel,
    this.dense,
    this.clearKey,
    this.calendarKey,
    this.textStyle,
    this.helperText,
    this.errorText,
    this.enabled = true,
    this.clearable = false,
    this.placeholder = '未填写',
    this.initialDate,
    this.firstDate,
    this.lastDate,
  });

  /// 当前日期；`null` 表示未填写。
  final DateTime? date;

  /// 确认选择后回传所选日期；清除时回传 `null`。
  final ValueChanged<DateTime?> onChanged;

  final String? label;
  final String? semanticLabel;
  final bool? dense;
  final Key? clearKey;
  final Key? calendarKey;
  final TextStyle? textStyle;
  final String? helperText;
  final String? errorText;
  final bool enabled;

  /// 是否提供「清除」动作。回调 `null` 表示清回未填写。
  final bool clearable;

  /// 未填写时显示的占位文字。
  final String placeholder;

  /// 未填写时日期选择器的初始定位日；默认 1990-01-01。
  final DateTime? initialDate;

  final DateTime? firstDate;
  final DateTime? lastDate;

  @override
  State<PaperOptionalDateField> createState() => _PaperOptionalDateFieldState();
}

class _PaperOptionalDateFieldState extends State<PaperOptionalDateField> {
  late final TextEditingController _controller = TextEditingController(
    text: _text(widget.date),
  );

  static String _text(DateTime? date) =>
      date == null ? '' : AppDate.dayShort(date);

  @override
  void didUpdateWidget(PaperOptionalDateField oldWidget) {
    super.didUpdateWidget(oldWidget);
    final String text = _text(widget.date);
    if (_controller.text != text) _controller.text = text;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  static DateTime _pickerDate(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  Future<void> _openPicker() async {
    if (!widget.enabled) return;
    final DateTime initial = _pickerDate(
      widget.date ?? widget.initialDate ?? DateTime(1990),
    );
    DateTime firstDate = _pickerDate(widget.firstDate ?? DateTime(1900));
    DateTime lastDate = _pickerDate(widget.lastDate ?? DateTime.now());
    if (initial.isBefore(firstDate)) firstDate = initial;
    if (initial.isAfter(lastDate)) lastDate = initial;

    final DateTime? picked = await showPaperDatePicker(
      context: context,
      initialDate: initial,
      firstDate: firstDate,
      lastDate: lastDate,
      helpText: widget.label,
    );
    if (!mounted || !widget.enabled || picked == null) return;
    final DateTime selected = DateTime(picked.year, picked.month, picked.day);
    final DateTime? current = widget.date;
    if (current != null &&
        current.year == selected.year &&
        current.month == selected.month &&
        current.day == selected.day) {
      return;
    }
    widget.onChanged(selected);
  }

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    final bool hasValue = widget.date != null;
    final bool dense =
        widget.dense ??
        PaperDensityScope.maybeOf(context)?.denseFields ??
        false;

    if (dense) {
      return Row(
        children: [
          Expanded(
            child: Semantics(
              label: widget.semanticLabel ?? widget.label,
              button: true,
              enabled: widget.enabled,
              child: TextFormField(
                controller: _controller,
                enabled: widget.enabled,
                readOnly: true,
                showCursor: false,
                enableInteractiveSelection: false,
                keyboardType: TextInputType.none,
                style: widget.textStyle ?? text.body,
                cursorColor: colors.ink,
                onTap: widget.enabled ? () => unawaited(_openPicker()) : null,
                decoration: InputDecoration(
                  labelText: widget.label,
                  hintText: widget.placeholder,
                  helperText: widget.helperText,
                  helperMaxLines: 3,
                  errorText: widget.errorText,
                  errorMaxLines: 3,
                  isDense: true,
                  constraints: const BoxConstraints(minHeight: 28),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                ),
              ),
            ),
          ),
          if (widget.clearable && hasValue)
            PaperIconButton(
              key:
                  widget.clearKey ??
                  const ValueKey<String>('paper-optional-date-clear'),
              glyph: PaperGlyph.close,
              semanticLabel: '清除日期',
              tooltip: '清除日期',
              size: 16,
              hitSize: 44,
              visualSize: 28,
              color: colors.inkMuted,
              enabled: widget.enabled,
              onPressed: () => widget.onChanged(null),
            ),
          PaperIconButton(
            key: widget.calendarKey,
            glyph: PaperGlyph.calendar,
            semanticLabel: '选择日期',
            tooltip: '选择日期',
            size: 16,
            hitSize: 44,
            visualSize: 28,
            color: colors.inkMuted,
            enabled: widget.enabled,
            onPressed: () => unawaited(_openPicker()),
          ),
        ],
      );
    }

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
          hintText: widget.placeholder,
          helperText: widget.helperText,
          helperMaxLines: 3,
          errorText: widget.errorText,
          errorMaxLines: 3,
          suffixIcon: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (widget.clearable && hasValue)
                PaperIconButton(
                  key: const ValueKey<String>('paper-optional-date-clear'),
                  glyph: PaperGlyph.close,
                  semanticLabel: '清除日期',
                  label: '清除',
                  tooltip: '清除日期',
                  size: 20,
                  hitSize: 40,
                  color: colors.inkMuted,
                  enabled: widget.enabled,
                  onPressed: () => widget.onChanged(null),
                ),
              Padding(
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
            ],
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

/// 只读日期字段：点击后打开 Material 日期选择器，不提供自由文本键盘。
///
/// - 显示与交互都保持**日粒度**，字段名里的「时间」不新增时分秒；
/// - 只有确认选择才回调；取消、点遮罩或返回键都不改变原值；
/// - 若传入值带有既有时刻，选择日期后保留该时刻（见 [applySelectedDate]）；
/// - [enabled] 为 `false` 时字段与实际点击都不可用（提交中用）。
class PaperDateField extends StatefulWidget {
  const PaperDateField({
    super.key,
    required this.date,
    required this.onChanged,
    this.label,
    this.semanticLabel,
    this.dense,
    this.helperText,
    this.errorText,
    this.enabled = true,
    this.firstDate,
    this.lastDate,
  });

  /// 当前日期值；空值显示为未填写。
  final DateTime? date;

  /// 确认选择后调用。回传值保留 [date] 的既有时刻。
  final ValueChanged<DateTime> onChanged;

  /// 可访问名称；与 [PaperTextField] 的标签一致。
  final String? label;
  final String? semanticLabel;
  final bool? dense;

  final String? helperText;

  /// 外部字段错误（业务校验或服务端字段错误）。
  final String? errorText;

  final bool enabled;

  /// 可选选择范围；默认与既有管理端任务日期选择器一致。
  final DateTime? firstDate;
  final DateTime? lastDate;

  @override
  State<PaperDateField> createState() => _PaperDateFieldState();
}

class _PaperDateFieldState extends State<PaperDateField> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.date == null ? '' : AppDate.day(widget.date!),
  );

  @override
  void didUpdateWidget(PaperDateField oldWidget) {
    super.didUpdateWidget(oldWidget);
    final String text = widget.date == null ? '' : AppDate.day(widget.date!);
    if (_controller.text != text) _controller.text = text;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _openPicker() async {
    if (!widget.enabled) return;
    // Material 日期选择器按主机本地日期比较；业务值只借它的年月日组件，
    // 返回后由 applySelectedDate 还原业务墙钟/日历日语义。
    final DateTime initial = _pickerDate(widget.date ?? DateTime.now());
    DateTime firstDate = _pickerDate(widget.firstDate ?? DateTime(2000));
    DateTime lastDate = _pickerDate(widget.lastDate ?? DateTime(2100));
    // 既有数据的日期若在默认浏览范围之外，仍应能显示并选择一个合法日期，
    // 而不是让 showDatePicker 在断言处失败。
    if (initial.isBefore(firstDate)) firstDate = initial;
    if (initial.isAfter(lastDate)) lastDate = initial;

    final DateTime? picked = await showPaperDatePicker(
      context: context,
      initialDate: initial,
      firstDate: firstDate,
      lastDate: lastDate,
      helpText: widget.label ?? widget.semanticLabel,
    );
    // 选择器等待期间页面可能已销毁或进入提交中；此时不得再写回。
    if (!mounted || !widget.enabled || picked == null) return;
    final DateTime selected = applySelectedDate(widget.date ?? initial, picked);
    // 确认同一天不构成修改；尤其不要因此清掉仍未解决的起止顺序错误。
    if (widget.date != null && AppDate.isSameDay(widget.date!, selected)) {
      return;
    }
    widget.onChanged(selected);
  }

  static DateTime _pickerDate(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    final bool dense =
        widget.dense ??
        PaperDensityScope.maybeOf(context)?.denseFields ??
        false;

    return Semantics(
      label: widget.semanticLabel ?? widget.label,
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
          isDense: dense,
          contentPadding: dense
              ? const EdgeInsets.symmetric(horizontal: 8, vertical: 2)
              : null,
          labelText: widget.label,
          hintText: widget.date == null ? '未填写' : null,
          helperText: widget.helperText,
          helperMaxLines: 3,
          // 明确错误文字：与 PaperTextField 的呈现一致。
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
