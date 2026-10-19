import 'package:flutter_test/flutter_test.dart';

import 'package:pandora_actions/field/features/journal/domain/journal_failure.dart';
import 'package:pandora_actions/field/features/journal/domain/journal_repository.dart';
import 'package:pandora_actions/field/features/journal/state/journal_history_controller.dart';

import 'support/journal_test_support.dart';

/// 分页实现可以选择把失败上抛；结果状态一律以 `error` 为准。
Future<void> settle(Future<void> future) async {
  try {
    await future;
  } catch (_) {
    // 期望中的失败：断言在 error / 已加载内容上做。
  }
}

void main() {
  group('历史列表：读取与阶段', () {
    test('首批读取后按日期倒序呈现，末页由 hasMore 给出', () async {
      final FakeJournalRepository repository = FakeJournalRepository(
        history: sampleHistory(count: 3),
      );
      final JournalHistoryController controller = JournalHistoryController(
        repository: repository,
        pageSize: 10,
      );

      await controller.loadInitialIfNeeded();

      expect(controller.hasLoadedOnce, isTrue);
      expect(controller.phase, JournalHistoryPhase.ready);
      expect(controller.items.length, 3);
      expect(
        controller.items.first.businessDate.isAfter(
          controller.items.last.businessDate,
        ),
        isTrue,
      );
      expect(controller.hasMore, isFalse);
      expect(controller.isEmpty, isFalse);
      controller.dispose();
    });

    test('空结果是真实空态：不填占位条目', () async {
      final FakeJournalRepository repository = FakeJournalRepository();
      final JournalHistoryController controller = JournalHistoryController(
        repository: repository,
        pageSize: 10,
      );

      await controller.loadInitialIfNeeded();

      expect(controller.phase, JournalHistoryPhase.empty);
      expect(controller.items, isEmpty);
      expect(controller.hasMore, isFalse);
      expect(controller.hasLoadedOnce, isTrue);
      controller.dispose();
    });

    test('读取失败：如实失败并可重试成功', () async {
      final FakeJournalRepository repository = FakeJournalRepository(
        history: sampleHistory(count: 2),
        historyFailure: const JournalFailure(
          JournalFailureKind.unexpected,
          '历史读取失败',
        ),
      );
      final JournalHistoryController controller = JournalHistoryController(
        repository: repository,
        pageSize: 10,
      );

      await settle(controller.loadInitialIfNeeded());
      expect(controller.phase, JournalHistoryPhase.failed);
      expect(controller.failureMessage, '历史读取失败');
      expect(controller.items, isEmpty);

      repository.historyFailure = null;
      await controller.retry();
      expect(controller.phase, JournalHistoryPhase.ready);
      expect(controller.items.length, 2);
      expect(controller.failureMessage, isNull);
      controller.dispose();
    });

    test('无权限时是权限态而不是普通失败', () async {
      final FakeJournalRepository repository = FakeJournalRepository(
        historyFailure: const JournalFailure(
          JournalFailureKind.permissionDenied,
          '当前账号无权查看日志',
        ),
      );
      final JournalHistoryController controller = JournalHistoryController(
        repository: repository,
        pageSize: 10,
      );

      await settle(controller.loadInitialIfNeeded());
      expect(controller.phase, JournalHistoryPhase.denied);
      controller.dispose();
    });

    test('未连接默认实现导致真实失败，不显示为空历史', () async {
      final JournalHistoryController controller = JournalHistoryController(
        repository: const UnavailableJournalRepository(),
        pageSize: 10,
      );
      await settle(controller.loadInitialIfNeeded());
      expect(controller.phase, JournalHistoryPhase.failed);
      expect(controller.failureMessage, contains('暂时无法读取'));
      expect(controller.items, isEmpty);
      controller.dispose();
    });
  });

  group('历史列表：分页按需加载', () {
    test('滚动到末尾附近才加载下一页，不重复请求同一页', () async {
      final FakeJournalRepository repository = FakeJournalRepository(
        history: sampleHistory(count: 25),
      );
      final JournalHistoryController controller = JournalHistoryController(
        repository: repository,
        pageSize: 10,
      );

      await controller.loadInitialIfNeeded();
      expect(controller.items.length, 10);
      expect(controller.hasMore, isTrue);
      expect(repository.historyCallCount, 1);

      await controller.loadMore();
      expect(controller.items.length, 20);
      await controller.loadMore();
      expect(controller.items.length, 25);
      expect(controller.hasMore, isFalse);

      expect(repository.historyOffsets, <int>[0, 10, 20]);
      expect(repository.historyCallCount, 3);

      // 已到末尾：不再发起请求，也不重复呈现加载中。
      await controller.loadMore();
      expect(repository.historyCallCount, 3);
      expect(controller.isLoadingNext, isFalse);
      controller.dispose();
    });

    test('同一查询下重新进入复用已加载数据', () async {
      final FakeJournalRepository repository = FakeJournalRepository(
        history: sampleHistory(count: 5),
      );
      final JournalHistoryController controller = JournalHistoryController(
        repository: repository,
        pageSize: 10,
      );

      await controller.loadInitialIfNeeded();
      await controller.loadInitialIfNeeded();

      expect(repository.historyCallCount, 1);
      expect(controller.items.length, 5);
      controller.dispose();
    });

    test('下一页失败：保留已加载内容、不显示为已到末尾、可重试', () async {
      final FakeJournalRepository repository = FakeJournalRepository(
        history: sampleHistory(count: 25),
      );
      final JournalHistoryController controller = JournalHistoryController(
        repository: repository,
        pageSize: 10,
      );
      await controller.loadInitialIfNeeded();

      repository.historyFailure = const JournalFailure(
        JournalFailureKind.unexpected,
        '第二页失败',
      );
      await settle(controller.loadMore());

      expect(controller.items.length, 10);
      expect(controller.hasMore, isTrue);
      expect(controller.phase, JournalHistoryPhase.ready);
      expect(controller.failureMessage, '第二页失败');

      repository.historyFailure = null;
      await controller.retry();
      expect(controller.items.length, 20);
      expect(controller.failureMessage, isNull);
      controller.dispose();
    });

    test('显式刷新从当前查询首批重建，不混合新旧分页', () async {
      final FakeJournalRepository repository = FakeJournalRepository(
        history: sampleHistory(count: 25),
      );
      final JournalHistoryController controller = JournalHistoryController(
        repository: repository,
        pageSize: 10,
      );
      await controller.loadInitialIfNeeded();
      await controller.loadMore();
      expect(controller.items.length, 20);
      expect(controller.loadedPages, 2);

      await controller.refresh();

      expect(controller.items.length, 10);
      expect(repository.historyOffsets.last, 0);
      expect(controller.loadedPages, 1);
      controller.dispose();
    });
  });

  group('历史列表：可见性与生命周期', () {
    test('可见性如实传达给分页控制器', () async {
      final FakeJournalRepository repository = FakeJournalRepository(
        history: sampleHistory(count: 3),
      );
      final JournalHistoryController controller = JournalHistoryController(
        repository: repository,
        pageSize: 10,
      );
      await controller.loadInitialIfNeeded();
      expect(controller.isVisible, isTrue);

      controller.setVisible(false);
      expect(controller.isVisible, isFalse);

      controller.setVisible(true);
      expect(controller.isVisible, isTrue);
      controller.dispose();
    });

    test('销毁后不再对外通知，也不抛异常', () async {
      final FakeJournalRepository repository = FakeJournalRepository(
        history: sampleHistory(count: 3),
      );
      final JournalHistoryController controller = JournalHistoryController(
        repository: repository,
        pageSize: 10,
      );
      await controller.loadInitialIfNeeded();

      int notifications = 0;
      controller.addListener(() {
        notifications++;
      });
      controller.dispose();

      expect(notifications, 0);
    });
  });
}
