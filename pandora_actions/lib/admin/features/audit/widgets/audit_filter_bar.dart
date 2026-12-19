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
        return PaperOptionalDateField(
          key: AuditFilterBar.startDateKey,
          date: _controller.draftStart,
          label: AuditTexts.startDateLabel,
          placeholder: '未选择',
          dense: true,
          clearable: true,
          initialDate: _controller.today,
          textStyle: AppTheme.text(context).dense.copyWith(fontSize: 13),
          firstDate: DateTime(2000),
          lastDate: _controller.today,
          onChanged: _controller.setStartDate,
          errorText: _controller.startDateError,
          clearKey: AuditFilterBar.startDateClearKey,
          calendarKey: AuditFilterBar.startDateCalendarKey,
        );
      case 1:
        return PaperOptionalDateField(
          key: AuditFilterBar.endDateKey,
          date: _controller.draftEnd,
          label: AuditTexts.endDateLabel,
          placeholder: '未选择',
          dense: true,
          clearable: true,
          initialDate: _controller.today,
          textStyle: AppTheme.text(context).dense.copyWith(fontSize: 13),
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
          semanticLabel: AuditTexts.actorLabel,
          textInputAction: TextInputAction.search,
          onChanged: _controller.setKeyword,
          onFieldSubmitted: (_) {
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
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '每页',
                  style: AppTheme.text(context).dense
                      .copyWith(color: AppTheme.colors(context).inkMuted),
                ),
                Text(
                  '${_controller.pageSize}条/页',
                  style: AppTheme.text(context).dense.copyWith(fontSize: 12),
                ),
              ],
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
      border: AppTheme.colors(context).isAdminLight
          ? Theme.of(context).inputDecorationTheme.border
          : OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
    );
    return PaperCard(
      outerBorder: true,
      color: AppTheme.colors(context).isAdminLight
          ? Theme.of(context).colorScheme.surface
          : null,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Theme(
        data: Theme.of(context).copyWith(inputDecorationTheme: decoration),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final base = <double>[184, 184, 116, 120, 96, 72, 64, 56, 64];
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
                      child: i < 7
                          ? _buildField(i)
                          : PaperButton(
                              key: i == 7
                                  ? AuditFilterBar.resetKey
                                  : AuditFilterBar.applyKey,
                              label: i == 7
                                  ? AuditTexts.resetLabel
                                  : AuditTexts.applyLabel,
                              variant: i == 7
                                  ? PaperButtonVariant.secondary
                                  : PaperButtonVariant.primary,
                              onPressed: () => unawaited(
                                i == 7
                                    ? _controller.resetFilters()
                                    : _controller.applyFilters(),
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
    child: PaperDropdownField<T>(
      key: ValueKey(value),
      label: label,
      value: value,
      dense: true,
      iconSize: 16,
      textStyle: AppTheme.text(context).dense.copyWith(fontSize: 13),
      items: items,
      onChanged: onChanged,
    ),
  );
}
