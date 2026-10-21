import 'package:flutter_test/flutter_test.dart';

import 'package:pandora_actions/core/ui/task_status.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_failure.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_task_ref.dart';
import 'package:pandora_actions/field/features/journal/state/journal_task_picker_controller.dart';

import 'support/journal_test_support.dart';

Future<void> settle(Future<void> future) async {
  try {
    await future;
  } catch (_) {
    // 期望中的失败：断言在 error / 已加载内容上做。
  }
}

void main() {
  List<JournalTaskRef> candidates(int count) => List<JournalTaskRef>.generate(
    count,
    (int index) => JournalTaskRef(
      taskId: 't${index + 1}',
      title: '候选任务 ${index + 1}',
      status: TaskStatus.ongoing,
    ),
  );

  group('引用任务选择：候选读取', () {
    test('首批读取候选，空结果如实为空态', () async {
      final FakeJournalRepository repository = FakeJournalRepository(
        tasks: candidates(3),
      );
      final JournalTaskPickerController controller =
          JournalTaskPickerController(repository: repository, pageSize: 10);

      await controller.loadInitialIfNeeded();

      expect(controller.phase, JournalTaskPickerPhase.ready);
      expect(controller.items.length, 3);
      expect(controller.hasMore, isFalse);
      expect(repository.taskCallCount, 1);
      controller.dispose();
    });

    test('没有可引用任务时是空态而不是失败', () async {
      final FakeJournalRepository repository = FakeJournalRepository();
      final JournalTaskPickerController controller =
          JournalTaskPickerController(repository: repository, pageSize: 10);

      await controller.loadInitialIfNeeded();

      expect(controller.phase, JournalTaskPickerPhase.empty);
      expect(controller.items, isEmpty);
      controller.dispose();
    });

    test('读取失败保留重试入口；无权限是权限态', () async {
      final FakeJournalRepository repository = FakeJournalRepository(
        tasks: candidates(2),
        tasksFailure: const JournalFailure(
          JournalFailureKind.unexpected,
          '候选读取失败',
        ),
      );
      final JournalTaskPickerController controller =
          JournalTaskPickerController(repository: repository, pageSize: 10);

      await settle(controller.loadInitialIfNeeded());
      expect(controller.phase, JournalTaskPickerPhase.failed);
      expect(controller.failureMessage, '候选读取失败');

      repository.tasksFailure = null;
      await controller.retry();
      expect(controller.phase, JournalTaskPickerPhase.ready);
      expect(controller.items.length, 2);

      repository.tasksFailure = const JournalFailure(
        JournalFailureKind.permissionDenied,
        '无权查看本人关联任务',
      );
      final JournalTaskPickerController denied = JournalTaskPickerController(
        repository: repository,
        pageSize: 10,
      );
      await settle(denied.loadInitialIfNeeded());
      expect(denied.phase, JournalTaskPickerPhase.denied);
      controller.dispose();
      denied.dispose();
    });

    test('分页可达全部候选，不因名单上限截断', () async {
      final FakeJournalRepository repository = FakeJournalRepository(
        tasks: candidates(25),
      );
      final JournalTaskPickerController controller =
          JournalTaskPickerController(repository: repository, pageSize: 10);

      await controller.loadInitialIfNeeded();
      expect(controller.items.length, 10);
      await controller.loadMore();
      expect(controller.items.length, 20);
      await controller.loadMore();
      expect(controller.items.length, 25);
      expect(controller.hasMore, isFalse);
      expect(repository.taskOffsets, <int>[0, 10, 20]);
      controller.dispose();
    });
  });

  group('引用任务选择：勾选与跨分页保留', () {
    test('进入时预勾选已引用任务，取消勾选不影响其它条目', () {
      final FakeJournalRepository repository = FakeJournalRepository();
      final JournalTaskPickerController controller =
          JournalTaskPickerController(
            repository: repository,
            initiallySelected: <JournalTaskRef>[
              sampleTask('t1'),
              sampleTask('t2'),
            ],
            pageSize: 10,
          );

      expect(controller.selectedCount, 2);
      expect(controller.isSelected('t1'), isTrue);

      controller.unselect('t1');
      expect(controller.selectedCount, 1);
      expect(controller.selection.single.taskId, 't2');
      controller.dispose();
    });

    test('勾选与取消勾选切换，并去重同一任务', () {
      final FakeJournalRepository repository = FakeJournalRepository();
      final JournalTaskPickerController controller =
          JournalTaskPickerController(repository: repository, pageSize: 10);
      final JournalTaskRef task = sampleTask('t1');

      controller.toggle(task);
      expect(controller.selectedCount, 1);
      controller.toggle(task);
      expect(controller.selectedCount, 0);
      controller.select(task);
      controller.select(task);
      expect(controller.selectedCount, 1);
      controller.dispose();
    });

    test('跨分页保留勾选，且已勾选条目的展示数据随候选刷新', () async {
      final FakeJournalRepository repository = FakeJournalRepository(
        tasks: candidates(25),
      );
      final JournalTaskPickerController controller =
          JournalTaskPickerController(repository: repository, pageSize: 10);
      await controller.loadInitialIfNeeded();

      controller.select(controller.items.first);
      expect(controller.isSelected('t1'), isTrue);

      await controller.loadMore();
      controller.select(controller.items.last);

      expect(controller.selectedCount, 2);
      expect(controller.isSelected('t1'), isTrue);
      expect(controller.isSelected('t20'), isTrue);
      controller.dispose();
    });

    test('选择顺序：原有勾选保持相对顺序，新增按本次选择顺序追加', () {
      final FakeJournalRepository repository = FakeJournalRepository();
      final JournalTaskPickerController controller =
          JournalTaskPickerController(
            repository: repository,
            initiallySelected: <JournalTaskRef>[
              sampleTask('t1'),
              sampleTask('t2'),
            ],
            pageSize: 10,
          );

      controller.select(sampleTask('t3'));
      controller.unselect('t2');
      controller.select(sampleTask('t4'));

      expect(
        controller.selection.map((JournalTaskRef ref) => ref.taskId).toList(),
        <String>['t1', 't3', 't4'],
      );
      controller.dispose();
    });

    test('确认只回写草稿集合，不代表已保存', () {
      final FakeJournalRepository repository = FakeJournalRepository();
      final JournalTaskPickerController controller =
          JournalTaskPickerController(repository: repository, pageSize: 10);
      controller.select(sampleTask('t1'));

      expect(controller.selection.single.taskId, 't1');
      expect(repository.saveCount, 0);
      controller.dispose();
    });
  });
}
