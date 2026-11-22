import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/organization/organization_controller.dart';
import 'package:pandora_actions/admin/features/organization/organization_placement.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';

import 'organization_test_support.dart';

void main() {
  test('部门归属命令失败保留原快照，成功重新读取单值', () async {
    final repository = adminRepository();
    final controller = AdminOrganizationController(repository: repository);
    addTearDown(controller.dispose);
    await controller.load();
    final before = controller.snapshot;
    repository.mutationError = AppFailure.forbidden();
    expect(
      (await controller.placePerson(
        personNoDepartment,
        const OrgPlacement.departmentMember('d1'),
      )).isOk,
      isFalse,
    );
    expect(controller.snapshot, same(before));
    repository.mutationError = null;
    expect(
      (await controller.placePerson(
        personNoDepartment,
        const OrgPlacement.departmentMember('d1'),
      )).isOk,
      isTrue,
    );
    expect(
      controller.snapshot!.personOf(personNoDepartment.id)!.departmentId,
      'd1',
    );
    expect(repository.placements, hasLength(1));
    expect(repository.departmentMemberAdditions, isEmpty, reason: '不再写旧关系对');
  });
}
