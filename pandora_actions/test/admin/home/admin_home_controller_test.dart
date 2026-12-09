import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/home/admin_home_controller.dart';
import 'package:pandora_actions/admin/features/home/admin_home_models.dart';
import 'package:pandora_actions/admin/features/home/admin_home_repository.dart';
import 'package:pandora_actions/admin/features/home/journal_wall.dart';

import 'fake_admin_home_repository.dart';

/// 固定业务日期时钟：2026-09-01 11:00（东八区）= 2026-09-01 03:00 UTC。
DateTime _clockSeptemberFirst() => DateTime.utc(2026, 9, 1, 3);

void main() {
  group('五项独立读取与失败隔离', () {
    test('默认未连接：五项都报暂不可用，绝不显示 0', () async {
      final AdminHomeController controller = AdminHomeController();
      await controller.load();

      for (final HomeMetricId id in HomeMetricId.values) {
        final MetricState<Object?> state = controller.stateOf(id);
        expect(state.phase, MetricPhase.failed, reason: '${id.label}不应为就绪');
        expect(state.failure!.kind, MetricFailureKind.unavailable);
        expect(state.value, isNull);
        expect(state.failure!.message, contains('暂不可用'));
      }
      expect(controller.hasUnavailableMetrics, isTrue);
      controller.dispose();
    });

    test('五项各自读取一次，真实零显示 0 而不是暂不可用', () async {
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
      expect(controller.journalWall.isReady, isTrue);
      for (final HomeMetricId id in HomeMetricId.values) {
        expect(fake.callCountOf(id), 1, reason: '${id.label}应只请求一次');
      }

      // 幂等：再次 load 不重复请求已就绪的指标。
      await controller.load();
      for (final HomeMetricId id in HomeMetricId.values) {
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
      expect(controller.journalWall.isReady, isTrue);
      controller.dispose();
    });

    test('绿墙被权限拒绝时只影响绿墙，其余指标照常', () async {
      final FakeAdminHomeRepository fake = FakeAdminHomeRepository(
        activeHeadcount: 3,
        departmentCount: 1,
        teamCount: 1,
        goalCount: 1,
      );
      fake.errors[HomeMetricId.journalWall] = const MetricDenied();

      final AdminHomeController controller = AdminHomeController(
        repository: fake,
        clock: _clockSeptemberFirst,
      );
      await controller.load();

      expect(controller.journalWall.isDenied, isTrue);
      expect(controller.journalWall.value, isNull);
      expect(controller.activeHeadcount.requireValue, 3);
      expect(controller.teamCount.requireValue, 1);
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

  group('绿墙读取窗口与按日聚合', () {
    test('默认窗口为包含当前月的八个自然月', () async {
      final FakeAdminHomeRepository fake = FakeAdminHomeRepository();
      final AdminHomeController controller = AdminHomeController(
        repository: fake,
        clock: _clockSeptemberFirst,
      );
      await controller.load();

      expect(controller.readTimeout, const Duration(seconds: 10));
      expect(controller.businessToday(), DateTime.utc(2026, 9, 1));
      expect(controller.greenWallWindowStart(), DateTime.utc(2026, 2, 1));
      expect(fake.lastWallFrom, DateTime.utc(2026, 2, 1));
      expect(fake.lastWallTo, DateTime.utc(2026, 9, 1));

      final JournalWallData data = controller.journalWall.requireValue;
      expect(data.dayCount, 213);
      expect(data.maxCount, 0);
      expect(data.hasCoverageGap, isFalse);
      for (final JournalDayCount day in data.days) {
        expect(day.count, 0, reason: '未返回的日期在声明覆盖范围内按真实 0 条');
      }
      controller.dispose();
    });

    test('八个月窗口跨年仍从七个月前的月初开始', () async {
      final fake = FakeAdminHomeRepository();
      final controller = AdminHomeController(
        repository: fake,
        clock: () => DateTime.utc(2026, 1, 15, 4),
      );
      addTearDown(controller.dispose);
      await controller.load();

      expect(fake.lastWallFrom, DateTime.utc(2025, 6, 1));
      expect(fake.lastWallTo, DateTime.utc(2026, 1, 15));
      expect(
        controller.journalWall.requireValue.days.last.businessDate,
        DateTime.utc(2026, 1, 15),
      );
    });

    test('业务日期按东八区换算：UTC 前一天晚上属于次日业务日期', () async {
      final FakeAdminHomeRepository fake = FakeAdminHomeRepository();
      final AdminHomeController controller = AdminHomeController(
        repository: fake,
        clock: () => DateTime.utc(2026, 8, 31, 20, 30),
      );
      await controller.load();

      expect(fake.lastWallTo, DateTime.utc(2026, 9, 1));
      expect(fake.lastWallFrom, DateTime.utc(2026, 2, 1));
      controller.dispose();
    });

    test('窗口月数可配置并夹在允许范围内', () async {
      expect(AdminHomeController.defaultGreenWallMonths, 8);
      final FakeAdminHomeRepository fake = FakeAdminHomeRepository();
      final AdminHomeController controller = AdminHomeController(
        repository: fake,
        clock: _clockSeptemberFirst,
        greenWallMonths: 0,
      );
      await controller.load();
      expect(
        controller.greenWallMonths,
        AdminHomeController.minGreenWallMonths,
      );
      expect(fake.lastWallFrom, DateTime.utc(2026, 9, 1));
      controller.dispose();
    });

    test('服务端覆盖更窄时只显示交集，不为未覆盖日期补 0', () async {
      final FakeAdminHomeRepository fake = FakeAdminHomeRepository(
        wallBuilder: (DateTime from, DateTime to) => JournalWallRead(
          from: DateTime.utc(2026, 8, 1),
          to: DateTime.utc(2026, 9, 1),
          days: <JournalDayCount>[
            JournalDayCount(businessDate: DateTime.utc(2026, 8, 1), count: 3),
          ],
        ),
      );
      final AdminHomeController controller = AdminHomeController(
        repository: fake,
        clock: _clockSeptemberFirst,
      );
      await controller.load();

      final JournalWallData data = controller.journalWall.requireValue;
      expect(data.displayStart, DateTime.utc(2026, 8, 1));
      expect(data.displayEnd, DateTime.utc(2026, 9, 1));
      expect(data.hasCoverageGap, isTrue);
      expect(data.dayCount, 32);
      expect(data.countOn(DateTime.utc(2026, 8, 1)), 3);
      expect(data.countOn(DateTime.utc(2026, 8, 2)), 0);
      expect(
        data.countOn(DateTime.utc(2026, 7, 15)),
        isNull,
        reason: '服务端未声明的范围不显示为 0',
      );
      controller.dispose();
    });

    test('同一业务日期出现多个值按不可信处理：不求和、不重复计数', () async {
      final FakeAdminHomeRepository fake = FakeAdminHomeRepository(
        wallBuilder: (DateTime from, DateTime to) => JournalWallRead(
          from: from,
          to: to,
          days: <JournalDayCount>[
            JournalDayCount(businessDate: DateTime.utc(2026, 9, 1), count: 1),
            JournalDayCount(businessDate: DateTime.utc(2026, 9, 1), count: 1),
          ],
        ),
      );
      final AdminHomeController controller = AdminHomeController(
        repository: fake,
        clock: _clockSeptemberFirst,
      );
      await controller.load();

      expect(controller.journalWall.isFailed, isTrue);
      expect(
        controller.journalWall.failure!.kind,
        MetricFailureKind.invalidRead,
      );
      expect(controller.journalWall.value, isNull);
      controller.dispose();
    });

    test('读数超出服务端声明范围按不可信处理', () async {
      final FakeAdminHomeRepository fake = FakeAdminHomeRepository(
        wallBuilder: (DateTime from, DateTime to) => JournalWallRead(
          from: DateTime.utc(2026, 8, 1),
          to: DateTime.utc(2026, 9, 1),
          days: <JournalDayCount>[
            JournalDayCount(businessDate: DateTime.utc(2026, 7, 31), count: 2),
          ],
        ),
      );
      final AdminHomeController controller = AdminHomeController(
        repository: fake,
        clock: _clockSeptemberFirst,
      );
      await controller.load();

      expect(
        controller.journalWall.failure!.kind,
        MetricFailureKind.invalidRead,
      );
      controller.dispose();
    });

    test('按日条数换算成展示数据：最大值为最深，深浅随条数单调', () async {
      final FakeAdminHomeRepository fake = FakeAdminHomeRepository(
        wallBuilder: (DateTime from, DateTime to) => JournalWallRead(
          from: from,
          to: to,
          days: <JournalDayCount>[
            JournalDayCount(businessDate: DateTime.utc(2026, 8, 20), count: 1),
            JournalDayCount(businessDate: DateTime.utc(2026, 8, 21), count: 5),
          ],
        ),
      );
      final AdminHomeController controller = AdminHomeController(
        repository: fake,
        clock: _clockSeptemberFirst,
      );
      await controller.load();

      final JournalWallData data = controller.journalWall.requireValue;
      expect(data.maxCount, 5);
      final JournalWallScale scale = JournalWallScale(data.maxCount);
      expect(scale.shadeFor(0), 0);
      expect(scale.shadeFor(1), greaterThan(0));
      expect(scale.shadeFor(1), lessThan(scale.shadeFor(5)));
      expect(scale.shadeFor(5), 1);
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
        for (final HomeMetricId id in HomeMetricId.values)
          id: fake.callCountOf(id),
      };

      fake.errors.remove(HomeMetricId.teamCount);
      await controller.retry(HomeMetricId.teamCount);

      expect(controller.teamCount.requireValue, 6);
      expect(
        fake.callCountOf(HomeMetricId.teamCount),
        before[HomeMetricId.teamCount]! + 1,
      );
      for (final HomeMetricId id in HomeMetricId.values) {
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
      for (final HomeMetricId id in HomeMetricId.values) {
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
      for (final HomeMetricId id in HomeMetricId.values) {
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
