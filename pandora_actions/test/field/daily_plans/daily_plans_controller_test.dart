import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/daily_plans/daily_plan_models.dart';
import 'package:pandora_actions/field/features/daily_plans/daily_plans_controller.dart';

import 'support.dart';

void main() {
  test('跨月事项在覆盖日显示，移动后保留时间和跨度', () async {
    final start = testBusinessTime.toInstant(
      DateTime.utc(2026, 11, 30, 14, 30),
    );
    final end = testBusinessTime.toInstant(DateTime.utc(2026, 12, 2, 16, 45));
    final plan = DailyPlan(
      id: 42,
      content: '跨月事项',
      startInstant: start,
      endInstant: end,
    );
    final repo = FakeDailyPlansRepository(plans: [plan]);
    final controller = testController(repository: repo);
    addTearDown(controller.dispose);
    await controller.ensureLoaded();
    expect(controller.plansOnDay(DateTime.utc(2026, 12, 1)), contains(plan));
    final moved = await controller.move(plan, DateTime.utc(2026, 12, 1));
    expect(
      moved.endInstant.difference(moved.startInstant),
      end.difference(start),
    );
    expect(
      testBusinessTime.toWall(moved.startInstant),
      DateTime.utc(2026, 12, 1, 14, 30),
    );
    expect(
      testBusinessTime.toWall(moved.endInstant),
      DateTime.utc(2026, 12, 3, 16, 45),
    );
    expect(controller.plansOnDay(DateTime.utc(2026, 11, 30)), isEmpty);
    expect(controller.plansOnDay(DateTime.utc(2026, 12, 3)), contains(moved));
  });

  group('每日事项月缓存与显示', () {
    test('两条件不生成隐藏计数', () async {
      final DailyPlan a = testPlan(1, DateTime.utc(2026, 11, 5, 9));
      final DailyPlan b = testPlan(2, DateTime.utc(2026, 11, 5, 10));
      final repo = FakeDailyPlansRepository(plans: <DailyPlan>[a, b]);
      final controller = testController(repository: repo);
      addTearDown(controller.dispose);
      await controller.ensureLoaded();
      expect(
        controller.visiblePlansOnDay(DateTime.utc(2026, 11, 5)),
        <DailyPlan>[a, b],
      );
      expect(controller.hiddenPlansOnDay(DateTime.utc(2026, 11, 5)), isEmpty);
      expect(controller.plansOnDay(DateTime.utc(2026, 11, 5)), <DailyPlan>[
        a,
        b,
      ]);
    });

    test('五条同刻按开始时刻和id稳定排序且只取前两条', () async {
      final DateTime same = DateTime.utc(2026, 11, 5, 9);
      final List<DailyPlan> plans = <DailyPlan>[
        testPlan(5, same, content: 'id5'),
        testPlan(2, same, content: 'id2'),
        testPlan(4, same, content: 'id4'),
        testPlan(3, same, content: 'id3'),
        testPlan(1, same, content: 'id1'),
      ];
      final repo = FakeDailyPlansRepository(plans: plans);
      final controller = testController(repository: repo);
      addTearDown(controller.dispose);
      await controller.ensureLoaded();
      final visible = controller.visiblePlansOnDay(DateTime.utc(2026, 11, 5));
      final hidden = controller.hiddenPlansOnDay(DateTime.utc(2026, 11, 5));
      expect(visible.map((DailyPlan plan) => plan.id), <int>[1, 2]);
      expect(hidden.map((DailyPlan plan) => plan.id), <int>[3, 4, 5]);
    });

    test('完整数组整体替换月快照且空数组是空态', () async {
      final repo = FakeDailyPlansRepository(
        plans: <DailyPlan>[testPlan(1, DateTime.utc(2026, 11, 5, 9))],
      );
      final controller = testController(repository: repo);
      addTearDown(controller.dispose);
      await controller.ensureLoaded();
      expect(controller.currentPlans, hasLength(1));
      repo.plans = <DailyPlan>[];
      await controller.refresh();
      expect(controller.currentPlans, isEmpty);
      expect(controller.phase, DailyPlansPhase.empty);
    });
  });

  group('表单零点、拖动时刻与写入', () {
    test('新建提交业务日零点并更新月历', () async {
      final repo = FakeDailyPlansRepository();
      final controller = testController(repository: repo);
      addTearDown(controller.dispose);
      await controller.ensureLoaded();
      await controller.create(
        draftFor(DateTime.utc(2026, 11, 6), content: ' 新事项 '),
      );
      expect(repo.creates.single.content, '新事项');
      expect(
        DailyPlanTimes.encodeInstant(
          controller.businessTime,
          repo.creates.single.startInstant,
        ),
        '2026-11-05T16:00:00.000Z',
      );
      expect(
        controller.plansOnDay(DateTime.utc(2026, 11, 6)).single.content,
        '新事项',
      );
    });

    test('表单编辑提交目标日零点且不保留旧14:30:45.123', () async {
      final DailyPlan old = testPlan(
        1,
        DateTime.utc(2026, 11, 5, 14, 30, 45, 123),
        content: '旧内容',
      );
      final repo = FakeDailyPlansRepository(plans: <DailyPlan>[old]);
      final controller = testController(repository: repo);
      addTearDown(controller.dispose);
      await controller.ensureLoaded();
      await controller.updatePlan(
        plan: old,
        draft: draftFor(DateTime.utc(2026, 11, 6), content: '新内容'),
      );
      expect(
        DailyPlanTimes.encodeInstant(
          controller.businessTime,
          repo.updates.single.startInstant!,
        ),
        '2026-11-05T16:00:00.000Z',
      );
      expect(repo.updates.single.content, '新内容');
    });

    test('仅改内容仍按原业务日零点提交', () async {
      final DailyPlan old = testPlan(
        1,
        DateTime.utc(2026, 11, 5, 14, 30, 45, 123),
      );
      final repo = FakeDailyPlansRepository(plans: <DailyPlan>[old]);
      final controller = testController(repository: repo);
      addTearDown(controller.dispose);
      await controller.ensureLoaded();
      await controller.updatePlan(
        plan: old,
        draft: draftFor(DateTime.utc(2026, 11, 5), content: '只改内容'),
      );
      expect(
        DailyPlanTimes.encodeInstant(
          controller.businessTime,
          repo.updates.single.startInstant!,
        ),
        '2026-11-04T16:00:00.000Z',
      );
    });

    test('拖动只改日期并保留14:30:45.123', () async {
      final DailyPlan old = testPlan(
        1,
        DateTime.utc(2026, 11, 5, 14, 30, 45, 123),
      );
      final repo = FakeDailyPlansRepository(plans: <DailyPlan>[old]);
      final controller = testController(repository: repo);
      addTearDown(controller.dispose);
      await controller.ensureLoaded();
      await controller.move(old, DateTime.utc(2026, 11, 6));
      expect(
        DailyPlanTimes.encodeInstant(
          controller.businessTime,
          repo.updates.single.startInstant!,
        ),
        '2026-11-06T06:30:45.123Z',
      );
    });

    test('空内容不发写入请求', () async {
      final repo = FakeDailyPlansRepository();
      final controller = testController(repository: repo);
      addTearDown(controller.dispose);
      await expectLater(
        controller.create(draftFor(DateTime.utc(2026, 11, 6), content: '  ')),
        throwsA(isA<DailyPlansFailure>()),
      );
      expect(repo.creates, isEmpty);
    });
  });

  group('刷新、坏数据与在途写入', () {
    test('旧读取失败迟于写入成功时重读且不保留过期错误', () async {
      final plan = testPlan(1, DateTime.utc(2026, 11, 5, 9));
      final repo = FakeDailyPlansRepository(plans: [plan]);
      final controller = testController(repository: repo);
      addTearDown(controller.dispose);
      await controller.ensureLoaded();
      final stale = Completer<List<DailyPlan>>();
      var targetReads = 0;
      final november = DailyPlanTimes.monthRange(
        testBusinessTime,
        DateTime.utc(2026, 11),
      );
      repo.onRead = (start, end) {
        if (start == november.start && ++targetReads == 1) return stale.future;
        return Future.value(
          repo.plans
              .where(
                (p) =>
                    !p.startInstant.isBefore(start) &&
                    p.startInstant.isBefore(end),
              )
              .toList(),
        );
      };
      final refresh = controller.refresh();
      final moved = await controller.move(plan, DateTime.utc(2026, 11, 6));
      stale.completeError(
        const DailyPlansFailure(DailyPlansFailureKind.network, '旧读取失败'),
      );
      await refresh;
      await pumpEventQueue(times: 8);
      expect(targetReads, greaterThanOrEqualTo(2));
      expect(controller.failure, isNull);
      expect(controller.plansOnDay(DateTime.utc(2026, 11, 6)), contains(moved));
    });

    test('刷新中保留完整快照并只标记refreshing', () async {
      final DailyPlan plan = testPlan(1, DateTime.utc(2026, 11, 5, 9));
      final repo = FakeDailyPlansRepository(plans: <DailyPlan>[plan]);
      final controller = testController(repository: repo);
      addTearDown(controller.dispose);
      await controller.ensureLoaded();
      final Completer<List<DailyPlan>> pending = Completer<List<DailyPlan>>();
      repo.onRead = (DateTime start, DateTime end) {
        if (start ==
            DailyPlanTimes.monthRange(
              testBusinessTime,
              DateTime.utc(2026, 11),
            ).start) {
          return pending.future;
        }
        return Future<List<DailyPlan>>.value(const <DailyPlan>[]);
      };
      final Future<void> refreshing = controller.refresh();
      expect(controller.phase, DailyPlansPhase.refreshing);
      expect(controller.currentPlans, <DailyPlan>[plan]);
      pending.complete(<DailyPlan>[plan]);
      await refreshing;
      expect(controller.currentPlans, <DailyPlan>[plan]);
    });

    test('网络中断或坏解析不发布部分快照并保留最近完整快照', () async {
      final DailyPlan plan = testPlan(1, DateTime.utc(2026, 11, 5, 9));
      final repo = FakeDailyPlansRepository(plans: <DailyPlan>[plan]);
      final controller = testController(repository: repo);
      addTearDown(controller.dispose);
      await controller.ensureLoaded();
      repo.onRead = (_, _) => Future<List<DailyPlan>>.error(
        const DailyPlansFailure(
          DailyPlansFailureKind.malformed,
          '每日事项数据暂时无法读取，请重试。',
        ),
      );
      await controller.refresh();
      expect(controller.currentPlans, <DailyPlan>[plan]);
      expect(controller.failure, isNotNull);
    });

    test('同账号刷新不取消在途POST且旧GET不覆盖新建事项', () async {
      final DailyPlan created = testPlan(
        9,
        DateTime.utc(2026, 11, 6, 9),
        content: '新建事项',
      );
      final repo = FakeDailyPlansRepository();
      final controller = testController(repository: repo);
      addTearDown(controller.dispose);
      await controller.ensureLoaded();
      final Completer<DailyPlan> create = Completer<DailyPlan>();
      repo.onCreate = (_, _) => create.future;
      final Future<DailyPlan> creating = controller.create(
        draftFor(DateTime.utc(2026, 11, 6), content: '新建事项'),
      );
      final Completer<List<DailyPlan>> staleRead = Completer<List<DailyPlan>>();
      int novemberReads = 0;
      repo.onRead = (DateTime start, DateTime end) {
        if (start ==
            DailyPlanTimes.monthRange(
              testBusinessTime,
              DateTime.utc(2026, 11),
            ).start) {
          novemberReads++;
          if (novemberReads == 1) return staleRead.future;
          return Future<List<DailyPlan>>.value(<DailyPlan>[created]);
        }
        return Future<List<DailyPlan>>.value(const <DailyPlan>[]);
      };
      final Future<void> refreshing = controller.refresh();
      create.complete(created);
      await creating;
      staleRead.complete(const <DailyPlan>[]);
      await refreshing;
      await pumpEventQueue(times: 8);
      expect(controller.plansOnDay(DateTime.utc(2026, 11, 6)), isNotEmpty);
      expect(
        controller.currentPlans.map((DailyPlan plan) => plan.id),
        contains(9),
      );
    });

    test('同账号刷新不取消在途DELETE且旧GET不恢复已删除事项', () async {
      final DailyPlan plan = testPlan(
        1,
        DateTime.utc(2026, 11, 5, 9),
        content: '待删除',
      );
      final repo = FakeDailyPlansRepository(plans: <DailyPlan>[plan]);
      final controller = testController(repository: repo);
      addTearDown(controller.dispose);
      await controller.ensureLoaded();
      final Completer<void> delete = Completer<void>();
      repo.onDelete = (_) => delete.future;
      final Future<void> deleting = controller.deletePlan(plan);
      final Completer<List<DailyPlan>> staleRead = Completer<List<DailyPlan>>();
      int novemberReads = 0;
      repo.onRead = (DateTime start, DateTime end) {
        if (start ==
            DailyPlanTimes.monthRange(
              testBusinessTime,
              DateTime.utc(2026, 11),
            ).start) {
          novemberReads++;
          if (novemberReads == 1) return staleRead.future;
          return Future<List<DailyPlan>>.value(const <DailyPlan>[]);
        }
        return Future<List<DailyPlan>>.value(const <DailyPlan>[]);
      };
      final Future<void> refreshing = controller.refresh();
      delete.complete();
      await deleting;
      staleRead.complete(<DailyPlan>[plan]);
      await refreshing;
      await pumpEventQueue(times: 8);
      expect(controller.plansOnDay(DateTime.utc(2026, 11, 5)), isEmpty);
      expect(controller.currentPlans, isEmpty);
    });

    test('同账号刷新不取消在途PATCH且旧GET不覆盖已提交日期', () async {
      final DailyPlan original = testPlan(
        1,
        DateTime.utc(2026, 11, 5, 14, 30, 45, 123),
      );
      final repo = FakeDailyPlansRepository(plans: <DailyPlan>[original]);
      final controller = testController(repository: repo);
      addTearDown(controller.dispose);
      await controller.ensureLoaded();
      final Completer<DailyPlan> update = Completer<DailyPlan>();
      repo.onUpdate = (_, _, _) => update.future;
      final Future<DailyPlan> moving = controller.move(
        original,
        DateTime.utc(2026, 11, 6),
      );
      final DailyPlan moved = original.copyWith(
        startInstant: testInstant(2026, 11, 6, 14, 30, 45, 123),
        endInstant: testInstant(2026, 11, 6, 14, 30, 45, 123),
      );
      final Completer<List<DailyPlan>> staleRead = Completer<List<DailyPlan>>();
      int novemberReads = 0;
      repo.onRead = (DateTime start, DateTime end) {
        if (start ==
            DailyPlanTimes.monthRange(
              testBusinessTime,
              DateTime.utc(2026, 11),
            ).start) {
          novemberReads++;
          if (novemberReads == 1) return staleRead.future;
          return Future<List<DailyPlan>>.value(<DailyPlan>[moved]);
        }
        return Future<List<DailyPlan>>.value(const <DailyPlan>[]);
      };
      final Future<void> refreshing = controller.refresh();
      update.complete(moved);
      expect(await moving, moved);
      staleRead.complete(<DailyPlan>[original]);
      await refreshing;
      await pumpEventQueue(times: 8);
      expect(controller.plansOnDay(DateTime.utc(2026, 11, 6)), isNotEmpty);
      expect(controller.plansOnDay(DateTime.utc(2026, 11, 5)), isEmpty);
    });
  });

  group('可见性与账号隔离', () {
    test('不可见后丢弃迟到读取并停止加载态', () async {
      final repo = FakeDailyPlansRepository();
      final DailyPlan plan = testPlan(1, DateTime.utc(2026, 11, 5, 9));
      final Completer<List<DailyPlan>> pending = Completer<List<DailyPlan>>();
      repo.onRead = (_, _) => pending.future;
      final controller = testController(repository: repo);
      addTearDown(controller.dispose);
      final Future<void> loading = controller.ensureLoaded();
      controller.setVisible(false);
      pending.complete(<DailyPlan>[plan]);
      await loading;
      expect(controller.currentPlans, isEmpty);
      expect(controller.phase, DailyPlansPhase.idle);
    });

    test('A读取在途时切换账号只显示B的数据', () async {
      final FakeDailyPlansRepository repo = FakeDailyPlansRepository();
      final Completer<List<DailyPlan>> pendingA = Completer<List<DailyPlan>>();
      repo.onRead = (_, _) => pendingA.future;
      final DailyPlansController controller = testController(
        repository: repo,
        sessionKey: 'A',
      );
      addTearDown(controller.dispose);
      final Future<void> loadingA = controller.ensureLoaded();
      repo.plans = <DailyPlan>[
        testPlan(2, DateTime.utc(2026, 11, 5, 10), content: 'B'),
      ];
      repo.onRead = (_, _) => Future<List<DailyPlan>>.value(repo.plans);
      controller.updateSession('B');
      await pumpEventQueue(times: 8);
      expect(controller.currentPlans.single.content, 'B');
      pendingA.complete(<DailyPlan>[
        testPlan(1, DateTime.utc(2026, 11, 5, 9), content: 'A'),
      ]);
      await loadingA;
      await pumpEventQueue(times: 4);
      expect(controller.currentPlans.single.content, 'B');
    });

    test('旧账号迟到的create成功不写入新账号缓存', () async {
      final repo = FakeDailyPlansRepository(
        plans: <DailyPlan>[
          testPlan(1, DateTime.utc(2026, 11, 5, 9), content: 'A事项'),
        ],
      );
      final Completer<DailyPlan> create = Completer<DailyPlan>();
      repo.onCreate = (_, _) => create.future;
      final controller = testController(repository: repo, sessionKey: 'A');
      await controller.ensureLoaded();
      final Future<DailyPlan> creating = controller.create(
        draftFor(DateTime.utc(2026, 11, 6), content: '旧账号新事项'),
      );
      repo.plans = <DailyPlan>[
        testPlan(2, DateTime.utc(2026, 11, 5, 10), content: 'B事项'),
      ];
      controller.updateSession('B');
      await pumpEventQueue(times: 8);
      create.complete(
        testPlan(3, DateTime.utc(2026, 11, 6, 9), content: '旧账号新事项'),
      );
      await creating;
      expect(
        controller.currentPlans.map((DailyPlan plan) => plan.content),
        <String>['B事项'],
      );
      expect(controller.pendingMutations, 0);
    });

    test('旧账号迟到的update成功不写入新账号缓存', () async {
      final DailyPlan plan = testPlan(
        1,
        DateTime.utc(2026, 11, 5, 9),
        content: 'A事项',
      );
      final repo = FakeDailyPlansRepository(plans: <DailyPlan>[plan]);
      final Completer<DailyPlan> update = Completer<DailyPlan>();
      repo.onUpdate = (_, _, _) => update.future;
      final controller = testController(repository: repo, sessionKey: 'A');
      await controller.ensureLoaded();
      final Future<DailyPlan> updating = controller.updatePlan(
        plan: plan,
        draft: draftFor(DateTime.utc(2026, 11, 6), content: '旧账号修改'),
      );
      repo.plans = <DailyPlan>[
        testPlan(2, DateTime.utc(2026, 11, 5, 10), content: 'B事项'),
      ];
      controller.updateSession('B');
      await pumpEventQueue(times: 8);
      update.complete(plan.copyWith(content: '旧账号修改'));
      await updating;
      expect(
        controller.currentPlans.map((DailyPlan plan) => plan.content),
        <String>['B事项'],
      );
      expect(controller.pendingMutations, 0);
    });

    test('旧账号迟到的delete成功不删除新账号同id事项', () async {
      final DailyPlan plan = testPlan(
        1,
        DateTime.utc(2026, 11, 5, 9),
        content: 'A事项',
      );
      final repo = FakeDailyPlansRepository(plans: <DailyPlan>[plan]);
      final Completer<void> delete = Completer<void>();
      repo.onDelete = (_) => delete.future;
      final controller = testController(repository: repo, sessionKey: 'A');
      await controller.ensureLoaded();
      final Future<void> deleting = controller.deletePlan(plan);
      repo.plans = <DailyPlan>[
        testPlan(1, DateTime.utc(2026, 11, 5, 10), content: 'B事项'),
      ];
      controller.updateSession('B');
      await pumpEventQueue(times: 8);
      delete.complete();
      await deleting;
      expect(controller.currentPlans.single.content, 'B事项');
      expect(controller.pendingMutations, 0);
    });

    test('旧账号迟到的move失败不回滚新账号数据', () async {
      final DailyPlan plan = testPlan(
        1,
        DateTime.utc(2026, 11, 5, 14, 30, 45, 123),
        content: 'A事项',
      );
      final repo = FakeDailyPlansRepository(plans: <DailyPlan>[plan]);
      final Completer<DailyPlan> update = Completer<DailyPlan>();
      repo.onUpdate = (_, _, _) => update.future;
      final controller = testController(repository: repo, sessionKey: 'A');
      await controller.ensureLoaded();
      final Future<DailyPlan> moving = controller.move(
        plan,
        DateTime.utc(2026, 11, 6),
      );
      repo.plans = <DailyPlan>[
        testPlan(2, DateTime.utc(2026, 11, 5, 10), content: 'B事项'),
      ];
      controller.updateSession('B');
      await pumpEventQueue(times: 8);
      update.completeError(
        const DailyPlansFailure(
          DailyPlansFailureKind.network,
          '网络不可用，请检查连接后重试。',
        ),
      );
      await expectLater(moving, throwsA(isA<DailyPlansFailure>()));
      expect(
        controller.currentPlans.map((DailyPlan plan) => plan.content),
        <String>['B事项'],
      );
      expect(controller.pendingMutations, 0);
    });

    test('旧账号迟到的move成功不写入新账号日期和内容', () async {
      final DailyPlan plan = testPlan(
        1,
        DateTime.utc(2026, 11, 5, 14, 30, 45, 123),
        content: 'A事项',
      );
      final DailyPlan moved = plan.copyWith(
        startInstant: testInstant(2026, 11, 6, 14, 30, 45, 123),
        endInstant: testInstant(2026, 11, 6, 14, 30, 45, 123),
      );
      final FakeDailyPlansRepository repo = FakeDailyPlansRepository(
        plans: <DailyPlan>[plan],
      );
      final Completer<DailyPlan> update = Completer<DailyPlan>();
      repo.onUpdate = (_, _, _) => update.future;
      final DailyPlansController controller = testController(
        repository: repo,
        sessionKey: 'A',
      );
      addTearDown(controller.dispose);
      await controller.ensureLoaded();
      final Future<DailyPlan> moving = controller.move(
        plan,
        DateTime.utc(2026, 11, 6),
      );
      repo.plans = <DailyPlan>[
        testPlan(2, DateTime.utc(2026, 11, 5, 10), content: 'B事项'),
      ];
      controller.updateSession('B');
      await pumpEventQueue(times: 8);
      update.complete(moved);
      await expectLater(moving, completes);
      expect(controller.currentPlans.single.id, 2);
      expect(controller.currentPlans.single.content, 'B事项');
      expect(
        controller.currentPlans.single.startInstant,
        testInstant(2026, 11, 5, 10, 0),
      );
      expect(controller.plansOnDay(DateTime.utc(2026, 11, 6)), isEmpty);
      expect(controller.pendingMutations, 0);
    });

    for (final String operation in <String>[
      'create',
      'update',
      'delete',
      'move',
    ]) {
      test('updateSession(null)后迟到的$operation结果不写入新会话缓存', () async {
        final DailyPlan plan = testPlan(
          1,
          DateTime.utc(2026, 11, 5, 14, 30, 45, 123),
          content: '旧会话事项',
        );
        final FakeDailyPlansRepository repo = FakeDailyPlansRepository(
          plans: <DailyPlan>[plan],
        );
        final DailyPlansController controller = testController(
          repository: repo,
          sessionKey: 'A',
        );
        addTearDown(controller.dispose);
        await controller.ensureLoaded();
        final _PendingMutation mutation = _startMutation(
          operation,
          repo,
          controller,
          plan,
        );
        repo.plans = <DailyPlan>[];
        repo.onRead = (_, _) =>
            Future<List<DailyPlan>>.value(const <DailyPlan>[]);
        controller.updateSession(null);
        await pumpEventQueue(times: 8);
        mutation.succeed();
        await mutation.pending;
        expect(controller.currentPlans, isEmpty);
        expect(controller.pendingMutations, 0);
      });

      test('dispose后迟到的$operation结果不写入缓存', () async {
        final DailyPlan plan = testPlan(
          1,
          DateTime.utc(2026, 11, 5, 14, 30, 45, 123),
          content: '旧会话事项',
        );
        final FakeDailyPlansRepository repo = FakeDailyPlansRepository(
          plans: <DailyPlan>[plan],
        );
        final DailyPlansController controller = testController(
          repository: repo,
          sessionKey: 'A',
        );
        await controller.ensureLoaded();
        final _PendingMutation mutation = _startMutation(
          operation,
          repo,
          controller,
          plan,
        );
        controller.dispose();
        mutation.succeed();
        await mutation.pending;
        expect(controller.currentPlans, isEmpty);
      });
    }

    for (final String operation in <String>[
      'create',
      'update',
      'delete',
      'move',
    ]) {
      test('可见性切换不取消正常会话内已发出的$operation', () async {
        final DailyPlan plan = testPlan(
          1,
          DateTime.utc(2026, 11, 5, 14, 30, 45, 123),
          content: '原事项',
        );
        final FakeDailyPlansRepository repo = FakeDailyPlansRepository(
          plans: <DailyPlan>[plan],
        );
        final DailyPlansController controller = testController(
          repository: repo,
          sessionKey: 'A',
        );
        addTearDown(controller.dispose);
        await controller.ensureLoaded();
        final _PendingMutation mutation = _startMutation(
          operation,
          repo,
          controller,
          plan,
        );
        controller.setVisible(false);
        mutation.succeed();
        await mutation.pending;
        switch (operation) {
          case 'create':
            expect(
              controller.currentPlans.map((DailyPlan plan) => plan.content),
              contains('导航新建'),
            );
          case 'update':
            expect(controller.currentPlans.single.content, '导航更新');
            expect(
              controller.currentPlans.single.startInstant,
              testBusinessTime.toInstant(DateTime.utc(2026, 11, 6)),
            );
          case 'delete':
            expect(controller.currentPlans, isEmpty);
          case 'move':
            expect(
              controller.plansOnDay(DateTime.utc(2026, 11, 6)),
              isNotEmpty,
            );
            expect(
              controller.currentPlans.single.startInstant,
              testBusinessTime.toInstant(
                DateTime.utc(2026, 11, 6, 14, 30, 45, 123),
              ),
            );
        }
        expect(controller.pendingMutations, 0);
      });
    }
  });
}

class _PendingMutation {
  _PendingMutation(this.pending, this.succeed);

  final Future<dynamic> pending;
  final void Function() succeed;
}

_PendingMutation _startMutation(
  String operation,
  FakeDailyPlansRepository repo,
  DailyPlansController controller,
  DailyPlan plan,
) {
  switch (operation) {
    case 'create':
      final Completer<DailyPlan> create = Completer<DailyPlan>();
      repo.onCreate = (_, _) => create.future;
      final Future<DailyPlan> pending = controller.create(
        draftFor(DateTime.utc(2026, 11, 6), content: '导航新建'),
      );
      return _PendingMutation(pending, () {
        create.complete(
          testPlan(9, DateTime.utc(2026, 11, 6, 9), content: '导航新建'),
        );
      });
    case 'update':
      final Completer<DailyPlan> update = Completer<DailyPlan>();
      repo.onUpdate = (_, _, _) => update.future;
      final Future<DailyPlan> pending = controller.updatePlan(
        plan: plan,
        draft: draftFor(DateTime.utc(2026, 11, 6), content: '导航更新'),
      );
      return _PendingMutation(pending, () {
        update.complete(
          plan.copyWith(
            content: '导航更新',
            startInstant: testBusinessTime.toInstant(DateTime.utc(2026, 11, 6)),
          ),
        );
      });
    case 'delete':
      final Completer<void> delete = Completer<void>();
      repo.onDelete = (_) => delete.future;
      final Future<void> pending = controller.deletePlan(plan);
      return _PendingMutation(pending, () => delete.complete());
    case 'move':
      final Completer<DailyPlan> update = Completer<DailyPlan>();
      repo.onUpdate = (_, _, _) => update.future;
      final Future<DailyPlan> pending = controller.move(
        plan,
        DateTime.utc(2026, 11, 6),
      );
      return _PendingMutation(pending, () {
        update.complete(
          plan.copyWith(
            startInstant: testBusinessTime.toInstant(
              DateTime.utc(2026, 11, 6, 14, 30, 45, 123),
            ),
            endInstant: testBusinessTime.toInstant(
              DateTime.utc(2026, 11, 6, 14, 30, 45, 123),
            ),
          ),
        );
      });
  }
  throw ArgumentError.value(operation, 'operation');
}
