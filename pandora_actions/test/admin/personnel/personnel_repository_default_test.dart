import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/personnel/personnel_models.dart';
import 'package:pandora_actions/admin/features/personnel/personnel_repository.dart';

/// 页面尚未连接真实业务适配器时的**默认行为**：每个读写方法都必须显式报告未连接，
/// 不能返回空列表、默认记录或任何形式的假成功。
void main() {
  const UnavailableAdminPersonnelRepository repository =
      UnavailableAdminPersonnelRepository();

  Matcher unavailableFailure() => isA<PersonnelFailure>().having(
    (PersonnelFailure failure) => failure.kind,
    'kind',
    PersonnelFailureKind.backendUnavailable,
  );

  test('列表读取显式失败，不返回空结果', () async {
    await expectLater(
      repository.listPersonnel(
        query: const PersonnelQuery(),
        offset: 0,
        limit: 20,
      ),
      throwsA(unavailableFailure()),
    );
  });

  test('单条读取显式失败', () async {
    await expectLater(
      repository.loadPersonnel('u-1'),
      throwsA(unavailableFailure()),
    );
  });

  test('新增人员显式失败且不交付任何凭据', () async {
    await expectLater(
      repository.createPersonnel(
        const PersonnelDraft(
          name: '张三',
          idCard: '110101199001011234',
          email: 'zhangsan@example.com',
          position: PositionName.staff,
          phone: '010-1234',
        ),
      ),
      throwsA(unavailableFailure()),
    );
  });

  test('变更资料显式失败', () async {
    await expectLater(
      repository.updatePersonnel(
        userId: 'u-1',
        draft: const PersonnelDraft(
          name: '张三',
          idCard: '110101199001011234',
          email: 'zhangsan@example.com',
          position: PositionName.staff,
          phone: '010-1234',
        ),
      ),
      throwsA(unavailableFailure()),
    );
  });

  test('离职显式失败（不假装已停用）', () async {
    await expectLater(
      repository.disablePersonnel('u-1'),
      throwsA(unavailableFailure()),
    );
  });

  test('重置密码显式失败（不返回任何密码）', () async {
    await expectLater(
      repository.resetPersonnelPassword('u-1'),
      throwsA(unavailableFailure()),
    );
  });

  test('失败文案面向用户，不暴露实现细节，也不把失败说成空结果', () {
    expect(
      UnavailableAdminPersonnelRepository.failure.userMessage,
      contains('暂时无法访问人员数据'),
    );
    expect(UnavailableAdminPersonnelRepository.failure.isUnavailable, isTrue);
  });
}
