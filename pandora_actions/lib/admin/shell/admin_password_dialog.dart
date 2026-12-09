import 'package:flutter/material.dart';

import '../../core/errors/app_failure.dart';
import '../../core/ui/paper_ui.dart';

class AdminPasswordDialog extends StatefulWidget {
  const AdminPasswordDialog({super.key, required this.changePassword});

  final Future<void> Function(String currentPassword, String newPassword)
  changePassword;

  @override
  State<AdminPasswordDialog> createState() => _AdminPasswordDialogState();
}

class _AdminPasswordDialogState extends State<AdminPasswordDialog> {
  final _form = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _next = TextEditingController();
  bool _saving = false;
  String? _error;

  Future<void> _submit() async {
    if (_saving || _form.currentState?.validate() != true) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.changePassword(_current.text, _next.text);
      if (mounted && ModalRoute.of(context)?.isCurrent == true) {
        Navigator.of(context).pop();
      }
    } on Object catch (failure) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = failure is AppFailure ? failure.userMessage : '修改失败，请重试';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: AlertDialog(
      title: const Text('修改密码'),
      scrollable: true,
      content: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _field('当前密码', controller: _current),
            const SizedBox(height: 12),
            _field('新密码', controller: _next),
            const SizedBox(height: 12),
            _field('确认新密码', confirm: true),
            if (_error case final error?) ...[
              const SizedBox(height: 12),
              Text(
                error,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
      actions: [
        PaperButton(
          label: '取消',
          variant: PaperButtonVariant.secondary,
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
        ),
        PaperButton(
          label: _saving ? '正在保存' : '保存',
          onPressed: _saving ? null : _submit,
        ),
      ],
    ),
  );

  Widget _field(
    String label, {
    TextEditingController? controller,
    bool confirm = false,
  }) => PaperTextField(
    label: label,
    controller: controller,
    enabled: !_saving,
    obscureText: true,
    autocorrect: false,
    enableSuggestions: false,
    validator: (value) {
      if (value == null || value.isEmpty) return '请输入$label';
      if (confirm && value != _next.text) return '两次输入的新密码不一致';
      return null;
    },
  );

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    super.dispose();
  }
}
