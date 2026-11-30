import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/api/field_data_sources.dart';
import 'package:pandora_actions/field/features/annotations/annotation_repository.dart';
import 'package:pandora_actions/field/features/annotations/annotation_sections.dart';
import 'package:pandora_actions/field/features/customer/customer_models.dart';
import 'package:pandora_actions/field/features/customer/customer_repository.dart';
import 'package:pandora_actions/field/features/customer/customer_route_pages.dart';
import 'package:pandora_actions/field/features/task_detail/task_detail_body.dart';
import 'package:pandora_actions/field/features/task_detail/task_detail_controller.dart';
import 'package:pandora_actions/field/features/task_detail/task_detail_models.dart';
import 'package:pandora_actions/field/navigation/field_page_dependencies.dart';

import '../people_entry_support.dart';
import 'fakes.dart';

/// 任务详情页内评论与共享标签的真实页面行为：
/// - 已关闭任务仍可评论，评论没有删除入口；
/// - 评论读取失败只影响评论区，任务正文与编辑草稿都保留；
/// - 标签保存只走标记接口，首标签着色，状态取服务端返回；
/// - 标记失败不丢任务编辑草稿。
void main() {
  Future<void> pumpDetail(
    WidgetTester tester, {
    required FakeTaskDetailRepository tasks,
    required _TaskAnnotations annotations,
    CustomerRepository? customers,
  }) async {
    tester.view.physicalSize = const Size(1000, 2800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final FieldDataSources base = FieldDataSources.fromApi(NoCallFieldApi());
    final FieldDataSources sources = FieldDataSources(
      homeRepository: base.homeRepository,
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
      MaterialApp(
        theme: AppTheme.light(),
        home: FieldPageDependenciesScope(
          dependencies: FieldPageDependencies(dataSources: sources),
          child: CustomerRepositoryScope(
            repository: customers,
            child: TaskDetailBody(
              taskId: '1',
              repository: tasks,
              assigneeDirectory: FakeAssigneeDirectory(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('已关闭任务客户读取失权后仍可评论且无评论删除入口', (tester) async {
    final tasks = FakeTaskDetailRepository(
      view: buildView(
        id: '1',
        name: '已关闭任务',
        status: TaskStatus.closed,
        completedAt: DateTime(2026, 9, 20),
      ),
    );
    final annotations = _TaskAnnotations(canEdit: false)
      ..rows = <TargetComment>[
        TargetComment(
          id: 1,
          body: '同事已确认',
          author: '同事',
          createdAt: DateTime.utc(2026, 9, 20),
        ),
      ];
    final customers = _DeniedCustomers();
    await pumpDetail(
      tester,
      tasks: tasks,
      annotations: annotations,
      customers: customers,
    );

    expect(customers.requests, 1);
    expect(find.text('重试读取客户'), findsOneWidget);
    expect(find.text('编辑任务'), findsNothing, reason: '已关闭任务没有一般编辑入口');
    expect(find.text('选择标签'), findsNothing, reason: '已关闭任务标签只展示');
    expect(find.text('同事已确认'), findsOneWidget);

    final commentSection = find.byType(CommentSection);
    expect(
      find.descendant(of: commentSection, matching: find.textContaining('删除')),
      findsNothing,
    );
    final input = find.descendant(
      of: commentSection,
      matching: find.byType(TextField),
    );
    expect(tester.widget<TextField>(input).enabled, isTrue);
    await tester.enterText(input, '关闭后补充的评论');
    await tester.pump();
    await tester.ensureVisible(find.text('发表评论'));
    await tester.tap(find.text('发表评论'));
    await tester.pumpAndSettle();

    expect(annotations.publishCalls, 1);
    expect(find.text('关闭后补充的评论'), findsOneWidget);
    expect(
      find.descendant(of: commentSection, matching: find.textContaining('删除')),
      findsNothing,
    );
    expect(find.text('删除任务'), findsNothing, reason: '已完成任务没有独立删除入口');
    expect(tester.takeException(), isNull);
  });

  testWidgets('评论读取失败只影响评论区，任务正文与未提交的编辑草稿都保留', (tester) async {
    final tasks = FakeTaskDetailRepository(
      view: buildView(id: '1', status: TaskStatus.rejected),
    );
    final annotations = _TaskAnnotations();
    await pumpDetail(tester, tasks: tasks, annotations: annotations);

    await tester.tap(find.text('修改并重新提交'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('task-resubmit-name')),
      '编辑中的任务名称',
    );
    await tester.pump();

    final commentSection = find.byType(CommentSection);
    final input = find.descendant(
      of: commentSection,
      matching: find.byType(TextField),
    );
    await tester.ensureVisible(input);
    await tester.enterText(input, '还没有提交的评论');
    await tester.pump();

    annotations.failComments = true;
    await tester.ensureVisible(find.text('刷新评论'));
    await tester.tap(find.text('刷新评论'));
    await tester.pumpAndSettle();

    expect(find.text('当前操作未完成，请稍后重试。'), findsOneWidget);
    expect(find.text('刷新评论'), findsOneWidget);
    expect(find.text('整理季度任务台账'), findsWidgets);
    expect(find.text('编辑中的任务名称'), findsWidgets);
    expect(find.text('还没有提交的评论'), findsOneWidget);
    expect(find.text('提交'), findsOneWidget, reason: '任务仍保持在编辑态');
    expect(tasks.calls, <String>['load'], reason: '评论失败不得触发任务写入');
    expect(tester.takeException(), isNull);
  });

  test('遮挡期间的刷新只登记待刷新，恢复可见后自动补读一次', () async {
    final tasks = FakeTaskDetailRepository(
      view: _taggedView(status: TaskStatus.ongoing),
    );
    final controller = TaskDetailController(taskId: '1', repository: tasks);
    addTearDown(controller.dispose);
    await controller.ensureLoaded();
    expect(tasks.loadCount, 1);

    controller.setVisible(false);
    await controller.refresh();
    expect(tasks.loadCount, 1, reason: '遮挡时不得偷发请求');

    tasks.view = _taggedView(
      status: TaskStatus.pendingReview,
      tagColorHex: '#FF0000',
    );
    controller.setVisible(true);
    await controller.ensureLoaded();

    expect(tasks.loadCount, 2, reason: '恢复可见后只消化一次待刷新');
    expect(controller.view?.tagColorHex, '#FF0000');
    expect(controller.view?.status, TaskStatus.pendingReview);
  });

  testWidgets('连续添加两个标签只调用标记接口，首标签着色并按服务端状态呈现', (tester) async {
    final tasks = FakeTaskDetailRepository(
      view: _taggedView(status: TaskStatus.ongoing),
    );
    final annotations = _TaskAnnotations();
    annotations.onMark = (TagLabel tag, bool add) {
      if (!add) return;
      tasks.view = _taggedView(
        status: annotations.selectedTags.length > 1
            ? TaskStatus.pendingReview
            : TaskStatus.ongoing,
        tagColorHex: annotations.selectedTags.first.hex,
      );
    };
    await pumpDetail(tester, tasks: tasks, annotations: annotations);

    expect(find.text('暂无标签'), findsOneWidget);
    await tester.ensureVisible(find.text('选择标签'));
    await tester.tap(find.text('选择标签'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, '重要'));
    await tester.pumpAndSettle();
    await _waitForTaskLoads(tester, tasks, 2);
    await tester.ensureVisible(find.text('选择标签'));
    await tester.tap(find.text('选择标签'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, '设计'));
    await tester.pumpAndSettle();
    await _waitForTaskLoads(tester, tasks, 3);

    expect(annotations.markCalls, 2);
    expect(annotations.selectedTags.map((TagLabel tag) => tag.id), <int>[1, 2]);
    expect(tasks.view.tagColorHex, '#FF0000', reason: 'fake 返回给页面的首标签颜色必须是红色');
    final Finder nameCards = find.ancestor(
      of: find.byWidgetPredicate(
        (Widget widget) => widget is OverflowText && widget.text == '标签任务',
      ),
      matching: find.byType(PaperCard),
    );
    expect(nameCards, findsOneWidget, reason: '任务名称卡必须唯一');
    final PaperCard nameCard = tester.widget<PaperCard>(nameCards);
    expect(nameCard.color, AppColors.light.tagTint('#FF0000'));
    expect(find.text('待审核'), findsWidgets, reason: '状态必须取服务端刷新结果');
    expect(find.text('标签任务详情'), findsOneWidget);
    expect(tasks.lastDraft, isNull, reason: '标签保存不得提交任务内容或关联人');
    expect(
      tasks.calls.where(
        (String call) =>
            call == 'edit' || call == 'resubmit' || call == 'assignees',
      ),
      isEmpty,
    );
    expect(
      tasks.calls.where((String call) => call == 'load').length,
      greaterThanOrEqualTo(3),
      reason: '首取加至少两次自动刷新',
    );
    expect(tasks.calls.toSet(), <String>{
      'load',
    }, reason: '标签保存只允许任务重新读取，不得调用内容/关联人/删除等端点');
    expect(tester.takeException(), isNull);
  });

  testWidgets('标签标记失败保留任务编辑草稿', (tester) async {
    final tasks = FakeTaskDetailRepository(
      view: _taggedView(status: TaskStatus.ongoing),
    );
    final annotations = _TaskAnnotations()..failMark = true;
    await pumpDetail(tester, tasks: tasks, annotations: annotations);

    await tester.tap(find.text('编辑任务'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('task-resubmit-name')),
      '标签失败时的草稿',
    );
    await tester.pump();

    await tester.ensureVisible(find.text('选择标签'));
    await tester.tap(find.text('选择标签'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, '重要'));
    await tester.pumpAndSettle();

    expect(annotations.markCalls, 1);
    expect(find.text('当前操作未完成，请稍后重试。'), findsOneWidget);
    expect(find.text('标签失败时的草稿'), findsWidgets);
    expect(find.text('提交'), findsOneWidget);
    expect(tasks.calls, <String>['load'], reason: '标记失败不得提交任务内容或关联人');
    expect(tasks.lastDraft, isNull);
    expect(tester.takeException(), isNull);
  });
}

class _DeniedCustomers implements CustomerRepository {
  int requests = 0;

  @override
  Future<CustomerPage<CustomerView>> listTaskCustomers(
    int taskId, {
    required int page,
    required int size,
  }) async {
    requests++;
    throw AppFailure.forbidden();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _waitForTaskLoads(
  WidgetTester tester,
  FakeTaskDetailRepository tasks,
  int count,
) async {
  for (var i = 0; i < 100; i++) {
    if (tasks.calls.where((String call) => call == 'load').length >= count) {
      break;
    }
    await tester.pump(const Duration(milliseconds: 20));
  }
  expect(
    tasks.calls.where((String call) => call == 'load').length,
    greaterThanOrEqualTo(count),
    reason: '标签保存后应自动完成第 $count 次任务读取，不靠测试手工刷新',
  );
  await tester.pumpAndSettle();
}

TaskDetailView _taggedView({required TaskStatus status, String? tagColorHex}) =>
    TaskDetailView(
      id: '1',
      name: '标签任务',
      status: status,
      detail: '标签任务详情',
      startAt: DateTime(2026, 9, 1),
      deadline: DateTime(2026, 9, 15),
      creator: const TaskPerson(id: 'u1', name: '张一'),
      assignees: const <TaskPerson>[
        TaskPerson(id: 'u2', name: '李二'),
        TaskPerson(id: 'u3', name: '王三'),
      ],
      viewerRole: TaskViewerRole.responsible,
      tagColorHex: tagColorHex,
    );

class _TaskAnnotations implements AnnotationRepository {
  _TaskAnnotations({this.canEdit = true});

  bool canEdit;
  bool failComments = false;
  bool failMark = false;
  int publishCalls = 0;
  int markCalls = 0;
  void Function(TagLabel tag, bool add)? onMark;

  final List<TagLabel> catalog = const <TagLabel>[
    TagLabel(1, '重要', '#FF0000'),
    TagLabel(2, '设计', '#00AA00'),
  ];
  List<TagLabel> selectedTags = <TagLabel>[];
  List<TargetComment> rows = <TargetComment>[];

  @override
  Future<AnnotationPage<TagLabel>> tags(int page) async =>
      AnnotationPage<TagLabel>(catalog, true);

  @override
  Future<AnnotationPage<TargetComment>> comments(
    AnnotationTarget type,
    int id,
    int page,
  ) async {
    if (failComments) throw StateError('comments failed');
    return AnnotationPage<TargetComment>(rows, true);
  }

  @override
  Future<TargetComment> publish(
    AnnotationTarget type,
    int id,
    String body,
  ) async {
    publishCalls++;
    final TargetComment row = TargetComment(
      id: rows.length + 1,
      body: body,
      author: '本人',
      createdAt: DateTime.utc(2026, 10, 22),
    );
    rows = <TargetComment>[...rows, row];
    return row;
  }

  @override
  Future<List<TagLabel>> selected(AnnotationTarget type, int id) async =>
      List<TagLabel>.unmodifiable(selectedTags);

  @override
  Future<bool> editable(AnnotationTarget type, int id) async => canEdit;

  @override
  Future<List<TagLabel>> mark(
    AnnotationTarget type,
    int id,
    int tag,
    bool add,
  ) async {
    markCalls++;
    if (failMark) throw StateError('mark failed');
    final TagLabel label = catalog.firstWhere(
      (TagLabel item) => item.id == tag,
    );
    if (add) {
      if (!selectedTags.any((TagLabel item) => item.id == tag)) {
        selectedTags = <TagLabel>[...selectedTags, label];
      }
    } else {
      selectedTags = selectedTags
          .where((TagLabel item) => item.id != tag)
          .toList(growable: false);
    }
    onMark?.call(label, add);
    return List<TagLabel>.unmodifiable(selectedTags);
  }

  @override
  Future<TagLabel> saveTag(int? id, String name, String hex) =>
      throw UnimplementedError();

  @override
  Future<void> deleteTag(int id) => throw UnimplementedError();
}
