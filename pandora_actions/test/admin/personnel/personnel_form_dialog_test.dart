import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/personnel/contract_file_picker.dart';
import 'package:pandora_actions/admin/features/personnel/employee_contract_controller.dart';
import 'package:pandora_actions/admin/features/personnel/employee_contract_models.dart';
import 'package:pandora_actions/admin/features/personnel/personnel_form_controller.dart';
import 'package:pandora_actions/admin/features/personnel/personnel_models.dart';
import 'package:pandora_actions/admin/features/personnel/widgets/personnel_form_dialog.dart';
import 'package:pandora_actions/admin/features/personnel/widgets/employee_contract_attachment_preview_stub.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import 'support/fake_employee_contract_repository.dart';
import 'support/fake_personnel_repository.dart';

void main() {
  /// 有限帧推进：转场、列表读取与微任务在有限帧内完成。
  ///
  /// 不使用 `pumpAndSettle`：只要树里存在持续动画（按钮「提交中」、光标、自动滚动），
  /// 它会一直等到超时，既不能证明行为也不能作为失败依据。
  Future<void> pumpFrames(WidgetTester tester, {int frames = 24}) async {
    for (int i = 0; i < frames; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  const List<int> validPdfBytes = <int>[
    0x25,
    0x50,
    0x44,
    0x46,
    0x2d,
    0x31,
    0x2e,
    0x37,
  ];

  FakeEmployeeContractRepository defaultContractRepository() =>
      FakeEmployeeContractRepository(
        receipts: <String, EmployeeContractUploadReceipt>{
          'contract.pdf': EmployeeContractUploadReceipt(
            receipt: 'receipt-1',
            fileName: 'contract.pdf',
            size: validPdfBytes.length,
            expiresAt: DateTime.now().add(const Duration(hours: 1)),
          ),
          'second.pdf': EmployeeContractUploadReceipt(
            receipt: 'receipt-2',
            fileName: 'second.pdf',
            size: validPdfBytes.length,
            expiresAt: DateTime.now().add(const Duration(hours: 1)),
          ),
        },
      );

  Future<PersonnelFormController> openForm(
    WidgetTester tester,
    FakePersonnelRepository repository, {
    Personnel? editing,
    PersonnelAccess? access,
    FakeEmployeeContractRepository? contractRepository,
    Future<EmployeeContractFilePick?> Function()? onPickPdf,
  }) async {
    final PersonnelFormController controller = PersonnelFormController(
      repository: repository,
      access: access ?? PersonnelAccess.forOperator(adminViewer),
      contractRepository: contractRepository ?? defaultContractRepository(),
      editing: editing,
    );
    addTearDown(controller.dispose);
    final picker =
        onPickPdf ??
        () async => const EmployeeContractFilePick(
          fileName: 'contract.pdf',
          bytes: validPdfBytes,
        );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: Center(
            child: PaperButton(
              label: '打开表单',
              // 浮层在打开期间一直存在：不把它的 Future 交给按钮（否则按钮永久「提交中」）。
              onPressed: () => unawaited(
                showPersonnelFormDialog(
                  tester.element(find.text('打开表单')),
                  controller: controller,
                  onPickPdf: picker,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('打开表单'));
    await pumpFrames(tester);
    return controller;
  }

  Future<void> prepareContractForUi(
    WidgetTester tester,
    PersonnelFormController controller,
  ) async {
    await tester.tap(
      find.byKey(const Key('personnel-form-contract-select-file')),
    );
    await pumpFrames(tester);
    controller.updateContractStartsOn(DateTime(2026, 1, 1));
    controller.updateContractEndsOn(DateTime(2026, 12, 31));
    controller.updateContractSalary('8000');
    await pumpFrames(tester);
  }

  testWidgets('新建表单：只对必要的结构检查给出错误文字且不调用数据层', (WidgetTester tester) async {
    final FakePersonnelRepository repository = FakePersonnelRepository();
    await openForm(tester, repository);

    expect(find.text('新建人员'), findsWidgets);
    expect(find.text('密码由系统生成。'), findsOneWidget);
    expect(find.text('必填，创建后不可改'), findsOneWidget);
    expect(find.text('必填，汉字或间隔号·，最多 32 字'), findsOneWidget);
    expect(find.text('必填，18 位，末位可为 X'), findsOneWidget);
    expect(find.text('由身份证号自动生成'), findsOneWidget);
    expect(find.text('可选，如 name@example.com'), findsOneWidget);
    expect(find.text('可选，11 位中国大陆手机号'), findsOneWidget);
    expect(find.text('必填，正数，最多 2 位小数'), findsOneWidget);
    // 年龄是生日的派生值；生日只从身份证推导，没有独立日期输入。
    expect(find.byKey(const Key('personnel-form-age')), findsNothing);
    expect(find.byKey(const Key('personnel-form-birthday')), findsNothing);
    expect(
      find.byKey(const Key('personnel-form-birthday-derived')),
      findsOneWidget,
    );

    // 空表单：姓名、身份证号必填，职位必选；邮箱/电话可留空。
    await tester.tap(find.text('创建人员'));
    await pumpFrames(tester);

    expect(find.text('请填写姓名。'), findsOneWidget);
    expect(find.text('请填写身份证号。'), findsOneWidget);
    expect(find.text('请选择职位。'), findsNothing);
    expect(find.byType(PaperDropdownField<PositionName>), findsNothing);
    expect(find.textContaining('请填写电话号码'), findsNothing);
    expect(repository.createCallCount, 0);

    // 18 位但校验位错误时给出可读字段错误。
    await tester.enterText(
      find.byKey(const Key('personnel-form-idcard')),
      '110101199001011234',
    );
    await tester.tap(find.text('创建人员'));
    await pumpFrames(tester);

    expect(find.text('身份证号校验位不正确。'), findsOneWidget);
    expect(repository.createCallCount, 0);
  });

  testWidgets('职位字段周边不新增授权差异解释文案', (WidgetTester tester) async {
    final FakePersonnelRepository repository = FakePersonnelRepository();

    Future<void> expectNoAuthorizationCopy() async {
      final position = tester.widget<InputDecorator>(
        find.byKey(const Key('personnel-form-position')),
      );
      expect(position.decoration.labelText, '职位');
      expect(find.byType(PaperDropdownField<PositionName>), findsNothing);
      expect(find.text('角色由组织任命决定'), findsOneWidget);

      final Iterable<String> visibleTexts = tester
          .widgetList<Text>(find.byType(Text))
          .map((Text text) => text.data ?? '')
          .where((String text) => text.isNotEmpty);
      for (final String forbidden in <String>[
        '仅管理员',
        '管理员可',
        '权限',
        '授权',
        '职位变更',
      ]) {
        expect(
          visibleTexts.where((String text) => text.contains(forbidden)),
          isEmpty,
          reason: '职位字段周边不得出现授权差异解释文案「$forbidden」',
        );
      }
    }

    await openForm(tester, repository);
    await expectNoAuthorizationCopy();
    await tester.tap(find.text('取消'));
    await pumpFrames(tester);
    expect(find.byKey(const Key('personnel-form-position')), findsNothing);

    await openForm(
      tester,
      repository,
      editing: testPersonnel(id: 'u-1', name: '张三'),
    );
    expect(find.text('编辑人员资料'), findsOneWidget);
    await expectNoAuthorizationCopy();
  });

  testWidgets('姓名/电话/身份证号/邮箱边界错误就近显示且不提交', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1400, 2200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final FakePersonnelRepository repository = FakePersonnelRepository();
    final PersonnelFormController controller = await openForm(
      tester,
      repository,
    );

    await tester.enterText(
      find.byKey(const Key('personnel-form-username')),
      'li-si',
    );
    await tester.enterText(
      find.byKey(const Key('personnel-form-name')),
      List<String>.filled(33, '张').join(),
    );
    await tester.enterText(
      find.byKey(const Key('personnel-form-idcard')),
      '11010119900101123',
    );
    await tester.enterText(
      find.byKey(const Key('personnel-form-email')),
      'lisi@',
    );
    await tester.enterText(
      find.byKey(const Key('personnel-form-phone')),
      List<String>.filled(33, '1').join(),
    );
    await tester.tap(find.text('创建人员'));
    await pumpFrames(tester);

    expect(
      find.descendant(
        of: find.byKey(const Key('personnel-form-name')),
        matching: find.text('姓名最多 32 个字符。'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('personnel-form-phone')),
        matching: find.text('请填写 11 位中国大陆手机号。'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('personnel-form-idcard')),
        matching: find.text('身份证号需为 18 位，前 17 位为数字，末位为数字或 X。'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('personnel-form-email')),
        matching: find.text('邮箱格式不正确，请填写如 name@example.com 的地址。'),
      ),
      findsOneWidget,
    );
    expect(controller.values.name.runes.length, 33);
    expect(controller.values.phone.runes.length, 11);
    expect(repository.createCallCount, 0);
  });

  testWidgets('姓名数字/emoji、证件日期或校验位、邮箱与电话控制字符就近显示且不提交', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 2200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repository = FakePersonnelRepository();
    final controller = await openForm(tester, repository);
    controller.updateUsername('li-si');
    controller.updateName('李四3');
    controller.updateIdCard('110101199002301237');
    controller.updateEmail('abc@def');
    controller.updatePhone('010\u00001234');
    await pumpFrames(tester);
    await tester.tap(find.text('创建人员'));
    await pumpFrames(tester);

    for (final (key, message) in [
      ('personnel-form-name', '姓名只能包含汉字和·，不能包含字母、数字、空格、表情或控制字符。'),
      ('personnel-form-idcard', '身份证号中的出生日期无效。'),
      ('personnel-form-email', '邮箱格式不正确，请填写如 name@example.com 的地址。'),
      ('personnel-form-phone', '请填写 11 位中国大陆手机号。'),
    ]) {
      expect(
        find.descendant(of: find.byKey(Key(key)), matching: find.text(message)),
        findsOneWidget,
      );
    }
    expect(repository.createCallCount, 0);
  });

  testWidgets('合法身份证号实时推导生日，编辑表单没有独立日期控件', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1400, 2200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repository = FakePersonnelRepository();
    await openForm(tester, repository);

    await tester.enterText(
      find.byKey(const Key('personnel-form-idcard')),
      '110101199001011237',
    );
    await pumpFrames(tester);

    expect(find.byKey(const Key('personnel-form-birthday')), findsNothing);
    expect(find.text('1990.01.01'), findsOneWidget);
    expect(find.text('由身份证号自动生成'), findsOneWidget);
  });

  testWidgets('编辑表单无首份合同区段', (tester) async {
    await openForm(
      tester,
      FakePersonnelRepository(),
      editing: testPersonnel(id: 'u-1', name: '张三'),
    );
    expect(find.textContaining('正在变更 张三'), findsOneWidget);
    expect(find.textContaining('首份合同'), findsNothing);
    expect(find.textContaining('劳动合同'), findsNothing);
    expect(find.textContaining('上传 PDF'), findsNothing);
  });

  testWidgets('编辑表单：预填原值、无密码与独立生日控件', (WidgetTester tester) async {
    final FakePersonnelRepository repository = FakePersonnelRepository();
    final Personnel person = testPersonnel(
      id: 'u-1',
      name: '张三',
      idCard: '110101199001011237',
      birthday: DateTime(1980, 5, 6),
      position: PositionName.departmentHead,
      phone: '+86 010-0001',
      mbti: MbtiType.entj,
    );
    await openForm(tester, repository, editing: person);

    expect(find.textContaining('正在变更 张三'), findsOneWidget);
    // 字段原值已预填（EditableText 直接承载文本）。
    expect(find.text('张三'), findsOneWidget);
    expect(find.text('+86 010-0001'), findsOneWidget);
    expect(find.text('1990.01.01'), findsOneWidget);
    expect(find.text('1980.05.06'), findsNothing);
    expect(find.text('110101199001011237'), findsOneWidget);
    expect(find.text('zhangsan@example.com'), findsOneWidget);
    expect(find.text('密码由系统生成。'), findsOneWidget);
    expect(find.text('已登记，不可清空，18 位，末位可为 X'), findsOneWidget);
    expect(find.text('由身份证号自动生成'), findsOneWidget);
    expect(find.text('留空保存后清除'), findsOneWidget);
    expect(find.text('可选，留空保存后清除，11 位中国大陆手机号'), findsOneWidget);
    expect(find.byType(PaperOptionalDateField), findsNothing);
    await tester.enterText(find.byKey(const Key('personnel-form-idcard')), '');
    await pumpFrames(tester);
    expect(find.text('已登记，不可清空，18 位，末位可为 X'), findsOneWidget);
    expect(find.text('可留空，填写时须为 18 位，末位可为 X'), findsNothing);

    final Iterable<TextField> fields = tester.widgetList<TextField>(
      find.byType(TextField),
    );
    expect(fields.where((TextField field) => field.obscureText), isEmpty);
  });

  testWidgets('编辑空身份证可留空并显示自动生成生日说明', (tester) async {
    await openForm(
      tester,
      FakePersonnelRepository(),
      editing: testPersonnel(id: 'u-1', name: '张三', idCard: ''),
    );
    expect(find.text('可留空，填写时须为 18 位，末位可为 X'), findsOneWidget);
    expect(find.text('由身份证号自动生成'), findsOneWidget);
    expect(find.text('留空保存后清除'), findsOneWidget);
    expect(find.text('可选，留空保存后清除，11 位中国大陆手机号'), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('personnel-form-idcard')),
      '110101199001011237',
    );
    await pumpFrames(tester);
    expect(find.text('可留空，填写时须为 18 位，末位可为 X'), findsOneWidget);
    expect(find.text('已登记，不可清空，18 位，末位可为 X'), findsNothing);
  });

  testWidgets('取消不提交、不产生结果', (WidgetTester tester) async {
    final FakePersonnelRepository repository = FakePersonnelRepository();
    await openForm(tester, repository);

    await tester.tap(find.text('取消'));
    await pumpFrames(tester);

    expect(find.byKey(const Key('personnel-form-name')), findsNothing);
    expect(repository.createCallCount, 0);
  });

  testWidgets('服务端字段错误回填到对应字段位置', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1400, 2200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final FakePersonnelRepository repository = FakePersonnelRepository()
      ..createFailure = const PersonnelFailure(
        PersonnelFailureKind.validationFailed,
        fieldErrors: <PersonnelField, String>{PersonnelField.phone: '该号码已被占用。'},
      );
    final PersonnelFormController controller = await openForm(
      tester,
      repository,
    );

    await tester.enterText(
      find.byKey(const Key('personnel-form-username')),
      'li-si',
    );
    await tester.enterText(find.byKey(const Key('personnel-form-name')), '李四');
    await tester.enterText(
      find.byKey(const Key('personnel-form-idcard')),
      '110101199001011237',
    );
    await tester.enterText(
      find.byKey(const Key('personnel-form-email')),
      'lisi@example.com',
    );
    await tester.enterText(
      find.byKey(const Key('personnel-form-phone')),
      '13800138000',
    );
    await tester.tap(find.byKey(const Key('personnel-form-position')));
    await pumpFrames(tester);
    await tester.tap(find.text('员工').last);
    await pumpFrames(tester);

    await prepareContractForUi(tester, controller);
    await tester.tap(find.text('创建人员'));
    await pumpFrames(tester);

    expect(find.text('该号码已被占用。'), findsOneWidget);
    expect(find.textContaining('请检查表单中标出的内容'), findsOneWidget);
    expect(find.byKey(const Key('personnel-form-name')), findsOneWidget);
    // 服务端拒绝只回填字段错误，草稿保持不变，错误显示在电话字段内。
    expect(controller.values.name, '李四');
    expect(controller.values.email, 'lisi@example.com');
    expect(controller.values.phone, '13800138000');
    expect(
      find.descendant(
        of: find.byKey(const Key('personnel-form-phone')),
        matching: find.text('该号码已被占用。'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('新增表单显示首份合同区段并同步识别预填', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1400, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repository = FakePersonnelRepository();
    final contractRepository = defaultContractRepository()
      ..recognition = EmployeeContractRecognition(
        name: '王五',
        idCard: '11010519491231002X',
        phone: '13900139000',
        startsOn: DateTime(2026, 2, 1),
        endsOn: DateTime(2027, 1, 31),
        salary: '9000.5',
      );
    final controller = await openForm(
      tester,
      repository,
      contractRepository: contractRepository,
    );

    expect(find.text('首份劳动合同'), findsOneWidget);
    expect(find.text('必填，正数，最多 2 位小数'), findsOneWidget);
    expect(
      find.byKey(const Key('personnel-form-contract-attachment-state')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('personnel-form-contract-no')), findsOneWidget);
    expect(
      find.byKey(const Key('personnel-form-contract-starts-on')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('personnel-form-contract-salary')),
      findsOneWidget,
    );

    await tester.tap(
      find.byKey(const Key('personnel-form-contract-select-file')),
    );
    await pumpFrames(tester);

    expect(controller.values.name, '王五');
    expect(controller.values.idCard, '11010519491231002X');
    expect(controller.values.phone, '13900139000');
    expect(controller.contractDraft.startsOn, DateTime(2026, 2, 1));
    expect(controller.contractDraft.endsOn, DateTime(2027, 1, 31));
    expect(controller.contractDraft.salary, '9000.50');
    expect(find.text('已识别并预填，请核对后提交。'), findsOneWidget);
    final nameField = tester.widget<PaperTextField>(
      find.byKey(const Key('personnel-form-name')),
    );
    expect(nameField.controller?.text, '王五');
    final salaryField = tester.widget<PaperTextField>(
      find.byKey(const Key('personnel-form-contract-salary')),
    );
    expect(salaryField.controller?.text, '9000.50');
  });

  testWidgets('选择/替换 PDF 上传失败与识别失败状态可见', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1400, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repository = FakePersonnelRepository();
    final contractRepository = defaultContractRepository()
      ..recognition = EmployeeContractRecognition(
        name: '王五',
        startsOn: DateTime(2026, 2, 1),
      );
    final controller = await openForm(
      tester,
      repository,
      contractRepository: contractRepository,
    );

    contractRepository.nextUploadFailure = AppFailure.server(message: '上传失败');
    await tester.tap(
      find.byKey(const Key('personnel-form-contract-select-file')),
    );
    await pumpFrames(tester);
    expect(controller.attachmentPhase, EmployeeContractAttachmentPhase.failed);
    expect(controller.attachmentError, '上传失败');
    expect(
      find.byKey(const Key('personnel-form-contract-retry-upload')),
      findsOneWidget,
    );

    contractRepository.nextUploadFailure = null;
    contractRepository.nextRecognitionFailure = AppFailure.server(
      message: '识别超时',
    );
    await tester.tap(
      find.byKey(const Key('personnel-form-contract-retry-upload')),
    );
    await pumpFrames(tester);
    expect(
      controller.attachmentPhase,
      EmployeeContractAttachmentPhase.uploaded,
    );
    expect(controller.recognitionPhase, ContractRecognitionPhase.failed);
    expect(controller.recognitionError, '识别超时');
    expect(
      find.byKey(const Key('personnel-form-contract-retry-recognition')),
      findsOneWidget,
    );
    expect(find.text('识别超时'), findsOneWidget);
  });

  testWidgets('字段错误就近显示且保留输入', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1400, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repository = FakePersonnelRepository();
    final controller = await openForm(tester, repository);
    await tester.enterText(
      find.byKey(const Key('personnel-form-username')),
      'li-si',
    );
    await tester.enterText(find.byKey(const Key('personnel-form-name')), '李四');
    await tester.enterText(
      find.byKey(const Key('personnel-form-idcard')),
      '110101199001011237',
    );
    await prepareContractForUi(tester, controller);
    controller.updateContractSalary('0');

    await tester.tap(find.text('创建人员'));
    await pumpFrames(tester);

    expect(
      controller.contractFieldError(EmployeeContractField.salary),
      isNotNull,
    );
    expect(find.textContaining('月薪必须大于 0'), findsOneWidget);
    expect(controller.values.name, '李四');
    expect(controller.selectedContractFile, isNotNull);
    expect(controller.contractReceipt?.receipt, 'receipt-1');
    expect(repository.createCallCount, 0);
  });

  testWidgets('上传成功首份合同附件名可打开共享预览且不发附件请求', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1400, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repository = FakePersonnelRepository();
    final contractRepository = defaultContractRepository();
    final controller = await openForm(
      tester,
      repository,
      contractRepository: contractRepository,
    );
    await prepareContractForUi(tester, controller);

    final preview = find.byKey(const Key('personnel-form-contract-preview'));
    expect(preview, findsOneWidget);
    expect(
      find.descendant(of: preview, matching: find.text('contract.pdf')),
      findsOneWidget,
    );

    await tester.tap(preview);
    await pumpFrames(tester);
    expect(find.byType(Dialog), findsAtLeastNWidgets(2));
    Navigator.of(tester.element(find.byType(Dialog).last)).pop();
    await pumpFrames(tester);

    expect(controller.selectedContractFile?.fileName, 'contract.pdf');
    expect(controller.contractReceipt?.receipt, 'receipt-1');
    expect(contractRepository.downloadCallCount, 0);

    controller.clearContractFile();
    await pumpFrames(tester);
    expect(
      find.byKey(const Key('personnel-form-contract-preview')),
      findsNothing,
    );
    expect(controller.selectedContractFile, isNull);
    expect(controller.contractReceipt, isNull);
  });

  testWidgets('首份合同清除替换切换经closeSignal关闭旧预览', (tester) async {
    tester.view.physicalSize = const Size(1400, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = await openForm(tester, FakePersonnelRepository());
    await prepareContractForUi(tester, controller);
    final formContext = tester.element(
      find.byKey(const Key('personnel-form-username')),
    );
    final formRoute = ModalRoute.of(formContext)!;
    final navigator = Navigator.of(formContext);
    final preview = find.byKey(const Key('personnel-form-contract-preview'));
    final previewDialog = find.byKey(
      const Key('employee-contract-preview-dialog'),
    );
    await tester.tap(preview);
    await pumpFrames(tester);
    expect(previewDialog, findsOneWidget);
    controller.clearContractFile();
    await pumpFrames(tester);
    expect(previewDialog, findsNothing);
    await controller.selectContractFile(
      fileName: 'second.pdf',
      bytes: validPdfBytes,
    );
    await pumpFrames(tester);
    await tester.tap(preview);
    await pumpFrames(tester);
    expect(previewDialog, findsOneWidget);
    expect(find.text('second.pdf'), findsWidgets);

    unawaited(
      showDialog<void>(
        context: formContext,
        builder: (_) => const AlertDialog(content: Text('上层弹窗')),
      ),
    );
    await pumpFrames(tester);
    navigator.removeRoute(formRoute);
    await pumpFrames(tester);
    expect(previewDialog, findsNothing);
    expect(find.text('上层弹窗'), findsOneWidget);
    expect(controller.selectedContractFile?.fileName, 'second.pdf');
    expect(tester.takeException(), isNull);
  });

  testWidgets('识别状态和字段普通变动不关闭首合同预览', (tester) async {
    tester.view.physicalSize = const Size(1400, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final gate = Completer<void>();
    final contracts = defaultContractRepository()..recognitionGate = gate;
    final controller = await openForm(
      tester,
      FakePersonnelRepository(),
      contractRepository: contracts,
    );
    final upload = controller.selectContractFile(
      fileName: 'contract.pdf',
      bytes: validPdfBytes,
    );
    await pumpFrames(tester);
    await tester.tap(find.byKey(const Key('personnel-form-contract-preview')));
    await pumpFrames(tester);
    final pdfView = tester.widget<EmployeeContractPdfView>(
      find.byType(EmployeeContractPdfView),
    );
    expect(controller.recognitionPhase, ContractRecognitionPhase.recognizing);
    contracts.nextRecognitionFailure = AppFailure.server();
    gate.complete();
    await upload;
    await pumpFrames(tester);
    expect(controller.recognitionPhase, ContractRecognitionPhase.failed);
    expect(tester.widget(find.byType(EmployeeContractPdfView)), same(pdfView));
    contracts.recognitionGate = null;
    contracts.nextRecognitionFailure = null;
    contracts.recognition = const EmployeeContractRecognition(
      salary: '8100.25',
    );
    await controller.retryRecognition();
    await pumpFrames(tester);
    expect(controller.recognitionPhase, ContractRecognitionPhase.succeeded);
    controller.updateContractSalary('9000.00');
    await pumpFrames(tester);
    expect(tester.widget(find.byType(EmployeeContractPdfView)), same(pdfView));
    await tester.tap(find.byKey(const Key('employee-contract-preview-close')));
    await pumpFrames(tester);
    expect(controller.contractReceipt?.receipt, 'receipt-1');
    expect(controller.contractDraft.salary, '9000.00');
    expect(controller.selectedContractFile, isNotNull);
    expect(contracts.downloadCallCount, 0);
  });
}
