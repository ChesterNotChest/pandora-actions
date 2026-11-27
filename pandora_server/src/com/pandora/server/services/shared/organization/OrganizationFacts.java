package com.pandora.server.services.shared.organization;

import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;

import java.util.Optional;
import com.pandora.server.services.RolePermissionModule.PermissionCriteria;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.schema.Team;

/**
 * 任务—用户与组织关系模块对「用户、团队、部门」的窄依赖。
 *
 * <p>这些事实的权威来源分别是用户、团队、部门与用户—部门模块；本接口只回答
 * 「存不存在、是谁、归谁、属哪个部门」，不复制用户资料、团队名或部门名。生产实现
 * {@link OrganizationModuleFacts} 经各模块公开事实入口取值，不再由部署配置提供事实。
 *
 * <p>用户职位经共享用户事实取得，只用于组织层级上限校验；权限矩阵仍由
 * {@link PermissionCriteria} 读取 {@code role_permission} 表，组织归属不替代矩阵。
 *
 * <p><b>接缝的边界</b>：本接口不读取请求上下文，也不返回用户或团队的业务字段。
 * 关联关系本身由两张关系表承载。
 *
 * <p>见 openspec/specs/backend--task-user/spec.md 与
 * openspec/specs/backend--user-team/spec.md。
 */
public interface OrganizationFacts {

    /**
     * 团队当前定位事实：仍有效、所属部门与当前负责人。
     *
     * <p>只为“先锁后读”的写入路径服务。生产实现必须用标量查询取得，不能把
     * Team 实体带进持久化上下文；否则等待部门锁期间提交的负责人变更会被
     * JPA 一级缓存挡住，锁后授权仍按旧负责人放行。
     */
    record TeamLocation(int teamId, Integer departmentId, Long leaderId) {
    }

    /** 该用户在用户模块中是否存在（未逻辑删除 / 未离职）。 */
    boolean userExists(long userId);

    /** 有效用户及其职位；用户不存在或已离职时为空。 */
    Optional<UserFact> findUserFact(long userId);

    /** 该团队在团队模块中是否存在（未逻辑删除）。 */
    boolean teamExists(int teamId);

    /**
     * 团队的所属部门标识。
     *
     * <p>团队所属部门取自团队实体的显式关联，不从负责人的用户—部门关系推导。
     * 团队不存在或未归属部门时返回 {@code null}。
     */
    Integer departmentOfTeam(int teamId);

    /**
     * 以当前定位事实读取仍有效的团队，不要求调用方已持有任何锁。
     *
     * <p>默认实现由已有的存在性与部门事实组合，供内存替身保持兼容；生产实现必须
     * 覆盖为单条标量查询，避免在部门锁之前载入 Team 实体。锁后再次调用它可确认
     * 团队仍有效且所属部门未变，并取得当前负责人。
     */
    default Optional<TeamLocation> teamLocation(int teamId) {
        if (teamId <= 0 || !teamExists(teamId)) {
            return Optional.empty();
        }
        return Optional.of(new TeamLocation(teamId, departmentOfTeam(teamId), null));
    }

    /** 用户是否具有指向该部门的有效用户—部门关系。 */
    boolean userInDepartment(long userId, int departmentId);

    /** 该用户是否为该部门的负责人。负责人事实只用于组织范围，不改变权限矩阵。 */
    boolean leadsDepartment(int departmentId, long userId);

    /** 该用户是否为该团队的负责人。成员关系不能替代负责人事实。 */
    boolean ownsTeam(int teamId, long userId);

    /** 该用户是否为团队所属部门的负责人；团队未归属部门时为 {@code false}。 */
    default boolean leadsDepartmentOfTeam(int teamId, long userId) {
        Integer departmentId = departmentOfTeam(teamId);
        return departmentId != null && leadsDepartment(departmentId, userId);
    }
}
