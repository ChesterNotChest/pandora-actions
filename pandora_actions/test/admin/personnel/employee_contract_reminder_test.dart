import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/personnel/employee_contract_controller.dart';
import 'package:pandora_actions/admin/features/personnel/employee_contract_models.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';

import 'support/fake_employee_contract_repository.dart';

void main() {
  test('去重、按上限截断并只查一次', () async {
    final repository = FakeEmployeeContractRepository(
      reminders: EmployeeContractReminderPage(
        asOfDate: DateTime(2026, 6, 1),
        items: [
          EmployeeContractReminder(userId: 1, contractId: 7, daysRemaining: 30),
          EmployeeContractReminder(userId: 2, contractId: 8, daysRemaining: 31),
        ],
      ),
    );
    final controller = EmployeeContractReminderController(
      repository: repository,
      canManageContracts: true,
      batchSize: 100,
    );
    addTearDown(controller.dispose);

    await controller.applyUserIds(['1', ' 2 ', '1', '']);

    expect(repository.remindersCallCount, 1);
    expect(repository.remindersUserIds.single, ['1', '2']);
    expect(controller.reminderFor('1')?.daysRemaining, 30);
    expect(controller.reminderFor('2')?.daysRemaining, 31);
  });

  test('批次未变化时不重复请求', () async {
    final repository = FakeEmployeeContractRepository(
      reminders: EmployeeContractReminderPage(
        asOfDate: DateTime(2026, 6, 1),
        items: <EmployeeContractReminder>[],
      ),
    );
    final controller = EmployeeContractReminderController(
      repository: repository,
      canManageContracts: true,
    );
    addTearDown(controller.dispose);

    await controller.applyUserIds(['1', '2']);
    expect(repository.remindersCallCount, 1);
    await controller.applyUserIds(['1', '2']);
    expect(repository.remindersCallCount, 1);
    await controller.applyUserIds(['3']);
    expect(repository.remindersCallCount, 2);
  });

  test('非管理员零请求', () async {
    final repository = FakeEmployeeContractRepository();
    final controller = EmployeeContractReminderController(
      repository: repository,
      canManageContracts: false,
    );
    addTearDown(controller.dispose);

    await controller.applyUserIds(['1']);

    expect(repository.remindersCallCount, 0);
    expect(controller.reminderFor('1'), isNull);
  });

  test('失败独立可重试', () async {
    final repository = FakeEmployeeContractRepository(
      reminders: EmployeeContractReminderPage(
        asOfDate: DateTime(2026, 6, 1),
        items: [
          EmployeeContractReminder(userId: 1, contractId: 7, daysRemaining: 10),
        ],
      ),
    )..nextRemindersFailure = AppFailure.network();
    final controller = EmployeeContractReminderController(
      repository: repository,
      canManageContracts: true,
    );
    addTearDown(controller.dispose);

    await controller.applyUserIds(['1']);
    expect(controller.failure, isNotNull);
    expect(controller.isLoading, isFalse);

    repository.nextRemindersFailure = null;
    await controller.retry();
    expect(controller.failure, isNull);
    expect(controller.reminderFor('1')?.daysRemaining, 10);
  });

  test('分页增长只请求新增去重 id，结果按人员 id 保留', () async {
    final repository = FakeEmployeeContractRepository(
      reminders: EmployeeContractReminderPage(
        asOfDate: DateTime(2026, 6, 1),
        items: [
          EmployeeContractReminder(userId: 1, contractId: 9, daysRemaining: 5),
        ],
      ),
    );
    final controller = EmployeeContractReminderController(
      repository: repository,
      canManageContracts: true,
    );
    addTearDown(controller.dispose);

    await controller.applyUserIds(['1', '2']);
    await controller.applyUserIds(['1', '2', '3', '4']);
    expect(repository.remindersCallCount, 2);
    // 第二次只查新增的 3/4；前一批结果与提醒按 id 保留。
    expect(repository.remindersUserIds.last, ['3', '4']);
    // 前一批结果按 id 保留；3/4 在服务端无到期合同（空结果同样是事实）。
    expect(controller.reminderFor('1')?.daysRemaining, 5);
    expect(controller.reminderFor('3'), isNull);
    expect(controller.asOfDate, DateTime(2026, 6, 1));
  });

  test('超过 batchSize 时分批请求，每批不超过上限', () async {
    final repository = FakeEmployeeContractRepository(
      reminders: EmployeeContractReminderPage(
        asOfDate: DateTime(2026, 6, 1),
        items: <EmployeeContractReminder>[],
      ),
    );
    final controller = EmployeeContractReminderController(
      repository: repository,
      canManageContracts: true,
      batchSize: 2,
    );
    addTearDown(controller.dispose);

    await controller.applyUserIds(['1', '2', '3', '4', '5']);
    expect(repository.remindersCallCount, 3);
    expect(repository.remindersUserIds[0], ['1', '2']);
    expect(repository.remindersUserIds[1], ['3', '4']);
    expect(repository.remindersUserIds[2], ['5']);
    // 再次同步同一批人员：全部已查，零新请求。
    await controller.applyUserIds(['1', '2', '3', '4', '5']);
    expect(repository.remindersCallCount, 3);
  });

  test('条件变化 reset 作废缓存与在途响应', () async {
    final repository = FakeEmployeeContractRepository(
      reminders: EmployeeContractReminderPage(
        asOfDate: DateTime(2026, 6, 1),
        items: [
          EmployeeContractReminder(userId: 1, contractId: 7, daysRemaining: 9),
        ],
      ),
    );
    final controller = EmployeeContractReminderController(
      repository: repository,
      canManageContracts: true,
    );
    addTearDown(controller.dispose);
    repository.remindersGate = Completer<void>();

    final first = controller.applyUserIds(['1']);
    controller.reset();
    repository.remindersGate?.complete();
    await first;

    // 旧响应按代数丢弃：缓存为空，重新同步会再次请求。
    expect(controller.reminderFor('1'), isNull);
    expect(controller.asOfDate, isNull);
    expect(repository.remindersCallCount, 1);
    await controller.applyUserIds(['1']);
    expect(repository.remindersCallCount, 2);
    expect(controller.reminderFor('1')?.daysRemaining, 9);
  });

  test('写成功 refreshUser 作废在途响应并单查该员工', () async {
    final repository = FakeEmployeeContractRepository(
      reminders: EmployeeContractReminderPage(
        asOfDate: DateTime(2026, 6, 1),
        items: [
          EmployeeContractReminder(userId: 1, contractId: 7, daysRemaining: 30),
        ],
      ),
    );
    final controller = EmployeeContractReminderController(
      repository: repository,
      canManageContracts: true,
    );
    addTearDown(controller.dispose);
    await controller.applyUserIds(['1', '2']);
    expect(repository.remindersCallCount, 1);

    // 在途旧请求挂着，写成功触发 refreshUser：旧响应不得回写。
    repository.remindersGate = Completer<void>();
    final stale = controller.applyUserIds(['3']);
    controller.refreshUser('1');
    repository.remindersGate?.complete();
    await stale;
    expect(controller.reminderFor('3'), isNull);

    // refreshUser 自己的重查返回最新天数。
    repository.reminders = EmployeeContractReminderPage(
      asOfDate: DateTime(2026, 6, 1),
      items: [
        EmployeeContractReminder(userId: 1, contractId: 7, daysRemaining: 12),
      ],
    );
    await Future<void>.delayed(Duration.zero);
    await testerPumpTaskQueue();
    expect(controller.reminderFor('1')?.daysRemaining, 12);
  });

  test('服务器业务日变化时作废全部缓存重查', () async {
    final repository = FakeEmployeeContractRepository(
      reminders: EmployeeContractReminderPage(
        asOfDate: DateTime(2026, 6, 1),
        items: [
          EmployeeContractReminder(userId: 1, contractId: 7, daysRemaining: 30),
          EmployeeContractReminder(userId: 2, contractId: 8, daysRemaining: 10),
        ],
      ),
    );
    final controller = EmployeeContractReminderController(
      repository: repository,
      canManageContracts: true,
    );
    addTearDown(controller.dispose);
    await controller.applyUserIds(['1', '2']);
    expect(controller.asOfDate, DateTime(2026, 6, 1));

    repository.reminders = EmployeeContractReminderPage(
      asOfDate: DateTime(2026, 6, 2),
      items: [
        EmployeeContractReminder(userId: 3, contractId: 9, daysRemaining: 29),
      ],
    );
    await controller.applyUserIds(['3']);
    // 跨业务日：全部旧天数作废，只保留新响应；已查集合清空后下次全量重查。
    expect(controller.reminderFor('1'), isNull);
    expect(controller.reminderFor('2'), isNull);
    expect(controller.reminderFor('3')?.daysRemaining, 29);
    expect(controller.asOfDate, DateTime(2026, 6, 2));
    await controller.applyUserIds(['1', '2']);
    expect(repository.remindersCallCount, 3);
  });

  test('失权清空到期数据；普通失败保留已查结果', () async {
    final repository = FakeEmployeeContractRepository(
      reminders: EmployeeContractReminderPage(
        asOfDate: DateTime(2026, 6, 1),
        items: [
          EmployeeContractReminder(userId: 1, contractId: 7, daysRemaining: 30),
        ],
      ),
    );
    final controller = EmployeeContractReminderController(
      repository: repository,
      canManageContracts: true,
    );
    addTearDown(controller.dispose);
    await controller.applyUserIds(['1', '2']);
    expect(controller.reminderFor('1'), isNotNull);

    // 普通网络失败：已查结果保留，可重试。
    repository.nextRemindersFailure = AppFailure.network();
    await controller.applyUserIds(['3']);
    expect(controller.failure, isNotNull);
    expect(controller.reminderFor('1'), isNotNull);

    // 失权：全部到期数据清空，人员表数据不受影响（由人员控制器持有）。
    repository.nextRemindersFailure = AppFailure.forbidden(
      message: '无权查看合同到期信息。',
    );
    await controller.applyUserIds(['3']);
    expect(controller.reminderFor('1'), isNull);
    expect(controller.failure, isNotNull);
    await controller.applyUserIds(['3']);
    expect(repository.remindersCallCount, 4);
  });
}

/// 泵完微任务队列，让 refreshUser 自行调度的单查落地。
Future<void> testerPumpTaskQueue() async {
  await Future<void>.delayed(Duration.zero);
  await Future<void>.delayed(Duration.zero);
}
