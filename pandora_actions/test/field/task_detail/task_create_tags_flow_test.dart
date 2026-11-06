import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pandora_actions/core/runtime/runtime_scope.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/api/field_data_sources.dart';
import 'package:pandora_actions/field/features/annotations/annotation_repository.dart';
import 'package:pandora_actions/field/features/annotations/annotation_sections.dart'
    show tagColor;
import 'package:pandora_actions/field/features/task_detail/task_detail_models.dart';
import 'package:pandora_actions/field/field_app.dart';
import 'package:pandora_actions/field/navigation/field_routes.dart';
import 'package:pandora_actions/field/pages/field_home_page.dart';
import 'package:pandora_actions/field/pages/field_task_create_page.dart';
import 'package:pandora_actions/field/pages/field_task_detail_page.dart';

import '../home/home_audit_support.dart' show readyHomeRepository;
import '../navigation/support/field_auth_harness.dart';
import '../people_entry_support.dart';
import 'fakes.dart';

/// 新建任务初始标签的真实装配：
/// - 创建成功后由生产路由直接进入任务详情；
/// - 初始标签只随创建请求提交一次，不再补发普通标记接口；
/// - 创建被拒绝时只创建一次，表单与已选标签保留。

/// 创建任务必须至少一个关联人：从假目录里选第一位并确认。
Future<void> pickAssignee(WidgetTester tester) async {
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
  testWidgets('新建任务带初始标签创建成功后直接进入详情且不补发标记请求', (tester) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final runtime = await FieldAuthHarness.signedInRuntime();
    addTearDown(runtime.dispose);
    final tasks = FakeTaskDetailRepository(
      view: buildView(id: '60', name: '带标签任务', status: TaskStatus.ongoing),
    );
    final annotations = _CreateTagsAnnotations();
    final FieldDataSources base = FieldDataSources.fromApi(NoCallFieldApi());
    final sources = FieldDataSources(
      homeRepository: readyHomeRepository(),
      taskOverviewRepository: base.taskOverviewRepository,
      calendarRepository: base.calendarRepository,
      journalRepository: base.journalRepository,
      personalTopTasksRepository: base.personalTopTasksRepository,
      taskDetailRepository: tasks,
      assigneeDirectory: FakeAssigneeDirectory(),
      aiRepository: base.aiRepository,
      profileRepository: base.profileRepository,
      annotationRepository: annotations,
    );

    await tester.pumpWidget(
      RuntimeScope(
        handle: runtime,
        child: FieldApp(dataSources: sources),
      ),
    );
    await pumpFrames(tester, frames: 20);
    final router = GoRouter.of(tester.element(find.byType(FieldHomePage)));
    router.go(FieldRoutes.taskCreate);
    await pumpFrames(tester, frames: 12);
    expect(find.byType(FieldTaskCreatePage), findsOneWidget);

    await tester.enterText(find.byKey(const Key('task-create-name')), '带标签任务');
    final choose = find.byKey(const Key('task-create-tags-choose'));
    await tester.ensureVisible(choose);
    await tester.pump();
    await tester.tap(choose);
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey<String>('task-create-tag-choice-1')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('task-create-tags-confirm')));
    await tester.pumpAndSettle();

    final InputChip selectedChip = tester.widget<InputChip>(
      find.byKey(const ValueKey<String>('task-create-tag-selected-1')),
    );
    final CircleAvatar avatar = selectedChip.avatar! as CircleAvatar;
    expect(avatar.backgroundColor, tagColor(_CreateTagsAnnotations.tag.hex));
    expect(find.text('重要'), findsOneWidget);

    await tester.ensureVisible(choose);
    await tester.tap(choose);
    await tester.pumpAndSettle();
    final Finder pickerDialog = find.byType(AlertDialog);
    expect(pickerDialog, findsOneWidget);
    expect(
      find.descendant(of: pickerDialog, matching: find.text('选择标签')),
      findsOneWidget,
    );
    await tester.tap(
      find.descendant(of: pickerDialog, matching: find.text('取消')),
    );
    await tester.pumpAndSettle();

    await pickAssignee(tester);
    final submit = find.byKey(const Key('task-create-submit'));
    await tester.ensureVisible(submit);
    await tester.pump();
    await tester.tap(submit);
    await pumpFrames(tester, frames: 24);

    expect(find.byType(FieldTaskDetailPage), findsOneWidget);
    expect(
      GoRouter.of(tester.element(find.byType(FieldTaskDetailPage)))
          .state
          .uri
          .path,
      '/task/60',
    );
    expect(find.text('带标签任务'), findsWidgets);
    expect(tasks.calls.where((String call) => call == 'create').length, 1);
    expect(tasks.lastDraft?.initialTags, <TagLabel>[
      _CreateTagsAnnotations.tag,
    ]);
    expect(annotations.markCalls, 0, reason: '不得在创建后补发普通标记请求');
    expect(annotations.tagsCalls, greaterThanOrEqualTo(1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('初始标签创建失败只创建一次且保留表单与标签', (tester) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final tasks =
        FakeTaskDetailRepository(
            view: buildView(id: '60', status: TaskStatus.ongoing),
          )
          ..failAction['create'] = const TaskDetailFailure(
            TaskDetailFailureKind.validation,
            message: '初始标签无效',
            fieldErrors: <TaskDraftField, String>{
              TaskDraftField.initialTags: '初始标签不存在或已停用',
            },
          );
    final annotations = _CreateTagsAnnotations();
    TaskDetailView? created;
    await tester.pumpWidget(
      MaterialApp(
        home: FieldTaskCreatePage(
          repository: tasks,
          assigneeDirectory: FakeAssigneeDirectory(),
          tagRepository: annotations,
          onBack: () {},
          onCreated: (TaskDetailView view) => created = view,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('task-create-name')), '失败任务');
    final choose = find.byKey(const Key('task-create-tags-choose'));
    await tester.ensureVisible(choose);
    await tester.tap(choose);
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey<String>('task-create-tag-choice-1')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('task-create-tags-confirm')));
    await tester.pumpAndSettle();
    await pickAssignee(tester);
    final submit = find.byKey(const Key('task-create-submit'));
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();

    expect(created, isNull, reason: '创建失败不得进入详情');
    expect(tasks.calls.where((String call) => call == 'create').length, 1);
    expect(find.text('初始标签不存在或已停用'), findsOneWidget);
    expect(find.text('失败任务'), findsOneWidget);
    expect(find.textContaining('创建成功'), findsNothing);
    expect(
      find.byKey(const ValueKey<String>('task-create-tag-selected-1')),
      findsOneWidget,
    );
    await tester.pump(const Duration(seconds: 1));
    expect(tasks.calls.where((String call) => call == 'create').length, 1);
    expect(annotations.markCalls, 0);
    expect(tester.takeException(), isNull);
  });
}

class _CreateTagsAnnotations implements AnnotationRepository {
  static const TagLabel tag = TagLabel(1, '重要', '#FF0000');
  int tagsCalls = 0;
  int markCalls = 0;

  @override
  Future<AnnotationPage<TagLabel>> tags(int page) async {
    tagsCalls++;
    return const AnnotationPage<TagLabel>(<TagLabel>[tag], true);
  }

  @override
  Future<List<TagLabel>> selected(AnnotationTarget type, int id) async =>
      const <TagLabel>[];

  @override
  Future<bool> editable(AnnotationTarget type, int id) async => false;

  @override
  Future<AnnotationPage<TargetComment>> comments(
    AnnotationTarget type,
    int id,
    int page,
  ) async => const AnnotationPage<TargetComment>(<TargetComment>[], true);

  @override
  Future<TargetComment> publish(AnnotationTarget type, int id, String body) =>
      throw UnimplementedError();

  @override
  Future<List<TagLabel>> mark(
    AnnotationTarget type,
    int id,
    int tag,
    bool add,
  ) async {
    markCalls++;
    return const <TagLabel>[];
  }

  @override
  Future<TagLabel> saveTag(int? id, String name, String hex) =>
      throw UnimplementedError();

  @override
  Future<void> deleteTag(int id) => throw UnimplementedError();
}
