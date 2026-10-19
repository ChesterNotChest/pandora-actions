package com.pandora.server.services;

/**
 * 任务—用户与用户—团队关系模块对「用户、团队、部门」的窄依赖。
 *
 * <p>这些事实的权威来源分别是用户、团队、部门与用户—部门模块；本接口只回答
 * 「存不存在、归谁、属哪个部门」，不复制用户资料、团队名或部门名。生产实现
 * {@link OrganizationModuleFacts} 直接读取真实模块的仓储，不再由部署配置提供事实。
 *
 * <p>职位事实不在此重复：它由用户模块的共享事实经 {@link TaskActorFacts} 提供；
 * 权限矩阵则由 {@link PermissionCriteria} 读取 {@code role_permission} 表。
 *
 * <p><b>接缝的边界</b>：本接口不读取请求上下文，也不返回用户或团队的业务字段。
 * 关联关系本身由两张关系表承载。
 *
 * <p>见 openspec/specs/backend--task-user/spec.md 与
 * openspec/specs/backend--user-team/spec.md。
 */
public interface OrganizationFacts {

    /** 该用户在用户模块中是否存在（未逻辑删除 / 未离职）。 */
    boolean userExists(long userId);

    /** 该团队在团队模块中是否存在（未逻辑删除）。 */
    boolean teamExists(int teamId);

    /**
     * 团队的所属部门标识。
     *
     * <p>团队所属部门取自团队实体的显式关联，不从负责人的用户—部门关系推导。
     * 团队不存在或未归属部门时返回 {@code null}。
     */
    Integer departmentOfTeam(int teamId);

    /** 用户是否具有指向该部门的有效用户—部门关系。 */
    boolean userInDepartment(long userId, int departmentId);

    /** 锁定并核验有效用户—部门关系，供会新增团队组织事实的写事务使用。 */
    boolean lockUserInDepartment(long userId, int departmentId);

    /** 该用户是否为该团队的负责人。成员关系不能替代负责人事实。 */
    boolean ownsTeam(int teamId, long userId);
}
