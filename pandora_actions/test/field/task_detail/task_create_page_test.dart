import 'package:pandora_actions/field/features/task_detail/task_detail_repository.dart';

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/time/business_time.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import 'dart:convert';

import 'package:pandora_actions/field/features/customer/customer_models.dart';
import 'package:pandora_actions/field/features/task_detail/api/task_detail_api_repository.dart';
import 'package:pandora_actions/field/features/task_detail/task_detail_models.dart';
import 'package:pandora_actions/field/pages/field_task_create_page.dart';

import '../../api_field/support.dart';
import 'fakes.dart';

const Key _pickerKey = Key('paper-date-time-picker');
const Key _hourWheelKey = Key('paper-date-time-picker-hour');
const Key _minuteWheelKey = Key('paper-date-time-picker-minute');
const Key _confirmKey = Key('paper-date-time-picker-confirm');
const Key _cancelKey = Key('paper-date-time-picker-cancel');

/// 创建页有两个只读日期时间入口，内容高于默认 600 高测试窗口；用高视口
/// 保证提交按钮与字段都可点击，避免把页面滚动几何混进弹窗语义测试。
void _useTallViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Finder get _dialog => find.byKey(_pickerKey);

Finder _field(Key key) => find.byKey(key);

String _pickerDayKey(int year, int month, int day) =>
    'paper-date-time-picker-day-'
    '${year.toString().padLeft(4, '0')}-'
    '${month.toString().padLeft(2, '0')}-'
    '${day.toString().padLeft(2, '0')}';

Future<void> _openDateTimeField(
  WidgetTester tester,
  Key key, {
  required String title,
}) async {
  final Finder field = _field(key);
  await tester.ensureVisible(field);
  await tester.pumpAndSettle();
  await tester.tap(
    find.descendant(of: field, matching: find.byType(TextField)),
  );
  await tester.pumpAndSettle();

  expect(_dialog, findsOneWidget);
  expect(find.byType(DatePickerDialog), findsNothing);
  expect(find.byType(TimePickerDialog), findsNothing);
  expect(
    find.descendant(of: _dialog, matching: find.text(title)),
    findsOneWidget,
  );
  expect(
    find.descendant(of: _dialog, matching: find.byKey(_hourWheelKey)),
    findsOneWidget,
  );
  expect(
    find.descendant(of: _dialog, matching: find.byKey(_minuteWheelKey)),
    findsOneWidget,
  );
  expect(find.descendant(of: _dialog, matching: find.text('上午')), findsNothing);
  expect(find.descendant(of: _dialog, matching: find.text('下午')), findsNothing);
}

Future<void> _selectDay(
  WidgetTester tester, {
  required int year,
  required int month,
  required int day,
}) async {
  final Finder cell = find.byKey(Key(_pickerDayKey(year, month, day)));
  expect(cell, findsOneWidget);
  await tester.tap(cell);
  await tester.pumpAndSettle();
}

/// 时间轮当前行高亮、上下邻项露在 50px 视口内；点按上/下邻项区域每次改 1。
Future<void> _stepWheel(WidgetTester tester, Key key, int steps) async {
  expect(_dialog, findsOneWidget);
  for (int index = 0; index < steps.abs(); index++) {
    final Finder wheel = find.byKey(key);
    expect(wheel, findsOneWidget);
    final Rect rect = tester.getRect(wheel);
    final Offset point = Offset(
      rect.center.dx,
      steps > 0 ? rect.bottom - 4 : rect.top + 4,
    );
    await tester.tapAt(point);
    await tester.pumpAndSettle();
  }
}

Future<void> _confirmPicker(WidgetTester tester) async {
  await tester.tap(find.byKey(_confirmKey));
  await tester.pumpAndSettle();
  expect(_dialog, findsNothing);
}

Future<void> _cancelPicker(WidgetTester tester) async {
  await tester.tap(find.byKey(_cancelKey));
  await tester.pumpAndSettle();
  expect(_dialog, findsNothing);
}

Finder _fieldValue(Key key, String value) =>
    find.descendant(of: _field(key), matching: find.text(value));

String _pickerSummaryDate(int month, int day, String weekday) =>
    '$month月$day日$weekday';

Future<void> _scrollToSubmit(WidgetTester tester) async {
  final Finder submit = find.byKey(const Key('task-create-submit'));
  await tester.ensureVisible(submit);
  await tester.pumpAndSettle();
}

Future<void> _submit(WidgetTester tester) async {
  await _scrollToSubmit(tester);
  await tester.pump();
  await tester.tap(find.byKey(const Key('task-create-submit')));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

/// 创建任务必须至少一个关联人：从假目录里选第一位并确认。
///
/// 选择浮层里有搜索输入框，光标闪烁会让 `pumpAndSettle` 永不收敛；
/// 这里用定长帧推进代替。
Future<void> _pickAssignee(WidgetTester tester) async {
  final Finder add = find.text('添加关联人');
  await tester.ensureVisible(add);
  await tester.pump();
  await tester.tap(add);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump();
  await tester.tap(
    find.descendant(
      of: find.widgetWithText(ListTile, '李二'),
      matching: find.byType(Checkbox),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 200));
  await tester.tap(find.text('确认'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _pickCustomer(WidgetTester tester, String name) async {
  final Finder picker = find.byKey(const Key('task-create-customers-picker'));
  await tester.ensureVisible(picker);
  await tester.pumpAndSettle();
  await tester.tap(picker);
  await tester.pumpAndSettle();
  await tester.tap(find.text(name).last);
  await tester.pumpAndSettle();
  await tester.tap(find.text('确认'));
  await tester.pumpAndSettle();
}

Future<void> _pickTag(WidgetTester tester, int id) async {
  final Finder choose = find.byKey(const Key('task-create-tags-choose'));
  await tester.ensureVisible(choose);
  await tester.pumpAndSettle();
  await tester.tap(choose);
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(ValueKey<String>('task-create-tag-choice-$id')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('task-create-tags-confirm')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('普通创建人部门只读且随创建提交，不能选择负责人', (tester) async {
    _useTallViewport(tester);
    final repo = FakeTaskDetailRepository(view: buildView());
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: FieldTaskCreatePage(
          repository: repo,
          assigneeDirectory: FakeAssigneeDirectory(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('所属部门：研发部'), findsOneWidget);
    expect(find.byKey(const Key('task-create-department')), findsNothing);
    expect(find.text('选择负责人'), findsNothing);
    await tester.enterText(find.byKey(const Key('task-create-name')), '部门任务');
    await _pickAssignee(tester);
    await _submit(tester);
    await tester.pumpAndSettle();
    expect(repo.lastDraft?.departmentId, 10);
    expect(repo.calls.where((call) => call == 'create'), hasLength(1));
  });

  testWidgets('顶层创建人必须显式选择部门，不自动选择第一项', (tester) async {
    _useTallViewport(tester);
    final repo = FakeTaskDetailRepository(view: buildView())
      ..creationContext = const TaskCreationContext(
        chooseDepartment: true,
        departments: {10: '研发部', 20: '产品部'},
      );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: FieldTaskCreatePage(
          repository: repo,
          assigneeDirectory: FakeAssigneeDirectory(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('task-create-name')), '指定部门任务');
    await _pickAssignee(tester);
    await _submit(tester);
    await tester.pumpAndSettle();
    expect(repo.calls, isEmpty);
    expect(find.text('请选择所属部门'), findsOneWidget);
    final select = find.byKey(const Key('task-create-department'));
    await tester.ensureVisible(select);
    await tester.tap(select);
    await tester.pumpAndSettle();
    await tester.tap(find.text('产品部').last);
    await tester.pumpAndSettle();
    await _submit(tester);
    await tester.pumpAndSettle();
    expect(repo.lastDraft?.departmentId, 20);
    expect(repo.calls, ['create']);
  });

  testWidgets('无部门普通人员点击创建提示原文且保留草稿', (tester) async {
    _useTallViewport(tester);
    final repo = FakeTaskDetailRepository(view: buildView())
      ..creationContext = const TaskCreationContext(
        chooseDepartment: false,
        departments: {},
      );
    final customers = FakeCustomerCandidates();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: FieldTaskCreatePage(
          repository: repo,
          assigneeDirectory: FakeAssigneeDirectory(),
          tagRepository: FakeAnnotationRepository(),
          customerRepository: customers,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('所属部门：未分配'), findsOneWidget);
    expect(find.text('请先分配部门后再创建任务'), findsNothing);
    expect(find.byKey(const Key('task-create-department')), findsNothing);
    final button = tester.widget<PaperButton>(
      find.byKey(const Key('task-create-submit')),
    );
    expect(button.onPressed, isNotNull);

    await tester.enterText(find.byKey(const Key('task-create-name')), '不能提交');
    await tester.enterText(find.byKey(const Key('task-create-detail')), '保留详情');
    await _pickAssignee(tester);
    await _pickCustomer(tester, '星河科技');
    await _pickTag(tester, 1);
    await _submit(tester);

    expect(find.text('你现在不属于任何部门，不能创建任务'), findsOneWidget);
    expect(repo.calls, isEmpty);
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
      '不能提交',
    );
    expect(find.text('李二'), findsOneWidget);
    expect(find.text('重要'), findsOneWidget);
    expect(find.text('星河科技'), findsOneWidget);
    expect(find.byKey(const Key('task-create-department')), findsNothing);
  });

  testWidgets('部门读取中只禁用创建且不显示无部门原文', (tester) async {
    _useTallViewport(tester);
    final gate = Completer<void>();
    final repo = FakeTaskDetailRepository(view: buildView())
      ..creationContextGate = gate;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: FieldTaskCreatePage(
          repository: repo,
          assigneeDirectory: FakeAssigneeDirectory(),
        ),
      ),
    );
    await tester.pump();

    expect(
      find.byKey(const Key('task-create-context-loading')),
      findsOneWidget,
    );
    expect(find.text('正在读取所属部门……'), findsOneWidget);
    expect(find.text('你现在不属于任何部门，不能创建任务'), findsNothing);
    expect(find.text('请先分配部门后再创建任务'), findsNothing);
    expect(
      tester
          .widget<PaperButton>(find.byKey(const Key('task-create-submit')))
          .onPressed,
      isNull,
    );

    gate.complete();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('task-create-context-loading')), findsNothing);
    expect(find.text('所属部门：研发部'), findsOneWidget);
    expect(
      tester
          .widget<PaperButton>(find.byKey(const Key('task-create-submit')))
          .onPressed,
      isNotNull,
    );
  });

  testWidgets('部门读取失败提供重试且点击不提示无部门', (tester) async {
    _useTallViewport(tester);
    final repo = FakeTaskDetailRepository(view: buildView())
      ..creationContextFailure = TaskDetailFailure.unavailable;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: FieldTaskCreatePage(
          repository: repo,
          assigneeDirectory: FakeAssigneeDirectory(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('task-create-context-error')), findsOneWidget);
    expect(find.text('重新读取所属部门'), findsOneWidget);
    expect(find.text('你现在不属于任何部门，不能创建任务'), findsNothing);
    expect(
      tester
          .widget<PaperButton>(find.byKey(const Key('task-create-submit')))
          .onPressed,
      isNotNull,
    );

    await tester.enterText(find.byKey(const Key('task-create-name')), '读取失败草稿');
    await _submit(tester);
    expect(find.text('所属部门读取失败，请重试。'), findsWidgets);
    expect(repo.calls, isEmpty);
    expect(find.text('你现在不属于任何部门，不能创建任务'), findsNothing);

    repo.creationContextFailure = null;
    await tester.tap(find.text('重新读取所属部门'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('task-create-context-error')), findsNothing);
    expect(find.text('所属部门：研发部'), findsOneWidget);
  });

  testWidgets('部门字段错误显示并保留草稿', (tester) async {
    _useTallViewport(tester);
    final repo = FakeTaskDetailRepository(view: buildView());
    repo.failAction['create'] = const TaskDetailFailure(
      TaskDetailFailureKind.validation,
      message: '部门已失效',
      fieldErrors: <TaskDraftField, String>{
        TaskDraftField.department: '部门已失效，请刷新',
      },
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: FieldTaskCreatePage(
          repository: repo,
          assigneeDirectory: FakeAssigneeDirectory(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('task-create-name')), '部门错误草稿');
    await _pickAssignee(tester);
    await _submit(tester);

    expect(repo.calls, contains('create'));
    expect(
      find.byKey(const Key('task-create-department-error')),
      findsOneWidget,
    );
    expect(find.text('部门已失效，请刷新'), findsOneWidget);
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
      '部门错误草稿',
    );
  });

  testWidgets('创建与关联人候选不调用旧归属接口', (tester) async {
    _useTallViewport(tester);
    Map<String, Object?> user(int id, String name) => <String, Object?>{
      'userId': id,
      'username': 'u$id',
      'realName': name,
      'position': '员工',
      'status': 'ENABLED',
      'department': <String, Object?>{'deptId': 10, 'deptName': '研发部'},
    };
    final harness = FieldApiTestHarness((request) async {
      if (request.url.path == '/api/users/42') {
        return jsonResponse(user(42, '本人'));
      }
      if (request.url.path == '/api/users/8') {
        return jsonResponse(user(8, '李二'));
      }
      if (request.url.path == '/api/tasks' && request.method == 'POST') {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        expect(body.containsKey('responsibleUserId'), isFalse);
        for (final key in <String>[
          'responsible_user_id',
          'creatorId',
          'deptId',
          'teamId',
        ]) {
          expect(body.containsKey(key), isFalse);
        }
        return jsonResponse({
          'task': <String, Object?>{
            'id': 55,
            'name': '新契约任务',
            'detail': null,
            'status': 'IN_PROGRESS',
            'creatorId': 42,
            'responsibleUserId': 42,
            'departmentId': 10,
            'startTime': '2026-10-01T01:00:00.000Z',
            'endTime': '2026-10-08T10:00:00.000Z',
            'assigneeIds': <int>[8],
          },
        });
      }
      fail('unexpected request: ${request.method} ${request.url}');
    });
    addTearDown(harness.dispose);
    final directory = FakeAssigneeDirectory()
      ..people = const <TaskPerson>[TaskPerson(id: '8', name: '李二')];
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: FieldTaskCreatePage(
          repository: TaskDetailApiRepository(await harness.build()),
          assigneeDirectory: directory,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('task-create-name')), '新契约任务');
    await _pickAssignee(tester);
    await _submit(tester);

    expect(find.text('选择负责人'), findsNothing);
    expect(find.text('所属部门：研发部'), findsOneWidget);
    for (final request in harness.requests) {
      expect(request.url.path, startsWith('/api/'));
      expect(request.url.path, isNot('/api/user-departments'));
      expect(request.url.path, isNot('/api/teams'));
      expect(
        request.url.path.startsWith('/api/users/') &&
            request.url.path.endsWith('/teams'),
        isFalse,
      );
      expect(
        request.url.path.startsWith('/api/teams/') ||
            request.url.path.startsWith('/api/user-departments/'),
        isFalse,
      );
    }
    expect(
      harness.requests.where((request) => request.url.path == '/api/tasks'),
      hasLength(1),
    );
  });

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
    await _pickAssignee(tester);

    await _submit(tester);

    expect(repository.calls, contains('create'));
    expect(repository.lastDraft?.name, '新任务');
    expect(repository.lastDraft?.detail, '创建详情');
    expect(repository.lastDraft?.assignees, hasLength(1));
    expect(created?.id, isNotEmpty);
    expect(find.byKey(const Key('task-create-error')), findsNothing);
  });

  testWidgets('未选择关联人时创建被拦下，不发请求并提示必填', (tester) async {
    _useTallViewport(tester);
    final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
      view: buildView(),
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

    await tester.enterText(find.byKey(const Key('task-create-name')), '没有关联人');
    await _submit(tester);

    expect(repository.calls, isNot(contains('create')));
    expect(
      find.byKey(const Key('task-create-assignees-error')),
      findsOneWidget,
    );
    expect(find.text('请至少选择一个关联人'), findsOneWidget);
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
    await _pickAssignee(tester);
    await _submit(tester);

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

  testWidgets('newTask_integratedDialog_selectionIsScopedPerField', (
    tester,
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
          initialDate: DateTime.utc(2026, 9, 10),
        ),
      ),
    );

    expect(
      _fieldValue(const Key('task-create-start'), '2026.09.10 周四 00:00'),
      findsOneWidget,
    );
    expect(
      _fieldValue(const Key('task-create-deadline'), '2026.09.10 周四 01:00'),
      findsOneWidget,
    );
    await tester.enterText(find.byKey(const Key('task-create-name')), '日期任务');

    await _openDateTimeField(
      tester,
      const Key('task-create-start'),
      title: '开始日期与时间',
    );
    expect(
      find.descendant(
        of: _dialog,
        matching: find.text(_pickerSummaryDate(9, 10, '周四')),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: _dialog, matching: find.text('2026年9月')),
      findsOneWidget,
    );
    // 只读入口与选择器都不提供自由文本键盘。
    expect(tester.testTextInput.isVisible, isFalse);
    expect(
      tester
          .widget<TextField>(
            find.descendant(
              of: _field(const Key('task-create-start')),
              matching: find.byType(TextField),
            ),
          )
          .readOnly,
      isTrue,
    );
    expect(
      find.descendant(of: _dialog, matching: find.byType(TextField)),
      findsNothing,
    );

    await _selectDay(tester, year: 2026, month: 9, day: 20);
    expect(
      find.descendant(
        of: _dialog,
        matching: find.text(_pickerSummaryDate(9, 20, '周日')),
      ),
      findsOneWidget,
    );
    await _cancelPicker(tester);
    // 取消整次选择：日期与时间都不变，不发生半次写回。
    expect(
      _fieldValue(const Key('task-create-start'), '2026.09.10 周四 00:00'),
      findsOneWidget,
    );

    await _openDateTimeField(
      tester,
      const Key('task-create-start'),
      title: '开始日期与时间',
    );
    await _selectDay(tester, year: 2026, month: 9, day: 20);
    await _confirmPicker(tester);
    expect(
      _fieldValue(const Key('task-create-start'), '2026.09.20 周日 00:00'),
      findsOneWidget,
    );
    // 只更新开始字段，截止字段不受影响。
    expect(
      _fieldValue(const Key('task-create-deadline'), '2026.09.10 周四 01:00'),
      findsOneWidget,
    );

    await _openDateTimeField(
      tester,
      const Key('task-create-deadline'),
      title: '截止日期与时间',
    );
    await _selectDay(tester, year: 2026, month: 9, day: 21);
    await _confirmPicker(tester);
    expect(
      _fieldValue(const Key('task-create-deadline'), '2026.09.21 周一 01:00'),
      findsOneWidget,
    );

    await _pickAssignee(tester);
    await _submit(tester);
    expect(repository.calls, contains('create'));
    expect(repository.lastDraft?.startAt, DateTime.utc(2026, 9, 20));
    expect(repository.lastDraft?.deadline, DateTime.utc(2026, 9, 21, 1));
  });

  testWidgets('日期与时间选择器不绕过起止顺序校验：逆序不发请求，改正后可提交', (tester) async {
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
    await _openDateTimeField(
      tester,
      const Key('task-create-start'),
      title: '开始日期与时间',
    );
    await _selectDay(tester, year: 2026, month: 9, day: 20);
    await _confirmPicker(tester);
    await _pickAssignee(tester);

    await _scrollToSubmit(tester);
    await tester.pump();
    await tester.tap(find.byKey(const Key('task-create-submit')));
    await tester.pumpAndSettle();

    expect(find.text('截止时间不能早于开始时间'), findsOneWidget);
    expect(repository.calls, isNot(contains('create')));

    await _openDateTimeField(
      tester,
      const Key('task-create-deadline'),
      title: '截止日期与时间',
    );
    await _selectDay(tester, year: 2026, month: 9, day: 21);
    await _confirmPicker(tester);
    expect(find.text('截止时间不能早于开始时间'), findsNothing);

    await _submit(tester);
    expect(repository.calls, contains('create'));
    expect(repository.lastDraft?.startAt, DateTime.utc(2026, 9, 20));
    expect(repository.lastDraft?.deadline, DateTime.utc(2026, 9, 21, 1));
  });

  testWidgets('newTask_usesDateAndTimePickers_andSubmitsSelectedMinutes', (
    tester,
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

    expect(
      _fieldValue(const Key('task-create-start'), '2026.10.22 周四 08:00'),
      findsOneWidget,
    );
    expect(
      _fieldValue(const Key('task-create-deadline'), '2026.10.22 周四 09:00'),
      findsOneWidget,
    );
    await tester.enterText(find.byKey(const Key('task-create-name')), '时分任务');

    await _openDateTimeField(
      tester,
      const Key('task-create-start'),
      title: '开始日期与时间',
    );
    expect(
      find.descendant(
        of: _dialog,
        matching: find.text(_pickerSummaryDate(10, 22, '周四')),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: _dialog, matching: find.text('08:00')),
      findsOneWidget,
    );
    await _selectDay(tester, year: 2026, month: 10, day: 23);
    await _stepWheel(tester, _hourWheelKey, 6);
    await _stepWheel(tester, _minuteWheelKey, 30);
    expect(
      find.descendant(
        of: _dialog,
        matching: find.text(_pickerSummaryDate(10, 23, '周五')),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: _dialog, matching: find.text('14:30')),
      findsOneWidget,
    );
    await _confirmPicker(tester);
    expect(
      _fieldValue(const Key('task-create-start'), '2026.10.23 周五 14:30'),
      findsOneWidget,
    );
    // 开始日期/时分变化都不自动改写截止值。
    expect(
      _fieldValue(const Key('task-create-deadline'), '2026.10.22 周四 09:00'),
      findsOneWidget,
    );

    await _openDateTimeField(
      tester,
      const Key('task-create-deadline'),
      title: '截止日期与时间',
    );
    await _selectDay(tester, year: 2026, month: 10, day: 23);
    await _stepWheel(tester, _hourWheelKey, 7);
    await _confirmPicker(tester);
    expect(
      _fieldValue(const Key('task-create-deadline'), '2026.10.23 周五 16:00'),
      findsOneWidget,
    );

    await _pickAssignee(tester);
    await _submit(tester);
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

    await _openDateTimeField(
      tester,
      const Key('task-create-start'),
      title: '开始日期与时间',
    );
    await _selectDay(tester, year: 2026, month: 10, day: 23);
    await _stepWheel(tester, _hourWheelKey, 6);
    await _stepWheel(tester, _minuteWheelKey, 30);
    expect(
      find.descendant(
        of: _dialog,
        matching: find.text(_pickerSummaryDate(10, 23, '周五')),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: _dialog, matching: find.text('14:30')),
      findsOneWidget,
    );
    await _cancelPicker(tester);

    // 取消的是整次日期+时分选择，草稿没有任何半边写回。
    expect(
      _fieldValue(const Key('task-create-start'), '2026.10.22 周四 08:00'),
      findsOneWidget,
    );
    expect(
      _fieldValue(const Key('task-create-deadline'), '2026.10.22 周四 09:00'),
      findsOneWidget,
    );
    expect(repository.calls, isNot(contains('create')));

    // 再次打开从已提交草稿开始，不残留被取消的临时选择。
    await _openDateTimeField(
      tester,
      const Key('task-create-start'),
      title: '开始日期与时间',
    );
    expect(
      find.descendant(
        of: _dialog,
        matching: find.text(_pickerSummaryDate(10, 22, '周四')),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: _dialog, matching: find.text('08:00')),
      findsOneWidget,
    );
    await _cancelPicker(tester);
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

    await _openDateTimeField(
      tester,
      const Key('task-create-start'),
      title: '开始日期与时间',
    );
    expect(tester.testTextInput.isVisible, isFalse);
    expect(
      find.descendant(of: _dialog, matching: find.byType(TextField)),
      findsNothing,
    );
    // 小时轮与分钟轮同时存在，不使用会遮挡字段的独立表盘对话框。
    expect(
      find.descendant(of: _dialog, matching: find.text('小时')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: _dialog, matching: find.text('分钟')),
      findsOneWidget,
    );
    await _cancelPicker(tester);

    await tester.enterText(
      find.byKey(const Key('task-create-name')),
      '提交中不可改时间',
    );
    await _pickAssignee(tester);
    await _scrollToSubmit(tester);
    await tester.tap(find.byKey(const Key('task-create-submit')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));

    expect(repository.calls, contains('create'));
    final Finder start = _field(const Key('task-create-start'));
    expect(
      tester
          .widget<TextField>(
            find.descendant(of: start, matching: find.byType(TextField)),
          )
          .enabled,
      isFalse,
    );
    await tester.ensureVisible(start);
    await tester.tap(
      find.descendant(of: start, matching: find.byType(TextField)),
      warnIfMissed: false,
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(_dialog, findsNothing);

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

    expect(
      _fieldValue(const Key('task-create-start'), '2026.10.23 周五 00:00'),
      findsOneWidget,
    );
    expect(
      _fieldValue(const Key('task-create-deadline'), '2026.10.23 周五 01:00'),
      findsOneWidget,
    );
    await tester.enterText(find.byKey(const Key('task-create-name')), '跨日默认值');

    await _pickAssignee(tester);
    await _submit(tester);
    expect(repository.lastDraft?.startAt, DateTime.utc(2026, 10, 23));
    expect(repository.lastDraft?.deadline, DateTime.utc(2026, 10, 23, 1));
    expect(repository.lastDraft?.startAt.isUtc, isTrue);
    expect(repository.lastDraft?.startAt.second, 0);
    expect(repository.lastDraft?.startAt.millisecond, 0);
    expect(repository.lastDraft?.startAt.microsecond, 0);
  });

  testWidgets('newTask_rejectsReversedMinuteDeadline', (tester) async {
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

    await _openDateTimeField(
      tester,
      const Key('task-create-deadline'),
      title: '截止日期与时间',
    );
    expect(
      find.descendant(of: _dialog, matching: find.text('11:30')),
      findsOneWidget,
    );
    // 分钟轮按 1 分钟粒度直接选到 10:29；不经过表盘的 5 分钟取整。
    await _stepWheel(tester, _hourWheelKey, -1);
    await _stepWheel(tester, _minuteWheelKey, -1);
    expect(
      find.descendant(of: _dialog, matching: find.text('10:29')),
      findsOneWidget,
    );
    await _confirmPicker(tester);
    expect(
      _fieldValue(const Key('task-create-deadline'), '2026.10.22 周四 10:29'),
      findsOneWidget,
    );

    await _pickAssignee(tester);
    await _submit(tester);
    expect(find.text('截止时间不能早于开始时间'), findsOneWidget);
    expect(repository.calls, isNot(contains('create')));

    // 相等时刻不是逆序：截止改到 10:30 后允许提交。
    await _openDateTimeField(
      tester,
      const Key('task-create-deadline'),
      title: '截止日期与时间',
    );
    await _stepWheel(tester, _minuteWheelKey, 1);
    await _confirmPicker(tester);
    expect(find.text('截止时间不能早于开始时间'), findsNothing);
    expect(
      _fieldValue(const Key('task-create-deadline'), '2026.10.22 周四 10:30'),
      findsOneWidget,
    );

    await _submit(tester);
    expect(repository.calls, contains('create'));
    expect(repository.lastDraft?.deadline, DateTime.utc(2026, 10, 22, 10, 30));
  });

  testWidgets('零候选客户仍可创建', (tester) async {
    _useTallViewport(tester);
    final repo = FakeTaskDetailRepository(view: buildView());
    final customers = FakeCustomerCandidates(customers: const <CustomerView>[]);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: FieldTaskCreatePage(
          repository: repo,
          assigneeDirectory: FakeAssigneeDirectory(),
          customerRepository: customers,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('task-create-customers-empty')),
      findsOneWidget,
    );
    expect(find.text('暂无可选客户'), findsOneWidget);
    await tester.tap(find.byKey(const Key('task-create-customers-picker')));
    await tester.pumpAndSettle();
    expect(find.text('暂无可选客户'), findsWidgets);
    await tester.tap(
      find.descendant(of: find.byType(AlertDialog), matching: find.text('取消')),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('task-create-name')), '无客户任务');
    await _pickAssignee(tester);
    await _submit(tester);
    expect(repo.calls, contains('create'));
    expect(repo.lastDraft?.customerIds, isEmpty);
  });

  testWidgets('创始人客户候选不出现全量客户', (tester) async {
    _useTallViewport(tester);
    final repo = FakeTaskDetailRepository(view: buildView())
      ..creationContext = const TaskCreationContext(
        chooseDepartment: true,
        departments: {10: '研发部', 20: '产品部'},
      );
    final customers = FakeCustomerCandidates(
      customers: const <CustomerView>[
        CustomerView(id: 4, name: '本人授权客户', type: CustomerType.enterprise),
      ],
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: FieldTaskCreatePage(
          repository: repo,
          assigneeDirectory: FakeAssigneeDirectory(),
          customerRepository: customers,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('task-create-customers-picker')));
    await tester.pumpAndSettle();
    expect(find.text('本人授权客户'), findsOneWidget);
    expect(find.text('全量客户'), findsNothing);
    await tester.tap(
      find.descendant(of: find.byType(AlertDialog), matching: find.text('取消')),
    );
    await tester.pumpAndSettle();
  });

  testWidgets('多选客户随创建请求一次提交', (tester) async {
    _useTallViewport(tester);
    final repo = FakeTaskDetailRepository(view: buildView());
    final customers = FakeCustomerCandidates();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: FieldTaskCreatePage(
          repository: repo,
          assigneeDirectory: FakeAssigneeDirectory(),
          customerRepository: customers,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('task-create-name')), '多选客户任务');
    await _pickAssignee(tester);
    await _pickCustomer(tester, '星河科技');
    await _pickCustomer(tester, '林记');

    expect(find.text('星河科技'), findsOneWidget);
    expect(find.text('林记'), findsOneWidget);
    expect(find.text('企业'), findsOneWidget);
    expect(find.text('普通'), findsOneWidget);
    await _submit(tester);
    expect(repo.calls, ['create']);
    expect(repo.lastDraft?.customerIds, <int>[4, 5]);
  });

  testWidgets('客户授权撤销时整单失败保留草稿', (tester) async {
    _useTallViewport(tester);
    final repo = FakeTaskDetailRepository(view: buildView());
    repo.failAction['create'] = const TaskDetailFailure(
      TaskDetailFailureKind.validation,
      message: '所选客户已失去授权',
      fieldErrors: <TaskDraftField, String>{
        TaskDraftField.customers: '所选客户已失去授权',
      },
    );
    final customers = FakeCustomerCandidates();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: FieldTaskCreatePage(
          repository: repo,
          assigneeDirectory: FakeAssigneeDirectory(),
          tagRepository: FakeAnnotationRepository(),
          customerRepository: customers,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('task-create-name')), '客户撤销草稿');
    await tester.enterText(
      find.byKey(const Key('task-create-detail')),
      '详情不能丢',
    );
    await _pickAssignee(tester);
    await _pickCustomer(tester, '星河科技');
    await _pickTag(tester, 1);
    await _submit(tester);

    expect(repo.calls, ['create']);
    expect(
      find.byKey(const Key('task-create-customers-field-error')),
      findsOneWidget,
    );
    expect(find.text('所选客户已失去授权'), findsWidgets);
    expect(find.text('星河科技'), findsOneWidget);
    expect(find.text('李二'), findsOneWidget);
    expect(find.text('重要'), findsOneWidget);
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
      '客户撤销草稿',
    );
    expect(
      tester
          .widget<TextField>(
            find.descendant(
              of: find.byKey(const Key('task-create-detail')),
              matching: find.byType(TextField),
            ),
          )
          .controller
          ?.text,
      '详情不能丢',
    );
  });

  testWidgets('客户候选失败仍可无客户创建', (tester) async {
    _useTallViewport(tester);
    final repo = FakeTaskDetailRepository(view: buildView());
    final customers = FakeCustomerCandidates()..fail = true;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: FieldTaskCreatePage(
          repository: repo,
          assigneeDirectory: FakeAssigneeDirectory(),
          customerRepository: customers,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('task-create-customers-error-state')),
      findsOneWidget,
    );
    expect(find.text('客户候选读取失败，仍可不选客户创建。'), findsOneWidget);
    expect(find.byKey(const Key('task-create-customers-empty')), findsNothing);

    customers.fail = false;
    await tester.tap(find.byKey(const Key('task-create-customers-retry')));
    await tester.pumpAndSettle();
    expect(find.text('星河科技'), findsNothing);

    await tester.enterText(find.byKey(const Key('task-create-name')), '候选失败任务');
    await _pickAssignee(tester);
    await _submit(tester);
    expect(repo.calls, ['create']);
    expect(repo.lastDraft?.customerIds, isEmpty);
  });

  // ── 全天任务（feat-work-all-day） ─────────────────────────────

  Future<void> toggleAllDay(WidgetTester tester) async {
    final Finder field = find.byKey(const Key('task-create-all-day'));
    await tester.ensureVisible(field);
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(of: field, matching: find.byType(Checkbox)),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openDateField(WidgetTester tester, Key key) async {
    final Finder field = _field(key);
    await tester.ensureVisible(field);
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(of: field, matching: find.byType(TextField)),
    );
    await tester.pumpAndSettle();
    // 全天入口只开日粒度选择器，不再打开整合的日期时间弹窗。
    expect(find.byType(DatePickerDialog), findsOneWidget);
    expect(_dialog, findsNothing);
  }

  Future<void> chooseDateDay(WidgetTester tester, int day) async {
    final Finder dialog = find.byType(DatePickerDialog);
    final Finder cell = find.descendant(
      of: dialog,
      matching: find.text('$day'),
    );
    expect(cell, findsOneWidget);
    await tester.tap(cell);
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: dialog, matching: find.text('确定')));
    await tester.pumpAndSettle();
    expect(find.byType(DatePickerDialog), findsNothing);
  }

  Future<FakeTaskDetailRepository> pumpCreatePage(WidgetTester tester) async {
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
          initialDate: DateTime.utc(2026, 10, 22, 10, 0),
        ),
      ),
    );
    return repository;
  }

  testWidgets('全天任务：勾选后只显示日期，入口只开日期选择器', (tester) async {
    await pumpCreatePage(tester);
    await tester.enterText(find.byKey(const Key('task-create-name')), '全天任务');

    await toggleAllDay(tester);

    expect(find.byType(PaperDateField), findsNWidgets(2));
    expect(find.byType(PaperDateTimeField), findsNothing);
    expect(
      _fieldValue(const Key('task-create-start'), '2026.10.22 周四'),
      findsOneWidget,
    );
    expect(
      _fieldValue(const Key('task-create-deadline'), '2026.10.22 周四'),
      findsOneWidget,
    );
    // 不再出现时分。
    expect(
      _fieldValue(const Key('task-create-start'), '2026.10.22 周四 10:00'),
      findsNothing,
    );
    expect(find.text('开始日期'), findsOneWidget);
    expect(find.text('截止日期'), findsOneWidget);

    await openDateField(tester, const Key('task-create-start'));
  });

  testWidgets('全天任务：勾选后提交带 allDay=true 且时刻与勾选前一致', (tester) async {
    final FakeTaskDetailRepository repository = await pumpCreatePage(tester);
    await tester.enterText(find.byKey(const Key('task-create-name')), '全天任务');

    await toggleAllDay(tester);
    await _pickAssignee(tester);
    await _submit(tester);

    expect(repository.calls, contains('create'));
    expect(repository.lastDraft?.allDay, isTrue);
    // 时间戳不变：勾选只改入口与展示，不清零也不归整草稿。
    expect(repository.lastDraft?.startAt, DateTime.utc(2026, 10, 22, 10, 0));
    expect(repository.lastDraft?.deadline, DateTime.utc(2026, 10, 22, 11, 0));
  });

  testWidgets('全天任务：勾选再取消后时间戳不变，提交 allDay=false', (tester) async {
    final FakeTaskDetailRepository repository = await pumpCreatePage(tester);
    await tester.enterText(find.byKey(const Key('task-create-name')), '改回非全天');

    await toggleAllDay(tester);
    await toggleAllDay(tester);

    expect(find.byType(PaperDateTimeField), findsNWidgets(2));
    expect(find.byType(PaperDateField), findsNothing);
    expect(
      _fieldValue(const Key('task-create-start'), '2026.10.22 周四 10:00'),
      findsOneWidget,
    );

    await _pickAssignee(tester);
    await _submit(tester);

    expect(repository.lastDraft?.allDay, isFalse);
    expect(repository.lastDraft?.startAt, DateTime.utc(2026, 10, 22, 10, 0));
    expect(repository.lastDraft?.deadline, DateTime.utc(2026, 10, 22, 11, 0));
  });

  testWidgets('全天任务按日期校验：同日不同时分合法，结束日更早被拦', (tester) async {
    final FakeTaskDetailRepository repository = await pumpCreatePage(tester);
    await tester.enterText(find.byKey(const Key('task-create-name')), '全天校验');

    await toggleAllDay(tester);

    // 把截止日改到前一天：草稿保留 11:00，但按日期比较已构成逆序。
    await openDateField(tester, const Key('task-create-deadline'));
    await chooseDateDay(tester, 21);
    expect(
      _fieldValue(const Key('task-create-deadline'), '2026.10.21 周三'),
      findsOneWidget,
    );

    await _pickAssignee(tester);
    await _submit(tester);
    expect(find.text('截止日期不能早于开始日期'), findsOneWidget);
    expect(repository.calls, isNot(contains('create')));

    // 改回同一天：同日不同时分不算逆序，允许提交。
    await openDateField(tester, const Key('task-create-deadline'));
    await chooseDateDay(tester, 22);
    expect(find.text('截止日期不能早于开始日期'), findsNothing);

    await _submit(tester);
    expect(repository.calls, contains('create'));
    expect(repository.lastDraft?.allDay, isTrue);
    expect(repository.lastDraft?.deadline, DateTime.utc(2026, 10, 22, 11, 0));
  });
}
