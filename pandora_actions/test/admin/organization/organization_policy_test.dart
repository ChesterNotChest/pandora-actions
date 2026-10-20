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

  group('管理员与创始人', () {
    test('保留全局组织维护能力', () {
      for (final viewer in <OrganizationViewer>[adminViewer, founderViewer]) {
        final policy = policyFor(viewer);
        expect(policy.canCreateDepartment, isTrue);
        expect(policy.canEditDepartment(departmentD1), isTrue);
        expect(policy.canEditDepartment(departmentD2), isTrue);
        expect(policy.canDeleteDepartment, isTrue);
        expect(policy.canCreateTeamIn(departmentD1), isTrue);
        expect(policy.canCreateTeamIn(departmentD2), isTrue);
        expect(policy.canAssignTeamLeader(teamA), isTrue);
        expect(policy.canAssignTeamLeader(teamC), isTrue);
        expect(policy.canRenameTeam(teamA), isTrue);
        expect(policy.canRenameTeam(teamC), isTrue);
        expect(policy.canManageMembers(teamA), isTrue);
        expect(policy.canManageMembers(teamC), isTrue);
        expect(policy.canManageDepartmentMembers(departmentD1), isTrue);
        expect(policy.canManageDepartmentMembers(departmentD2), isTrue);
      }
    });

    test('候选与新增仍受职位上限约束', () {
      final policy = policyFor(adminViewer);
      expect(
        policy.canAddDepartmentMember(departmentD1, personMember1),
        isTrue,
      );
      expect(policy.canAddDepartmentMember(departmentD1, personLead1), isTrue);
      expect(
        policy.canAddDepartmentMember(departmentD1, personDeptHead),
        isTrue,
      );
      expect(
        policy.canAddDepartmentMember(departmentD1, personAdmin),
        isFalse,
        reason: '管理员不能被纳入部门，管理员操作也不例外',
      );
      expect(
        policy.canAddDepartmentMember(departmentD1, personFounder),
        isFalse,
      );
      expect(
        policy.canAddDepartmentMember(departmentD1, personUnknownRole),
        isFalse,
      );

      expect(policy.canAddTeamMember(teamA, personLead2), isTrue);
      expect(policy.canAddTeamMember(teamA, personMember2), isTrue);
      expect(
        policy.canAddTeamMember(teamA, personDeptHead),
        isFalse,
        reason: '部门老总不能被纳入团队',
      );
      expect(policy.canAddTeamMember(teamA, personAdmin), isFalse);
      expect(policy.canAddTeamMember(teamA, personUnknownRole), isFalse);
    });
  });

  group('部门老总', () {
    test('维护本人负责部门内的部门记录、团队与成员', () {
      final policy = policyFor(departmentHeadViewer);
      expect(policy.canCreateDepartment, isFalse, reason: '部门创建仍限管理员或创始人');
      expect(policy.canEditDepartment(departmentD1), isTrue);
      expect(
        policy.canEditDepartment(departmentD2),
        isFalse,
        reason: '非本人负责部门不提供修改入口',
      );
      expect(policy.canDeleteDepartment, isFalse, reason: '部门老总的修改资格不扩大为删除');
      expect(policy.canCreateTeamIn(departmentD1), isTrue);
      expect(policy.canAssignTeamLeader(teamA), isTrue);
      expect(policy.canAssignTeamLeader(teamB), isTrue);
      expect(policy.canRenameTeam(teamA), isTrue);
      expect(policy.canRenameTeam(teamB), isTrue);
      expect(policy.canManageMembers(teamA), isTrue);
      expect(policy.canManageMembers(teamB), isTrue);
    });

    test('只维护本人负责部门，不维护其他部门', () {
      final policy = policyFor(departmentHeadViewer);
      expect(policy.canCreateTeamIn(departmentD2), isFalse);
      expect(policy.canAssignTeamLeader(teamC), isFalse);
      expect(policy.canRenameTeam(teamC), isFalse);
      expect(policy.canManageMembers(teamC), isFalse);
      expect(policy.canManageDepartmentMembers(departmentD2), isFalse);
    });

    test('部门关系维护覆盖普通成员，不再限定团队负责人', () {
      final policy = policyFor(departmentHeadViewer);
      expect(policy.canManageDepartmentMembers(departmentD1), isTrue);
      expect(
        policy.canManageDepartmentMember(departmentD1, personMember1),
        isTrue,
        reason: '普通成员在本人负责部门的可维护范围内',
      );
      expect(
        policy.canAddDepartmentMember(departmentD1, personOtherDept),
        isTrue,
        reason: '合法较低职位可加入本人负责部门',
      );
      expect(
        policy.canManageDepartmentMember(departmentD2, personOtherDept),
        isFalse,
        reason: '其它部门一律不放行',
      );
    });

    test('新增仍遵守职位上限', () {
      final policy = policyFor(departmentHeadViewer);
      expect(policy.canAddDepartmentMember(departmentD1, personAdmin), isFalse);
      expect(policy.canAddTeamMember(teamA, personDeptHead), isFalse);
    });

    test('没有负责部门时不因职位名称放行', () {
      final policy = policyFor(
        const OrganizationViewer(
          userId: 'u-head-nobody',
          displayName: '无部门老总',
          position: OrgPosition.departmentHead,
        ),
      );
      expect(policy.ledDepartmentIds, isEmpty);
      expect(policy.canEditDepartment(departmentD1), isFalse);
      expect(policy.canDeleteDepartment, isFalse);
      expect(policy.canCreateTeamIn(departmentD1), isFalse);
      expect(policy.canAssignTeamLeader(teamA), isFalse);
      expect(policy.canManageMembers(teamA), isFalse);
    });
  });

  group('团队长', () {
    test('只维护本人负责团队的成员关系', () {
      final policy = policyFor(teamLeaderViewer);
      expect(policy.canManageMembers(teamA), isTrue);
      expect(policy.canRenameTeam(teamA), isTrue);
      expect(policy.canManageMembers(teamB), isFalse);
      expect(policy.canRenameTeam(teamB), isFalse);
    });

    test('其他团队即使同部门也不能维护', () {
      final policy = policyFor(teamLeaderViewer);
      expect(teamB.departmentId, teamA.departmentId);
      expect(policy.canManageMembers(teamB), isFalse);
      expect(policy.canRenameTeam(teamB), isFalse);
      expect(policy.canManageMembers(teamC), isFalse);
      expect(policy.canRenameTeam(teamC), isFalse);
    });

    test('不能创建团队、任命负责人或改属部门', () {
      final policy = policyFor(teamLeaderViewer);
      expect(policy.canCreateDepartment, isFalse);
      expect(policy.canEditDepartment(departmentD1), isFalse);
      expect(policy.canDeleteDepartment, isFalse);
      expect(policy.canCreateTeamIn(departmentD1), isFalse);
      expect(policy.canAssignTeamLeader(teamA), isFalse);
      expect(policy.canChangeTeamDepartment, isFalse);
      expect(policy.canRenameTeam(teamA), isTrue);
      expect(policy.canManageDepartmentMembers(departmentD1), isFalse);
      expect(
        policy.canManageDepartmentMember(departmentD1, personLead1),
        isFalse,
      );
    });

    test('负责人事实与职位必须同时匹配', () {
      // 职位是团队长，但事实上的部门负责人是本人：仍不授予部门老总的维护范围。
      const ledDepartment = OrgDepartment(
        id: 'd1',
        name: '研发部',
        leader: personLead1,
      );
      final policy = OrganizationPolicy.fromSnapshot(
        teamLeaderViewer,
        const OrganizationSnapshot(departments: <OrgDepartment>[ledDepartment]),
      );
      expect(policy.ledDepartmentIds, contains('d1'));
      expect(policy.canCreateTeamIn(ledDepartment), isFalse);
      expect(policy.canAssignTeamLeader(teamA), isFalse);
    });
  });

  group('员工与未知职位', () {
    test('没有任何维护资格', () {
      for (final viewer in <OrganizationViewer>[
        employeeViewer,
        unknownViewer,
      ]) {
        final policy = policyFor(viewer);
        expect(policy.canCreateDepartment, isFalse);
        expect(policy.canEditDepartment(departmentD1), isFalse);
        expect(policy.canDeleteDepartment, isFalse);
        expect(policy.canCreateTeamIn(departmentD1), isFalse);
        expect(policy.canRenameTeam(teamA), isFalse);
        expect(policy.canAssignTeamLeader(teamA), isFalse);
        expect(policy.canManageMembers(teamA), isFalse);
        expect(policy.canManageDepartmentMembers(departmentD1), isFalse);
        expect(
          policy.canManageDepartmentMember(departmentD1, personMember1),
          isFalse,
        );
      }
    });
  });

  group('负责人职位严格', () {
    test('部门负责人仅部门老总', () {
      final policy = policyFor(adminViewer);
      expect(policy.canUseDepartmentLeader(personDeptHead), isTrue);
      expect(policy.canUseDepartmentLeader(personLead1), isFalse);
      expect(policy.canUseDepartmentLeader(personMember1), isFalse);
      expect(policy.canUseDepartmentLeader(personAdmin), isFalse);
      expect(policy.canUseDepartmentLeader(personFounder), isFalse);
      expect(policy.canUseDepartmentLeader(personUnknownRole), isFalse);
    });

    test('团队负责人仅团队长', () {
      final policy = policyFor(adminViewer);
      expect(policy.canUseTeamLeader(personLead1), isTrue);
      expect(policy.canUseTeamLeader(personMember1), isFalse);
      expect(policy.canUseTeamLeader(personDeptHead), isFalse);
      expect(policy.canUseTeamLeader(personAdmin), isFalse);
      expect(policy.canUseTeamLeader(personFounder), isFalse);
      expect(policy.canUseTeamLeader(personUnknownRole), isFalse);
    });

    test('普通成员上限独立于负责人资格', () {
      final policy = policyFor(adminViewer);
      expect(
        policy.canAddDepartmentMember(departmentD1, personMember1),
        isTrue,
      );
      expect(policy.canUseDepartmentLeader(personMember1), isFalse);
      expect(policy.canAddTeamMember(teamA, personMember1), isTrue);
      expect(policy.canUseTeamLeader(personMember1), isFalse);
      expect(personMember1.position, OrgPosition.employee);
      expect(personMember1.position.isAdminLevel, isFalse);
    });
  });

  group('非法遗留数据回归', () {
    test('既有高位关系仍可展示，但新增与负责人候选不放行', () {
      final policy = OrganizationPolicy.fromSnapshot(
        adminViewer,
        illegalSnapshotFixture(),
      );
      expect(
        policy.canManageMembers(illegalTeam),
        isTrue,
        reason: '管理员可清理范围内关系',
      );
      expect(
        policy.canAddTeamMember(illegalTeam, illegalDepartmentHeadInTeam),
        isFalse,
      );
      expect(
        policy.canAddDepartmentMember(
          illegalDepartment,
          illegalAdminInDepartment,
        ),
        isFalse,
      );
      expect(policy.canUseTeamLeader(illegalDepartmentHeadInTeam), isFalse);
      expect(policy.canUseDepartmentLeader(illegalAdminInDepartment), isFalse);
    });
  });

  group('改属团队部门', () {
    test('任何角色都没有改属入口', () {
      for (final viewer in <OrganizationViewer>[
        adminViewer,
        founderViewer,
        departmentHeadViewer,
        teamLeaderViewer,
        employeeViewer,
        unknownViewer,
      ]) {
        expect(policyFor(viewer).canChangeTeamDepartment, isFalse);
      }
    });
  });
}
