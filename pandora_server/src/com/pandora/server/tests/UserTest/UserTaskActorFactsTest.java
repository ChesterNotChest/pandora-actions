package com.pandora.server.tests.UserTest;


import com.pandora.server.tests.TaskTest.FakeTaskOrganizationFacts;
import com.pandora.server.services.TaskModule.TaskReviewerResolver;
import com.pandora.server.services.TaskModule.TaskPermission;
import com.pandora.server.repositories.TaskUserRepository.TaskUserRepository;
import com.pandora.server.services.UserModule.UserFactsPort;
import com.pandora.server.tests.TaskTest.TaskPermissionTest;
import com.pandora.server.tests.RolePermissionTest.FakePermissionCriteria;
import com.pandora.server.schema.Role;
import com.pandora.server.services.RolePermissionModule.OrganizationHierarchy;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import com.pandora.server.services.UserModule.UserTaskActorFacts;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.util.LinkedHashMap;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.stream.Collectors;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;
import com.pandora.server.services.RolePermissionModule.PermissionCriteria;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.schema.Task;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.schema.TaskUser;

/**
 * 任务职位接缝的生产实现：职位来自共享用户事实，严格上下级与账号范围
 * 只由当前有效组织树导出。
 *
 * <p>权限矩阵不在这里校验 —— 它由 {@code role_permission} 表经
 * {@link com.pandora.server.services.RolePermissionModule.PermissionCriteria} 读取，由
 * {@code TaskPermissionTest} 与权限模块的矩阵测试覆盖。
 */
public class UserTaskActorFactsTest {

    private static final long 管理员 = 1L;
    private static final long 创始人 = 2L;
    private static final long 老总 = 3L;
    private static final long 队长 = 4L;
    private static final long 员工 = 5L;

    @Test
    @DisplayName("职位解析来自共享用户事实，未知用户按员工处理")
    void roleResolutionComesFromUserFacts() {
        Facts users = 默认人员();
        UserTaskActorFacts facts = new UserTaskActorFacts(users);

        assertEquals(Role.ADMIN, facts.roleOf(管理员));
        assertEquals(Role.EMPLOYEE, facts.roleOf(999L), "未登记的用户按员工处理");
    }

    @Test
    @DisplayName("离职用户不再提供有效职位事实")
    void disabledUserIsNotAValidFact() {
        Facts users = new Facts()
                .role(老总, Role.DEPARTMENT_HEAD)
                .role(队长, Role.TEAM_LEAD)
                .disable(老总);
        UserTaskActorFacts facts = new UserTaskActorFacts(users);

        assertEquals(Role.EMPLOYEE, facts.roleOf(老总), "已离职用户不比员工更宽");
        assertTrue(facts.findUserFact(老总).isEmpty(), "已离职用户不提供有效职位事实");
    }

    @Test
    @DisplayName("层级依次为管理员=创始人 > 部门老总 > 团队长 > 员工")
    void hierarchyIsOrdered() {
        UserTaskActorFacts facts = new UserTaskActorFacts(默认人员());

        assertEquals(UserTaskActorFacts.LEVEL_ADMIN, facts.levelOf(管理员));
        assertEquals(UserTaskActorFacts.LEVEL_ADMIN, facts.levelOf(创始人));
        assertEquals(UserTaskActorFacts.LEVEL_DEPARTMENT_HEAD, facts.levelOf(老总));
        assertEquals(UserTaskActorFacts.LEVEL_TEAM_LEAD, facts.levelOf(队长));
        assertEquals(UserTaskActorFacts.LEVEL_EMPLOYEE, facts.levelOf(员工));
    }

    @Test
    @DisplayName("管理员与创始人同级：互不为下级")
    void adminAndFounderArePeers() {
        UserTaskActorFacts facts = new UserTaskActorFacts(默认人员());

        assertFalse(facts.isStrictlyHigher(管理员, 创始人));
        assertFalse(facts.isStrictlyHigher(创始人, 管理员));
        assertFalse(facts.isStrictlyHigher(队长, 队长), "同级不算下级");
    }

    @Test
    @DisplayName("严格高于关系覆盖全部层级")
    void strictlyHigherFollowsHierarchy() {
        UserTaskActorFacts facts = new UserTaskActorFacts(默认人员());

        assertTrue(facts.isStrictlyHigher(老总, 队长));
        assertTrue(facts.isStrictlyHigher(队长, 员工));
        assertTrue(facts.isStrictlyHigher(创始人, 老总));
        assertFalse(facts.isStrictlyHigher(员工, 队长));
    }

    @Test
    @DisplayName("严格下级的集合与管理员的空集合一致")
    void strictlyBelowListsLowerRanks() {
        UserTaskActorFacts facts = new UserTaskActorFacts(默认人员());

        assertEquals(java.util.List.of(队长, 员工), facts.userIdsStrictlyBelow(老总));
        assertEquals(java.util.List.of(老总, 队长, 员工), facts.userIdsStrictlyBelow(管理员),
                "创始人同级，不在管理员的下级集合里");
    }

    private static Facts 默认人员() {
        return new Facts()
                .role(管理员, Role.ADMIN)
                .role(创始人, Role.FOUNDER)
                .role(老总, Role.DEPARTMENT_HEAD)
                .role(队长, Role.TEAM_LEAD)
                .role(员工, Role.EMPLOYEE)
                // 下级集合必须来自同一显式组织事实；不再依赖 default 根角色回退。
                .scope(管理员, Set.of(老总, 队长, 员工))
                .scope(创始人, Set.of(老总, 队长, 员工))
                .scope(老总, Set.of(队长, 员工))
                .scope(队长, Set.of(员工));
    }

    @Test
    @DisplayName("部门组织锚点可查看，未知人员不成为人员锚点")
    void missingResourceFactsDoNotBecomeEmployees() {
        Facts users = 默认人员().disable(员工).disable(创始人);
        UserTaskActorFacts facts = new UserTaskActorFacts(users);
        var relations = org.mockito.Mockito.mock(
                com.pandora.server.repositories.TaskUserRepository.TaskUserRepository.class);
        org.mockito.Mockito.when(relations.findByTaskIdAndDisabledFalseOrderByIdAsc(77L))
                .thenReturn(java.util.List.of(
                        com.pandora.server.schema.TaskUser.create(77L, 员工)));
        FakeTaskOrganizationFacts orgFacts = new FakeTaskOrganizationFacts()
                .person(管理员, com.pandora.server.schema.Role.ADMIN, true, null, null)
                .person(老总, com.pandora.server.schema.Role.DEPARTMENT_HEAD, true, 10, null)
                .department(10, 老总, true);
        OrganizationHierarchy hierarchy = new OrganizationHierarchy(orgFacts);
        var permission = new com.pandora.server.services.TaskModule.TaskPermission(
                orgFacts, hierarchy,
                new com.pandora.server.services.TaskModule.TaskReviewerResolver(orgFacts, hierarchy), relations,
                FakePermissionCriteria.authoritativeMatrix());

        assertTrue(facts.findUserFact(员工).isEmpty());
        var task = org.mockito.Mockito.mock(com.pandora.server.schema.Task.class);
        org.mockito.Mockito.when(task.getId()).thenReturn(77L);
        org.mockito.Mockito.when(task.getDepartmentId()).thenReturn(10);
        org.mockito.Mockito.when(task.getResponsibleUserId()).thenReturn(管理员);
        org.mockito.Mockito.when(task.getStatus()).thenReturn(com.pandora.server.schema.TaskStatus.PENDING_REVIEW);

        // 正对照：老总是任务部门的有效负责人，部门组织锚点本身即可查看。
        assertTrue(permission.canView(老总, task),
                "任务查看是人员锚点与部门组织锚点的并集，不能漏掉合法部门锚点");
        assertEquals(com.pandora.server.services.TaskModule.TaskPermission.TaskViewScope.Kind.DEPARTMENT,
                permission.viewScope(老总).kind());

        // 负对照：离职且无当前组织事实的关联人不得变成员工级人员锚点。
        assertFalse(permission.canView(员工, task),
                "未知人员不能因一条任务关联行成为有效人员锚点");
        assertFalse(permission.viewScope(老总).teamMemberIds().contains(员工),
                "失效人员不进入集合可见范围");
        assertFalse(permission.canReview(管理员, task),
                "缺席的创始人兜底事实不应退化为员工并授予审核资格");
    }

    /** 共享用户事实的最小替身：只回答有效用户的职位与按职位的账号集合。 */
    private static final class Facts implements UserFactsPort {

        private final Map<Long, Set<Long>> scopes = new LinkedHashMap<>();

        Facts scope(long actor, Set<Long> ids) { scopes.put(actor, ids); return this; }

        @Override
        public Set<Long> subordinateIds(long actor) {
            if (scopes.containsKey(actor)) return scopes.get(actor).stream()
                    .filter(id -> find(id).isPresent()).collect(Collectors.toSet());
            return UserFactsPort.super.subordinateIds(actor);
        }

        private final Map<Long, Role> roles = new LinkedHashMap<>();
        private final Set<Long> disabled = new java.util.LinkedHashSet<>();

        Facts role(long userId, Role role) {
            roles.put(userId, role);
            return this;
        }

        Facts disable(long userId) {
            disabled.add(userId);
            return this;
        }

        @Override
        public Optional<UserFact> find(long id) {
            if (disabled.contains(id)) {
                return Optional.empty();
            }
            return Optional.ofNullable(roles.get(id)).map(role -> new UserFact(id, role));
        }

        @Override
        public Set<Long> idsWithRoles(Set<Role> wanted) {
            return roles.entrySet().stream()
                    .filter(entry -> !disabled.contains(entry.getKey()))
                    .filter(entry -> wanted.contains(entry.getValue()))
                    .map(Map.Entry::getKey)
                    .collect(Collectors.toSet());
        }
    }
}
