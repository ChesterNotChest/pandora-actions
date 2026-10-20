import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/task/admin_task_form_panel.dart';
import 'package:pandora_actions/admin/features/task/task_form_controller.dart';
import 'package:pandora_actions/admin/features/task/task_models.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';

import 'test_support.dart';

void main() {
  test('管理端控制器按 UTF-16 上限拒绝名称/详情，不触达 repository', () async {
    final FakeAdminTaskRepository repository = FakeAdminTaskRepository(
      actor: staffActor,
    );
    final AdminTaskFormController controller = AdminTaskFormController(
      repository: repository,
      actor: staffActor,
      now: DateTime.utc(2026, 9, 1),
    );
    addTearDown(controller.dispose);

    controller.setName('😀' * 101);
    expect(await controller.submit(), isFalse);
    expect(controller.errorOfName, contains('任务名称最多 200'));
    expect(repository.calls, isNot(contains('create')));

    controller.setName('有效名称');
    controller.setDetail('a' * 20001);
    expect(await controller.submit(), isFalse);
    expect(controller.errors[TaskFormField.detail], contains('任务详情最多'));
    expect(repository.calls, isNot(contains('create')));
  });

  testWidgets('管理端表单持续显示已用/上限；超限有字段错误且保存不可用', (WidgetTester tester) async {
    useDesktopWorkspace(tester);
    final FakeAdminTaskRepository repository = FakeAdminTaskRepository(
      actor: staffActor,
    );
    final AdminTaskFormController controller = AdminTaskFormController(
      repository: repository,
      actor: staffActor,
      now: DateTime.utc(2026, 9, 1),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: SingleChildScrollView(
            child: AdminTaskFormPanel(
              controller: controller,
              onCancel: () {},
              onSubmitted: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('0/200'), findsOneWidget);
    expect(find.text('0/20,000'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('admin-task-name')),
      '😀' * 101,
    );
    await tester.pumpAndSettle();
    expect(find.text('202/200'), findsOneWidget);
    expect(find.text('任务名称最多 200 个字符，当前 202 个。'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('admin-task-detail')),
      'a' * 20001,
    );
    await tester.pumpAndSettle();
    expect(find.text('20,001/20,000'), findsOneWidget);
    expect(find.text('任务详情最多 20,000 个字符，当前 20,001 个。'), findsOneWidget);

    await tester.ensureVisible(find.text('创建任务'));
    await tester.pump();
    await tester.tap(find.text('创建任务'));
    await tester.pumpAndSettle();
    expect(repository.calls, isNot(contains('create')));
  });
}
