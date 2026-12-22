import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/admin/features/personnel/employee_contract_controller.dart';
import 'package:pandora_actions/admin/features/personnel/employee_contract_models.dart';
import 'package:pandora_actions/admin/features/personnel/personnel_form_controller.dart';
import 'package:pandora_actions/admin/features/personnel/personnel_models.dart';

import 'support/fake_employee_contract_repository.dart';
import 'support/fake_personnel_repository.dart';

void main() {
  test('只读生日与只读角色', () async {
    final repository = FakePersonnelRepository();
    final form = PersonnelFormController(
      repository: repository,
      access: PersonnelAccess.forOperator(adminViewer),
    );
    addTearDown(form.dispose);
    expect(form.values.position, PositionName.staff);

    expect(form.values.position, PositionName.staff);
  });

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
        },
      );

  PersonnelFormController buildCreate(
    FakePersonnelRepository repository, {
    PersonnelAccess? access,
    FakeEmployeeContractRepository? contractRepository,
  }) {
    final form = PersonnelFormController(
      repository: repository,
      access: access ?? PersonnelAccess.forOperator(adminViewer),
      contractRepository: contractRepository ?? defaultContractRepository(),
    );
    form.updateUsername('li-si');
    return form;
  }

  Future<void> prepareContract(
    PersonnelFormController form, {
    String fileName = 'contract.pdf',
    bool fillFields = true,
  }) async {
    await form.selectContractFile(fileName: fileName, bytes: validPdfBytes);
    expect(form.attachmentPhase, EmployeeContractAttachmentPhase.uploaded);
    expect(form.recognitionPhase, ContractRecognitionPhase.succeeded);
    if (!fillFields) return;
    if (form.contractDraft.startsOn == null) {
      form.updateContractStartsOn(DateTime(2026, 1, 1));
    }
    if (form.contractDraft.termType == EmployeeContractTermType.fixed &&
        form.contractDraft.endsOn == null) {
      form.updateContractEndsOn(DateTime(2026, 12, 31));
    }
    if (form.contractDraft.salary.trim().isEmpty) {
      form.updateContractSalary('8000');
    }
  }

  Future<void> fillValid(
    PersonnelFormController form, {
    bool withContract = true,
  }) async {
    form.updateName('李四');
    form.updateIdCard('110101199001011237');
    form.updateEmail('lisi@example.com');

    form.updatePhone('13800138000');
    form.updateMbti(MbtiType.intj);
    if (withContract) {
      await prepareContract(form);
    }
  }

  group('新增人员', () {
    test('合法输入提交后返回记录与一次性初始密码', () async {
      final FakePersonnelRepository repository = FakePersonnelRepository()
        ..generatedPassword = 'Init#9999';
      final PersonnelFormController form = buildCreate(repository);
      addTearDown(form.dispose);
      await fillValid(form);

      final PersonnelFormResult? result = await form.submit();

      expect(result, isNotNull);
      expect(result!.personnel.name, '李四');
      expect(result.credential, isNotNull);
      expect(result.credential!.password, 'Init#9999');
      expect(result.isCreation, isTrue);
      expect(form.isSubmitting, isFalse);

      final PersonnelDraft draft = repository.lastCreateDraft!;
      expect(draft.name, '李四');
      expect(draft.idCard, '110101199001011237');
      expect(draft.email, 'lisi@example.com');

      expect(draft.phone, '13800138000', reason: '号码按文本提交');
      expect(draft.mbti, MbtiType.intj);
      expect(form.derivedBirthday, DateTime(1990, 1, 1));
    });

    test('结构检查失败时不调用 repository，也不产生成功结果', () async {
      final FakePersonnelRepository repository = FakePersonnelRepository();
      final PersonnelFormController form = buildCreate(repository);
      addTearDown(form.dispose);

      final PersonnelFormResult? result = await form.submit();

      expect(result, isNull);
      expect(repository.createCallCount, 0);
      expect(form.fieldError(PersonnelField.name), isNotNull);
      expect(form.fieldError(PersonnelField.position), isNull);
      expect(
        form.fieldError(PersonnelField.idCard),
        isNotNull,
        reason: '身份证号必填',
      );
      expect(
        form.fieldError(PersonnelField.email),
        isNull,
        reason: '邮箱留空属于允许输入',
      );
      expect(
        form.fieldError(PersonnelField.phone),
        isNull,
        reason: '电话留空属于允许输入',
      );
    });

    test('身份证号必填；邮箱与电话仍可留空提交', () async {
      final FakePersonnelRepository repository = FakePersonnelRepository();
      final PersonnelFormController form = buildCreate(repository);
      addTearDown(form.dispose);
      form.updateName('李四');

      expect(await form.submit(), isNull);
      expect(form.fieldError(PersonnelField.idCard), isNotNull);
      expect(repository.createCallCount, 0);
    });

    test('身份证号填写后，邮箱与电话可留空提交', () async {
      final FakePersonnelRepository repository = FakePersonnelRepository();
      final PersonnelFormController form = buildCreate(repository);
      addTearDown(form.dispose);
      form.updateName('李四');
      form.updateIdCard('110101199001011237');
      await prepareContract(form);

      final PersonnelFormResult? result = await form.submit();

      expect(result, isNotNull);
      expect(result!.personnel.idCard, '110101199001011237');
      expect(result.personnel.email, isEmpty);
      expect(result.personnel.birthday, isNull);
      final PersonnelDraft draft = repository.lastCreateDraft!;
      expect(draft.idCard, '110101199001011237');
      expect(draft.email, isEmpty);
      expect(draft.phone, isEmpty);
      expect(draft.mbti, isNull);
    });

    test('身份证号形状、日期或校验位非法时本地拦截', () async {
      final FakePersonnelRepository repository = FakePersonnelRepository();
      final PersonnelFormController form = buildCreate(repository);
      addTearDown(form.dispose);
      await fillValid(form);
      form.updateIdCard('11010119900101123');

      expect(await form.submit(), isNull);
      expect(form.fieldError(PersonnelField.idCard), isNotNull);
      expect(repository.createCallCount, 0);
    });

    test('姓名/电话/身份证号/邮箱超界或非法时本地拦截，不调用 repository', () async {
      final FakePersonnelRepository repository = FakePersonnelRepository();
      final PersonnelFormController form = buildCreate(repository);
      addTearDown(form.dispose);
      await fillValid(form);
      form.updateName(List<String>.filled(33, '张').join());
      form.updatePhone(List<String>.filled(33, '1').join());
      form.updateIdCard('110101199001011234');
      form.updateEmail('lisi@');

      expect(await form.submit(), isNull);
      expect(form.fieldError(PersonnelField.name), isNotNull);
      expect(form.fieldError(PersonnelField.phone), isNotNull);
      expect(form.fieldError(PersonnelField.idCard), isNotNull);
      expect(form.fieldError(PersonnelField.email), isNotNull);
      expect(repository.createCallCount, 0);
    });

    test('边界值 32/11/18 在 trim 后提交', () async {
      final FakePersonnelRepository repository = FakePersonnelRepository();
      final PersonnelFormController form = buildCreate(repository);
      addTearDown(form.dispose);
      final String name32 = List<String>.filled(32, '张').join();
      const String phone11 = '13800138000';
      form.updateName('  $name32  ');
      form.updateIdCard(' 110101199001011237 ');

      form.updatePhone('  $phone11  ');
      await prepareContract(form);

      final PersonnelFormResult? result = await form.submit();

      expect(result, isNotNull);
      expect(repository.lastCreateDraft!.name, name32);
      expect(repository.lastCreateDraft!.name.runes.length, 32);
      expect(repository.lastCreateDraft!.phone, phone11);
      expect(repository.lastCreateDraft!.phone.runes.length, 11);
      expect(repository.lastCreateDraft!.idCard, '110101199001011237');
      expect(repository.lastCreateDraft!.idCard.length, 18);
    });

    test('身份证号末位小写 x 归一为大写 X 后提交', () async {
      final FakePersonnelRepository repository = FakePersonnelRepository();
      final PersonnelFormController form = buildCreate(repository);
      addTearDown(form.dispose);
      await fillValid(form);
      form.updateIdCard('11010519491231002x');

      final PersonnelFormResult? result = await form.submit();

      expect(result, isNotNull);
      expect(repository.lastCreateDraft!.idCard, '11010519491231002X');
      expect(form.derivedBirthday, DateTime(1949, 12, 31));
    });

    test('MBTI 可留空（未填写不是错误）', () async {
      final FakePersonnelRepository repository = FakePersonnelRepository();
      final PersonnelFormController form = buildCreate(repository);
      addTearDown(form.dispose);
      await fillValid(form);
      form.updateMbti(null);

      final PersonnelFormResult? result = await form.submit();

      expect(result, isNotNull);
      expect(repository.lastCreateDraft!.mbti, isNull);
    });
  });

  group('变更资料', () {
    test('编辑资料不要求合同', () async {
      final person = testPersonnel(id: 'u-9', name: '张三', phone: '13800138000');
      final repository = FakePersonnelRepository(records: [person]);
      final form = PersonnelFormController(
        repository: repository,
        access: PersonnelAccess.forOperator(adminViewer),
        editing: person,
      );
      addTearDown(form.dispose);
      form.updateName('张四');
      expect(await form.submit(), isNotNull);
      expect(repository.lastUpdateDraft?.name, '张四');
      expect(repository.lastUpdateDraft?.firstContract, isNull);
      expect(repository.createCallCount, 0);
    });

    test('更新本人身份证不冲突', () async {
      final Personnel person = testPersonnel(
        id: 'u-7',
        name: '王五',
        idCard: '110101199001011237',
        email: 'wangwu@example.com',
        birthday: DateTime(1990, 1, 1),
        position: PositionName.departmentHead,
        phone: '+86 010-0007',
        mbti: MbtiType.estj,
      );
      final FakePersonnelRepository repository = FakePersonnelRepository(
        records: <Personnel>[person],
      );
      final PersonnelFormController form = PersonnelFormController(
        repository: repository,
        access: PersonnelAccess.forOperator(adminViewer),
        editing: person,
      );
      addTearDown(form.dispose);

      expect(form.mode, PersonnelFormMode.edit);
      expect(form.values.name, '王五');
      expect(form.values.idCard, '110101199001011237');
      expect(form.values.email, 'wangwu@example.com');
      expect(form.derivedBirthday, DateTime(1990, 1, 1));
      expect(form.values.position, PositionName.departmentHead);
      expect(form.values.phone, '+86 010-0007');
      expect(form.values.mbti, MbtiType.estj);

      form.updatePhone('13900139000');
      final PersonnelFormResult? result = await form.submit();

      expect(result, isNotNull);
      expect(result!.credential, isNull, reason: '资料编辑不交付、也不改写密码');
      expect(repository.updateCallCount, 1);
      expect(repository.createCallCount, 0);
      expect(repository.lastUpdateUserId, 'u-7');
      expect(repository.lastUpdateDraft!.phone, '13900139000');
    });

    test('历史姓名不符合新规则：未改姓名时可只改手机号', () async {
      final Personnel person = testPersonnel(
        id: 'u-legacy',
        name: 'Anne-Marie',
        idCard: '110101199001011237',
        position: PositionName.staff,
        phone: '13800138000',
      );
      final FakePersonnelRepository repository = FakePersonnelRepository(
        records: <Personnel>[person],
      );
      final PersonnelFormController form = PersonnelFormController(
        repository: repository,
        access: PersonnelAccess.forOperator(adminViewer),
        editing: person,
      );
      addTearDown(form.dispose);

      form.updatePhone('13900139000');
      expect(form.validate(), isTrue, reason: '姓名未改写时不得按新规则拦截');
      expect(form.fieldError(PersonnelField.name), isNull);

      final PersonnelFormResult? result = await form.submit();

      expect(result, isNotNull);
      expect(
        repository.lastUpdateDraft!.name,
        isEmpty,
        reason: '未改写的姓名不进入更新请求',
      );
      expect(repository.lastUpdateDraft!.phone, '13900139000');
    });

    test('原身份证为空的管理员仅改邮箱/电话/MBTI 成功且草稿保留空证件', () async {
      final Personnel person = testPersonnel(
        id: 'u-admin',
        name: '管理员甲',
        position: PositionName.admin,
        idCard: '',
        email: '',
        phone: '',
      );
      final FakePersonnelRepository repository = FakePersonnelRepository(
        records: <Personnel>[person],
      );
      final PersonnelFormController form = PersonnelFormController(
        repository: repository,
        access: PersonnelAccess.forOperator(adminViewer),
        editing: person,
      );
      addTearDown(form.dispose);

      form.updateEmail('admin@example.com');
      form.updatePhone('13800138000');
      form.updateMbti(MbtiType.intj);
      expect(form.validate(), isTrue);
      expect(form.fieldError(PersonnelField.idCard), isNull);

      final PersonnelFormResult? result = await form.submit();

      expect(result, isNotNull);
      expect(repository.updateCallCount, 1);
      expect(repository.lastUpdateDraft!.idCard, isEmpty);
      expect(repository.lastUpdateDraft!.email, 'admin@example.com');
      expect(repository.lastUpdateDraft!.phone, '13800138000');
      expect(repository.lastUpdateDraft!.mbti, MbtiType.intj);
    });

    test('原有身份证号不可清空；空证件主动填非法同样本地拦截', () async {
      final Personnel existing = testPersonnel(
        id: 'u-has-id',
        idCard: '110101199001011237',
        phone: '13800138000',
      );
      final FakePersonnelRepository repository = FakePersonnelRepository(
        records: <Personnel>[existing],
      );
      final PersonnelFormController form = PersonnelFormController(
        repository: repository,
        access: PersonnelAccess.forOperator(adminViewer),
        editing: existing,
      );
      addTearDown(form.dispose);

      form.updateIdCard('');
      expect(await form.submit(), isNull);
      expect(form.fieldError(PersonnelField.idCard), isNotNull);
      expect(repository.updateCallCount, 0);

      final Personnel empty = testPersonnel(
        id: 'u-empty',
        name: '管理员乙',
        position: PositionName.admin,
        idCard: '',
        phone: '',
      );
      final FakePersonnelRepository emptyRepository = FakePersonnelRepository(
        records: <Personnel>[empty],
      );
      final PersonnelFormController emptyForm = PersonnelFormController(
        repository: emptyRepository,
        access: PersonnelAccess.forOperator(adminViewer),
        editing: empty,
      );
      addTearDown(emptyForm.dispose);

      emptyForm.updateIdCard('x');
      expect(await emptyForm.submit(), isNull);
      expect(emptyForm.fieldError(PersonnelField.idCard), isNotNull);
      expect(emptyRepository.updateCallCount, 0);
    });

    test('清空 MBTI 会写回未填写', () async {
      final Personnel person = testPersonnel(
        id: 'u-8',
        mbti: MbtiType.infp,
        phone: '13800138000',
      );
      final FakePersonnelRepository repository = FakePersonnelRepository(
        records: <Personnel>[person],
      );
      final PersonnelFormController form = PersonnelFormController(
        repository: repository,
        access: PersonnelAccess.forOperator(adminViewer),
        editing: person,
      );
      addTearDown(form.dispose);

      form.updateMbti(null);
      await form.submit();

      expect(repository.lastUpdateDraft!.mbti, isNull);
      expect(repository.records.single.mbti, isNull);
    });

    test('生日只从身份证推导；独立旧生日不覆盖证件日期且不进入提交形状', () async {
      final Personnel person = testPersonnel(
        id: 'u-9',
        phone: '13800138000',
        idCard: '110101199001011237',
        birthday: DateTime(1980, 5, 6),
      );
      final FakePersonnelRepository repository = FakePersonnelRepository(
        records: <Personnel>[person],
      );
      final PersonnelFormController form = PersonnelFormController(
        repository: repository,
        access: PersonnelAccess.forOperator(adminViewer),
        editing: person,
      );
      addTearDown(form.dispose);

      expect(form.derivedBirthday, DateTime(1990, 1, 1));
      final PersonnelFormResult? result = await form.submit();

      expect(repository.lastUpdateDraft, isNotNull);
      expect(
        repository.lastUpdateDraft.toString(),
        isNot(contains('1980')),
        reason: '写入形状没有独立生日字段，旧值不会被提交',
      );
      expect(
        repository.records.single.birthday,
        DateTime(1980, 5, 6),
        reason: '旧后端生日字段保留，但展示与写入都以证件日期为准',
      );
      expect(result?.personnel.birthday, DateTime(1980, 5, 6));
    });

    test('电话与 MBTI 留空保存：清除并回读未填写，不新增清空入口', () async {
      final Personnel person = testPersonnel(
        id: 'u-10',
        phone: '010-1234',
        mbti: MbtiType.intj,
      );
      final FakePersonnelRepository repository = FakePersonnelRepository(
        records: <Personnel>[person],
      );
      final PersonnelFormController form = PersonnelFormController(
        repository: repository,
        access: PersonnelAccess.forOperator(adminViewer),
        editing: person,
      );
      addTearDown(form.dispose);

      form.updatePhone('');
      form.updateMbti(null);
      final PersonnelFormResult? result = await form.submit();

      expect(repository.lastUpdateDraft!.phone, isEmpty);
      expect(repository.lastUpdateDraft!.mbti, isNull);
      expect(result?.personnel.phone, isEmpty);
      expect(result?.personnel.mbti, isNull);
      expect(repository.records.single.phone, isEmpty);
      expect(repository.records.single.mbti, isNull);
    });
  });

  group('权限与并发', () {
    test('非管理员提交被拦截，不调用 repository', () async {
      final FakePersonnelRepository repository = FakePersonnelRepository();
      final PersonnelFormController form = buildCreate(
        repository,
        access: PersonnelAccess.forOperator(headViewer),
      );
      addTearDown(form.dispose);
      await fillValid(form);

      final PersonnelFormResult? result = await form.submit();

      expect(result, isNull);
      expect(repository.createCallCount, 0);
      expect(form.failure?.kind, PersonnelFailureKind.forbidden);
      expect(form.submitError, '没有执行该操作的权限。');
    });

    test('同一动作不重复提交（提交中忽略第二次触发）', () async {
      final FakePersonnelRepository repository = FakePersonnelRepository();
      final Completer<void> gate = Completer<void>();
      repository.createGate = gate;
      final PersonnelFormController form = buildCreate(repository);
      addTearDown(form.dispose);
      await fillValid(form);

      final Future<PersonnelFormResult?> first = form.submit();
      expect(form.isSubmitting, isTrue);
      final PersonnelFormResult? second = await form.submit();

      expect(second, isNull);
      expect(repository.createCallCount, 1);

      gate.complete();
      final PersonnelFormResult? result = await first;
      expect(result, isNotNull);
      expect(form.isSubmitting, isFalse);
    });
  });

  group('失败呈现', () {
    test('服务端字段错误回填到对应字段，修改后清除', () async {
      final FakePersonnelRepository repository = FakePersonnelRepository()
        ..createFailure = const PersonnelFailure(
          PersonnelFailureKind.validationFailed,
          fieldErrors: <PersonnelField, String>{
            PersonnelField.phone: '该号码已被占用。',
          },
        );
      final PersonnelFormController form = buildCreate(repository);
      addTearDown(form.dispose);
      await fillValid(form);

      expect(await form.submit(), isNull);
      expect(form.fieldError(PersonnelField.phone), '该号码已被占用。');
      expect(form.submitError, contains('请检查表单中标出的内容'));
      // 服务端拒绝只回填字段错误，不清空操作者草稿。
      expect(form.values.name, '李四');
      expect(form.values.idCard, '110101199001011237');
      expect(form.values.email, 'lisi@example.com');
      expect(form.values.phone, '13800138000');
      expect(form.values.position, PositionName.staff);
      expect(form.values.mbti, MbtiType.intj);

      form.updatePhone('13900139000');
      expect(form.fieldError(PersonnelField.phone), isNull);
    });

    test('并发冲突给出可重试的明确文字', () async {
      final FakePersonnelRepository repository = FakePersonnelRepository()
        ..createFailure = const PersonnelFailure(
          PersonnelFailureKind.stateConflict,
        );
      final PersonnelFormController form = buildCreate(repository);
      addTearDown(form.dispose);
      await fillValid(form);

      expect(await form.submit(), isNull);
      expect(form.submitError, contains('刷新后重试'));
      expect(form.isSubmitting, isFalse, reason: '失败后不得卡在提交中');
    });

    test('后端不可用时提交失败，给出用户可读文字且不产生成功', () async {
      final FakePersonnelRepository repository = FakePersonnelRepository()
        ..createFailure = const PersonnelFailure(
          PersonnelFailureKind.backendUnavailable,
        );
      final PersonnelFormController form = buildCreate(repository);
      addTearDown(form.dispose);
      await fillValid(form);

      expect(await form.submit(), isNull);
      expect(form.submitError, contains('暂时无法访问人员数据'));
    });
  });

  group('新增人员首份劳动合同', () {
    test('上传识别后预填人员与首份合同且可修改', () async {
      final repository = FakePersonnelRepository();
      final contractRepository =
          FakeEmployeeContractRepository(
              receipts: <String, EmployeeContractUploadReceipt>{
                'recognized.pdf': EmployeeContractUploadReceipt(
                  receipt: 'receipt-recognized',
                  fileName: 'recognized.pdf',
                  size: validPdfBytes.length,
                  expiresAt: DateTime.now().add(const Duration(hours: 1)),
                ),
              },
            )
            ..recognition = EmployeeContractRecognition(
              name: '王五',
              idCard: '11010519491231002X',
              phone: '13900139000',
              startsOn: DateTime(2026, 2, 1),
              endsOn: DateTime(2027, 1, 31),
              salary: '9000.5',
            );
      final form = buildCreate(
        repository,
        contractRepository: contractRepository,
      );
      addTearDown(form.dispose);
      final String suggestedNo = form.contractDraft.contractNo;

      await form.selectContractFile(
        fileName: 'recognized.pdf',
        bytes: validPdfBytes,
      );

      expect(contractRepository.uploadCallCount, 1);
      expect(contractRepository.recognitionCallCount, 1);
      expect(form.values.name, '王五');
      expect(form.values.idCard, '11010519491231002X');
      expect(form.values.phone, '13900139000');
      expect(form.contractDraft.startsOn, DateTime(2026, 2, 1));
      expect(form.contractDraft.endsOn, DateTime(2027, 1, 31));
      expect(form.contractDraft.salary, '9000.50');
      expect(form.contractDraft.contractNo, suggestedNo);
      expect(form.contractDraft.contractNo, startsWith('HT-'));
      expect(form.contractDraft.termType, EmployeeContractTermType.fixed);
      expect(form.contractDraft.signedOn, isNotNull);

      form.updateName('王六');
      form.updateContractSalary('9100.75');
      form.updateContractNo('HT-人工');
      expect(form.values.name, '王六');
      expect(form.contractDraft.salary, '9100.75');
      expect(form.contractDraft.contractNo, 'HT-人工');
    });

    test('识别失败保留附件凭据与表单并可重试或手填提交', () async {
      final repository = FakePersonnelRepository();
      final contractRepository = defaultContractRepository()
        ..nextRecognitionFailure = AppFailure.server(message: '识别超时');
      final form = buildCreate(
        repository,
        contractRepository: contractRepository,
      );
      addTearDown(form.dispose);
      await form.selectContractFile(
        fileName: 'contract.pdf',
        bytes: validPdfBytes,
      );

      expect(form.recognitionPhase, ContractRecognitionPhase.failed);
      expect(form.recognitionError, '识别超时');
      expect(form.selectedContractFile?.fileName, 'contract.pdf');
      expect(form.contractReceipt?.receipt, 'receipt-1');
      expect(form.attachmentPhase, EmployeeContractAttachmentPhase.uploaded);

      contractRepository.nextRecognitionFailure = null;
      await form.retryRecognition();
      expect(form.recognitionPhase, ContractRecognitionPhase.succeeded);
      expect(form.recognitionEmpty, isTrue);
      expect(contractRepository.uploadCallCount, 1);
      expect(contractRepository.recognitionCallCount, 2);
      expect(contractRepository.recognizedOnboardingReceipts.toSet(), <String>{
        'receipt-1',
      });

      await fillValid(form, withContract: false);
      form.updateContractStartsOn(DateTime(2026, 1, 1));
      form.updateContractEndsOn(DateTime(2026, 12, 31));
      form.updateContractSalary('8500');
      final result = await form.submit();
      expect(result, isNotNull);
      expect(
        repository.lastCreateDraft!.firstContract?.uploadReceipt,
        'receipt-1',
      );
      expect(repository.lastCreateDraft!.firstContract?.salary, '8500.00');
    });

    test('新增人员必须上传合法 PDF 才可提交', () async {
      final repository = FakePersonnelRepository();
      final contractRepository = defaultContractRepository();
      final form = buildCreate(
        repository,
        contractRepository: contractRepository,
      );
      addTearDown(form.dispose);
      await fillValid(form, withContract: false);
      form.updateContractStartsOn(DateTime(2026, 1, 1));
      form.updateContractEndsOn(DateTime(2026, 12, 31));
      form.updateContractSalary('8000');

      expect(await form.submit(), isNull);
      expect(
        form.contractFieldError(EmployeeContractField.attachment),
        isNotNull,
      );
      expect(contractRepository.uploadCallCount, 0);
      expect(repository.createCallCount, 0);

      await form.selectContractFile(
        fileName: 'not-pdf.txt',
        bytes: validPdfBytes,
      );
      expect(form.selectedContractFile, isNull);
      expect(
        form.contractFieldError(EmployeeContractField.attachment),
        isNotNull,
      );
      expect(contractRepository.uploadCallCount, 0);

      contractRepository.nextUploadFailure = AppFailure.server(message: '上传失败');
      await form.selectContractFile(
        fileName: 'contract.pdf',
        bytes: validPdfBytes,
      );
      expect(form.attachmentPhase, EmployeeContractAttachmentPhase.failed);
      expect(
        form.contractFieldError(EmployeeContractField.attachment),
        isNotNull,
      );
      expect(await form.submit(), isNull);
      expect(repository.createCallCount, 0);
    });

    test('提交载荷包含首份合同字段规范化月薪与待入职凭据', () async {
      final repository = FakePersonnelRepository();
      final form = buildCreate(repository);
      addTearDown(form.dispose);
      await fillValid(form);
      form.updateContractNo('  HT-HE-01  ');
      form.updateContractSalary('9000.5');

      final result = await form.submit();

      expect(result, isNotNull);
      final draft = repository.lastCreateDraft!.firstContract!;
      expect(draft.contractNo, 'HT-HE-01');
      expect(draft.termType, EmployeeContractTermType.fixed);
      expect(draft.signedOn, isNotNull);
      expect(draft.startsOn, DateTime(2026, 1, 1));
      expect(draft.endsOn, DateTime(2026, 12, 31));
      expect(draft.salary, '9000.50');
      expect(draft.uploadReceipt, 'receipt-1');
    });

    test('首份合同固定期限日期校验与无固定期限清空', () async {
      final repository = FakePersonnelRepository();
      final form = buildCreate(repository);
      addTearDown(form.dispose);
      await fillValid(form, withContract: false);
      await prepareContract(form, fillFields: false);
      form.updateContractStartsOn(DateTime(2026, 3, 1));

      expect(await form.submit(), isNull);
      expect(form.contractFieldError(EmployeeContractField.endsOn), isNotNull);
      form.updateContractEndsOn(DateTime(2026, 2, 1));
      expect(await form.submit(), isNull);
      expect(form.contractFieldError(EmployeeContractField.endsOn), isNotNull);

      form.updateContractTermType(EmployeeContractTermType.indefinite);
      expect(form.contractDraft.endsOn, isNull);
      form.updateContractSalary('8000');
      final result = await form.submit();

      expect(result, isNotNull);
      final draft = repository.lastCreateDraft!.firstContract!;
      expect(draft.termType, EmployeeContractTermType.indefinite);
      expect(draft.endsOn, isNull);
    });

    test('合同字段与凭据错误回填并保留草稿', () async {
      final repository = FakePersonnelRepository()
        ..createFailure = const PersonnelFailure(
          PersonnelFailureKind.validationFailed,
          fieldErrors: <PersonnelField, String>{
            PersonnelField.phone: '该号码已被占用。',
          },
          contractFieldErrors: <EmployeeContractField, String>{
            EmployeeContractField.salary: '月薪无效。',
            EmployeeContractField.attachment: '凭据已失效。',
          },
        );
      final form = buildCreate(repository);
      addTearDown(form.dispose);
      await fillValid(form);
      final previousReceipt = form.contractReceipt;
      final previousFile = form.selectedContractFile;

      expect(await form.submit(), isNull);
      expect(form.fieldError(PersonnelField.phone), '该号码已被占用。');
      expect(form.contractFieldError(EmployeeContractField.salary), '月薪无效。');
      expect(
        form.contractFieldError(EmployeeContractField.attachment),
        '凭据已失效。',
      );
      expect(form.contractReceipt, previousReceipt);
      expect(form.selectedContractFile, previousFile);
      expect(form.values.name, '李四');

      form.updateContractSalary('8800');
      expect(form.contractFieldError(EmployeeContractField.salary), isNull);
      expect(
        form.contractFieldError(EmployeeContractField.attachment),
        '凭据已失效。',
      );
    });

    test('重复身份证冲突保留表单与附件并展示复职入口', () async {
      final existing = testPersonnel(
        id: 'u-departed',
        name: '张三',
        status: PersonnelStatus.disabled,
      );
      final repository = FakePersonnelRepository(records: [existing])
        ..createFailure = PersonnelFailure(
          PersonnelFailureKind.stateConflict,
          message: '请为其办理复职（已离职）',
          existingPerson: existing,
        );
      final form = buildCreate(repository);
      addTearDown(form.dispose);
      await fillValid(form);

      expect(await form.submit(), isNull);
      expect(form.duplicatePerson?.id, 'u-departed');
      expect(form.submitError, contains('复职'));
      expect(form.selectedContractFile, isNotNull);
      expect(form.contractReceipt?.receipt, 'receipt-1');
      expect(form.values.name, '李四');
      expect(form.contractDraft.salary, '8000');
    });

    test('首份合同本地预览不要求userId且关闭不丢草稿', () async {
      final repository = FakePersonnelRepository();
      final form = buildCreate(repository);
      addTearDown(form.dispose);
      await fillValid(form);
      final file = form.selectedContractFile;
      expect(file, isNotNull);
      expect(form.contractReceipt, isNotNull);
      form.updateName('李四改');
      expect(form.selectedContractFile, same(file));
      expect(form.contractReceipt?.receipt, 'receipt-1');
      expect(form.contractDraft.uploadReceipt, 'receipt-1');
    });

    test('替换或失败后关闭旧预览并清空入口', () async {
      final repository = FakePersonnelRepository();
      final contractRepository = FakeEmployeeContractRepository(
        receipts: <String, EmployeeContractUploadReceipt>{
          'first.pdf': EmployeeContractUploadReceipt(
            receipt: 'receipt-first',
            fileName: 'first.pdf',
            size: validPdfBytes.length,
            expiresAt: DateTime.now().add(const Duration(hours: 1)),
          ),
          'second.pdf': EmployeeContractUploadReceipt(
            receipt: 'receipt-second',
            fileName: 'second.pdf',
            size: validPdfBytes.length,
            expiresAt: DateTime.now().add(const Duration(hours: 1)),
          ),
        },
      );
      final form = buildCreate(
        repository,
        contractRepository: contractRepository,
      );
      addTearDown(form.dispose);
      await form.selectContractFile(
        fileName: 'first.pdf',
        bytes: validPdfBytes,
      );
      final oldFile = form.selectedContractFile;
      expect(oldFile, isNotNull);

      await form.selectContractFile(
        fileName: 'second.pdf',
        bytes: validPdfBytes,
      );
      expect(form.selectedContractFile, isNot(same(oldFile)));
      expect(form.contractReceipt?.receipt, 'receipt-second');

      await form.selectContractFile(fileName: 'bad.txt', bytes: validPdfBytes);
      expect(form.selectedContractFile, isNull);
      expect(form.contractReceipt, isNull);
      expect(form.contractDraft.uploadReceipt, isNull);
    });
  });
}
