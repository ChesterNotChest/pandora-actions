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

  @override
  Widget build(BuildContext context) {
    return PaperCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              const double gap = AppSpace.sm;
              final double width = constraints.maxWidth;
              // Reserve text space for the full date plus clear and calendar actions.
              const double minimumFieldWidth = 300;
              final int columns = width >= minimumFieldWidth * 7 + gap * 6
                  ? 7
                  : width >= minimumFieldWidth * 4 + gap * 3
                  ? 4
                  : width >= minimumFieldWidth * 2 + gap
                  ? 2
                  : 1;
              final double fieldWidth = (width - gap * (columns - 1)) / columns;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: <Widget>[
                  SizedBox(
                    width: fieldWidth,
                    child: PaperOptionalDateField(
                      key: AuditFilterBar.startDateKey,
                      date: _controller.draftStart,
                      label: AuditTexts.startDateLabel,
                      placeholder: '未选择',
                      clearable: true,
                      firstDate: DateTime(2000),
                      lastDate: _controller.today,
                      onChanged: _controller.setStartDate,
                      errorText: _controller.startDateError,
                    ),
                  ),
                  SizedBox(
                    width: fieldWidth,
                    child: PaperOptionalDateField(
                      key: AuditFilterBar.endDateKey,
                      date: _controller.draftEnd,
                      label: AuditTexts.endDateLabel,
                      placeholder: '未选择',
                      clearable: true,
                      firstDate: DateTime(2000),
                      lastDate: _controller.today,
                      onChanged: _controller.setEndDate,
                      errorText: _controller.endDateError,
                    ),
                  ),
                  SizedBox(
                    width: fieldWidth,
                    child: PaperTextField(
                      key: AuditFilterBar.keywordKey,
                      controller: _keyword,
                      label: AuditTexts.actorLabel,
                      hintText: AuditTexts.actorHint,
                      textInputAction: TextInputAction.search,
                      onChanged: _controller.setKeyword,
                      onFieldSubmitted: (_) {
                        unawaited(_controller.applyFilters());
                      },
                    ),
                  ),
                  SizedBox(
                    width: fieldWidth,
                    child: PaperDropdownField<String>(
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
                    ),
                  ),
                  SizedBox(
                    width: fieldWidth,
                    child: PaperDropdownField<String>(
                      key: AuditFilterBar.targetTypeKey,
                      label: AuditTexts.targetTypeLabel,
                      value: _controller.draftTargetType?.code ?? '',
                      items: <PaperDropdownItem<String>>[
                        const PaperDropdownItem<String>(
                          value: '',
                          label: AuditTexts.allTargets,
                        ),
                        for (final AuditTargetType type
                            in AuditTargetType.values)
                          PaperDropdownItem<String>(
                            value: type.code,
                            label: type.label,
                          ),
                      ],
                      onChanged: (String? value) {
                        _controller.setTargetType(
                          value == null || value.isEmpty
                              ? null
                              : AuditTargetType.tryParse(value),
                        );
                      },
                    ),
                  ),
                  SizedBox(
                    width: fieldWidth,
                    child: PaperDropdownField<String>(
                      key: AuditFilterBar.resultKey,
                      label: AuditTexts.resultFilterLabel,
                      value: _controller.draftResult.name,
                      items: <PaperDropdownItem<String>>[
                        for (final AuditResultFilter result
                            in AuditResultFilter.values)
                          PaperDropdownItem<String>(
                            value: result.name,
                            label: result.label,
                          ),
                      ],
                      onChanged: (String? value) {
                        _controller.setResult(
                          AuditResultFilter.tryParse(value),
                        );
                      },
                    ),
                  ),
                  SizedBox(
                    width: fieldWidth,
                    child: PaperDropdownField<int>(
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
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: AppSpace.md),
          Wrap(
            spacing: AppSpace.sm,
            runSpacing: AppSpace.xs,
            alignment: WrapAlignment.end,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              PaperButton(
                key: AuditFilterBar.resetKey,
                label: AuditTexts.resetLabel,
                variant: PaperButtonVariant.secondary,
                onPressed: () {
                  unawaited(_controller.resetFilters());
                },
                semanticHint: '恢复最近七个业务日的筛选条件',
              ),
              PaperButton(
                key: AuditFilterBar.applyKey,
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
