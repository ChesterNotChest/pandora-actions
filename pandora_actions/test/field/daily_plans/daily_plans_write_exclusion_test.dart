import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/field/features/daily_plans/daily_plan_models.dart';

import 'support.dart';

void main() {
  test('控制器销毁后不再向服务端发写入', () async {
    final plan = testPlan(1, DateTime.utc(2026, 11, 5, 9));
    final repo = FakeDailyPlansRepository(plans: [plan]);
    final controller = testController(repository: repo);
    await controller.ensureLoaded();
    controller.dispose();
    await expectLater(
      controller.move(plan, DateTime.utc(2026, 11, 6)),
      throwsA(isA<DailyPlansFailure>()),
    );
    await expectLater(
      controller.updatePlan(
        plan: plan,
        draft: draftFor(DateTime.utc(2026, 11, 6)),
      ),
      throwsA(isA<DailyPlansFailure>()),
    );
    await expectLater(
      controller.deletePlan(plan),
      throwsA(isA<DailyPlansFailure>()),
    );
    await expectLater(
      controller.create(draftFor(DateTime.utc(2026, 11, 6))),
      throwsA(isA<DailyPlansFailure>()),
    );
    expect(repo.updates, isEmpty);
    expect(repo.deletes, isEmpty);
    expect(repo.creates, isEmpty);
  });

  test('编辑和删除在途时阻止同一事项被拖动', () async {
    final plan = testPlan(1, DateTime.utc(2026, 11, 5, 9));
    final repo = FakeDailyPlansRepository(plans: [plan]);
    final controller = testController(repository: repo);
    addTearDown(controller.dispose);
    await controller.ensureLoaded();
    final updateGate = Completer<DailyPlan>();
    repo.onUpdate = (id, content, instant) => updateGate.future;
    final edit = controller.updatePlan(
      plan: plan,
      draft: draftFor(DateTime.utc(2026, 11, 5)),
    );
    await expectLater(
      controller.move(plan, DateTime.utc(2026, 11, 6)),
      throwsA(isA<DailyPlansFailure>()),
    );
    updateGate.complete(plan);
    await edit;
    final deleteGate = Completer<void>();
    repo.onDelete = (id) => deleteGate.future;
    final removal = controller.deletePlan(plan);
    await expectLater(
      controller.move(plan, DateTime.utc(2026, 11, 6)),
      throwsA(isA<DailyPlansFailure>()),
    );
    expect(repo.updates, hasLength(1));
    deleteGate.complete();
    await removal;
    expect(controller.currentPlans, isEmpty);
  });

  test('不同事项写入互不阻塞', () async {
    final a = testPlan(1, DateTime.utc(2026, 11, 5, 9));
    final b = testPlan(2, DateTime.utc(2026, 11, 5, 10));
    final repo = FakeDailyPlansRepository(plans: [a, b]);
    final controller = testController(repository: repo);
    addTearDown(controller.dispose);
    await controller.ensureLoaded();
    final firstGate = Completer<DailyPlan>();
    repo.onUpdate = (id, content, instant) => id == 1
        ? firstGate.future
        : Future.value(b.copyWith(startInstant: instant));
    final first = controller.move(a, DateTime.utc(2026, 11, 6));
    await controller.move(b, DateTime.utc(2026, 11, 7));
    expect(repo.updates.map((value) => value.id), [1, 2]);
    firstGate.complete(
      a.copyWith(startInstant: testInstant(2026, 11, 6, 9, 0)),
    );
    await first;
  });

  test('旧会话写入完成不释放新会话同标识写入的锁', () async {
    final plan = testPlan(1, DateTime.utc(2026, 11, 5, 9));
    final repo = FakeDailyPlansRepository(plans: [plan]);
    final controller = testController(repository: repo);
    addTearDown(controller.dispose);
    await controller.ensureLoaded();
    final oldGate = Completer<DailyPlan>();
    final newGate = Completer<DailyPlan>();
    var count = 0;
    repo.onUpdate = (id, content, instant) =>
        ++count == 1 ? oldGate.future : newGate.future;
    final oldWrite = controller.move(plan, DateTime.utc(2026, 11, 6));
    controller.updateSession('user-b');
    await controller.ensureLoaded();
    final newWrite = controller.move(plan, DateTime.utc(2026, 11, 7));
    oldGate.complete(
      plan.copyWith(startInstant: testInstant(2026, 11, 6, 9, 0)),
    );
    await oldWrite;
    await expectLater(
      controller.deletePlan(plan),
      throwsA(isA<DailyPlansFailure>()),
    );
    expect(repo.deletes, isEmpty);
    expect(controller.plansOnDay(DateTime.utc(2026, 11, 6)), isEmpty);
    newGate.complete(
      plan.copyWith(
        content: '服务端新内容',
        startInstant: testInstant(2026, 11, 7, 9, 0),
        endInstant: testInstant(2026, 11, 7, 9, 0),
      ),
    );
    await newWrite;
    expect(controller.plansOnDay(DateTime.utc(2026, 11, 7)).single.id, 1);
    expect(
      controller.plansOnDay(DateTime.utc(2026, 11, 7)).single.content,
      '服务端新内容',
    );
  });
  for (final bool failFirst in <bool>[false, true]) {
    test('同一事项改期在途时拒绝后续移动编辑删除，完成后允许重试 $failFirst', () async {
      final original = testPlan(1, DateTime.utc(2026, 11, 5, 9));
      final other = testPlan(2, DateTime.utc(2026, 11, 5, 10));
      final repo = FakeDailyPlansRepository(plans: [original, other]);
      final controller = testController(repository: repo);
      addTearDown(controller.dispose);
      await controller.ensureLoaded();
      final gate = Completer<DailyPlan>();
      repo.onUpdate = (id, content, instant) => gate.future;
      final first = controller.move(original, DateTime.utc(2026, 11, 6));
      final optimistic = controller
          .plansOnDay(DateTime.utc(2026, 11, 6))
          .single;
      await expectLater(
        controller.move(optimistic, DateTime.utc(2026, 11, 7)),
        throwsA(isA<DailyPlansFailure>()),
      );
      await expectLater(
        controller.updatePlan(
          plan: optimistic,
          draft: draftFor(DateTime.utc(2026, 11, 7)),
        ),
        throwsA(isA<DailyPlansFailure>()),
      );
      await expectLater(
        controller.deletePlan(optimistic),
        throwsA(isA<DailyPlansFailure>()),
      );
      expect(repo.updates, hasLength(1));
      expect(repo.deletes, isEmpty);
      expect(controller.plansOnDay(DateTime.utc(2026, 11, 6)), [optimistic]);
      expect(controller.plansOnDay(DateTime.utc(2026, 11, 7)), isEmpty);
      if (failFirst) {
        gate.completeError(
          const DailyPlansFailure(DailyPlansFailureKind.network, '网络错误'),
        );
        await expectLater(first, throwsA(isA<DailyPlansFailure>()));
        expect(
          controller.plansOnDay(DateTime.utc(2026, 11, 5)),
          contains(original),
        );
      } else {
        final saved = original.copyWith(
          startInstant: testInstant(2026, 11, 6, 9, 0),
          endInstant: testInstant(2026, 11, 6, 9, 0),
        );
        repo.plans[0] = saved;
        gate.complete(saved);
        await first;
        expect(
          controller.plansOnDay(DateTime.utc(2026, 11, 6)),
          contains(saved),
        );
      }
      repo.onUpdate = null;
      final current = failFirst ? original : repo.plans[0];
      await controller.move(current, DateTime.utc(2026, 11, 7));
      expect(controller.plansOnDay(DateTime.utc(2026, 11, 7)).single.id, 1);
    });
  }
}
