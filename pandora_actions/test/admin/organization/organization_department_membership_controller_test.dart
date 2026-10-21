import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/organization/organization_controller.dart';
import 'package:pandora_actions/admin/features/organization/organization_drafts.dart';
import 'package:pandora_actions/admin/features/organization/organization_messages.dart';
import 'package:pandora_actions/admin/features/organization/organization_models.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart' show AsyncPhase;

import 'organization_test_support.dart';

AdminOrganizationController controllerWith(
  FakeOrganizationRepository repository, {
  String? initialDepartmentId,
  String? initialTeamId,
  String? focusUserId,
}) => AdminOrganizationController(
  repository: repository,
  initialDepartmentId: initialDepartmentId,
  initialTeamId: initialTeamId,
  focusUserId: focusUserId,
);

void main() {
  group('部门成员维护', () {
    test('管理员加入部门成员：调用按对写入并重新读取', () async {
      final fake = adminRepository();
      final controller = controllerWith(fake);
      await controller.load();
      final department = controller.snapshot!.departmentOf('d1')!;
      expect(department.hasMember('u-nodep'), isFalse);

      final result = await controller.addDepartmentMember(
        const DepartmentMemberAddition(departmentId: 'd1', userId: 'u-nodep'),
      );

      expect(result.isOk, isTrue);
      expect(fake.departmentMemberAdditions.single.userId, 'u-nodep');
      expect(
        controller.snapshot!.departmentOf('d1')!.hasMember('u-nodep'),
        isTrue,
      );
      expect(fake.loadCount, 2, reason: '成功后重新读取真实关系');
      expect(controller.actionMessage, contains('无部门庚'));
    });

    test('重复加入被前端拒绝且不调用仓库', () async {
      final fake = adminRepository();
      final controller = controllerWith(fake);
      await controller.load();

      final result = await controller.addDepartmentMember(
        const DepartmentMemberAddition(departmentId: 'd1', userId: 'u-m1'),
      );

      expect(result.isOk, isFalse);
      expect(result.fieldErrors[OrgFieldIds.member], contains('已在部门'));
      expect(fake.departmentMemberAdditions, isEmpty);
    });

    test('部门老总可维护本部门普通成员，管理员/创始人仍受职位上限拒绝', () async {
      final department = OrgDepartment(
        id: 'd1',
        name: '研发部',
        leader: personDeptHead,
        teams: const <OrgTeam>[teamA, teamB],
        members: const <OrgPerson>[
          personDeptHead,
          personLead1,
          personMember1,
          personMember2,
        ],
      );
      final fake = FakeOrganizationRepository(
        overview: overviewFixture(
          viewer: departmentHeadViewer,
          departments: <OrgDepartment>[department, departmentD2],
        ),
      );
      final controller = controllerWith(fake);
      await controller.load();

      final ordinary = await controller.addDepartmentMember(
        const DepartmentMemberAddition(departmentId: 'd1', userId: 'u-nodep'),
      );
      expect(ordinary.isOk, isTrue);
      expect(fake.departmentMemberAdditions.single.userId, 'u-nodep');

      final adminTarget = await controller.addDepartmentMember(
        const DepartmentMemberAddition(departmentId: 'd1', userId: 'u-admin'),
      );
      expect(adminTarget.isOk, isFalse);
      expect(adminTarget.fieldErrors[OrgFieldIds.member], contains('职位不能加入部门'));
      expect(fake.departmentMemberAdditions, hasLength(1));
    });

    test('部门老总可维护本人负责部门下的团队成员', () async {
      final fake = repositoryForViewer(departmentHeadViewer);
      final controller = controllerWith(fake);
      await controller.load();

      final result = await controller.addTeamMember(
        const MemberAddition(teamId: 't1', userId: 'u-lead2'),
      );
      expect(result.isOk, isTrue);
      expect(fake.memberAdditions.single.userId, 'u-lead2');
      expect(fake.memberAdditions.single.teamId, 't1');
    });

    test('团队长没有部门关系写资格', () async {
      final fake = repositoryForViewer(teamLeaderViewer);
      final controller = controllerWith(fake);
      await controller.load();

      final result = await controller.addDepartmentMember(
        const DepartmentMemberAddition(departmentId: 'd1', userId: 'u-nodep'),
      );
      expect(result.isOk, isFalse);
      expect(result.failure?.kind, FailureKind.forbidden);
      expect(fake.departmentMemberAdditions, isEmpty);
    });

    test('负责人缺部门时仅管理员/创始人获得明确恢复项', () async {
      final adminFake = adminRepository();
      final admin = controllerWith(adminFake);
      await admin.load();

      final create = await admin.createTeam(
        const NewTeamDraft(
          departmentId: 'd1',
          name: 'D 组',
          leaderUserId: 'u-lead3',
        ),
      );
      expect(create.isOk, isFalse);
      expect(create.departmentJoins.single.personId, 'u-lead3');
      expect(create.departmentJoins.single.departmentId, 'd1');
      expect(adminFake.createdTeams, isEmpty);

      final update = await admin.updateTeam(
        const TeamUpdateDraft(
          teamId: 't1',
          name: 'A 组',
          leaderUserId: 'u-lead3',
        ),
      );
      expect(update.departmentJoins.single.departmentName, '研发部');

      final assign = await admin.assignTeamLeader(
        const LeaderAssignment(teamId: 't1', leaderUserId: 'u-lead3'),
      );
      expect(assign.departmentJoins.single.personName, '队长己');
      expect(adminFake.leaderAssignments, isEmpty);
    });

    test('部门老总可为本人部门合法团队长恢复，但不能为高位人员恢复', () async {
      final fake = repositoryForViewer(departmentHeadViewer);
      final controller = controllerWith(fake);
      await controller.load();

      final legal = await controller.assignTeamLeader(
        const LeaderAssignment(teamId: 't1', leaderUserId: 'u-lead3'),
      );
      expect(legal.isOk, isFalse);
      expect(legal.departmentJoins.single.personId, 'u-lead3');
      expect(fake.leaderAssignments, isEmpty);

      final illegal = await controller.assignTeamLeader(
        const LeaderAssignment(teamId: 't1', leaderUserId: 'u-admin'),
      );
      expect(illegal.isOk, isFalse);
      expect(illegal.fieldErrors[OrgFieldIds.leader], contains('职位不能担任团队负责人'));
      expect(illegal.departmentJoins, isEmpty);
      expect(fake.departmentMemberAdditions, isEmpty);
    });

    test('未指定/不存在团队不生成恢复项', () async {
      final fake = adminRepository();
      final controller = controllerWith(fake);
      await controller.load();

      final missing = await controller.assignTeamLeader(
        const LeaderAssignment(teamId: 'missing', leaderUserId: 'u-lead3'),
      );
      expect(missing.isOk, isFalse);
      expect(missing.departmentJoins, isEmpty);

      final emptyUser = await controller.assignTeamLeader(
        const LeaderAssignment(teamId: 't1', leaderUserId: ''),
      );
      expect(emptyUser.isOk, isFalse);
      expect(emptyUser.departmentJoins, isEmpty);
    });

    test('候选先排除超出组织层级的人员，成员与负责人候选分开', () async {
      final fake = adminRepository();
      final controller = controllerWith(fake);
      await controller.load();
      final department = controller.snapshot!.departmentOf('d1')!;
      final candidates = controller.departmentMemberCandidatesFor(department);

      expect(candidates.any((person) => person.id == 'u-m1'), isFalse);
      expect(candidates.any((person) => person.id == 'u-nodep'), isTrue);
      expect(candidates.any((person) => person.id == 'u-other'), isTrue);
      expect(
        candidates.any((person) => person.id == 'u-admin'),
        isFalse,
        reason: '管理员不能被纳入部门',
      );
      expect(candidates.any((person) => person.id == 'u-founder'), isFalse);
      expect(
        candidates.any((person) => person.id == 'u-unknown-role'),
        isFalse,
      );
      expect(controller.memberCandidatesFor(teamB), isNotEmpty);

      final departmentLeaders = controller.departmentLeaderCandidates;
      expect(departmentLeaders.any((person) => person.id == 'u-head1'), isTrue);
      expect(departmentLeaders.any((person) => person.id == 'u-head2'), isTrue);
      expect(
        departmentLeaders.any((person) => person.id == 'u-lead1'),
        isFalse,
      );
      expect(departmentLeaders.any((person) => person.id == 'u-m1'), isFalse);
      expect(
        departmentLeaders.any((person) => person.id == 'u-admin'),
        isFalse,
      );
      expect(
        departmentLeaders.any((person) => person.id == 'u-founder'),
        isFalse,
      );

      final teamLeaders = controller.teamLeaderCandidates;
      expect(teamLeaders.any((person) => person.id == 'u-lead1'), isTrue);
      expect(teamLeaders.any((person) => person.id == 'u-lead2'), isTrue);
      expect(teamLeaders.any((person) => person.id == 'u-m1'), isFalse);
      expect(teamLeaders.any((person) => person.id == 'u-head1'), isFalse);
      expect(teamLeaders.any((person) => person.id == 'u-admin'), isFalse);
      expect(teamLeaders.any((person) => person.id == 'u-founder'), isFalse);
    });

    test('提交时拒绝身份未知的目标人员', () async {
      final fake = adminRepository();
      final controller = controllerWith(fake);
      await controller.load();

      final department = await controller.addDepartmentMember(
        const DepartmentMemberAddition(
          departmentId: 'd1',
          userId: 'u-unknown-role',
        ),
      );
      expect(department.isOk, isFalse);
      expect(department.fieldErrors[OrgFieldIds.member], contains('职位信息不完整'));

      final team = await controller.addTeamMember(
        const MemberAddition(teamId: 't1', userId: 'u-unknown-role'),
      );
      expect(team.isOk, isFalse);
      expect(team.fieldErrors[OrgFieldIds.member], contains('职位信息不完整'));

      final leader = await controller.assignTeamLeader(
        const LeaderAssignment(teamId: 't1', leaderUserId: 'u-unknown-role'),
      );
      expect(leader.isOk, isFalse);
      expect(leader.fieldErrors[OrgFieldIds.leader], contains('职位信息不完整'));
      expect(leader.departmentJoins, isEmpty);
      expect(fake.departmentMemberAdditions, isEmpty);
      expect(fake.memberAdditions, isEmpty);
      expect(fake.leaderAssignments, isEmpty);
    });

    test('按团队名筛选时保留部门成员与人数', () async {
      final fake = adminRepository();
      final controller = controllerWith(fake);
      await controller.load();
      final original = controller.snapshot!.departmentOf('d1')!;

      controller.setFilter('B 组');
      final filtered = controller.visibleDepartments.single;

      expect(filtered.id, 'd1');
      expect(filtered.teams.single.id, 't2');
      expect(filtered.memberCount, original.memberCount);
      expect(filtered.hasMember('u-m1'), isTrue);
      expect(filtered.memberCount, greaterThan(0));
    });

    test('移除部门成员：成功刷新并不再出现在部门成员', () async {
      final fake = adminRepository();
      final controller = controllerWith(fake);
      await controller.load();

      final result = await controller.removeDepartmentMember(
        const DepartmentMemberRemoval(departmentId: 'd1', userId: 'u-m1'),
      );
      expect(result.isOk, isTrue);
      expect(fake.departmentMemberRemovals.single.userId, 'u-m1');
      expect(
        controller.snapshot!.departmentOf('d1')!.hasMember('u-m1'),
        isFalse,
      );
      expect(fake.loadCount, 2);
    });

    test('移除不存在的部门成员被拒绝且不调用仓库', () async {
      final fake = adminRepository();
      final controller = controllerWith(fake);
      await controller.load();

      final result = await controller.removeDepartmentMember(
        const DepartmentMemberRemoval(departmentId: 'd1', userId: 'u-nodep'),
      );
      expect(result.isOk, isFalse);
      expect(result.failure?.message, contains('不在部门'));
      expect(fake.departmentMemberRemovals, isEmpty);
    });

    test('已存在的部门关系在恢复路径按幂等成功处理', () async {
      final fake = adminRepository();
      final controller = controllerWith(fake);
      await controller.load();

      final duplicate = await controller.addDepartmentMember(
        const DepartmentMemberAddition(departmentId: 'd1', userId: 'u-m1'),
      );
      expect(duplicate.isOk, isFalse);
      expect(fake.departmentMemberAdditions, isEmpty);

      final idempotent = await controller.addDepartmentMember(
        const DepartmentMemberAddition(departmentId: 'd1', userId: 'u-m1'),
        allowExisting: true,
      );
      expect(idempotent.isOk, isTrue);
      expect(idempotent.message, contains('已在部门'));
      expect(fake.departmentMemberAdditions.single.userId, 'u-m1');
      expect(
        controller.snapshot!.departmentOf('d1')!.hasMember('u-m1'),
        isTrue,
      );
      expect(fake.loadCount, 2);
    });

    test('400 破坏团队一致性：保留关系并映射为先移除团队/更换负责人', () async {
      final fake = adminRepository()
        ..mutationError = const AppFailure(
          FailureKind.validation,
          code: 'VALIDATION_FAILED',
          fieldName: 'deptId',
          message: '请求参数校验失败',
        );
      final controller = controllerWith(fake);
      await controller.load();

      final result = await controller.removeDepartmentMember(
        const DepartmentMemberRemoval(departmentId: 'd1', userId: 'u-lead1'),
      );

      expect(result.isOk, isFalse);
      expect(result.failure?.kind, FailureKind.validation);
      expect(result.failure?.code, 'VALIDATION_FAILED');
      expect(result.failure?.message, contains('「A 组」负责人'));
      expect(result.failure?.message, contains('请先退出这些团队'));
      expect(result.failure?.message, contains('请先更换负责人'));
      expect(
        controller.snapshot!.departmentOf('d1')!.hasMember('u-lead1'),
        isTrue,
      );
      expect(fake.departmentMemberRemovals, isEmpty);
      expect(controller.actionFailure, isNotNull);
      expect(controller.actionMessage, isNull);
    });

    test('异步提交防重：第一次在途时第二次返回 busy', () async {
      final fake = adminRepository();
      final gate = Completer<void>();
      fake.mutationGate = gate;
      final controller = controllerWith(fake);
      await controller.load();

      final first = controller.addDepartmentMember(
        const DepartmentMemberAddition(departmentId: 'd1', userId: 'u-nodep'),
      );
      final second = await controller.addDepartmentMember(
        const DepartmentMemberAddition(departmentId: 'd1', userId: 'u-other'),
      );
      expect(second.isOk, isFalse);
      expect(second.failure?.kind, FailureKind.busy);
      expect(
        second.failure?.message,
        OrgValidationMessages.operationInProgress,
      );

      gate.complete();
      final firstResult = await first;
      expect(firstResult.isOk, isTrue);
      expect(fake.departmentMemberAdditions, hasLength(1));
    });
  });

  group('初始上下文', () {
    test('控制器释放后迟到的读取不写回旧数据', () async {
      final fake = adminRepository();
      final gate = Completer<void>();
      fake.loadGate = gate;
      final controller = controllerWith(fake);
      final pending = controller.load();
      controller.dispose();
      gate.complete();
      await pending;

      expect(controller.overview, isNull);
      expect(controller.snapshot, isNull);
      expect(controller.phase, AsyncPhase.loading);
    });

    test('按团队选择并给出人员定位说明', () async {
      final controller = controllerWith(
        adminRepository(),
        initialTeamId: 't1',
        focusUserId: 'u-m1',
      );
      await controller.load();

      expect(controller.selection, const OrgSelection.team('t1'));
      expect(controller.isTeamExpanded('t1'), isTrue);
      expect(controller.initialContextNotice, contains('成员丙'));
      expect(controller.initialContextNotice, contains('A 组'));
    });

    test('目标节点缺失时明确说明并回退', () async {
      final controller = controllerWith(
        adminRepository(),
        initialDepartmentId: 'missing',
      );
      await controller.load();

      expect(controller.selection, const OrgSelection.department('d1'));
      expect(controller.initialContextNotice, contains('请求查看的部门已不可用'));
    });

    test('人员没有部门时回落到可维护部门并保留提示', () async {
      final controller = controllerWith(
        adminRepository(),
        focusUserId: 'u-nodep',
      );
      await controller.load();

      expect(controller.selection, const OrgSelection.department('d1'));
      expect(controller.initialContextNotice, contains('无部门庚'));
      expect(controller.initialContextNotice, contains('尚未加入本部门'));
    });
  });
}
