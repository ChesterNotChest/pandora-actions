import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/task/company_top_task_config.dart';
import 'package:pandora_actions/admin/features/task/company_top_tasks_controller.dart';
import 'package:pandora_actions/admin/features/task/task_detail_controller.dart';
import 'package:pandora_actions/admin/features/task/task_failures.dart';
import 'package:pandora_actions/admin/features/task/task_form_controller.dart';
import 'package:pandora_actions/admin/features/task/task_list_controller.dart';
import 'package:pandora_actions/admin/features/task/task_models.dart';
import 'package:pandora_actions/admin/features/task/task_repository.dart';
import 'package:pandora_actions/admin/features/task/task_rules.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import 'test_support.dart';

void main() {
  group('AdminTaskListController', () {
    test('首取成功：按已确认口径排序，并给出末页判据', () async {
      final FakeAdminTaskRepository repository = FakeAdminTaskRepository(
        tasks: <TaskView>[
          sampleTask(
            id: 'closed',
            status: TaskStatus.closed,
            endAt: DateTime(2026, 9, 2),
          ),
          sampleTask(
            id: 'ongoing',
            status: TaskStatus.ongoing,
            endAt: DateTime(2026, 9, 30),
          ),
        ],
      );
      final AdminTaskListController controller = AdminTaskListController(
        repository: repository,
      );
      await controller.loadIfNeeded();

      expect(controller.phase, AsyncPhase.ready);
      expect(controller.items.map((TaskView t) => t.id), <String>[
        'ongoing',
        'closed',
      ]);
      expect(controller.hasMore, isFalse);
      expect(controller.total, 2);
      controller.dispose();
    });

    test('分页：按需追加，末页不再请求', () async {
      final FakeAdminTaskRepository repository = FakeAdminTaskRepository(
        tasks: <TaskView>[
          for (int i = 1; i <= 5; i += 1)
            sampleTask(id: 't$i', endAt: DateTime(2026, 9, i)),
        ],
      );
      final AdminTaskListController controller = AdminTaskListController(
        repository: repository,
        pageSize: 2,
      );
      await controller.loadIfNeeded();
      expect(controller.items.length, 2);
      expect(controller.hasMore, isTrue);

      await controller.loadMore();
      expect(controller.items.length, 4);
      await controller.loadMore();
      expect(controller.items.length, 5);
      expect(controller.hasMore, isFalse);

      final int listCalls = repository.calls
          .where((String c) => c == 'list')
          .length;
      await controller.loadMore();
      // 末页由后端显式给出：不再请求，也不重复加载。
      expect(
        repository.calls.where((String c) => c == 'list').length,
        listCalls,
      );
      controller.dispose();
    });

    test('首取失败：区域为失败态并给出文字；重试可恢复', () async {
      final FakeAdminTaskRepository repository = FakeAdminTaskRepository(
        tasks: <TaskView>[sampleTask(id: 't1')],
      );
      repository.failures['list'] = const BackendUnavailable();
      final AdminTaskListController controller = AdminTaskListController(
        repository: repository,
      );
      await controller.loadIfNeeded();

      expect(controller.phase, AsyncPhase.failed);
      expect(describeTaskError(controller.error), contains('任务服务暂不可用'));
      expect(taskErrorTitle(controller.error), '任务数据暂不可用');

      repository.failures.remove('list');
      await controller.retry();
      expect(controller.phase, AsyncPhase.ready);
      expect(controller.items.length, 1);
      controller.dispose();
    });

    test('未连接默认实现：显式失败，不是空结果或假成功', () async {
      final AdminTaskListController controller = AdminTaskListController(
        repository: const UnavailableAdminTaskRepository(),
      );
      await controller.loadIfNeeded();
      expect(controller.phase, AsyncPhase.failed);
      expect(controller.items, isEmpty);
      expect(describeTaskError(controller.error), contains('任务服务暂不可用'));
      controller.dispose();
    });

    test('空结果：区域为空态而不是失败态', () async {
      final AdminTaskListController controller = AdminTaskListController(
        repository: FakeAdminTaskRepository(),
      );
      await controller.loadIfNeeded();
      expect(controller.phase, AsyncPhase.empty);
      controller.dispose();
    });

    test('筛选变化：查询指纹改变、结果整批替换，不混合新旧条目', () async {
      final FakeAdminTaskRepository repository = FakeAdminTaskRepository(
        tasks: <TaskView>[
          sampleTask(id: 'ongoing', status: TaskStatus.ongoing),
          sampleTask(id: 'pending', status: TaskStatus.pendingReview),
        ],
      );
      final AdminTaskListController controller = AdminTaskListController(
        repository: repository,
      );
      await controller.loadIfNeeded();
      expect(controller.items.length, 2);

      final String before = controller.query.fingerprint;
      controller.setStatusFilter(TaskStatusFilter.pendingReview);
      expect(controller.query.fingerprint, isNot(before));
      await controller.loadIfNeeded();

      expect(controller.items.map((TaskView t) => t.id), <String>['pending']);
      controller.dispose();
    });

    test('关键字过滤与清除筛选都进入查询条件', () async {
      final FakeAdminTaskRepository repository = FakeAdminTaskRepository(
        tasks: <TaskView>[
          sampleTask(id: 'a', name: '完成季度复盘'),
          sampleTask(id: 'b', name: '整理客户名单'),
        ],
      );
      final AdminTaskListController controller = AdminTaskListController(
        repository: repository,
      );
      await controller.loadIfNeeded();

      controller.setKeyword('复盘');
      await controller.loadIfNeeded();
      expect(controller.items.map((TaskView t) => t.id), <String>['a']);

      controller.clearFilters();
      await controller.loadIfNeeded();
      expect(controller.items.length, 2);
      controller.dispose();
    });

    test('在途响应在销毁后被丢弃，不产生异常也不回写', () async {
      final FakeAdminTaskRepository repository = FakeAdminTaskRepository(
        tasks: <TaskView>[sampleTask(id: 't1')],
      );
      final Completer<void> gate = Completer<void>();
      repository.gate = gate;

      final AdminTaskListController controller = AdminTaskListController(
        repository: repository,
      );
      int notifications = 0;
      controller.addListener(() => notifications += 1);
      final Future<void> pending = controller.loadIfNeeded();
      final int beforeDispose = notifications;
      controller.dispose();

      gate.complete();
      await pending;
      await Future<void>.delayed(Duration.zero);
      // 销毁后到达的响应不回写、不通知。
      expect(notifications, beforeDispose);
    });
  });

  group('AdminTaskDetailController', () {
    test('读取成功呈现真实状态，不推算进度', () async {
      final FakeAdminTaskRepository repository = FakeAdminTaskRepository(
        tasks: <TaskView>[
          sampleTask(id: 't1', name: '待审任务', status: TaskStatus.pendingReview),
        ],
      );
      final AdminTaskDetailController controller = AdminTaskDetailController(
        repository: repository,
        taskId: 't1',
      );
      await controller.load();
      expect(controller.phase, AsyncPhase.ready);
      expect(controller.task!.status, TaskStatus.pendingReview);
      controller.dispose();
    });

    test('不存在的任务：notFound 文字，与无权限可区分', () async {
      final FakeAdminTaskRepository repository = FakeAdminTaskRepository();
      final AdminTaskDetailController controller = AdminTaskDetailController(
        repository: repository,
        taskId: 'missing',
      );
      await controller.load();
      expect(controller.phase, AsyncPhase.failed);
      expect(controller.errorMessage, contains('不存在'));
      expect(taskErrorTitle(controller.errorObject), '任务不存在');
      controller.dispose();
    });

    test('创建者终止进行中任务：转为已关闭并记录完成时间', () async {
      final FakeAdminTaskRepository repository = FakeAdminTaskRepository(
        actor: staffActor,
        tasks: <TaskView>[sampleTask(id: 't1', creatorId: 'u-staff')],
      );
      final AdminTaskDetailController controller = AdminTaskDetailController(
        repository: repository,
        taskId: 't1',
      );
      await controller.load();
      expect(await controller.terminate(), isTrue);
      expect(controller.task!.status, TaskStatus.closed);
      expect(controller.task!.completedAt, repository.now);
      controller.dispose();
    });

    test('非创建者终止被拒：给出无权限文字且任务不变', () async {
      final FakeAdminTaskRepository repository = FakeAdminTaskRepository(
        actor: headActor,
        tasks: <TaskView>[sampleTask(id: 't1', creatorId: 'u-staff')],
      );
      final AdminTaskDetailController controller = AdminTaskDetailController(
        repository: repository,
        taskId: 't1',
      );
      await controller.load();
      expect(await controller.terminate(), isFalse);
      expect(controller.errorMessage, '没有执行该操作的权限。');
      expect(controller.task!.status, TaskStatus.ongoing);
      controller.dispose();
    });

    test('审核接受转为进行中；驳回转为已驳回且不记录完成时间', () async {
      final FakeAdminTaskRepository repository = FakeAdminTaskRepository(
        actor: leadActor,
        tasks: <TaskView>[
          sampleTask(id: 'accept', status: TaskStatus.pendingReview),
          sampleTask(id: 'reject', status: TaskStatus.pendingReview),
        ],
      );
      final AdminTaskDetailController accept = AdminTaskDetailController(
        repository: repository,
        taskId: 'accept',
      );
      await accept.load();
      expect(await accept.review(TaskReviewDecision.accept), isTrue);
      expect(accept.task!.status, TaskStatus.ongoing);
      accept.dispose();

      final AdminTaskDetailController reject = AdminTaskDetailController(
        repository: repository,
        taskId: 'reject',
      );
      await reject.load();
      expect(await reject.review(TaskReviewDecision.reject), isTrue);
      expect(reject.task!.status, TaskStatus.rejected);
      expect(reject.task!.completedAt, isNull);
      reject.dispose();
    });

    test('并发审核只有一个成功，另一个得到状态冲突文字', () async {
      final FakeAdminTaskRepository repository = FakeAdminTaskRepository(
        actor: leadActor,
        tasks: <TaskView>[
          sampleTask(id: 't1', status: TaskStatus.pendingReview),
        ],
      );
      final AdminTaskDetailController first = AdminTaskDetailController(
        repository: repository,
        taskId: 't1',
      );
      await first.load();
      expect(await first.review(TaskReviewDecision.accept), isTrue);

      final AdminTaskDetailController second = AdminTaskDetailController(
        repository: repository,
        taskId: 't1',
      );
      await second.load();
      expect(await second.review(TaskReviewDecision.reject), isFalse);
      expect(second.errorMessage, contains('待审核'));
      expect(second.task!.status, TaskStatus.ongoing);
      first.dispose();
      second.dispose();
    });

    test('逻辑删除：任务被标记为已删除', () async {
      final FakeAdminTaskRepository repository = FakeAdminTaskRepository(
        actor: adminActor,
        tasks: <TaskView>[sampleTask(id: 't1')],
      );
      final AdminTaskDetailController controller = AdminTaskDetailController(
        repository: repository,
        taskId: 't1',
      );
      await controller.load();
      expect(await controller.delete(), isTrue);
      expect(controller.task!.logicallyDeleted, isTrue);
      controller.dispose();
    });

    test('提交中互斥：同一动作不重复提交', () async {
      final FakeAdminTaskRepository repository = FakeAdminTaskRepository(
        actor: staffActor,
        tasks: <TaskView>[sampleTask(id: 't1', creatorId: 'u-staff')],
      );
      final AdminTaskDetailController controller = AdminTaskDetailController(
        repository: repository,
        taskId: 't1',
      );
      await controller.load();

      final Future<bool> first = controller.terminate();
      final Future<bool> second = controller.terminate();
      final List<bool> results = await Future.wait(<Future<bool>>[
        first,
        second,
      ]);
      expect(results.where((bool ok) => ok).length, 1);
      expect(repository.calls.where((String c) => c == 'terminate').length, 1);
      controller.dispose();
    });

    test('销毁后到达的响应被忽略，不留常驻加载态', () async {
      final FakeAdminTaskRepository repository = FakeAdminTaskRepository(
        tasks: <TaskView>[sampleTask(id: 't1')],
      );
      final Completer<void> gate = Completer<void>();
      repository.gate = gate;
      final AdminTaskDetailController controller = AdminTaskDetailController(
        repository: repository,
        taskId: 't1',
      );
      final Future<void> pending = controller.load();
      controller.dispose();
      gate.complete();
      await pending;
      expect(controller.task, isNull);
    });
  });

  group('AdminTaskFormController', () {
    test('校验失败不触达 repository，并给出字段文字', () async {
      final FakeAdminTaskRepository repository = FakeAdminTaskRepository(
        actor: staffActor,
      );
      final AdminTaskFormController controller = AdminTaskFormController(
        repository: repository,
        actor: staffActor,
        now: DateTime(2026, 9, 1),
      );
      // 默认草稿名称为空：必填校验失败。
      expect(await controller.submit(), isFalse);
      expect(controller.errorOfName, isNotNull);
      expect(controller.failureMessage, contains('校验'));
      expect(repository.calls.contains('create'), isFalse);
      controller.dispose();
    });

    test('创建成功：状态由服务端给出，缺少审核人的说明如实透传', () async {
      final FakeAdminTaskRepository repository = FakeAdminTaskRepository(
        actor: staffActor,
      );
      repository.createNotice = '当前没有可用的严格上级账号，任务保持待审核。';
      final AdminTaskFormController controller = AdminTaskFormController(
        repository: repository,
        actor: staffActor,
        now: DateTime(2026, 9, 1),
      );
      controller.setName('整理客户名单');
      controller.setDetail('按区域整理');
      expect(await controller.submit(), isTrue);
      expect(controller.succeeded, isTrue);
      expect(controller.result!.task.status, TaskStatus.pendingReview);
      expect(controller.result!.notice, contains('保持待审核'));
      controller.dispose();
    });

    test('待审核任务的一般编辑走 update，且不得改写状态', () async {
      final TaskView task = sampleTask(
        id: 't1',
        creatorId: 'u-staff',
        status: TaskStatus.pendingReview,
      );
      final FakeAdminTaskRepository repository = FakeAdminTaskRepository(
        actor: staffActor,
        tasks: <TaskView>[task],
      );
      final AdminTaskFormController controller = AdminTaskFormController(
        repository: repository,
        actor: staffActor,
        task: task,
      );
      controller.setName('修改后的名称');
      expect(await controller.submit(), isTrue);
      expect(repository.calls.contains('update'), isTrue);
      expect(repository.calls.contains('resubmit'), isFalse);
      expect(controller.result!.task.status, TaskStatus.pendingReview);
      controller.dispose();
    });

    test('若一般编辑返回了状态变化 → 如实报冲突，不当作成功', () async {
      final TaskView task = sampleTask(
        id: 't1',
        creatorId: 'u-staff',
        status: TaskStatus.pendingReview,
      );
      final FakeAdminTaskRepository repository = FakeAdminTaskRepository(
        actor: staffActor,
        tasks: <TaskView>[task],
      )..updateReturnsStatusChange = true;
      final AdminTaskFormController controller = AdminTaskFormController(
        repository: repository,
        actor: staffActor,
        task: task,
      );
      controller.setName('修改后的名称');
      expect(await controller.submit(), isFalse);
      expect(controller.failureMessage, contains('一般编辑不会改变审核状态'));
      controller.dispose();
    });

    test('部分提交失败：保留草稿并明确内容已保存/关联人未完成', () async {
      final TaskView task = sampleTask(
        id: 't1',
        creatorId: 'u-staff',
        status: TaskStatus.pendingReview,
      );
      final FakeAdminTaskRepository repository =
          FakeAdminTaskRepository(actor: staffActor, tasks: <TaskView>[task])
            ..failures['update'] = const TaskFailure(
              TaskFailureCode.internalError,
              '关联人保存失败',
              partialSaved: true,
            );
      final AdminTaskFormController controller = AdminTaskFormController(
        repository: repository,
        actor: staffActor,
        task: task,
      );
      controller.setName('修改后的名称');
      controller.setDetail('修改后的说明');

      expect(await controller.submit(), isFalse);
      expect(controller.failureMessage, TaskFailure.partialSavedMessage);
      expect(controller.failureMessage, isNot(contains('数据没有变更')));
      expect(controller.draft.name, '修改后的名称');
      expect(controller.draft.detail, '修改后的说明');
      expect(controller.isDirty, isTrue);
      expect(controller.succeeded, isFalse);
      expect(repository.calls.where((call) => call == 'update').length, 1);
      controller.dispose();
    });

    test('已通过任务的关键内容变更走 resubmit（不是通用编辑）', () async {
      final TaskView task = sampleTask(id: 't1', creatorId: 'u-staff');
      final FakeAdminTaskRepository repository = FakeAdminTaskRepository(
        actor: staffActor,
        tasks: <TaskView>[task],
      );
      repository.resubmitOutcome = TaskStatus.pendingReview;
      final AdminTaskFormController controller = AdminTaskFormController(
        repository: repository,
        actor: staffActor,
        task: task,
      );
      controller.setName('改了名字');
      expect(controller.plan!.intent, TaskEditIntent.reviseAfterPassed);
      expect(controller.requiresConfirmation, isTrue);
      expect(await controller.submit(), isTrue);
      expect(repository.calls.contains('resubmit'), isTrue);
      expect(repository.calls.contains('update'), isFalse);
      expect(controller.result!.task.status, TaskStatus.pendingReview);
      controller.dispose();
    });

    test('已驳回任务的修改并重新提交', () async {
      final TaskView task = sampleTask(
        id: 't1',
        creatorId: 'u-staff',
        status: TaskStatus.rejected,
      );
      final FakeAdminTaskRepository repository = FakeAdminTaskRepository(
        actor: staffActor,
        tasks: <TaskView>[task],
      );
      final AdminTaskFormController controller = AdminTaskFormController(
        repository: repository,
        actor: staffActor,
        task: task,
      );
      controller.setName('按驳回意见修改');
      expect(controller.actionLabel, '修改并重新提交');
      expect(await controller.submit(), isTrue);
      expect(repository.calls.contains('resubmit'), isTrue);
      controller.dispose();
    });

    test('提交中互斥：重复触发只产生一次请求', () async {
      final FakeAdminTaskRepository repository = FakeAdminTaskRepository(
        actor: staffActor,
      );
      final AdminTaskFormController controller = AdminTaskFormController(
        repository: repository,
        actor: staffActor,
        now: DateTime(2026, 9, 1),
      );
      controller.setName('任务名');
      final Future<bool> first = controller.submit();
      final Future<bool> second = controller.submit();
      final List<bool> results = await Future.wait(<Future<bool>>[
        first,
        second,
      ]);
      expect(results.where((bool ok) => ok).length, 1);
      expect(repository.calls.where((String c) => c == 'create').length, 1);
      controller.dispose();
    });

    test('未接入身份：不能提交并给出原因', () async {
      final FakeAdminTaskRepository repository = FakeAdminTaskRepository();
      final AdminTaskFormController controller = AdminTaskFormController(
        repository: repository,
        actor: null,
        now: DateTime(2026, 9, 1),
      );
      controller.setName('任务名');
      expect(await controller.submit(), isFalse);
      expect(controller.blockedReason, contains('尚未取得当前登录身份'));
      expect(repository.calls.contains('create'), isFalse);
      controller.dispose();
    });

    test('关联人列表读取失败只影响选择，不清空已选、不影响提交', () async {
      final FakeAdminTaskRepository repository = FakeAdminTaskRepository(
        actor: staffActor,
        members: <TaskAssignee>[member('u-a', '甲', TaskPosition.staff)],
      );
      repository.failures['members'] = const BackendUnavailable();
      final AdminTaskFormController controller = AdminTaskFormController(
        repository: repository,
        actor: staffActor,
        now: DateTime(2026, 9, 1),
      );
      await controller.loadMembers();
      expect(controller.membersError, contains('任务服务暂不可用'));
      controller.toggleRelatedUser('u-a');
      controller.setName('仍然可以提交');
      expect(await controller.submit(), isTrue);
      expect(controller.result!.task.relatedUsers.single.userId, 'u-a');
      controller.dispose();
    });
  });

  group('CompanyTopTasksController', () {
    CompanyTopTasksController build({
      required AdminTaskRepository repository,
      required TaskActor? actor,
    }) => CompanyTopTasksController(repository: repository, actor: actor);

    test('读取配置并按顺序解析展示列表', () async {
      final FakeAdminTaskRepository repository = FakeAdminTaskRepository(
        tasks: <TaskView>[
          sampleTask(id: 'a', name: '甲'),
          sampleTask(id: 'b', name: '乙', status: TaskStatus.closed),
          sampleTask(id: 'c', name: '丙'),
        ],
        topConfig: const CompanyTopTaskConfig().tryAdd('b').tryAdd('a'),
      );
      final CompanyTopTasksController controller = build(
        repository: repository,
        actor: adminActor,
      );
      await controller.load();

      expect(controller.phase, AsyncPhase.ready);
      expect(controller.displayedTasks.map((TaskView t) => t.id), <String>[
        'b',
        'a',
      ]);
      // 已关闭任务保留并如实展示状态。
      expect(controller.displayedTasks.first.status, TaskStatus.closed);
      controller.dispose();
    });

    test('未连接默认实现：显式失败', () async {
      final CompanyTopTasksController controller = build(
        repository: const UnavailableAdminTaskRepository(),
        actor: adminActor,
      );
      await controller.load();
      expect(controller.phase, AsyncPhase.failed);
      expect(controller.errorMessage, contains('任务服务暂不可用'));
      expect(taskErrorTitle(controller.errorObject), '任务数据暂不可用');
      controller.dispose();
    });

    test('部门老总只能查看：编辑与保存都不生效并给出原因', () async {
      final FakeAdminTaskRepository repository = FakeAdminTaskRepository(
        tasks: <TaskView>[sampleTask(id: 'a')],
        topConfig: const CompanyTopTaskConfig().tryAdd('a'),
      );
      final CompanyTopTasksController controller = build(
        repository: repository,
        actor: headActor,
      );
      await controller.load();

      expect(controller.readOnly, isTrue);
      expect(controller.readOnlyReason, contains('管理员与创始人'));
      expect(controller.toggleEntryVisibility('a'), isFalse);
      expect(controller.removeEntry('a'), isFalse);
      expect(await controller.save(), isFalse);
      expect(repository.calls.contains('saveConfig'), isFalse);
      controller.dispose();
    });

    test('超过十条：勾选被拒绝，名单保持十条且文字说明', () async {
      final FakeAdminTaskRepository repository = FakeAdminTaskRepository(
        tasks: <TaskView>[
          for (int i = 1; i <= 11; i += 1) sampleTask(id: 't$i'),
        ],
      );
      CompanyTopTaskConfig config = const CompanyTopTaskConfig();
      for (int i = 1; i <= 10; i += 1) {
        config = config.tryAdd('t$i');
      }
      repository.topConfig = config;

      final CompanyTopTasksController controller = build(
        repository: repository,
        actor: adminActor,
      );
      await controller.load();
      await controller.loadCandidates();

      expect(controller.toggleCandidate('t11'), isFalse);
      expect(controller.selectedCount, 10);
      expect(controller.message, contains('最多十条'));
      expect(controller.draft.length, 10);
      controller.dispose();
    });

    test('确认选择只写草稿：原条目保持相对顺序、新增按选择顺序追加', () async {
      final FakeAdminTaskRepository repository = FakeAdminTaskRepository(
        tasks: <TaskView>[
          sampleTask(id: 'a'),
          sampleTask(id: 'b'),
          sampleTask(id: 'c'),
          sampleTask(id: 'd'),
        ],
        topConfig: const CompanyTopTaskConfig().tryAdd('b').tryAdd('a'),
      );
      final CompanyTopTasksController controller = build(
        repository: repository,
        actor: adminActor,
      );
      await controller.load();

      controller.toggleCandidate('a');
      expect(controller.isCandidateSelected('a'), isFalse);
      expect(controller.selectedCount, 1);
      controller.toggleCandidate('c');
      controller.toggleCandidate('d');
      expect(controller.applySelection(), isTrue);
      expect(controller.draft.taskIds, <String>['b', 'c', 'd']);
      // 确认只更新草稿：尚未持久化。
      expect(controller.isDirty, isTrue);
      expect(repository.calls.contains('saveConfig'), isFalse);
      expect(controller.message, contains('草稿'));
      controller.dispose();
    });

    test('保存失败保留本地修改并明确提示未保存', () async {
      final FakeAdminTaskRepository repository = FakeAdminTaskRepository(
        tasks: <TaskView>[
          sampleTask(id: 'a'),
          sampleTask(id: 'b'),
        ],
        topConfig: const CompanyTopTaskConfig().tryAdd('a'),
      );
      repository.failures['saveConfig'] = const TaskFailure(
        TaskFailureCode.internalError,
        '写入失败',
      );
      final CompanyTopTasksController controller = build(
        repository: repository,
        actor: adminActor,
      );
      await controller.load();

      controller.toggleCandidate('b');
      controller.applySelection();
      expect(await controller.save(), isFalse);
      expect(controller.message, contains('保存失败'));
      expect(controller.message, contains('未保存'));
      expect(controller.draft.taskIds, <String>['a', 'b']);
      controller.dispose();
    });

    test('保存成功后写入配置，之前的条目顺序保持不变', () async {
      final FakeAdminTaskRepository repository = FakeAdminTaskRepository(
        tasks: <TaskView>[
          sampleTask(id: 'a'),
          sampleTask(id: 'b'),
          sampleTask(id: 'c'),
        ],
        topConfig: const CompanyTopTaskConfig().tryAdd('a').tryAdd('b'),
      );
      final CompanyTopTasksController controller = build(
        repository: repository,
        actor: adminActor,
      );
      await controller.load();

      expect(controller.removeEntry('a'), isTrue);
      expect(controller.draft.taskIds, <String>['b']);
      expect(controller.moveEntry(0, 0), isFalse);
      expect(await controller.save(), isTrue);
      expect(repository.topConfig.taskIds, <String>['b']);
      expect(controller.isDirty, isFalse);
      expect(controller.message, contains('已保存'));
      controller.dispose();
    });

    test('重新读取不覆盖未保存的本地修改', () async {
      final FakeAdminTaskRepository repository = FakeAdminTaskRepository(
        tasks: <TaskView>[
          sampleTask(id: 'a'),
          sampleTask(id: 'b'),
        ],
        topConfig: const CompanyTopTaskConfig().tryAdd('a'),
      );
      final CompanyTopTasksController controller = build(
        repository: repository,
        actor: adminActor,
      );
      await controller.load();
      controller.toggleEntryVisibility('a');
      expect(controller.isDirty, isTrue);

      await controller.reload();
      expect(controller.draft.taskIds, <String>['a']);
      expect(controller.draft.entries.single.visible, isFalse);
      expect(controller.message, contains('保留'));
      controller.dispose();
    });

    test('放弃修改回到最近一次读取/保存的配置', () async {
      final FakeAdminTaskRepository repository = FakeAdminTaskRepository(
        tasks: <TaskView>[
          sampleTask(id: 'a'),
          sampleTask(id: 'b'),
        ],
        topConfig: const CompanyTopTaskConfig().tryAdd('a'),
      );
      final CompanyTopTasksController controller = build(
        repository: repository,
        actor: adminActor,
      );
      await controller.load();
      controller.toggleCandidate('b');
      controller.applySelection();
      expect(controller.isDirty, isTrue);
      controller.discardChanges();
      expect(controller.isDirty, isFalse);
      expect(controller.draft.taskIds, <String>['a']);
      controller.dispose();
    });

    test('逻辑删除的任务从展示跳过，条目整体前移且不自动补位', () async {
      final FakeAdminTaskRepository repository = FakeAdminTaskRepository(
        tasks: <TaskView>[
          sampleTask(id: 'a'),
          sampleTask(id: 'b', logicallyDeleted: true),
          sampleTask(id: 'c'),
          sampleTask(id: 'd'),
        ],
        topConfig: const CompanyTopTaskConfig()
            .tryAdd('a')
            .tryAdd('b')
            .tryAdd('c')
            .tryAdd('d'),
      );
      final CompanyTopTasksController controller = build(
        repository: repository,
        actor: adminActor,
      );
      await controller.load();

      expect(controller.unavailableTaskIds, <String>['b']);
      expect(controller.displayedTasks.map((TaskView t) => t.id), <String>[
        'a',
        'c',
        'd',
      ]);
      expect(controller.displayedTasks.length, 3);
      controller.dispose();
    });

    test('候选分页与关键字变化', () async {
      final FakeAdminTaskRepository repository = FakeAdminTaskRepository(
        tasks: <TaskView>[
          for (int i = 1; i <= 5; i += 1) sampleTask(id: 't$i', name: '任务 $i'),
          sampleTask(id: 'x', name: '特殊任务'),
        ],
      );
      final CompanyTopTasksController controller = build(
        repository: repository,
        actor: adminActor,
      );
      await controller.loadCandidates();
      expect(controller.candidates.length, 6);
      expect(controller.candidatesHasMore, isFalse);

      controller.setCandidateKeyword('特殊');
      await controller.loadCandidates();
      expect(controller.candidates.map((TaskView t) => t.id), <String>['x']);
      controller.dispose();
    });
  });
}
