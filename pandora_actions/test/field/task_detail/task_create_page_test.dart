import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/task_status.dart';
import 'package:pandora_actions/field/features/task_detail/task_detail_models.dart';
import 'package:pandora_actions/field/pages/field_task_create_page.dart';

import 'fakes.dart';

Future<void> _chooseDay(WidgetTester tester, int day) async {
  final Finder dialog = find.byType(DatePickerDialog);
  expect(dialog, findsOneWidget);
  final Finder dayCell = find.descendant(
    of: dialog,
    matching: find.text('$day'),
  );
  expect(dayCell, findsOneWidget);
  await tester.tap(dayCell);
  await tester.pumpAndSettle();
  await tester.tap(find.descendant(of: dialog, matching: find.text('确定')));
  await tester.pumpAndSettle();
}

Future<void> _openDateField(WidgetTester tester, Key key) async {
  final Finder field = find.byKey(key);
  await tester.ensureVisible(field);
  await tester.pumpAndSettle();
  // 点内部只读输入框：外层字段在滚动后可能仍有一部分落在视口裁剪区。
  await tester.tap(
    find.descendant(of: field, matching: find.byType(TextField)),
  );
  await tester.pumpAndSettle();
  final Finder dialog = find.byType(DatePickerDialog);
  expect(dialog, findsOneWidget);
  expect(
    find.descendant(of: dialog, matching: find.text('2026年9月')),
    findsOneWidget,
  );
  expect(
    find.descendant(of: dialog, matching: find.text('取消')),
    findsOneWidget,
  );
  expect(
    find.descendant(of: dialog, matching: find.text('确定')),
    findsOneWidget,
  );
  expect(find.text('Cancel'), findsNothing);
  expect(find.text('September 2026'), findsNothing);
}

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

  testWidgets('日期字段只读点按选择：取消不改变初值，确认后回显并提交', (tester) async {
    final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
      view: buildView(status: TaskStatus.ongoing),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: FieldTaskCreatePage(
          repository: repository,
          assigneeDirectory: FakeAssigneeDirectory(),
          onBack: () {},
          onCreated: (_) {},
          initialDate: DateTime.utc(2026, 9, 10),
        ),
      ),
    );

    expect(find.text('2026.09.10 周四'), findsNWidgets(2));
    await tester.enterText(find.byKey(const Key('task-create-name')), '日期任务');

    await _openDateField(tester, const Key('task-create-start'));
    // 点按日期字段不会弹出自由文本键盘；内部输入框只读。
    expect(tester.testTextInput.isVisible, isFalse);
    expect(
      tester
          .widget<TextField>(
            find.descendant(
              of: find.byKey(const Key('task-create-start')),
              matching: find.byType(TextField),
            ),
          )
          .readOnly,
      isTrue,
    );
    await tester.tap(
      find.descendant(
        of: find.byType(DatePickerDialog),
        matching: find.text('取消'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('2026.09.10 周四'), findsNWidgets(2));

    await _openDateField(tester, const Key('task-create-start'));
    await _chooseDay(tester, 20);
    expect(find.text('2026.09.20 周日'), findsOneWidget);

    await _openDateField(tester, const Key('task-create-deadline'));
    await _chooseDay(tester, 21);
    expect(find.text('2026.09.21 周一'), findsOneWidget);

    final Finder submit = find.byKey(const Key('task-create-submit'));
    await tester.ensureVisible(submit);
    await tester.pump();
    await tester.tap(submit);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(repository.calls, contains('create'));
    expect(repository.lastDraft?.startAt, DateTime.utc(2026, 9, 20));
    expect(repository.lastDraft?.deadline, DateTime.utc(2026, 9, 21));
    expect(find.byKey(const Key('task-create-error')), findsNothing);
  });

  testWidgets('日期选择器不绕过起止顺序校验：逆序不发请求，改正后可提交', (tester) async {
    final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
      view: buildView(status: TaskStatus.ongoing),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: FieldTaskCreatePage(
          repository: repository,
          assigneeDirectory: FakeAssigneeDirectory(),
          onBack: () {},
          onCreated: (_) {},
          initialDate: DateTime.utc(2026, 9, 10),
        ),
      ),
    );

    await tester.enterText(find.byKey(const Key('task-create-name')), '逆序任务');
    await _openDateField(tester, const Key('task-create-start'));
    await _chooseDay(tester, 20);

    final Finder submit = find.byKey(const Key('task-create-submit'));
    await tester.ensureVisible(submit);
    await tester.pump();
    await tester.tap(submit);
    await tester.pumpAndSettle();

    expect(find.text('截止时间不能早于开始时间'), findsOneWidget);
    expect(repository.calls, isNot(contains('create')));

    await _openDateField(tester, const Key('task-create-deadline'));
    await _chooseDay(tester, 21);
    expect(find.text('截止时间不能早于开始时间'), findsNothing);

    await tester.ensureVisible(submit);
    await tester.pump();
    await tester.tap(submit);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(repository.calls, contains('create'));
    expect(repository.lastDraft?.startAt, DateTime.utc(2026, 9, 20));
    expect(repository.lastDraft?.deadline, DateTime.utc(2026, 9, 21));
  });

  testWidgets('提交中日期字段禁用，点按不打开选择器', (tester) async {
    final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
      view: buildView(status: TaskStatus.ongoing),
    );
    final Completer<void> gate = Completer<void>();
    repository.actionGate = gate;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: FieldTaskCreatePage(
          repository: repository,
          assigneeDirectory: FakeAssigneeDirectory(),
          onBack: () {},
          onCreated: (_) {},
          initialDate: DateTime.utc(2026, 9, 10),
        ),
      ),
    );

    await tester.enterText(find.byKey(const Key('task-create-name')), '提交中的任务');
    final Finder submit = find.byKey(const Key('task-create-submit'));
    await tester.ensureVisible(submit);
    await tester.pumpAndSettle();
    await tester.tap(submit);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));

    expect(repository.calls, contains('create'));
    // 创建请求尚未完成：日期字段禁用，点按不会打开第二个浮层。
    await _openDateFieldExpectingNothing(
      tester,
      const Key('task-create-start'),
    );

    gate.complete();
    await tester.pump(const Duration(milliseconds: 300));
  });
}

Future<void> _openDateFieldExpectingNothing(
  WidgetTester tester,
  Key key,
) async {
  final Finder field = find.byKey(key);
  await tester.ensureVisible(field);
  await tester.pump();
  await tester.tap(field);
  await tester.pump(const Duration(milliseconds: 300));
  expect(find.byType(DatePickerDialog), findsNothing);
}
