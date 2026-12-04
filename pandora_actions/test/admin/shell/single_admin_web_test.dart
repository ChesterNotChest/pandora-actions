import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/admin/shell/admin_password_dialog.dart';

void main() {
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
