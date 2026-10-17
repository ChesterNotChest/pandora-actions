import 'package:flutter/material.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import '../goal_models.dart';

/// 新建目标 / 编辑目标原文的表单对话框。
///
/// - 校验失败给出明确错误文字并聚焦字段，不使用仅边框变色的表现；
/// - 提交由 [onSubmit] 执行，返回错误文字表示失败：对话框**保留已填内容**并
///   明确提示，不伪装成功、不关闭；
/// - 成功后由控制器决定后续（列表刷新、错误清空）。
class GoalEditDialog extends StatefulWidget {
  const GoalEditDialog({
    super.key,
    required this.title,
    required this.confirmLabel,
    required this.onSubmit,
    this.initialText,
    this.fieldLabel = '目标原文',
    this.helperText,
  });

  final String title;
  final String confirmLabel;
  final String? initialText;
  final String fieldLabel;
  final String? helperText;

  /// 返回 `null` 表示成功；返回文字表示失败原因。
  final Future<String?> Function(String text) onSubmit;

  static Future<bool?> show(
    BuildContext context, {
    required String title,
    required String confirmLabel,
    required Future<String?> Function(String text) onSubmit,
    String? initialText,
    String fieldLabel = '目标原文',
    String? helperText,
  }) {
    return showDialog<bool>(
      context: context,
      builder: (BuildContext context) => GoalEditDialog(
        title: title,
        confirmLabel: confirmLabel,
        onSubmit: onSubmit,
        initialText: initialText,
        fieldLabel: fieldLabel,
        helperText: helperText,
      ),
    );
  }

  @override
  State<GoalEditDialog> createState() => _GoalEditDialogState();
}

class _GoalEditDialogState extends State<GoalEditDialog> {
  late final TextEditingController _controller;
  String? _fieldError;
  String? _submitError;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialText ?? '');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final String? fieldError = GoalTextValidator.validate(_controller.text);
    if (fieldError != null) {
      setState(() {
        _fieldError = fieldError;
        _submitError = null;
      });
      return;
    }
    setState(() {
      _fieldError = null;
      _submitError = null;
      _submitting = true;
    });
    final String? failure = await widget.onSubmit(_controller.text.trim());
    if (!mounted) {
      return;
    }
    if (failure == null) {
      Navigator.of(context).pop(true);
      return;
    }
    // 保存失败：保留原内容并明确提示。
    setState(() {
      _submitError = failure;
      _submitting = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.colors(context);
    final text = AppTheme.text(context);
    return AlertDialog(
      backgroundColor: colors.surface,
      title: Text(widget.title, style: text.section),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            PaperTextField(
              label: widget.fieldLabel,
              controller: _controller,
              hintText: '填写目标的完整原文',
              helperText: widget.helperText,
              errorText: _fieldError,
              minLines: 2,
              maxLines: 4,
              enabled: !_submitting,
              textInputAction: TextInputAction.newline,
            ),
            if (_submitError != null)
              Padding(
                padding: const EdgeInsets.only(top: AppSpace.xs),
                child: Text(
                  _submitError!,
                  style: text.dense.copyWith(color: colors.danger),
                ),
              ),
          ],
        ),
      ),
      actions: <Widget>[
        PaperButton(
          label: '取消',
          variant: PaperButtonVariant.secondary,
          height: 40,
          onPressed: _submitting
              ? null
              : () => Navigator.of(context).pop(false),
        ),
        PaperButton(label: widget.confirmLabel, height: 40, onPressed: _submit),
      ],
    );
  }
}
