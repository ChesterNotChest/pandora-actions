package com.pandora.server.tests;

import com.pandora.server.schema.Department;
import com.pandora.server.schema.Role;
import com.pandora.server.services.DepartmentService;
import com.pandora.server.services.OrganizationModuleFacts;
import com.pandora.server.services.PermissionEvaluator.UserFact;
import com.pandora.server.services.TeamService;
import com.pandora.server.services.TeamService.TeamFact;
import com.pandora.server.services.UserDepartmentService;
import com.pandora.server.services.UserFacts;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.util.Optional;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;

/**
 * {@link OrganizationModuleFacts} 的跨领域衔接：团队事实经 {@link TeamService}
 * 的只读事实入口取得，用户—部门归属经 {@link UserDepartmentService} 取得；
 * 不直接读对方仓储。
 */
@ExtendWith(MockitoExtension.class)
class OrganizationModuleFactsTest {

    @Mock
    private UserFacts users;

    @Mock
    private TeamService teams;

    @Mock
    private UserDepartmentService userDepartments;

    @Mock
    private DepartmentService departments;

    private OrganizationModuleFacts facts;

    @BeforeEach
    void setUp() {
        facts = new OrganizationModuleFacts(users, teams, userDepartments, departments);
    }

    @Test
    @DisplayName("用户是否存在转发到共享用户事实")
    void userExistenceUsesSharedFacts() {
        when(users.exists(5L)).thenReturn(true);
        when(users.exists(9L)).thenReturn(false);

        assertTrue(facts.userExists(5L));
        assertFalse(facts.userExists(9L));
    }

    @Test
    @DisplayName("用户职位转发到共享用户事实")
    void userRoleUsesSharedFacts() {
        when(users.findUserFact(5L)).thenReturn(Optional.of(new UserFact(5L, Role.DEPARTMENT_HEAD)));

        assertTrue(facts.findUserFact(5L).isPresent());
        assertEquals(Role.DEPARTMENT_HEAD, facts.findUserFact(5L).orElseThrow().role());
        assertTrue(facts.findUserFact(9L).isEmpty());
    }

    @Test
    @DisplayName("部门负责人窄事实取自部门服务，缺部门或非本人为 false")
    void departmentOwnerUsesDepartmentFact() {
        when(departments.findEnabledDepartment(100))
                .thenReturn(Optional.of(OrganizationFixtures.department(100, "研发部", 5L)));
        when(departments.findEnabledDepartment(9)).thenReturn(Optional.empty());

        assertTrue(facts.leadsDepartment(100, 5L));
        assertFalse(facts.leadsDepartment(100, 6L));
        assertFalse(facts.leadsDepartment(9, 5L));
    }

    @Test
    @DisplayName("团队存在、所属部门与负责人取自团队服务的窄事实")
    void teamFactsUseTeamServiceFact() {
        when(teams.findEnabledTeamFact(10))
                .thenReturn(Optional.of(new TeamFact(10, 100, 5L)));
        when(teams.findEnabledTeamFact(11)).thenReturn(Optional.empty());

        assertTrue(facts.teamExists(10));
        assertEquals(100, facts.departmentOfTeam(10));
        assertTrue(facts.ownsTeam(10, 5L));
        assertFalse(facts.ownsTeam(10, 6L));

        assertFalse(facts.teamExists(11));
        assertNull(facts.departmentOfTeam(11));
    }

    @Test
    @DisplayName("无效团队标识不调用团队服务，直接视为不存在")
    void invalidTeamIdIsNotQueried() {
        assertFalse(facts.teamExists(0));
        assertFalse(facts.teamExists(-1));
        assertNull(facts.departmentOfTeam(0));
        assertFalse(facts.ownsTeam(0, 5L));
        verifyNoInteractions(teams);
    }

    @Test
    @DisplayName("用户—部门归属转发到用户—部门服务的只读事实入口")
    void membershipUsesUserDepartmentService() {
        when(userDepartments.userBelongsToDepartment(5L, 100)).thenReturn(true);
        when(userDepartments.userBelongsToDepartment(9L, 100)).thenReturn(false);

        assertTrue(facts.userInDepartment(5L, 100));
        assertFalse(facts.userInDepartment(9L, 100));
    }
}
