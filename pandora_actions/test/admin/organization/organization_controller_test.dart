import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/organization/organization_controller.dart';
import 'package:pandora_actions/admin/features/organization/organization_drafts.dart';
import 'package:pandora_actions/admin/features/organization/organization_failure.dart';
import 'package:pandora_actions/admin/features/organization/organization_models.dart';
import 'package:pandora_actions/admin/features/organization/organization_repository.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart' show AsyncPhase;

import 'organization_test_support.dart';

/// 控制器：读取状态、刷新语义、浏览状态与维护动作校验（不经过 Widget）。
void main() {
  AdminOrganizationController controllerWith(
    OrganizationRepository repository,
  ) {
    final controller = AdminOrganizationController(repository: repository);
    addTearDown(controller.dispose);
    return controller;
  }

  group('读取状态', () {
    test('未连接仓库：真实失败且不产生任何数据', () async {
      final controller = controllerWith(
        const UnconnectedOrganizationRepository(),
      );
      await controller.load();
      expect(controller.phase, AsyncPhase.failed);
      expect(controller.snapshot, isNull);
      expect(controller.policy, isNull);
      expect(controller.loadFailure?.kind, FailureKind.backendUnavailable);
      // 给用户的是普通说法；真实原因只在诊断字段，不进界面文案。
      expect(controller.loadFailure?.userMessage, contains('组织数据暂时不可用'));
      expect(controller.loadFailure?.userMessage, contains('稍后重试'));
      expect(controller.loadFailure?.userMessage, isNot(contains('OpenAPI')));
      expect(controller.loadFailure?.userMessage, isNot(contains('契约')));
      expect(controller.loadFailure?.developerDetail, contains('未注入真实组织适配器'));
      expect(controller.isRefreshing, isFalse);
      expect(controller.isBusy, isFalse);
    });

    test('成功读取：就绪、展开全部部门并默认选中第一个部门', () async {
      final fake = adminRepository();
      final controller = controllerWith(fake);
      await controller.load();
      expect(controller.phase, AsyncPhase.ready);
      expect(controller.loadFailure, isNull);
      expect(controller.snapshot?.departments.length, 2);
      expect(controller.isDepartmentExpanded('d1'), isTrue);
      expect(controller.isDepartmentExpanded('d2'), isTrue);
      expect(controller.selection, const OrgSelection.department('d1'));
      expect(controller.policy?.viewer.position, OrgPosition.admin);
    });

    test('空结果是成功的空集合（不是失败）', () async {
      final fake = FakeOrganizationRepository(
        overview: overviewFixture(departments: const <OrgDepartment>[]),
      );
      final controller = controllerWith(fake);
      await controller.load();
      expect(controller.phase, AsyncPhase.empty);
      expect(controller.loadFailure, isNull);
      expect(controller.snapshot?.isEmpty, isTrue);
      expect(controller.selection, isNull);
      expect(controller.policy?.canCreateDepartment, isTrue);
    });

    test('权限拒绝进入 denied 而不是 failed', () async {
      final fake = FakeOrganizationRepository(
        overviewError: const AppFailure(
          FailureKind.forbidden,
          message: '无组织查看权限',
        ),
      );
      final controller = controllerWith(fake);
      await controller.load();
      expect(controller.phase, AsyncPhase.denied);
      expect(controller.loadFailure?.kind, FailureKind.forbidden);
    });

    test('管理端准入被拒同样按无权限呈现，并可上报会话层', () async {
      final fake = FakeOrganizationRepository(
        overviewError: AppFailure.admissionDenied(),
      );
      final controller = controllerWith(fake);
      await controller.load();
      expect(controller.phase, AsyncPhase.denied);
      expect(
        OrganizationFailures.requiresSessionHandling(controller.loadFailure!),
        isTrue,
      );
    });

    test('未识别异常归一化为 unknown 失败，不抛出到界面', () async {
      final fake = FakeOrganizationRepository(
        overviewError: StateError('boom'),
      );
      final controller = controllerWith(fake);
      await controller.load();
      expect(controller.phase, AsyncPhase.failed);
      expect(controller.loadFailure?.kind, FailureKind.unknown);
      expect(controller.snapshot, isNull);
    });

    test('失败后可重试恢复', () async {
      final fake = FakeOrganizationRepository(
        overviewError: OrganizationFailures.backendUnavailable,
      );
      final controller = controllerWith(fake);
      await controller.load();
      expect(controller.phase, AsyncPhase.failed);
      fake.overviewError = null;
      fake.overview = overviewFixture();
      await controller.retry();
      expect(controller.phase, AsyncPhase.ready);
      expect(controller.loadFailure, isNull);
    });

    test('已有内容时刷新失败：保留旧内容并给出失败说明', () async {
      final fake = adminRepository();
      final controller = controllerWith(fake);
      await controller.load();
      fake.overviewError = const AppFailure(
        FailureKind.server,
        message: '服务端处理失败',
      );
      await controller.refresh();
      expect(controller.phase, AsyncPhase.ready);
      expect(controller.snapshot, isNotNull);
      expect(controller.refreshFailure?.kind, FailureKind.server);
      expect(controller.isRefreshing, isFalse);
      fake.overviewError = null;
      await controller.refresh();
      expect(controller.refreshFailure, isNull);
    });

    test('同一数据源不重复并发读取', () async {
      final fake = adminRepository()..loadGate = Completer<void>();
      final controller = controllerWith(fake);
      final first = controller.load();
      final second = controller.load();
      expect(fake.loadCount, 1);
      fake.loadGate!.complete();
      await Future.wait(<Future<void>>[first, second]);
      expect(fake.loadCount, 1);
      expect(controller.phase, AsyncPhase.ready);
    });

    test('已加载后再次 load 复用结果，不重复请求', () async {
      final fake = adminRepository();
      final controller = controllerWith(fake);
      await controller.load();
      await controller.load();
      expect(fake.loadCount, 1);
    });

    test('部分数据如实带出，不假装完整', () async {
      final fake = FakeOrganizationRepository(
        overview: overviewFixture(isPartial: true, partialReason: '仅读取到第一页部门'),
      );
      final controller = controllerWith(fake);
      await controller.load();
      expect(controller.isPartial, isTrue);
      expect(controller.partialReason, '仅读取到第一页部门');
    });
  });

  group('浏览状态', () {
    test('选择、展开与取消展开', () async {
      final controller = controllerWith(adminRepository());
      await controller.load();
      controller.select(const OrgSelection.team('t1'));
      expect(controller.selection, const OrgSelection.team('t1'));
      controller.toggleTeam('t1');
      expect(controller.isTeamExpanded('t1'), isTrue);
      controller.toggleTeam('t1');
      expect(controller.isTeamExpanded('t1'), isFalse);
      controller.toggleDepartment('d1');
      expect(controller.isDepartmentExpanded('d1'), isFalse);
    });

    test('刷新保留选择与展开状态', () async {
      final fake = adminRepository();
      final controller = controllerWith(fake);
      await controller.load();
      controller.select(const OrgSelection.team('t1'));
      controller.toggleTeam('t1');
      controller.toggleDepartment('d1');
      await controller.refresh();
      expect(controller.selection, const OrgSelection.team('t1'));
      expect(controller.isTeamExpanded('t1'), isTrue);
      expect(controller.isDepartmentExpanded('d1'), isFalse);
      expect(controller.isDepartmentExpanded('d2'), isTrue);
    });

    test('所选节点消失后回落到第一个可见部门并如实提示', () async {
      final fake = adminRepository();
      final controller = controllerWith(fake);
      await controller.load();
      controller.select(const OrgSelection.team('t1'));
      fake.overview = overviewFixture(
        departments: const <OrgDepartment>[departmentD2],
      );
      await controller.refresh();
      expect(controller.selection, const OrgSelection.department('d2'));
      expect(controller.selectionNotice, contains('原所选节点已不可用'));
    });

    test('筛选只影响呈现并可清除', () async {
      final controller = controllerWith(adminRepository());
      await controller.load();
      controller.setFilter('B 组');
      expect(controller.isFiltered, isTrue);
      expect(controller.visibleDepartments.length, 1);
      expect(controller.visibleDepartments.single.id, 'd1');
      expect(controller.visibleDepartments.single.teams.single.id, 't2');
      expect(controller.visibleTeamCount, 1);
      expect(controller.hasFilterMatches, isTrue);
      controller.setFilter('不存在的名字');
      expect(controller.visibleDepartments, isEmpty);
      expect(controller.hasFilterMatches, isFalse);
      controller.clearFilter();
      expect(controller.visibleDepartments.length, 2);
      expect(controller.isFiltered, isFalse);
    });

    test('成员候选排除现有成员与超过团队层级的人员', () async {
      final controller = controllerWith(adminRepository());
      await controller.load();
      final candidates = controller.memberCandidatesFor(teamA);
      expect(candidates.any((person) => person.id == 'u-m1'), isFalse);
      expect(candidates.any((person) => person.id == 'u-m2'), isFalse);
      expect(candidates.any((person) => person.id == 'u-lead2'), isTrue);
      expect(
        candidates.any((person) => person.id == 'u-head1'),
        isFalse,
        reason: '部门老总不能进入团队',
      );
      expect(candidates.any((person) => person.id == 'u-admin'), isFalse);
      expect(candidates.any((person) => person.id == 'u-founder'), isFalse);
      expect(
        candidates.any((person) => person.id == 'u-unknown-role'),
        isFalse,
      );
    });
  });

  group('维护动作校验（不满足时前端拒绝且不调用仓库）', () {
    test('新建部门：名称与负责人必填', () async {
      final fake = adminRepository();
      final controller = controllerWith(fake);
      await controller.load();
      final result = await controller.createDepartment(
        const NewDepartmentDraft(name: '   ', leaderUserId: ''),
      );
      expect(result.isOk, isFalse);
      expect(result.failure?.kind, FailureKind.validation);
      expect(result.fieldErrors[OrgFieldIds.name], isNotNull);
      expect(result.fieldErrors[OrgFieldIds.leader], isNotNull);
      expect(fake.createdDepartments, isEmpty);
    });

    test('新建部门：指定的负责人必须存在', () async {
      final fake = adminRepository();
      final controller = controllerWith(fake);
      await controller.load();
      final result = await controller.createDepartment(
        const NewDepartmentDraft(name: '新部门', leaderUserId: 'u-missing'),
      );
      expect(result.isOk, isFalse);
      expect(result.fieldErrors[OrgFieldIds.leader], contains('已不在可选人员中'));
      expect(fake.createdDepartments, isEmpty);
    });

    test('新建团队：负责人缺少团队所属部门关系时拒绝', () async {
      final fake = adminRepository();
      final controller = controllerWith(fake);
      await controller.load();
      final result = await controller.createTeam(
        const NewTeamDraft(
          departmentId: 'd1',
          name: 'C 组',
          leaderUserId: 'u-other',
        ),
      );
      expect(result.isOk, isFalse);
      expect(result.fieldErrors[OrgFieldIds.leader], contains('还未加入'));
      expect(fake.createdTeams, isEmpty);
    });

    test('任命负责人：一致性不满足时拒绝；关系未知时交由后端判定', () async {
      final fake = adminRepository();
      final controller = controllerWith(fake);
      await controller.load();
      final rejected = await controller.assignTeamLeader(
        const LeaderAssignment(teamId: 't1', leaderUserId: 'u-other'),
      );
      expect(rejected.isOk, isFalse);
      expect(fake.leaderAssignments, isEmpty);

      final unknown = await controller.assignTeamLeader(
        const LeaderAssignment(teamId: 't1', leaderUserId: 'u-unk'),
      );
      expect(unknown.isOk, isTrue);
      expect(fake.leaderAssignments.single.leaderUserId, 'u-unk');
    });

    test('成员新增：必填、重复成员与部门一致性', () async {
      final fake = adminRepository();
      final controller = controllerWith(fake);
      await controller.load();
      final missing = await controller.addTeamMember(
        const MemberAddition(teamId: 't1', userId: ''),
      );
      expect(missing.fieldErrors[OrgFieldIds.member], isNotNull);

      final duplicate = await controller.addTeamMember(
        const MemberAddition(teamId: 't1', userId: 'u-m1'),
      );
      expect(duplicate.fieldErrors[OrgFieldIds.member], contains('已在团队'));

      final inconsistent = await controller.addTeamMember(
        const MemberAddition(teamId: 't1', userId: 'u-nodep'),
      );
      expect(
        inconsistent.fieldErrors[OrgFieldIds.member],
        contains('还未加入「研发部」'),
      );
      expect(fake.memberAdditions, isEmpty);
    });

    test('移除成员：不在当前成员列表时拒绝', () async {
      final fake = adminRepository();
      final controller = controllerWith(fake);
      await controller.load();
      final result = await controller.removeTeamMember(
        const MemberRemoval(teamId: 't1', userId: 'u-lead1'),
      );
      expect(result.isOk, isFalse);
      expect(result.failure?.userMessage, contains('不在团队'));
      expect(fake.memberRemovals, isEmpty);
    });

    test('不可见的部门或团队在维护时被拒绝', () async {
      final fake = adminRepository();
      final controller = controllerWith(fake);
      await controller.load();
      final result = await controller.deleteDepartment(
        const DepartmentDeletion(departmentId: 'd-missing'),
      );
      expect(result.isOk, isFalse);
      expect(result.failure?.userMessage, contains('已不可用'));
      expect(result.failure?.userMessage, contains('刷新'));
      // 普通用户说法：不回显内部标识；标识只留在诊断字段。
      expect(result.failure?.userMessage, isNot(contains('d-missing')));
      expect(result.failure?.developerDetail, 'departmentId=d-missing');
      expect(fake.deletedDepartments, isEmpty);
    });
  });

  group('职位上限提交校验（管理员也不能绕过）', () {
    test('管理员与创始人不能被指定为部门负责人', () async {
      final fake = adminRepository();
      final controller = controllerWith(fake);
      await controller.load();

      for (final leaderId in <String>['u-admin', 'u-founder']) {
        final create = await controller.createDepartment(
          NewDepartmentDraft(name: '新部门', leaderUserId: leaderId),
        );
        expect(create.isOk, isFalse);
        expect(create.fieldErrors[OrgFieldIds.leader], contains('职位不能担任部门负责人'));

        final update = await controller.updateDepartment(
          DepartmentUpdateDraft(
            departmentId: 'd1',
            name: '研发部',
            leaderUserId: leaderId,
          ),
        );
        expect(update.isOk, isFalse);
        expect(update.fieldErrors[OrgFieldIds.leader], contains('职位不能担任部门负责人'));
      }
      expect(fake.createdDepartments, isEmpty);
      expect(fake.updatedDepartments, isEmpty);
    });

    test('部门老总不能被指定为团队负责人或团队成员', () async {
      final fake = adminRepository();
      final controller = controllerWith(fake);
      await controller.load();

      final create = await controller.createTeam(
        const NewTeamDraft(
          departmentId: 'd1',
          name: 'D 组',
          leaderUserId: 'u-head1',
        ),
      );
      expect(create.isOk, isFalse);
      expect(create.fieldErrors[OrgFieldIds.leader], contains('职位不能担任团队负责人'));

      final update = await controller.updateTeam(
        const TeamUpdateDraft(
          teamId: 't1',
          name: 'A 组',
          leaderUserId: 'u-head1',
        ),
      );
      expect(update.isOk, isFalse);
      expect(update.fieldErrors[OrgFieldIds.leader], contains('职位不能担任团队负责人'));

      final assign = await controller.assignTeamLeader(
        const LeaderAssignment(teamId: 't1', leaderUserId: 'u-head1'),
      );
      expect(assign.isOk, isFalse);
      expect(assign.fieldErrors[OrgFieldIds.leader], contains('职位不能担任团队负责人'));
      expect(assign.departmentJoins, isEmpty);

      final member = await controller.addTeamMember(
        const MemberAddition(teamId: 't1', userId: 'u-head1'),
      );
      expect(member.isOk, isFalse);
      expect(member.fieldErrors[OrgFieldIds.member], contains('职位不能加入团队'));

      expect(fake.createdTeams, isEmpty);
      expect(fake.updatedTeams, isEmpty);
      expect(fake.leaderAssignments, isEmpty);
      expect(fake.memberAdditions, isEmpty);
    });

    test('管理员与创始人不能被加入部门', () async {
      final fake = adminRepository();
      final controller = controllerWith(fake);
      await controller.load();

      for (final userId in <String>['u-admin', 'u-founder']) {
        final result = await controller.addDepartmentMember(
          DepartmentMemberAddition(departmentId: 'd1', userId: userId),
        );
        expect(result.isOk, isFalse);
        expect(result.fieldErrors[OrgFieldIds.member], contains('职位不能加入部门'));
      }
      expect(fake.departmentMemberAdditions, isEmpty);
    });

    test('较低职位可担任负责人且不改变职位或权限', () async {
      final fake = adminRepository();
      final controller = controllerWith(fake);
      await controller.load();

      final createDept = await controller.createDepartment(
        const NewDepartmentDraft(name: '新部门', leaderUserId: 'u-m1'),
      );
      expect(createDept.isOk, isTrue);
      expect(fake.createdDepartments.single.leaderUserId, 'u-m1');

      final createTeam = await controller.createTeam(
        const NewTeamDraft(
          departmentId: 'd1',
          name: 'D 组',
          leaderUserId: 'u-m2',
        ),
      );
      expect(createTeam.isOk, isTrue);
      expect(fake.createdTeams.single.leaderUserId, 'u-m2');

      final assign = await controller.assignTeamLeader(
        const LeaderAssignment(teamId: 't1', leaderUserId: 'u-m2'),
      );
      expect(assign.isOk, isTrue);
      expect(fake.leaderAssignments.single.leaderUserId, 'u-m2');

      expect(personMember1.position, OrgPosition.employee);
      expect(personMember2.position, OrgPosition.employee);
      expect(controller.policy?.canCreateDepartment, isTrue);
    });
  });

  group('维护资格在控制器层复核', () {
    test('团队长不能通过控制器删除团队', () async {
      final fake = repositoryForViewer(teamLeaderViewer);
      final controller = controllerWith(fake);
      await controller.load();

      final result = await controller.deleteTeam(
        const TeamDeletion(teamId: 't1'),
      );
      expect(result.isOk, isFalse);
      expect(result.failure?.kind, FailureKind.forbidden);
      expect(fake.deletedTeams, isEmpty);
    });

    test('部门老总可编辑本人负责部门，但不能创建、删除或编辑其他部门', () async {
      final fake = repositoryForViewer(departmentHeadViewer);
      final controller = controllerWith(fake);
      await controller.load();

      final create = await controller.createDepartment(
        const NewDepartmentDraft(name: '新部门', leaderUserId: 'u-m1'),
      );
      expect(create.isOk, isFalse);
      expect(create.failure?.kind, FailureKind.forbidden);

      final deleteOwn = await controller.deleteDepartment(
        const DepartmentDeletion(departmentId: 'd1'),
      );
      expect(deleteOwn.isOk, isFalse);
      expect(deleteOwn.failure?.kind, FailureKind.forbidden);

      final updateOther = await controller.updateDepartment(
        const DepartmentUpdateDraft(
          departmentId: 'd2',
          name: '市场部改名',
          leaderUserId: 'u-m2',
        ),
      );
      expect(updateOther.isOk, isFalse);
      expect(updateOther.failure?.kind, FailureKind.forbidden);

      final updateOwn = await controller.updateDepartment(
        const DepartmentUpdateDraft(
          departmentId: 'd1',
          name: '研发部改名',
          leaderUserId: 'u-m1',
        ),
      );
      expect(updateOwn.isOk, isTrue);
      expect(fake.updatedDepartments.single.departmentId, 'd1');
      expect(fake.updatedDepartments.single.name, '研发部改名');
      expect(fake.updatedDepartments.single.leaderUserId, 'u-m1');
      expect(
        controller.policy?.canEditDepartment(departmentD1),
        isFalse,
        reason: '负责人变更后按新事实重新判定维护范围',
      );
      expect(fake.createdDepartments, isEmpty);
      expect(fake.deletedDepartments, isEmpty);
    });
  });

  group('维护动作执行', () {
    test('成功后重新读取组织树，并给出如实说明', () async {
      final fake = adminRepository();
      final controller = controllerWith(fake);
      await controller.load();
      final result = await controller.createTeam(
        const NewTeamDraft(
          departmentId: 'd1',
          name: 'D 组',
          leaderUserId: 'u-lead2',
        ),
      );
      expect(result.isOk, isTrue);
      expect(fake.createdTeams.single.name, 'D 组');
      expect(fake.createdTeams.single.departmentId, 'd1');
      expect(fake.loadCount, 2, reason: '写入成功后必须重新读取');
      expect(controller.actionMessage, contains('D 组'));
      expect(controller.actionFailure, isNull);
      expect(
        controller.snapshot
            ?.departmentOf('d1')
            ?.teams
            .any((team) => team.name == 'D 组'),
        isTrue,
      );
    });

    test('后端拒绝时如实保留失败，不写成成功', () async {
      final fake = adminRepository()
        ..mutationError = const AppFailure(
          FailureKind.forbidden,
          message: '当前职位没有该组织维护操作的权限，服务端已拒绝。',
        );
      final controller = controllerWith(fake);
      await controller.load();
      final result = await controller.addTeamMember(
        const MemberAddition(teamId: 't1', userId: 'u-lead2'),
      );
      expect(result.isOk, isFalse);
      expect(result.failure?.kind, FailureKind.forbidden);
      expect(controller.actionMessage, isNull);
      expect(controller.actionFailure?.kind, FailureKind.forbidden);
      expect(fake.loadCount, 1, reason: '失败不应触发重新读取');
      expect(fake.memberAdditions, isEmpty);
    });

    test('后端字段级校验失败定位到字段', () async {
      final fake = adminRepository()
        ..mutationError = OrganizationFailures.fromBackendCode(
          'VALIDATION_FAILED',
          message: '负责人不属于该团队部门',
          fieldName: OrgFieldIds.leader,
        );
      final controller = controllerWith(fake);
      await controller.load();
      final result = await controller.assignTeamLeader(
        const LeaderAssignment(teamId: 't1', leaderUserId: 'u-lead2'),
      );
      expect(result.isOk, isFalse);
      expect(result.fieldErrors[OrgFieldIds.leader], '负责人不属于该团队部门');
      expect(controller.actionFailure?.code, 'VALIDATION_FAILED');
    });

    test('写入成功但重新读取失败：保留成功事实并单独提示读取失败', () async {
      final fake = adminRepository();
      final controller = controllerWith(fake);
      await controller.load();
      fake.overviewError = const AppFailure(
        FailureKind.server,
        message: '服务端处理失败',
      );
      final result = await controller.removeTeamMember(
        const MemberRemoval(teamId: 't1', userId: 'u-m1'),
      );
      expect(result.isOk, isTrue);
      expect(controller.actionMessage, isNotNull);
      expect(controller.refreshFailure?.kind, FailureKind.server);
      expect(fake.memberRemovals.single.userId, 'u-m1');
    });

    test('提交中忽略重复提交，只发起一次请求', () async {
      final fake = adminRepository()..mutationGate = Completer<void>();
      final controller = controllerWith(fake);
      await controller.load();
      final first = controller.createTeam(
        const NewTeamDraft(
          departmentId: 'd1',
          name: 'D 组',
          leaderUserId: 'u-lead2',
        ),
      );
      final second = controller.createTeam(
        const NewTeamDraft(
          departmentId: 'd1',
          name: 'E 组',
          leaderUserId: 'u-lead2',
        ),
      );
      expect(controller.isSubmitting, isTrue);
      final secondResult = await second;
      expect(secondResult.isOk, isFalse);
      expect(secondResult.failure?.kind, FailureKind.busy);
      expect(secondResult.failure?.userMessage, contains('还在进行'));
      expect(fake.calls.where((call) => call == 'createTeam').length, 1);
      fake.mutationGate!.complete();
      final firstResult = await first;
      expect(firstResult.isOk, isTrue);
      expect(fake.createdTeams.length, 1);
    });

    test('成功提示可关闭', () async {
      final fake = adminRepository();
      final controller = controllerWith(fake);
      await controller.load();
      await controller.deleteDepartment(
        const DepartmentDeletion(departmentId: 'd1'),
      );
      expect(controller.actionMessage, contains('已删除'));
      controller.clearActionFeedback();
      expect(controller.actionMessage, isNull);
      expect(controller.actionFailure, isNull);
    });

    test('删除部门成功后节点消失且选择回落', () async {
      final fake = adminRepository();
      final controller = controllerWith(fake);
      await controller.load();
      final result = await controller.deleteDepartment(
        const DepartmentDeletion(departmentId: 'd1'),
      );
      expect(result.isOk, isTrue);
      expect(controller.snapshot?.departmentOf('d1'), isNull);
      expect(controller.selection, const OrgSelection.department('d2'));
      expect(controller.selectionNotice, contains('原所选节点已不可用'));
    });
  });
}
