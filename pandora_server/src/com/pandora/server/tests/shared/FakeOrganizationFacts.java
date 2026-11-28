package com.pandora.server.tests.shared;


import com.pandora.server.schema.Role;
import com.pandora.server.services.shared.organization.OrganizationFacts;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;

import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;

/**
 * 组织事实的内存替身：用户、团队、用户—部门归属由测试直接登记。
 *
 * <p>生产实现读取用户、团队与用户—部门模块的真实仓储；替身只让上层测试能用
 * 「团队属于部门 100」这样的说法表达场景，不携带任何业务规则。职位与权限矩阵
 * 不在此替身里。
 */
public final class FakeOrganizationFacts implements OrganizationFacts {

    private final Set<Long> users = new LinkedHashSet<>();
    private final Map<Long, Role> roles = new LinkedHashMap<>();
    private final Map<Long, List<Integer>> userDepartments = new LinkedHashMap<>();
    private final Map<Integer, TeamSpec> teams = new LinkedHashMap<>();
    private final Map<Integer, Long> departmentLeaders = new LinkedHashMap<>();

    public FakeOrganizationFacts user(long userId) {
        return role(userId, Role.EMPLOYEE);
    }

    public FakeOrganizationFacts role(long userId, Role role) {
        users.add(userId);
        roles.put(userId, role);
        return this;
    }

    public FakeOrganizationFacts memberOfDepartment(long userId, int departmentId) {
        users.add(userId);
        roles.putIfAbsent(userId, Role.EMPLOYEE);
        userDepartments.computeIfAbsent(userId, key -> new ArrayList<>()).add(departmentId);
        return this;
    }

    public FakeOrganizationFacts department(int departmentId, long leaderId) {
        departmentLeaders.put(departmentId, leaderId);
        return this;
    }

    public FakeOrganizationFacts team(int teamId, long ownerId, Integer departmentId) {
        teams.put(teamId, new TeamSpec(ownerId, departmentId));
        return this;
    }

    @Override
    public boolean userExists(long userId) {
        return users.contains(userId);
    }

    @Override
    public Optional<UserFact> findUserFact(long userId) {
        Role role = roles.get(userId);
        return role == null ? Optional.empty() : Optional.of(new UserFact(userId, role));
    }

    @Override
    public boolean teamExists(int teamId) {
        return teams.containsKey(teamId);
    }

    @Override
    public Integer departmentOfTeam(int teamId) {
        TeamSpec team = teams.get(teamId);
        return team == null ? null : team.departmentId;
    }

    @Override
    public boolean userInDepartment(long userId, int departmentId) {
        return userDepartments.getOrDefault(userId, List.of()).contains(departmentId);
    }

    @Override
    public boolean leadsDepartment(int departmentId, long userId) {
        Long leaderId = departmentLeaders.get(departmentId);
        return leaderId != null && leaderId == userId;
    }

    @Override
    public boolean ownsTeam(int teamId, long userId) {
        TeamSpec team = teams.get(teamId);
        return team != null && team.ownerId == userId;
    }

    private record TeamSpec(long ownerId, Integer departmentId) {
    }
}
