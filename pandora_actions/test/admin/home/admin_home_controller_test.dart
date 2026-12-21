import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/home/admin_home_controller.dart';
import 'package:pandora_actions/admin/features/home/admin_home_models.dart';
import 'package:pandora_actions/admin/features/home/admin_home_repository.dart';

import 'fake_admin_home_repository.dart';

/// 固定业务日期时钟：2026-09-01 11:00（东八区）= 2026-09-01 03:00 UTC。
DateTime _clockSeptemberFirst() => DateTime.utc(2026, 9, 1, 3);

void main() {
  group('四项独立读取与失败隔离', () {
    test('默认未连接：四项都报暂不可用，绝不显示 0', () async {
      final AdminHomeController controller = AdminHomeController();
      await controller.load();

      for (final HomeMetricId id in HomeMetricId.countMetrics) {
        final MetricState<Object?> state = controller.stateOf(id);
        expect(state.phase, MetricPhase.failed, reason: '${id.label}不应为就绪');
        expect(state.failure!.kind, MetricFailureKind.unavailable);
        expect(state.value, isNull);
        expect(state.failure!.message, contains('暂不可用'));
      }
      expect(controller.hasUnavailableMetrics, isTrue);
      controller.dispose();
    });

    test('四项各自读取一次，真实零显示 0 而不是暂不可用', () async {
      final FakeAdminHomeRepository fake = FakeAdminHomeRepository(
        activeHeadcount: 12,
        departmentCount: 0,
        teamCount: 4,
        goalCount: 42,
      );
      final AdminHomeController controller = AdminHomeController(
        repository: fake,
        clock: _clockSeptemberFirst,
      );

      await controller.load();

      expect(controller.activeHeadcount.requireValue, 12);
      expect(controller.departmentCount.requireValue, 0);
      expect(controller.departmentCount.isReady, isTrue);
      expect(controller.teamCount.requireValue, 4);
      expect(controller.goalCount.requireValue, 42);
      expect(fake.callCounts[HomeMetricId.journalWall], isNull);
      for (final HomeMetricId id in HomeMetricId.countMetrics) {
        expect(fake.callCountOf(id), 1, reason: '${id.label}应只请求一次');
      }

      // 幂等：再次 load 不重复请求已就绪的指标。
      await controller.load();
      for (final HomeMetricId id in HomeMetricId.countMetrics) {
        expect(fake.callCountOf(id), 1);
      }
      controller.dispose();
    });

    test('团队数失败时只有该项暂不可用，其余照常显示真实数据', () async {
      final FakeAdminHomeRepository fake = FakeAdminHomeRepository(
        activeHeadcount: 7,
        departmentCount: 2,
        goalCount: 9,
      );
      fake.errors[HomeMetricId.teamCount] = const BackendUnavailable();

      final AdminHomeController controller = AdminHomeController(
        repository: fake,
        clock: _clockSeptemberFirst,
      );
      await controller.load();

      expect(controller.teamCount.isFailed, isTrue);
      expect(controller.teamCount.value, isNull);
      expect(controller.activeHeadcount.requireValue, 7);
      expect(controller.departmentCount.requireValue, 2);
      expect(controller.goalCount.requireValue, 9);
      expect(fake.callCounts[HomeMetricId.journalWall], isNull);
      controller.dispose();
    });

    test('读数为负数按不可信处理，不当成 0 也不做换算', () async {
      final FakeAdminHomeRepository fake = FakeAdminHomeRepository(
        goalCount: -3,
      );
      final AdminHomeController controller = AdminHomeController(
        repository: fake,
        clock: _clockSeptemberFirst,
      );
      await controller.load();

      expect(controller.goalCount.isFailed, isTrue);
      expect(controller.goalCount.failure!.kind, MetricFailureKind.invalidRead);
      expect(controller.goalCount.value, isNull);
      controller.dispose();
    });

    test('目标数按来源读数原样呈现，不做客户端加减', () async {
      final FakeAdminHomeRepository fake = FakeAdminHomeRepository(
        goalCount: 42,
      );
      final AdminHomeController controller = AdminHomeController(
        repository: fake,
        clock: _clockSeptemberFirst,
      );
      await controller.load();
      expect(controller.goalCount.requireValue, 42);

      fake.goalCount = 43;
      await controller.refresh();
      expect(controller.goalCount.requireValue, 43);
      controller.dispose();
    });
  });

  group('刷新、重试与过期响应', () {
    test('刷新保留旧值并更新为新读数', () async {
      final FakeAdminHomeRepository fake = FakeAdminHomeRepository(
        activeHeadcount: 1,
        teamCount: 5,
      );
      final AdminHomeController controller = AdminHomeController(
        repository: fake,
        clock: _clockSeptemberFirst,
      );
      await controller.load();

      fake.teamCount = 9;
      final Completer<void> gate = Completer<void>();
      fake.gates[HomeMetricId.teamCount] = gate;

      final Future<void> refreshing = controller.refresh();
      expect(controller.isRefreshing, isTrue);
      expect(controller.teamCount.requireValue, 5, reason: '刷新不遮旧值');

      gate.complete();
      await refreshing;
      expect(controller.isRefreshing, isFalse);
      expect(controller.teamCount.requireValue, 9);
      controller.dispose();
    });

    test('刷新作废旧世代：迟到的旧响应不回写', () async {
      final FakeAdminHomeRepository fake = FakeAdminHomeRepository(
        teamCount: 7,
      );
      fake.gates[HomeMetricId.teamCount] = Completer<void>();
      final AdminHomeController controller = AdminHomeController(
        repository: fake,
        clock: _clockSeptemberFirst,
      );

      final Future<void> first = controller.load();
      await settleAsync();
      expect(fake.callCountOf(HomeMetricId.teamCount), 1);

      fake.teamCount = 9;
      final Future<void> second = controller.refresh();
      await settleAsync();
      expect(fake.callCountOf(HomeMetricId.teamCount), 2);

      fake.gates[HomeMetricId.teamCount]!.complete();
      await first;
      await second;

      expect(controller.teamCount.requireValue, 9, reason: '旧世代的 7 必须被丢弃');
      controller.dispose();
    });

    test('单项重试只重读该项，其余指标数值与请求次数不变', () async {
      final FakeAdminHomeRepository fake = FakeAdminHomeRepository(
        activeHeadcount: 4,
        departmentCount: 2,
        teamCount: 6,
        goalCount: 1,
      );
      fake.errors[HomeMetricId.teamCount] = const BackendUnavailable();
      final AdminHomeController controller = AdminHomeController(
        repository: fake,
        clock: _clockSeptemberFirst,
      );
      await controller.load();
      expect(controller.teamCount.isFailed, isTrue);

      final Map<HomeMetricId, int> before = <HomeMetricId, int>{
        for (final HomeMetricId id in HomeMetricId.countMetrics)
          id: fake.callCountOf(id),
      };

      fake.errors.remove(HomeMetricId.teamCount);
      await controller.retry(HomeMetricId.teamCount);

      expect(controller.teamCount.requireValue, 6);
      expect(
        fake.callCountOf(HomeMetricId.teamCount),
        before[HomeMetricId.teamCount]! + 1,
      );
      for (final HomeMetricId id in HomeMetricId.countMetrics) {
        if (id == HomeMetricId.teamCount) {
          continue;
        }
        expect(fake.callCountOf(id), before[id], reason: '${id.label}不应被重读');
      }
      expect(controller.activeHeadcount.requireValue, 4);
      controller.dispose();
    });

    test('读取超时按失败呈现，重试可恢复', () async {
      final FakeAdminHomeRepository fake = FakeAdminHomeRepository(
        teamCount: 3,
      );
      fake.gates[HomeMetricId.teamCount] = Completer<void>();
      final AdminHomeController controller = AdminHomeController(
        repository: fake,
        clock: _clockSeptemberFirst,
        readTimeout: const Duration(milliseconds: 20),
      );

      await controller.load();

      expect(controller.teamCount.isFailed, isTrue);
      expect(controller.teamCount.failure!.kind, MetricFailureKind.timeout);
      expect(controller.teamCount.value, isNull);

      fake.gates.remove(HomeMetricId.teamCount);
      await controller.retry(HomeMetricId.teamCount);
      expect(controller.teamCount.requireValue, 3);
      controller.dispose();
    });

    test('失败项在刷新时回到读取中，就绪项保留旧值', () async {
      final FakeAdminHomeRepository fake = FakeAdminHomeRepository(
        teamCount: 8,
        goalCount: 2,
      );
      fake.errors[HomeMetricId.teamCount] = const BackendUnavailable();
      final AdminHomeController controller = AdminHomeController(
        repository: fake,
        clock: _clockSeptemberFirst,
      );
      await controller.load();
      expect(controller.teamCount.isFailed, isTrue);

      fake.errors.remove(HomeMetricId.teamCount);
      fake.gates[HomeMetricId.goalCount] = Completer<void>();
      final Future<void> refreshing = controller.refresh();

      expect(controller.teamCount.isLoading, isTrue);
      expect(controller.goalCount.requireValue, 2, reason: '就绪项保留旧值');

      fake.gates[HomeMetricId.goalCount]!.complete();
      await refreshing;
      expect(controller.teamCount.requireValue, 8);
      controller.dispose();
    });
  });

  group('生命周期与可见性', () {
    test('不可见时取消在途读取且不留常驻加载态，可见后补读', () async {
      final FakeAdminHomeRepository fake = FakeAdminHomeRepository(
        teamCount: 6,
      );
      for (final HomeMetricId id in HomeMetricId.countMetrics) {
        fake.gates[id] = Completer<void>();
      }
      final AdminHomeController controller = AdminHomeController(
        repository: fake,
        clock: _clockSeptemberFirst,
      );

      unawaited(controller.load());
      await settleAsync();
      expect(controller.isAnyLoading, isTrue);

      controller.setVisible(false);
      expect(controller.isAnyLoading, isFalse, reason: '不留常驻加载态');
      for (final HomeMetricId id in HomeMetricId.countMetrics) {
        expect(
          controller.stateOf(id).failure!.kind,
          MetricFailureKind.cancelled,
        );
      }

      // 迟到的旧响应不回写。
      fake.gates[HomeMetricId.teamCount]!.complete();
      await settleAsync();
      expect(controller.teamCount.isFailed, isTrue);

      // 再次可见：只补读尚未就绪的指标。
      fake.gates.clear();
      controller.setVisible(true);
      await settleAsync();
      expect(controller.teamCount.requireValue, 6);
      // `loading` 的首轮读取已被取消，不会把状态改回加载中或旧值。
      expect(controller.isAnyLoading, isFalse);
      controller.dispose();
    });

    test('dispose 后不再通知，迟到响应不回写', () async {
      final FakeAdminHomeRepository fake = FakeAdminHomeRepository(
        teamCount: 6,
      );
      fake.gates[HomeMetricId.teamCount] = Completer<void>();
      final AdminHomeController controller = AdminHomeController(
        repository: fake,
        clock: _clockSeptemberFirst,
      );

      int notifications = 0;
      controller.addListener(() => notifications++);

      final Future<void> loading = controller.load();
      controller.dispose();
      expect(controller.isDisposed, isTrue);

      fake.gates[HomeMetricId.teamCount]!.complete();
      await loading;

      expect(notifications, 0);
      expect(controller.teamCount.isLoading, isTrue, reason: '状态未被回写');
    });

    test('不可见时重试不发请求，也不丢弃已就绪的真实值', () async {
      final FakeAdminHomeRepository fake = FakeAdminHomeRepository(
        teamCount: 6,
      );
      final AdminHomeController controller = AdminHomeController(
        repository: fake,
        clock: _clockSeptemberFirst,
      );
      await controller.load();
      final int before = fake.callCountOf(HomeMetricId.teamCount);

      controller.setVisible(false);
      await controller.retry(HomeMetricId.teamCount);

      expect(fake.callCountOf(HomeMetricId.teamCount), before);
      expect(controller.teamCount.requireValue, 6);
      controller.dispose();
    });

    test('不可见时对未就绪指标的重试只如实标记取消', () async {
      final FakeAdminHomeRepository fake = FakeAdminHomeRepository(
        teamCount: 6,
      );
      fake.errors[HomeMetricId.teamCount] = const BackendUnavailable();
      final AdminHomeController controller = AdminHomeController(
        repository: fake,
        clock: _clockSeptemberFirst,
      );
      await controller.load();
      expect(controller.teamCount.isFailed, isTrue);
      final int before = fake.callCountOf(HomeMetricId.teamCount);

      controller.setVisible(false);
      await controller.retry(HomeMetricId.teamCount);

      expect(fake.callCountOf(HomeMetricId.teamCount), before);
      expect(controller.teamCount.failure!.kind, MetricFailureKind.cancelled);
      controller.dispose();
    });
  });
}
