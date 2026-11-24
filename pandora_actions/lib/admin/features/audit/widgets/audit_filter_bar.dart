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
  const AuditFilterBar({super.key, required this.controller});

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

  /// 极窄工作区下筛选字段的横向滚动位置；宽屏不使用该控制器。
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
        return PaperTextField(
          key: AuditFilterBar.keywordKey,
          controller: _keyword,
          label: AuditTexts.actorLabel,
          hintText: AuditTexts.actorHint,
          textInputAction: TextInputAction.search,
          onChanged: _controller.setKeyword,
          onFieldSubmitted: (_) {
            unawaited(_controller.applyFilters());
          },
        );
      case 3:
        return PaperDropdownField<String>(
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
        return PaperDropdownField<String>(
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
        return PaperDropdownField<String>(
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
        return PaperDropdownField<int>(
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
    return PaperCard(
      outerBorder: true,
      color: AppTheme.colors(context).isAdminLight
          ? const Color(0xFFE8F3FF)
          : null,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              final double width = constraints.maxWidth;
              final TextScaler scaler = MediaQuery.textScalerOf(context);
              final double textScale =
                  (scaler.scale(AppDims.denseSize) / AppDims.denseSize).clamp(
                    1.0,
                    2.0,
                  );
              const double gap = AppSpace.md;
              const double epsilon = 0.5;
              // 参考图的七字段同一行：日期约 170、姓名 200、动作 160、
              // 目标 150、结果 110、条数 96，间距约 16。这里以生产字体下
              // 各字段真正放得下内容的最小宽度为下限，再把多余宽度按权重
              // 分给更需要横向空间的文本/下拉字段。条数 96 是「每页条数」
              // 标签 + 下拉箭头在 1366 宽的真实浏览器里不再被截断的下限。
              final List<double> minWidths = <double>[
                170,
                170,
                170,
                130,
                120,
                95,
                96,
              ].map((double base) => base * textScale).toList(growable: false);
              const List<double> weights = <double>[
                0.3,
                0.3,
                1.3,
                0.9,
                0.85,
                0.65,
                0.35,
              ];
              final double totalMin = minWidths.fold(
                0,
                (double sum, double value) => sum + value,
              );
              final double availableForFields = width - gap * 6;
              if (availableForFields + epsilon >= totalMin) {
                final double extra = availableForFields - totalMin;
                final double totalWeight = weights.fold(
                  0,
                  (double sum, double value) => sum + value,
                );
                final List<double> widths = <double>[
                  for (int index = 0; index < minWidths.length; index++)
                    minWidths[index] + extra * weights[index] / totalWeight,
                ];
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    for (
                      int index = 0;
                      index < widths.length;
                      index++
                    ) ...<Widget>[
                      if (index > 0) const SizedBox(width: gap),
                      SizedBox(width: widths[index], child: _buildField(index)),
                    ],
                  ],
                );
              }

              // 放不下同一行时按“日期字段仍能完整显示”的最多列数换行；
              // 连一列的最小日期宽度都不够时，才启用可发现的横向滚动。
              final double minDateWidth = minWidths.first;
              final bool needsScroll = width + epsilon < minDateWidth;
              final double layoutWidth = needsScroll ? minDateWidth : width;
              int columns = minWidths.length;
              while (columns > 1 &&
                  (layoutWidth - gap * (columns - 1)) / columns + epsilon <
                      minDateWidth) {
                columns -= 1;
              }
              final double fieldWidth =
                  (layoutWidth - gap * (columns - 1)) / columns;
              final Widget fields = SizedBox(
                width: layoutWidth,
                child: Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: <Widget>[
                    for (int index = 0; index < minWidths.length; index++)
                      SizedBox(width: fieldWidth, child: _buildField(index)),
                  ],
                ),
              );
              if (!needsScroll) return fields;
              // 可见的横向滚动条提示还有未显示的日期/图标，鼠标、触控板与
              // 键盘均可横向移动到完整字段。
              return Scrollbar(
                controller: _fieldsScroll,
                thumbVisibility: true,
                scrollbarOrientation: ScrollbarOrientation.bottom,
                // 主题把全局滚动条厚度设为 0；筛选区单独需要可见提示。
                thickness: 4,
                radius: const Radius.circular(2),
                child: SingleChildScrollView(
                  controller: _fieldsScroll,
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.only(bottom: AppSpace.sm),
                  child: fields,
                ),
              );
            },
          ),
          const SizedBox(height: AppSpace.xxs),
          Wrap(
            spacing: AppSpace.sm,
            runSpacing: AppSpace.xs,
            alignment: WrapAlignment.end,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              PaperButton(
                key: AuditFilterBar.resetKey,
                height: 36,
                label: AuditTexts.resetLabel,
                variant: PaperButtonVariant.secondary,
                onPressed: () {
                  unawaited(_controller.resetFilters());
                },
                semanticHint: '恢复最近七个业务日的筛选条件',
              ),
              PaperButton(
                key: AuditFilterBar.applyKey,
                height: 36,
                label: AuditTexts.applyLabel,
                icon: PaperGlyph.filter,
                variant: PaperButtonVariant.primary,
                onPressed: () {
                  unawaited(_controller.applyFilters());
                },
                semanticHint: '按当前筛选条件读取系统日志',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 系统日志筛选区专用的紧凑日期字段。
///
/// 参考布局把两个日期字段压到约 170 宽；通用 [PaperOptionalDateField] 的
/// 默认内边距和 48 宽图标按钮会把完整日期挤出输入区。本控件保留同样的
/// 只读日期选择、清除与日历动作，但使用 28 宽的紧凑动作和更小的内边距。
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
      child: TextFormField(
        controller: _controller,
        readOnly: true,
        showCursor: false,
        enableInteractiveSelection: false,
        keyboardType: TextInputType.none,
        style: text.body,
        cursorColor: colors.ink,
        onTap: () => unawaited(_openPicker()),
        decoration: InputDecoration(
          labelText: widget.label,
          hintText: widget.placeholder,
          errorText: widget.errorText,
          errorMaxLines: 3,
          isDense: true,
          contentPadding: const EdgeInsets.fromLTRB(
            AppSpace.sm,
            AppSpace.md,
            AppSpace.xxs,
            AppSpace.md,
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
        fixedSize: const Size(28, 36),
        minimumSize: const Size(28, 36),
        padding: EdgeInsets.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        visualDensity: VisualDensity.compact,
      ),
      iconSize: 16,
      icon: PaperIcon(glyph, size: 16, color: colors.inkMuted),
    );
  }
}
