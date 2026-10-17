package com.pandora.server.services;

/**
 * 关系模块对「用户、团队、部门」的全部依赖，收成这一个接缝。
 *
 * <h2>⚠️ 这是一个临时接缝，不是最终设计</h2>
 *
 * <p>用户、团队、部门与用户—部门的权威来源是 {@code backend--user}、
 * {@code backend--team}、{@code backend--department} 与 {@code backend--user-department}。
 * 四者<b>尚未实现</b>，而 {@code backend--task-user} 与 {@code backend--user-team}
 * 必须核验「两端存在」「团队负责人是谁」「成员是否归属团队所属部门」——
 * 因此这里先立一道缝，由 {@link ConfiguredOrganizationFacts} 暂以部署配置实现。
 *
 * <p>它们落地后，本接口的<b>实现</b>改为调用各模块的服务层实现即可，关系模块的
 * 对外行为不变。职位层级继续以 {@code TaskActorFacts} 为唯一来源，本接口只转发，
 * 不复制第二份职位表。
 *
 * <p><b>接缝的边界</b>：本接口不读取请求上下文，也不返回用户或团队的业务字段；
 * 它只回答「存不存在、归谁、属哪个部门」。关联关系本身由两张关系表承载。
 *
 * <p>见 openspec/changes/implement-task-user-and-user-team/design.md 决策 D2，
 * 以及根目录 {@code QUESTIONS.md} 中关于该接缝的登记条目。
 */
public interface OrganizationFacts {

    /** 组织维护用的职位分组。管理员与创始人同组，两者都保留全局组织维护能力。 */
    enum Position {

        /** 员工：没有任何组织维护能力。 */
        EMPLOYEE,

        /** 团队长：只能维护本人负责团队的成员。 */
        TEAM_LEAD,

        /** 部门老总：维护下属团队及负责人，不直接维护普通成员。 */
        DEPARTMENT_HEAD,

        /** 管理员与创始人：全局组织维护能力。 */
        ADMIN
    }

    /** 该用户在用户模块中是否存在（未逻辑删除）。 */
    boolean userExists(long userId);

    /** 该团队在团队模块中是否存在（未逻辑删除）。 */
    boolean teamExists(long teamId);

    /**
     * 团队的所属部门标识。
     *
     * <p>团队所属部门取自团队实体的显式关联，不从负责人的用户—部门关系推导。
     * 团队不存在或未归属部门时返回 {@code null}。
     */
    Long departmentOfTeam(long teamId);

    /** 用户是否具有指向该部门的用户—部门关系。 */
    boolean userInDepartment(long userId, long departmentId);

    /** 该用户是否为该团队的负责人。成员关系不能替代负责人事实。 */
    boolean ownsTeam(long teamId, long userId);

    /**
     * 用户的职位分组。
     *
     * <p>未登记的用户按员工处理 —— 认不出来的人不应比员工更宽。
     */
    Position positionOf(long userId);
}
