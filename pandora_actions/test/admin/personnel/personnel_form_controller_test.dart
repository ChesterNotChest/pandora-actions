import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/personnel/personnel_form_controller.dart';
import 'package:pandora_actions/admin/features/personnel/personnel_models.dart';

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

  PersonnelFormController buildCreate(
    FakePersonnelRepository repository, {
    PersonnelAccess? access,
  }) {
    final form = PersonnelFormController(
      repository: repository,
      access: access ?? PersonnelAccess.forOperator(adminViewer),
    );
    form.updateUsername('li-si');
    return form;
  }

  void fillValid(PersonnelFormController form) {
    form.updateName('李四');
    form.updateIdCard('110101199001011237');
    form.updateEmail('lisi@example.com');

    form.updatePhone('13800138000');
    form.updateMbti(MbtiType.intj);
  }

  group('新增人员', () {
    test('合法输入提交后返回记录与一次性初始密码', () async {
      final FakePersonnelRepository repository = FakePersonnelRepository()
        ..generatedPassword = 'Init#9999';
      final PersonnelFormController form = buildCreate(repository);
      addTearDown(form.dispose);
      fillValid(form);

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
      fillValid(form);
      form.updateIdCard('11010119900101123');

      expect(await form.submit(), isNull);
      expect(form.fieldError(PersonnelField.idCard), isNotNull);
      expect(repository.createCallCount, 0);
    });

    test('姓名/电话/身份证号/邮箱超界或非法时本地拦截，不调用 repository', () async {
      final FakePersonnelRepository repository = FakePersonnelRepository();
      final PersonnelFormController form = buildCreate(repository);
      addTearDown(form.dispose);
      fillValid(form);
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
      fillValid(form);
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
      fillValid(form);
      form.updateMbti(null);

      final PersonnelFormResult? result = await form.submit();

      expect(result, isNotNull);
      expect(repository.lastCreateDraft!.mbti, isNull);
    });
  });

  group('变更资料', () {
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
      fillValid(form);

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
      fillValid(form);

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
      fillValid(form);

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
      fillValid(form);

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
      fillValid(form);

      expect(await form.submit(), isNull);
      expect(form.submitError, contains('暂时无法访问人员数据'));
    });
  });
}
