import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/time/business_time.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/task_detail/task_detail_models.dart';
import 'package:pandora_actions/field/pages/field_task_create_page.dart';

import 'fakes.dart';

/// 创建页加入日期与时分入口后内容高于默认 600 高测试窗口；用高视口保证
/// 提交按钮与四个字段都在树且可点击，避免把滚动几何混进时间语义测试。
void _useTallViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// 时间选择器表盘（CustomPaint）的真实几何交互。
Finder _dial(WidgetTester tester) {
  final Finder dialog = find.byType(TimePickerDialog);
  final Finder paints = find.descendant(
    of: dialog,
    matching: find.byWidgetPredicate(
      (Widget widget) =>
          widget is CustomPaint &&
          '${widget.painter.runtimeType}'.contains('DialPainter'),
    ),
  );
  expect(paints, findsOneWidget);
  return paints;
}

double _labelRadius(WidgetTester tester) =>
    tester.getSize(_dial(tester)).shortestSide / 2 - 28;

Offset _dialPoint(
  WidgetTester tester, {
  required int value,
  required int count,
}) {
  final Rect rect = tester.getRect(_dial(tester));
  final double radius = _labelRadius(tester) - 4;
  final double theta =
      (math.pi / 2 - value / count * 2 * math.pi) % (2 * math.pi);
  return rect.center +
      Offset(radius * math.cos(theta), -radius * math.sin(theta));
}

/// 表盘小时 0..23 是双环：0..11 在外环，12..23 在内环。
Future<void> _tapHour(WidgetTester tester, int hour) async {
  final Rect rect = tester.getRect(_dial(tester));
  final double labelRadius = _labelRadius(tester);
  final double radius = hour >= 12 ? labelRadius - 28 + 4 : labelRadius - 4;
  final double theta = (math.pi / 2 - hour / 12 * 2 * math.pi) % (2 * math.pi);
  await tester.tapAt(
    rect.center + Offset(radius * math.cos(theta), -radius * math.sin(theta)),
  );
  await tester.pumpAndSettle();
}

Future<void> _tapMinute(WidgetTester tester, int minute) async {
  await tester.tapAt(_dialPoint(tester, value: minute, count: 60));
  await tester.pumpAndSettle();
}

/// 真实表盘的点按分钟会取整到 5 分钟；拖动可保留精确分钟。
Future<void> _dragMinute(WidgetTester tester, int minute) async {
  final Offset start = _dialPoint(tester, value: 0, count: 60);
  final Offset end = _dialPoint(tester, value: minute, count: 60);
  final TestGesture gesture = await tester.startGesture(start);
  await tester.pump();
  await gesture.moveTo(end);
  await tester.pump();
  await gesture.up();
  await tester.pumpAndSettle();
}

Future<void> _openTimeField(WidgetTester tester, Key key) async {
  final Finder field = find.byKey(key);
  await tester.ensureVisible(field);
  await tester.pumpAndSettle();
  await tester.tap(
    find.descendant(of: field, matching: find.byType(TextField)),
  );
  await tester.pumpAndSettle();
  final Finder dialog = find.byType(TimePickerDialog);
  expect(dialog, findsOneWidget);
  expect(
    find.descendant(of: dialog, matching: find.text('取消')),
    findsOneWidget,
  );
  expect(
    find.descendant(of: dialog, matching: find.text('确定')),
    findsOneWidget,
  );
  expect(find.text('Cancel'), findsNothing);
}

Future<void> _chooseTime(
  WidgetTester tester, {
  required int hour,
  required int minute,
  bool dragMinute = false,
}) async {
  await _tapHour(tester, hour);
  if (dragMinute) {
    await _dragMinute(tester, minute);
  } else {
    await _tapMinute(tester, minute);
  }
  final Finder dialog = find.byType(TimePickerDialog);
  await tester.tap(find.descendant(of: dialog, matching: find.text('确定')));
  await tester.pumpAndSettle();
}

Future<void> _cancelTime(WidgetTester tester) async {
  final Finder dialog = find.byType(TimePickerDialog);
  await tester.tap(find.descendant(of: dialog, matching: find.text('取消')));
  await tester.pumpAndSettle();
}

/// 创建页加入时分入口后内容超过默认 600 高视口；提交前滚动到可见区。
Future<void> _scrollToSubmit(WidgetTester tester) async {
  final Finder submit = find.byKey(const Key('task-create-submit'));
  await tester.ensureVisible(submit);
  await tester.pumpAndSettle();
}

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

Future<void> _openDateField(
  WidgetTester tester,
  Key key, {
  String monthLabel = '2026年9月',
}) async {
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
    find.descendant(of: dialog, matching: find.text(monthLabel)),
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
    _useTallViewport(tester);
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

    await _scrollToSubmit(tester);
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
    _useTallViewport(tester);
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
    await _scrollToSubmit(tester);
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
    _useTallViewport(tester);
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
    await _scrollToSubmit(tester);
    await tester.pump();
    await tester.tap(submit);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(repository.calls, contains('create'));
    // 日期选择只改日期：开始保留默认 00:00，截止保留默认 +1h 的 01:00。
    expect(repository.lastDraft?.startAt, DateTime.utc(2026, 9, 20));
    expect(repository.lastDraft?.deadline, DateTime.utc(2026, 9, 21, 1));
    expect(find.byKey(const Key('task-create-error')), findsNothing);
  });

  testWidgets('日期选择器不绕过起止顺序校验：逆序不发请求，改正后可提交', (tester) async {
    _useTallViewport(tester);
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
    await _scrollToSubmit(tester);
    await tester.pump();
    await tester.tap(submit);
    await tester.pumpAndSettle();

    expect(find.text('截止时间不能早于开始时间'), findsOneWidget);
    expect(repository.calls, isNot(contains('create')));

    await _openDateField(tester, const Key('task-create-deadline'));
    await _chooseDay(tester, 21);
    expect(find.text('截止时间不能早于开始时间'), findsNothing);

    await _scrollToSubmit(tester);
    await tester.pump();
    await tester.tap(submit);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(repository.calls, contains('create'));
    expect(repository.lastDraft?.startAt, DateTime.utc(2026, 9, 20));
    expect(repository.lastDraft?.deadline, DateTime.utc(2026, 9, 21, 1));
  });

  testWidgets('提交中日期字段禁用，点按不打开选择器', (tester) async {
    _useTallViewport(tester);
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
    await _scrollToSubmit(tester);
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

  testWidgets('newTask_usesDateAndTimePickers_andSubmitsSelectedMinutes', (
    WidgetTester tester,
  ) async {
    _useTallViewport(tester);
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
          initialDate: DateTime.utc(2026, 10, 22, 8),
        ),
      ),
    );

    expect(find.byType(PaperTimeField), findsNWidgets(2));
    expect(find.text('2026.10.22 周四'), findsNWidgets(2));
    expect(find.text('08:00'), findsOneWidget);
    expect(find.text('09:00'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('task-create-name')), '时分任务');

    // 日期选择只改日期：选完新日期后，原有 08:00 仍保留。
    await _openDateField(
      tester,
      const Key('task-create-start'),
      monthLabel: '2026年10月',
    );
    await _chooseDay(tester, 23);
    expect(find.text('2026.10.23 周五'), findsOneWidget);
    expect(find.text('08:00'), findsOneWidget);

    // 时分选择只改时刻：选完 14:30 后，日期仍是 10 月 23 日。
    await _openTimeField(tester, const Key('task-create-start-time'));
    await _chooseTime(tester, hour: 14, minute: 30);
    expect(find.text('14:30'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('task-create-start')),
        matching: find.text('2026.10.23 周五'),
      ),
      findsOneWidget,
    );
    // 开始日期/时分变化都不自动改写截止值。
    expect(
      find.descendant(
        of: find.byKey(const Key('task-create-deadline')),
        matching: find.text('2026.10.22 周四'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('task-create-deadline-time')),
        matching: find.text('09:00'),
      ),
      findsOneWidget,
    );

    await _openDateField(
      tester,
      const Key('task-create-deadline'),
      monthLabel: '2026年10月',
    );
    await _chooseDay(tester, 23);
    expect(find.text('2026.10.23 周五'), findsNWidgets(2));
    expect(find.text('09:00'), findsOneWidget);

    await _openTimeField(tester, const Key('task-create-deadline-time'));
    await _chooseTime(tester, hour: 16, minute: 0);
    expect(
      find.descendant(
        of: find.byKey(const Key('task-create-deadline-time')),
        matching: find.text('16:00'),
      ),
      findsOneWidget,
    );

    final Finder submit = find.byKey(const Key('task-create-submit'));
    await _scrollToSubmit(tester);
    await tester.pump();
    await tester.tap(submit);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(repository.calls, contains('create'));
    expect(repository.lastDraft?.startAt, DateTime.utc(2026, 10, 23, 14, 30));
    expect(repository.lastDraft?.deadline, DateTime.utc(2026, 10, 23, 16));
    expect(repository.lastDraft?.startAt.second, 0);
    expect(repository.lastDraft?.startAt.millisecond, 0);
    expect(repository.lastDraft?.startAt.microsecond, 0);
    expect(find.byKey(const Key('task-create-error')), findsNothing);
  });

  testWidgets('newTask_cancelDateOrTime_keepsDraft', (
    WidgetTester tester,
  ) async {
    _useTallViewport(tester);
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
          initialDate: DateTime.utc(2026, 10, 22, 8),
        ),
      ),
    );
    await tester.enterText(find.byKey(const Key('task-create-name')), '取消任务');

    await _openTimeField(tester, const Key('task-create-start-time'));
    await _chooseTime(tester, hour: 14, minute: 30);
    expect(find.text('14:30'), findsOneWidget);

    // 再次打开并改动表盘，但取消：不得发生半次写回。
    await _openTimeField(tester, const Key('task-create-start-time'));
    await _tapHour(tester, 16);
    await _tapMinute(tester, 5);
    await _cancelTime(tester);
    expect(find.text('14:30'), findsOneWidget);
    expect(find.text('16:05'), findsNothing);

    await _openDateField(
      tester,
      const Key('task-create-start'),
      monthLabel: '2026年10月',
    );
    await _chooseDay(tester, 23);
    expect(find.text('2026.10.23 周五'), findsOneWidget);

    // 日期选择器取消同样保留已选的 23 日与 14:30：先改选 24，再取消。
    await _openDateField(
      tester,
      const Key('task-create-start'),
      monthLabel: '2026年10月',
    );
    final Finder dateDialog = find.byType(DatePickerDialog);
    await tester.tap(
      find.descendant(of: dateDialog, matching: find.text('24')),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(of: dateDialog, matching: find.text('取消')),
    );
    await tester.pumpAndSettle();
    expect(find.text('2026.10.23 周五'), findsOneWidget);
    expect(find.text('2026.10.24 周六'), findsNothing);
    expect(find.text('14:30'), findsOneWidget);

    // 截止设为合法时刻后提交，草稿仍是从未被取消操作改写的开始值。
    await _openDateField(
      tester,
      const Key('task-create-deadline'),
      monthLabel: '2026年10月',
    );
    await _chooseDay(tester, 24);
    await _openTimeField(tester, const Key('task-create-deadline-time'));
    await _chooseTime(tester, hour: 16, minute: 0);

    final Finder submit = find.byKey(const Key('task-create-submit'));
    await _scrollToSubmit(tester);
    await tester.pump();
    await tester.tap(submit);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(repository.lastDraft?.startAt, DateTime.utc(2026, 10, 23, 14, 30));
    expect(repository.lastDraft?.deadline, DateTime.utc(2026, 10, 24, 16));
  });

  testWidgets('newTask_timeEntryIsReadOnly_andDisabledWhileSubmitting', (
    WidgetTester tester,
  ) async {
    _useTallViewport(tester);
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
          initialDate: DateTime.utc(2026, 10, 22, 8),
        ),
      ),
    );

    expect(find.byType(PaperTimeField), findsNWidgets(2));
    await _openTimeField(tester, const Key('task-create-start-time'));
    expect(tester.testTextInput.isVisible, isFalse);
    expect(
      tester
          .widget<TextField>(
            find.descendant(
              of: find.byKey(const Key('task-create-start-time')),
              matching: find.byType(TextField),
            ),
          )
          .readOnly,
      isTrue,
    );
    expect(
      find.descendant(
        of: find.byType(TimePickerDialog),
        matching: find.byType(TextField),
      ),
      findsNothing,
      reason: 'dialOnly 不提供可自由输入的时分文本字段',
    );
    final MaterialLocalizations localizations = MaterialLocalizations.of(
      tester.element(find.byType(TimePickerDialog)),
    );
    expect(
      find.byTooltip(localizations.inputTimeModeButtonLabel),
      findsNothing,
    );
    await _cancelTime(tester);

    await tester.enterText(
      find.byKey(const Key('task-create-name')),
      '提交中不可改时间',
    );
    final Finder submit = find.byKey(const Key('task-create-submit'));
    await _scrollToSubmit(tester);
    await tester.tap(submit);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));

    expect(repository.calls, contains('create'));
    final PaperTimeField startTime = tester.widget<PaperTimeField>(
      find.byKey(const Key('task-create-start-time')),
    );
    expect(startTime.enabled, isFalse);
    expect(
      tester
          .widget<TextField>(
            find.descendant(
              of: find.byKey(const Key('task-create-start-time')),
              matching: find.byType(TextField),
            ),
          )
          .enabled,
      isFalse,
    );

    final Finder startTimeField = find.byKey(
      const Key('task-create-start-time'),
    );
    await tester.ensureVisible(startTimeField);
    await tester.tap(
      find.descendant(of: startTimeField, matching: find.byType(TextField)),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(TimePickerDialog), findsNothing);
    await _openDateFieldExpectingNothing(
      tester,
      const Key('task-create-start'),
    );

    gate.complete();
    await tester.pump(const Duration(milliseconds: 300));
  });

  testWidgets('newTask_defaultStartRoundsUp_toNextHalfHourAcrossDay', (
    WidgetTester tester,
  ) async {
    _useTallViewport(tester);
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
          businessTime: BusinessTime.parseOffset('+08:00'),
          // UTC 15:50:30 = 业务墙钟 23:50:30；跨日取整到次日 00:00。
          clock: () => DateTime.utc(2026, 10, 22, 15, 50, 30),
        ),
      ),
    );

    expect(find.text('2026.10.23 周五'), findsNWidgets(2));
    expect(find.text('00:00'), findsOneWidget);
    expect(find.text('01:00'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('task-create-name')), '跨日默认值');

    final Finder submit = find.byKey(const Key('task-create-submit'));
    await _scrollToSubmit(tester);
    await tester.pump();
    await tester.tap(submit);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(repository.lastDraft?.startAt, DateTime.utc(2026, 10, 23));
    expect(repository.lastDraft?.deadline, DateTime.utc(2026, 10, 23, 1));
    expect(repository.lastDraft?.startAt.isUtc, isTrue);
    expect(repository.lastDraft?.startAt.second, 0);
    expect(repository.lastDraft?.startAt.millisecond, 0);
    expect(repository.lastDraft?.startAt.microsecond, 0);
  });

  testWidgets('newTask_rejectsReversedMinuteDeadline', (
    WidgetTester tester,
  ) async {
    _useTallViewport(tester);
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
          initialDate: DateTime.utc(2026, 10, 22, 10, 30),
        ),
      ),
    );
    await tester.enterText(find.byKey(const Key('task-create-name')), '分钟逆序');

    final Finder deadlineTime = find.byKey(
      const Key('task-create-deadline-time'),
    );
    final Finder startTime = find.byKey(const Key('task-create-start-time'));
    expect(
      find.descendant(of: startTime, matching: find.text('10:30')),
      findsOneWidget,
    );

    // 表盘点按只到 5 分钟；拖动可把截止精确选到 10:29。
    await _openTimeField(tester, const Key('task-create-deadline-time'));
    await _chooseTime(tester, hour: 10, minute: 29, dragMinute: true);
    expect(
      find.descendant(of: deadlineTime, matching: find.text('10:29')),
      findsOneWidget,
    );

    final Finder submit = find.byKey(const Key('task-create-submit'));
    await _scrollToSubmit(tester);
    await tester.pump();
    await tester.tap(submit);
    await tester.pumpAndSettle();

    expect(find.text('截止时间不能早于开始时间'), findsOneWidget);
    expect(repository.calls, isNot(contains('create')));

    // 相等时刻不是逆序：截止改到 10:30 后允许提交。
    await _openTimeField(tester, const Key('task-create-deadline-time'));
    await _chooseTime(tester, hour: 10, minute: 30);
    expect(find.text('截止时间不能早于开始时间'), findsNothing);
    expect(
      find.descendant(of: deadlineTime, matching: find.text('10:30')),
      findsOneWidget,
    );

    await _scrollToSubmit(tester);
    await tester.pump();
    await tester.tap(submit);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(repository.calls, contains('create'));
    expect(repository.lastDraft?.deadline, DateTime.utc(2026, 10, 22, 10, 30));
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
