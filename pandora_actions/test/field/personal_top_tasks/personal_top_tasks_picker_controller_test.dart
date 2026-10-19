import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/personal_top_tasks/personal_top_tasks_models.dart';
import 'package:pandora_actions/field/features/personal_top_tasks/personal_top_tasks_picker_controller.dart';
import 'package:pandora_actions/field/features/personal_top_tasks/personal_top_tasks_repository.dart';

import 'fake_personal_top_tasks_repository.dart';

void main() {
  group('候选读取：范围、分页与上限无关', () {
    test('候选包含已入选条目，不被「已入选」过滤', () async {
      final FakePersonalTopTasksRepository repository =
          FakePersonalTopTasksRepository(
            saved: <PersonalTopTaskSummary>[ongoingTask('t1')],
            candidates: <PersonalTopTaskSummary>[
              ongoingTask('t1'),
              ongoingTask('t2'),
            ],
          );
      final PersonalTopTaskPickerController picker =
          PersonalTopTaskPickerController(repository: repository);
      addTearDown(picker.dispose);

      await picker.pages.loadInitialIfNeeded();

      expect(idsOf(picker.candidates), <String>['t1', 't2']);
      picker.beginSession(<PersonalTopTaskSummary>[ongoingTask('t1')]);
      expect(picker.isSelected('t1'), isTrue);
      expect(picker.isSelected('t2'), isFalse);
      expect(picker.selectedCount, 1);
    });

    test('分页可达全部候选：以显式 hasMore 为准，不因名单上限截断', () async {
      final FakePersonalTopTasksRepository repository =
          FakePersonalTopTasksRepository(candidates: manyTasks(15));
      final PersonalTopTaskPickerController picker =
          PersonalTopTaskPickerController(repository: repository, pageSize: 10);
      addTearDown(picker.dispose);

      await picker.pages.loadInitialIfNeeded();
      expect(picker.candidates.length, 10);
      expect(picker.hasMore, isTrue);

      await picker.pages.loadMore();

      expect(picker.candidates.length, 15);
      expect(idsOf(picker.candidates).toSet().length, 15);
      expect(picker.hasMore, isFalse);
      expect(picker.loadedPages, 2);
      expect(repository.candidateOffsets, <int>[0, 10]);

      // 已到末尾不再请求下一页。
      await picker.pages.loadMore();
      expect(repository.candidateOffsets, <int>[0, 10]);
    });

    test('候选为空是成功结果：isEmpty 且不再请求', () async {
      final FakePersonalTopTasksRepository repository =
          FakePersonalTopTasksRepository();
      final PersonalTopTaskPickerController picker =
          PersonalTopTaskPickerController(repository: repository);
      addTearDown(picker.dispose);

      await picker.pages.loadInitialIfNeeded();

      expect(picker.isCandidateListEmpty, isTrue);
      expect(picker.hasMore, isFalse);
      expect(picker.loadError, isNull);
    });

    test('下一页失败保留已加载内容，重试后补齐', () async {
      final FakePersonalTopTasksRepository repository =
          FakePersonalTopTasksRepository(candidates: manyTasks(15));
      final PersonalTopTaskPickerController picker =
          PersonalTopTaskPickerController(repository: repository, pageSize: 10);
      addTearDown(picker.dispose);

      await picker.pages.loadInitialIfNeeded();
      repository.candidateFailure = const PersonalTopTasksFailure(
        kind: PersonalTopTasksFailureKind.unknown,
        message: '下一页失败',
      );
      await picker.pages.loadMore();

      expect(picker.candidates.length, 10);
      expect(picker.loadError, isNotNull);

      repository.candidateFailure = null;
      await picker.pages.retry();

      expect(picker.candidates.length, 15);
      expect(picker.loadError, isNull);
      expect(picker.hasMore, isFalse);
    });

    test('离开选择列表后再次进入复用已加载分页，不重复请求同一页', () async {
      final FakePersonalTopTasksRepository repository =
          FakePersonalTopTasksRepository(candidates: manyTasks(15));
      final PersonalTopTaskPickerController picker =
          PersonalTopTaskPickerController(repository: repository, pageSize: 10);
      addTearDown(picker.dispose);

      await picker.pages.loadInitialIfNeeded();
      picker.beginSession(<PersonalTopTaskSummary>[]);
      picker.endSession();
      picker.setVisible(false);

      picker.setVisible(true);
      await picker.pages.loadInitialIfNeeded();

      expect(repository.candidateOffsets, <int>[0]);
      expect(picker.candidates.length, 10);
    });
  });

  group('勾选：预勾选、跨页保留与顺序合并', () {
    test('进入时当前名单全部预勾选并显示已选数量', () {
      final FakePersonalTopTasksRepository repository =
          FakePersonalTopTasksRepository(candidates: manyTasks(3));
      final PersonalTopTaskPickerController picker =
          PersonalTopTaskPickerController(repository: repository);
      addTearDown(picker.dispose);

      picker.beginSession(<PersonalTopTaskSummary>[
        ongoingTask('t1'),
        ongoingTask('t3'),
      ]);

      expect(picker.isSelected('t1'), isTrue);
      expect(picker.isSelected('t2'), isFalse);
      expect(picker.isSelected('t3'), isTrue);
      expect(picker.selectedCount, 2);
      expect(picker.canSelectMore, isTrue);
    });

    test('存续条目保持相对顺序，新增按本次勾选顺序追加', () async {
      final FakePersonalTopTasksRepository repository =
          FakePersonalTopTasksRepository(candidates: manyTasks(6));
      final PersonalTopTaskPickerController picker =
          PersonalTopTaskPickerController(repository: repository, pageSize: 3);
      addTearDown(picker.dispose);
      await picker.pages.loadInitialIfNeeded();
      picker.beginSession(<PersonalTopTaskSummary>[
        ongoingTask('t1'),
        ongoingTask('t2'),
        ongoingTask('t3'),
      ]);

      // 移出一项，再新增两项。
      picker.toggle('t2');
      picker.toggle('t5');
      picker.toggle('t4');

      // 跨分页勾选保留：加载第二页后继续勾选。
      await picker.pages.loadMore();
      picker.toggle('t6');

      expect(picker.selectedCount, 5);
      expect(idsOf(picker.buildConfirmedSelection()), <String>[
        't1',
        't3',
        't5',
        't4',
        't6',
      ]);
    });

    test('取消勾选后重新勾选按新位置追加', () {
      final FakePersonalTopTasksRepository repository =
          FakePersonalTopTasksRepository(candidates: manyTasks(3));
      final PersonalTopTaskPickerController picker =
          PersonalTopTaskPickerController(repository: repository);
      addTearDown(picker.dispose);
      picker.beginSession(<PersonalTopTaskSummary>[
        ongoingTask('t1'),
        ongoingTask('t2'),
        ongoingTask('t3'),
      ]);

      picker.toggle('t1');
      expect(idsOf(picker.buildConfirmedSelection()), <String>['t2', 't3']);
      picker.toggle('t1');
      expect(idsOf(picker.buildConfirmedSelection()), <String>[
        't2',
        't3',
        't1',
      ]);
    });

    test('第 11 条勾选被拒绝：给出明确文字、数量不变、结果仍为十条', () {
      final FakePersonalTopTasksRepository repository =
          FakePersonalTopTasksRepository(candidates: manyTasks(11));
      final PersonalTopTaskPickerController picker =
          PersonalTopTaskPickerController(repository: repository);
      addTearDown(picker.dispose);
      picker.beginSession(manyTasks(10));

      expect(picker.canSelectMore, isFalse);
      picker.toggle('t11');

      expect(picker.selectedCount, 10);
      expect(picker.isSelected('t11'), isFalse);
      expect(picker.limitMessage, contains('最多 10 项'));
      expect(idsOf(picker.buildConfirmedSelection()).length, 10);

      // 取消一项后可以再加入。
      picker.toggle('t1');
      expect(picker.limitMessage, isNull);
      picker.toggle('t11');
      expect(picker.selectedCount, 10);
      expect(picker.isSelected('t11'), isTrue);
    });

    test('候选未加载到某个存续条目时，确认结果仍保留它', () async {
      final FakePersonalTopTasksRepository repository =
          FakePersonalTopTasksRepository(candidates: manyTasks(15));
      final PersonalTopTaskPickerController picker =
          PersonalTopTaskPickerController(repository: repository, pageSize: 5);
      addTearDown(picker.dispose);
      await picker.pages.loadInitialIfNeeded();

      // 已入选的第 12 项目前还没加载出来。
      picker.beginSession(<PersonalTopTaskSummary>[
        ongoingTask('t12', title: '第十二项'),
        ongoingTask('t1'),
      ]);
      picker.toggle('t2');

      final List<PersonalTopTaskSummary> confirmed = picker
          .buildConfirmedSelection();
      expect(idsOf(confirmed), <String>['t12', 't1', 't2']);
      expect(confirmed.first.title, '第十二项');
    });

    test('取消会话不改动已确认结果，重新进入按当前名单重新预勾选', () {
      final FakePersonalTopTasksRepository repository =
          FakePersonalTopTasksRepository(candidates: manyTasks(4));
      final PersonalTopTaskPickerController picker =
          PersonalTopTaskPickerController(repository: repository);
      addTearDown(picker.dispose);

      picker.beginSession(<PersonalTopTaskSummary>[ongoingTask('t1')]);
      picker.toggle('t2');
      picker.endSession();

      // 取消：调用方不采用本次结果；重新进入时按进入前的名单重新预勾选。
      picker.beginSession(<PersonalTopTaskSummary>[ongoingTask('t1')]);
      expect(idsOf(picker.buildConfirmedSelection()), <String>['t1']);
      expect(picker.limitMessage, isNull);
    });
  });
}
