package com.pandora.server.tests;

import com.pandora.server.services.ConfiguredOrganizationFacts;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.boot.context.properties.bind.Bindable;
import org.springframework.boot.context.properties.bind.Binder;
import org.springframework.boot.context.properties.source.ConfigurationPropertySources;
import org.springframework.mock.env.MockEnvironment;

import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * {@link ConfiguredOrganizationFacts} 的配置绑定。
 *
 * <p>它验证的是「临时接缝能否按配置回答存在性、归属与负责人」这一层，
 * 不验证用户/团队/部门模块的真实行为 —— 那些模块尚未实现。
 * 职位与权限矩阵不在本类里，分别由 {@code ConfiguredTaskActorFactsTest} 与
 * {@code TaskPermissionTest} 覆盖。
 */
class ConfiguredOrganizationFactsTest {

    private final ConfiguredOrganizationFacts facts = new ConfiguredOrganizationFacts();

    @Test
    @DisplayName("未配置时一切视为不存在")
    void emptyConfigurationAnswersNothing() {
        assertFalse(facts.userExists(1L));
        assertFalse(facts.teamExists(10L));
        assertNull(facts.departmentOfTeam(10L));
        assertFalse(facts.userInDepartment(1L, 100L));
        assertFalse(facts.ownsTeam(10L, 1L));
    }

    @Test
    @DisplayName("按配置回答用户与团队事实")
    void configuredFactsAreAnswered() {
        facts.setUsers(List.of(1L, 2L));
        Map<Long, List<Long>> userDepartments = new LinkedHashMap<>();
        userDepartments.put(1L, List.of(100L, 200L));
        facts.setUserDepartments(userDepartments);

        Map<Long, ConfiguredOrganizationFacts.Team> teams = new LinkedHashMap<>();
        ConfiguredOrganizationFacts.Team team = new ConfiguredOrganizationFacts.Team();
        team.setOwnerId(2L);
        team.setDepartmentId(100L);
        teams.put(10L, team);
        facts.setTeams(teams);

        assertTrue(facts.userExists(1L));
        assertFalse(facts.userExists(9L));
        assertTrue(facts.teamExists(10L));
        assertFalse(facts.teamExists(11L));
        assertEquals(100L, facts.departmentOfTeam(10L));
        assertNull(facts.departmentOfTeam(11L));
        assertTrue(facts.userInDepartment(1L, 200L));
        assertFalse(facts.userInDepartment(1L, 300L));
        assertTrue(facts.ownsTeam(10L, 2L));
        assertFalse(facts.ownsTeam(10L, 1L));
    }

    @Test
    @DisplayName("按部署配置键绑定团队、部门与用户集合")
    void bindsConfigurationKeys() {
        MockEnvironment environment = new MockEnvironment()
                .withProperty("pandora.organization.users[0]", "1")
                .withProperty("pandora.organization.users[1]", "2")
                .withProperty("pandora.organization.user-departments[1][0]", "100")
                .withProperty("pandora.organization.teams[10].owner-id", "2")
                .withProperty("pandora.organization.teams[10].department-id", "100");

        Binder binder = new Binder(ConfigurationPropertySources.from(
                environment.getPropertySources()));
        ConfiguredOrganizationFacts bound = binder
                .bind("pandora.organization", Bindable.of(ConfiguredOrganizationFacts.class))
                .get();

        assertTrue(bound.userExists(1L));
        assertTrue(bound.userInDepartment(1L, 100L));
        assertTrue(bound.teamExists(10L));
        assertEquals(100L, bound.departmentOfTeam(10L));
        assertTrue(bound.ownsTeam(10L, 2L));
    }
}
