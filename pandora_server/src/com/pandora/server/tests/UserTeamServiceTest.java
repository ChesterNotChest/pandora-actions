package com.pandora.server.tests;

import com.pandora.server.ports.UserLifecycleLockPort;
import com.pandora.server.repositories.RolePermissionRepository;
import com.pandora.server.requests.PageResult;
import com.pandora.server.requests.UserTeamRelationResponse;
import com.pandora.server.schema.PermissionCriterion;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.RolePermission;
import com.pandora.server.schema.UserTeam;
import com.pandora.server.services.ApiException;
import com.pandora.server.services.DepartmentService;
import com.pandora.server.services.ErrorCode;
import com.pandora.server.services.PermissionEvaluator.UserFact;
import com.pandora.server.services.PermissionService;
import com.pandora.server.services.UserDepartmentService;
import com.pandora.server.services.UserTeamPermission;
import com.pandora.server.services.UserTeamService;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.mockito.InOrder;

import java.util.List;
import java.util.Optional;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.anyInt;
import static org.mockito.ArgumentMatchers.anyLong;
import static org.mockito.Mockito.inOrder;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

/**
 * 用户—团队关系的服务层行为：维护资格、部门一致性、双向读取、新增幂等与移除物理删除。
 *
 * <p>组织事实（用户、团队、负责人、部门归属）由 {@link FakeOrganizationFacts} 提供；
 * 生产实现读取真实用户、团队与用户—部门模块。这里的判定证明的是<b>服务层规则</b>，
 * 真实组织数据下的端到端结果由组织模块的数据库集成测试覆盖。
 */
class UserTeamServiceTest {

    private static final int 本部门 = 100;
    private static final int 其他部门 = 200;

    private final TaskFixture fixture = new TaskFixture();
    private final FakeUserTeamRepository repository = new FakeUserTeamRepository();
    private final UserDepartmentService userDepartments = mock(UserDepartmentService.class);
    private final UserTeamPermission teamPermission;
    private final DepartmentService departments = mock(DepartmentService.class);
    private final UserLifecycleLockPort userLifecycleLock = mock(UserLifecycleLockPort.class);
    private final UserTeamService service;

    UserTeamServiceTest() {
        fixture.organization
                .department(本部门, TaskFixture.老总)
                .department(其他部门, 7L)
                .memberOfDepartment(TaskFixture.员工, 本部门)
                .memberOfDepartment(6L, 本部门)
                .memberOfDepartment(7L, 本部门)
                .memberOfDepartment(8L, 其他部门)
                .team(10, TaskFixture.队长, 本部门)
                .team(20, 7L, 本部门)
                .team(30, TaskFixture.队长, 其他部门)
                .team(40, TaskFixture.队长, null);
        when(userDepartments.lockActiveMembership(anyLong(), anyInt())).thenReturn(true);
        teamPermission = new UserTeamPermission(
                fixture.actors, fixture.criteria, fixture.organization);
        service = serviceWithPermissions(teamViewPermission(PermissionCriterion.mng));
    }

    private UserTeamService serviceWithPermissions(PermissionService permissions) {
        return new UserTeamService(repository, fixture.organization, teamPermission,
                departments, userDepartments, permissions, userLifecycleLock);
    }

    private static PermissionService teamViewPermission(PermissionCriterion criterion) {
        RolePermissionRepository matrix = new RolePermissionRepository() {
            @Override
            public Optional<RolePermission> findActive(Role role, String operation, String resource) {
                if ("view".equals(operation) && "team".equals(resource)) {
                    return Optional.of(OrganizationFixtures.config(
                            role, criterion.name() + ":view:team"));
                }
                return Optional.empty();
            }

            @Override
            public int insertIfAbsent(String role, String entity, String operation, String resource) {
                return 0;
            }
        };
        return new PermissionService(matrix, id -> 0L, new com.pandora.server.ports.UserFactsPort() {
            @Override
            public Optional<UserFact> find(long id) {
                return Optional.empty();
            }

            @Override
            public java.util.Set<Long> idsWithRoles(java.util.Set<Role> roles) {
                return java.util.Set.of();
            }
        });
    }

    private static UserFact actor(long id, Role role) {
        return new UserFact(id, role);
    }

    // ── 维护资格 ─────────────────────────────────────────────────

    @Test
    void auditDistinguishesFirstAddReplayAndDisabledRestore() {
        var audit = mock(com.pandora.server.services.AdminAuditRecorder.class,
                org.mockito.Mockito.CALLS_REAL_METHODS);
        var audited = new UserTeamService(repository, fixture.organization, teamPermission,
                departments, userDepartments, teamViewPermission(PermissionCriterion.mng),
                userLifecycleLock, audit);
        audited.addMember(TaskFixture.队长, 10, TaskFixture.员工);
        audited.addMember(TaskFixture.队长, 10, TaskFixture.员工);
        repository.disableActiveByUserId(TaskFixture.员工);
        audited.addMember(TaskFixture.队长, 10, TaskFixture.员工);
        var before = org.mockito.ArgumentCaptor.forClass(com.pandora.server.services.AuditSnapshot.class);
        var after = org.mockito.ArgumentCaptor.forClass(com.pandora.server.services.AuditSnapshot.class);
        org.mockito.Mockito.verify(audit, org.mockito.Mockito.times(3)).record(
                org.mockito.ArgumentMatchers.anyLong(),
                org.mockito.ArgumentMatchers.eq(com.pandora.server.schema.AuditAction.TEAM_MEMBER_ADD),
                org.mockito.ArgumentMatchers.any(), org.mockito.ArgumentMatchers.any(),
                org.mockito.ArgumentMatchers.any(), org.mockito.ArgumentMatchers.any(),
                before.capture(), after.capture());
        assertEquals(List.of(false, true, false), before.getAllValues().stream()
                .map(snapshot -> snapshot.values().get("selected")).toList());
        assertTrue(after.getAllValues().stream().allMatch(snapshot -> Boolean.TRUE.equals(snapshot.values().get("selected"))));
    }

    @Test
    @DisplayName("团队长可维护本人负责团队的成员")
    void teamLeadMaintainsOwnTeam() {
        UserTeamRelationResponse added = service.addMember(
                TaskFixture.队长, 10, TaskFixture.员工);

        assertEquals(TaskFixture.员工, added.userId());
        assertEquals(10, added.teamId());
        assertTrue(enabled(10, TaskFixture.员工));
    }

    @Test
    @DisplayName("新增成员：先锁目标用户，再读取团队并锁部门")
    void addMemberLocksTargetUserBeforeDepartment() {
        service.addMember(TaskFixture.队长, 10, TaskFixture.员工);

        InOrder order = inOrder(userLifecycleLock, departments);
        order.verify(userLifecycleLock).lock(TaskFixture.员工);
        order.verify(departments).lockEnabledDepartment(本部门);
    }

    @Test
    @DisplayName("团队长不能维护其他负责人所负责的团队，即使同部门")
    void teamLeadCannotMaintainAnotherTeam() {
        ApiException failure = assertThrows(ApiException.class, () ->
                service.addMember(TaskFixture.队长, 20, TaskFixture.员工));

        assertEquals(ErrorCode.FORBIDDEN, failure.getCode());
        assertTrue(repository.all().isEmpty());
    }

    @Test
    @DisplayName("部门老总能维护本人负责部门内的普通成员")
    void departmentHeadMaintainsOrdinaryMembersInOwnDepartment() {
        service.addMember(TaskFixture.老总, 10, TaskFixture.员工);

        assertTrue(enabled(10, TaskFixture.员工));
    }

    @Test
    @DisplayName("部门老总不能维护其他部门团队的成员")
    void departmentHeadCannotMaintainOtherDepartment() {
        ApiException failure = assertThrows(ApiException.class, () ->
                service.addMember(TaskFixture.老总, 30, TaskFixture.员工));

        assertEquals(ErrorCode.FORBIDDEN, failure.getCode());
        assertTrue(repository.all().isEmpty());
    }

    @Test
    @DisplayName("员工不能维护成员关系")
    void employeeCannotMaintainMembers() {
        ApiException failure = assertThrows(ApiException.class, () ->
                service.addMember(TaskFixture.员工, 10, 6L));

        assertEquals(ErrorCode.FORBIDDEN, failure.getCode());
    }

    @Test
    @DisplayName("团队成员职位上限为团队长：高位目标400且零写，低职位允许")
    void teamMemberPositionCeiling() {
        long[] targets = {11L, 12L, 13L, 14L, 15L};
        Role[] roles = {Role.ADMIN, Role.FOUNDER, Role.DEPARTMENT_HEAD, Role.TEAM_LEAD, Role.EMPLOYEE};
        for (int i = 0; i < targets.length; i++) {
            fixture.organization.memberOfDepartment(targets[i], 本部门)
                    .role(targets[i], roles[i]);
        }

        for (int i = 0; i < 3; i++) {
            long targetId = targets[i];
            ApiException failure = assertThrows(ApiException.class, () ->
                    service.addMember(TaskFixture.管理员, 10, targetId));
            assertEquals(ErrorCode.VALIDATION_FAILED, failure.getCode());
            assertTrue(failure.getFields().containsKey("userId"));
            assertTrue(repository.all().isEmpty(), "层级失败不得写入");
        }

        service.addMember(TaskFixture.管理员, 10, 14L);
        service.addMember(TaskFixture.管理员, 10, 15L);
        assertTrue(enabled(10, 14L));
        assertTrue(enabled(10, 15L));
    }

    @Test
    @DisplayName("员工即使负责团队也不因组织归属获得团队长权限")
    void employeeTeamOwnerDoesNotGainTeamLeadPermission() {
        fixture.organization.team(50, TaskFixture.员工, 本部门);

        ApiException failure = assertThrows(ApiException.class, () ->
                service.addMember(TaskFixture.员工, 50, 6L));

        assertEquals(ErrorCode.FORBIDDEN, failure.getCode());
        assertTrue(repository.all().isEmpty());
    }

    @Test
    @DisplayName("部门老总能移除本人负责部门内团队的普通成员")
    void departmentHeadRemovesOrdinaryMemberInOwnDepartment() {
        service.addMember(TaskFixture.管理员, 10, TaskFixture.员工);

        service.removeMember(TaskFixture.老总, 10, TaskFixture.员工);

        assertFalse(enabled(10, TaskFixture.员工));
    }

    @Test
    @DisplayName("管理员与创始人保留全局组织维护能力")
    void adminsMaintainAnyTeam() {
        service.addMember(TaskFixture.管理员, 20, TaskFixture.员工);
        service.addMember(TaskFixture.创始人, 30, 8L);

        assertTrue(enabled(20, TaskFixture.员工));
        assertTrue(enabled(30, 8L));
    }

    // ── 存在性与部门一致性 ───────────────────────────────────────

    @Test
    @DisplayName("团队长遇不存在团队先 FORBIDDEN，不泄露 404")
    void unknownTeamIsForbiddenForTargetDependent() {
        ApiException failure = assertThrows(ApiException.class, () ->
                service.addMember(TaskFixture.队长, 99, TaskFixture.员工));

        assertEquals(ErrorCode.FORBIDDEN, failure.getCode());
    }

    @Test
    @DisplayName("管理员遇不存在团队返回 NOT_FOUND")
    void unknownTeamIsNotFoundForAdmin() {
        ApiException failure = assertThrows(ApiException.class, () ->
                service.addMember(TaskFixture.管理员, 99, TaskFixture.员工));

        assertEquals(ErrorCode.NOT_FOUND, failure.getCode());
    }

    @Test
    @DisplayName("员工基准无权时先 FORBIDDEN，不读团队")
    void employeeUnknownTeamIsForbidden() {
        ApiException failure = assertThrows(ApiException.class, () ->
                service.addMember(TaskFixture.员工, 99, 6L));

        assertEquals(ErrorCode.FORBIDDEN, failure.getCode());
    }

    @Test
    @DisplayName("移除：团队长/员工遇不存在团队先 FORBIDDEN，管理员为 NOT_FOUND")
    void removeUnknownTeamMapsByBaseAccess() {
        ApiException teamLead = assertThrows(ApiException.class, () ->
                service.removeMember(TaskFixture.队长, 99, TaskFixture.员工));
        assertEquals(ErrorCode.FORBIDDEN, teamLead.getCode());

        ApiException employee = assertThrows(ApiException.class, () ->
                service.removeMember(TaskFixture.员工, 99, 6L));
        assertEquals(ErrorCode.FORBIDDEN, employee.getCode());

        ApiException admin = assertThrows(ApiException.class, () ->
                service.removeMember(TaskFixture.管理员, 99, TaskFixture.员工));
        assertEquals(ErrorCode.NOT_FOUND, admin.getCode());
    }

    @Test
    @DisplayName("用户不存在返回 NOT_FOUND，不写入关系")
    void unknownUserIsNotFound() {
        ApiException failure = assertThrows(ApiException.class, () ->
                service.addMember(TaskFixture.队长, 10, 99L));

        assertEquals(ErrorCode.NOT_FOUND, failure.getCode());
        assertTrue(repository.all().isEmpty());
    }

    @Test
    @DisplayName("成员不归属团队所属部门时拒绝写入，不自动补建部门关系")
    void memberOutsideTeamDepartmentIsRejected() {
        when(userDepartments.lockActiveMembership(8L, 本部门)).thenReturn(false);

        ApiException failure = assertThrows(ApiException.class, () ->
                service.addMember(TaskFixture.队长, 10, 8L));

        assertEquals(ErrorCode.VALIDATION_FAILED, failure.getCode());
        assertTrue(failure.getFields().containsKey("userId"));
        assertTrue(repository.all().isEmpty());
    }

    @Test
    @DisplayName("团队未归属部门时拒绝写入，无法核验一致性就不放行")
    void teamWithoutDepartmentIsRejected() {
        ApiException failure = assertThrows(ApiException.class, () ->
                service.addMember(TaskFixture.管理员, 40, TaskFixture.员工));

        assertEquals(ErrorCode.VALIDATION_FAILED, failure.getCode());
        assertTrue(failure.getFields().containsKey("teamId"));
        assertTrue(repository.all().isEmpty());
    }

    @Test
    @DisplayName("归属多个部门的成员只要包含团队部门即可加入")
    void memberWithAnyMatchingDepartmentIsAccepted() {
        fixture.organization.memberOfDepartment(8L, 本部门);
        when(userDepartments.lockActiveMembership(8L, 本部门)).thenReturn(true);

        service.addMember(TaskFixture.队长, 10, 8L);

        assertTrue(enabled(10, 8L));
    }

    // ── 幂等 ─────────────────────────────────────────────────────

    @Test
    @DisplayName("移除历史高位成员不被新增资格检查堵住")
    void removalOfHighLevelHistoricalMemberIsNotBlocked() {
        fixture.organization.role(11L, Role.FOUNDER);
        repository.save(UserTeam.create(11L, 10));

        service.removeMember(TaskFixture.队长, 10, 11L);

        assertFalse(repository.findByUserIdAndTeamId(11L, 10).isPresent());
        assertTrue(repository.all().isEmpty());
    }

    @Test
    @DisplayName("重复新增保持成功，存储中仍只有一条关系")
    void duplicateAddIsIdempotent() {
        service.addMember(TaskFixture.队长, 10, TaskFixture.员工);
        service.addMember(TaskFixture.队长, 10, TaskFixture.员工);

        assertEquals(1, repository.all().size());
        assertTrue(enabled(10, TaskFixture.员工));
    }

    @Test
    @DisplayName("移除只物理删除目标关系，用户、团队与其它团队归属保留")
    void removalPhysicallyDeletesOnlyTargetRelation() {
        service.addMember(TaskFixture.管理员, 10, TaskFixture.员工);
        service.addMember(TaskFixture.管理员, 20, TaskFixture.员工);

        service.removeMember(TaskFixture.队长, 10, TaskFixture.员工);

        assertFalse(repository.findByUserIdAndTeamId(TaskFixture.员工, 10).isPresent());
        assertEquals(1, repository.all().size());
        assertTrue(enabled(20, TaskFixture.员工));
        assertTrue(fixture.organization.userExists(TaskFixture.员工));
        assertTrue(fixture.organization.teamExists(10));
        assertTrue(fixture.organization.teamExists(20));
    }

    @Test
    @DisplayName("重复移除同一条已删除关系返回 NOT_FOUND，不幂等成功")
    void duplicateRemoveReturnsNotFound() {
        service.addMember(TaskFixture.管理员, 10, TaskFixture.员工);
        service.removeMember(TaskFixture.队长, 10, TaskFixture.员工);

        ApiException failure = assertThrows(ApiException.class, () ->
                service.removeMember(TaskFixture.队长, 10, TaskFixture.员工));

        assertEquals(ErrorCode.NOT_FOUND, failure.getCode());
        assertFalse(repository.findByUserIdAndTeamId(TaskFixture.员工, 10).isPresent());
    }

    @Test
    @DisplayName("移除不存在的成员关系返回 NOT_FOUND")
    void removingAbsentRelationIsNotFound() {
        ApiException failure = assertThrows(ApiException.class, () ->
                service.removeMember(TaskFixture.队长, 10, 6L));

        assertEquals(ErrorCode.NOT_FOUND, failure.getCode());
        assertTrue(repository.all().isEmpty());
    }

    @Test
    @DisplayName("移除后重新添加会新建关系行，而不是复用已删除行")
    void readdingMemberCreatesNewRelationRow() {
        service.addMember(TaskFixture.队长, 10, TaskFixture.员工);
        long firstId = repository.findByUserIdAndTeamId(TaskFixture.员工, 10)
                .orElseThrow()
                .getId();

        service.removeMember(TaskFixture.队长, 10, TaskFixture.员工);
        service.addMember(TaskFixture.队长, 10, TaskFixture.员工);

        UserTeam recreated = repository.findByUserIdAndTeamId(TaskFixture.员工, 10)
                .orElseThrow();
        assertEquals(1, repository.all().size());
        assertNotEquals(firstId, recreated.getId());
        assertTrue(enabled(10, TaskFixture.员工));
    }

    @Test
    @DisplayName("历史 disabled 行视为不存在，移除返回 NOT_FOUND，新增时兼容恢复")
    void legacyDisabledRowIsTreatedAsAbsentAndRevivedByAdd() {
        UserTeam legacy = UserTeam.create(TaskFixture.员工, 10);
        legacy.disable();
        repository.save(legacy);
        long legacyId = legacy.getId();

        ApiException failure = assertThrows(ApiException.class, () ->
                service.removeMember(TaskFixture.队长, 10, TaskFixture.员工));

        assertEquals(ErrorCode.NOT_FOUND, failure.getCode());
        assertTrue(repository.findByUserIdAndTeamId(TaskFixture.员工, 10)
                .orElseThrow()
                .isDisabled());

        service.addMember(TaskFixture.队长, 10, TaskFixture.员工);

        UserTeam revived = repository.findByUserIdAndTeamId(TaskFixture.员工, 10)
                .orElseThrow();
        assertEquals(legacyId, revived.getId());
        assertFalse(revived.isDisabled());
    }

    // ── 双向读取 ─────────────────────────────────────────────────

    @Test
    @DisplayName("查看：五个职位都可双向读取有效团队关系")
    void allFiveRolesCanReadBothDirections() {
        service.addMember(TaskFixture.管理员, 10, TaskFixture.员工);
        long[] actorIds = {
                TaskFixture.管理员, TaskFixture.创始人, TaskFixture.老总,
                TaskFixture.队长, TaskFixture.员工
        };
        Role[] roles = {
                Role.ADMIN, Role.FOUNDER, Role.DEPARTMENT_HEAD,
                Role.TEAM_LEAD, Role.EMPLOYEE
        };

        for (int i = 0; i < actorIds.length; i++) {
            UserFact reader = actor(actorIds[i], roles[i]);
            assertFalse(service.membersOfTeam(reader, 10, 0, 20).items().isEmpty(),
                    roles[i] + " 应可读团队成员");
            assertFalse(service.teamsOfUser(reader, TaskFixture.员工, 0, 20).items().isEmpty(),
                    roles[i] + " 应可读用户团队");
        }
    }

    @Test
    @DisplayName("查看：矩阵 stp 时仍拒绝，不因已认证而跳过矩阵")
    void readStillRejectsWhenMatrixSaysStop() {
        UserTeamService denied = serviceWithPermissions(
                teamViewPermission(PermissionCriterion.stp));

        com.pandora.server.services.BusinessException failure =
                assertThrows(com.pandora.server.services.BusinessException.class, () ->
                        denied.membersOfTeam(actor(TaskFixture.管理员, Role.ADMIN), 10, 0, 20));

        assertEquals("FORBIDDEN", failure.code());
    }

    @Test
    @DisplayName("查看：读取不授予维护资格")
    void readDoesNotGrantWrite() {
        service.addMember(TaskFixture.管理员, 10, TaskFixture.员工);
        UserFact employee = actor(TaskFixture.员工, Role.EMPLOYEE);

        assertFalse(service.membersOfTeam(employee, 10, 0, 20).items().isEmpty());

        ApiException failure = assertThrows(ApiException.class, () ->
                service.addMember(TaskFixture.员工, 10, 6L));
        assertEquals(ErrorCode.FORBIDDEN, failure.getCode());
    }

    @Test
    @DisplayName("按团队与按用户查询得到同一关系，方向不改变归属事实")
    void queriesFromBothEndsAgree() {
        service.addMember(TaskFixture.管理员, 10, TaskFixture.员工);
        service.addMember(TaskFixture.管理员, 20, TaskFixture.员工);

        UserFact reader = actor(TaskFixture.管理员, Role.ADMIN);
        List<UserTeamRelationResponse> byTeam = service.membersOfTeam(reader, 10, 0, 20).items();
        List<UserTeamRelationResponse> byUser = service.teamsOfUser(reader, TaskFixture.员工, 0, 20).items();

        assertTrue(byTeam.contains(new UserTeamRelationResponse(TaskFixture.员工, 10)));
        assertTrue(byUser.contains(new UserTeamRelationResponse(TaskFixture.员工, 10)));
        assertTrue(byUser.contains(new UserTeamRelationResponse(TaskFixture.员工, 20)));
    }

    @Test
    @DisplayName("移除成员后两个方向都不再列出该关系")
    void removedMemberDisappearsFromBothDirections() {
        service.addMember(TaskFixture.队长, 10, TaskFixture.员工);
        service.removeMember(TaskFixture.队长, 10, TaskFixture.员工);

        UserFact reader = actor(TaskFixture.管理员, Role.ADMIN);
        assertTrue(service.membersOfTeam(reader, 10, 0, 20).items().isEmpty());
        assertTrue(service.teamsOfUser(reader, TaskFixture.员工, 0, 20).items().isEmpty());
    }

    @Test
    @DisplayName("按用户查询时用户不存在返回 NOT_FOUND")
    void teamsOfUnknownUserIsNotFound() {
        ApiException failure = assertThrows(ApiException.class, () ->
                service.teamsOfUser(actor(TaskFixture.管理员, Role.ADMIN), 99L, 0, 20));

        assertEquals(ErrorCode.NOT_FOUND, failure.getCode());
    }

    @Test
    @DisplayName("成员分页给出明确结束判据")
    void membersPagingHasExplicitEnd() {
        for (long userId = 100L; userId < 112L; userId++) {
            fixture.organization.memberOfDepartment(userId, 本部门);
            service.addMember(TaskFixture.管理员, 10, userId);
        }

        UserFact reader = actor(TaskFixture.管理员, Role.ADMIN);
        PageResult<UserTeamRelationResponse> first = service.membersOfTeam(reader, 10, 0, 10);
        PageResult<UserTeamRelationResponse> second = service.membersOfTeam(reader, 10, 1, 10);

        assertEquals(12, first.total());
        assertEquals(10, first.items().size());
        assertFalse(first.last());
        assertEquals(2, second.items().size());
        assertTrue(second.last());
    }

    @org.junit.jupiter.params.ParameterizedTest
    @org.junit.jupiter.params.provider.ValueSource(ints = {1, 2, 50, 99, 100})
    @DisplayName("成员双向分页：页大小五点均保留真实总量和结束判据")
    void bothReadDirectionsAcceptFivePointPageSizes(int size) {
        service.addMember(TaskFixture.管理员, 10, TaskFixture.员工);
        service.addMember(TaskFixture.管理员, 20, TaskFixture.员工);
        UserFact reader = actor(TaskFixture.管理员, Role.ADMIN);

        var members = service.membersOfTeam(reader, 10, 0, size);
        var teams = service.teamsOfUser(reader, TaskFixture.员工, 0, size);

        assertEquals(size, members.size());
        assertEquals(size, teams.size());
        assertEquals(1L, members.total());
        assertEquals(2L, teams.total());
        assertEquals(List.of(new UserTeamRelationResponse(TaskFixture.员工, 10)), members.items());
        assertEquals(Math.min(size, 2), teams.items().size());
        assertEquals(new UserTeamRelationResponse(TaskFixture.员工, 10), teams.items().get(0));
        assertTrue(members.last());
        assertEquals(size >= 2, teams.last());
    }

    @Test
    @DisplayName("成员双向分页：非法页码和越界页大小拒绝且不改变既有关系")
    void bothReadDirectionsRejectInvalidPaging() {
        service.addMember(TaskFixture.管理员, 10, TaskFixture.员工);
        UserFact reader = actor(TaskFixture.管理员, Role.ADMIN);
        for (int[] values : new int[][]{{-1, 20}, {0, 0}, {0, 101}}) {
            ApiException members = assertThrows(ApiException.class,
                    () -> service.membersOfTeam(reader, 10, values[0], values[1]));
            ApiException teams = assertThrows(ApiException.class,
                    () -> service.teamsOfUser(reader, TaskFixture.员工, values[0], values[1]));
            assertEquals(ErrorCode.VALIDATION_FAILED, members.getCode());
            assertEquals(ErrorCode.VALIDATION_FAILED, teams.getCode());
            String field = values[0] < 0 ? "page" : "size";
            assertTrue(members.getFields().containsKey(field));
            assertTrue(teams.getFields().containsKey(field));
        }
        assertEquals(1, repository.all().size());
        assertTrue(enabled(10, TaskFixture.员工));
    }

    private boolean enabled(int teamId, long userId) {
        UserTeam relation = repository.findByUserIdAndTeamId(userId, teamId).orElse(null);
        return relation != null && !relation.isDisabled();
    }
}
