import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/task/company_top_task_config.dart';
import 'package:pandora_actions/admin/features/task/task_models.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import 'test_support.dart';

void main() {
  group('手动选择与排序', () {
    test('最多十条、互不重复，顺序即展示顺序', () {
      CompanyTopTaskConfig config = const CompanyTopTaskConfig();
      for (int i = 1; i <= 10; i += 1) {
        config = config.tryAdd('t$i');
      }
      expect(config.length, 10);
      expect(config.isFull, isTrue);
      expect(config.taskIds, <String>[
        't1',
        't2',
        't3',
        't4',
        't5',
        't6',
        't7',
        't8',
        't9',
        't10',
      ]);

      // 重复加入不产生重复条目，也不改变顺序。
      final CompanyTopTaskConfig duplicated = config.tryAdd('t3');
      expect(duplicated, config);
      expect(duplicated.errorOfAdd('t3'), TopTaskConfigError.duplicate);
    });

    test('超过十条：设置不接受该名单，原十条保持不变', () {
      CompanyTopTaskConfig config = const CompanyTopTaskConfig();
      for (int i = 1; i <= 10; i += 1) {
        config = config.tryAdd('t$i');
      }
      expect(config.errorOfAdd('t11'), TopTaskConfigError.limitReached);
      final CompanyTopTaskConfig rejected = config.tryAdd('t11');
      expect(rejected.length, 10);
      expect(rejected.contains('t11'), isFalse);
      expect(
        describeTopTaskConfigError(TopTaskConfigError.limitReached),
        contains('最多十条'),
      );

      expect(
        config.replaceSelection(<String>[
          't1',
          't2',
          't3',
          't4',
          't5',
          't6',
          't7',
          't8',
          't9',
          't10',
          't11',
        ]),
        isNull,
      );
    });

    test('拖动重排使用 onReorderItem 的最终下标语义', () {
      CompanyTopTaskConfig config = const CompanyTopTaskConfig()
          .tryAdd('a')
          .tryAdd('b')
          .tryAdd('c');
      // 把 a 拖到末尾（最终下标 2）。
      expect(config.move(0, 2).taskIds, <String>['b', 'c', 'a']);
      // 把 c 拖到最前（最终下标 0）。
      expect(config.move(2, 0).taskIds, <String>['c', 'a', 'b']);
      // 落点与起点相同 → 顺序不变。
      expect(config.move(1, 1).taskIds, <String>['a', 'b', 'c']);
      // 越界下标收敛到有效范围，不抛错、不丢条目。
      expect(config.move(0, 99).taskIds, <String>['b', 'c', 'a']);
      expect(config.move(99, 0).taskIds, <String>['a', 'b', 'c']);
    });

    test('勾选确认：原条目保持相对顺序，新增按选择顺序追加', () {
      final CompanyTopTaskConfig config = const CompanyTopTaskConfig()
          .tryAdd('a')
          .tryAdd('b')
          .tryAdd('c');
      final CompanyTopTaskConfig? next = config.replaceSelection(<String>[
        'c',
        'a',
        'x',
        'y',
      ]);
      expect(next, isNotNull);
      expect(next!.taskIds, <String>['a', 'c', 'x', 'y']);
    });

    test('显示开关逐条保存，关闭不移出名单', () {
      final CompanyTopTaskConfig config = const CompanyTopTaskConfig()
          .tryAdd('a')
          .tryAdd('b');
      final CompanyTopTaskConfig hidden = config.setVisible('a', false);
      expect(hidden.length, 2);
      expect(hidden.entryOf('a')!.visible, isFalse);
      expect(hidden.entryOf('b')!.visible, isTrue);
      expect(hidden.setVisible('a', true).entryOf('a')!.visible, isTrue);
    });
  });

  group('删除与移出不自动补位', () {
    test('移出中间条目：后续条目整体前移、保持相对顺序、不留空位', () {
      CompanyTopTaskConfig config = const CompanyTopTaskConfig();
      for (final String id in <String>['a', 'b', 'c', 'd']) {
        config = config.tryAdd(id);
      }
      final CompanyTopTaskConfig removed = config.remove('b');
      expect(removed.taskIds, <String>['a', 'c', 'd']);
      expect(removed.length, 3);
    });

    test('任务被逻辑删除：从主页展示消失、后续前移、不自动补入其他任务', () {
      final List<TaskView> tasks = <TaskView>[
        sampleTask(id: 'a', name: '甲'),
        sampleTask(id: 'b', name: '乙', logicallyDeleted: true),
        sampleTask(id: 'c', name: '丙'),
        sampleTask(id: 'd', name: '丁'),
      ];
      final CompanyTopTaskConfig config = const CompanyTopTaskConfig()
          .tryAdd('a')
          .tryAdd('b')
          .tryAdd('c')
          .tryAdd('d');
      final CompanyTopTasksView view = CompanyTopTasksView(
        config: config,
        tasks: tasks,
      );

      expect(view.unavailableTaskIds, <String>['b']);
      expect(view.displayedTasks.map((TaskView t) => t.id), <String>[
        'a',
        'c',
        'd',
      ]);
      // 不补位：条目数只减不增。
      expect(view.displayedTasks.length, 3);
      // 不留空位：展示序号连续。
      expect(
        view.displayedEntries.map((CompanyTopTaskEntry e) => e.taskId),
        <String>['a', 'c', 'd'],
      );
    });

    test('已关闭任务只要显示开关开启就保留并如实展示状态', () {
      final List<TaskView> tasks = <TaskView>[
        sampleTask(
          id: 'a',
          status: TaskStatus.closed,
          completedAt: DateTime(2026, 9, 5),
        ),
        sampleTask(id: 'b', status: TaskStatus.ongoing),
      ];
      final CompanyTopTasksView view = CompanyTopTasksView(
        config: const CompanyTopTaskConfig().tryAdd('a').tryAdd('b'),
        tasks: tasks,
      );
      expect(view.displayedTasks.length, 2);
      expect(view.displayedTasks.first.status, TaskStatus.closed);
      expect(view.displayedTasks.first.completedAt, isNotNull);
    });

    test('显示开关关闭：条目仍在名单中，但不进主页展示且顺序不错乱', () {
      final List<TaskView> tasks = <TaskView>[
        sampleTask(id: 'a'),
        sampleTask(id: 'b'),
        sampleTask(id: 'c'),
      ];
      final CompanyTopTaskConfig config = const CompanyTopTaskConfig()
          .tryAdd('a')
          .tryAdd('b')
          .tryAdd('c')
          .setVisible('b', false);
      final CompanyTopTasksView view = CompanyTopTasksView(
        config: config,
        tasks: tasks,
      );
      expect(config.contains('b'), isTrue);
      expect(view.displayedTasks.map((TaskView t) => t.id), <String>['a', 'c']);
    });

    test('配置只保存标识与显示开关：不改写任务本身', () {
      final TaskView task = sampleTask(id: 'a', name: '原名', detail: '原详情');
      final CompanyTopTaskConfig config = const CompanyTopTaskConfig()
          .tryAdd('a')
          .setVisible('a', false)
          .move(0, 0);
      final CompanyTopTasksView view = CompanyTopTasksView(
        config: config,
        tasks: <TaskView>[task],
      );
      expect(view.taskOf('a')!.name, '原名');
      expect(view.taskOf('a')!.detail, '原详情');
      expect(view.taskOf('a')!.status, task.status);
      // 条目只承载标识 + 显示开关。
      expect(config.entries.first.taskId, 'a');
      expect(config.entries.first.visible, isFalse);
    });

    test('无法解析的条目按不可用处理，不当成空位或替代项', () {
      final CompanyTopTasksView view = CompanyTopTasksView(
        config: const CompanyTopTaskConfig().tryAdd('missing'),
        tasks: const <TaskView>[],
      );
      expect(view.isAvailable('missing'), isFalse);
      expect(view.displayedTasks, isEmpty);
      expect(view.unavailableTaskIds, <String>['missing']);
    });
  });
}
