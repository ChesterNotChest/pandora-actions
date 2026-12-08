import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/admin/shell/admin_password_dialog.dart';
import 'package:pandora_actions/admin/shell/admin_setup_gate.dart';

void main() {
  for (final waiting in [true, false]) {
    testWidgets(
      waiting
          ? 'setup status failure retries to registration'
          : 'setup status failure retries to login',
      (tester) async {
        final port = _SetupPort()
          ..waiting = waiting
          ..pendingFailures = 1;
        await _openSetup(tester, port);
        expect(find.text('无法查询管理员设置状态'), findsOneWidget);
        expect(port.pendingChecks, 1);

        await tester.tap(find.widgetWithText(FilledButton, '重试'));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(port.pendingChecks, 2);
        expect(find.text('无法查询管理员设置状态'), findsNothing);
        expect(
          find.text(waiting ? '注册管理员账号' : '现有账号登录'),
          findsOneWidget,
        );
      },
    );
  }

  testWidgets('pending administrator setup opens registration automatically', (
    tester,
  ) async {
    final port = _SetupPort();
    await _openSetup(tester, port);
    expect(find.text('注册管理员账号'), findsOneWidget);
    for (final label in [
      '登录名',
      '姓名',
      '密码',
      '确认密码',
      '邮箱（选填）',
      '手机号（选填）',
      '内部设置码',
    ]) {
      expect(find.widgetWithText(TextFormField, label), findsOneWidget);
    }
    await tester.ensureVisible(find.text('返回登录'));
    await tester.tap(find.text('返回登录'));
    await tester.pumpAndSettle();
    expect(find.text('现有账号登录'), findsOneWidget);
  });

  testWidgets('registration validates retries and goes to login', (
    tester,
  ) async {
    final port = _SetupPort()..reject = true;
    await _openSetup(tester, port);
    Future<void> enter(String label, String value) =>
        tester.enterText(find.widgetWithText(TextFormField, label), value);
    await enter('登录名', 'new-admin');
    await enter('姓名', '新管理员');
    await enter('密码', 'new-password');
    await enter('确认密码', 'mismatch');
    await enter('内部设置码', 'test-setup-code');
    final submit = find.widgetWithText(FilledButton, '注册管理员');
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(port.submissions, 0);
    expect(find.text('两次输入的密码不一致'), findsOneWidget);

    await enter('确认密码', 'new-password');
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.text('设置码错误'), findsOneWidget);
    expect(find.text('new-admin'), findsOneWidget);

    port.reject = false;
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(port.submissions, 2);
    expect(find.text('现有账号登录'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await _openSetup(tester, port);
    expect(find.text('注册管理员账号'), findsNothing);
    expect(find.text('现有账号登录'), findsOneWidget);
  });

  testWidgets('管理员本人改密', (tester) async {
    final requests = <(String, String)>[];
    var reject = true;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => AdminPasswordDialog(
                  changePassword: (current, next) async {
                    requests.add((current, next));
                    if (reject) throw AppFailure.validation('当前密码错误');
                  },
                ),
              ),
              child: const Text('打开改密'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('打开改密'));
    await tester.pumpAndSettle();
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'test-old-password');
    await tester.enterText(fields.at(1), 'test-new-password');
    await tester.enterText(fields.at(2), 'mismatch');
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(requests, isEmpty);
    expect(find.text('两次输入的新密码不一致'), findsOneWidget);

    await tester.enterText(fields.at(2), 'test-new-password');
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(find.text('当前密码错误'), findsOneWidget);
    expect(requests.single, ('test-old-password', 'test-new-password'));

    reject = false;
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(requests, hasLength(2));
    expect(find.byType(AdminPasswordDialog), findsNothing);
  });
}

Future<void> _openSetup(WidgetTester tester, _SetupPort port) async {
  await tester.pumpWidget(
    MaterialApp(
      home: AdminSetupGate(
        port: port,
        child: const Scaffold(body: Text('现有账号登录')),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

class _SetupPort implements AdminSetupPort {
  bool waiting = true;
  bool reject = false;
  int submissions = 0;
  int pendingFailures = 0;
  int pendingChecks = 0;

  @override
  Future<bool> pending() async {
    pendingChecks++;
    if (pendingFailures > 0) {
      pendingFailures--;
      throw StateError('status unavailable');
    }
    return waiting;
  }

  @override
  Future<void> register(AdminSetupRegistration registration) async {
    submissions++;
    if (reject) throw AppFailure.validation('设置码错误');
    waiting = false;
  }
}
