import 'package:flutter/material.dart';

import '../../core/errors/app_failure.dart';
import '../../core/ui/paper_ui.dart';

typedef AdminSetupRegistration = ({
  String username,
  String realName,
  String password,
  String email,
  String phone,
  String setupCode,
});

abstract interface class AdminSetupPort {
  Future<bool> pending();
  Future<void> register(AdminSetupRegistration registration);
}

class AdminSetupGate extends StatefulWidget {
  const AdminSetupGate({super.key, required this.port, required this.child});

  final AdminSetupPort port;
  final Widget child;

  @override
  State<AdminSetupGate> createState() => _AdminSetupGateState();
}

class _AdminSetupGateState extends State<AdminSetupGate> {
  late Future<bool> _pending;
  bool _dismissed = false;

  @override
  void initState() {
    super.initState();
    _pending = widget.port.pending();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<bool>(
    future: _pending,
    builder: (context, snapshot) {
      final showSetup =
          !_dismissed && (snapshot.data == true || snapshot.hasError);
      return Stack(
        fit: StackFit.expand,
        children: [
          ExcludeFocus(
            excluding: showSetup,
            child: Offstage(offstage: showSetup, child: widget.child),
          ),
          if (showSetup)
            if (snapshot.hasError)
              Scaffold(
                body: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('无法查询管理员设置状态'),
                      PaperButton(
                        label: '重试',
                        onPressed: () => setState(() {
                          _pending = widget.port.pending();
                        }),
                      ),
                      PaperButton(
                        label: '返回登录',
                        variant: PaperButtonVariant.secondary,
                        onPressed: _dismiss,
                      ),
                    ],
                  ),
                ),
              )
            else
              _AdminSetupPage(port: widget.port, onDone: _dismiss),
        ],
      );
    },
  );

  void _dismiss() => setState(() => _dismissed = true);
}

class _AdminSetupPage extends StatefulWidget {
  const _AdminSetupPage({required this.port, required this.onDone});

  final AdminSetupPort port;
  final VoidCallback onDone;

  @override
  State<_AdminSetupPage> createState() => _AdminSetupPageState();
}

class _AdminSetupPageState extends State<_AdminSetupPage> {
  final _form = GlobalKey<FormState>();
  final _username = TextEditingController();
  final _name = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _code = TextEditingController();
  bool _saving = false;
  String? _failure;

  Future<void> _submit() async {
    if (_saving || _form.currentState?.validate() != true) return;
    setState(() {
      _saving = true;
      _failure = null;
    });
    try {
      await widget.port.register((
        username: _username.text.trim(),
        realName: _name.text.trim(),
        password: _password.text,
        email: _email.text.trim(),
        phone: _phone.text.trim(),
        setupCode: _code.text,
      ));
      if (mounted) widget.onDone();
    } on Object catch (failure) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _failure = failure is AppFailure ? failure.userMessage : '注册失败，请重试';
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Form(
                  key: _form,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '注册管理员账号',
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 8),
                      const Text('请输入内部设置码。注册成功后，原管理员将降为普通员工。'),
                      const SizedBox(height: 16),
                      _field('登录名', _username),
                      _field('姓名', _name),
                      _field(
                        '邮箱（选填）',
                        _email,
                        required: false,
                        keyboard: TextInputType.emailAddress,
                      ),
                      _field(
                        '手机号（选填）',
                        _phone,
                        required: false,
                        keyboard: TextInputType.phone,
                      ),
                      _field('密码', _password, secret: true),
                      _field('确认密码', _confirm, secret: true, confirm: true),
                      _field('内部设置码', _code, secret: true),
                      if (_failure case final message?)
                        Text(
                          message,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      const SizedBox(height: 8),
                      PaperButton(
                        label: _saving ? '正在注册' : '注册管理员',
                        onPressed: _saving ? null : _submit,
                      ),
                      PaperButton(
                        label: '返回登录',
                        variant: PaperButtonVariant.secondary,
                        onPressed: _saving ? null : widget.onDone,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _field(
    String label,
    TextEditingController controller, {
    bool required = true,
    bool secret = false,
    bool confirm = false,
    TextInputType? keyboard,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: PaperTextField(
      label: label,
      controller: controller,
      enabled: !_saving,
      obscureText: secret,
      autocorrect: !secret,
      enableSuggestions: !secret,
      keyboardType: keyboard,
      validator: (value) {
        if (required && (value == null || value.trim().isEmpty)) {
          return '请输入$label';
        }
        if (confirm && value != _password.text) return '两次输入的密码不一致';
        return null;
      },
    ),
  );

  @override
  void dispose() {
    _username.dispose();
    _name.dispose();
    _password.dispose();
    _confirm.dispose();
    _email.dispose();
    _phone.dispose();
    _code.dispose();
    super.dispose();
  }
}
