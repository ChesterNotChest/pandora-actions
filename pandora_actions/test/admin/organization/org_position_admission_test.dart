import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/organization/organization_models.dart';
import 'package:pandora_actions/admin/features/organization/organization_policy.dart';

void main() {
  test('全部已知职位可准入Web但不因此获得全局组织维护权限', () {
    for (final role in OrgPosition.values) {
      expect(role.canEnterAdminWorkspace, role != OrgPosition.unknown);
    }
    expect(OrgPosition.employee.isAdminLevel, isFalse);
    expect(OrgPosition.employee.canEnterAdminWorkspace, isTrue);
  });
  test('负责人候选与合法调任', () {
    const viewer = OrganizationViewer(
      userId: '1',
      displayName: '管理员',
      position: OrgPosition.admin,
    );
    const policy = OrganizationPolicy(viewer: viewer);
    for (final position in OrgPosition.values) {
      final person = OrgPerson(id: '2', name: '候选', position: position);
      final allowed = [
        OrgPosition.employee,
        OrgPosition.teamLeader,
        OrgPosition.departmentHead,
      ].contains(position);
      expect(policy.canUseTeamLeader(person), allowed);
      expect(policy.canUseDepartmentLeader(person), allowed);
    }
  });
}
