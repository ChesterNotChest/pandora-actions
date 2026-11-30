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
}
