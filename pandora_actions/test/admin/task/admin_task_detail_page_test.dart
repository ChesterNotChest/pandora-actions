import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/task/admin_task_detail_page.dart';
import 'package:pandora_actions/admin/features/task/task_failures.dart';
import 'package:pandora_actions/admin/features/task/task_models.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import 'test_support.dart';

Future<void> pumpDetail(
  WidgetTester tester, {
  required FakeAdminTaskRepository repository,
  required String taskId,
  TaskActor? actor,
}) async {
  useDesktopWorkspace(tester);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(
        body: AdminTaskDetailPage(
          taskId: taskId,
          repository: repository,
          actor: actor,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('taskId 必填且未连接后端时显式失败', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: AdminTaskDetailPage(taskId: 't1')),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('任务数据暂不可用'), findsOneWidget);
    expect(find.textContaining('任务服务暂不可用'), findsWidgets);
  });

  testWidgets('呈现名称、进度、详情、关联人、截止时间与来源，不出现优先级或百分比', (WidgetTester tester) async {
    final FakeAdminTaskRepository repository = FakeAdminTaskRepository(
      actor: leadActor,
      tasks: <TaskView>[
        sampleTask(
          id: 't1',
          name: '完成季度复盘',
          detail: '整理三季度数据并输出复盘文档。',
          creatorId: 'u-staff',
          creatorName: '袁员工',
          creatorPosition: TaskPosition.staff,
          status: TaskStatus.ongoing,
          startAt: DateTime(2026, 9, 1),
          endAt: DateTime(2026, 9, 10),
          relatedUsers: <TaskAssignee>[
            member('u-lead', '汤队长', TaskPosition.teamLead),
          ],
        ),
      ],
    );
    await pumpDetail(
      tester,
      repository: repository,
      taskId: 't1',
      actor: leadActor,
    );

    expect(find.text('完成季度复盘'), findsWidgets);
    expect(find.text('进行中'), findsOneWidget);
    expect(find.text('整理三季度数据并输出复盘文档。'), findsOneWidget);
    expect(find.textContaining('汤队长（团队长）'), findsOneWidget);
    expect(find.text('2026.09.10 周四'), findsOneWidget);
    // 他人创建 → 对当前用户是公司任务。
    expect(find.textContaining('来源：公司'), findsOneWidget);

    expect(find.textContaining('优先级'), findsNothing);
    expect(find.textContaining('紧急'), findsNothing);
    expect(find.textContaining('%'), findsNothing);
  });

  testWidgets('待审核任务由严格上级接受：原子转为进行中', (WidgetTester tester) async {
    final FakeAdminTaskRepository repository = FakeAdminTaskRepository(
      actor: leadActor,
      tasks: <TaskView>[
        sampleTask(id: 't1', name: '待审任务', status: TaskStatus.pendingReview),
      ],
    );
    await pumpDetail(
      tester,
      repository: repository,
      taskId: 't1',
      actor: leadActor,
    );

    expect(find.text('待审核'), findsOneWidget);
    await tapVisible(tester, find.widgetWithText(PaperButton, '接受'));
    await pumpFrames(tester, frames: 3);
    expect(find.byType(AlertDialog), findsOneWidget);
    await tapVisible(
      tester,
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(PaperButton, '接受'),
      ),
    );
    await pumpFrames(tester, frames: 4);

    expect(repository.calls.contains('review'), isTrue);
    expect(find.text('进行中'), findsOneWidget);
  });

  testWidgets('待审核任务被驳回：转为已驳回且不记录完成时间', (WidgetTester tester) async {
    final FakeAdminTaskRepository repository = FakeAdminTaskRepository(
      actor: headActor,
      tasks: <TaskView>[
        sampleTask(id: 't1', name: '待审任务', status: TaskStatus.pendingReview),
      ],
    );
    await pumpDetail(
      tester,
      repository: repository,
      taskId: 't1',
      actor: headActor,
    );

    await tapVisible(tester, find.widgetWithText(PaperButton, '驳回'));
    await pumpFrames(tester, frames: 3);
    await tapVisible(
      tester,
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(PaperButton, '驳回'),
      ),
    );
    await pumpFrames(tester, frames: 4);

    expect(find.text('已驳回'), findsOneWidget);
    expect(find.textContaining('未记录'), findsOneWidget);
  });

  testWidgets('同级的创建者不能审核：入口不接受操作并给出原因', (WidgetTester tester) async {
    final FakeAdminTaskRepository repository = FakeAdminTaskRepository(
      actor: adminActor,
      tasks: <TaskView>[
        sampleTask(
          id: 't1',
          name: '创始人任务',
          creatorId: 'u-founder',
          creatorName: '方创始',
          creatorPosition: TaskPosition.founder,
          status: TaskStatus.pendingReview,
        ),
      ],
    );
    await pumpDetail(
      tester,
      repository: repository,
      taskId: 't1',
      actor: adminActor,
    );

    expect(
      tester
          .widget<PaperButton>(find.widgetWithText(PaperButton, '接受'))
          .onPressed,
      isNull,
    );
    expect(
      tester
          .widget<PaperButton>(find.widgetWithText(PaperButton, '驳回'))
          .onPressed,
      isNull,
    );
    expect(find.textContaining('职位需要高于创建者'), findsWidgets);
  });

  testWidgets('创建者终止进行中任务：确认后转为已关闭并记录完成时间', (WidgetTester tester) async {
    final FakeAdminTaskRepository repository = FakeAdminTaskRepository(
      actor: staffActor,
      tasks: <TaskView>[
        sampleTask(
          id: 't1',
          name: '我的任务',
          creatorId: 'u-staff',
          creatorName: '袁员工',
        ),
      ],
    );
    await pumpDetail(
      tester,
      repository: repository,
      taskId: 't1',
      actor: staffActor,
    );

    await tapVisible(tester, find.widgetWithText(PaperButton, '终止（标记完成）'));
    await pumpFrames(tester, frames: 3);
    await tapVisible(
      tester,
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(PaperButton, '终止并标记完成'),
      ),
    );
    await pumpFrames(tester, frames: 4);

    expect(repository.calls.contains('terminate'), isTrue);
    expect(find.text('已关闭'), findsOneWidget);
    expect(find.text('2026.09.01 周二'), findsWidgets);
  });

  testWidgets('非创建者不能终止：按钮停用并说明只有创建者可以', (WidgetTester tester) async {
    final FakeAdminTaskRepository repository = FakeAdminTaskRepository(
      actor: headActor,
      tasks: <TaskView>[sampleTask(id: 't1', creatorId: 'u-staff')],
    );
    await pumpDetail(
      tester,
      repository: repository,
      taskId: 't1',
      actor: headActor,
    );

    expect(
      tester
          .widget<PaperButton>(find.widgetWithText(PaperButton, '终止（标记完成）'))
          .onPressed,
      isNull,
    );
    expect(find.textContaining('只有任务创建者可以终止'), findsWidgets);
  });

  testWidgets('已关闭任务不提供编辑、终止与审核入口，逻辑删除仍可用', (WidgetTester tester) async {
    final FakeAdminTaskRepository repository = FakeAdminTaskRepository(
      actor: adminActor,
      tasks: <TaskView>[
        sampleTask(
          id: 't1',
          status: TaskStatus.closed,
          completedAt: DateTime(2026, 9, 3),
        ),
      ],
    );
    await pumpDetail(
      tester,
      repository: repository,
      taskId: 't1',
      actor: adminActor,
    );

    expect(find.text('已关闭'), findsOneWidget);
    expect(find.textContaining('生命周期结束'), findsNothing);
    for (final String label in <String>['接受', '驳回', '终止（标记完成）', '编辑任务']) {
      expect(find.text(label), findsNothing, reason: label);
    }
    // 逻辑删除仍然可用（删除属编辑准则，不是重新提交）。
    expect(
      tester
          .widget<PaperButton>(find.widgetWithText(PaperButton, '删除'))
          .onPressed,
      isNotNull,
    );
  });

  testWidgets('详情页内编辑并提交：关键内容变更走重新判定，返回只读详情', (WidgetTester tester) async {
    final FakeAdminTaskRepository repository = FakeAdminTaskRepository(
      actor: adminActor,
      tasks: <TaskView>[sampleTask(id: 't1', name: '原名', creatorId: 'u-staff')],
    );
    repository.updateReturnsStatusChange = true;
    repository.updateStatusOverride = TaskStatus.pendingReview;
    await pumpDetail(
      tester,
      repository: repository,
      taskId: 't1',
      actor: adminActor,
    );

    await tapVisible(tester, find.widgetWithText(PaperButton, '编辑任务'));
    await pumpFrames(tester, frames: 3);
    expect(find.text('编辑任务'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(PaperTextField, '任务名称（必填）'),
      '改名后的任务',
    );
    // 输入后先推一帧：动作名称随草稿重建，否则找到的还是旧标签。
    await tester.pump();
    await tapVisible(tester, find.widgetWithText(PaperButton, '提交变更并重新审核'));
    await pumpFrames(tester, frames: 3);
    await tapVisible(
      tester,
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(PaperButton, '提交变更并重新审核'),
      ),
    );
    await pumpFrames(tester, frames: 4);

    expect(repository.calls.contains('update'), isTrue);
    expect(repository.calls.contains('resubmit'), isFalse);
    expect(find.text('改名后的任务'), findsWidgets);
    expect(find.textContaining('当前状态：待审核'), findsOneWidget);
    // 回到只读详情。
    expect(find.text('任务属性'), findsOneWidget);
  });

  testWidgets('详情页删除：确认后任务被删除', (WidgetTester tester) async {
    final FakeAdminTaskRepository repository = FakeAdminTaskRepository(
      actor: adminActor,
      tasks: <TaskView>[sampleTask(id: 't1', name: '待删除任务')],
    );
    await pumpDetail(
      tester,
      repository: repository,
      taskId: 't1',
      actor: adminActor,
    );

    await tapVisible(tester, find.widgetWithText(PaperButton, '删除'));
    await pumpFrames(tester, frames: 3);
    expect(find.textContaining('确认删除'), findsWidgets);
    expect(find.textContaining('逻辑删除'), findsNothing);
    expect(find.textContaining('存储中移除'), findsNothing);
    await tapVisible(
      tester,
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(PaperButton, '删除'),
      ),
    );
    await pumpFrames(tester, frames: 4);

    expect(repository.calls.contains('delete'), isTrue);
    expect(find.textContaining('该任务已删除'), findsOneWidget);
  });

  testWidgets('长详情放在独立纵向滚动区域，完整可读不截断', (WidgetTester tester) async {
    final String longDetail = List<String>.generate(
      40,
      (int i) => '第 ${i + 1} 行：复盘要点与后续行动。',
    ).join('\n');
    final FakeAdminTaskRepository repository = FakeAdminTaskRepository(
      actor: adminActor,
      tasks: <TaskView>[
        sampleTask(id: 't1', name: '长详情任务', detail: longDetail),
      ],
    );
    await pumpDetail(
      tester,
      repository: repository,
      taskId: 't1',
      actor: adminActor,
    );

    expect(find.byType(ReadOnlyText), findsWidgets);
    expect(
      find.descendant(
        of: find.byType(ReadOnlyText),
        matching: find.textContaining('第 40 行'),
      ),
      findsWidgets,
    );
  });

  testWidgets('审核失败（状态冲突）如实呈现且不改变状态', (WidgetTester tester) async {
    final FakeAdminTaskRepository repository = FakeAdminTaskRepository(
      actor: leadActor,
      tasks: <TaskView>[
        sampleTask(id: 't1', name: '待审任务', status: TaskStatus.pendingReview),
      ],
    );
    repository.failures['review'] = const TaskFailure(
      TaskFailureCode.stateConflict,
      '任务已离开待审核状态，本次审核未生效。',
    );
    await pumpDetail(
      tester,
      repository: repository,
      taskId: 't1',
      actor: leadActor,
    );

    await tapVisible(tester, find.widgetWithText(PaperButton, '接受'));
    await pumpFrames(tester, frames: 3);
    await tapVisible(
      tester,
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(PaperButton, '接受'),
      ),
    );
    await pumpFrames(tester, frames: 4);

    expect(find.textContaining('本次审核未生效'), findsOneWidget);
    // 状态未被改写，仍可重试。
    expect(find.text('待审核'), findsOneWidget);
  });

  testWidgets('详情读取失败可重试', (WidgetTester tester) async {
    final FakeAdminTaskRepository repository = FakeAdminTaskRepository(
      actor: adminActor,
      tasks: <TaskView>[sampleTask(id: 't1', name: '恢复后的任务')],
    );
    repository.failures['read'] = const BackendUnavailable();
    await pumpDetail(
      tester,
      repository: repository,
      taskId: 't1',
      actor: adminActor,
    );
    expect(find.text('任务数据暂不可用'), findsOneWidget);

    repository.failures.remove('read');
    await tapVisible(tester, find.widgetWithText(PaperButton, '重新读取'));
    await pumpFrames(tester, frames: 4);
    expect(find.text('恢复后的任务'), findsWidgets);
  });
}
