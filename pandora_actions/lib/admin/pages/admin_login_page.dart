import 'package:flutter/material.dart';

import '../admin_session.dart';

class AdminLoginPage extends StatefulWidget {
  const AdminLoginPage({super.key, required this.session});
  final AdminSession session;

  @override
  State<AdminLoginPage> createState() => _AdminLoginPageState();
}

class _AdminLoginPageState extends State<AdminLoginPage> {
  final _user = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _user.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    final id = int.tryParse(_user.text);
    if (id == null || id <= 0 || _password.text.isEmpty) {
      setState(() => _error = '请输入有效用户编号和密码');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.session.login(id, _password.text);
    } catch (_) {
      if (mounted) setState(() => _error = '暂时无法登录，请稍后重试');
    } finally {
      _password.clear();
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('管理端登录')),
    body: Center(
      child: SizedBox(
        width: 360,
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _user,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: '用户编号'),
              ),
              TextField(
                controller: _password,
                obscureText: true,
                decoration: const InputDecoration(labelText: '密码'),
                onSubmitted: (_) {
                  if (!_busy) _login();
                },
              ),
              const SizedBox(height: 16),
              if (_error ?? widget.session.message case final String error)
                Text(error),
              FilledButton(
                onPressed: _busy ? null : _login,
                child: Text(_busy ? '登录中' : '登录'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
