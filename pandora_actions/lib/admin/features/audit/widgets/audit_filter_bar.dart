import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/ui/paper_ui.dart';
import '../audit_controller.dart';
import '../audit_models.dart';
import '../audit_texts.dart';

/// 系统日志筛选区：日期区间、操作者姓名、动作、目标类型、结果与页大小。
///
/// 按钮不复用自身的提交中状态，因为快速切换筛选必须随时可用；控制器用请求
/// 代际丢弃旧响应，页面不靠禁用输入来避免竞态。除页大小切换外，修改筛选都
/// 必须显式“应用筛选”，不变成选择即查。
class AuditFilterBar extends StatefulWidget {
  const AuditFilterBar({
    super.key,
    required this.controller,
    this.autoPageSize = false,
  });
  final bool autoPageSize;

  static const Key startDateKey = ValueKey<String>('audit-start-date');
  static const Key endDateKey = ValueKey<String>('audit-end-date');
  static const Key startDateClearKey = ValueKey<String>(
    'audit-start-date-clear',
  );
  static const Key startDateCalendarKey = ValueKey<String>(
    'audit-start-date-calendar',
  );
  static const Key endDateClearKey = ValueKey<String>('audit-end-date-clear');
  static const Key endDateCalendarKey = ValueKey<String>(
    'audit-end-date-calendar',
  );
  static const Key keywordKey = ValueKey<String>('audit-actor-keyword');
  static const Key actionKey = ValueKey<String>('audit-action-filter');
  static const Key targetTypeKey = ValueKey<String>('audit-target-type-filter');
  static const Key resultKey = ValueKey<String>('audit-result-filter');
  static const Key pageSizeKey = ValueKey<String>('audit-page-size');
  static const Key applyKey = ValueKey<String>('audit-apply');
  static const Key resetKey = ValueKey<String>('audit-reset');

  final AuditController controller;

  @override
  State<AuditFilterBar> createState() => _AuditFilterBarState();
}

class _AuditFilterBarState extends State<AuditFilterBar> {
  late final TextEditingController _keyword = TextEditingController(
    text: widget.controller.draftKeyword,
  );

  /// 单行筛选字段的横向滚动位置；宽屏完整展示，窄屏保持可访问。
  final ScrollController _fieldsScroll = ScrollController();

  AuditController get _controller => widget.controller;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_syncKeyword);
  }

  @override
  void didUpdateWidget(covariant AuditFilterBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_syncKeyword);
      widget.controller.addListener(_syncKeyword);
      _syncKeyword();
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_syncKeyword);
    _keyword.dispose();
    _fieldsScroll.dispose();
    super.dispose();
  }

  void _syncKeyword() {
    final String value = _controller.draftKeyword;
    if (_keyword.text == value) return;
    _keyword.value = TextEditingValue(
      text: value,
      selection: TextSelection.collapsed(offset: value.length),
    );
  }

  Widget _buildField(int index) {
    switch (index) {
      case 0:
        return _AuditDateField(
          key: AuditFilterBar.startDateKey,
          date: _controller.draftStart,
          label: AuditTexts.startDateLabel,
          placeholder: '未选择',
          firstDate: DateTime(2000),
          lastDate: _controller.today,
          onChanged: _controller.setStartDate,
          errorText: _controller.startDateError,
          clearKey: AuditFilterBar.startDateClearKey,
          calendarKey: AuditFilterBar.startDateCalendarKey,
        );
      case 1:
        return _AuditDateField(
          key: AuditFilterBar.endDateKey,
          date: _controller.draftEnd,
          label: AuditTexts.endDateLabel,
          placeholder: '未选择',
          firstDate: DateTime(2000),
          lastDate: _controller.today,
          onChanged: _controller.setEndDate,
          errorText: _controller.endDateError,
          clearKey: AuditFilterBar.endDateClearKey,
          calendarKey: AuditFilterBar.endDateCalendarKey,
        );
      case 2:
        return TextField(
          key: AuditFilterBar.keywordKey,
          controller: _keyword,
          style: AppTheme.text(context).dense.copyWith(fontSize: 13),
          decoration: const InputDecoration(hintText: AuditTexts.actorLabel),
          textInputAction: TextInputAction.search,
          onChanged: _controller.setKeyword,
          onSubmitted: (_) {
            unawaited(_controller.applyFilters());
          },
        );
      case 3:
        return _AuditDropdown<String>(
          key: AuditFilterBar.actionKey,
          label: AuditTexts.actionLabel,
          value: _controller.draftAction?.code ?? '',
          items: <PaperDropdownItem<String>>[
            const PaperDropdownItem<String>(
              value: '',
              label: AuditTexts.allActions,
            ),
            for (final AuditAction action in AuditAction.values)
              PaperDropdownItem<String>(
                value: action.code,
                label: action.label,
              ),
          ],
          onChanged: (String? value) {
            _controller.setAction(
              value == null || value.isEmpty
                  ? null
                  : AuditAction.tryParse(value),
            );
          },
        );
      case 4:
        return _AuditDropdown<String>(
          key: AuditFilterBar.targetTypeKey,
          label: AuditTexts.targetTypeLabel,
          value: _controller.draftTargetType?.code ?? '',
          items: <PaperDropdownItem<String>>[
            const PaperDropdownItem<String>(
              value: '',
              label: AuditTexts.allTargets,
            ),
            for (final AuditTargetType type in AuditTargetType.values)
              PaperDropdownItem<String>(value: type.code, label: type.label),
          ],
          onChanged: (String? value) {
            _controller.setTargetType(
              value == null || value.isEmpty
                  ? null
                  : AuditTargetType.tryParse(value),
            );
          },
        );
      case 5:
        return _AuditDropdown<String>(
          key: AuditFilterBar.resultKey,
          label: AuditTexts.resultFilterLabel,
          value: _controller.draftResult.name,
          items: <PaperDropdownItem<String>>[
            for (final AuditResultFilter result in AuditResultFilter.values)
              PaperDropdownItem<String>(
                value: result.name,
                label: result.label,
              ),
          ],
          onChanged: (String? value) {
            _controller.setResult(AuditResultFilter.tryParse(value));
          },
        );
      case 6:
        if (widget.autoPageSize) {
          return Tooltip(
            key: AuditFilterBar.pageSizeKey,
            message: '每页条数自动适配窗口高度',
            child: Center(
              child: Text(
                '${_controller.pageSize}条/页',
                style: AppTheme.text(context).dense.copyWith(fontSize: 12),
              ),
            ),
          );
        }
        return _AuditDropdown<int>(
          key: AuditFilterBar.pageSizeKey,
          label: AuditTexts.pageSizeLabel,
          value: _controller.pageSize,
          items: <PaperDropdownItem<int>>[
            for (final int size in AuditController.pageSizeOptions)
              PaperDropdownItem<int>(value: size, label: '$size'),
          ],
          onChanged: (int? value) {
            if (value == null) return;
            unawaited(_controller.setPageSize(value));
          },
        );
      default:
        throw StateError('未知系统日志筛选字段：$index');
    }
  }

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0);
    final decoration = Theme.of(context).inputDecorationTheme.copyWith(
      isDense: true,
      filled: true,
      fillColor: Theme.of(context).colorScheme.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
    );
    return PaperCard(
      outerBorder: true,
      color: AppTheme.colors(context).isAdminLight
          ? const Color(0xFFE8F3FF)
          : null,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Theme(
        data: Theme.of(context).copyWith(inputDecorationTheme: decoration),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final base = <double>[140, 140, 128, 128, 104, 72, 64, 56, 64];
            final minimum =
                base.fold<double>(0, (sum, value) => sum + value * scale) +
                8 * 8;
            final width = constraints.maxWidth < minimum
                ? minimum
                : constraints.maxWidth;
            final extra = (width - minimum) / 7;
            final row = SizedBox(
              width: width,
              child: Row(
                children: [
                  for (int i = 0; i < 9; i++) ...[
                    if (i > 0) const SizedBox(width: 8),
                    SizedBox(
                      width: base[i] * scale + (i < 7 ? extra : 0),
                      height: 32 * scale,
                      child: i < 7
                          ? _buildField(i)
                          : OutlinedButton(
                              key: i == 7
                                  ? AuditFilterBar.resetKey
                                  : AuditFilterBar.applyKey,
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                ),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                backgroundColor: Theme.of(context)
                                    .colorScheme
                                    .surface,
                                textStyle: AppTheme.text(context).dense
                                    .copyWith(fontSize: 13),
                              ),
                              onPressed: () => unawaited(
                                i == 7
                                    ? _controller.resetFilters()
                                    : _controller.applyFilters(),
                              ),
                              child: Text(
                                i == 7
                                    ? AuditTexts.resetLabel
                                    : AuditTexts.applyLabel,
                              ),
                            ),
                    ),
                  ],
                ],
              ),
            );
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Scrollbar(
                  controller: _fieldsScroll,
                  thumbVisibility: width > constraints.maxWidth,
                  scrollbarOrientation: ScrollbarOrientation.bottom,
                  thickness: 4,
                  child: SingleChildScrollView(
                    controller: _fieldsScroll,
                    scrollDirection: Axis.horizontal,
                    child: row,
                  ),
                ),
                for (final error in [
                  _controller.startDateError,
                  _controller.endDateError,
                ])
                  if (error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        error,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _AuditDropdown<T> extends StatelessWidget {
  const _AuditDropdown({
    super.key,
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
  });
  final String label;
  final T? value;
  final List<PaperDropdownItem<T>> items;
  final ValueChanged<T?> onChanged;
  @override
  Widget build(BuildContext context) => Tooltip(
    message: label,
    child: Semantics(
      label: label,
      child: DropdownButtonFormField<T>(
        key: ValueKey(value),
        initialValue: value,
        isDense: true,
        isExpanded: true,
        iconSize: 16,
        style: AppTheme.text(context).dense.copyWith(fontSize: 13),
        decoration: InputDecoration(hintText: label),
        items: [
          for (final item in items)
            DropdownMenuItem(
              value: item.value,
              enabled: item.enabled,
              child: Text(
                item.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.text(context).dense.copyWith(fontSize: 13),
              ),
            ),
        ],
        onChanged: onChanged,
      ),
    ),
  );
}

/// 系统日志筛选区专用的紧凑日期字段。
///
/// 参考布局把两个日期字段压到约 140 宽；通用 [PaperOptionalDateField] 的
/// 默认内边距和 48 宽图标按钮会把完整日期挤出输入区。本控件保留同样的
/// 只读日期选择、清除与日历动作，但使用 22 宽的紧凑动作和更小的内边距。
class _AuditDateField extends StatefulWidget {
  const _AuditDateField({
    super.key,
    required this.date,
    required this.label,
    required this.placeholder,
    required this.firstDate,
    required this.lastDate,
    required this.onChanged,
    required this.clearKey,
    required this.calendarKey,
    this.errorText,
  });

  final DateTime? date;
  final String label;
  final String placeholder;
  final DateTime firstDate;
  final DateTime lastDate;
  final ValueChanged<DateTime?> onChanged;
  final String? errorText;
  final Key clearKey;
  final Key calendarKey;

  @override
  State<_AuditDateField> createState() => _AuditDateFieldState();
}

class _AuditDateFieldState extends State<_AuditDateField> {
  late final TextEditingController _controller = TextEditingController(
    text: _text(widget.date),
  );

  static String _text(DateTime? date) =>
      date == null ? '' : AppDate.dayShort(date);

  @override
  void didUpdateWidget(covariant _AuditDateField oldWidget) {
    super.didUpdateWidget(oldWidget);
    final String text = _text(widget.date);
    if (_controller.text != text) _controller.text = text;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _openPicker() async {
    DateTime initial = widget.date ?? widget.lastDate;
    DateTime firstDate = widget.firstDate;
    DateTime lastDate = widget.lastDate;
    if (initial.isBefore(firstDate)) firstDate = initial;
    if (initial.isAfter(lastDate)) lastDate = initial;
    final DateTime? picked = await showPaperDatePicker(
      context: context,
      initialDate: initial,
      firstDate: firstDate,
      lastDate: lastDate,
      helpText: widget.label,
    );
    if (!mounted || picked == null) return;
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
    return Semantics(
      button: true,
      label: widget.label,
      child: TextFormField(
        controller: _controller,
        readOnly: true,
        showCursor: false,
        enableInteractiveSelection: false,
        keyboardType: TextInputType.none,
        style: text.dense.copyWith(fontSize: 13),
        cursorColor: colors.ink,
        onTap: () => unawaited(_openPicker()),
        decoration: InputDecoration(
          hintText: widget.label,
          errorMaxLines: 3,
          isDense: true,
          contentPadding: const EdgeInsets.fromLTRB(
            AppSpace.sm,
            6,
            AppSpace.xxs,
            6,
          ),
          suffixIconConstraints: const BoxConstraints(
            minWidth: 0,
            minHeight: 0,
          ),
          suffixIcon: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (hasValue)
                _CompactDateAction(
                  actionKey: widget.clearKey,
                  tooltip: '清除日期',
                  glyph: PaperGlyph.close,
                  onPressed: () => widget.onChanged(null),
                ),
              _CompactDateAction(
                actionKey: widget.calendarKey,
                tooltip: '选择日期',
                glyph: PaperGlyph.calendar,
                onPressed: () => unawaited(_openPicker()),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CompactDateAction extends StatelessWidget {
  const _CompactDateAction({
    required this.actionKey,
    required this.tooltip,
    required this.glyph,
    required this.onPressed,
  });

  final Key actionKey;
  final String tooltip;
  final PaperGlyph glyph;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    return IconButton(
      key: actionKey,
      tooltip: tooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        fixedSize: const Size(22, 24),
        minimumSize: const Size(22, 24),
        padding: EdgeInsets.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        visualDensity: VisualDensity.compact,
      ),
      iconSize: 16,
      icon: PaperIcon(glyph, size: 16, color: colors.inkMuted),
    );
  }
}
