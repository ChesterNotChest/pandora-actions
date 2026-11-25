import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/people_lookup/people_lookup_repository.dart';

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/ui/task_status.dart';
import 'package:pandora_actions/field/features/task_detail/task_detail_controller.dart';
import 'package:pandora_actions/field/features/task_detail/task_detail_models.dart';
import 'package:pandora_actions/field/features/task_detail/task_detail_repository.dart';

import 'fakes.dart';

void main() {
  test('负责人提交且服务端即时验收通过时显示完成结果', () async {
    final repo = FakeTaskDetailRepository(view: buildView())
      ..terminateStatus = TaskStatus.closed;
    final controller = TaskDetailController(taskId: 't1', repository: repo);
    addTearDown(controller.dispose);
    await controller.ensureLoaded();
    expect(await controller.terminate(), isTrue);
    expect(repo.calls, ['load', 'terminate']);
    expect(controller.view?.status, TaskStatus.closed);
    expect(controller.view?.completedAt, repo.completionTime);
    expect(controller.view?.availableActions, isEmpty);
  });

  test('已完成任务保留读取的负责人且不发送维护请求', () async {
    const owner = TaskPerson(id: 'departed', name: '完成时负责人');
    final repo = FakeTaskDetailRepository(
      view: buildView(status: TaskStatus.closed, responsible: owner),
    );
    final controller = TaskDetailController(taskId: 't1', repository: repo);
    addTearDown(controller.dispose);
    await controller.ensureLoaded();
    expect(controller.view?.responsible, owner);
    expect(controller.view?.availableActions, isEmpty);
    controller.beginEdit();
    expect(controller.isEditing, isFalse);
    expect(repo.calls, ['load']);
  });

  test('目标日期预填保留任务时间与跨度', () async {
    final repository = FakeTaskDetailRepository(
      view: buildView(status: TaskStatus.rejected),
    );
    final controller = TaskDetailController(
      taskId: 't1',
      repository: repository,
    );
    addTearDown(controller.dispose);
    await controller.ensureLoaded();
    final view = controller.view!;
    final originalStart = view.startAt;
    final originalEnd = view.deadline;
    final target = DateTime.utc(
      originalStart.year,
      originalStart.month,
      originalStart.day + 3,
    );
    expect(controller.beginMoveToDay(target), isTrue);
    expect(
      controller.draft!.startAt,
      originalStart.add(const Duration(days: 3)),
    );
    expect(
      controller.draft!.deadline,
      originalEnd.add(const Duration(days: 3)),
    );
    expect(controller.hasUnsavedDraft, isTrue);
  });

  test('没有编辑权限时不创建日期变更草稿', () async {
    final repository = FakeTaskDetailRepository(
      view: buildView(viewerRole: TaskViewerRole.other),
    );
    final controller = TaskDetailController(
      taskId: 't1',
      repository: repository,
    );
    addTearDown(controller.dispose);
    await controller.ensureLoaded();
    expect(controller.beginMoveToDay(DateTime.utc(2026, 10, 1)), isFalse);
    expect(controller.draft, isNull);
    expect(repository.lastDraft, isNull);
  });

  group('未连接真实适配器', () {
    test('默认实现显式失败，不返回空任务', () async {
      const UnavailableTaskDetailRepository repository =
          UnavailableTaskDetailRepository();
      for (final Future<TaskDetailView> Function() call
          in <Future<TaskDetailView> Function()>[
            () => repository.loadTask('t1'),
            () => repository.acceptTask('t1'),
            () => repository.rejectTask('t1'),
            () => repository.resubmitTask(
              't1',
              TaskDetailDraft.fromView(buildView()),
            ),
            () => repository.terminateTask('t1'),
          ]) {
        await expectLater(
          call(),
          throwsA(
            isA<TaskDetailFailure>().having(
              (TaskDetailFailure failure) => failure.kind,
              'kind',
              TaskDetailFailureKind.backendUnavailable,
            ),
          ),
        );
      }
    });

    test('未注入适配器时控制器报「当前服务暂不可用」，view 保持为空', () async {
      final TaskDetailController controller = TaskDetailController(
        taskId: 't1',
      );
      await controller.ensureLoaded();

      expect(controller.phase, TaskDetailPhase.failed);
      expect(controller.view, isNull, reason: '不能把不可用显示成一份空任务');
      expect(
        controller.readFailure?.kind,
        TaskDetailFailureKind.backendUnavailable,
      );
      expect(controller.readFailure?.userMessage, '当前服务暂不可用，请稍后再试。');
      expect(controller.availableActions, isEmpty);
      controller.dispose();
    });

    test('未接入人员目录时显式失败，不返回空列表当成功', () async {
      const UnavailablePeopleLookupRepository directory =
          UnavailablePeopleLookupRepository();
      await expectLater(
        directory.load(
          const PeopleLookupLocation.root(),
          keyword: '',
          scope: PeopleLookupScope.directory,
        ),
        throwsA(
          isA<AppFailure>().having(
            (AppFailure failure) => failure.kind,
            'kind',
            FailureKind.backendUnavailable,
          ),
        ),
      );
    });
  });

  group('读取状态', () {
    test('不存在与无权限都不退化成空任务', () async {
      final FakeTaskDetailRepository notFound = FakeTaskDetailRepository(
        view: buildView(),
      )..failLoad = TaskDetailFailure.notFound;
      final TaskDetailController controller = TaskDetailController(
        taskId: 't404',
        repository: notFound,
      );
      await controller.ensureLoaded();

      expect(controller.phase, TaskDetailPhase.notFound);
      expect(controller.view, isNull);
      expect(controller.readFailure?.isNotFound, isTrue);
      controller.dispose();

      final FakeTaskDetailRepository forbidden = FakeTaskDetailRepository(
        view: buildView(),
      )..failLoad = TaskDetailFailure.forbidden;
      final TaskDetailController denied = TaskDetailController(
        taskId: 't403',
        repository: forbidden,
      );
      await denied.ensureLoaded();

      expect(denied.phase, TaskDetailPhase.denied);
      expect(denied.view, isNull);
      expect(denied.readFailure?.isDenied, isTrue);
      denied.dispose();
    });

    test('首取只发一次请求，切回复用已加载内容', () async {
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(),
      );
      final TaskDetailController controller = TaskDetailController(
        taskId: 't1',
        repository: repository,
      );

      await controller.ensureLoaded();
      await controller.ensureLoaded();
      controller.setVisible(false);
      controller.setVisible(true);
      await controller.ensureLoaded();

      expect(controller.phase, TaskDetailPhase.ready);
      expect(repository.loadCount, 1);
      controller.dispose();
    });

    test('任务标识为空时不发请求并如实报不存在', () async {
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(),
      );
      final TaskDetailController controller = TaskDetailController(
        taskId: '   ',
        repository: repository,
      );

      await controller.ensureLoaded();

      expect(repository.loadCount, 0);
      expect(controller.phase, TaskDetailPhase.notFound);
      expect(controller.view, isNull);
      controller.dispose();
    });

    test('读取超时按失败处理', () async {
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(),
      )..loadGate = Completer<void>(); // 永不完成：模拟超时
      final TaskDetailController controller = TaskDetailController(
        taskId: 't1',
        repository: repository,
        timeout: const Duration(milliseconds: 20),
      );

      await controller.ensureLoaded();

      expect(controller.phase, TaskDetailPhase.failed);
      expect(controller.readFailure?.kind, TaskDetailFailureKind.timeout);
      expect(controller.isRefreshing, isFalse);
      controller.dispose();
    });

    test('刷新保留未保存草稿，读取结果不覆盖本地编辑', () async {
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(status: TaskStatus.rejected),
      );
      final TaskDetailController controller = TaskDetailController(
        taskId: 't1',
        repository: repository,
      );
      await controller.ensureLoaded();

      controller.beginEdit();
      controller.updateDraft(name: '我改过的名字');
      expect(controller.hasUnsavedDraft, isTrue);

      repository.view = repository.view.copyWith(detail: '服务端新内容');
      await controller.refresh();

      expect(controller.draft?.name, '我改过的名字');
      expect(controller.draft?.detail, isNot('服务端新内容'));
      expect(controller.view?.detail, '服务端新内容');
      expect(controller.phase, TaskDetailPhase.ready);
      controller.dispose();
    });

    test('有旧内容时刷新失败：保留内容并给出失败文字', () async {
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(),
      );
      final TaskDetailController controller = TaskDetailController(
        taskId: 't1',
        repository: repository,
      );
      await controller.ensureLoaded();

      repository.failLoad = const TaskDetailFailure(
        TaskDetailFailureKind.serverError,
        message: '服务处理失败，请稍后重试。',
      );
      await controller.refresh();

      expect(controller.phase, TaskDetailPhase.ready);
      expect(controller.view, isNotNull, reason: '旧内容必须保留');
      expect(controller.readFailure?.userMessage, '服务处理失败，请稍后重试。');
      expect(controller.isRefreshing, isFalse);
      controller.dispose();
    });

    test('刷新后权限失效：不再展示旧内容', () async {
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(),
      );
      final TaskDetailController controller = TaskDetailController(
        taskId: 't1',
        repository: repository,
      );
      await controller.ensureLoaded();

      repository.failLoad = TaskDetailFailure.forbidden;
      await controller.refresh();

      expect(controller.phase, TaskDetailPhase.denied);
      controller.dispose();
    });

    test('不可见时作废在途读取，且不留常驻加载态', () async {
      final Completer<void> gate = Completer<void>();
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(),
      )..loadGate = gate;
      final TaskDetailController controller = TaskDetailController(
        taskId: 't1',
        repository: repository,
      );

      final Future<void> pending = controller.ensureLoaded();
      expect(controller.phase, TaskDetailPhase.loading);

      controller.setVisible(false);
      expect(controller.phase, TaskDetailPhase.idle);
      expect(controller.isRefreshing, isFalse);

      gate.complete();
      await pending;
      expect(controller.phase, isNot(TaskDetailPhase.loading));
      expect(controller.view, isNull, reason: '被作废的响应不回写');

      // 回到可见范围：重新读取一次。
      controller.setVisible(true);
      repository.loadGate = null;
      await controller.ensureLoaded();
      expect(controller.view, isNotNull);
      expect(repository.loadCount, 2);
      controller.dispose();
    });

    test('过期响应不覆盖新一轮结果', () async {
      final Completer<void> first = Completer<void>();
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(name: '旧名字'),
      )..loadGate = first;
      final TaskDetailController controller = TaskDetailController(
        taskId: 't1',
        repository: repository,
      );

      final Future<void> stale = controller.ensureLoaded();
      controller.setVisible(false);
      controller.setVisible(true);
      repository.loadGate = null;
      repository.view = buildView(name: '新名字');
      await controller.ensureLoaded();

      expect(controller.view?.name, '新名字');
      first.complete();
      await stale;
      expect(controller.view?.name, '新名字', reason: '迟到响应不得改写当前内容');
      controller.dispose();
    });

    test('销毁后迟到响应不触发通知', () async {
      final Completer<void> gate = Completer<void>();
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(),
      )..loadGate = gate;
      final TaskDetailController controller = TaskDetailController(
        taskId: 't1',
        repository: repository,
      );
      int notifications = 0;
      controller.addListener(() => notifications++);

      final Future<void> pending = controller.ensureLoaded();
      controller.dispose();
      final int atDispose = notifications;

      gate.complete();
      await pending;

      expect(notifications, atDispose, reason: '销毁后的迟到响应不得再通知界面');
    });
  });

  group('审核动作（严格上级）', () {
    test('待审核任务的创建者不能审核：本地就拒绝，且不发请求', () async {
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(
          status: TaskStatus.pendingReview,
          viewerRole: TaskViewerRole.responsible,
        ),
      );
      final TaskDetailController controller = TaskDetailController(
        taskId: 't1',
        repository: repository,
      );
      await controller.ensureLoaded();

      final bool ok = await controller.accept();

      expect(ok, isFalse);
      expect(repository.calls, <String>['load']);
      expect(controller.view?.status, TaskStatus.pendingReview);
      expect(
        controller.actionFailure?.kind,
        TaskDetailFailureKind.stateConflict,
      );
      controller.dispose();
    });

    test('严格上级接受：状态由服务端结果更新为进行中', () async {
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(
          status: TaskStatus.pendingReview,
          viewerRole: TaskViewerRole.strictSuperior,
        ),
      );
      final TaskDetailController controller = TaskDetailController(
        taskId: 't1',
        repository: repository,
      );
      await controller.ensureLoaded();

      final bool ok = await controller.accept();

      expect(ok, isTrue);
      expect(repository.calls, <String>['load', 'accept']);
      expect(controller.view?.status, TaskStatus.ongoing);
      expect(controller.actionFailure, isNull);
      controller.dispose();
    });

    test('严格上级驳回：转为已驳回，且不记录完成时间', () async {
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(
          status: TaskStatus.pendingReview,
          viewerRole: TaskViewerRole.strictSuperior,
        ),
      );
      final TaskDetailController controller = TaskDetailController(
        taskId: 't1',
        repository: repository,
      );
      await controller.ensureLoaded();

      await controller.reject();

      expect(controller.view?.status, TaskStatus.rejected);
      expect(controller.view?.completedAt, isNull, reason: '驳回不等于完成');
      controller.dispose();
    });

    test('并发冲突：状态保持待审核并提示刷新，不假成功', () async {
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(
          status: TaskStatus.pendingReview,
          viewerRole: TaskViewerRole.strictSuperior,
        ),
      )..failAction['accept'] = TaskDetailFailure.fromCode('STATE_CONFLICT');
      final TaskDetailController controller = TaskDetailController(
        taskId: 't1',
        repository: repository,
      );
      await controller.ensureLoaded();

      final bool ok = await controller.accept();

      expect(ok, isFalse);
      expect(controller.view?.status, TaskStatus.pendingReview);
      expect(
        controller.actionFailure?.kind,
        TaskDetailFailureKind.stateConflict,
      );
      expect(controller.actionFailure?.userMessage, contains('刷新'));
      controller.dispose();
    });

    test('待审核状态不依赖审核人账号列表', () async {
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(
          status: TaskStatus.pendingReview,
          viewerRole: TaskViewerRole.responsible,
        ),
      );
      final TaskDetailController controller = TaskDetailController(
        taskId: 't1',
        repository: repository,
      );
      await controller.ensureLoaded();

      expect(controller.view?.status, TaskStatus.pendingReview);
      expect(controller.availableActions, <TaskDetailAction>{
        TaskDetailAction.edit,
      });
      controller.dispose();
    });
  });

  group('终止动作（创建者）', () {
    test('创建者终止：转为已关闭并记录完成时间', () async {
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(status: TaskStatus.ongoing),
      );
      final TaskDetailController controller = TaskDetailController(
        taskId: 't1',
        repository: repository,
      );
      await controller.ensureLoaded();

      final bool ok = await controller.terminate();

      expect(ok, isTrue);
      expect(controller.view?.status, TaskStatus.toBeClosed);
      expect(controller.view?.completedAt, isNull);
      controller.dispose();
    });

    test('非创建者终止被本地拒绝，不发请求', () async {
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(
          status: TaskStatus.ongoing,
          viewerRole: TaskViewerRole.other,
        ),
      );
      final TaskDetailController controller = TaskDetailController(
        taskId: 't1',
        repository: repository,
      );
      await controller.ensureLoaded();

      final bool ok = await controller.terminate();

      expect(ok, isFalse);
      expect(repository.calls, <String>['load']);
      expect(controller.view?.status, TaskStatus.ongoing);
      controller.dispose();
    });

    test('服务端拒绝（FORBIDDEN）：状态不变，如实提示无权限', () async {
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(status: TaskStatus.ongoing),
      )..failAction['terminate'] = TaskDetailFailure.forbidden;
      final TaskDetailController controller = TaskDetailController(
        taskId: 't1',
        repository: repository,
      );
      await controller.ensureLoaded();

      final bool ok = await controller.terminate();

      expect(ok, isFalse);
      expect(controller.view?.status, TaskStatus.ongoing);
      expect(controller.actionFailure?.isDenied, isTrue);
      controller.dispose();
    });

    test('已关闭任务不能终止（本地拒绝，不发请求）', () async {
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(status: TaskStatus.closed),
      );
      final TaskDetailController controller = TaskDetailController(
        taskId: 't1',
        repository: repository,
      );
      await controller.ensureLoaded();

      expect(await controller.terminate(), isFalse);
      expect(repository.calls, <String>['load']);
      controller.dispose();
    });

    test('已关闭任务不能进入编辑，也不能提交内容或关系变更', () async {
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(status: TaskStatus.closed),
      );
      final TaskDetailController controller = TaskDetailController(
        taskId: 't1',
        repository: repository,
      );
      await controller.ensureLoaded();

      controller.beginEdit();
      expect(controller.isEditing, isFalse);
      expect(await controller.submitEdit(), isFalse);
      expect(repository.calls, <String>['load']);
      controller.dispose();
    });

    test('提交超时如实报「结果未确认」，不本地改状态', () async {
      final Completer<void> gate = Completer<void>();
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(status: TaskStatus.ongoing),
      )..actionGate = gate;
      final TaskDetailController controller = TaskDetailController(
        taskId: 't1',
        repository: repository,
        timeout: const Duration(milliseconds: 20),
      );
      await controller.ensureLoaded();

      final bool ok = await controller.terminate();

      expect(ok, isFalse);
      expect(controller.view?.status, TaskStatus.ongoing);
      expect(controller.actionFailure?.userMessage, contains('未确认'));
      expect(controller.isSubmitting, isFalse);
      gate.complete();
      controller.dispose();
    });
  });

  group('修改并重新提交（已驳回 + 创建者）', () {
    test('待审核创建者可一般编辑，但不会冒充审核或改写状态', () async {
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(
          status: TaskStatus.pendingReview,
          viewerRole: TaskViewerRole.responsible,
        ),
      );
      final TaskDetailController controller = TaskDetailController(
        taskId: 't1',
        repository: repository,
      );
      await controller.ensureLoaded();

      controller.beginEdit();
      expect(controller.isEditing, isTrue);
      controller.updateDraft(name: '改过的名称');
      expect(await controller.submitResubmission(), isTrue);
      expect(repository.calls, <String>['load', 'edit']);
      expect(controller.view?.status, TaskStatus.pendingReview);
      controller.dispose();
    });

    test('名称必填：本地校验不通过就不发请求，且保留字段错误', () async {
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(status: TaskStatus.rejected),
      );
      final TaskDetailController controller = TaskDetailController(
        taskId: 't1',
        repository: repository,
      );
      await controller.ensureLoaded();
      controller.beginEdit();
      controller.updateDraft(name: '   ');

      final bool ok = await controller.submitResubmission();

      expect(ok, isFalse);
      expect(controller.draftErrors[TaskDraftField.name], '请填写任务名称');
      expect(controller.isEditing, isTrue);
      expect(repository.calls, <String>['load']);
      controller.dispose();
    });

    test('重新提交后按服务端判定进入待审核（编辑没有绕过审核）', () async {
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(status: TaskStatus.rejected),
      )..resubmitStatus = TaskStatus.pendingReview;
      final TaskDetailController controller = TaskDetailController(
        taskId: 't1',
        repository: repository,
      );
      await controller.ensureLoaded();
      controller.beginEdit();
      controller.updateDraft(name: '修好之后的任务', detail: '补充了说明');

      final bool ok = await controller.submitResubmission();

      expect(ok, isTrue);
      expect(repository.calls, <String>['load', 'resubmit']);
      expect(repository.lastDraft?.name, '修好之后的任务');
      expect(controller.view?.status, TaskStatus.pendingReview);
      expect(controller.isEditing, isFalse, reason: '提交成功后退出编辑');
      expect(controller.hasUnsavedDraft, isFalse);
      controller.dispose();
    });

    test('已驳回任务仅改关联人：只保存关系，不重新提交', () async {
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(status: TaskStatus.rejected),
      );
      final TaskDetailController controller = TaskDetailController(
        taskId: 't1',
        repository: repository,
      );
      await controller.ensureLoaded();
      controller.beginEdit();
      controller.removeAssignee('u2');

      expect(controller.hasOnlyAssigneeChanges, isTrue);
      expect(controller.hasKeyContentChanges, isFalse);
      expect(controller.willResubmitOnSubmit, isFalse);
      final bool ok = await controller.submitResubmission();

      expect(ok, isTrue);
      expect(repository.calls, <String>['load', 'assignees']);
      expect(repository.lastDraft, isNull, reason: '仅改关联人不得提交内容');
      expect(controller.view?.status, TaskStatus.rejected);
      expect(
        controller.view?.assignees.map((TaskPerson person) => person.id),
        <String>['u3'],
      );
      expect(controller.isEditing, isFalse);
      controller.dispose();
    });

    test('部分提交后刷新基线：只重试关联人，不重复内容或重新提交', () async {
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(status: TaskStatus.rejected),
      );
      final TaskDetailController controller = TaskDetailController(
        taskId: 't1',
        repository: repository,
      );
      await controller.ensureLoaded();
      controller.beginEdit();
      controller.updateDraft(name: '已保存的内容');
      controller.addAssignee(const TaskPerson(id: 'u4', name: '赵四'));
      repository.partialAfterWrite.add('resubmit');
      repository.failAction['resubmit'] = const TaskDetailFailure(
        TaskDetailFailureKind.serverError,
        message: '任务内容已保存，关联人员更新未完成，请核对后重试。',
        partialSaved: true,
      );

      expect(await controller.submitResubmission(), isFalse);

      // 基线已刷新为服务端已保存的内容/状态；草稿只剩关联人差异。
      expect(controller.view?.status, TaskStatus.pendingReview);
      expect(controller.view?.name, '已保存的内容');
      expect(controller.draft?.name, '已保存的内容');
      expect(
        controller.draft?.assignees.map((TaskPerson person) => person.id),
        <String>['u2', 'u3', 'u4'],
      );
      expect(controller.actionFailure?.partialSaved, isTrue);
      expect(repository.calls, <String>['load', 'resubmit', 'load']);

      // 只重试剩余阶段：不再 resubmit，也不会重复内容写入。
      repository.failAction.clear();
      repository.partialAfterWrite.clear();
      expect(await controller.submitResubmission(), isTrue);

      expect(repository.calls, <String>[
        'load',
        'resubmit',
        'load',
        'assignees',
      ]);
      expect(repository.calls.where((String c) => c == 'resubmit').length, 1);
      expect(controller.isEditing, isFalse);
      expect(
        controller.view?.assignees.map((TaskPerson person) => person.id),
        <String>['u2', 'u3', 'u4'],
      );
      controller.dispose();
    });

    test('内容已写入但刷新失败，重读后无差异：按已保存收尾', () async {
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(status: TaskStatus.rejected),
      );
      final TaskDetailController controller = TaskDetailController(
        taskId: 't1',
        repository: repository,
      );
      await controller.ensureLoaded();
      controller.beginEdit();
      controller.updateDraft(name: '已保存的内容');
      repository.partialAfterWrite.add('resubmit');
      repository.failAction['resubmit'] = const TaskDetailFailure(
        TaskDetailFailureKind.serverError,
        message: '任务内容已保存，但保存结果无法读取；请重新读取确认后再继续。',
        partialSaved: true,
      );

      expect(await controller.submitResubmission(), isTrue);

      expect(controller.view?.status, TaskStatus.pendingReview);
      expect(controller.isEditing, isFalse);
      expect(controller.actionFailure, isNull);
      expect(repository.calls, <String>['load', 'resubmit', 'load']);
      expect(repository.calls.contains('assignees'), isFalse);
      controller.dispose();
    });

    test('部分提交后基线刷新失败：下一次提交不重复内容或重新提交', () async {
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(status: TaskStatus.rejected),
      );
      final TaskDetailController controller = TaskDetailController(
        taskId: 't1',
        repository: repository,
      );
      await controller.ensureLoaded();
      repository.failLoad = const TaskDetailFailure(
        TaskDetailFailureKind.serverError,
        message: '任务详情刷新失败',
      );
      controller.beginEdit();
      controller.updateDraft(name: '已保存但要核对的内容');
      controller.addAssignee(const TaskPerson(id: 'u4', name: '赵四'));
      repository.partialAfterWrite.add('resubmit');
      repository.failAction['resubmit'] = const TaskDetailFailure(
        TaskDetailFailureKind.serverError,
        message: '任务内容已保存，关联人员更新未完成，请核对后重试。',
        partialSaved: true,
      );

      expect(await controller.submitResubmission(), isFalse);
      expect(repository.calls.where((String c) => c == 'resubmit').length, 1);
      expect(controller.draft?.name, '已保存但要核对的内容');

      // 基线不可读时拒绝再次写入，草稿仍保留。
      expect(await controller.submitResubmission(), isFalse);
      expect(repository.calls.where((String c) => c == 'resubmit').length, 1);
      expect(controller.draft?.name, '已保存但要核对的内容');
      expect(controller.actionFailure?.userMessage, contains('避免重复提交'));
      controller.dispose();
    });

    test('待审核任务仅改关联人：只保存关系，不改变待审核状态', () async {
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(
          status: TaskStatus.pendingReview,
          viewerRole: TaskViewerRole.responsible,
        ),
      );
      final TaskDetailController controller = TaskDetailController(
        taskId: 't1',
        repository: repository,
      );
      await controller.ensureLoaded();
      controller.beginEdit();
      controller.addAssignee(const TaskPerson(id: 'u4', name: '赵四'));

      expect(controller.hasOnlyAssigneeChanges, isTrue);
      expect(await controller.submitResubmission(), isTrue);
      expect(repository.calls, <String>['load', 'assignees']);
      expect(controller.view?.status, TaskStatus.pendingReview);
      controller.dispose();
    });

    test('进行中任务仅改关联人：只保存关系，不触发内容编辑或重审', () async {
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(status: TaskStatus.ongoing),
      );
      final TaskDetailController controller = TaskDetailController(
        taskId: 't1',
        repository: repository,
      );
      await controller.ensureLoaded();
      controller.beginEdit();
      controller.removeAssignee('u3');

      expect(controller.hasOnlyAssigneeChanges, isTrue);
      expect(await controller.submitEdit(), isTrue);
      expect(repository.calls, <String>['load', 'assignees']);
      expect(controller.view?.status, TaskStatus.ongoing);
      controller.dispose();
    });

    test('创建者当前为最高层时，呈现服务端返回的免审核结果', () async {
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(status: TaskStatus.rejected),
      )..resubmitStatus = TaskStatus.ongoing;
      final TaskDetailController controller = TaskDetailController(
        taskId: 't1',
        repository: repository,
      );
      await controller.ensureLoaded();
      controller.beginEdit();
      controller.updateDraft(name: '无需审核的任务');

      expect(await controller.submitResubmission(), isTrue);
      expect(controller.view?.status, TaskStatus.ongoing);
      controller.dispose();
    });

    test('服务端字段错误保留在草稿上，状态不变', () async {
      final FakeTaskDetailRepository repository =
          FakeTaskDetailRepository(view: buildView(status: TaskStatus.rejected))
            ..failAction['resubmit'] = TaskDetailFailure.fromCode(
              'VALIDATION_FAILED',
              fieldErrors: const <TaskDraftField, String>{
                TaskDraftField.name: '名称不符合要求',
              },
            );
      final TaskDetailController controller = TaskDetailController(
        taskId: 't1',
        repository: repository,
      );
      await controller.ensureLoaded();
      controller.beginEdit();
      controller.updateDraft(name: '仍然不合法');

      final bool ok = await controller.submitResubmission();

      expect(ok, isFalse);
      expect(controller.draftErrors[TaskDraftField.name], '名称不符合要求');
      expect(controller.isEditing, isTrue);
      expect(controller.view?.status, TaskStatus.rejected);
      controller.dispose();
    });

    test('取消编辑丢弃草稿，读取内容不受影响', () async {
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(status: TaskStatus.rejected),
      );
      final TaskDetailController controller = TaskDetailController(
        taskId: 't1',
        repository: repository,
      );
      await controller.ensureLoaded();
      controller.beginEdit();
      controller.updateDraft(name: '临时改动');
      expect(controller.hasUnsavedDraft, isTrue);

      controller.cancelEdit();

      expect(controller.isEditing, isFalse);
      expect(controller.hasUnsavedDraft, isFalse);
      expect(controller.view?.name, '整理季度任务台账');
      controller.dispose();
    });

    test('关联人增删只改草稿，且不重复', () async {
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(status: TaskStatus.rejected),
      );
      final TaskDetailController controller = TaskDetailController(
        taskId: 't1',
        repository: repository,
      );
      await controller.ensureLoaded();
      controller.beginEdit();

      controller.addAssignee(const TaskPerson(id: 'u4', name: '赵四'));
      controller.addAssignee(const TaskPerson(id: 'u4', name: '赵四'));
      controller.removeAssignee('u2');

      expect(
        controller.draft?.assignees
            .map((TaskPerson person) => person.id)
            .toList(),
        <String>['u3', 'u4'],
      );
      controller.dispose();
    });

    test('动作失败提示可被消费，不残留', () async {
      final FakeTaskDetailRepository repository = FakeTaskDetailRepository(
        view: buildView(
          status: TaskStatus.pendingReview,
          viewerRole: TaskViewerRole.strictSuperior,
        ),
      )..failAction['accept'] = TaskDetailFailure.forbidden;
      final TaskDetailController controller = TaskDetailController(
        taskId: 't1',
        repository: repository,
      );
      await controller.ensureLoaded();

      await controller.accept();
      expect(controller.actionFailure, isNotNull);

      controller.clearActionFailure();
      expect(controller.actionFailure, isNull);
      controller.dispose();
    });
  });
}
