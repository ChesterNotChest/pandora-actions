import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/annotations/annotation_repository.dart';
import 'package:pandora_actions/field/features/task_detail/task_detail_models.dart';
import 'package:pandora_actions/field/pages/field_task_create_page.dart';

import 'fakes.dart';

const TagLabel _important = TagLabel(1, '重要', '#FF0000');
const TagLabel _design = TagLabel(2, '设计', '#00AA00');

void _useTallViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> _pumpPage(
  WidgetTester tester, {
  required FakeTaskDetailRepository tasks,
  required FakeAnnotationRepository annotations,
  ValueChanged<TaskDetailView>? onCreated,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      home: FieldTaskCreatePage(
        repository: tasks,
        assigneeDirectory: FakeAssigneeDirectory(),
        tagRepository: annotations,
        onBack: () {},
        onCreated: onCreated ?? (_) {},
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _openPicker(WidgetTester tester) async {
  final Finder choose = find.byKey(const Key('task-create-tags-choose'));
  await tester.ensureVisible(choose);
  await tester.pumpAndSettle();
  await tester.tap(choose);
  await tester.pumpAndSettle();
}

Future<void> _selectTag(WidgetTester tester, int id) async {
  await tester.tap(find.byKey(ValueKey<String>('task-create-tag-choice-$id')));
  await tester.pumpAndSettle();
}

Future<void> _confirmPicker(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('task-create-tags-confirm')));
  await tester.pumpAndSettle();
}

Future<void> _submit(WidgetTester tester) async {
  final Finder submit = find.byKey(const Key('task-create-submit'));
  await tester.ensureVisible(submit);
  await tester.pumpAndSettle();
  await tester.tap(submit);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

/// 创建任务必须至少一个关联人：从假目录里选第一位并确认。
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
      of: find.widgetWithText(PaperCheckboxField, '李二'),
      matching: find.byType(Checkbox),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 200));
  await tester.tap(find.text('确认'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  testWidgets('newTask_exposesExistingTagEntryAndShowsSelection', (
    tester,
  ) async {
    _useTallViewport(tester);
    final FakeTaskDetailRepository tasks = FakeTaskDetailRepository(
      view: buildView(status: TaskStatus.ongoing),
    );
    final FakeAnnotationRepository annotations = FakeAnnotationRepository();
    await _pumpPage(tester, tasks: tasks, annotations: annotations);

    expect(find.byKey(const Key('task-create-tags')), findsOneWidget);
    expect(find.text('标签'), findsOneWidget);
    expect(find.text('未选择标签'), findsOneWidget);

    await _openPicker(tester);
    expect(find.text('选择标签'), findsOneWidget);
    expect(find.text('重要'), findsOneWidget);
    expect(find.text('设计'), findsOneWidget);
    await _selectTag(tester, _important.id);
    await _selectTag(tester, _design.id);
    await _confirmPicker(tester);

    expect(
      find.byKey(const ValueKey<String>('task-create-tag-selected-1')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('task-create-tag-selected-2')),
      findsOneWidget,
    );
    expect(find.text('重要'), findsOneWidget);
    expect(find.text('设计'), findsOneWidget);
    expect(find.text('未选择标签'), findsNothing);
  });

  testWidgets('newTask_tagPickerOnlySelectsExistingTags', (tester) async {
    _useTallViewport(tester);
    final FakeAnnotationRepository annotations = FakeAnnotationRepository();
    await _pumpPage(
      tester,
      tasks: FakeTaskDetailRepository(view: buildView()),
      annotations: annotations,
    );

    await _openPicker(tester);
    expect(find.text('新建标签'), findsNothing);
    expect(find.text('保存标签'), findsNothing);
    expect(find.text('删除标签'), findsNothing);
    expect(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      ),
      findsNothing,
    );
  });

  testWidgets('newTask_createSendsSelectedInitialTagsOnce', (tester) async {
    _useTallViewport(tester);
    final FakeTaskDetailRepository tasks = FakeTaskDetailRepository(
      view: buildView(status: TaskStatus.ongoing),
    );
    final FakeAnnotationRepository annotations = FakeAnnotationRepository();
    TaskDetailView? created;
    await _pumpPage(
      tester,
      tasks: tasks,
      annotations: annotations,
      onCreated: (TaskDetailView view) => created = view,
    );

    await tester.enterText(find.byKey(const Key('task-create-name')), '带标签任务');
    await _openPicker(tester);
    await _selectTag(tester, _design.id);
    await _selectTag(tester, _important.id);
    await _confirmPicker(tester);
    await _pickAssignee(tester);
    await _submit(tester);

    expect(tasks.calls.where((String call) => call == 'create').length, 1);
    expect(tasks.lastDraft?.initialTags, <TagLabel>[_design, _important]);
    expect(created?.id, isNotEmpty);
    expect(find.byKey(const Key('task-create-error')), findsNothing);
  });

  testWidgets('newTask_tagCatalogFailureCanRetryAndCreateWithoutTags', (
    tester,
  ) async {
    _useTallViewport(tester);
    final FakeTaskDetailRepository tasks = FakeTaskDetailRepository(
      view: buildView(status: TaskStatus.ongoing),
    );
    final FakeAnnotationRepository annotations = FakeAnnotationRepository();
    annotations.tagsFailure = StateError('tags unavailable');
    await _pumpPage(tester, tasks: tasks, annotations: annotations);

    expect(find.text('当前操作未完成，请稍后重试。'), findsOneWidget);
    expect(find.byKey(const Key('task-create-tags-retry')), findsOneWidget);
    expect(find.byKey(const Key('task-create-tags-choose')), findsNothing);

    annotations.tagsFailure = null;
    await tester.tap(find.byKey(const Key('task-create-tags-retry')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('task-create-tags-choose')), findsOneWidget);

    await tester.enterText(find.byKey(const Key('task-create-name')), '无标签任务');
    await _pickAssignee(tester);
    await _submit(tester);
    expect(tasks.calls, contains('create'));
    expect(tasks.lastDraft?.initialTags, isEmpty);
  });

  testWidgets('newTask_createFailureKeepsSelectedTagsAndFieldError', (
    tester,
  ) async {
    _useTallViewport(tester);
    final FakeTaskDetailRepository tasks = FakeTaskDetailRepository(
      view: buildView(status: TaskStatus.ongoing),
    );
    tasks.failAction['create'] = const TaskDetailFailure(
      TaskDetailFailureKind.validation,
      message: '初始标签无效',
      fieldErrors: <TaskDraftField, String>{
        TaskDraftField.initialTags: '初始标签不存在或已停用',
      },
    );
    final FakeAnnotationRepository annotations = FakeAnnotationRepository();
    await _pumpPage(tester, tasks: tasks, annotations: annotations);

    await tester.enterText(find.byKey(const Key('task-create-name')), '失败任务');
    await _openPicker(tester);
    await _selectTag(tester, _important.id);
    await _confirmPicker(tester);
    await _pickAssignee(tester);
    await _submit(tester);
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey<String>('task-create-tag-selected-1')),
      findsOneWidget,
    );
    expect(find.text('初始标签不存在或已停用'), findsOneWidget);
    expect(find.byKey(const Key('task-create-error')), findsOneWidget);
    expect(find.text('失败任务'), findsOneWidget);
  });

  testWidgets('newTask_tagCatalogReadsThroughEleventhPage', (tester) async {
    _useTallViewport(tester);
    final FakeTaskDetailRepository tasks = FakeTaskDetailRepository(
      view: buildView(status: TaskStatus.ongoing),
    );
    final FakeAnnotationRepository annotations = FakeAnnotationRepository();
    annotations.pages = <AnnotationPage<TagLabel>>[
      for (int index = 0; index < 11; index++)
        AnnotationPage<TagLabel>(<TagLabel>[
          TagLabel(100 + index, '第${index + 1}页标签', '#00AA00'),
        ], index == 10),
    ];
    await _pumpPage(tester, tasks: tasks, annotations: annotations);

    expect(
      annotations.requestedPages,
      List<int>.generate(11, (int index) => index),
      reason: '必须读到第 11 页的 last=true，不能停在固定 10 页',
    );

    await _openPicker(tester);
    final Finder eleventh = find.byKey(
      const ValueKey<String>('task-create-tag-choice-110'),
    );
    await tester.scrollUntilVisible(
      eleventh,
      120,
      scrollable: find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.pumpAndSettle();
    expect(eleventh, findsOneWidget);
    await tester.tap(eleventh);
    await tester.pumpAndSettle();
    await _confirmPicker(tester);

    expect(
      find.byKey(const ValueKey<String>('task-create-tag-selected-110')),
      findsOneWidget,
    );
    expect(find.text('第11页标签'), findsOneWidget);
  });

  testWidgets('newTask_emptyPageWithMoreStopsAndShowsRetry', (tester) async {
    _useTallViewport(tester);
    final FakeAnnotationRepository annotations = FakeAnnotationRepository();
    annotations.pages = <AnnotationPage<TagLabel>>[
      const AnnotationPage<TagLabel>(<TagLabel>[
        TagLabel(1, '第一页标签', '#00AA00'),
      ], false),
      const AnnotationPage<TagLabel>(<TagLabel>[], false),
    ];
    await _pumpPage(
      tester,
      tasks: FakeTaskDetailRepository(view: buildView()),
      annotations: annotations,
    );

    expect(annotations.requestedPages, <int>[0, 1]);
    expect(find.text('标签目录分页异常，请重试。'), findsOneWidget);
    expect(find.byKey(const Key('task-create-tags-retry')), findsOneWidget);
    expect(find.byKey(const Key('task-create-tags-choose')), findsNothing);

    annotations.pages = <AnnotationPage<TagLabel>>[
      const AnnotationPage<TagLabel>(<TagLabel>[
        TagLabel(2, '重试成功标签', '#00AA00'),
      ], true),
    ];
    annotations.requestedPages.clear();
    await tester.tap(find.byKey(const Key('task-create-tags-retry')));
    await tester.pumpAndSettle();

    expect(annotations.requestedPages, <int>[0]);
    expect(find.byKey(const Key('task-create-tags-choose')), findsOneWidget);
    expect(find.byKey(const Key('task-create-tags-retry')), findsNothing);
  });

  testWidgets('newTask_submittingDisablesTagChanges', (tester) async {
    _useTallViewport(tester);
    final FakeTaskDetailRepository tasks = FakeTaskDetailRepository(
      view: buildView(status: TaskStatus.ongoing),
    );
    final FakeAnnotationRepository annotations = FakeAnnotationRepository();
    await _pumpPage(tester, tasks: tasks, annotations: annotations);

    await tester.enterText(find.byKey(const Key('task-create-name')), '提交中任务');
    await _openPicker(tester);
    await _selectTag(tester, _important.id);
    await _confirmPicker(tester);
    await _pickAssignee(tester);

    tasks.actionGate = Completer<void>();
    await _submit(tester);

    final TextButton choose = tester.widget<TextButton>(
      find.byKey(const Key('task-create-tags-choose')),
    );
    expect(choose.onPressed, isNull);
    final InputChip chip = tester.widget<InputChip>(
      find.byKey(const ValueKey<String>('task-create-tag-selected-1')),
    );
    expect(chip.onDeleted, isNull);

    tasks.actionGate!.complete();
    tasks.actionGate = null;
    await tester.pumpAndSettle();
  });
}
