import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/personnel/personnel_form_controller.dart';
import 'package:pandora_actions/admin/features/personnel/personnel_models.dart';
import 'package:pandora_actions/core/time/business_time.dart';

import 'support/fake_personnel_repository.dart';

void main() {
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
    form.updateIdCard('11010119900101123X');
    form.updateEmail('lisi@example.com');
    form.updateBirthday(DateTime(1998, 3, 2));
    form.updatePosition(PositionName.teamLead);
    form.updatePhone('0000-1234 5678');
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
      expect(draft.idCard, '11010119900101123X');
      expect(draft.email, 'lisi@example.com');
      expect(draft.birthday, DateTime(1998, 3, 2));
      expect(draft.position, PositionName.teamLead);
      expect(draft.phone, '0000-1234 5678', reason: '号码按原样提交，不丢前导零');
      expect(draft.mbti, MbtiType.intj);
    });

    test('结构检查失败时不调用 repository，也不产生成功结果', () async {
      final FakePersonnelRepository repository = FakePersonnelRepository();
      final PersonnelFormController form = buildCreate(repository);
      addTearDown(form.dispose);

      final PersonnelFormResult? result = await form.submit();

      expect(result, isNull);
      expect(repository.createCallCount, 0);
      expect(form.fieldError(PersonnelField.name), isNotNull);
      expect(form.fieldError(PersonnelField.position), isNotNull);
      expect(
        form.fieldError(PersonnelField.idCard),
        isNull,
        reason: '身份证号留空属于允许输入（留空表示未登记）',
      );
      expect(
        form.fieldError(PersonnelField.email),
        isNull,
        reason: '邮箱留空属于允许输入',
      );
      expect(
        form.fieldError(PersonnelField.birthday),
        isNull,
        reason: '生日留空属于允许输入',
      );
      expect(
        form.fieldError(PersonnelField.phone),
        isNull,
        reason: '电话留空属于允许输入',
      );
    });

    test('身份证号、邮箱、生日与电话可留空提交，草稿保持未登记', () async {
      final FakePersonnelRepository repository = FakePersonnelRepository();
      final PersonnelFormController form = buildCreate(repository);
      addTearDown(form.dispose);
      form.updateName('李四');
      form.updatePosition(PositionName.staff);

      final PersonnelFormResult? result = await form.submit();

      expect(result, isNotNull);
      expect(result!.personnel.idCard, isEmpty);
      expect(result.personnel.email, isEmpty);
      expect(result.personnel.birthday, isNull);
      final PersonnelDraft draft = repository.lastCreateDraft!;
      expect(draft.idCard, isEmpty);
      expect(draft.email, isEmpty);
      expect(draft.birthday, isNull);
      expect(draft.phone, isEmpty);
      expect(draft.mbti, isNull);
    });

    test('身份证号形状非法时本地拦截', () async {
      final FakePersonnelRepository repository = FakePersonnelRepository();
      final PersonnelFormController form = buildCreate(repository);
      addTearDown(form.dispose);
      fillValid(form);
      form.updateIdCard('11010119900101123');

      expect(await form.submit(), isNull);
      expect(form.fieldError(PersonnelField.idCard), isNotNull);
      expect(repository.createCallCount, 0);
    });

    test('姓名/电话/身份证号/邮箱/生日超出边界时本地拦截，不调用 repository', () async {
      final FakePersonnelRepository repository = FakePersonnelRepository();
      final PersonnelFormController form = buildCreate(repository);
      addTearDown(form.dispose);
      fillValid(form);
      form.updateName(List<String>.filled(65, '张').join());
      form.updatePhone(List<String>.filled(33, '1').join());
      form.updateIdCard('11010119900101123Y');
      form.updateEmail('lisi@');
      form.updateBirthday(
        BusinessTime.fromEnvironment().today().add(const Duration(days: 1)),
      );

      expect(await form.submit(), isNull);
      expect(form.fieldError(PersonnelField.name), isNotNull);
      expect(form.fieldError(PersonnelField.phone), isNotNull);
      expect(form.fieldError(PersonnelField.idCard), isNotNull);
      expect(form.fieldError(PersonnelField.email), isNotNull);
      expect(form.fieldError(PersonnelField.birthday), isNotNull);
      expect(repository.createCallCount, 0);
    });

    test('边界值 64/32/18 在 trim 后提交', () async {
      final FakePersonnelRepository repository = FakePersonnelRepository();
      final PersonnelFormController form = buildCreate(repository);
      addTearDown(form.dispose);
      final String name64 = List<String>.filled(64, '张').join();
      final String phone32 = List<String>.filled(32, '1').join();
      form.updateName('  $name64  ');
      form.updateIdCard(' 110101199001011234 ');
      form.updatePosition(PositionName.staff);
      form.updatePhone('  $phone32  ');

      final PersonnelFormResult? result = await form.submit();

      expect(result, isNotNull);
      expect(repository.lastCreateDraft!.name, name64);
      expect(repository.lastCreateDraft!.name.runes.length, 64);
      expect(repository.lastCreateDraft!.phone, phone32);
      expect(repository.lastCreateDraft!.phone.runes.length, 32);
      expect(repository.lastCreateDraft!.idCard, '110101199001011234');
      expect(repository.lastCreateDraft!.idCard.length, 18);
    });

    test('身份证号末位小写 x 归一为大写 X 后提交', () async {
      final FakePersonnelRepository repository = FakePersonnelRepository();
      final PersonnelFormController form = buildCreate(repository);
      addTearDown(form.dispose);
      fillValid(form);
      form.updateIdCard('11010119900101123x');

      final PersonnelFormResult? result = await form.submit();

      expect(result, isNotNull);
      expect(repository.lastCreateDraft!.idCard, '11010119900101123X');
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
    test('编辑模式预填原值，提交走变更而不是新增', () async {
      final Personnel person = testPersonnel(
        id: 'u-7',
        name: '王五',
        idCard: '110101199001011234',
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
      expect(form.values.idCard, '110101199001011234');
      expect(form.values.email, 'wangwu@example.com');
      expect(form.values.birthday, DateTime(1990, 1, 1));
      expect(form.values.position, PositionName.departmentHead);
      expect(form.values.phone, '+86 010-0007');
      expect(form.values.mbti, MbtiType.estj);

      form.updatePhone('+86 010-0008');
      final PersonnelFormResult? result = await form.submit();

      expect(result, isNotNull);
      expect(result!.credential, isNull, reason: '资料编辑不交付、也不改写密码');
      expect(repository.updateCallCount, 1);
      expect(repository.createCallCount, 0);
      expect(repository.lastUpdateUserId, 'u-7');
      expect(repository.lastUpdateDraft!.phone, '+86 010-0008');
    });

    test('清空 MBTI 会写回未填写', () async {
      final Personnel person = testPersonnel(id: 'u-8', mbti: MbtiType.infp);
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

    test('生日留空保存：请求为 null，服务端保留原生日并回读', () async {
      final Personnel person = testPersonnel(
        id: 'u-9',
        birthday: DateTime(1990, 1, 1),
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

      expect(form.values.birthday, DateTime(1990, 1, 1));
      form.updateBirthday(null);
      final PersonnelFormResult? result = await form.submit();

      expect(repository.lastUpdateDraft!.birthday, isNull);
      expect(
        repository.records.single.birthday,
        DateTime(1990, 1, 1),
        reason: 'null 表示保留，不是清空',
      );
      expect(
        result?.personnel.birthday,
        DateTime(1990, 1, 1),
        reason: '保存结果回读保留的原生日',
      );
      expect(form.values.birthday, isNull, reason: '表单只记录本次输入（留空），回读值不覆盖操作者输入');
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
      expect(form.values.idCard, '11010119900101123X');
      expect(form.values.email, 'lisi@example.com');
      expect(form.values.birthday, DateTime(1998, 3, 2));
      expect(form.values.phone, '0000-1234 5678');
      expect(form.values.position, PositionName.teamLead);
      expect(form.values.mbti, MbtiType.intj);

      form.updatePhone('0000-9999');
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
