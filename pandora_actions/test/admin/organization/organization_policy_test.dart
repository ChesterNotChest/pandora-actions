import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/organization/organization_models.dart';
import 'package:pandora_actions/admin/features/organization/organization_policy.dart';

import 'organization_test_support.dart';

/// 维护资格矩阵：管理员/创始人全局，部门老总仅本人负责部门下的团队与负责人，
/// 团队长仅本人负责团队的成员，任何角色都不能改属团队部门。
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

  // 身份夹具来自组织模块测试支持（与页面测试共用同一批真实职位/负责人事实）。
  const unknownViewer = OrganizationViewer(
    userId: 'u-unk',
    displayName: '关系未知辛',
  );

  group('管理员与创始人', () {
    test('保留全局组织维护能力', () {
      for (final viewer in <OrganizationViewer>[adminViewer, founderViewer]) {
        final policy = policyFor(viewer);
        expect(policy.canCreateDepartment, isTrue);
        expect(policy.canManageDepartmentRecords, isTrue);
        expect(policy.canCreateTeamIn(departmentD1), isTrue);
        expect(policy.canCreateTeamIn(departmentD2), isTrue);
        expect(policy.canAssignTeamLeader(teamA), isTrue);
        expect(policy.canAssignTeamLeader(teamC), isTrue);
        expect(policy.canManageMembers(teamA), isTrue);
        expect(policy.canManageMembers(teamC), isTrue);
        expect(policy.canManageDepartmentMembers(departmentD1), isTrue);
        expect(policy.canManageDepartmentMembers(departmentD2), isTrue);
        expect(
          policy.canManageDepartmentMember(departmentD1, personMember1),
          isTrue,
        );
        expect(
          policy.canManageDepartmentMember(departmentD1, personLead1),
          isTrue,
        );
      }
    });
  });

  group('部门老总', () {
    test('只维护本人负责部门下的团队与负责人', () {
      final policy = policyFor(departmentHeadViewer);
      expect(policy.canCreateDepartment, isFalse, reason: '部门创建仍限管理员或创始人');
      expect(policy.canManageDepartmentRecords, isFalse);
      expect(policy.canCreateTeamIn(departmentD1), isTrue);
      expect(policy.canAssignTeamLeader(teamA), isTrue);
      expect(policy.canAssignTeamLeader(teamB), isTrue);
    });

    test('不维护其他部门的团队', () {
      final policy = policyFor(departmentHeadViewer);
      expect(policy.canCreateTeamIn(departmentD2), isFalse);
      expect(policy.canAssignTeamLeader(teamC), isFalse);
    });

    test('不直接维护普通成员，即使团队在本人负责部门下', () {
      final policy = policyFor(departmentHeadViewer);
      expect(policy.canManageMembers(teamA), isFalse);
      expect(policy.canManageMembers(teamB), isFalse);
    });

    test('部门关系只维护本人部门下团队负责人', () {
      final policy = policyFor(departmentHeadViewer);
      expect(policy.canManageDepartmentMembers(departmentD1), isTrue);
      expect(policy.canManageDepartmentMembers(departmentD2), isFalse);
      expect(
        policy.canManageDepartmentMember(departmentD1, personLead1),
        isTrue,
      );
      expect(
        policy.canManageDepartmentMember(departmentD1, personMember1),
        isFalse,
        reason: '普通成员不在部门老总直接维护范围',
      );
      expect(
        policy.canManageDepartmentMember(departmentD2, personOtherDept),
        isFalse,
        reason: '其它部门一律不放行',
      );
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
      expect(policy.canCreateTeamIn(departmentD1), isFalse);
      expect(policy.canAssignTeamLeader(teamA), isFalse);
      expect(policy.canManageMembers(teamA), isFalse);
    });
  });

  group('团队长', () {
    test('只维护本人负责团队的成员关系', () {
      final policy = policyFor(teamLeaderViewer);
      expect(policy.canManageMembers(teamA), isTrue);
      expect(policy.canManageMembers(teamB), isFalse);
    });

    test('其他团队即使同部门也不能维护', () {
      final policy = policyFor(teamLeaderViewer);
      expect(teamB.departmentId, teamA.departmentId);
      expect(policy.canManageMembers(teamB), isFalse);
      expect(policy.canManageMembers(teamC), isFalse);
    });

    test('不能创建团队、任命负责人或改属部门', () {
      final policy = policyFor(teamLeaderViewer);
      expect(policy.canCreateDepartment, isFalse);
      expect(policy.canCreateTeamIn(departmentD1), isFalse);
      expect(policy.canAssignTeamLeader(teamA), isFalse);
      expect(policy.canChangeTeamDepartment, isFalse);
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
        expect(policy.canManageDepartmentRecords, isFalse);
        expect(policy.canCreateTeamIn(departmentD1), isFalse);
        expect(policy.canAssignTeamLeader(teamA), isFalse);
        expect(policy.canManageMembers(teamA), isFalse);
        expect(policy.canManageDepartmentMembers(departmentD1), isFalse);
        expect(
          policy.canManageDepartmentMember(departmentD1, personMember1),
          isFalse,
        );
        expect(policy.hasAnyMaintenanceEntry, isFalse);
      }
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

  group('范围说明', () {
    test('部门老总写明只维护本人部门且不维护普通成员', () {
      final summary = policyFor(departmentHeadViewer).scopeSummary;
      expect(summary, contains('研发部'));
      expect(summary, contains('不直接维护普通成员'));
    });

    test('团队长写明只维护本团队且不能创建/任命/改属', () {
      final summary = policyFor(teamLeaderViewer).scopeSummary;
      expect(summary, contains('A 组'));
      expect(summary, contains('不能创建团队'));
      expect(summary, contains('改变团队所属部门'));
    });

    test('没有负责节点的职位如实说明没有维护入口', () {
      final policy = policyFor(
        const OrganizationViewer(
          userId: 'u-lead-nobody',
          displayName: '无团队队长',
          position: OrgPosition.teamLeader,
        ),
      );
      expect(policy.scopeSummary, contains('没有由您负责的团队'));
    });

    test('查看范围与维护范围分开说明', () {
      expect(OrganizationPolicy.scopeSeparationNote, contains('不是同一集合'));
    });
  });
}
