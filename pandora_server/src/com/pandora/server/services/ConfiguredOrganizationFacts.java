package com.pandora.server.services;

import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.stereotype.Component;

import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Objects;

/**
 * {@link OrganizationFacts} 的临时实现：用户、团队与用户—部门归属来自部署配置。
 *
 * <h2>⚠️ 临时实现 —— 替换前不得进入 master</h2>
 *
 * <p>本类存在的唯一理由是用户、团队、部门与用户—部门模块尚未实现。
 * <b>其中没有任何一项是需求的权威来源</b>，权威来源是那四份规格。配置写错时，
 * 越权可能被放行或被误拒 —— 这正是它必须被替换、而不是被当成真实组织数据的原因。
 *
 * <p>替换方式：本类实现改为注入各模块的服务层实现，接口与调用方都不动。
 * 职位层级不在此配置：它沿用 {@code TaskActorFacts} 的单一来源，本类只做转发。
 *
 * <p>配置形如：
 * <pre>
 * pandora:
 *   organization:
 *     users: [1, 2, 3]
 *     user-departments:
 *       1: [100]
 *     teams:
 *       10: { owner-id: 3, department-id: 100 }
 * </pre>
 *
 * <p>另见根目录 {@code QUESTIONS.md} 中关于该接缝的登记条目。
 */
@Component
@ConfigurationProperties(prefix = "pandora.organization")
public class ConfiguredOrganizationFacts implements OrganizationFacts {

    /** 已存在的用户标识。不在其中的标识视为不存在。 */
    private List<Long> users = new ArrayList<>();

    /** 用户标识 → 其具有的用户—部门关系。 */
    private Map<Long, List<Long>> userDepartments = new LinkedHashMap<>();

    /** 团队标识 → 负责人与所属部门。 */
    private Map<Long, Team> teams = new LinkedHashMap<>();

    /** 职位事实的单一来源。由 Spring 注入；测试可直接调用 setter。 */
    private TaskActorFacts actorFacts;

    public List<Long> getUsers() {
        return users;
    }

    public void setUsers(List<Long> users) {
        this.users = users == null ? new ArrayList<>() : users;
    }

    public Map<Long, List<Long>> getUserDepartments() {
        return userDepartments;
    }

    public void setUserDepartments(Map<Long, List<Long>> userDepartments) {
        this.userDepartments = userDepartments == null ? new LinkedHashMap<>() : userDepartments;
    }

    public Map<Long, Team> getTeams() {
        return teams;
    }

    public void setTeams(Map<Long, Team> teams) {
        this.teams = teams == null ? new LinkedHashMap<>() : teams;
    }

    @Autowired
    public void setActorFacts(TaskActorFacts actorFacts) {
        this.actorFacts = actorFacts;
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
        Team team = teams.get(teamId);
        return team == null ? null : team.getDepartmentId();
    }

    @Override
    public boolean userInDepartment(long userId, long departmentId) {
        return userDepartments.getOrDefault(userId, List.of()).contains(departmentId);
    }

    @Override
    public boolean ownsTeam(long teamId, long userId) {
        Team team = teams.get(teamId);
        return team != null && Objects.equals(team.getOwnerId(), userId);
    }

    @Override
    public Position positionOf(long userId) {
        if (actorFacts == null) {
            // 缺少职位来源时按员工处理：认不出来的人不应比员工更宽。
            return Position.EMPLOYEE;
        }
        int level = actorFacts.levelOf(userId);
        if (level >= TaskActorFacts.LEVEL_ADMIN) {
            return Position.ADMIN;
        }
        if (level >= TaskActorFacts.LEVEL_DEPARTMENT_HEAD) {
            return Position.DEPARTMENT_HEAD;
        }
        if (level >= TaskActorFacts.LEVEL_TEAM_LEAD) {
            return Position.TEAM_LEAD;
        }
        return Position.EMPLOYEE;
    }

    /** 一条团队的配置：负责人标识与所属部门标识。 */
    public static class Team {

        private Long ownerId;
        private Long departmentId;

        public Long getOwnerId() {
            return ownerId;
        }

        public void setOwnerId(Long ownerId) {
            this.ownerId = ownerId;
        }

        public Long getDepartmentId() {
            return departmentId;
        }

        public void setDepartmentId(Long departmentId) {
            this.departmentId = departmentId;
        }
    }
}
