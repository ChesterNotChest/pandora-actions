import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';
import 'package:pandora_actions/field/features/personal_top_tasks/personal_top_tasks_controller.dart';
import 'package:pandora_actions/field/features/personal_top_tasks/personal_top_tasks_models.dart';
import 'package:pandora_actions/field/features/personal_top_tasks/personal_top_tasks_repository.dart';

import 'fake_personal_top_tasks_repository.dart';

void main() {
  group('读取：名单与顺序', () {
    test('读取成功后按服务端返回顺序就位，且不是未保存状态', () async {
      final FakePersonalTopTasksRepository repository =
          FakePersonalTopTasksRepository(
            saved: <PersonalTopTaskSummary>[
              ongoingTask('t2'),
              ongoingTask('t1'),
            ],
          );
      final PersonalTopTasksController controller = PersonalTopTasksController(
        repository: repository,
      );
      addTearDown(controller.dispose);

      await controller.loadInitialIfNeeded();

      expect(controller.phase, PersonalTopTasksPhase.ready);
      expect(idsOf(controller.draft), <String>['t2', 't1']);
      expect(controller.draftCount, 2);
      expect(controller.isDirty, isFalse);
      expect(controller.hasAttemptedOnce, isTrue);
    });

    test('空名单是成功结果而非失败，页面据此呈现空状态', () async {
      final FakePersonalTopTasksRepository repository =
          FakePersonalTopTasksRepository();
      final PersonalTopTasksController controller = PersonalTopTasksController(
        repository: repository,
      );
      addTearDown(controller.dispose);

      await controller.loadInitialIfNeeded();

      expect(controller.phase, PersonalTopTasksPhase.ready);
      expect(controller.isEmpty, isTrue);
      expect(controller.loadErrorMessage, isNull);
    });

    test('首取失败如实报失败并可重试成功', () async {
      final FakePersonalTopTasksRepository repository =
          FakePersonalTopTasksRepository(
            saved: <PersonalTopTaskSummary>[ongoingTask('t1')],
          );
      final PersonalTopTasksController controller = PersonalTopTasksController(
        repository: repository,
      );
      addTearDown(controller.dispose);
      repository.readFailure = const PersonalTopTasksFailure(
        kind: PersonalTopTasksFailureKind.unknown,
        message: '网络不可用',
      );

      await controller.loadInitialIfNeeded();

      expect(controller.phase, PersonalTopTasksPhase.failed);
      expect(controller.loadErrorMessage, '网络不可用');

      repository.readFailure = null;
      await controller.retryLoad();

      expect(controller.phase, PersonalTopTasksPhase.ready);
      expect(idsOf(controller.draft), <String>['t1']);
      expect(controller.loadErrorMessage, isNull);
    });

    test('无查看权限映射为无权限状态，而不是空名单', () async {
      final FakePersonalTopTasksRepository repository =
          FakePersonalTopTasksRepository();
      final PersonalTopTasksController controller = PersonalTopTasksController(
        repository: repository,
      );
      addTearDown(controller.dispose);
      repository.readFailure = const PersonalTopTasksFailure.denied();

      await controller.loadInitialIfNeeded();

      expect(controller.phase, PersonalTopTasksPhase.denied);
      expect(controller.isDenied, isTrue);
      expect(controller.loadErrorMessage, contains('权限'));
    });

    test('未连接实现读取与保存都真实失败，不返回空结果也不假装成功', () async {
      const UnconnectedPersonalTopTasksRepository repository =
          UnconnectedPersonalTopTasksRepository();
      final PersonalTopTasksController controller = PersonalTopTasksController(
        repository: repository,
      );
      addTearDown(controller.dispose);

      await controller.loadInitialIfNeeded();

      expect(controller.phase, PersonalTopTasksPhase.failed);
      expect(controller.loadErrorMessage, contains('任务服务暂不可用'));
      expect(controller.isEmpty, isTrue);

      expect(await controller.save(), isFalse);
      expect(controller.actionErrorMessage, contains('任务服务暂不可用'));
      expect(controller.isDirty, isFalse);
    });

    test('已完成任务照常展示，不自动替换也不自动补位', () async {
      final FakePersonalTopTasksRepository repository =
          FakePersonalTopTasksRepository(
            saved: <PersonalTopTaskSummary>[
              ongoingTask('t1'),
              closedTask('t2'),
            ],
          );
      final PersonalTopTasksController controller = PersonalTopTasksController(
        repository: repository,
      );
      addTearDown(controller.dispose);

      await controller.loadInitialIfNeeded();

      expect(idsOf(controller.draft), <String>['t1', 't2']);
      expect(controller.draft.last.displayStatusLabel, '已完成');

      // 移出一项后不自动换入其它任务，刷新也不补位。
      expect(controller.removeAt(0), isTrue);
      expect(idsOf(controller.draft), <String>['t2']);
      await controller.refresh();
      expect(idsOf(controller.draft), <String>['t2']);
    });
  });

  group('刷新与本地草稿', () {
    test('刷新保留未保存的顺序，不被读取结果覆盖', () async {
      final FakePersonalTopTasksRepository repository =
          FakePersonalTopTasksRepository(
            saved: <PersonalTopTaskSummary>[
              ongoingTask('t1'),
              ongoingTask('t2'),
            ],
          );
      final PersonalTopTasksController controller = PersonalTopTasksController(
        repository: repository,
      );
      addTearDown(controller.dispose);

      await controller.loadInitialIfNeeded();
      expect(controller.applyReorder(0, 1), isTrue);
      expect(idsOf(controller.draft), <String>['t2', 't1']);
      expect(controller.isDirty, isTrue);

      await controller.refresh();

      expect(idsOf(controller.draft), <String>['t2', 't1']);
      expect(idsOf(controller.saved), <String>['t1', 't2']);
      expect(controller.isDirty, isTrue);
    });

    test('没有未保存修改时刷新采用服务端名单与顺序（换设备一致）', () async {
      final FakePersonalTopTasksRepository repository =
          FakePersonalTopTasksRepository(
            saved: <PersonalTopTaskSummary>[
              ongoingTask('t1'),
              ongoingTask('t2'),
            ],
          );
      final PersonalTopTasksController controller = PersonalTopTasksController(
        repository: repository,
      );
      addTearDown(controller.dispose);

      await controller.loadInitialIfNeeded();
      repository.setSaved(<PersonalTopTaskSummary>[
        ongoingTask('t2'),
        ongoingTask('t1'),
      ]);
      await controller.refresh();

      expect(idsOf(controller.draft), <String>['t2', 't1']);
      expect(controller.isDirty, isFalse);
    });

    test('关联被移除的条目刷新后不再展示，也不残留顺序占位', () async {
      final FakePersonalTopTasksRepository repository =
          FakePersonalTopTasksRepository(
            saved: <PersonalTopTaskSummary>[
              ongoingTask('t1'),
              ongoingTask('t2'),
              ongoingTask('t3'),
            ],
          );
      final PersonalTopTasksController controller = PersonalTopTasksController(
        repository: repository,
      );
      addTearDown(controller.dispose);

      await controller.loadInitialIfNeeded();
      expect(controller.applyReorder(0, 2), isTrue);
      expect(idsOf(controller.draft), <String>['t2', 't3', 't1']);

      // t1、t2 与本人的关联被移除：服务端名单只剩 t3。
      repository.setSaved(<PersonalTopTaskSummary>[ongoingTask('t3')]);
      await controller.refresh();

      expect(idsOf(controller.draft), <String>['t3']);
      expect(controller.draftCount, 1);
      expect(controller.saved.length, 1);
    });

    test('已有内容时刷新失败保留旧内容与草稿，失败可识别且可再次尝试', () async {
      final FakePersonalTopTasksRepository repository =
          FakePersonalTopTasksRepository(
            saved: <PersonalTopTaskSummary>[
              ongoingTask('t1'),
              ongoingTask('t2'),
            ],
          );
      final PersonalTopTasksController controller = PersonalTopTasksController(
        repository: repository,
      );
      addTearDown(controller.dispose);

      await controller.loadInitialIfNeeded();
      expect(controller.applyReorder(0, 1), isTrue);
      repository.readFailure = const PersonalTopTasksFailure(
        kind: PersonalTopTasksFailureKind.unknown,
        message: '刷新失败：服务不可达',
      );

      await controller.refresh();

      expect(controller.phase, PersonalTopTasksPhase.ready);
      expect(idsOf(controller.draft), <String>['t2', 't1']);
      expect(controller.refreshErrorMessage, contains('服务不可达'));
      expect(controller.isRefreshing, isFalse);

      repository.readFailure = null;
      await controller.refresh();
      expect(controller.refreshErrorMessage, isNull);
    });
  });

  group('写入：确认与保存', () {
    test('确认选择保留存续条目相对顺序，新增按传入顺序追加', () async {
      final FakePersonalTopTasksRepository repository =
          FakePersonalTopTasksRepository(
            saved: <PersonalTopTaskSummary>[
              ongoingTask('t1'),
              ongoingTask('t2'),
              ongoingTask('t3'),
            ],
          );
      final PersonalTopTasksController controller = PersonalTopTasksController(
        repository: repository,
      );
      addTearDown(controller.dispose);

      await controller.loadInitialIfNeeded();
      final bool applied = controller.applySelection(<PersonalTopTaskSummary>[
        ongoingTask('t3'),
        ongoingTask('t1'),
        ongoingTask('t4'),
        ongoingTask('t9'),
      ]);

      expect(applied, isTrue);
      expect(idsOf(controller.draft), <String>['t3', 't1', 't4', 't9']);
      expect(controller.isDirty, isTrue);
      expect(controller.announcement, contains('尚未保存'));
    });

    test('确认选择超过十条或含重复条目时整体拒绝，草稿保持不变', () async {
      final FakePersonalTopTasksRepository repository =
          FakePersonalTopTasksRepository(
            saved: <PersonalTopTaskSummary>[ongoingTask('t1')],
          );
      final PersonalTopTasksController controller = PersonalTopTasksController(
        repository: repository,
      );
      addTearDown(controller.dispose);

      await controller.loadInitialIfNeeded();

      expect(controller.applySelection(manyTasks(11)), isFalse);
      expect(idsOf(controller.draft), <String>['t1']);
      expect(controller.actionErrorMessage, contains('最多 10 项'));

      expect(
        controller.applySelection(<PersonalTopTaskSummary>[
          ongoingTask('t1'),
          ongoingTask('t1'),
        ]),
        isFalse,
      );
      expect(controller.actionErrorMessage, contains('重复'));
      expect(idsOf(controller.draft), <String>['t1']);
    });

    test('超过十条的提交被整体拒绝，且不发出写入请求', () async {
      final FakePersonalTopTasksRepository repository =
          FakePersonalTopTasksRepository(saved: manyTasks(11));
      final PersonalTopTasksController controller = PersonalTopTasksController(
        repository: repository,
      );
      addTearDown(controller.dispose);

      await controller.loadInitialIfNeeded();
      expect(controller.draftCount, 11);

      expect(await controller.save(), isFalse);
      expect(repository.saveCalls, isEmpty);
      expect(controller.actionErrorMessage, contains('最多 10 项'));
      expect(controller.draftCount, 11);
    });

    test('允许保存十条，并按服务端已持久化顺序再次读到同一份名单', () async {
      final FakePersonalTopTasksRepository repository =
          FakePersonalTopTasksRepository(saved: manyTasks(10));
      final PersonalTopTasksController controller = PersonalTopTasksController(
        repository: repository,
      );
      addTearDown(controller.dispose);

      await controller.loadInitialIfNeeded();
      expect(controller.draftCount, 10);

      expect(await controller.save(), isTrue);

      final List<String> expected = <String>[
        for (int i = 1; i <= 10; i++) 't$i',
      ];
      expect(repository.saveCalls, <List<String>>[expected]);
      expect(idsOf(repository.saved), expected);
      expect(controller.isDirty, isFalse);

      // 退出后再次进入（新控制器读同一份服务端名单）：名单与顺序一致。
      final PersonalTopTasksController reopened = PersonalTopTasksController(
        repository: repository,
      );
      addTearDown(reopened.dispose);
      await reopened.loadInitialIfNeeded();
      expect(idsOf(reopened.draft), expected);
    });

    test('保存提交当前草稿顺序，成功后采用服务端已持久化结果', () async {
      final FakePersonalTopTasksRepository repository =
          FakePersonalTopTasksRepository(
            saved: <PersonalTopTaskSummary>[
              ongoingTask('t1'),
              ongoingTask('t2'),
            ],
          );
      final PersonalTopTasksController controller = PersonalTopTasksController(
        repository: repository,
      );
      addTearDown(controller.dispose);

      await controller.loadInitialIfNeeded();
      expect(controller.applyReorder(0, 1), isTrue);
      repository.saveEchoOrder = <String>['t2', 't1'];

      expect(await controller.save(), isTrue);
      expect(repository.saveCalls, <List<String>>[
        <String>['t2', 't1'],
      ]);
      expect(idsOf(controller.draft), <String>['t2', 't1']);
      expect(idsOf(repository.saved), <String>['t2', 't1']);
      expect(controller.isDirty, isFalse);
      expect(controller.announcement, contains('已保存'));
    });

    test('保存失败保留本地顺序并明确提示未保存，不宣称已保存', () async {
      final FakePersonalTopTasksRepository repository =
          FakePersonalTopTasksRepository(
            saved: <PersonalTopTaskSummary>[
              ongoingTask('t1'),
              ongoingTask('t2'),
            ],
          );
      final PersonalTopTasksController controller = PersonalTopTasksController(
        repository: repository,
      );
      addTearDown(controller.dispose);

      await controller.loadInitialIfNeeded();
      expect(controller.applyReorder(0, 1), isTrue);
      repository.saveFailure = const PersonalTopTasksFailure(
        kind: PersonalTopTasksFailureKind.conflict,
        message: '顺序槽冲突，整次提交失败',
      );

      expect(await controller.save(), isFalse);

      expect(controller.actionErrorMessage, contains('顺序槽冲突'));
      expect(idsOf(controller.draft), <String>['t2', 't1']);
      expect(controller.isDirty, isTrue);
      expect(controller.announcement, contains('保存失败'));
      expect(controller.isSaving, isFalse);
    });

    test('同一次保存动作不重复提交', () async {
      final FakePersonalTopTasksRepository repository =
          FakePersonalTopTasksRepository(
            saved: <PersonalTopTaskSummary>[ongoingTask('t1')],
          );
      final PersonalTopTasksController controller = PersonalTopTasksController(
        repository: repository,
      );
      addTearDown(controller.dispose);
      await controller.loadInitialIfNeeded();
      repository.saveGate = Completer<void>();

      final Future<bool> first = controller.save();
      final bool second = await controller.save();

      expect(second, isFalse);
      expect(repository.saveCalls.length, 1);
      expect(controller.isSaving, isTrue);

      repository.saveGate!.complete();
      repository.saveGate = null;
      expect(await first, isTrue);
      expect(controller.isSaving, isFalse);
    });
  });

  group('重排与移出', () {
    test('按落点取序，越界不动，并播报新位置', () async {
      final FakePersonalTopTasksRepository repository =
          FakePersonalTopTasksRepository(
            saved: <PersonalTopTaskSummary>[
              ongoingTask('t1'),
              ongoingTask('t2'),
              ongoingTask('t3'),
            ],
          );
      final PersonalTopTasksController controller = PersonalTopTasksController(
        repository: repository,
      );
      addTearDown(controller.dispose);

      await controller.loadInitialIfNeeded();

      expect(controller.applyReorder(0, 2), isTrue);
      expect(idsOf(controller.draft), <String>['t2', 't3', 't1']);

      expect(controller.moveBy(0, -1), isFalse);
      expect(controller.moveBy(2, 1), isFalse);
      expect(idsOf(controller.draft), <String>['t2', 't3', 't1']);

      expect(controller.moveBy(0, 1), isTrue);
      expect(idsOf(controller.draft), <String>['t3', 't2', 't1']);
      expect(controller.announcement, contains('第 2 项'));
    });

    test('拖动回原位后回到未修改状态', () async {
      final FakePersonalTopTasksRepository repository =
          FakePersonalTopTasksRepository(
            saved: <PersonalTopTaskSummary>[
              ongoingTask('t1'),
              ongoingTask('t2'),
            ],
          );
      final PersonalTopTasksController controller = PersonalTopTasksController(
        repository: repository,
      );
      addTearDown(controller.dispose);

      await controller.loadInitialIfNeeded();
      expect(controller.applyReorder(0, 1), isTrue);
      expect(controller.isDirty, isTrue);
      expect(controller.applyReorder(1, 0), isTrue);
      expect(idsOf(controller.draft), <String>['t1', 't2']);
      expect(controller.isDirty, isFalse);
    });

    test('移出只改草稿：不写服务端、不改服务端基线', () async {
      final FakePersonalTopTasksRepository repository =
          FakePersonalTopTasksRepository(
            saved: <PersonalTopTaskSummary>[
              ongoingTask('t1'),
              ongoingTask('t2'),
            ],
          );
      final PersonalTopTasksController controller = PersonalTopTasksController(
        repository: repository,
      );
      addTearDown(controller.dispose);

      await controller.loadInitialIfNeeded();
      expect(controller.removeAt(0), isTrue);

      expect(idsOf(controller.draft), <String>['t2']);
      expect(idsOf(controller.saved), <String>['t1', 't2']);
      expect(repository.saveCalls, isEmpty);
      expect(controller.isDirty, isTrue);
      expect(controller.announcement, contains('关联保留'));
    });

    test('编辑模式先完成布局才接受拖动，退出编辑保留未保存顺序', () async {
      final FakePersonalTopTasksRepository repository =
          FakePersonalTopTasksRepository(
            saved: <PersonalTopTaskSummary>[
              ongoingTask('t1'),
              ongoingTask('t2'),
            ],
          );
      final PersonalTopTasksController controller = PersonalTopTasksController(
        repository: repository,
      );
      addTearDown(controller.dispose);

      await controller.loadInitialIfNeeded();

      controller.enterEdit();
      expect(controller.isEditing, isTrue);
      expect(controller.isDragArmed, isFalse);

      controller.markEditLayoutSettled();
      expect(controller.isDragArmed, isTrue);

      expect(controller.applyReorder(0, 1), isTrue);
      controller.exitEdit();

      expect(controller.isEditing, isFalse);
      expect(controller.isDragArmed, isFalse);
      // 取消编辑不丢弃未保存顺序，也不伪装成已保存。
      expect(idsOf(controller.draft), <String>['t2', 't1']);
      expect(controller.isDirty, isTrue);
      expect(controller.announcement, contains('未保存'));
    });
  });

  group('加载协调、可见性与销毁', () {
    test('页面不可见时不请求；加载中离开可见范围则作废迟到响应', () async {
      final FakePersonalTopTasksRepository repository =
          FakePersonalTopTasksRepository(
            saved: <PersonalTopTaskSummary>[ongoingTask('t1')],
          );
      final PersonalTopTasksController controller = PersonalTopTasksController(
        repository: repository,
      );
      addTearDown(controller.dispose);

      controller.setVisible(false);
      await controller.loadInitialIfNeeded();
      expect(repository.readCount, 0);

      controller.setVisible(true);
      repository.readGate = Completer<void>();
      final Future<void> pending = controller.loadInitialIfNeeded();
      await Future<void>.delayed(Duration.zero);
      expect(repository.readCount, 1);

      controller.setVisible(false);
      repository.readGate!.complete();
      repository.readGate = null;
      // 不 await 该 Future：被作废的轮次只保证「不写回」，等待它没有语义。
      unawaited(pending);
      await Future<void>.delayed(const Duration(milliseconds: 10));

      expect(controller.draft, isEmpty);
      expect(controller.isRefreshing, isFalse);

      // 回到可见范围：页面会重新发起读取（首屏未成功，故允许再读一次）。
      controller.setVisible(true);
      await controller.loadInitialIfNeeded();
      expect(idsOf(controller.draft), <String>['t1']);
      expect(controller.phase, PersonalTopTasksPhase.ready);
    });

    test('读取达到共用请求层超时按失败处理，迟到响应不改写状态', () async {
      final FakePersonalTopTasksRepository repository =
          FakePersonalTopTasksRepository(
            saved: <PersonalTopTaskSummary>[ongoingTask('t1')],
          );
      repository.readGate = Completer<void>();
      final PersonalTopTasksController controller = PersonalTopTasksController(
        repository: repository,
        coordinator: LoadCoordinator(
          defaultTimeout: const Duration(milliseconds: 30),
        ),
      );
      addTearDown(controller.dispose);

      await controller.loadInitialIfNeeded();

      expect(controller.phase, PersonalTopTasksPhase.failed);
      expect(controller.loadErrorMessage, contains('超时'));

      repository.readGate!.complete();
      repository.readGate = null;
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(controller.phase, PersonalTopTasksPhase.failed);
      expect(controller.isEmpty, isTrue);
    });

    test('销毁后迟到响应不回写，也不抛错', () async {
      final FakePersonalTopTasksRepository repository =
          FakePersonalTopTasksRepository(
            saved: <PersonalTopTaskSummary>[ongoingTask('t1')],
          );
      repository.readGate = Completer<void>();
      final PersonalTopTasksController controller = PersonalTopTasksController(
        repository: repository,
      );

      final Future<void> pending = controller.loadInitialIfNeeded();
      await Future<void>.delayed(Duration.zero);
      controller.dispose();

      repository.readGate!.complete();
      repository.readGate = null;
      // 不 await 该 Future：销毁后协调器可能不再完成它，等待会让测试挂起。
      unawaited(pending);
      await Future<void>.delayed(const Duration(milliseconds: 10));

      expect(controller.draft, isEmpty);
      expect(controller.phase, PersonalTopTasksPhase.loading);
    });
  });
}
