import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/personnel/employee_contract_controller.dart';
import 'package:pandora_actions/admin/features/personnel/employee_contract_models.dart';
import 'package:pandora_actions/admin/features/personnel/personnel_models.dart';
import 'package:pandora_actions/admin/features/personnel/widgets/employee_contract_attachment_preview_stub.dart';
import 'package:pandora_actions/admin/features/personnel/widgets/employee_contract_pane.dart';
import 'package:pandora_actions/admin/features/personnel/widgets/personnel_field_grid.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import 'support/fake_employee_contract_repository.dart';
import 'support/fake_personnel_repository.dart';

void main() {
  /// 有限帧推进；不使用 `pumpAndSettle`（光标等持续动画会超时）。
  Future<void> pumpFrames(WidgetTester tester, {int frames = 24}) async {
    for (int i = 0; i < frames; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<EmployeeContractController> openPane(
    WidgetTester tester,
    FakeEmployeeContractRepository repository, {
    Personnel? employee,
  }) async {
    final controller = EmployeeContractController(repository: repository);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: SizedBox(
            width: 720,
            child: EmployeeContractPane(
              controller: controller,
              userId: '1',
              employeeName: '张三',
              employee: employee,
              onBack: () {},
            ),
          ),
        ),
      ),
    );
    await controller.load('1');
    await pumpFrames(tester);
    return controller;
  }

  group('合同识别提示', () {
    late FakeEmployeeContractRepository repo;
    final employee = testPersonnel(
      id: '1',
      name: '张三',
      idCard: ' 1234x ',
      phone: '',
    );
    const different = EmployeeContractRecognition(
      idCard: ' 5678x ',
      name: '李明',
      phone: '13900000000',
      salary: '8100.25',
    );
    final retry = find.byKey(const Key('employee-contract-retry-recognition'));
    final submit = find.byKey(const Key('employee-contract-submit'));
    final warnings = find.textContaining('与当前员工不一致');
    setUp(() {
      final selected = contractFixture(contractId: 7);
      repo = buildSingleContractRepository(selected)
        ..createdContract = selected
        ..onRecognize = () async => different;
      for (final file in ['合同.pdf', '新合同.pdf']) {
        repo.receipts[file] = EmployeeContractUploadReceipt(
          receipt: 'receipt-$file',
          fileName: file,
          size: 6,
          expiresAt: DateTime.now().add(const Duration(days: 1)),
        );
      }
    });

    Future<void> upload(
      WidgetTester tester,
      EmployeeContractController controller, [
      String file = '合同.pdf',
    ]) async {
      controller.startCreate();
      await controller.selectFile(
        fileName: file,
        bytes: const [37, 80, 68, 70, 45, 49],
      );
      await pumpFrames(tester);
    }

    Future<void> press(WidgetTester tester, Finder button) async {
      await tester.ensureVisible(button);
      await tester.pump();
      await tester.tap(button);
      await pumpFrames(tester);
    }

    testWidgets('识别失败或无可识别字段显示提示与重新识别入口且保留附件状态', (tester) async {
      final controller = await openPane(tester, repo, employee: employee);
      repo.onRecognize = () async => throw AppFailure.timeout(message: '请求超时');
      await upload(tester, controller);
      expect(find.text('识别失败：请求超时'), findsOneWidget);
      expect(find.text('上传成功：合同.pdf'), findsOneWidget);
      expect(retry, findsOneWidget);
      repo.onRecognize = null;
      await press(tester, retry);
      expect(find.textContaining('未识别到可识别字段'), findsOneWidget);
      expect(find.textContaining('识别失败'), findsNothing);
      expect(find.text('上传成功：合同.pdf'), findsOneWidget);
      expect(controller.draft.salary, isEmpty);
      await tester.enterText(
        find.byKey(const Key('employee-contract-salary')),
        '9000',
      );
      await tester.pump();
      expect(controller.canSubmit, isTrue);
      repo.onRecognize = () async => different;
      await press(tester, retry);
      expect(find.text('识别完成，请确认预填内容'), findsOneWidget);
      expect(find.text('9000'), findsOneWidget);
      expect(retry, findsNothing);
      expect(repo.uploadCallCount, 1);
      expect(repo.recognitionCalls, hasLength(3));
      expect(
        repo.recognitionCalls,
        everyElement((userId: '1', uploadReceipt: 'receipt-合同.pdf')),
      );
    });

    testWidgets('附件后按字段显示身份证号姓名手机号差异警告并同时显示识别值与员工值', (tester) async {
      final controller = await openPane(tester, repo, employee: employee);
      await upload(tester, controller);
      expect(find.text('8100.25'), findsOneWidget);
      expect(find.textContaining('识别失败'), findsNothing);
      expect(warnings, findsNWidgets(3));
      var bottom = tester
          .getBottomLeft(
            find.byKey(const Key('employee-contract-recognition-state')),
          )
          .dy;
      for (final entry in {
        'idCard': '身份证号与当前员工不一致：识别值 5678x，员工值 1234x',
        'name': '姓名与当前员工不一致：识别值 李明，员工值 张三',
        'phone': '手机号与当前员工不一致：识别值 13900000000，员工值 未填写',
      }.entries) {
        final row = find.byKey(
          Key('employee-contract-identity-warning-${entry.key}'),
        );
        expect(tester.widget<Text>(row).data, entry.value);
        expect(tester.getTopLeft(row).dy, greaterThan(bottom));
        bottom = tester.getBottomLeft(row).dy;
      }
      expect(tester.getTopLeft(submit).dy, greaterThan(bottom));
      expect(controller.fieldErrors, isEmpty);
    });

    testWidgets('身份差异警告不阻断人工提交且不修改员工资料', (tester) async {
      final controller = await openPane(tester, repo, employee: employee);
      await upload(tester, controller);
      controller.updateSalary('8700');
      await tester.pump();
      expect(warnings, findsNWidgets(3));
      expect(controller.canSubmit, isTrue);
      final expected = controller.draft.copyWith(salary: '8700.00');
      await press(tester, submit);
      expect(repo.createdUserIds, ['1']);
      expect(repo.createdDrafts, [expected]);
      expect(employee.name, '张三');
      expect(employee.idCard, ' 1234x ');
      expect(employee.phone, isEmpty);
      expect(warnings, findsNothing);
      controller.startCreate();
      await tester.pump();
      expect(warnings, findsNothing);
    });

    testWidgets('识别匹配或 null 字段不显示警告', (tester) async {
      final controller = await openPane(
        tester,
        repo,
        employee: testPersonnel(id: '1', idCard: ' 1234x ', phone: ' 123 '),
      );
      for (final result in [
        const EmployeeContractRecognition(
          idCard: '1234X',
          name: ' 张三 ',
          phone: '123',
        ),
        const EmployeeContractRecognition(name: '张三', phone: '  '),
      ]) {
        repo.onRecognize = () async => result;
        await upload(tester, controller);
        expect(warnings, findsNothing);
        expect(find.text('识别完成，请确认预填内容'), findsOneWidget);
      }
    });

    testWidgets('无 employee 快照或识别未成功时不显示警告', (tester) async {
      final without = await openPane(tester, repo);
      await upload(tester, without);
      expect(without.recognition, different);
      expect(warnings, findsNothing);
      final controller = await openPane(tester, repo, employee: employee);
      final pending = Completer<EmployeeContractRecognition>();
      repo.onRecognize = () => pending.future;
      await upload(tester, controller);
      expect(find.text('正在识别合同内容…'), findsOneWidget);
      expect(warnings, findsNothing);
      pending.completeError(AppFailure.timeout());
      await pumpFrames(tester);
      expect(find.textContaining('识别失败'), findsOneWidget);
      expect(warnings, findsNothing);
    });

    testWidgets('切换员工或替换文件后旧警告消失', (tester) async {
      final controller = await openPane(tester, repo, employee: employee);
      await upload(tester, controller);
      expect(warnings, findsNWidgets(3));
      repo.onRecognize = null;
      await upload(tester, controller, '新合同.pdf');
      expect(warnings, findsNothing);
      repo.onRecognize = () async => different;
      await upload(tester, controller);
      expect(warnings, findsNWidgets(3));
      await controller.load('2');
      controller.startCreate();
      await pumpFrames(tester);
      expect(warnings, findsNothing);
    });
  });

  testWidgets('合同事实只读且新建表单使用同一值列', (tester) async {
    final selected = contractFixture(
      contractId: 7,
      contractNo: 'HT-007',
      endsOn: DateTime(2026, 12, 31),
    );
    final repository = buildSingleContractRepository(selected);
    final controller = await openPane(tester, repository);
    final row = find.byWidgetPredicate(
      (w) => w is PersonnelFieldGridRow && w.label == '合同编号',
    );
    final readValue = find.descendant(of: row, matching: find.text('HT-007'));
    final readX = tester.getTopLeft(readValue.first).dx;
    expect(find.byType(PaperTextField), findsNothing);
    expect(find.byKey(const Key('employee-contract-submit')), findsNothing);
    expect(repository.createCallCount, 0);
    await tester.tap(find.byKey(const Key('employee-contract-create')));
    await pumpFrames(tester);
    final field = find.byKey(const Key('employee-contract-no'));
    expect(tester.getTopLeft(field).dx, closeTo(readX, 0.1));
    controller.updateTermType(EmployeeContractTermType.fixed);
    await pumpFrames(tester);
    for (final key in [
      'employee-contract-term-type',
      'employee-contract-signed-on',
      'employee-contract-starts-on',
      'employee-contract-ends-on',
      'employee-contract-salary',
    ]) {
      expect(tester.getTopLeft(find.byKey(Key(key))).dx, closeTo(readX, 0.1));
    }
    expect(repository.createCallCount, 0);
    expect(
      find.descendant(of: row, matching: find.text('合同编号')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('详情视图展示选中合同与历史表，可切回资料', (WidgetTester tester) async {
    final selected = contractFixture(contractId: 7, contractNo: 'HT-007');
    final repository = buildSingleContractRepository(selected);
    var backCalled = false;
    final controller = EmployeeContractController(repository: repository);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: SizedBox(
            width: 720,
            child: EmployeeContractPane(
              controller: controller,
              userId: '1',
              employeeName: '张三',
              onBack: () => backCalled = true,
            ),
          ),
        ),
      ),
    );
    await controller.load('1');
    await pumpFrames(tester);

    expect(find.byKey(const Key('employee-contract-back')), findsOneWidget);
    expect(find.text('合同管理 · 张三'), findsOneWidget);
    expect(find.text('HT-007'), findsWidgets);
    expect(
      find.byKey(const Key('employee-contract-history-7')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('employee-contract-download')), findsOneWidget);

    await tester.tap(find.byKey(const Key('employee-contract-back')));
    await pumpFrames(tester);
    expect(backCalled, isTrue);
  });

  testWidgets('合同详情展示月薪且无编辑控件', (tester) async {
    final selected = contractFixture(
      contractId: 7,
      contractNo: 'HT-007',
      salary: '8500.50',
    );
    final repository = buildSingleContractRepository(selected);
    final controller = await openPane(tester, repository);
    final row = find.byWidgetPredicate(
      (w) => w is PersonnelFieldGridRow && w.label == '月薪（人民币元）',
    );
    expect(row, findsOneWidget);
    expect(
      find.descendant(of: row, matching: find.text('8500.50')),
      findsOneWidget,
    );
    expect(find.byType(PaperTextField), findsNothing);
    expect(find.byKey(const Key('employee-contract-submit')), findsNothing);
    expect(repository.createCallCount, 0);
    expect(controller.selectedContract?.salary, '8500.50');
  });

  testWidgets('非法月薪就近提示不请求', (tester) async {
    final selected = contractFixture(contractId: 7);
    final repository = buildSingleContractRepository(selected)
      ..receipts['contract.pdf'] = EmployeeContractUploadReceipt(
        receipt: 'receipt-1',
        fileName: 'contract.pdf',
        size: 6,
        expiresAt: DateTime.now().add(const Duration(days: 7)),
      );
    final controller = await openPane(tester, repository);
    await tester.tap(find.byKey(const Key('employee-contract-create')));
    await pumpFrames(tester);
    expect(controller.draft.salary, isEmpty);
    controller.updateContractNo('HT-BAD');
    controller.updateTermType(EmployeeContractTermType.indefinite);
    controller.updateSignedOn(DateTime(2026, 5, 1));
    controller.updateStartsOn(DateTime(2026, 5, 2));
    await controller.selectFile(
      fileName: 'contract.pdf',
      bytes: <int>[0x25, 0x50, 0x44, 0x46, 0x2d, 0x31],
    );
    await pumpFrames(tester);
    final salaryField = find.byKey(const Key('employee-contract-salary'));
    await tester.ensureVisible(salaryField);
    await tester.enterText(salaryField, '12.345');
    await pumpFrames(tester);
    final row = find.byWidgetPredicate(
      (w) => w is PersonnelFieldGridRow && w.label == '月薪（人民币元）',
    );
    expect(
      find.descendant(
        of: row,
        matching: find.text('月薪必须大于 0，最多 16 位整数和 2 位小数。'),
      ),
      findsOneWidget,
    );
    expect(controller.canSubmit, isFalse);
    final submitButton = tester.widget<PaperButton>(
      find.byKey(const Key('employee-contract-submit')),
    );
    expect(submitButton.onPressed, isNull);
    expect(repository.createCallCount, 0);
    expect(controller.draft.contractNo, 'HT-BAD');
    expect(controller.draft.uploadReceipt, 'receipt-1');
    expect(controller.selectedFile, isNotNull);
  });

  testWidgets('切换只读历史合同和调整窗口不会触发写入', (tester) async {
    final first = contractFixture(contractId: 7, contractNo: 'HT-007');
    final second = contractFixture(contractId: 8, contractNo: 'HT-008');
    final repository = FakeEmployeeContractRepository(
      pages: {
        0: pageFixture(
          items: [first, second],
          page: 0,
          total: 2,
          defaultContractId: 7,
        ),
      },
      contracts: {7: first, 8: second},
    );
    final controller = await openPane(tester, repository);
    await tester.tap(find.byKey(const Key('employee-contract-history-8')));
    await pumpFrames(tester);
    tester.view.physicalSize = const Size(1100, 850);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpFrames(tester);

    expect(controller.selectedContractId, 8);
    expect(find.byType(PaperTextField), findsNothing);
    expect(find.byKey(const Key('employee-contract-submit')), findsNothing);
    expect(repository.createCallCount, 0);
    expect(repository.disableCallCount, 0);
    expect(repository.uploadCallCount, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('空历史显示暂无合同，提供新建入口', (WidgetTester tester) async {
    final repository = FakeEmployeeContractRepository(
      pages: <int, EmployeeContractPage>{
        0: pageFixture(items: <EmployeeContract>[], page: 0, total: 0),
      },
    );
    final controller = await openPane(tester, repository);

    expect(find.text('暂无合同'), findsWidgets);
    expect(
      find.byKey(const Key('employee-contract-empty-create')),
      findsOneWidget,
    );
    expect(controller.phase, AsyncPhase.empty);
  });

  testWidgets('列表失败显示错误与重试，不把失败当空表', (WidgetTester tester) async {
    final repository = FakeEmployeeContractRepository()
      ..nextListFailure = AppFailure.network();
    final controller = await openPane(tester, repository);

    expect(find.text('合同读取失败'), findsOneWidget);
    expect(
      find.byKey(const Key('employee-contract-empty-create')),
      findsNothing,
    );
    expect(controller.failure, isNotNull);
  });

  testWidgets('新建表单：静态校验未过时提交不发请求，附件门槛独立', (WidgetTester tester) async {
    final selected = contractFixture(contractId: 7, contractNo: 'HT-007');
    final repository = buildSingleContractRepository(selected);
    final controller = await openPane(tester, repository);

    await tester.tap(find.byKey(const Key('employee-contract-create')));
    await pumpFrames(tester);
    expect(find.byKey(const Key('employee-contract-no')), findsOneWidget);

    final suggestedNo = controller.draft.contractNo;
    expect(suggestedNo, startsWith('HT-1-'));
    // 默认值已填，但缺少附件时提交按钮仍禁用。
    final submitButton = tester.widget<PaperButton>(
      find.byKey(const Key('employee-contract-submit')),
    );
    expect(submitButton.onPressed, isNull);
    expect(controller.canSubmit, isFalse);
    expect(
      find.byKey(const Key('employee-contract-form-message')),
      findsNothing,
    );
    await tester.tap(find.byKey(const Key('employee-contract-submit')));
    await pumpFrames(tester);
    expect(repository.createCallCount, 0);

    // 返回资料再进入：草稿保留。
    await tester.tap(find.byKey(const Key('employee-contract-cancel-create')));
    await pumpFrames(tester);
    await tester.tap(find.byKey(const Key('employee-contract-create')));
    await pumpFrames(tester);
    expect(controller.draft.contractNo, suggestedNo);
  });

  testWidgets('800宽两倍字级合同错误留在字段行并可滚动', (tester) async {
    tester.view.physicalSize = const Size(800, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final selected = contractFixture(contractId: 7, contractNo: 'HT-007');
    final repository = buildSingleContractRepository(selected);
    final controller = EmployeeContractController(repository: repository);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(800, 600),
            textScaler: TextScaler.linear(2),
          ),
          child: Scaffold(
            body: EmployeeContractPane(
              controller: controller,
              userId: '1',
              employeeName: '张三',
              onBack: () {},
            ),
          ),
        ),
      ),
    );
    await controller.load('1');
    controller.startCreate();
    controller.updateContractNo('');
    controller.updateTermType(EmployeeContractTermType.fixed);
    controller.updateSignedOn(DateTime(2026, 5, 1));
    controller.updateStartsOn(DateTime(2026, 6, 1));
    controller.updateEndsOn(DateTime(2026, 5, 1));
    expect(await controller.submit(), isFalse);
    await pumpFrames(tester);

    Finder row(String label) => find.byWidgetPredicate(
      (w) => w is PersonnelFieldGridRow && w.label == label,
    );
    final numberError = find.descendant(
      of: row('合同编号'),
      matching: find.text('请填写合同编号。'),
    );
    final dateError = find.descendant(
      of: row('结束日期'),
      matching: find.text('结束日期不能早于开始日期。'),
    );
    expect(numberError, findsOneWidget);
    expect(dateError, findsOneWidget);
    expect(find.byKey(const Key('employee-contract-history-7')), findsNothing);
    await tester.ensureVisible(dateError);
    await pumpFrames(tester);
    await tester.ensureVisible(
      find.byKey(const Key('employee-contract-submit')),
    );
    await pumpFrames(tester);
    expect(repository.createCallCount, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('选择历史合同改变上方展示；下载按所选执行', (WidgetTester tester) async {
    final first = contractFixture(contractId: 7, contractNo: 'HT-007');
    final second = contractFixture(
      contractId: 8,
      contractNo: 'HT-008',
      attachmentName: 'server-8.pdf',
    );
    final repository = FakeEmployeeContractRepository(
      pages: <int, EmployeeContractPage>{
        0: pageFixture(
          items: [first, second],
          page: 0,
          total: 2,
          defaultContractId: 7,
        ),
      },
      contracts: <int, EmployeeContract>{7: first, 8: second},
      attachments: <int, EmployeeContractAttachment>{
        7: EmployeeContractAttachment(
          contractId: 7,
          fileName: 'server-7.pdf',
          bytes: <int>[1],
        ),
        8: EmployeeContractAttachment(
          contractId: 8,
          fileName: 'server-8.pdf',
          bytes: <int>[2],
        ),
      },
    );
    final controller = await openPane(tester, repository);
    expect(controller.selectedContractId, 7);

    await tester.tap(find.byKey(const Key('employee-contract-history-8')));
    await pumpFrames(tester);
    expect(controller.selectedContractId, 8);
    expect(find.text('HT-008'), findsWidgets);

    await tester.tap(find.byKey(const Key('employee-contract-download')));
    await pumpFrames(tester);
    expect(repository.downloadedContractIds, ['8']);
    expect(controller.actionMessage, isNotNull);
  });

  testWidgets('下载失败和失权不展示附件地址，失权清除合同详情', (tester) async {
    final selected = contractFixture(contractId: 7, contractNo: 'HT-007');
    final repository = buildSingleContractRepository(selected)
      ..nextDownloadFailure = AppFailure.network(
        cause: Uri.parse(
          'https://example.invalid/private.pdf?signature=secret',
        ),
      );
    final controller = await openPane(tester, repository);

    await tester.tap(find.byKey(const Key('employee-contract-download')));
    await pumpFrames(tester);
    expect(
      find.byKey(const Key('employee-contract-download-error')),
      findsOneWidget,
    );
    expect(find.textContaining('example.invalid'), findsNothing);
    expect(find.textContaining('signature=secret'), findsNothing);
    expect(controller.selectedContractId, 7);
    expect(controller.actionMessage, isNull);

    repository.nextDownloadFailure = AppFailure.forbidden();
    await tester.tap(find.byKey(const Key('employee-contract-download')));
    await pumpFrames(tester);
    expect(find.text('没有劳动合同权限'), findsOneWidget);
    expect(find.text('HT-007'), findsNothing);
    expect(find.textContaining('example.invalid'), findsNothing);
    expect(find.textContaining('signature=secret'), findsNothing);
    expect(controller.selectedContractId, isNull);
    expect(repository.downloadedContractIds, ['7', '7']);
  });

  testWidgets('返回合同先处理草稿，放弃后返回资料不再询问', (tester) async {
    final selected = contractFixture(contractId: 7, contractNo: 'HT-007');
    var backCalled = false;
    final controller = EmployeeContractController(
      repository: buildSingleContractRepository(selected),
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: SizedBox(
            width: 720,
            child: EmployeeContractPane(
              controller: controller,
              userId: '1',
              employeeName: '张三',
              onBack: () => backCalled = true,
            ),
          ),
        ),
      ),
    );
    await controller.load('1');
    controller.startCreate();
    controller.updateContractNo('HT-EDITED');
    await pumpFrames(tester);
    await tester.tap(find.byKey(const Key('employee-contract-cancel-create')));
    await pumpFrames(tester);
    await tester.tap(find.byKey(const Key('employee-contract-leave-cancel')));
    await pumpFrames(tester);
    expect(controller.mode, EmployeeContractPaneMode.create);
    expect(controller.draft.contractNo, 'HT-EDITED');
    await tester.tap(find.byKey(const Key('employee-contract-cancel-create')));
    await pumpFrames(tester);
    await tester.tap(find.byKey(const Key('employee-contract-leave-discard')));
    await pumpFrames(tester);
    expect(controller.mode, EmployeeContractPaneMode.list);
    expect(controller.hasUnsavedDraft, isFalse);
    expect(backCalled, isFalse);
    await tester.tap(find.byKey(const Key('employee-contract-back')));
    await pumpFrames(tester);
    expect(backCalled, isTrue);
    expect(
      find.byKey(const Key('employee-contract-leave-cancel')),
      findsNothing,
    );
  });

  testWidgets('离开确认：继续编辑保留表单与草稿，不返回资料', (WidgetTester tester) async {
    final selected = contractFixture(contractId: 7, contractNo: 'HT-007');
    final repository = buildSingleContractRepository(selected);
    var backCalled = false;
    final controller = EmployeeContractController(repository: repository);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: SizedBox(
            width: 720,
            child: EmployeeContractPane(
              controller: controller,
              userId: '1',
              employeeName: '张三',
              onBack: () => backCalled = true,
            ),
          ),
        ),
      ),
    );
    await controller.load('1');
    await pumpFrames(tester);
    await tester.tap(find.byKey(const Key('employee-contract-create')));
    await pumpFrames(tester);
    await tester.enterText(
      find.byKey(const Key('employee-contract-no')),
      'HT-9',
    );
    await pumpFrames(tester);
    expect(controller.hasUnsavedDraft, isTrue);

    await tester.tap(find.byKey(const Key('employee-contract-back')));
    await pumpFrames(tester);
    expect(
      find.byKey(const Key('employee-contract-leave-cancel')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('employee-contract-leave-cancel')));
    await pumpFrames(tester);

    // 取消：留在表单，草稿原样保留，不通知宿主返回。
    expect(backCalled, isFalse);
    expect(controller.mode, EmployeeContractPaneMode.create);
    expect(controller.draft.contractNo, 'HT-9');
    expect(find.byKey(const Key('employee-contract-no')), findsOneWidget);
  });

  testWidgets('离开确认：放弃并离开清空草稿后返回资料', (WidgetTester tester) async {
    final selected = contractFixture(contractId: 7, contractNo: 'HT-007');
    final repository = buildSingleContractRepository(selected);
    var backCalled = false;
    final controller = EmployeeContractController(repository: repository);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: SizedBox(
            width: 720,
            child: EmployeeContractPane(
              controller: controller,
              userId: '1',
              employeeName: '张三',
              onBack: () => backCalled = true,
            ),
          ),
        ),
      ),
    );
    await controller.load('1');
    await pumpFrames(tester);
    await tester.tap(find.byKey(const Key('employee-contract-create')));
    await pumpFrames(tester);
    await tester.enterText(
      find.byKey(const Key('employee-contract-no')),
      'HT-9',
    );
    await pumpFrames(tester);
    expect(controller.hasUnsavedDraft, isTrue);

    await tester.tap(find.byKey(const Key('employee-contract-back')));
    await pumpFrames(tester);
    await tester.tap(find.byKey(const Key('employee-contract-leave-discard')));
    await pumpFrames(tester);

    // 放弃：草稿清空并通知宿主返回资料。
    expect(backCalled, isTrue);
    expect(controller.mode, EmployeeContractPaneMode.list);
    expect(controller.draft.isBlank, isTrue);
    expect(controller.hasUnsavedDraft, isFalse);
  });

  testWidgets('保存并离开失败时留在草稿，不返回也不刷新提醒', (WidgetTester tester) async {
    final repository = buildSingleContractRepository(
      contractFixture(contractId: 7, contractNo: 'HT-007'),
    );
    var backCalled = 0;
    var createdCalls = 0;
    final controller = EmployeeContractController(repository: repository);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: SizedBox(
            width: 720,
            child: EmployeeContractPane(
              controller: controller,
              userId: '1',
              employeeName: '张三',
              onBack: () => backCalled += 1,
              onCreated: () async => createdCalls += 1,
            ),
          ),
        ),
      ),
    );
    await controller.load('1');
    await pumpFrames(tester);
    controller.startCreate();
    controller.updateContractNo('HT-INCOMPLETE');
    await pumpFrames(tester);

    await tester.tap(find.byKey(const Key('employee-contract-back')));
    await pumpFrames(tester);
    await tester.tap(find.byKey(const Key('employee-contract-leave-save')));
    await pumpFrames(tester);

    expect(repository.createCallCount, 0);
    expect(createdCalls, 0);
    expect(backCalled, 0);
    expect(controller.mode, EmployeeContractPaneMode.create);
    expect(controller.draft.contractNo, 'HT-INCOMPLETE');
    expect(find.byKey(const Key('employee-contract-no')), findsOneWidget);
  });

  testWidgets('保存并离开成功后经 onCreated 刷新提醒并返回资料', (WidgetTester tester) async {
    final receipt = EmployeeContractUploadReceipt(
      receipt: 'receipt-1',
      fileName: 'contract.pdf',
      size: 6,
      expiresAt: DateTime.now().add(const Duration(days: 7)),
    );
    final created = contractFixture(contractId: 9, contractNo: 'HT-NEW');
    final repository = FakeEmployeeContractRepository(
      pages: <int, EmployeeContractPage>{
        0: pageFixture(items: <EmployeeContract>[], page: 0, total: 0),
      },
      contracts: <int, EmployeeContract>{9: created},
      receipts: <String, EmployeeContractUploadReceipt>{
        'contract.pdf': receipt,
      },
    )..createdContract = created;
    var backCalled = 0;
    var createdCalls = 0;
    final controller = EmployeeContractController(repository: repository);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: SizedBox(
            width: 720,
            child: EmployeeContractPane(
              controller: controller,
              userId: '1',
              employeeName: '张三',
              onBack: () => backCalled += 1,
              onCreated: () async => createdCalls += 1,
            ),
          ),
        ),
      ),
    );
    await controller.load('1');
    await pumpFrames(tester);
    controller.startCreate();
    controller.updateContractNo('HT-NEW');
    controller.updateTermType(EmployeeContractTermType.indefinite);
    controller.updateSignedOn(DateTime(2026, 5, 1));
    controller.updateStartsOn(DateTime(2026, 5, 2));
    controller.updateSalary('12000');

    await controller.selectFile(
      fileName: 'contract.pdf',
      bytes: <int>[0x25, 0x50, 0x44, 0x46, 0x2d, 0x31],
    );
    await pumpFrames(tester);
    expect(controller.canSubmit, isTrue);

    await tester.tap(find.byKey(const Key('employee-contract-back')));
    await pumpFrames(tester);
    await tester.tap(find.byKey(const Key('employee-contract-leave-save')));
    await pumpFrames(tester, frames: 40);

    expect(repository.createCallCount, 1);
    expect(createdCalls, 1);
    expect(backCalled, 1);
    expect(controller.mode, EmployeeContractPaneMode.list);
    expect(controller.draft.isBlank, isTrue);
  });

  testWidgets('保存合同附件名称打开同页预览，不跳转或下载', (tester) async {
    final selected = contractFixture(
      contractId: 7,
      attachmentName: 'server-7.pdf',
    );
    final repository = buildSingleContractRepository(selected);
    final controller = await openPane(tester, repository);

    await tester.tap(
      find.byKey(const Key('employee-contract-attachment-preview')),
    );
    await pumpFrames(tester);

    expect(
      find.byKey(const Key('employee-contract-preview-dialog')),
      findsOneWidget,
    );
    expect(find.byType(EmployeeContractPdfView), findsOneWidget);
    expect(repository.downloadCallCount, 1);
    expect(controller.actionMessage, isNull);
    expect(controller.selectedContractId, 7);
  });

  testWidgets('预览失败窗内提示且不泄露存储信息', (tester) async {
    final repository =
        buildSingleContractRepository(contractFixture(contractId: 7))
          ..nextDownloadFailure = AppFailure.server(
            cause: StateError('private-bucket/contracts/7.pdf'),
          );
    final controller = await openPane(tester, repository);
    await tester.tap(
      find.byKey(const Key('employee-contract-attachment-preview')),
    );
    await pumpFrames(tester);
    expect(
      find.byKey(const Key('employee-contract-preview-error')),
      findsOneWidget,
    );
    expect(find.textContaining('private-bucket'), findsNothing);
    expect(controller.selectedContractId, 7);
    expect(controller.isDownloading, isFalse);
    await tester.tap(find.byKey(const Key('employee-contract-preview-close')));
    await pumpFrames(tester);
    expect(
      find.byKey(const Key('employee-contract-preview-dialog')),
      findsNothing,
    );
  });

  testWidgets('切换员工或合同关闭旧预览且不串附件', (tester) async {
    final first = contractFixture(contractId: 7);
    final second = contractFixture(contractId: 8);
    final third = contractFixture(contractId: 9, userId: 2);
    final repository = buildSingleContractRepository(first)
      ..contracts[8] = second
      ..contracts[9] = third
      ..attachments[8] = EmployeeContractAttachment(
        contractId: 8,
        fileName: 'second.pdf',
        bytes: [0x25, 0x50, 0x44, 0x46],
      );
    final controller = EmployeeContractController(repository: repository);
    addTearDown(controller.dispose);
    var userId = '1';
    late StateSetter updateHost;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              updateHost = setState;
              return EmployeeContractPane(
                controller: controller,
                userId: userId,
                employeeName: '员工',
                onBack: () {},
              );
            },
          ),
        ),
      ),
    );
    await pumpFrames(tester);
    final gate = Completer<void>();
    repository.downloadGate = gate;
    await tester.tap(
      find.byKey(const Key('employee-contract-attachment-preview')),
    );
    await pumpFrames(tester);
    await controller.selectContract(8);
    await pumpFrames(tester);
    expect(
      find.byKey(const Key('employee-contract-preview-dialog')),
      findsNothing,
    );
    gate.complete();
    await pumpFrames(tester);
    expect(find.byType(EmployeeContractPdfView), findsNothing);
    repository.downloadGate = null;
    await tester.tap(
      find.byKey(const Key('employee-contract-attachment-preview')),
    );
    await pumpFrames(tester);
    expect(
      find.byKey(const Key('employee-contract-preview-dialog')),
      findsOneWidget,
    );
    repository.pages[0] = pageFixture(
      items: [third],
      page: 0,
      defaultContractId: 9,
    );
    updateHost(() => userId = '2');
    await pumpFrames(tester);
    expect(controller.selectedContractId, 9);
    expect(
      find.byKey(const Key('employee-contract-preview-dialog')),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('预览与下载按钮互不替代', (tester) async {
    final selected = contractFixture(contractId: 7);
    final repository = buildSingleContractRepository(selected);
    final controller = await openPane(tester, repository);

    // 预览只读取字节，不触发浏览器下载，也不改变下载状态。
    await tester.tap(
      find.byKey(const Key('employee-contract-attachment-preview')),
    );
    await pumpFrames(tester);
    expect(controller.isDownloading, isFalse);
    expect(controller.actionMessage, isNull);
    await tester.tap(find.byKey(const Key('employee-contract-preview-close')));
    await pumpFrames(tester);

    // 下载按钮保持独立行为，不打开预览。
    await tester.tap(find.byKey(const Key('employee-contract-download')));
    await pumpFrames(tester);
    expect(controller.actionMessage, isNotNull);
    expect(
      find.byKey(const Key('employee-contract-preview-dialog')),
      findsNothing,
    );
  });

  testWidgets('上传成功后未提交草稿附件可预览且关闭不丢文件', (tester) async {
    final selected = contractFixture(contractId: 7);
    final repository = buildSingleContractRepository(selected)
      ..receipts['contract.pdf'] = EmployeeContractUploadReceipt(
        receipt: 'receipt-draft',
        fileName: 'contract.pdf',
        size: 6,
        expiresAt: DateTime.now().add(const Duration(days: 7)),
      );
    final controller = await openPane(tester, repository);
    controller.startCreate();
    controller.updateSalary('12000');

    await controller.selectFile(
      fileName: 'contract.pdf',
      bytes: <int>[0x25, 0x50, 0x44, 0x46, 0x2d, 0x31],
    );
    await pumpFrames(tester);
    expect(
      controller.attachmentPhase,
      EmployeeContractAttachmentPhase.uploaded,
    );

    final downloadsBefore = repository.downloadCallCount;
    await tester.tap(find.byKey(const Key('employee-contract-draft-preview')));
    await pumpFrames(tester);
    expect(
      find.byKey(const Key('employee-contract-preview-dialog')),
      findsOneWidget,
    );
    expect(find.byType(EmployeeContractPdfView), findsOneWidget);
    expect(repository.downloadCallCount, downloadsBefore);

    await tester.tap(find.byKey(const Key('employee-contract-preview-close')));
    await pumpFrames(tester);
    expect(controller.selectedFile, isNotNull);
    expect(
      controller.attachmentPhase,
      EmployeeContractAttachmentPhase.uploaded,
    );
    expect(controller.canSubmit, isTrue);
  });

  testWidgets('草稿清除替换经closeSignal关闭旧预览', (tester) async {
    final selected = contractFixture(contractId: 7);
    final repository = buildSingleContractRepository(selected)
      ..receipts['contract.pdf'] = EmployeeContractUploadReceipt(
        receipt: 'receipt-draft',
        fileName: 'contract.pdf',
        size: 6,
        expiresAt: DateTime.now().add(const Duration(days: 7)),
      );
    final controller = await openPane(tester, repository);
    controller.startCreate();
    await controller.selectFile(
      fileName: 'contract.pdf',
      bytes: <int>[0x25, 0x50, 0x44, 0x46, 0x2d, 0x31],
    );
    await pumpFrames(tester);
    await tester.tap(find.byKey(const Key('employee-contract-draft-preview')));
    await pumpFrames(tester);
    expect(
      find.byKey(const Key('employee-contract-preview-dialog')),
      findsOneWidget,
    );

    // 清除文件使 isCurrent() 变假，closeSignal 通知关闭预览。
    controller.clearFile();
    await pumpFrames(tester);
    expect(
      find.byKey(const Key('employee-contract-preview-dialog')),
      findsNothing,
    );
  });

  testWidgets('识别或字段普通通知不关闭草稿预览', (tester) async {
    final selected = contractFixture(contractId: 7);
    final firstRecognition = Completer<EmployeeContractRecognition>();
    final repository = buildSingleContractRepository(selected)
      ..receipts['contract.pdf'] = EmployeeContractUploadReceipt(
        receipt: 'receipt-draft',
        fileName: 'contract.pdf',
        size: 6,
        expiresAt: DateTime.now().add(const Duration(days: 7)),
      )
      ..onRecognize = () => firstRecognition.future;
    final controller = await openPane(tester, repository);
    controller.startCreate();
    await controller.selectFile(
      fileName: 'contract.pdf',
      bytes: <int>[0x25, 0x50, 0x44, 0x46, 0x2d, 0x31],
    );
    await pumpFrames(tester);
    await tester.tap(find.byKey(const Key('employee-contract-draft-preview')));
    await pumpFrames(tester);

    final pdfView = tester.widget<EmployeeContractPdfView>(
      find.byType(EmployeeContractPdfView),
    );
    expect(
      controller.recognitionPhase,
      EmployeeContractRecognitionPhase.recognizing,
    );
    firstRecognition.completeError(AppFailure.server());
    await pumpFrames(tester);
    expect(
      controller.recognitionPhase,
      EmployeeContractRecognitionPhase.failed,
    );
    expect(tester.widget(find.byType(EmployeeContractPdfView)), same(pdfView));

    final retryRecognition = Completer<EmployeeContractRecognition>();
    repository.onRecognize = () => retryRecognition.future;
    final retry = controller.retryRecognition();
    await pumpFrames(tester);
    expect(
      controller.recognitionPhase,
      EmployeeContractRecognitionPhase.recognizing,
    );
    expect(tester.widget(find.byType(EmployeeContractPdfView)), same(pdfView));
    retryRecognition.complete(
      const EmployeeContractRecognition(salary: '8100.25'),
    );
    await retry;
    await pumpFrames(tester);
    expect(
      controller.recognitionPhase,
      EmployeeContractRecognitionPhase.succeeded,
    );
    expect(tester.widget(find.byType(EmployeeContractPdfView)), same(pdfView));

    // 普通字段编辑触发 controller 通知，isCurrent() 仍为真，预览保持。
    controller.updateContractNo('HT-EDIT');
    await pumpFrames(tester);
    expect(
      find.byKey(const Key('employee-contract-preview-dialog')),
      findsOneWidget,
    );
  });

  testWidgets('窗格卸载时精确关闭本预览路由', (tester) async {
    final selected = contractFixture(
      contractId: 7,
      attachmentName: 'unload.pdf',
    );
    final repository = buildSingleContractRepository(selected);
    final controller = EmployeeContractController(repository: repository);
    addTearDown(controller.dispose);

    // 用状态开关控制窗格是否挂载，卸载时不销毁整个 Navigator。
    late StateSetter setState;
    bool mounted = true;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: StatefulBuilder(
            builder: (BuildContext context, StateSetter setter) {
              setState = setter;
              return mounted
                  ? SizedBox(
                      width: 720,
                      child: EmployeeContractPane(
                        controller: controller,
                        userId: '1',
                        employeeName: '张三',
                        onBack: () {},
                      ),
                    )
                  : const SizedBox.shrink();
            },
          ),
        ),
      ),
    );
    await controller.load('1');
    await pumpFrames(tester);

    await tester.tap(
      find.byKey(const Key('employee-contract-attachment-preview')),
    );
    await pumpFrames(tester);
    expect(
      find.byKey(const Key('employee-contract-preview-dialog')),
      findsOneWidget,
    );

    // 卸载窗格：dispose 应精确移除本预览路由，不残留弹窗。
    setState(() => mounted = false);
    await pumpFrames(tester);
    expect(
      find.byKey(const Key('employee-contract-preview-dialog')),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });
}

/// 单合同仓库的便捷构造。
FakeEmployeeContractRepository buildSingleContractRepository(
  EmployeeContract selected,
) => FakeEmployeeContractRepository(
  pages: <int, EmployeeContractPage>{
    0: pageFixture(
      items: [selected],
      page: 0,
      total: 1,
      defaultContractId: selected.contractId,
    ),
  },
  contracts: <int, EmployeeContract>{selected.contractId: selected},
  attachments: <int, EmployeeContractAttachment>{
    selected.contractId: EmployeeContractAttachment(
      contractId: selected.contractId,
      fileName: selected.attachmentName,
      bytes: List<int>.generate(4, (int i) => i),
    ),
  },
);
