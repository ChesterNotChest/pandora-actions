import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../theme/app_theme.dart';

/// 时间选择器统一使用官方中文 Material 本地化。
///
/// 与日期入口一致，只在选择器作用域内提供中文，不要求 App 根配置 locale。
const Locale paperTimePickerLocale = Locale('zh', 'CN');

/// 打开统一的中文 Material 时间选择器。
///
/// 使用 `dialOnly`：只出现表盘，不提供可自由输入的文本模式。强制 24 小时制
/// （`HH:mm`），不随设备 12/24 小时设置改变业务时分展示。
Future<TimeOfDay?> showPaperTimePicker({
  required BuildContext context,
  required TimeOfDay initialTime,
  String? helpText,
}) {
  return showTimePicker(
    context: context,
    initialTime: initialTime,
    initialEntryMode: TimePickerEntryMode.dialOnly,
    helpText: helpText,
    builder: (BuildContext context, Widget? child) {
      return Localizations(
        locale: paperTimePickerLocale,
        delegates: GlobalMaterialLocalizations.delegates,
        child: MediaQuery(
          data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
          child: child ?? const SizedBox.shrink(),
        ),
      );
    },
  );
}

/// 24 小时制 `HH:mm`，用于只读时分入口与选择结果展示。
String paperTimeText(DateTime time) =>
    '${time.hour.toString().padLeft(2, '0')}:'
    '${time.minute.toString().padLeft(2, '0')}';

/// 把 [selected] 的小时/分钟应用到 [current] 上，保留日期与时区标记。
///
/// 秒、毫秒、微秒统一归零：任务时刻只保存到分钟精度。
DateTime applySelectedTime(DateTime current, TimeOfDay selected) {
  if (current.isUtc) {
    return DateTime.utc(
      current.year,
      current.month,
      current.day,
      selected.hour,
      selected.minute,
    );
  }
  return DateTime(
    current.year,
    current.month,
    current.day,
    selected.hour,
    selected.minute,
  );
}

/// 只读时分字段：点击后打开中文 24 小时 Material 表盘选择器，不提供自由文本键盘。
///
/// - 只写回小时与分钟，日期、UTC 标记保留（见 [applySelectedTime]）；
/// - 只有确认选择才回调；取消、点遮罩或返回键都不改变原值；
/// - [enabled] 为 `false` 时字段与实际点击都不可用；选择器等待期间进入提交态，
///   返回时也不会再写回草稿。
class PaperTimeField extends StatefulWidget {
  const PaperTimeField({
    super.key,
    required this.time,
    required this.onChanged,
    this.label,
    this.helperText,
    this.errorText,
    this.enabled = true,
  });

  /// 当前时分值；只读取小时与分钟用于显示，非空。
  final DateTime time;

  /// 确认选择后调用。回传值保留 [time] 的日期与时区标记，秒及以下归零。
  final ValueChanged<DateTime> onChanged;

  /// 可访问名称；与 [PaperTextField] 的标签一致。
  final String? label;

  final String? helperText;

  /// 外部字段错误（业务校验或服务端字段错误）。
  final String? errorText;

  final bool enabled;

  @override
  State<PaperTimeField> createState() => _PaperTimeFieldState();
}

class _PaperTimeFieldState extends State<PaperTimeField> {
  late final TextEditingController _controller = TextEditingController(
    text: paperTimeText(widget.time),
  );

  @override
  void didUpdateWidget(PaperTimeField oldWidget) {
    super.didUpdateWidget(oldWidget);
    final String text = paperTimeText(widget.time);
    if (_controller.text != text) _controller.text = text;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _openPicker() async {
    if (!widget.enabled) return;
    final TimeOfDay? picked = await showPaperTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(widget.time),
      helpText: widget.label,
    );
    // 选择器等待期间页面可能已销毁或进入提交中；此时不得再写回。
    if (!mounted || !widget.enabled || picked == null) return;
    final DateTime selected = applySelectedTime(widget.time, picked);
    // 同一分钟不构成修改；不要因此清掉尚未解决的起止顺序错误。
    if (selected.hour == widget.time.hour &&
        selected.minute == widget.time.minute) {
      return;
    }
    widget.onChanged(selected);
  }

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
        ),
      ),
    );
  }
}
