import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/task_status.dart';
import 'package:pandora_actions/field/features/task_detail/task_detail_models.dart';
import 'package:pandora_actions/field/pages/field_task_create_page.dart';

import 'fakes.dart';

void main() {
  testWidgets('新建任务页提交生成真实领域草稿并回到详情回调', (tester) async {
    final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
      view: buildView(status: TaskStatus.ongoing),
    );
    TaskDetailView? created;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: FieldTaskCreatePage(
          repository: repository,
          assigneeDirectory: FakeAssigneeDirectory(),
          onBack: () {},
          onCreated: (TaskDetailView view) => created = view,
        ),
      ),
    );

    // 新建页不常驻解释审核机制；创建结果由后续页面状态说明。
    expect(find.textContaining('创建成功'), findsNothing);
    expect(find.textContaining('服务端'), findsNothing);
    expect(find.textContaining('审核起始层'), findsNothing);
    expect(find.textContaining('审核通过'), findsNothing);

    await tester.enterText(find.byKey(const Key('task-create-name')), '新任务');
    await tester.enterText(find.byKey(const Key('task-create-detail')), '创建详情');

    await tester.ensureVisible(find.byKey(const Key('task-create-submit')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('task-create-submit')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(repository.calls, contains('create'));
    expect(repository.lastDraft?.name, '新任务');
    expect(repository.lastDraft?.detail, '创建详情');
    expect(repository.lastDraft?.assignees, isEmpty);
    expect(created?.id, isNotEmpty);
    expect(find.byKey(const Key('task-create-error')), findsNothing);
  });

  testWidgets('新建任务页服务端失败保留输入并显示领域失败文字', (tester) async {
    final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
      view: buildView(),
    );
    repository.failAction['create'] = const TaskDetailFailure(
      TaskDetailFailureKind.validation,
      message: '任务名称已存在',
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: FieldTaskCreatePage(
          repository: repository,
          assigneeDirectory: FakeAssigneeDirectory(),
          onBack: () {},
          onCreated: (_) {},
        ),
      ),
    );

    await tester.enterText(find.byKey(const Key('task-create-name')), '重复任务');
    await tester.ensureVisible(find.byKey(const Key('task-create-submit')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('task-create-submit')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('task-create-error')), findsOneWidget);
    expect(find.text('任务名称已存在'), findsOneWidget);
    expect(
      tester
          .widget<TextField>(
            find.descendant(
              of: find.byKey(const Key('task-create-name')),
              matching: find.byType(TextField),
            ),
          )
          .controller
          ?.text,
      '重复任务',
    );
  });
}
