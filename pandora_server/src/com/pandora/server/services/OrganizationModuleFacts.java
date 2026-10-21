package com.pandora.server.services;

import com.pandora.server.schema.Department;
import com.pandora.server.services.PermissionEvaluator.UserFact;
import com.pandora.server.services.TeamService.TeamFact;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

import java.util.Optional;

/**
 * {@link OrganizationFacts} 的生产实现：经用户、团队、部门与用户—部门模块的公开事实入口取值。
 *
 * <p>本类不直接读团队、部门或用户—部门仓储 —— 跨领域调用走对方模块的服务层事实入口。
 * 它只回答「存不存在、归谁、属哪个部门」，不复制用户资料、团队名或可写实体。
 *
 * <ul>
 *   <li>用户是否存在以共享用户事实 {@link UserFacts#exists(Long)} 为准；
 *       已离职用户不是可引用的有效用户。</li>
 *   <li>团队存在性、所属部门与负责人取自 {@link TeamService#findEnabledTeamFact(Integer)}；
 *       只认有效团队。</li>
 *   <li>用户—部门归属取自 {@link UserDepartmentService#userBelongsToDepartment(Long, Integer)}，
 *       不自动补建、不从负责人身份反推。</li>
 *   <li>用户职位取自 {@link UserFacts#findUserFact(Long)}，部门负责人取自
 *       {@link DepartmentService#findEnabledDepartment(Integer)}；两者只用于组织层级
 *       上限与范围校验，不改变权限矩阵。</li>
 * </ul>
 *
 * <p>只读事务保证一次校验内的多条事实读取看到同一数据库快照；写入路径的事务由
 * 调用方（关系模块服务）控制。
 *
 * <p>见 openspec/specs/backend--task-user/spec.md、
 * openspec/specs/backend--user-team/spec.md 与
 * {@code standard--backend-server-foundation} 的跨领域调用边界。
 */
@Component
@Transactional(readOnly = true)
public class OrganizationModuleFacts implements OrganizationFacts {

    private final UserFacts users;
    private final TeamService teams;
    private final UserDepartmentService userDepartments;
    private final DepartmentService departments;

    public OrganizationModuleFacts(UserFacts users,
                                   TeamService teams,
                                   UserDepartmentService userDepartments,
                                   DepartmentService departments) {
        this.users = users;
        this.teams = teams;
        this.userDepartments = userDepartments;
        this.departments = departments;
    }

    @Override
    public boolean userExists(long userId) {
        return users.exists(userId);
    }

    @Override
    public Optional<UserFact> findUserFact(long userId) {
        return users.findUserFact(userId);
    }

    @Override
    public boolean teamExists(int teamId) {
        return teamFact(teamId).isPresent();
    }

    @Override
    public Integer departmentOfTeam(int teamId) {
        return teamFact(teamId).map(TeamFact::deptId).orElse(null);
    }

    @Override
    public Optional<TeamLocation> teamLocation(int teamId) {
        if (teamId <= 0) {
            return Optional.empty();
        }
        // 成员维护的锁前/锁后探测都走这条标量入口；不能让 Team 实体进入一级缓存。
        return teams.findEnabledTeamLocation(teamId)
                .map(fact -> new TeamLocation(fact.teamId(), fact.deptId(), fact.leaderId()));
    }

    @Override
    public boolean userInDepartment(long userId, int departmentId) {
        return userDepartments.userBelongsToDepartment(userId, departmentId);
    }

    @Override
    public boolean leadsDepartment(int departmentId, long userId) {
        return departments.findEnabledDepartment(departmentId)
                .map(Department::getLeaderId)
                .filter(leaderId -> leaderId != null && leaderId == userId)
                .isPresent();
    }

    @Override
    public boolean ownsTeam(int teamId, long userId) {
        return teamFact(teamId)
                .map(TeamFact::leaderId)
                .filter(leaderId -> leaderId == userId)
                .isPresent();
    }

    private Optional<TeamFact> teamFact(int teamId) {
        if (teamId <= 0) {
            return Optional.empty();
        }
        return teams.findEnabledTeamFact(teamId);
    }
}
