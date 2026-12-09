import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/personnel/employee_contract_controller.dart';
import 'package:pandora_actions/admin/features/personnel/employee_contract_models.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';

import 'support/fake_employee_contract_repository.dart';

void main() {
  test('读取中、失败和重试成功分别呈现真实状态', () async {
    final gate = Completer<void>();
    final repository =
        FakeEmployeeContractRepository(
            reminders: EmployeeContractReminderPage(
              asOfDate: DateTime(2026, 6, 1),
              items: const [],
            ),
          )
          ..remindersGate = gate
          ..nextRemindersFailure = AppFailure.network();
    final controller = EmployeeContractReminderController(
      repository: repository,
      canManageContracts: true,
    );
    addTearDown(controller.dispose);
    final pending = controller.syncVisible(['1']);
    expect(controller.stateFor('1'), ContractReminderState.loading);
    gate.complete();
    await pending;
    expect(controller.stateFor('1'), ContractReminderState.failed);
    repository.nextRemindersFailure = null;
    await controller.retry();
    expect(controller.stateFor('1'), ContractReminderState.ready);
    expect(controller.reminderFor('1'), isNull);
    expect(controller.stateFor('2'), ContractReminderState.hidden);
  });

  test('同日刷新空结果清除先前提醒', () async {
    final repository = FakeEmployeeContractRepository(
      reminders: EmployeeContractReminderPage(
        asOfDate: DateTime(2026, 6, 1),
        items: const [
          EmployeeContractReminder(userId: 1, contractId: 7, daysRemaining: 1),
        ],
      ),
    );
    final controller = EmployeeContractReminderController(
      repository: repository,
      canManageContracts: true,
    );
    addTearDown(controller.dispose);
    await controller.syncVisible(['1']);
    expect(controller.reminderFor('1'), isNotNull);
    repository.reminders = EmployeeContractReminderPage(
      asOfDate: DateTime(2026, 6, 1),
      items: const [],
    );
    await controller.syncVisible(['1'], verify: true);
    expect(controller.reminderFor('1'), isNull);
    expect(controller.stateFor('1'), ContractReminderState.ready);
  });

  test('解析四类提醒并拒绝未知分类', () {
    for (final entry in <String, EmployeeContractReminderKind>{
      'EXPIRING': EmployeeContractReminderKind.expiring,
      'EXPIRED': EmployeeContractReminderKind.expired,
      'NO_CONTRACT': EmployeeContractReminderKind.noContract,
      'NO_VALID_CONTRACT': EmployeeContractReminderKind.noValidContract,
    }.entries) {
      final json = <String, dynamic>{
        'userId': 1,
        'kind': entry.key,
        'contractId': entry.key == 'EXPIRING' || entry.key == 'EXPIRED'
            ? 7
            : null,
        'daysRemaining': entry.key == 'EXPIRING' ? 0 : null,
      };
      expect(EmployeeContractReminder.fromJson(json).kind, entry.value);
    }
    expect(
      () => EmployeeContractReminder.fromJson({'userId': 1, 'kind': 'NEW'}),
      throwsStateError,
    );
  });

  test('即将到期响应只接受服务端 0 到 30 天', () {
    for (final days in [0, 1, 30]) {
      final reminder = EmployeeContractReminder.fromJson({
        'userId': 1,
        'kind': 'EXPIRING',
        'contractId': 7,
        'daysRemaining': days,
      });
      expect(reminder.daysRemaining, days);
    }
    for (final days in [-1, 31]) {
      expect(
        () => EmployeeContractReminder.fromJson({
          'userId': 1,
          'kind': 'EXPIRING',
          'contractId': 7,
          'daysRemaining': days,
        }),
        throwsStateError,
      );
    }
  });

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

  test('refreshUser 补齐仍可见的在途员工，旧批晚返回不覆盖且不重查缓存', () async {
    final oldPage = EmployeeContractReminderPage(
      asOfDate: DateTime(2026, 6, 1),
      items: [
        EmployeeContractReminder(userId: 1, contractId: 7, daysRemaining: 30),
        EmployeeContractReminder(userId: 2, contractId: 8, daysRemaining: 10),
      ],
    );
    final newPage = EmployeeContractReminderPage(
      asOfDate: DateTime(2026, 6, 1),
      items: [
        EmployeeContractReminder(userId: 1, contractId: 7, daysRemaining: 5),
        EmployeeContractReminder(userId: 2, contractId: 8, daysRemaining: 1),
      ],
    );
    final repository = FakeEmployeeContractRepository(reminders: oldPage)
      ..remindersByCall[2] = newPage;
    repository.remindersGatesByCall[1] = Completer<void>();
    repository.remindersGatesByCall[2] = Completer<void>();
    final controller = EmployeeContractReminderController(
      repository: repository,
      canManageContracts: true,
    );
    addTearDown(controller.dispose);

    final first = controller.syncVisible(['1', '2']);
    await Future<void>.delayed(Duration.zero);
    expect(repository.remindersUserIds.single, ['1', '2']);

    // 两名员工都仍在途；刷新员工 1 必须把员工 2 一并带进新批次。
    controller.refreshUser('1');
    await Future<void>.delayed(Duration.zero);
    expect(repository.remindersCallCount, 2);
    expect(repository.remindersUserIds[1], ['1', '2']);

    // 新批先返回：两名员工都应有本日结果，且无需页面额外 sync。
    repository.remindersGatesByCall[2]!.complete();
    await testerPumpTaskQueue();
    expect(controller.reminderFor('1')?.daysRemaining, 5);
    expect(controller.reminderFor('2')?.daysRemaining, 1);

    // 旧批随后返回：不能覆盖新批，也不能触发第三次请求。
    repository.remindersGatesByCall[1]!.complete();
    await first;
    expect(controller.reminderFor('1')?.daysRemaining, 5);
    expect(controller.reminderFor('2')?.daysRemaining, 1);
    expect(repository.remindersCallCount, 2);

    // 两名员工均已缓存；再次刷新员工 1 只查该员工，不重复查员工 2。
    repository.reminders = newPage;
    repository.remindersGatesByCall[3] = Completer<void>();
    controller.refreshUser('1');
    await Future<void>.delayed(Duration.zero);
    expect(repository.remindersCallCount, 3);
    expect(repository.remindersUserIds[2], ['1']);
    repository.remindersGatesByCall[3]!.complete();
    await testerPumpTaskQueue();
    expect(controller.reminderFor('1')?.daysRemaining, 5);
    expect(controller.reminderFor('2')?.daysRemaining, 1);
  });

  test('refreshUser 新批失败后 retry 仍补齐原可见员工', () async {
    final page = EmployeeContractReminderPage(
      asOfDate: DateTime(2026, 6, 1),
      items: [
        EmployeeContractReminder(userId: 1, contractId: 7, daysRemaining: 30),
        EmployeeContractReminder(userId: 2, contractId: 8, daysRemaining: 10),
      ],
    );
    final repository = FakeEmployeeContractRepository(reminders: page)
      ..reminderFailuresByCall[2] = AppFailure.network();
    repository.remindersGatesByCall[1] = Completer<void>();
    repository.remindersGatesByCall[2] = Completer<void>();
    final controller = EmployeeContractReminderController(
      repository: repository,
      canManageContracts: true,
    );
    addTearDown(controller.dispose);

    final first = controller.syncVisible(['1', '2']);
    await Future<void>.delayed(Duration.zero);
    controller.refreshUser('1');
    await Future<void>.delayed(Duration.zero);
    expect(repository.remindersCallCount, 2);
    expect(repository.remindersUserIds[1], ['1', '2']);

    // 新批失败后必须保留两名可见员工的重试集合，不能只剩刷新员工。
    repository.remindersGatesByCall[2]!.complete();
    await testerPumpTaskQueue();
    expect(controller.failure, isNotNull);
    await controller.retry();
    expect(repository.remindersCallCount, 3);
    expect(repository.remindersUserIds[2], ['1', '2']);
    expect(controller.reminderFor('1')?.daysRemaining, 30);
    expect(controller.reminderFor('2')?.daysRemaining, 10);

    // 原批随后返回也不得覆盖重试成功结果。
    repository.remindersGatesByCall[1]!.complete();
    await first;
    expect(controller.failure, isNull);
    expect(controller.reminderFor('1')?.daysRemaining, 30);
    expect(controller.reminderFor('2')?.daysRemaining, 10);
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

  test('重复同步同一批在途请求只发一次', () async {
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
    repository.remindersGate = Completer<void>();

    final first = controller.syncVisible(['1', '2']);
    final second = controller.syncVisible(['1', '2']);
    expect(repository.remindersCallCount, 1);

    repository.remindersGate?.complete();
    await first;
    await second;
    expect(repository.remindersCallCount, 1);
    expect(repository.remindersUserIds.single, ['1', '2']);
  });

  test('旧批迟到失败不覆盖新批成功状态', () async {
    final repository = FakeEmployeeContractRepository(
      reminders: EmployeeContractReminderPage(
        asOfDate: DateTime(2026, 6, 1),
        items: [
          EmployeeContractReminder(userId: 2, contractId: 8, daysRemaining: 5),
        ],
      ),
    )..reminderFailuresByCall[1] = AppFailure.network();
    repository.remindersGatesByCall[1] = Completer<void>();
    repository.remindersGatesByCall[2] = Completer<void>();
    final controller = EmployeeContractReminderController(
      repository: repository,
      canManageContracts: true,
    );
    addTearDown(controller.dispose);

    final first = controller.applyUserIds(['1']);
    await Future<void>.delayed(Duration.zero);
    final second = controller.applyUserIds(['2']);
    await Future<void>.delayed(Duration.zero);
    expect(repository.remindersCallCount, 2);

    // 后发批先成功；先发批后失败不得把页面改回失败或清掉新结果。
    repository.remindersGatesByCall[2]!.complete();
    await second;
    expect(controller.failure, isNull);
    expect(controller.reminderFor('2')?.daysRemaining, 5);

    repository.remindersGatesByCall[1]!.complete();
    await first;
    expect(controller.failure, isNull);
    expect(controller.reminderFor('2')?.daysRemaining, 5);
  });

  test('两个业务日响应倒序到达不回退日期与旧数据', () async {
    final oldDay = EmployeeContractReminderPage(
      asOfDate: DateTime(2026, 6, 1),
      items: [
        EmployeeContractReminder(userId: 1, contractId: 7, daysRemaining: 30),
      ],
    );
    final newDay = EmployeeContractReminderPage(
      asOfDate: DateTime(2026, 6, 2),
      items: [
        EmployeeContractReminder(userId: 2, contractId: 8, daysRemaining: 1),
      ],
    );
    final repository = FakeEmployeeContractRepository(reminders: oldDay)
      ..remindersByCall[2] = newDay;
    repository.remindersGatesByCall[1] = Completer<void>();
    repository.remindersGatesByCall[2] = Completer<void>();
    final controller = EmployeeContractReminderController(
      repository: repository,
      canManageContracts: true,
    );
    addTearDown(controller.dispose);

    final first = controller.applyUserIds(['1']);
    await Future<void>.delayed(Duration.zero);
    final second = controller.applyUserIds(['2']);
    await Future<void>.delayed(Duration.zero);

    repository.remindersGatesByCall[2]!.complete();
    await second;
    expect(controller.asOfDate, DateTime(2026, 6, 2));

    repository.remindersGatesByCall[1]!.complete();
    await first;
    expect(controller.asOfDate, DateTime(2026, 6, 2));
    expect(controller.reminderFor('1'), isNull);
    expect(controller.reminderFor('2')?.daysRemaining, 1);
  });

  test('正常刷新探针核对业务日并刷新本日天数', () async {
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

    await controller.syncVisible(['1', '2']);
    expect(repository.remindersCallCount, 1);
    expect(controller.reminderFor('1')?.daysRemaining, 30);

    // 同条件刷新：全部 id 已查，但 verify 仍发第一批探针拿服务端新业务日。
    repository.reminders = EmployeeContractReminderPage(
      asOfDate: DateTime(2026, 6, 2),
      items: [
        EmployeeContractReminder(userId: 1, contractId: 7, daysRemaining: 29),
      ],
    );
    await controller.syncVisible(['1', '2'], verify: true);
    await testerPumpTaskQueue();

    expect(repository.remindersCallCount, 2);
    expect(repository.remindersUserIds.last, ['1', '2']);
    expect(controller.asOfDate, DateTime(2026, 6, 2));
    expect(controller.reminderFor('1')?.daysRemaining, 29);
  });

  test('翻页发现业务日变化后自动为仍显示员工补齐本日结果', () async {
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

    await controller.syncVisible(['1', '2']);
    expect(repository.remindersCallCount, 1);

    // 新一页 3 带回新业务日：旧行 1/2 的昨日天数作废，自动重查补齐。
    repository.reminders = EmployeeContractReminderPage(
      asOfDate: DateTime(2026, 6, 2),
      items: [
        EmployeeContractReminder(userId: 1, contractId: 7, daysRemaining: 29),
        EmployeeContractReminder(userId: 2, contractId: 8, daysRemaining: 9),
        EmployeeContractReminder(userId: 3, contractId: 9, daysRemaining: 1),
      ],
    );
    await controller.syncVisible(['1', '2', '3']);
    await testerPumpTaskQueue();

    expect(repository.remindersCallCount, 3);
    expect(repository.remindersUserIds.last, ['1', '2']);
    expect(controller.asOfDate, DateTime(2026, 6, 2));
    expect(controller.reminderFor('1')?.daysRemaining, 29);
    expect(controller.reminderFor('2')?.daysRemaining, 9);
    expect(controller.reminderFor('3')?.daysRemaining, 1);
  });

  test('被新批取代的旧批释放旧 id，后续同步可补查仍显示员工', () async {
    final repository = FakeEmployeeContractRepository(
      reminders: EmployeeContractReminderPage(
        asOfDate: DateTime(2026, 6, 1),
        items: [
          EmployeeContractReminder(userId: 1, contractId: 7, daysRemaining: 30),
          EmployeeContractReminder(userId: 2, contractId: 8, daysRemaining: 10),
        ],
      ),
    );
    repository.remindersGatesByCall[1] = Completer<void>();
    repository.remindersGatesByCall[2] = Completer<void>();
    final controller = EmployeeContractReminderController(
      repository: repository,
      canManageContracts: true,
    );
    addTearDown(controller.dispose);

    final first = controller.applyUserIds(['1']);
    await Future<void>.delayed(Duration.zero);
    final second = controller.applyUserIds(['2']);
    await Future<void>.delayed(Duration.zero);
    expect(repository.remindersCallCount, 2);

    // B 先完成，旧 A 仍在途；A 已被取代时必须已释放 id 1，不能永久滞留。
    repository.remindersGatesByCall[2]!.complete();
    await second;
    expect(controller.reminderFor('2')?.daysRemaining, 10);

    final third = controller.syncVisible(['1', '2']);
    await Future<void>.delayed(Duration.zero);
    expect(repository.remindersCallCount, 3);
    expect(repository.remindersUserIds[2], ['1']);

    repository.remindersGatesByCall[1]!.complete();
    await first;
    await third;
    expect(controller.reminderFor('1')?.daysRemaining, 30);
    expect(controller.reminderFor('2')?.daysRemaining, 10);
    // 两个员工都已有本日结果，再同步不应重复请求。
    await controller.syncVisible(['1', '2']);
    expect(repository.remindersCallCount, 3);
  });

  test('释放旧批不能误删新批持有的同 id', () async {
    final repository = FakeEmployeeContractRepository(
      reminders: EmployeeContractReminderPage(
        asOfDate: DateTime(2026, 6, 1),
        items: [
          EmployeeContractReminder(userId: 1, contractId: 7, daysRemaining: 3),
          EmployeeContractReminder(userId: 2, contractId: 8, daysRemaining: 2),
        ],
      ),
    );
    repository.remindersGatesByCall[1] = Completer<void>();
    repository.remindersGatesByCall[2] = Completer<void>();
    final controller = EmployeeContractReminderController(
      repository: repository,
      canManageContracts: true,
    );
    addTearDown(controller.dispose);

    final first = controller.applyUserIds(['1']);
    await Future<void>.delayed(Duration.zero);
    final second = controller.applyUserIds(['1', '2']);
    await Future<void>.delayed(Duration.zero);
    expect(repository.remindersCallCount, 2);
    expect(repository.remindersUserIds[1], ['1', '2']);

    repository.remindersGatesByCall[1]!.complete();
    await first;
    // id 1 仍由新批持有；重复同步不得再发第三个请求。
    await controller.applyUserIds(['1']);
    expect(repository.remindersCallCount, 2);

    repository.remindersGatesByCall[2]!.complete();
    await second;
    expect(controller.reminderFor('1')?.daysRemaining, 3);
    expect(controller.reminderFor('2')?.daysRemaining, 2);
  });

  test('多 chunk 首批失败释放后续 id，重试补齐所有员工', () async {
    final repository = FakeEmployeeContractRepository(
      reminders: EmployeeContractReminderPage(
        asOfDate: DateTime(2026, 6, 1),
        items: [
          EmployeeContractReminder(
            userId: 1,
            contractId: 10,
            daysRemaining: 30,
          ),
          EmployeeContractReminder(
            userId: 2,
            contractId: 20,
            daysRemaining: 20,
          ),
          EmployeeContractReminder(
            userId: 3,
            contractId: 30,
            daysRemaining: 10,
          ),
          EmployeeContractReminder(userId: 4, contractId: 40, daysRemaining: 1),
          EmployeeContractReminder(userId: 5, contractId: 50, daysRemaining: 0),
        ],
      ),
    )..reminderFailuresByCall[1] = AppFailure.network();
    final controller = EmployeeContractReminderController(
      repository: repository,
      canManageContracts: true,
      batchSize: 2,
    );
    addTearDown(controller.dispose);

    await controller.applyUserIds(['1', '2', '3', '4', '5']);
    expect(repository.remindersCallCount, 1);
    expect(controller.failure, isNotNull);

    await controller.retry();
    expect(repository.remindersCallCount, 4);
    expect(repository.remindersUserIds[1], ['1', '2']);
    expect(repository.remindersUserIds[2], ['3', '4']);
    expect(repository.remindersUserIds[3], ['5']);
    expect(controller.failure, isNull);
    for (final id in ['1', '2', '3', '4', '5']) {
      expect(controller.reminderFor(id), isNotNull, reason: '员工 $id 不得永久漏提醒');
    }
    // 已补齐后再同步同批不重复请求。
    await controller.applyUserIds(['1', '2', '3', '4', '5']);
    expect(repository.remindersCallCount, 4);
  });

  test('提醒查询失权回调通知宿主清合同，幂等不循环', () async {
    var revokedCalls = 0;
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
      onRevoked: () => revokedCalls += 1,
    );
    addTearDown(controller.dispose);

    await controller.applyUserIds(['1']);
    expect(revokedCalls, 0);

    repository.nextRemindersFailure = AppFailure.forbidden(
      message: '无权查看合同到期信息。',
    );
    await controller.applyUserIds(['2']);

    expect(revokedCalls, 1);
    expect(controller.isRevoked, isTrue);
    expect(controller.reminderFor('1'), isNull);
    // 合同侧清束后再次通知提醒控制器：幂等，不重复回调宿主。
    controller.handleRevocation();
    expect(revokedCalls, 1);
  });
}

/// 泵完微任务队列，让 refreshUser 自行调度的单查落地。
Future<void> testerPumpTaskQueue() async {
  await Future<void>.delayed(Duration.zero);
  await Future<void>.delayed(Duration.zero);
}
