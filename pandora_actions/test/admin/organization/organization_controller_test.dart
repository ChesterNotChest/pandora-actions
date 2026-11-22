import 'package:pandora_actions/admin/features/organization/organization_placement.dart';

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
  test('组织事实与负责人调任', () async {
    final repository = PlacementRepository();
    final controller = AdminOrganizationController(repository: repository);
    addTearDown(controller.dispose);
    await controller.load();
    final person = controller.snapshot!.departmentOf('d1')!.leader!;
    final before = controller.snapshot;
    repository.failure = AppFailure.forbidden();
    final failed = await controller.placePerson(
      person,
      const OrgPlacement.departmentMember('d1'),
    );
    expect(failed.isOk, isFalse);
    expect(controller.snapshot, same(before));
    expect(
      repository.placements.single.$2.kind,
      OrgPlacementKind.departmentMember,
    );
    expect(repository.departmentMemberRemovals, isEmpty);
    expect(repository.leaderAssignments, isEmpty);
    repository.failure = null;
    expect(
      (await controller.placePerson(
        person,
        const OrgPlacement.departmentMember('d1'),
      )).isOk,
      isTrue,
    );
    expect(repository.loadCount, 2);
    final count = repository.placements.length;
    expect(
      (await controller.placePerson(
        personAdmin,
        const OrgPlacement.departmentMember('d1'),
      )).isOk,
      isFalse,
    );
    expect(repository.placements.length, count);
  });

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

    test('候选来自当前单值事实与合法调任', () async {
      final controller = controllerWith(adminRepository());
      await controller.load();
      final candidates = controller.memberCandidatesFor(teamA);
      expect(candidates.any((p) => p.id == personMember1.id), isFalse);
      expect(candidates.any((p) => p.id == personNoDepartment.id), isTrue);
      expect(candidates.any((p) => p.id == personDeptHead.id), isTrue);
      expect(candidates.any((p) => p.position.isAdminLevel), isFalse);
    });
  });

  group('组织事实与负责人调任', () {
    test('团队长改名仅限本人团队且保持任命', () async {
      final repository = repositoryForViewer(teamLeaderViewer);
      final controller = controllerWith(repository);
      await controller.load();
      expect(
        (await controller.renameTeam(
          const TeamRenameDraft(teamId: 't1', name: '改名团队'),
        )).isOk,
        isTrue,
      );
      expect(controller.snapshot!.teamOf('t1')!.name, '改名团队');
      expect(controller.snapshot!.teamOf('t1')!.departmentId, 'd1');
      expect(controller.snapshot!.teamOf('t1')!.leader, personLead1);
      expect(
        (await controller.renameTeam(
          const TeamRenameDraft(teamId: 't3', name: '越权改名'),
        )).isOk,
        isFalse,
      );
      expect(repository.updatedTeams, hasLength(1));
      expect(controller.policy!.canAssignTeamLeader(teamA), isFalse);
      expect(controller.policy!.canCreateTeamIn(departmentD1), isFalse);
    });

    test('源和目标范围共同限制，团队成员维护不能释放负责人槽', () async {
      for (final viewer in [
        adminViewer,
        founderViewer,
        departmentHeadViewer,
        teamLeaderViewer,
        employeeViewer,
      ]) {
        final repository = repositoryForViewer(viewer);
        final controller = controllerWith(repository);
        await controller.load();
        final global = viewer.position.isAdminLevel;
        final head = viewer == departmentHeadViewer;
        final lead = viewer == teamLeaderViewer;
        expect(
          controller.canPlacePerson(
            personNoDepartment,
            const OrgPlacement.teamMember('t1'),
          ),
          global || head || lead,
        );
        expect(
          controller.canPlacePerson(
            personNoDepartment,
            const OrgPlacement.teamLeader('t1'),
          ),
          global || head,
        );
        expect(
          controller.canPlacePerson(
            personOtherDept,
            const OrgPlacement.teamMember('t1'),
          ),
          global,
          reason: '不能从无源权限的部门拉人',
        );
        expect(
          controller.canPlacePerson(
            personLead1,
            const OrgPlacement.teamMember('t1'),
          ),
          global || head,
          reason: '释放源负责人槽需任免权',
        );
        expect(
          controller.canPlacePerson(
            personMember1,
            const OrgPlacement.teamRemoval('t1'),
          ),
          global || head || lead,
        );
        expect(
          controller.canPlacePerson(
            personAdmin,
            const OrgPlacement.departmentLeader('d1'),
          ),
          isFalse,
        );
        expect(
          controller.canPlacePerson(
            personFounder,
            const OrgPlacement.teamMember('t1'),
          ),
          isFalse,
        );
        expect(
          controller.snapshot!.departments,
          hasLength(2),
          reason: '可见范围不因写权限缩小',
        );
      }
    });
    test('名称修改不更换任命，旧混合载荷拒绝', () async {
      final repository = adminRepository();
      final controller = controllerWith(repository);
      await controller.load();
      expect(
        (await controller.createDepartment(
          const NewDepartmentDraft(name: '新', leaderUserId: 'u-m1'),
        )).isOk,
        isFalse,
      );
      expect(repository.createdDepartments, isEmpty);
      expect(
        (await controller.updateDepartment(
          const DepartmentUpdateDraft(departmentId: 'd1', name: '改名'),
        )).isOk,
        isTrue,
      );
      expect(controller.snapshot!.departmentOf('d1')!.leader, personDeptHead);
      expect(
        (await controller.createTeam(
          const NewTeamDraft(departmentId: 'd1', name: '新组'),
        )).isOk,
        isTrue,
      );
      expect(repository.createdTeams.single.leaderUserId, '');
    });
    test('防重复提交和后端字段拒绝均不伪装成功', () async {
      final repository = adminRepository()..mutationGate = Completer<void>();
      final controller = controllerWith(repository);
      await controller.load();
      final first = controller.placePerson(
        personNoDepartment,
        const OrgPlacement.teamMember('t1'),
      );
      expect(
        (await controller.placePerson(
          personNoDepartment,
          const OrgPlacement.teamMember('t1'),
        )).isOk,
        isFalse,
      );
      repository.mutationGate!.complete();
      expect((await first).isOk, isTrue);
      expect(repository.placements, hasLength(1));
      repository.mutationGate = null;
      repository.mutationError = AppFailure.validation(
        '目标已变更',
        fieldName: 'teamId',
      );
      final person = controller.snapshot!.personOf(personNoDepartment.id)!;
      final before = controller.snapshot;
      expect(
        (await controller.placePerson(
          person,
          const OrgPlacement.teamMember('t2'),
        )).isOk,
        isFalse,
      );
      expect(controller.snapshot, same(before));
      expect(controller.actionFailure!.kind, FailureKind.validation);
    });
  });

  test('负责人合法调任释放原槽', () async {
    final repository = adminRepository();
    final controller = controllerWith(repository);
    await controller.load();
    expect(
      (await controller.placePerson(
        personLead1,
        const OrgPlacement.teamLeader('t3'),
      )).isOk,
      isTrue,
    );
    expect(repository.placements, hasLength(1));
    expect(controller.snapshot!.teamOf('t1')!.leader, isNull);
    expect(controller.snapshot!.teamOf('t3')!.leader!.id, personLead1.id);
    expect(controller.snapshot!.personOf(personLead1.id)!.departmentId, 'd2');
  });
  test('合法移动同步部门与槽释放', () async {
    final repository = adminRepository();
    final controller = controllerWith(repository);
    await controller.load();
    expect(
      (await controller.removeTeamMember(
        const MemberRemoval(teamId: 't1', userId: 'u-m1'),
      )).isOk,
      isTrue,
    );
    final member = controller.snapshot!.personOf('u-m1')!;
    expect(member.departmentId, 'd1');
    expect(member.teamId, isNull);
    expect(repository.placements.single.$2.kind, OrgPlacementKind.teamRemoval);
    expect(
      (await controller.placePerson(member, const OrgPlacement.pool())).isOk,
      isTrue,
    );
    expect(controller.snapshot!.personOf('u-m1')!.departmentId, isNull);
    expect(repository.placements, hasLength(2));
  });
  test('归档区禁止写与顺延', () async {
    final repository = repositoryForViewer(
      adminViewer,
      departments: const [departmentD2],
    );
    final controller = controllerWith(repository);
    await controller.load();
    expect(
      controller.canPlacePerson(
        personNoDepartment,
        const OrgPlacement.departmentMember('d1'),
      ),
      isFalse,
    );
    expect(
      (await controller.updateDepartment(
        const DepartmentUpdateDraft(departmentId: 'd1', name: '旧'),
      )).isOk,
      isFalse,
    );
    expect(repository.placements, isEmpty);
  });
}

class PlacementRepository extends FakeOrganizationRepository {
  PlacementRepository() : super(overview: adminRepository().overview);
  Object? failure;
  @override
  Future<void> placePerson(String userId, OrgPlacement destination) async {
    if (failure != null) {
      placements.add((userId, destination));
      throw failure!;
    }
    await super.placePerson(userId, destination);
  }
}
