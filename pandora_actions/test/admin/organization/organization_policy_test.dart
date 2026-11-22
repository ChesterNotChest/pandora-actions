import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/organization/organization_models.dart';
import 'package:pandora_actions/admin/features/organization/organization_policy.dart';

import 'organization_test_support.dart';

/// 维护资格矩阵：管理员/创始人全局，部门老总本人负责部门，团队长本人负责团队；
/// 被纳入组织或担任负责人另有职位上限；任何角色都不能改属团队部门。
void main() {
  OrganizationPolicy policyFor(
    OrganizationViewer viewer, {
    List<OrgDepartment> departments = const <OrgDepartment>[
      departmentD1,
      departmentD2,
    ],
  }) {
    return OrganizationPolicy.fromSnapshot(
      viewer,
      snapshotFixture(departments: departments),
    );
  }

  const unknownViewer = OrganizationViewer(
    userId: 'u-unk',
    displayName: '关系未知辛',
  );

  test('组织范围与职位权限共同判定', () {
    for (final viewer in [
      adminViewer,
      founderViewer,
      departmentHeadViewer,
      teamLeaderViewer,
      employeeViewer,
      unknownViewer,
    ]) {
      final policy = policyFor(viewer);
      final global = viewer.position.isAdminLevel;
      final head = viewer == departmentHeadViewer;
      final lead = viewer == teamLeaderViewer;
      expect(policy.canCreateDepartment, global);
      expect(policy.canDeleteDepartment, global);
      expect(policy.canEditDepartment(departmentD1), global || head);
      expect(policy.canEditDepartment(departmentD2), global);
      expect(policy.canManageDepartmentMembers(departmentD1), global || head);
      expect(policy.canCreateTeamIn(departmentD1), global || head);
      expect(policy.canAssignTeamLeader(teamA), global || head);
      expect(policy.canManageMembers(teamA), global || head || lead);
      expect(policy.canRenameTeam(teamA), global || head || lead);
      expect(policy.canRenameTeam(teamC), global);
      expect(policy.canChangeTeamDepartment, isFalse);
    }
  });
  test('负责人槽与合法调任', () {
    final policy = policyFor(adminViewer);
    for (final person in directoryFixture) {
      final allowed =
          person.isEnabled && person.position.canBeDepartmentParticipant;
      expect(policy.canUseDepartmentLeader(person), allowed);
      expect(policy.canUseTeamLeader(person), allowed);
      expect(policy.canAddDepartmentMember(departmentD1, person), allowed);
      expect(policy.canAddTeamMember(teamA, person), allowed);
    }
    expect(
      policy.canUseDepartmentLeader(personMember1),
      isTrue,
      reason: '任命决定角色，普通员工可被任命',
    );
    expect(
      policy.canUseTeamLeader(personDeptHead),
      isTrue,
      reason: '合法调任可释放旧部门岗位',
    );
    const gone = OrgPerson(
      id: 'gone',
      name: '离职',
      position: OrgPosition.teamLeader,
      isEnabled: false,
    );
    expect(policy.canUseTeamLeader(gone), isFalse);
    expect(policy.canUseDepartmentLeader(gone), isFalse);
  });
}
