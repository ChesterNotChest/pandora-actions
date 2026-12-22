import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/personnel/employee_contract_controller.dart';
import 'package:pandora_actions/admin/features/personnel/employee_contract_models.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import 'support/fake_employee_contract_repository.dart';

void main() {
  // 上传凭据有效期以“当下”为参照；过期凭据会关闭 canSubmit。
  final receipt = EmployeeContractUploadReceipt(
    receipt: 'receipt-1',
    fileName: 'contract-1.pdf',
    size: 1024,
    expiresAt: DateTime.now().add(const Duration(days: 7)),
  );

  FakeEmployeeContractRepository buildRepository({
    List<EmployeeContract>? firstPage,
    EmployeeContract? defaultContract,
    Map<int, EmployeeContract>? contracts,
    int total = 1,
  }) {
    final items = firstPage ?? <EmployeeContract>[];
    final all = <int, EmployeeContract>{...?contracts};
    for (final contract in items) {
      all[contract.contractId] = contract;
    }
    if (defaultContract != null) {
      all[defaultContract.contractId] = defaultContract;
    }
    return FakeEmployeeContractRepository(
        pages: <int, EmployeeContractPage>{
          0: pageFixture(
            items: items,
            page: 0,
            total: total,
            defaultContractId: defaultContract?.contractId,
          ),
        },
        contracts: all,
        receipts: <String, EmployeeContractUploadReceipt>{
          'contract-1.pdf': receipt,
        },
        attachments: <int, EmployeeContractAttachment>{
          for (final contract in all.values)
            contract.contractId: EmployeeContractAttachment(
              contractId: contract.contractId,
              fileName: contract.attachmentName,
              bytes: List<int>.generate(4, (int i) => i),
            ),
        },
      )
      ..createdContract =
          defaultContract ?? (items.isEmpty ? null : items.first);
  }

  group('列表读取', () {
    test('空表进入空态而不是失败', () async {
      final repository = FakeEmployeeContractRepository(
        pages: <int, EmployeeContractPage>{
          0: pageFixture(items: <EmployeeContract>[], page: 0, total: 0),
        },
      );
      final controller = EmployeeContractController(repository: repository);
      addTearDown(controller.dispose);

      await controller.load('1');

      expect(controller.phase, AsyncPhase.empty);
      expect(controller.history, isEmpty);
      expect(controller.failure, isNull);
      expect(controller.selectedContract, isNull);
    });
    test('读取失败如实呈现，可重试', () async {
      final repository = FakeEmployeeContractRepository()
        ..nextListFailure = AppFailure.network();
      final controller = EmployeeContractController(repository: repository);
      addTearDown(controller.dispose);

      await controller.load('1');
      expect(controller.phase, AsyncPhase.failed);
      expect(controller.errorMessage, isNotNull);

      repository.nextListFailure = null;
      repository.pages[0] = pageFixture(
        items: [contractFixture(contractId: 7)],
        page: 0,
      );
      await controller.retry();
      expect(controller.phase, AsyncPhase.ready);
    });

    test('默认合同在当前页时直接选中，不再请求详情', () async {
      final defaultContract = contractFixture(contractId: 11);
      final repository = buildRepository(
        firstPage: [defaultContract],
        defaultContract: defaultContract,
      );
      final controller = EmployeeContractController(repository: repository);
      addTearDown(controller.dispose);

      await controller.load('1');

      expect(controller.selectedContractId, 11);
      expect(repository.loadCallCount, 0);
    });

    test('默认合同跨页时按 id 读取详情', () async {
      final defaultContract = contractFixture(
        contractId: 42,
        contractNo: 'HT-2',
      );
      final repository = buildRepository(
        firstPage: [contractFixture(contractId: 7)],
        defaultContract: defaultContract,
        contracts: {42: defaultContract},
      );
      final controller = EmployeeContractController(repository: repository);
      addTearDown(controller.dispose);

      await controller.load('1');

      expect(repository.loadedContractIds, contains('42'));
      expect(controller.selectedContractId, 42);
      expect(controller.selectedContract?.contractNo, 'HT-2');
    });
  });

  group('切员工与草稿保留', () {
    test('切员工保留各自草稿，列表重新加载', () async {
      final repository = buildRepository(
        firstPage: [contractFixture(contractId: 7)],
        defaultContract: contractFixture(contractId: 7),
      );
      final controller = EmployeeContractController(repository: repository);
      addTearDown(controller.dispose);

      await controller.load('1');
      controller.startCreate();
      controller.updateContractNo('DRAFT-A');
      final listCountAfterFirst = repository.listCallCount;

      await controller.load('2');
      expect(controller.draft.contractNo, '');
      expect(controller.phase, AsyncPhase.ready);

      await controller.load('1');
      expect(controller.draft.contractNo, 'DRAFT-A');
      expect(repository.listCallCount, greaterThan(listCountAfterFirst));
    });

    test('切员工后旧上传成功不得写入新员工', () async {
      final repository = buildRepository(
        firstPage: <EmployeeContract>[contractFixture(contractId: 7)],
        defaultContract: contractFixture(contractId: 7),
      );
      final controller = EmployeeContractController(repository: repository);
      addTearDown(controller.dispose);
      await controller.load('1');
      repository.uploadGate = Completer<void>();

      final upload = controller.selectFile(
        fileName: 'contract-1.pdf',
        bytes: <int>[0x25, 0x50, 0x44, 0x46, 0x2d, 0x31],
      );
      await Future<void>.delayed(Duration.zero);
      await controller.load('2');
      repository.uploadGate?.complete();
      await upload;

      expect(controller.userId, '2');
      expect(controller.selectedFile, isNull);
      expect(controller.receipt, isNull);
      expect(controller.attachmentPhase, EmployeeContractAttachmentPhase.empty);
      expect(controller.draft.uploadReceipt, isNull);
      expect(repository.uploadCallCount, 1);
    });

    test('旧员工的迟到列表响应被丢弃', () async {
      final repository = buildRepository(
        firstPage: [contractFixture(contractId: 7)],
        defaultContract: contractFixture(contractId: 7),
      )..listFailsForUserIds = <String>{'2'};
      final controller = EmployeeContractController(repository: repository);
      addTearDown(controller.dispose);
      repository.listGate = Completer<void>();

      final first = controller.load('1');
      final second = controller.load('2');
      repository.listGate?.complete();
      await first;
      await second;

      expect(controller.userId, '2');
      // 员工 2 的最新读取如实失败；员工 1 的旧响应迟到后被丢弃，不落地。
      expect(controller.phase, AsyncPhase.failed);
      await Future<void>.delayed(Duration.zero);
      expect(controller.history, isEmpty);
    });
  });

  group('附件与提交门槛', () {
    test('非 PDF、空文件、超 20MiB、坏文件头都被前置拒绝', () {
      final repository = buildRepository();
      final controller = EmployeeContractController(repository: repository);
      addTearDown(controller.dispose);

      expect(
        controller.validateFile(
          fileName: 'a.docx',
          bytes: <int>[0x25, 0x50, 0x44, 0x46, 0x2d],
        ),
        isNotNull,
      );
      expect(
        controller.validateFile(fileName: 'a.pdf', bytes: <int>[]),
        isNotNull,
      );
      expect(
        controller.validateFile(
          fileName: 'a.pdf',
          bytes: List<int>.filled(
            EmployeeContractController.maxAttachmentBytes + 1,
            0x25,
          ),
        ),
        isNotNull,
      );
      expect(
        controller.validateFile(
          fileName: 'a.pdf',
          bytes: <int>[0x00, 0x01, 0x02, 0x03, 0x04],
        ),
        isNotNull,
      );
      expect(
        controller.validateFile(
          fileName: 'a.pdf',
          bytes: <int>[0x25, 0x50, 0x44, 0x46, 0x2d, 0x31],
        ),
        isNull,
      );
    });

    test('选择合法文件即自动上传，成功后 canSubmit 才打开', () async {
      final repository = buildRepository(
        defaultContract: contractFixture(contractId: 7),
      );
      final controller = EmployeeContractController(repository: repository);
      addTearDown(controller.dispose);
      await controller.load('1');

      expect(controller.canSubmit, isFalse);
      await controller.selectFile(
        fileName: 'contract-1.pdf',
        bytes: <int>[0x25, 0x50, 0x44, 0x46, 0x2d, 0x31],
      );

      expect(repository.uploadCallCount, 1);
      expect(
        controller.attachmentPhase,
        EmployeeContractAttachmentPhase.uploaded,
      );
      expect(controller.receipt?.receipt, 'receipt-1');
      controller.updateContractNo('HT-9');
      controller.updateTermType(EmployeeContractTermType.indefinite);
      controller.updateSignedOn(DateTime(2026, 5, 1));
      controller.updateStartsOn(DateTime(2026, 5, 2));
      controller.updateSalary('12000');
      expect(controller.canSubmit, isTrue);
    });

    test('上传失败后凭据不落地，提交保持关闭', () async {
      final repository = buildRepository()
        ..nextUploadFailure = AppFailure.server();
      final controller = EmployeeContractController(repository: repository);
      addTearDown(controller.dispose);
      await controller.load('1');

      await controller.selectFile(
        fileName: 'contract-1.pdf',
        bytes: <int>[0x25, 0x50, 0x44, 0x46, 0x2d, 0x31],
      );

      expect(
        controller.attachmentPhase,
        EmployeeContractAttachmentPhase.failed,
      );
      expect(controller.receipt, isNull);
      expect(controller.canSubmit, isFalse);
      expect(await controller.submit(), isFalse);
      expect(repository.createCallCount, 0);
    });

    test('重新选择文件使旧上传响应失效', () async {
      final repository = buildRepository();
      repository.receipts['a.pdf'] = EmployeeContractUploadReceipt(
        receipt: 'receipt-a',
        fileName: 'a.pdf',
        size: 1,
        expiresAt: DateTime.now().add(const Duration(days: 7)),
      );
      repository.receipts['b.pdf'] = EmployeeContractUploadReceipt(
        receipt: 'receipt-b',
        fileName: 'b.pdf',
        size: 2,
        expiresAt: DateTime.now().add(const Duration(days: 7)),
      );
      final controller = EmployeeContractController(repository: repository);
      addTearDown(controller.dispose);
      await controller.load('1');
      repository.uploadGate = Completer<void>();

      final first = controller.selectFile(
        fileName: 'a.pdf',
        bytes: <int>[0x25, 0x50, 0x44, 0x46, 0x2d, 0x31],
      );
      final second = controller.selectFile(
        fileName: 'b.pdf',
        bytes: <int>[0x25, 0x50, 0x44, 0x46, 0x2d, 0x32],
      );
      repository.uploadGate?.complete();
      await first;
      await second;

      expect(controller.selectedFile?.fileName, 'b.pdf');
      // 两次上传都已成功返回，但只有最新一次（b.pdf）的凭据允许落地。
      expect(
        controller.attachmentPhase,
        EmployeeContractAttachmentPhase.uploaded,
      );
      expect(controller.receipt?.receipt, 'receipt-b');
      expect(controller.draft.uploadReceipt, 'receipt-b');
    });

    test('创建成功后清空草稿、刷新历史并选中新合同', () async {
      final created = contractFixture(contractId: 99, contractNo: 'HT-NEW');
      final repository = buildRepository(
        firstPage: [contractFixture(contractId: 7)],
        defaultContract: contractFixture(contractId: 7),
        contracts: {99: created},
      )..createdContract = created;
      final controller = EmployeeContractController(repository: repository);
      addTearDown(controller.dispose);
      await controller.load('1');
      controller.startCreate();
      controller.updateContractNo('HT-NEW');
      controller.updateTermType(EmployeeContractTermType.indefinite);
      controller.updateSignedOn(DateTime(2026, 5, 1));
      controller.updateStartsOn(DateTime(2026, 5, 2));
      controller.updateSalary('12000.5');
      await controller.selectFile(
        fileName: 'contract-1.pdf',
        bytes: <int>[0x25, 0x50, 0x44, 0x46, 0x2d, 0x31],
      );

      final ok = await controller.submit();

      expect(ok, isTrue);
      expect(repository.createCallCount, 1);
      expect(repository.createdDrafts.single.uploadReceipt, 'receipt-1');
      expect(repository.createdDrafts.single.salary, '12000.50');
      expect(repository.createdUserIds.single, '1');
      expect(controller.draft.isBlank, isTrue);
      expect(controller.mode, EmployeeContractPaneMode.list);
      expect(controller.selectedContractId, 99);
    });

    test('服务器字段错误映射到对应输入', () async {
      final repository = buildRepository()
        ..nextCreateFailure = AppFailure.validation(
          '合同编号已存在。',
          fieldName: 'contractNo',
        );
      final controller = EmployeeContractController(repository: repository);
      addTearDown(controller.dispose);
      await controller.load('1');
      controller.startCreate();
      controller.updateContractNo('HT-DUP');
      controller.updateTermType(EmployeeContractTermType.indefinite);
      controller.updateSignedOn(DateTime(2026, 5, 1));
      controller.updateStartsOn(DateTime(2026, 5, 2));
      controller.updateSalary('12000');
      await controller.selectFile(
        fileName: 'contract-1.pdf',
        bytes: <int>[0x25, 0x50, 0x44, 0x46, 0x2d, 0x31],
      );

      final ok = await controller.submit();

      expect(ok, isFalse);
      expect(
        controller.fieldErrors[EmployeeContractField.contractNo],
        '合同编号已存在。',
      );
      // 冲突之外的提交失败不清空草稿，凭据仍可重试。
      expect(controller.draft.uploadReceipt, 'receipt-1');
    });

    test('静态校验覆盖 64 码点与 FIXED 结束日期', () {
      final repository = buildRepository();
      final controller = EmployeeContractController(repository: repository);
      addTearDown(controller.dispose);

      final tooLong =
          'h' * (EmployeeContractController.maxContractNoCodePoints + 1);
      var errors = controller.validateDraft(
        EmployeeContractDraft(
          contractNo: tooLong,
          termType: EmployeeContractTermType.fixed,
          signedOn: DateTime(2026, 1, 1),
          startsOn: DateTime(2026, 1, 2),
          endsOn: DateTime(2026, 1, 3),
          salary: '12000',
        ),
      );
      expect(errors[EmployeeContractField.contractNo], isNotNull);

      errors = controller.validateDraft(
        EmployeeContractDraft(
          contractNo: 'HT-1',
          termType: EmployeeContractTermType.fixed,
          signedOn: DateTime(2026, 1, 1),
          startsOn: DateTime(2026, 1, 2),
          endsOn: DateTime(2026, 1, 1),
          salary: '12000',
        ),
      );
      expect(errors[EmployeeContractField.endsOn], isNotNull);

      errors = controller.validateDraft(
        EmployeeContractDraft(
          contractNo: 'HT-1',
          termType: EmployeeContractTermType.indefinite,
          signedOn: DateTime(2026, 1, 1),
          startsOn: DateTime(2026, 1, 2),
          endsOn: DateTime(2026, 1, 3),
          salary: '12000',
        ),
      );
      expect(errors[EmployeeContractField.endsOn], isNotNull);
    });

    test('月薪校验与两位小数规范化提交', () async {
      final cases = <(String, String)>[
        ('12000', '12000.00'),
        ('12000.5', '12000.50'),
        ('9999999999999999.99', '9999999999999999.99'),
      ];
      for (final (input, expected) in cases) {
        final created = contractFixture(contractId: 99, contractNo: 'HT-NEW');
        final repository = buildRepository(
          defaultContract: contractFixture(contractId: 7),
          contracts: {99: created},
        )..createdContract = created;
        final controller = EmployeeContractController(repository: repository);
        addTearDown(controller.dispose);
        await controller.load('1');
        controller.startCreate();
        controller.updateContractNo('HT-NEW');
        controller.updateTermType(EmployeeContractTermType.indefinite);
        controller.updateSignedOn(DateTime(2026, 5, 1));
        controller.updateStartsOn(DateTime(2026, 5, 2));
        controller.updateSalary(input);
        await controller.selectFile(
          fileName: 'contract-1.pdf',
          bytes: <int>[0x25, 0x50, 0x44, 0x46, 0x2d, 0x31],
        );
        expect(controller.canSubmit, isTrue, reason: input);
        expect(await controller.submit(), isTrue, reason: input);
        expect(repository.createdDrafts.single.salary, expected);
      }
    });

    test('非法月薪阻断创建且保留草稿', () async {
      final repository = buildRepository(
        defaultContract: contractFixture(contractId: 7),
      );
      final controller = EmployeeContractController(repository: repository);
      addTearDown(controller.dispose);
      await controller.load('1');
      controller.startCreate();
      controller.updateContractNo('HT-BAD');
      controller.updateTermType(EmployeeContractTermType.indefinite);
      controller.updateSignedOn(DateTime(2026, 5, 1));
      controller.updateStartsOn(DateTime(2026, 5, 2));
      await controller.selectFile(
        fileName: 'contract-1.pdf',
        bytes: <int>[0x25, 0x50, 0x44, 0x46, 0x2d, 0x31],
      );
      for (final invalid in <String>[
        '',
        '0',
        '-1',
        '12.345',
        '1e3',
        '12345678901234567',
      ]) {
        controller.updateSalary(invalid);
        expect(
          controller.fieldErrors[EmployeeContractField.salary],
          isNotNull,
          reason: invalid,
        );
        expect(controller.canSubmit, isFalse, reason: invalid);
        expect(await controller.submit(), isFalse, reason: invalid);
        expect(repository.createCallCount, 0);
        expect(controller.draft.contractNo, 'HT-BAD');
        expect(controller.draft.uploadReceipt, 'receipt-1');
        expect(controller.selectedFile, isNotNull);
      }
      // 初始表单不自动填入默认月薪。
      controller.discardDraft();
      controller.startCreate();
      expect(controller.draft.salary, isEmpty);
    });
  });

  group('停用与下载', () {
    test('停用按所选合同执行并刷新历史', () async {
      final selected = contractFixture(contractId: 7);
      final repository = buildRepository(
        firstPage: [selected],
        defaultContract: selected,
        contracts: {7: selected},
      );
      final controller = EmployeeContractController(repository: repository);
      addTearDown(controller.dispose);
      await controller.load('1');

      // 停用端点只返回 contractId/disabledAt；控制器按同 id 重读服务端最新事实。
      repository.contracts[7] = contractFixture(
        contractId: 7,
        status: EmployeeContractStatus.disabled,
      );

      final ok = await controller.disableSelected();

      expect(ok, isTrue);
      expect(repository.disabledContractIds, ['7']);
      expect(repository.loadCallCount, greaterThan(0));
      expect(
        controller.selectedContract?.status,
        EmployeeContractStatus.disabled,
      );
      expect(controller.canDisable, isFalse);
    });

    test('下载按所选合同执行，返回受控附件', () async {
      final selected = contractFixture(
        contractId: 7,
        attachmentName: 'server-name.pdf',
      );
      final repository = buildRepository(
        firstPage: [selected],
        defaultContract: selected,
        contracts: {7: selected},
      );
      final controller = EmployeeContractController(repository: repository);
      addTearDown(controller.dispose);
      await controller.load('1');

      final attachment = await controller.downloadSelected();

      expect(repository.downloadedContractIds, ['7']);
      expect(attachment?.fileName, 'server-name.pdf');
      expect(attachment?.bytes, hasLength(4));
    });

    test('下载结果与所选合同不一致时报失败而非成功', () async {
      final selected = contractFixture(contractId: 7);
      final repository =
          buildRepository(
              firstPage: [selected],
              defaultContract: selected,
              contracts: {7: selected},
            )
            ..attachments[7] = EmployeeContractAttachment(
              contractId: 8,
              fileName: 'wrong.pdf',
              bytes: <int>[1],
            );
      final controller = EmployeeContractController(repository: repository);
      addTearDown(controller.dispose);
      await controller.load('1');

      final attachment = await controller.downloadSelected();

      expect(attachment, isNull);
      expect(controller.downloadFailure, isNotNull);
    });

    test('预览受控读取返回真实字节且不改变下载状态与提示', () async {
      final selected = contractFixture(
        contractId: 7,
        attachmentName: 'server-name.pdf',
      );
      final repository = buildRepository(
        firstPage: [selected],
        defaultContract: selected,
        contracts: {7: selected},
      );
      final controller = EmployeeContractController(repository: repository);
      addTearDown(controller.dispose);
      await controller.load('1');

      final bytes = await controller.loadSelectedAttachmentForPreview();

      expect(repository.downloadedContractIds, ['7']);
      expect(bytes, hasLength(4));
      expect(controller.isDownloading, isFalse);
      expect(controller.downloadFailure, isNull);
      expect(controller.actionMessage, isNull);
      expect(controller.downloadFailure, isNull);
    });

    test('预览受控读取失败与权限撤销隔离且不落地旧附件', () async {
      final selected = contractFixture(contractId: 7);
      final repository = buildRepository(
        firstPage: [selected],
        defaultContract: selected,
        contracts: {7: selected},
      )..nextDownloadFailure = AppFailure.forbidden();
      final controller = EmployeeContractController(repository: repository);
      addTearDown(controller.dispose);
      await controller.load('1');

      expect(
        () => controller.loadSelectedAttachmentForPreview(),
        throwsA(isA<AppFailure>()),
      );
      await pumpEventQueue();
      expect(controller.selectedContractId, isNull);
      expect(controller.phase, AsyncPhase.denied);
      expect(controller.actionMessage, isNull);
    });

    test('预览读取结果与所选合同不一致时报失败而非返回', () async {
      final selected = contractFixture(contractId: 7);
      final repository =
          buildRepository(
              firstPage: [selected],
              defaultContract: selected,
              contracts: {7: selected},
            )
            ..attachments[7] = EmployeeContractAttachment(
              contractId: 8,
              fileName: 'wrong.pdf',
              bytes: <int>[1],
            );
      final controller = EmployeeContractController(repository: repository);
      addTearDown(controller.dispose);
      await controller.load('1');

      expect(
        () => controller.loadSelectedAttachmentForPreview(),
        throwsA(isA<AppFailure>()),
      );
      expect(controller.isDownloading, isFalse);
    });
  });

  group('失权与并发门槛', () {
    test('凭据过期时提交被拦截并要求重传，其它输入保留', () async {
      final repository = buildRepository(
        defaultContract: contractFixture(contractId: 7),
      );
      repository.receipts['expired.pdf'] = EmployeeContractUploadReceipt(
        receipt: 'receipt-expired',
        fileName: 'expired.pdf',
        size: 8,
        expiresAt: DateTime.now().subtract(const Duration(days: 1)),
      );
      final controller = EmployeeContractController(repository: repository);
      addTearDown(controller.dispose);
      await controller.load('1');
      await controller.selectFile(
        fileName: 'expired.pdf',
        bytes: <int>[0x25, 0x50, 0x44, 0x46, 0x2d, 0x31],
      );
      controller.updateContractNo('HT-EXP');
      controller.updateTermType(EmployeeContractTermType.indefinite);
      controller.updateSignedOn(DateTime(2026, 5, 1));
      controller.updateStartsOn(DateTime(2026, 5, 2));
      controller.updateSalary('12000');
      expect(controller.isReceiptExpired, isTrue);
      expect(controller.canSubmit, isFalse);

      final ok = await controller.submit();

      expect(ok, isFalse);
      expect(repository.createCallCount, 0);
      // 凭据回到可重传状态；其它输入保留，不清空草稿。
      expect(controller.draft.contractNo, 'HT-EXP');
      expect(controller.draft.uploadReceipt, isNull);
      expect(
        controller.fieldErrors[EmployeeContractField.attachment],
        contains('重新上传'),
      );

      // 对同一文件重新上传成功后提交重新打开。
      await controller.selectFile(
        fileName: 'contract-1.pdf',
        bytes: <int>[0x25, 0x50, 0x44, 0x46, 0x2d, 0x31],
      );
      expect(controller.canSubmit, isTrue);
    });

    test('服务端判定失权后清空合同内容与草稿并进入无权限态', () async {
      final selected = contractFixture(contractId: 7);
      final repository = buildRepository(
        firstPage: [selected],
        defaultContract: selected,
        contracts: {7: selected},
      );
      final controller = EmployeeContractController(repository: repository);
      addTearDown(controller.dispose);
      await controller.load('1');
      controller.startCreate();
      controller.updateContractNo('DRAFT-X');

      repository.nextListFailure = AppFailure.forbidden(message: '无权查看该员工的合同。');
      await controller.load('2');

      // 失权收束：列表、选中、草稿与凭据全部清空，人员基础页不受影响。
      expect(controller.phase, AsyncPhase.denied);
      expect(controller.history, isEmpty);
      expect(controller.selectedContract, isNull);
      expect(controller.draft.isBlank, isTrue);
      expect(controller.selectedFile, isNull);
      expect(controller.canSubmit, isFalse);
    });

    test('服务端判定凭据过期时提交进入重传流程，不续用旧凭据', () async {
      final repository =
          buildRepository(defaultContract: contractFixture(contractId: 7))
            ..nextCreateFailure = AppFailure(
              FailureKind.validation,
              code: 'CONTRACT_FIELD_INVALID',
              message: '上传凭据已过期',
              fields: <String, String>{'uploadReceipt': '上传凭据已过期'},
            );
      final controller = EmployeeContractController(repository: repository);
      addTearDown(controller.dispose);
      await controller.load('1');
      await controller.selectFile(
        fileName: 'contract-1.pdf',
        bytes: <int>[0x25, 0x50, 0x44, 0x46, 0x2d, 0x31],
      );
      controller.updateContractNo('HT-EXP2');
      controller.updateTermType(EmployeeContractTermType.indefinite);
      controller.updateSignedOn(DateTime(2026, 5, 1));
      controller.updateStartsOn(DateTime(2026, 5, 2));
      controller.updateSalary('12000');
      expect(controller.canSubmit, isTrue);

      final ok = await controller.submit();

      expect(ok, isFalse);
      expect(repository.createCallCount, 1);
      // 本地凭据未过期，创建请求照发；服务端拒绝后进入与本地过期一致的重传态。
      expect(controller.draft.contractNo, 'HT-EXP2');
      expect(controller.draft.uploadReceipt, isNull);
      expect(controller.receipt, isNull);
      expect(
        controller.attachmentPhase,
        EmployeeContractAttachmentPhase.failed,
      );
      expect(
        controller.fieldErrors[EmployeeContractField.attachment],
        contains('重新上传'),
      );

      // 重新上传同一文件后提交重新打开。
      await controller.selectFile(
        fileName: 'contract-1.pdf',
        bytes: <int>[0x25, 0x50, 0x44, 0x46, 0x2d, 0x31],
      );
      expect(controller.canSubmit, isTrue);
    });

    test('上传被服务端判定失权时收束合同状态', () async {
      final selected = contractFixture(contractId: 7);
      final repository = buildRepository(
        firstPage: [selected],
        defaultContract: selected,
        contracts: {7: selected},
      )..nextUploadFailure = AppFailure.forbidden(message: '无权上传该员工附件。');
      final controller = EmployeeContractController(repository: repository);
      addTearDown(controller.dispose);
      await controller.load('1');
      controller.startCreate();
      controller.updateContractNo('DRAFT-UP');

      await controller.selectFile(
        fileName: 'contract-1.pdf',
        bytes: <int>[0x25, 0x50, 0x44, 0x46, 0x2d, 0x31],
      );

      // 失权收束：列表、选中、草稿与凭据全部清空并进入无权限态。
      expect(controller.phase, AsyncPhase.denied);
      expect(controller.history, isEmpty);
      expect(controller.selectedContract, isNull);
      expect(controller.selectedFile, isNull);
      expect(controller.draft.isBlank, isTrue);
      expect(controller.canSubmit, isFalse);
    });

    test('放弃草稿清空表单与附件状态并回到列表，历史不受影响', () async {
      final selected = contractFixture(contractId: 7);
      final repository = buildRepository(
        firstPage: [selected],
        defaultContract: selected,
        contracts: {7: selected},
      );
      final controller = EmployeeContractController(repository: repository);
      addTearDown(controller.dispose);
      await controller.load('1');
      controller.startCreate();
      controller.updateContractNo('DRAFT-BIN');
      controller.updateTermType(EmployeeContractTermType.indefinite);
      await controller.selectFile(
        fileName: 'contract-1.pdf',
        bytes: <int>[0x25, 0x50, 0x44, 0x46, 0x2d, 0x31],
      );
      expect(controller.hasUnsavedDraft, isTrue);

      controller.discardDraft();

      expect(controller.mode, EmployeeContractPaneMode.list);
      expect(controller.draft.isBlank, isTrue);
      expect(controller.selectedFile, isNull);
      expect(controller.receipt, isNull);
      expect(controller.attachmentPhase, EmployeeContractAttachmentPhase.empty);
      expect(controller.hasUnsavedDraft, isFalse);
      // 历史与选中不受放弃动作影响。
      expect(controller.history, hasLength(1));
      expect(controller.selectedContractId, 7);
    });

    test('并发的合同选择只有最后一次落地', () async {
      final first = contractFixture(contractId: 7, contractNo: 'HT-007');
      final second = contractFixture(contractId: 8, contractNo: 'HT-008');
      final repository = buildRepository(
        firstPage: [first, second],
        defaultContract: first,
        contracts: {7: first, 8: second},
        total: 2,
      );
      final controller = EmployeeContractController(repository: repository);
      addTearDown(controller.dispose);
      await controller.load('1');
      expect(controller.selectedContractId, 7);
      repository.loadGate = Completer<void>();

      final firstSelect = controller.selectContract(7);
      final secondSelect = controller.selectContract(8);
      repository.loadGate?.complete();
      await firstSelect;
      await secondSelect;

      expect(controller.selectedContractId, 8);
      expect(controller.selectedContract?.contractNo, 'HT-008');
      expect(controller.isLoadingSelected, isFalse);
    });
  });
}
