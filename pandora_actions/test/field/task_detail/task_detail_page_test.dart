import 'package:pandora_actions/core/people_lookup/people_lookup_repository.dart';

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/api/field_data_sources.dart';
import 'package:pandora_actions/field/features/annotations/annotation_repository.dart';
import 'package:pandora_actions/field/features/annotations/annotation_sections.dart';
import 'package:pandora_actions/field/features/task_detail/task_detail_body.dart';
import 'package:pandora_actions/field/features/task_detail/task_detail_models.dart';
import 'package:pandora_actions/field/features/task_detail/task_detail_repository.dart';
import 'package:pandora_actions/field/navigation/field_page_dependencies.dart';
import 'package:pandora_actions/field/navigation/field_page_visibility.dart';
import 'package:pandora_actions/field/pages/field_task_detail_page.dart';

import '../people_entry_support.dart';
import 'fakes.dart';

/// 按字段标签定位输入框（PaperTextField 的 label 是字段的可访问名称）。
Finder fieldWithLabel(String label) =>
    find.ancestor(of: find.text(label), matching: find.byType(TextFormField));

/// 让 SnackBar 的自动关闭计时器走完，避免测试结束时留下未完成的计时器。
Future<void> drainSnackBar(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 5));
  await tester.pumpAndSettle();
}

/// 标签胶囊使用 Text.rich，按纯文本匹配其内容。
Finder _textContaining(String text) => find.byWidgetPredicate((Widget widget) {
  if (widget is! Text) return false;
  final String plain = widget.data ?? widget.textSpan?.toPlainText() ?? '';
  return plain.contains(text);
});

Future<void> _stepTimeWheel(WidgetTester tester, String part, int steps) async {
  final rect = tester.getRect(find.byKey(Key('paper-date-time-picker-$part')));
  for (int i = 0; i < steps.abs(); i++) {
    await tester.tapAt(
      Offset(rect.center.dx, steps > 0 ? rect.bottom - 4 : rect.top + 4),
    );
    await tester.pumpAndSettle();
  }
}

Future<void> _chooseDay(WidgetTester tester, int day) async {
  final Finder dialog = find.byKey(const Key('paper-date-time-picker'));
  expect(dialog, findsOneWidget);
  final Finder dayCell = find.descendant(
    of: dialog,
    matching: find.byKey(
      Key(
        'paper-date-time-picker-day-2026-09-${day.toString().padLeft(2, '0')}',
      ),
    ),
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
  await tester.pump();
  await tester.tap(field);
  await tester.pumpAndSettle();
  final Finder dialog = find.byKey(const Key('paper-date-time-picker'));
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

Future<void> pumpPage(
  WidgetTester tester, {
  required TaskDetailRepository repository,
  PeopleLookupRepository? directory,
  TaskDetailSource source = TaskDetailSource.unknown,
  VoidCallback? onBack,
  bool tallViewport = true,
  double viewportWidth = 1000,
  AnnotationRepository? annotations,
}) async {
  if (tallViewport) {
    // 详情页比默认 600 逻辑像素的测试窗口高。默认窗口下 ListView 只构建首屏可见的
    // 卡片，靠后的区块（关联人、时间、可执行的操作）根本不在树上 —— 断言会把
    // 「还没滚动到」误判成「页面没渲染」。内容断言用一个够高的窗口让整页一次可见；
    // 小屏下「滚动即可到达」由专门的用例覆盖。
    tester.view.physicalSize = Size(viewportWidth, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }
  final FieldPageVisibilityController controller =
      FieldPageVisibilityController();
  final Widget page = FieldPageScope(
    controller: controller,
    isVisible: true,
    child: TaskDetailBody(
      taskId: 't1',
      repository: repository,
      assigneeDirectory: directory ?? FakeAssigneeDirectory(),
      source: source,
      onBack: onBack,
    ),
  );
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      home: annotations == null
          ? page
          : FieldPageDependenciesScope(
              dependencies: FieldPageDependencies(
                dataSources: _taskSources(repository, annotations),
              ),
              child: page,
            ),
    ),
  );
  await tester.pumpAndSettle();
}

FieldDataSources _taskSources(
  TaskDetailRepository tasks,
  AnnotationRepository annotations,
) {
  final FieldDataSources base = FieldDataSources.fromApi(NoCallFieldApi());
  return FieldDataSources(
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
}

void main() {
  testWidgets('当前负责人只读与操作边界', (tester) async {
    final repo = FakeTaskDetailRepository(
      view: buildView(
        creator: const TaskPerson(id: 'old', name: '历史创建人'),
        responsible: const TaskPerson(id: 'new', name: '新负责人'),
        viewerRole: TaskViewerRole.other,
      ),
    );
    await pumpPage(tester, repository: repo);
    expect(find.text('创建人'), findsOneWidget);
    expect(find.text('负责人'), findsOneWidget);
    expect(find.text('历史创建人'), findsOneWidget);
    expect(find.text('新负责人'), findsOneWidget);
    expect(find.text('创建者：历史创建人'), findsNothing);
    expect(find.text('任务负责人：新负责人'), findsNothing);
    expect(find.text('所属部门：10'), findsNothing);
    expect(find.textContaining('所属部门'), findsNothing);
    expect(find.text('10'), findsNothing);
    expect(find.text('编辑任务'), findsNothing);
    expect(find.text('申请验收'), findsNothing);
    expect(find.text('转交负责人'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  group('身份双卡与标签动作紧凑布局', () {
    testWidgets('identity cards precede assignees', (tester) async {
      const TaskPerson creator = TaskPerson(
        id: 'creator-long',
        name: '欧阳历史创建人长姓名',
      );
      const TaskPerson responsible = TaskPerson(
        id: 'responsible-long',
        name: '司马当前负责人长姓名',
      );
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(creator: creator, responsible: responsible),
      );

      await pumpPage(tester, repository: repository, viewportWidth: 320);

      final Finder creatorCard = find.byKey(const Key('task-identity-creator'));
      final Finder responsibleCard = find.byKey(
        const Key('task-identity-responsible'),
      );
      final Finder assigneesCard = find.byKey(const Key('task-assignees-card'));
      expect(creatorCard, findsOneWidget);
      expect(responsibleCard, findsOneWidget);
      expect(assigneesCard, findsOneWidget);
      expect(
        find.descendant(of: creatorCard, matching: find.text('创建人')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: responsibleCard, matching: find.text('负责人')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: creatorCard, matching: find.text(creator.name)),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: responsibleCard,
          matching: find.text(responsible.name),
        ),
        findsOneWidget,
      );

      final Rect creatorRect = tester.getRect(creatorCard);
      final Rect responsibleRect = tester.getRect(responsibleCard);
      expect(creatorRect.center.dy, closeTo(responsibleRect.center.dy, 1));
      expect(creatorRect.right, lessThanOrEqualTo(responsibleRect.left));
      final double assigneesTop = tester.getTopLeft(assigneesCard).dy;
      expect(creatorRect.bottom, lessThan(assigneesTop));
      expect(responsibleRect.bottom, lessThan(assigneesTop));
      expect(find.text('转交负责人'), findsNothing);
      expect(find.textContaining('转交'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('tags and available actions share one card', (tester) async {
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(
          id: '1',
          status: TaskStatus.ongoing,
          viewerRole: TaskViewerRole.responsible,
        ),
      );
      final _PageAnnotations annotations = _PageAnnotations(
        selectedTags: const <TagLabel>[TagLabel(1, '客户交付', '#112233')],
      );

      await pumpPage(tester, repository: repository, annotations: annotations);

      final Finder card = find.byKey(const Key('task-tags-actions-card'));
      expect(card, findsOneWidget);
      expect(
        find.descendant(of: card, matching: find.byType(TargetTagSection)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: card, matching: _textContaining('客户交付')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: card, matching: find.text('选择标签')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: card, matching: find.text('编辑任务')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: card, matching: find.text('申请验收')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: card, matching: find.text('操作')),
        findsNothing,
      );
      expect(find.byKey(const Key('task-action-accept')), findsNothing);
      expect(find.byKey(const Key('task-action-reject')), findsNothing);

      final PaperButton edit = tester.widget<PaperButton>(
        find.byKey(const Key('task-action-edit')),
      );
      final PaperButton review = tester.widget<PaperButton>(
        find.byKey(const Key('task-action-review')),
      );
      expect(edit.cartoon, isTrue);
      expect(edit.variant, PaperButtonVariant.secondary);
      expect(review.cartoon, isTrue);
      expect(review.variant, PaperButtonVariant.primary);
      expect(tester.takeException(), isNull);
    });

    testWidgets('read-only task retains tags without action placeholders', (
      tester,
    ) async {
      final List<({TaskStatus status, TaskViewerRole role})> cases =
          <({TaskStatus status, TaskViewerRole role})>[
            (status: TaskStatus.closed, role: TaskViewerRole.responsible),
            (status: TaskStatus.ongoing, role: TaskViewerRole.other),
          ];

      for (final ({TaskStatus status, TaskViewerRole role}) item in cases) {
        final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
          view: buildView(
            id: '1',
            name: '只读任务-${item.status.name}-${item.role.name}',
            status: item.status,
            viewerRole: item.role,
            creator: const TaskPerson(id: 'read-creator', name: '只读创建人'),
            responsible: const TaskPerson(id: 'read-owner', name: '只读负责人'),
          ),
        );
        final _PageAnnotations annotations = _PageAnnotations(
          selectedTags: const <TagLabel>[TagLabel(2, '只读标签', '#335577')],
        );

        await pumpPage(
          tester,
          repository: repository,
          annotations: annotations,
        );

        expect(find.byKey(const Key('task-identity-creator')), findsOneWidget);
        expect(
          find.byKey(const Key('task-identity-responsible')),
          findsOneWidget,
        );
        expect(find.text('只读创建人'), findsOneWidget);
        expect(find.text('只读负责人'), findsOneWidget);
        expect(find.text('只读'), findsNothing);

        final Finder card = find.byKey(const Key('task-tags-actions-card'));
        expect(card, findsOneWidget);
        expect(
          find.descendant(of: card, matching: find.byType(TargetTagSection)),
          findsOneWidget,
        );
        expect(
          find.descendant(of: card, matching: _textContaining('只读标签')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: card, matching: find.byType(PaperButton)),
          findsNothing,
        );
        expect(
          find.descendant(of: card, matching: find.text('选择标签')),
          findsNothing,
        );
        expect(
          find.descendant(of: card, matching: find.byType(PaperIconButton)),
          findsNothing,
        );
        expect(
          find.descendant(of: card, matching: find.text('操作')),
          findsNothing,
        );
        expect(find.text('编辑任务'), findsNothing);
        expect(find.text('申请验收'), findsNothing);
        expect(find.text('接受'), findsNothing);
        expect(find.text('驳回'), findsNothing);
        expect(find.text('修改并重新提交'), findsNothing);
        expect(find.text('转交负责人'), findsNothing);
        expect(find.textContaining('暂无可用操作'), findsNothing);
        expect(tester.takeException(), isNull);
      }
    });
  });

  testWidgets('拖动进入详情后表单预填目标日期且返回确认放弃', (tester) async {
    tester.view.physicalSize = const Size(1000, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final original = buildView(
      startAt: DateTime.utc(2026, 9, 10, 9, 15),
      deadline: DateTime.utc(2026, 9, 12, 17, 45),
    );
    final repository = FakeTaskDetailRepository(view: original);
    var returned = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: TaskDetailBody(
          taskId: 't1',
          repository: repository,
          assigneeDirectory: const UnavailablePeopleLookupRepository(),
          initialMoveDay: DateTime.utc(2026, 9, 13),
          onBack: () => returned = true,
        ),
      ),
    );
    await tester.pumpAndSettle();
    final start = tester.widget<PaperDateTimeField>(
      find.byKey(const Key('task-resubmit-start')),
    );
    final end = tester.widget<PaperDateTimeField>(
      find.byKey(const Key('task-resubmit-deadline')),
    );
    expect(start.dateTime, DateTime.utc(2026, 9, 13, 9, 15));
    expect(end.dateTime, DateTime.utc(2026, 9, 15, 17, 45));
    expect(repository.lastDraft, isNull);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('放弃未提交的修改？'), findsOneWidget);
    expect(returned, isFalse);
  });

  for (final status in [TaskStatus.ongoing, TaskStatus.rejected]) {
    testWidgets('编辑与重提可修改完整时分、取消保留原值 $status', (tester) async {
      final repo = FakeTaskDetailRepository(
        view: buildView(
          status: status,
          startAt: DateTime(2026, 9, 1, 9, 15),
          deadline: DateTime(2026, 9, 1, 18, 45),
        ),
      );
      await pumpPage(tester, repository: repo);
      await tester.tap(
        find.text(status == TaskStatus.rejected ? '修改并重新提交' : '编辑任务'),
      );
      await tester.pumpAndSettle();
      await _openDateField(tester, const Key('task-resubmit-start'));
      await _stepTimeWheel(tester, 'hour', 1);
      await _stepTimeWheel(tester, 'minute', 1);
      await tester.tap(find.byKey(const Key('paper-date-time-picker-cancel')));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const Key('task-resubmit-start')),
          matching: find.text('2026.09.01 周二 09:15'),
        ),
        findsOneWidget,
      );
      await _openDateField(tester, const Key('task-resubmit-start'));
      await _stepTimeWheel(tester, 'hour', 1);
      await _stepTimeWheel(tester, 'minute', 1);
      await tester.tap(find.byKey(const Key('paper-date-time-picker-confirm')));
      await tester.pumpAndSettle();
      expect(find.text('2026.09.01 周二 10:16'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('task-resubmit-deadline')),
          matching: find.text('2026.09.01 周二 18:45'),
        ),
        findsOneWidget,
      );
      await _openDateField(tester, const Key('task-resubmit-deadline'));
      await _stepTimeWheel(tester, 'hour', -1);
      await _stepTimeWheel(tester, 'minute', -1);
      await tester.tap(find.byKey(const Key('paper-date-time-picker-confirm')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('提交'));
      await tester.pumpAndSettle();
      expect(repo.calls, [
        'load',
        status == TaskStatus.rejected ? 'resubmit' : 'edit',
      ]);
      expect(repo.lastDraft!.startAt, DateTime(2026, 9, 1, 10, 16));
      expect(repo.lastDraft!.deadline, DateTime(2026, 9, 1, 17, 44));
      await drainSnackBar(tester);
    });
    testWidgets('编辑与重提按分钟拦截逆序 $status', (tester) async {
      final repo = FakeTaskDetailRepository(
        view: buildView(
          status: status,
          startAt: DateTime(2026, 9, 1, 10, 30),
          deadline: DateTime(2026, 9, 1, 10, 30),
        ),
      );
      await pumpPage(tester, repository: repo);
      await tester.tap(
        find.text(status == TaskStatus.rejected ? '修改并重新提交' : '编辑任务'),
      );
      await tester.pumpAndSettle();
      await _openDateField(tester, const Key('task-resubmit-deadline'));
      await _stepTimeWheel(tester, 'minute', -1);
      await tester.tap(find.byKey(const Key('paper-date-time-picker-confirm')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('提交'));
      await tester.pumpAndSettle();
      expect(find.text('截止时间不能早于开始时间'), findsOneWidget);
      expect(repo.calls, ['load']);
    });
  }

  group('可见属性（Requirement 1）', () {
    testWidgets('名称、进度、详情、关联人、截止时间在场；不出现优先级/紧急程度/职称/百分比', (
      WidgetTester tester,
    ) async {
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(
          startAt: DateTime(2026, 9, 1, 9, 30),
          deadline: DateTime(2026, 9, 15, 18),
        ),
      );
      await pumpPage(tester, repository: repository);

      expect(find.text('整理季度任务台账'), findsOneWidget);
      expect(find.text('进行中'), findsWidgets); // 名称卡与进度区都显示真实状态
      expect(find.text('把本季度所有任务的起止时间与关联人核对一遍。'), findsOneWidget);
      expect(find.textContaining('所属部门'), findsNothing);
      expect(find.text('10'), findsNothing, reason: '不显示裸部门 ID');
      expect(find.text('李二'), findsOneWidget);
      expect(find.text('王三'), findsOneWidget);
      // 时间精确到分钟：开始与截止都不只显示日期。
      expect(find.text('2026.09.15 周二 18:00'), findsOneWidget);
      expect(find.text('2026.09.01 周二 09:30'), findsOneWidget);
      expect(find.text('2026.09.15 周二'), findsNothing, reason: '不再只显示日粒度');

      expect(find.textContaining('%'), findsNothing, reason: '进度不换算百分比');
      expect(find.textContaining('优先级'), findsNothing);
      expect(find.textContaining('紧急'), findsNothing);
      expect(find.textContaining('职称'), findsNothing);
      // 页眉不重复显示「任务详情」这类页面类型标题。
      expect(find.text('任务详情'), findsNothing);
    });

    testWidgets('详情未填写与无关联人时如实说明，不编造内容', (WidgetTester tester) async {
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(detail: '   ', assignees: const <TaskPerson>[]),
      );
      await pumpPage(tester, repository: repository);

      expect(find.text('未填写'), findsOneWidget);
      expect(find.text('暂无关联人'), findsOneWidget);
    });

    testWidgets('四种状态各自如实呈现，不把待审核伪装成进行中', (WidgetTester tester) async {
      for (final TaskStatus status in TaskStatus.values) {
        final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
          view: buildView(
            name: '任务-${status.name}',
            status: status,
            viewerRole: TaskViewerRole.other,
          ),
        );
        await pumpPage(tester, repository: repository);
        expect(find.text(status.label), findsWidgets, reason: '$status 必须如实显示');
        expect(find.text('任务-${status.name}'), findsOneWidget);
      }
    });
  });

  group('读取状态（失败、无权限、不存在都不是空任务）', () {
    testWidgets('加载中给出进行中文字', (WidgetTester tester) async {
      final Completer<void> gate = Completer<void>();
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(),
      )..loadGate = gate;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: TaskDetailBody(
            taskId: 't1',
            repository: repository,
            assigneeDirectory: FakeAssigneeDirectory(),
          ),
        ),
      );
      await tester.pump(); // 首帧后触发读取
      await tester.pump();

      expect(find.text('正在读取任务'), findsOneWidget);

      gate.complete();
      await tester.pumpAndSettle();
      expect(find.text('整理季度任务台账'), findsOneWidget);
    });

    testWidgets('未注入适配器：显示当前服务暂不可用并提供重试', (WidgetTester tester) async {
      await pumpPage(
        tester,
        repository: const UnavailableTaskDetailRepository(),
      );

      expect(find.text('加载失败'), findsOneWidget);
      expect(find.text('当前服务暂不可用，请稍后再试。'), findsOneWidget);
      expect(find.text('重新读取'), findsOneWidget);
      expect(find.text('整理季度任务台账'), findsNothing);
    });

    testWidgets('失败后重试可恢复真实内容', (WidgetTester tester) async {
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(),
      )..failLoad = TaskDetailFailure.fromCode('INTERNAL_ERROR');
      await pumpPage(tester, repository: repository);

      expect(find.text('服务处理失败，请稍后重试。'), findsOneWidget);
      expect(repository.loadCount, 1);

      repository.failLoad = null;
      await tester.tap(find.text('重新读取'));
      await tester.pumpAndSettle();

      expect(find.text('整理季度任务台账'), findsOneWidget);
      expect(repository.loadCount, 2);
    });

    testWidgets('不存在：明确说明、不提供无意义重试、不显示任何任务内容', (WidgetTester tester) async {
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(),
      )..failLoad = TaskDetailFailure.notFound;
      await pumpPage(tester, repository: repository);

      expect(find.text('任务不存在'), findsOneWidget);
      expect(find.text('该任务不存在，或已被删除。'), findsOneWidget);
      expect(find.text('重新读取'), findsNothing);
      expect(find.text('整理季度任务台账'), findsNothing);
      // 仍有返回入口（页眉）。
      expect(find.byTooltip('返回上一页'), findsOneWidget);
    });

    testWidgets('无权限：显示没有查看权限与返回入口，不显示内容', (WidgetTester tester) async {
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(),
      )..failLoad = TaskDetailFailure.forbidden;
      await pumpPage(tester, repository: repository);

      expect(find.text('没有查看权限'), findsOneWidget);
      expect(find.text('当前账号没有查看或执行该操作的权限。'), findsOneWidget);
      expect(find.text('返回'), findsOneWidget);
      expect(find.text('整理季度任务台账'), findsNothing);
    });
  });

  group('审核动作（待审核 + 严格上级）', () {
    testWidgets('严格上级接受后进行中，并给出成功文字', (WidgetTester tester) async {
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(
          status: TaskStatus.pendingReview,
          viewerRole: TaskViewerRole.strictSuperior,
        ),
      );
      await pumpPage(tester, repository: repository);

      expect(find.text('接受'), findsOneWidget);
      expect(find.text('驳回'), findsOneWidget);

      await tester.tap(find.text('接受'));
      await tester.pumpAndSettle();

      expect(repository.calls, <String>['load', 'accept']);
      expect(find.text('进行中'), findsWidgets);
      expect(find.text('已接受，任务进入进行中。'), findsOneWidget);
      await drainSnackBar(tester);
    });

    testWidgets('严格上级驳回后转为已驳回，不显示完成时间', (WidgetTester tester) async {
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(
          status: TaskStatus.pendingReview,
          viewerRole: TaskViewerRole.strictSuperior,
        ),
      );
      await pumpPage(tester, repository: repository);

      await tester.tap(find.text('驳回'));
      await tester.pumpAndSettle();

      expect(repository.calls, <String>['load', 'reject']);
      expect(find.text('已驳回'), findsWidgets);
      expect(find.text('完成时间'), findsNothing);
      await drainSnackBar(tester);
    });

    testWidgets('创建者看不到审核入口，状态之外不重复解释审核规则', (WidgetTester tester) async {
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(
          status: TaskStatus.pendingReview,
          viewerRole: TaskViewerRole.responsible,
        ),
      );
      await pumpPage(tester, repository: repository);

      expect(find.text('接受'), findsNothing);
      expect(find.text('驳回'), findsNothing);
      expect(find.text('修改并重新提交'), findsNothing, reason: '待审核不能靠编辑绕成进行中');
      expect(find.text('待审核'), findsWidgets);
      expect(find.text('等待上级审核。'), findsNothing);
      expect(find.text('等待严格高于创建者的上级审核。'), findsNothing);
    });

    testWidgets('待审核不显示按账号数量推断的缺少审核人提示', (WidgetTester tester) async {
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(
          status: TaskStatus.pendingReview,
          viewerRole: TaskViewerRole.responsible,
        ),
      );
      await pumpPage(tester, repository: repository);

      expect(find.text('暂无可用审核人，请联系管理员。'), findsNothing);
      expect(find.text('待审核'), findsWidgets);
    });

    testWidgets('并发冲突：接受失败后状态仍是待审核并提示刷新', (WidgetTester tester) async {
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(
          status: TaskStatus.pendingReview,
          viewerRole: TaskViewerRole.strictSuperior,
        ),
      )..failAction['accept'] = TaskDetailFailure.fromCode('STATE_CONFLICT');
      await pumpPage(tester, repository: repository);

      await tester.tap(find.text('接受'));
      await tester.pumpAndSettle();

      expect(find.text('操作未完成'), findsOneWidget);
      expect(find.text('任务状态已经变化，请刷新后重试。'), findsOneWidget);
      expect(find.text('待审核'), findsWidgets);
      expect(find.text('已接受，任务进入进行中。'), findsNothing);
    });
  });

  group('修改并重新提交（已驳回 + 创建者）', () {
    testWidgets('名称为空时给出字段错误文字且不发请求', (WidgetTester tester) async {
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(status: TaskStatus.rejected),
      );
      await pumpPage(tester, repository: repository);

      await tester.tap(find.text('修改并重新提交'));
      await tester.pumpAndSettle();
      expect(find.text('提交'), findsOneWidget);
      // 重提表单不常驻解释服务端判定或审核起始层；必要后果由提交后的状态呈现。
      for (final String term in <String>['服务端', '审核起始层', '再次进入待审核', '不会直接改写']) {
        expect(find.textContaining(term), findsNothing, reason: term);
      }

      await tester.enterText(fieldWithLabel('任务名称'), '');
      await tester.tap(find.text('提交'));
      await tester.pumpAndSettle();

      expect(find.text('请填写任务名称'), findsOneWidget);
      expect(find.text('请先修正标出的字段。'), findsOneWidget);
      expect(repository.calls, <String>['load'], reason: '本地校验不通过不得发请求');
    });

    testWidgets('日期选择器不绕过起止顺序校验；改正后才发请求', (WidgetTester tester) async {
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(status: TaskStatus.rejected),
      );
      await pumpPage(tester, repository: repository);

      await tester.tap(find.text('修改并重新提交'));
      await tester.pumpAndSettle();

      await _openDateField(tester, const Key('task-resubmit-start'));
      await _chooseDay(tester, 20);
      await tester.tap(find.text('提交'));
      await tester.pumpAndSettle();

      expect(find.text('截止时间不能早于开始时间'), findsOneWidget);
      expect(repository.calls, <String>['load']);

      await _openDateField(tester, const Key('task-resubmit-deadline'));
      await _chooseDay(tester, 21);
      expect(find.text('截止时间不能早于开始时间'), findsNothing);

      await tester.tap(find.text('提交'));
      await tester.pumpAndSettle();

      expect(repository.calls, <String>['load', 'resubmit']);
      expect(repository.lastDraft?.startAt, DateTime(2026, 9, 20));
      expect(repository.lastDraft?.deadline, DateTime(2026, 9, 21));
      await drainSnackBar(tester);
    });

    testWidgets('拒绝重提的日期字段：只读点按、取消不改、确认回显并提交', (WidgetTester tester) async {
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(status: TaskStatus.rejected),
      );
      await pumpPage(tester, repository: repository);

      await tester.tap(find.text('修改并重新提交'));
      await tester.pumpAndSettle();

      final Finder start = find.byKey(const Key('task-resubmit-start'));
      final Finder deadline = find.byKey(const Key('task-resubmit-deadline'));
      expect(
        find.descendant(
          of: start,
          matching: find.textContaining('2026.09.01 周二'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: deadline,
          matching: find.textContaining('2026.09.15 周二'),
        ),
        findsOneWidget,
      );

      await _openDateField(tester, const Key('task-resubmit-start'));
      expect(tester.testTextInput.isVisible, isFalse);
      expect(
        tester
            .widget<TextField>(
              find.descendant(of: start, matching: find.byType(TextField)),
            )
            .readOnly,
        isTrue,
      );
      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('paper-date-time-picker')),
          matching: find.text('取消'),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: start,
          matching: find.textContaining('2026.09.01 周二'),
        ),
        findsOneWidget,
      );

      await _openDateField(tester, const Key('task-resubmit-start'));
      await _chooseDay(tester, 2);
      expect(
        find.descendant(
          of: start,
          matching: find.textContaining('2026.09.02 周三'),
        ),
        findsOneWidget,
      );

      await tester.tap(find.text('提交'));
      await tester.pumpAndSettle();

      expect(repository.calls, <String>['load', 'resubmit']);
      expect(repository.lastDraft?.startAt, DateTime(2026, 9, 2));
      expect(repository.lastDraft?.deadline, DateTime(2026, 9, 15));
      await drainSnackBar(tester);
    });

    testWidgets('日期字段不会被自由文本替换，合法修改提交后仍按服务端判定进入待审核', (
      WidgetTester tester,
    ) async {
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(status: TaskStatus.rejected),
      )..resubmitStatus = TaskStatus.pendingReview;
      await pumpPage(tester, repository: repository);

      await tester.tap(find.text('修改并重新提交'));
      await tester.pumpAndSettle();

      await tester.enterText(fieldWithLabel('任务名称'), '修好之后的任务');
      await tester.enterText(fieldWithLabel('详情'), '补充了核对说明。');
      await _openDateField(tester, const Key('task-resubmit-deadline'));
      await _chooseDay(tester, 20);
      expect(find.textContaining('2026.09.20 周日'), findsWidgets);

      await tester.tap(find.text('提交'));
      await tester.pumpAndSettle();

      expect(repository.calls, <String>['load', 'resubmit']);
      expect(repository.lastDraft?.name, '修好之后的任务');
      expect(repository.lastDraft?.detail, '补充了核对说明。');
      expect(repository.lastDraft?.deadline, DateTime(2026, 9, 20));
      expect(find.text('待审核'), findsWidgets);
      expect(find.text('修好之后的任务'), findsOneWidget);
      expect(find.text('提交'), findsNothing, reason: '提交成功后退出编辑');
      await drainSnackBar(tester);
    });

    testWidgets('重提提交中日期字段禁用，点按不打开选择器', (WidgetTester tester) async {
      final Completer<void> gate = Completer<void>();
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(status: TaskStatus.rejected),
      )..actionGate = gate;
      await pumpPage(tester, repository: repository);

      await tester.tap(find.text('修改并重新提交'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('提交'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));

      expect(repository.calls, <String>['load', 'resubmit']);
      final Finder start = find.byKey(const Key('task-resubmit-start'));
      await tester.ensureVisible(start);
      await tester.pump();
      await tester.tap(start);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const Key('paper-date-time-picker')), findsNothing);

      gate.complete();
      await tester.pump(const Duration(milliseconds: 300));
      await drainSnackBar(tester);
    });

    testWidgets('创建者当前为最高层时呈现服务端给出的进行中状态', (WidgetTester tester) async {
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(status: TaskStatus.rejected),
      )..resubmitStatus = TaskStatus.ongoing;
      await pumpPage(tester, repository: repository);

      await tester.tap(find.text('修改并重新提交'));
      await tester.pumpAndSettle();
      await tester.enterText(fieldWithLabel('任务名称'), '无需审核的任务');
      await tester.tap(find.text('提交'));
      await tester.pumpAndSettle();

      expect(find.text('进行中'), findsWidgets);
      await drainSnackBar(tester);
    });

    testWidgets('部分成功如实说明内容已保存、关联人更新未完成', (WidgetTester tester) async {
      final FakeTaskDetailRepository repository =
          FakeTaskDetailRepository(view: buildView(status: TaskStatus.rejected))
            ..partialAfterWrite.add('resubmit')
            ..failAction['resubmit'] = const TaskDetailFailure(
              TaskDetailFailureKind.serverError,
              message: '任务内容已保存，关联人员更新未完成，请核对后重试。',
              partialSaved: true,
            );
      await pumpPage(tester, repository: repository);

      await tester.tap(find.text('修改并重新提交'));
      await tester.pumpAndSettle();
      await tester.enterText(fieldWithLabel('任务名称'), '已保存内容');
      await tester.tap(find.byTooltip('移除 李二'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('提交'));
      await tester.pumpAndSettle();

      expect(find.text('任务内容已保存，关联人员更新未完成，请核对后重试。'), findsOneWidget);
      expect(find.text('部分操作已完成'), findsOneWidget);
      expect(find.text('提交'), findsOneWidget, reason: '失败后保留草稿供核对');
      expect(repository.calls, <String>['load', 'resubmit', 'load']);
    });

    testWidgets('服务端校验失败：字段错误展示且草稿保留', (WidgetTester tester) async {
      final FakeTaskDetailRepository repository =
          FakeTaskDetailRepository(view: buildView(status: TaskStatus.rejected))
            ..failAction['resubmit'] = TaskDetailFailure.fromCode(
              'VALIDATION_FAILED',
              fieldErrors: const <TaskDraftField, String>{
                TaskDraftField.name: '名称不符合要求',
                TaskDraftField.deadline: '截止日期不在允许范围内',
              },
            );
      await pumpPage(tester, repository: repository);

      await tester.tap(find.text('修改并重新提交'));
      await tester.pumpAndSettle();
      await tester.enterText(fieldWithLabel('任务名称'), '仍然不合法');
      await tester.tap(find.text('提交'));
      await tester.pumpAndSettle();

      expect(find.text('名称不符合要求'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('task-resubmit-deadline')),
          matching: find.text('截止日期不在允许范围内'),
        ),
        findsOneWidget,
      );
      expect(find.text('提交'), findsOneWidget, reason: '失败后仍留在编辑态');
      expect(find.text('已驳回'), findsWidgets);
      expect(repository.lastDraft?.name, '仍然不合法');
    });

    testWidgets('关联人：只读展示与编辑态移除、浮层选择（真实交互）', (WidgetTester tester) async {
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(status: TaskStatus.rejected),
      );
      final FakeAssigneeDirectory directory = FakeAssigneeDirectory();
      await pumpPage(tester, repository: repository, directory: directory);

      expect(find.text('李二'), findsOneWidget);
      await tester.tap(find.text('修改并重新提交'));
      await tester.pumpAndSettle();

      // 移除一名关联人（真实编辑动作，只改草稿）。
      await tester.tap(find.byTooltip('移除 李二'));
      await tester.pumpAndSettle();
      expect(find.text('李二'), findsNothing);

      // 通过浮层从目录中选回（点第一项：李二）。
      await tester.tap(find.text('添加关联人'));
      await tester.pumpAndSettle();
      expect(directory.queries, isNotEmpty);
      await tester.tap(find.byType(Checkbox).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('确认'));
      await tester.pumpAndSettle();

      expect(find.text('李二'), findsOneWidget);
    });

    testWidgets('关联人目录未接入时浮层如实报失败，不显示成「没有可选人员」', (WidgetTester tester) async {
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(status: TaskStatus.rejected),
      );
      await pumpPage(
        tester,
        repository: repository,
        directory: const UnavailablePeopleLookupRepository(),
      );

      await tester.tap(find.text('修改并重新提交'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('添加关联人'));
      await tester.pumpAndSettle();

      expect(find.text('服务暂时不可用，请稍后重试。'), findsOneWidget);
      expect(find.text('没有可关联的人员'), findsNothing);
      expect(find.text('重试'), findsOneWidget);
    });

    testWidgets('仅改关联人：按一般编辑保存，不重提且状态保持已驳回', (WidgetTester tester) async {
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(status: TaskStatus.rejected),
      );
      await pumpPage(tester, repository: repository);

      await tester.tap(find.text('修改并重新提交'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('移除 李二'));
      await tester.pumpAndSettle();

      // 标题与提示随本次草稿是否为「仅关联人变化」如实切换。
      expect(find.text('编辑任务'), findsOneWidget);
      expect(find.text('仅修改关联人，不会重新提交，任务状态保持不变。'), findsNothing);

      await tester.tap(find.text('提交'));
      await tester.pumpAndSettle();

      expect(repository.calls, <String>['load', 'assignees']);
      expect(find.text('已驳回'), findsWidgets);
      expect(find.text('已保存关联人，当前状态：已驳回。'), findsOneWidget);
      await drainSnackBar(tester);
    });

    testWidgets('仅改关联人：进行中保存返回待审核时按返回状态提示', (WidgetTester tester) async {
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(status: TaskStatus.ongoing),
      )..assigneeStatus = TaskStatus.pendingReview;
      await pumpPage(tester, repository: repository);

      await tester.tap(find.text('编辑任务'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('移除 李二'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('提交'));
      await tester.pumpAndSettle();

      expect(repository.calls, <String>['load', 'assignees']);
      expect(find.text('已保存关联人，当前状态：待审核。'), findsOneWidget);
      expect(find.text(TaskStatus.pendingReview.label), findsWidgets);
      expect(find.text(TaskStatus.ongoing.label), findsNothing);
      await drainSnackBar(tester);
    });

    testWidgets('仅改关联人：原样保存返回进行中时按返回状态提示', (WidgetTester tester) async {
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(status: TaskStatus.ongoing),
      )..assigneeStatus = TaskStatus.ongoing;
      await pumpPage(tester, repository: repository);

      await tester.tap(find.text('编辑任务'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('移除 李二'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('提交'));
      await tester.pumpAndSettle();

      expect(repository.calls, <String>['load', 'assignees']);
      expect(find.text('已保存关联人，当前状态：进行中。'), findsOneWidget);
      expect(find.text(TaskStatus.ongoing.label), findsWidgets);
      expect(find.text(TaskStatus.pendingReview.label), findsNothing);
      await drainSnackBar(tester);
    });

    testWidgets('非创建者看不到重提入口，也不常驻重复说明', (WidgetTester tester) async {
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(
          status: TaskStatus.rejected,
          viewerRole: TaskViewerRole.other,
        ),
      );
      await pumpPage(tester, repository: repository);

      expect(find.text('修改并重新提交'), findsNothing);
      expect(find.text('等待任务创建者修改后重新提交。'), findsNothing);
    });
  });

  testWidgets('一般编辑也以日期选择器修改起止日期，提交走一般编辑而非审核动作', (WidgetTester tester) async {
    final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
      view: buildView(status: TaskStatus.ongoing),
    );
    await pumpPage(tester, repository: repository);

    await tester.tap(find.text('编辑任务'));
    await tester.pumpAndSettle();
    expect(find.byType(PaperDateTimeField), findsNWidgets(2));

    await _openDateField(tester, const Key('task-resubmit-deadline'));
    await _chooseDay(tester, 16);
    expect(
      find.descendant(
        of: find.byKey(const Key('task-resubmit-deadline')),
        matching: find.textContaining('2026.09.16 周三'),
      ),
      findsOneWidget,
    );

    await tester.tap(find.text('提交'));
    await tester.pumpAndSettle();

    expect(repository.calls, <String>['load', 'edit']);
    expect(repository.lastDraft?.startAt, DateTime(2026, 9, 1));
    expect(repository.lastDraft?.deadline, DateTime(2026, 9, 16));
    expect(find.text('进行中'), findsWidgets);
    await drainSnackBar(tester);
  });

  testWidgets('全天任务：详情只显示日期，编辑复用日期入口并保留标记', (WidgetTester tester) async {
    final DateTime start = DateTime(2026, 9, 1);
    final DateTime deadline = DateTime(2026, 9, 15);
    final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
      view: buildView(
        status: TaskStatus.ongoing,
        allDay: true,
        startAt: start,
        deadline: deadline,
      ),
    );
    await pumpPage(tester, repository: repository);

    // 时间区按业务日呈现，不出现时分。
    expect(find.text(AppDate.day(start)), findsOneWidget);
    expect(find.text(AppDate.day(deadline)), findsOneWidget);
    expect(find.text(AppDate.dateTime(start)), findsNothing);
    expect(find.text(AppDate.dateTime(deadline)), findsNothing);

    await tester.tap(find.text('编辑任务'));
    await tester.pumpAndSettle();

    // 全天任务复用日粒度入口，不再出现时分入口。
    expect(find.byType(PaperDateField), findsNWidgets(2));
    expect(find.byType(PaperDateTimeField), findsNothing);

    final Finder deadlineField = find.byKey(
      const Key('task-resubmit-deadline'),
    );
    await tester.ensureVisible(deadlineField);
    await tester.pump();
    await tester.tap(deadlineField);
    await tester.pumpAndSettle();
    final Finder dialog = find.byType(DatePickerDialog);
    expect(dialog, findsOneWidget);
    await tester.tap(find.descendant(of: dialog, matching: find.text('16')));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: dialog, matching: find.text('确定')));
    await tester.pumpAndSettle();

    await tester.tap(find.text('提交'));
    await tester.pumpAndSettle();

    expect(repository.calls, <String>['load', 'edit']);
    // 草稿原样带回全天标记，日期选择保留既有时分。
    expect(repository.lastDraft?.allDay, isTrue);
    expect(repository.lastDraft?.deadline, DateTime(2026, 9, 16));
    expect(repository.view.allDay, isTrue);
    await drainSnackBar(tester);
  });

  testWidgets('editAndResubmit_preserveStoredMinutes_whenOnlyDateChanges', (
    WidgetTester tester,
  ) async {
    Future<void> assertDateOnlyEditKeepsMinutes({
      required TaskStatus status,
      required String entryLabel,
      required String expectedCall,
    }) async {
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(
          status: status,
          startAt: DateTime(2026, 9, 1, 9, 15),
          deadline: DateTime(2026, 9, 15, 18, 45),
        ),
      );
      await pumpPage(tester, repository: repository);
      await tester.tap(find.text(entryLabel));
      await tester.pumpAndSettle();

      // 一般编辑与重提复用创建时的整合日期时间弹窗。
      expect(find.byType(PaperDateTimeField), findsNWidgets(2));

      await _openDateField(tester, const Key('task-resubmit-start'));
      await _chooseDay(tester, 2);
      expect(
        find.descendant(
          of: find.byKey(const Key('task-resubmit-start')),
          matching: find.textContaining('2026.09.02 周三'),
        ),
        findsOneWidget,
      );

      await tester.tap(find.text('提交'));
      await tester.pumpAndSettle();

      expect(repository.calls, <String>['load', expectedCall]);
      expect(repository.lastDraft?.startAt, DateTime(2026, 9, 2, 9, 15));
      expect(repository.lastDraft?.deadline, DateTime(2026, 9, 15, 18, 45));
      await drainSnackBar(tester);
    }

    await assertDateOnlyEditKeepsMinutes(
      status: TaskStatus.rejected,
      entryLabel: '修改并重新提交',
      expectedCall: 'resubmit',
    );
    await assertDateOnlyEditKeepsMinutes(
      status: TaskStatus.ongoing,
      entryLabel: '编辑任务',
      expectedCall: 'edit',
    );
  });

  group('终止（进行中 + 创建者）', () {
    testWidgets('确认对话框：取消不产生请求；确认后待验收且不记录完成时间', (WidgetTester tester) async {
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(status: TaskStatus.ongoing),
      );
      await pumpPage(tester, repository: repository);

      await tester.tap(find.text('申请验收'));
      await tester.pumpAndSettle();
      expect(find.text('申请验收任务？'), findsOneWidget);

      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
      expect(repository.calls, <String>['load']);
      expect(find.text('进行中'), findsWidgets);

      await tester.tap(find.text('申请验收'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('申请验收').last);
      await tester.pumpAndSettle();

      expect(repository.calls, <String>['load', 'terminate']);
      expect(find.text('待验收'), findsWidgets);
      expect(find.text('完成时间'), findsNothing);
      await drainSnackBar(tester);
    });

    testWidgets('进行中任务的严格上级不能终止', (WidgetTester tester) async {
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(
          status: TaskStatus.ongoing,
          viewerRole: TaskViewerRole.strictSuperior,
        ),
      );
      await pumpPage(tester, repository: repository);

      expect(find.text('申请验收'), findsNothing);
      expect(find.text('进行中'), findsWidgets);
      expect(find.text('任务正在执行中。'), findsNothing);
      expect(find.text('说明'), findsNothing);
    });

    testWidgets('已完成任务不提供审核重提或终止，不常驻重复规则说明', (WidgetTester tester) async {
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(
          status: TaskStatus.closed,
          completedAt: DateTime(2026, 9, 20),
        ),
      );
      await pumpPage(tester, repository: repository);

      expect(find.text('申请验收'), findsNothing);
      expect(find.text('修改并重新提交'), findsNothing);
      expect(find.text('接受'), findsNothing);
      expect(find.text('驳回'), findsNothing);
      expect(find.text('编辑任务'), findsNothing);
      expect(find.text('已完成'), findsWidgets);
      expect(find.text('任务已完成：不能重新提交，也不能再次终止。'), findsNothing);
      expect(find.text('完成时间'), findsOneWidget);
    });

    testWidgets('任务完成无独立删除入口', (WidgetTester tester) async {
      for (final TaskStatus status in TaskStatus.values) {
        final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
          view: buildView(status: status),
        );
        await pumpPage(tester, repository: repository);
        expect(
          find.text('删除任务'),
          findsNothing,
          reason: '$status 只能经既有验收流程完成，没有独立删除',
        );
        if (status == TaskStatus.pendingReview) {
          expect(find.text('编辑任务'), findsOneWidget);
        } else if (status == TaskStatus.rejected) {
          expect(find.text('修改并重新提交'), findsOneWidget);
        } else if (status == TaskStatus.ongoing) {
          expect(find.text('申请验收'), findsOneWidget);
        } else if (status == TaskStatus.closed) {
          expect(find.text('编辑任务'), findsNothing);
          expect(find.text('申请验收'), findsNothing);
        }
      }
    });
  });

  group('刷新与可见性（design-language）', () {
    testWidgets('刷新入口接到本页读取：数据区重试与下拉共用同一次读取协调', (WidgetTester tester) async {
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(),
      );
      await pumpPage(tester, repository: repository);
      expect(repository.loadCount, 1);

      // 本页必须把统一刷新容器接上（下拉手势与无障碍刷新动作都在 core/ui 的
      // 共用组件里，由它的测试覆盖）；这里验证接上之后**真的重新读取当前任务**：
      // 数据区重试与下拉走的是同一个 refresh 链。
      final FieldPageFrame frameWidget = tester.widget<FieldPageFrame>(
        find.byType(FieldPageFrame),
      );
      expect(frameWidget.onRefresh, isNotNull, reason: '页面必须接入统一刷新容器');

      final FieldPageFrameState frame = tester.state<FieldPageFrameState>(
        find.byType(FieldPageFrame),
      );
      await frame.retry();
      await tester.pumpAndSettle();
      expect(repository.loadCount, 2, reason: '刷新入口要重新读取当前任务');
      expect(find.text('整理季度任务台账'), findsWidgets);
    });

    testWidgets('刷新失败保留旧内容并给出可读的失败文字', (WidgetTester tester) async {
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(),
      );
      await pumpPage(tester, repository: repository);
      expect(repository.loadCount, 1);

      repository.failLoad = const TaskDetailFailure(
        TaskDetailFailureKind.serverError,
        message: '服务处理失败，请稍后重试。',
      );
      final FieldPageFrameState frame = tester.state<FieldPageFrameState>(
        find.byType(FieldPageFrame),
      );
      await frame.retry();
      await tester.pumpAndSettle();

      expect(find.text('读取失败'), findsOneWidget);
      expect(find.text('服务处理失败，请稍后重试。'), findsOneWidget);
      expect(find.text('整理季度任务台账'), findsWidgets, reason: '旧内容必须保留');
    });

    testWidgets('小屏：首屏之外的区块不被丢失，滚动即可到达', (WidgetTester tester) async {
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(
          status: TaskStatus.pendingReview,
          viewerRole: TaskViewerRole.strictSuperior,
        ),
      );
      await pumpPage(tester, repository: repository, tallViewport: false);

      // 600 高窗口下操作区在首屏之外（ListView 惰性构建）：这里先确认它确实
      // 还没进树，再确认滚动后出现且可点 —— 「看不到」不等于「没有」。
      expect(find.text('接受'), findsNothing);
      await tester.scrollUntilVisible(
        find.text('接受'),
        240,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('接受'), findsOneWidget);
      expect(find.text('驳回'), findsOneWidget);

      // 滚动到底后，最下面的时间与操作区都在树上。
      await tester.scrollUntilVisible(
        find.text('截止时间'),
        -240,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('截止时间'), findsOneWidget);
    });

    testWidgets('不可见时不请求也不显示加载态；变为可见后只请求一次', (WidgetTester tester) async {
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(),
      );
      final FieldPageVisibilityController visibility =
          FieldPageVisibilityController(visible: false);
      final GlobalKey<State<TaskDetailBody>> key =
          GlobalKey<State<TaskDetailBody>>();

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: FieldPageScope(
            controller: visibility,
            isVisible: false,
            child: TaskDetailBody(
              key: key,
              taskId: 't1',
              repository: repository,
              assigneeDirectory: FakeAssigneeDirectory(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(repository.loadCount, 0);
      expect(find.text('正在读取任务'), findsNothing);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: FieldPageScope(
            controller: visibility,
            isVisible: true,
            child: TaskDetailBody(
              key: key,
              taskId: 't1',
              repository: repository,
              assigneeDirectory: FakeAssigneeDirectory(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(repository.loadCount, 1);
      expect(find.text('整理季度任务台账'), findsOneWidget);
    });
  });

  group('返回来源与未保存修改', () {
    testWidgets('有未保存修改时返回需要确认；取消则留在编辑态', (WidgetTester tester) async {
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(status: TaskStatus.rejected),
      );
      bool left = false;
      await pumpPage(
        tester,
        repository: repository,
        onBack: () => left = true,
        source: TaskDetailSource.calendar,
      );

      await tester.tap(find.text('修改并重新提交'));
      await tester.pumpAndSettle();
      await tester.enterText(fieldWithLabel('任务名称'), '改了一半');

      await tester.tap(find.byTooltip('返回上一页'));
      await tester.pumpAndSettle();
      expect(find.text('放弃未提交的修改？'), findsOneWidget);

      await tester.tap(find.text('继续编辑'));
      await tester.pumpAndSettle();
      expect(left, isFalse);
      expect(find.text('提交'), findsOneWidget);

      await tester.tap(find.byTooltip('返回上一页'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('放弃并返回'));
      await tester.pumpAndSettle();
      expect(left, isTrue);
    });

    testWidgets('没有未保存修改时返回不弹确认', (WidgetTester tester) async {
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(),
      );
      bool left = false;
      await pumpPage(
        tester,
        repository: repository,
        onBack: () => left = true,
        source: TaskDetailSource.home,
      );

      await tester.tap(find.byTooltip('返回上一页'));
      await tester.pumpAndSettle();

      expect(left, isTrue);
      expect(find.text('放弃未提交的修改？'), findsNothing);
    });

    testWidgets('系统返回有未保存修改时同样需要确认，不能直接丢草稿', (WidgetTester tester) async {
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(status: TaskStatus.rejected),
      );
      bool left = false;
      await pumpPage(
        tester,
        repository: repository,
        onBack: () => left = true,
        source: TaskDetailSource.calendar,
      );

      await tester.tap(find.text('修改并重新提交'));
      await tester.pumpAndSettle();
      await tester.enterText(fieldWithLabel('任务名称'), '改了一半');
      // 草稿标记变化要经过一次重建才会写进 `PopScope.canPop`。
      await tester.pump();

      // 真实 Android 系统返回走 handlePopRoute，而不是页眉按钮。
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(find.text('放弃未提交的修改？'), findsOneWidget);
      expect(left, isFalse);

      await tester.tap(find.text('继续编辑'));
      await tester.pumpAndSettle();
      expect(find.text('提交'), findsOneWidget);
      expect(left, isFalse);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(find.text('放弃并返回'));
      await tester.pumpAndSettle();
      expect(left, isTrue);
    });

    testWidgets('系统返回没有未保存修改时不弹确认', (WidgetTester tester) async {
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(),
      );
      await pumpPage(
        tester,
        repository: repository,
        source: TaskDetailSource.home,
      );

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(find.text('放弃未提交的修改？'), findsNothing);
      expect(find.text('整理季度任务台账'), findsOneWidget);
    });

    testWidgets('页眉不提供刷新入口', (WidgetTester tester) async {
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(),
      );
      await pumpPage(tester, repository: repository);

      expect(PageHeader.exposesRefreshAction, isFalse);
      expect(find.byTooltip('刷新'), findsNothing);
      expect(
        find.byWidgetPredicate(
          (Widget widget) =>
              widget is PaperIconButton &&
              widget.glyph == PaperGlyph.refreshHint,
        ),
        findsNothing,
      );
    });
  });

  group('构造约定（路由 owner 接线）', () {
    testWidgets('FieldTaskDetailPage 可 const 构造且 repository 可选注入', (
      WidgetTester tester,
    ) async {
      const FieldTaskDetailPage page = FieldTaskDetailPage(taskId: 't1');
      await tester.pumpWidget(MaterialApp(theme: AppTheme.light(), home: page));
      await tester.pumpAndSettle();

      // 未注入适配器：如实报不可用，不显示空任务。
      expect(find.text('当前服务暂不可用，请稍后再试。'), findsOneWidget);
      expect(find.text('整理季度任务台账'), findsNothing);
    });

    testWidgets('导航契约里的 TaskDetailPage(id:) 兼容入口行为一致', (
      WidgetTester tester,
    ) async {
      const TaskDetailPage page = TaskDetailPage(id: 't1');
      await tester.pumpWidget(MaterialApp(theme: AppTheme.light(), home: page));
      await tester.pumpAndSettle();

      expect(find.text('当前服务暂不可用，请稍后再试。'), findsOneWidget);
    });

    testWidgets('注入适配器后呈现真实读取结果', (WidgetTester tester) async {
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(),
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: FieldTaskDetailPage(taskId: 't1', repository: repository),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('整理季度任务台账'), findsOneWidget);
      expect(repository.calls, <String>['load']);
    });
  });

  group('任务文本 UTF-16 上限', () {
    testWidgets('名称超 200 码元：显示计数与字段错误，且不提交', (WidgetTester tester) async {
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(status: TaskStatus.rejected),
      );
      await pumpPage(tester, repository: repository);
      await tester.tap(find.text('修改并重新提交'));
      await tester.pumpAndSettle();

      expect(find.text('8/200'), findsOneWidget);

      // emoji 在 Dart/Java 都是 2 个 UTF-16 码元，不能被按字素算成 1。
      await tester.enterText(
        find.byKey(const Key('task-resubmit-name')),
        '😀' * 101,
      );
      await tester.pumpAndSettle();
      expect(find.text('202/200'), findsOneWidget);
      expect(find.textContaining('任务名称最多 200'), findsOneWidget);

      await tester.tap(find.text('提交'));
      await tester.pumpAndSettle();
      expect(
        repository.calls.where(
          (String call) => call == 'edit' || call == 'resubmit',
        ),
        isEmpty,
        reason: '超限不能触发任何任务写入',
      );
    });

    testWidgets('详情超 20,000 码元：显示计数与字段错误，且不提交', (WidgetTester tester) async {
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(status: TaskStatus.rejected),
      );
      await pumpPage(tester, repository: repository);
      await tester.tap(find.text('修改并重新提交'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('task-resubmit-detail')),
        'a' * 20001,
      );
      await tester.pumpAndSettle();
      expect(find.text('20,001/20,000'), findsOneWidget);
      expect(find.textContaining('任务详情最多'), findsOneWidget);

      await tester.tap(find.text('提交'));
      await tester.pumpAndSettle();
      expect(
        repository.calls.where(
          (String call) => call == 'edit' || call == 'resubmit',
        ),
        isEmpty,
      );
    });
  });

  testWidgets('投影不可审核时仍展示详情且不显示无权限提示', (WidgetTester tester) async {
    final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
      view: buildView(
        status: TaskStatus.pendingReview,
        viewerRole: TaskViewerRole.other,
      ),
    );
    await pumpPage(tester, repository: repository);

    expect(find.text('整理季度任务台账'), findsOneWidget);
    expect(find.text('待审核'), findsWidgets);
    expect(find.text('接受'), findsNothing);
    expect(find.text('驳回'), findsNothing);
    expect(find.text('没有查看权限'), findsNothing);
    expect(find.textContaining('无权限'), findsNothing);
  });
}

class _PageAnnotations implements AnnotationRepository {
  _PageAnnotations({this.selectedTags = const <TagLabel>[]});

  List<TagLabel> selectedTags;

  @override
  Future<AnnotationPage<TargetComment>> comments(
    AnnotationTarget type,
    int id,
    int page,
  ) async => const AnnotationPage<TargetComment>(<TargetComment>[], true);

  @override
  Future<TargetComment> publish(AnnotationTarget type, int id, String body) =>
      throw UnimplementedError('layout test does not publish comments');

  @override
  Future<AnnotationPage<TagLabel>> tags(int page) async =>
      AnnotationPage<TagLabel>(selectedTags, true);

  @override
  Future<List<TagLabel>> selected(AnnotationTarget type, int id) async =>
      List<TagLabel>.unmodifiable(selectedTags);

  @override
  Future<bool> editable(AnnotationTarget type, int id) async => true;

  @override
  Future<List<TagLabel>> mark(
    AnnotationTarget type,
    int id,
    int tag,
    bool add,
  ) async {
    if (add) {
      final TagLabel label = TagLabel(tag, '标签 $tag', '#445566');
      if (!selectedTags.any((TagLabel item) => item.id == tag)) {
        selectedTags = <TagLabel>[...selectedTags, label];
      }
    } else {
      selectedTags = selectedTags
          .where((TagLabel item) => item.id != tag)
          .toList(growable: false);
    }
    return List<TagLabel>.unmodifiable(selectedTags);
  }

  @override
  Future<TagLabel> saveTag(int? id, String name, String hex) =>
      throw UnimplementedError('layout test does not create tags');

  @override
  Future<void> deleteTag(int id) async {}
}
