import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/task/admin_task_form_panel.dart';
import 'package:pandora_actions/admin/features/task/task_form_controller.dart';
import 'package:pandora_actions/admin/features/task/task_models.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import 'test_support.dart';

Future<void> _pumpPanel(
  WidgetTester tester,
  AdminTaskFormController controller,
) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(
        body: AdminTaskFormPanel(
          controller: controller,
          onCancel: () {},
          onSubmitted: (_) {},
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _openDate(WidgetTester tester, String labelPrefix) async {
  final Finder trigger = find.textContaining(labelPrefix);
  expect(trigger, findsOneWidget);
  await tester.ensureVisible(trigger);
  await tester.pump();
  await tester.tap(trigger);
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
  expect(
    find.byTooltip(
      MaterialLocalizations.of(tester.element(dialog)).inputDateModeButtonLabel,
    ),
    findsNothing,
  );
}

Future<void> _chooseDay(WidgetTester tester, int day) async {
  final Finder dialog = find.byType(DatePickerDialog);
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

Future<void> _cancelPicker(WidgetTester tester) async {
  await tester.tap(
    find.descendant(
      of: find.byType(DatePickerDialog),
      matching: find.text('取消'),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('管理端新建：日期由 Material 选择器编辑，取消保持初值、确认才回显', (
    WidgetTester tester,
  ) async {
    useDesktopWorkspace(tester);
    final FakeAdminTaskRepository repository = FakeAdminTaskRepository(
      actor: leadActor,
    );
    final AdminTaskFormController controller = AdminTaskFormController(
      repository: repository,
      actor: leadActor,
      now: DateTime.utc(2026, 9, 1),
    );
    addTearDown(controller.dispose);
    await _pumpPanel(tester, controller);

    expect(find.text('开始时间：2026.09.01 周二'), findsOneWidget);
    expect(find.text('截止时间：2026.09.01 周二'), findsOneWidget);

    await _openDate(tester, '开始时间：');
    expect(tester.testTextInput.isVisible, isFalse);
    await _cancelPicker(tester);
    expect(controller.draft.startAt, DateTime.utc(2026, 9, 1));
    expect(find.text('开始时间：2026.09.01 周二'), findsOneWidget);

    await _openDate(tester, '开始时间：');
    await _chooseDay(tester, 20);
    expect(controller.draft.startAt, DateTime.utc(2026, 9, 20));
    expect(find.text('开始时间：2026.09.20 周日'), findsOneWidget);
  });

  testWidgets('管理端编辑：选择日期保留既有业务时刻，取消不改原值', (WidgetTester tester) async {
    useDesktopWorkspace(tester);
    final TaskView task = sampleTask(
      id: 't1',
      startAt: DateTime.utc(2026, 9, 1, 9, 30),
      endAt: DateTime.utc(2026, 9, 15, 18),
    );
    final FakeAdminTaskRepository repository = FakeAdminTaskRepository(
      actor: leadActor,
      tasks: <TaskView>[task],
    );
    final AdminTaskFormController controller = AdminTaskFormController(
      repository: repository,
      actor: leadActor,
      task: task,
    );
    addTearDown(controller.dispose);
    await _pumpPanel(tester, controller);

    await _openDate(tester, '开始时间：');
    await _cancelPicker(tester);
    expect(controller.draft.startAt, DateTime.utc(2026, 9, 1, 9, 30));
    expect(controller.draft.endAt, DateTime.utc(2026, 9, 15, 18));

    await _openDate(tester, '开始时间：');
    await _chooseDay(tester, 20);
    expect(controller.draft.startAt, DateTime.utc(2026, 9, 20, 9, 30));
    expect(controller.draft.endAt, DateTime.utc(2026, 9, 15, 18));
  });

  testWidgets('管理端起止逆序仍由原校验拦下，改正后才创建', (WidgetTester tester) async {
    useDesktopWorkspace(tester);
    final FakeAdminTaskRepository repository = FakeAdminTaskRepository(
      actor: leadActor,
    );
    final AdminTaskFormController controller = AdminTaskFormController(
      repository: repository,
      actor: leadActor,
      now: DateTime.utc(2026, 9, 1),
    );
    addTearDown(controller.dispose);
    await _pumpPanel(tester, controller);

    await tester.enterText(
      find.widgetWithText(PaperTextField, '任务名称（必填）'),
      '日期校验任务',
    );
    await tester.pump();
    await _openDate(tester, '开始时间：');
    await _chooseDay(tester, 20);
    await _openDate(tester, '截止时间：');
    await _chooseDay(tester, 10);
    await tapVisible(tester, find.widgetWithText(PaperButton, '创建任务'));
    await pumpFrames(tester);

    expect(find.text('截止时间不能早于开始时间。'), findsOneWidget);
    expect(repository.calls.contains('create'), isFalse);

    await _openDate(tester, '截止时间：');
    await _chooseDay(tester, 21);
    await tapVisible(tester, find.widgetWithText(PaperButton, '创建任务'));
    await pumpFrames(tester);

    expect(repository.calls.contains('create'), isTrue);
    expect(repository.tasks.single.startAt, DateTime.utc(2026, 9, 20));
    expect(repository.tasks.single.endAt, DateTime.utc(2026, 9, 21));
  });

  testWidgets('管理端提交中日期入口不可再打开', (WidgetTester tester) async {
    useDesktopWorkspace(tester);
    final FakeAdminTaskRepository repository = FakeAdminTaskRepository(
      actor: leadActor,
    );
    final AdminTaskFormController controller = AdminTaskFormController(
      repository: repository,
      actor: leadActor,
      now: DateTime.utc(2026, 9, 1),
    );
    addTearDown(controller.dispose);
    await _pumpPanel(tester, controller);

    await tester.enterText(
      find.widgetWithText(PaperTextField, '任务名称（必填）'),
      '提交中的日期任务',
    );
    await tester.pump();
    final Completer<void> gate = Completer<void>();
    repository.gate = gate;
    final Future<bool> pending = controller.submit();
    await tester.pump();
    expect(controller.isSubmitting, isTrue);

    final DateTime before = controller.draft.startAt;
    await tester.tap(find.textContaining('开始时间：'));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(DatePickerDialog), findsNothing);
    expect(controller.draft.startAt, before);

    gate.complete();
    await pending;
    await tester.pump();
  });

  testWidgets('管理端选择器返回时已提交中，不再写 controller', (WidgetTester tester) async {
    useDesktopWorkspace(tester);
    final FakeAdminTaskRepository repository = FakeAdminTaskRepository(
      actor: leadActor,
    );
    final AdminTaskFormController controller = AdminTaskFormController(
      repository: repository,
      actor: leadActor,
      now: DateTime.utc(2026, 9, 1),
    );
    addTearDown(controller.dispose);
    await _pumpPanel(tester, controller);

    await tester.enterText(
      find.widgetWithText(PaperTextField, '任务名称（必填）'),
      '等待返回时提交',
    );
    await tester.pump();
    await _openDate(tester, '开始时间：');
    final DateTime before = controller.draft.startAt;

    final Completer<void> gate = Completer<void>();
    repository.gate = gate;
    final Future<bool> pending = controller.submit();
    await tester.pump();
    expect(controller.isSubmitting, isTrue);

    await _chooseDay(tester, 20);
    expect(controller.draft.startAt, before);

    gate.complete();
    await pending;
    await tester.pump();
  });
}
