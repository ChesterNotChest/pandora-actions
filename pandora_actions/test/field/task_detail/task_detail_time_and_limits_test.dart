import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/task_detail/task_detail_body.dart';
import 'package:pandora_actions/field/features/task_detail/task_detail_models.dart';
import 'package:pandora_actions/field/pages/field_task_create_page.dart';

import 'fakes.dart';

/// 任务详情的时间呈现与提交边界：
/// - 全天任务只显示日期，完成时间仍是真实时分；
/// - 全天任务只改日期时保留隐藏的秒/毫秒，并按 UTC 原样提交；
/// - 客户端计数未超限时，服务端拒绝仍如实显示字段错误；
/// - 内容写入后刷新失败不得说成「数据没有变更」；
/// - 删除冲突保留详情并提示无法删除。
void main() {
  Future<void> pumpPage(
    WidgetTester tester, {
    required FakeTaskDetailRepository repository,
    VoidCallback? onBack,
  }) async {
    tester.view.physicalSize = const Size(1000, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: TaskDetailBody(
          taskId: '1',
          repository: repository,
          assigneeDirectory: FakeAssigneeDirectory(),
          onBack: onBack,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('全天任务详情只显示日期，已记录的完成时间仍显示完整时分', (tester) async {
    final repository = FakeTaskDetailRepository(
      view: buildView(
        id: '1',
        status: TaskStatus.closed,
        allDay: true,
        startAt: DateTime(2026, 10, 24),
        deadline: DateTime(2026, 10, 25),
        completedAt: DateTime(2026, 10, 25, 12, 34),
      ),
    );
    await pumpPage(tester, repository: repository);

    expect(find.text('2026.10.24 周六'), findsOneWidget);
    expect(find.text('2026.10.25 周日'), findsOneWidget);
    expect(find.text('2026.10.25 周日 12:34'), findsOneWidget);
    expect(find.text('2026.10.24 周六 00:00'), findsNothing);
    expect(find.text('2026.10.25 周日 00:00'), findsNothing);
    expect(find.text('完成时间'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('全天任务只改日期保留隐藏的秒和毫秒并按 UTC 提交', (tester) async {
    final repository = FakeTaskDetailRepository(
      view: buildView(
        id: '1',
        status: TaskStatus.ongoing,
        allDay: true,
        startAt: DateTime.utc(2026, 10, 24, 14, 30, 25, 123),
        deadline: DateTime.utc(2026, 10, 27, 15, 30, 25, 123),
      ),
    );
    await pumpPage(tester, repository: repository);

    await tester.tap(find.text('编辑任务'));
    await tester.pumpAndSettle();
    expect(find.byType(PaperDateField), findsNWidgets(2));

    await _chooseDate(tester, const Key('task-resubmit-start'), 26);
    expect(find.text('2026.10.26 周一'), findsOneWidget);
    expect(find.text('2026.10.26 周一 14:30'), findsNothing);

    await tester.tap(find.text('提交'));
    await tester.pumpAndSettle();

    expect(repository.calls, <String>['load', 'edit']);
    expect(repository.lastDraft?.allDay, isTrue);
    expect(
      repository.lastDraft?.startAt,
      DateTime.utc(2026, 10, 26, 14, 30, 25, 123),
    );
    expect(repository.lastDraft?.startAt.isUtc, isTrue);
    expect(
      repository.lastDraft?.deadline,
      DateTime.utc(2026, 10, 27, 15, 30, 25, 123),
    );
    expect(find.text('进行中'), findsWidgets);
    await _drainSnackBar(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('客户端计数未超限时服务端拒绝仍显示字段错误并保留草稿', (tester) async {
    final repository =
        FakeTaskDetailRepository(
            view: buildView(id: '1', status: TaskStatus.rejected),
          )
          ..failAction['resubmit'] = TaskDetailFailure.fromCode(
            'VALIDATION_FAILED',
            message: '提交内容有误',
            fieldErrors: const <TaskDraftField, String>{
              TaskDraftField.name: '任务名称最多 200 个字符',
            },
          );
    await pumpPage(tester, repository: repository);
    await tester.tap(find.text('修改并重新提交'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('task-resubmit-name')),
      'a' * 200,
    );
    await tester.pump();
    expect(find.text('200/200'), findsOneWidget);

    await tester.tap(find.text('提交'));
    await tester.pumpAndSettle();

    expect(repository.calls, <String>['load', 'resubmit']);
    expect(repository.lastDraft?.name.length, 200);
    expect(find.text('任务名称最多 200 个字符'), findsOneWidget);
    expect(find.text('提交'), findsOneWidget, reason: '失败后仍留在编辑态');
    expect(find.textContaining('已提交'), findsNothing);
    expect(
      repository.calls.where((String call) => call == 'resubmit').length,
      1,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('内容写入后刷新失败如实提示部分完成，不显示数据没有变更', (tester) async {
    final repository =
        FakeTaskDetailRepository(
            view: buildView(id: '1', status: TaskStatus.rejected),
          )
          ..partialAfterWrite.add('resubmit')
          ..failAction['resubmit'] = const TaskDetailFailure(
            TaskDetailFailureKind.serverError,
            message: '任务内容已保存，但保存结果无法读取；请重新读取确认后再继续。',
            partialSaved: true,
          );
    await pumpPage(tester, repository: repository);
    await tester.tap(find.text('修改并重新提交'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('task-resubmit-name')),
      '已经写入的内容',
    );
    await tester.pump();

    repository.failLoad = const TaskDetailFailure(
      TaskDetailFailureKind.serverError,
      message: '任务详情刷新失败',
    );
    await tester.tap(find.text('提交'));
    await tester.pumpAndSettle();

    expect(find.text('部分操作已完成'), findsOneWidget);
    expect(find.text('任务内容已保存，但保存结果无法读取；请重新读取确认后再继续。'), findsOneWidget);
    expect(find.text('数据没有变更'), findsNothing);
    expect(find.text('已保存关联人'), findsNothing);
    expect(find.text('已经写入的内容'), findsWidgets);
    expect(find.text('提交'), findsOneWidget, reason: '保留草稿供核对');
    expect(
      repository.calls.where((String call) => call == 'resubmit').length,
      1,
      reason: '不得自动重复提交内容',
    );
    expect(repository.loadCount, 2, reason: '首取之后只做一次基线刷新');
    expect(tester.takeException(), isNull);
  });

  testWidgets('过期编辑提交被服务端拒绝时保留详情并提示刷新', (tester) async {
    final repository =
        FakeTaskDetailRepository(
            view: buildView(id: '1', status: TaskStatus.ongoing),
          )
          ..failAction['edit'] = const TaskDetailFailure(
            TaskDetailFailureKind.stateConflict,
            message: '任务已经关闭，不能继续编辑。',
          );
    await pumpPage(tester, repository: repository);
    await tester.tap(find.text('编辑任务'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('task-resubmit-name')),
      '过期页面上的修改',
    );
    await tester.tap(find.text('提交'));
    await tester.pumpAndSettle();

    expect(repository.calls, <String>['load', 'edit']);
    expect(find.text('操作未完成'), findsOneWidget);
    expect(find.text('任务已经关闭，不能继续编辑。'), findsOneWidget);
    expect(find.text('整理季度任务台账'), findsOneWidget, reason: '拒绝后保留详情');
    expect(find.text('过期页面上的修改'), findsWidgets);
    expect(find.text('提交'), findsOneWidget, reason: '保留草稿，不假装成功');
    expect(tester.takeException(), isNull);
  });

  testWidgets('确认删除后调用删除接口并离开详情', (tester) async {
    final repository = FakeTaskDetailRepository(
      view: buildView(id: '1', status: TaskStatus.ongoing),
    );
    var left = false;
    await pumpPage(tester, repository: repository, onBack: () => left = true);

    await tester.tap(find.text('删除任务'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('删除'));
    await tester.pumpAndSettle();

    expect(repository.calls, <String>['load', 'delete']);
    expect(repository.deleted, isTrue);
    expect(left, isTrue, reason: '删除成功后按来源合同离开详情');
    expect(tester.takeException(), isNull);
  });

  testWidgets('删除被服务端状态冲突拒绝时保留详情并提示无法删除', (tester) async {
    final repository =
        FakeTaskDetailRepository(
            view: buildView(id: '1', status: TaskStatus.ongoing),
          )
          ..failAction['delete'] = const TaskDetailFailure(
            TaskDetailFailureKind.stateConflict,
            message: '任务状态已经变化，无法删除。',
          );
    await pumpPage(tester, repository: repository);

    await tester.tap(find.text('删除任务'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('删除'));
    await tester.pumpAndSettle();

    expect(repository.calls, <String>['load', 'delete']);
    expect(repository.deleted, isFalse);
    expect(find.text('操作未完成'), findsOneWidget);
    expect(find.text('任务状态已经变化，无法删除。'), findsOneWidget);
    expect(find.text('整理季度任务台账'), findsOneWidget, reason: '冲突时保留详情');
    expect(find.text('删除任务'), findsOneWidget, reason: '不把任务当作已删除');
    expect(tester.takeException(), isNull);
  });

  testWidgets('超限输入与完整代理对不会被计数控件截断', (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repository = FakeTaskDetailRepository(view: buildView());
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: FieldTaskCreatePage(
          repository: repository,
          assigneeDirectory: FakeAssigneeDirectory(),
          onBack: () {},
          onCreated: (_) {},
          initialDate: DateTime.utc(2026, 10, 22),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final nameInput = find.descendant(
      of: find.byKey(const Key('task-create-name')),
      matching: find.byType(TextField),
    );
    await tester.enterText(nameInput, 'a' * 201);
    await tester.pump();
    expect(
      tester.widget<TextField>(nameInput).controller!.text.length,
      201,
      reason: '超限输入不得被计数控件截断',
    );
    expect(find.text('201/200'), findsOneWidget);

    await tester.enterText(nameInput, '😀' * 101);
    await tester.pump();
    expect(
      tester.widget<TextField>(nameInput).controller!.text.length,
      202,
      reason: '完整代理对按两个 UTF-16 码元保留，不截断半个代理项',
    );
    expect(find.text('202/200'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

Future<void> _chooseDate(WidgetTester tester, Key fieldKey, int day) async {
  final Finder field = find.byKey(fieldKey);
  await tester.ensureVisible(field);
  await tester.pump();
  await tester.tap(field);
  await tester.pumpAndSettle();
  final Finder dialog = find.byType(DatePickerDialog);
  expect(dialog, findsOneWidget);
  final Finder cell = find.descendant(of: dialog, matching: find.text('$day'));
  expect(cell, findsOneWidget);
  await tester.tap(cell);
  await tester.pumpAndSettle();
  await tester.tap(find.descendant(of: dialog, matching: find.text('确定')));
  await tester.pumpAndSettle();
}

Future<void> _drainSnackBar(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 5));
  await tester.pumpAndSettle();
}
