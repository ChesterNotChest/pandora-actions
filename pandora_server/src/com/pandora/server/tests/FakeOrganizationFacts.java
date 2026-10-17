package com.pandora.server.tests;

import com.pandora.server.services.OrganizationFacts;

import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;

/**
 * 组织事实的内存替身：用户、团队、用户—部门归属与职位分组都由测试直接登记。
 *
 * <p>它替代的是尚未实现的用户、团队、部门与用户—部门模块。真实实现落地后，
 * 这些事实来自各模块的服务层；替身只让上层测试能用「一个老总」「团队属于部门 100」
 * 这样的说法表达场景，不携带任何业务规则。
 */
final class FakeOrganizationFacts implements OrganizationFacts {

    private final Set<Long> users = new LinkedHashSet<>();
    private final Map<Long, List<Long>> userDepartments = new LinkedHashMap<>();
    private final Map<Long, TeamSpec> teams = new LinkedHashMap<>();
    private final Map<Long, Position> positions = new LinkedHashMap<>();

    FakeOrganizationFacts user(long userId) {
        users.add(userId);
        return this;
    }

    FakeOrganizationFacts memberOfDepartment(long userId, long departmentId) {
        users.add(userId);
        userDepartments.computeIfAbsent(userId, key -> new java.util.ArrayList<>()).add(departmentId);
        return this;
    }

    FakeOrganizationFacts team(long teamId, long ownerId, Long departmentId) {
        teams.put(teamId, new TeamSpec(ownerId, departmentId));
        return this;
    }

    FakeOrganizationFacts position(long userId, Position position) {
        users.add(userId);
        positions.put(userId, position);
        return this;
    }

    @Override
    public boolean userExists(long userId) {
        return users.contains(userId);
    }

    @Override
    public boolean teamExists(long teamId) {
        return teams.containsKey(teamId);
    }

    @Override
    public Long departmentOfTeam(long teamId) {
        TeamSpec team = teams.get(teamId);
        return team == null ? null : team.departmentId;
    }

    @Override
    public boolean userInDepartment(long userId, long departmentId) {
        return userDepartments.getOrDefault(userId, List.of()).contains(departmentId);
    }

    @Override
    public boolean ownsTeam(long teamId, long userId) {
        TeamSpec team = teams.get(teamId);
        return team != null && team.ownerId == userId;
    }

    @Override
    public Position positionOf(long userId) {
        return positions.getOrDefault(userId, Position.EMPLOYEE);
    }

    private record TeamSpec(long ownerId, Long departmentId) {
    }
}
