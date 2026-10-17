package com.pandora.server.services;

import com.pandora.server.schema.Role;

import java.util.List;

/**
 * 任务与关系模块对「操作者是谁、职位多高」的全部依赖，收成这一个接缝。
 *
 * <h2>⚠️ 这是一个临时接缝，不是最终设计</h2>
 *
 * <p>职位的权威来源是 {@code backend--user}（职位集合与人员）。该模块<b>尚未实现</b>，
 * 而任务与关系模块无法在没有身份与职位的情况下判定权限、审核资格与组织范围 ——
 * 因此这里先立一道缝，由 {@link ConfiguredTaskActorFacts} 暂以部署配置实现。
 *
 * <p><b>矩阵不在本接口里。</b>「职位 × 资源 × 操作 → 放行准则」来自
 * {@code role_permission} 表，经 {@link PermissionCriteria} 读取；本接口只回答
 * 「这个人是什么职位」。把矩阵搬进来就等于又抄一份，矩阵一改就会漂移。
 *
 * <p>它们落地后，本接口的<b>实现</b>改为调用用户模块的服务层实现即可，调用方不动。
 *
 * <p><b>接缝的边界</b>：本接口不读取请求上下文。当前操作者由控制层从请求中取出后
 * 作为参数传入 —— 服务层不感知 HTTP。
 *
 * <p>见 openspec/changes/archive/2026-10-17-implement-task-user-and-user-team/design.md
 * 决策 D2、{@code QUESTIONS.md} Q-78 与 Q-91。
 */
public interface TaskActorFacts {

    /** 员工。层级最低。 */
    int LEVEL_EMPLOYEE = 0;

    /** 团队长。 */
    int LEVEL_TEAM_LEAD = 1;

    /** 部门老总。 */
    int LEVEL_DEPARTMENT_HEAD = 2;

    /** 管理员与创始人 —— 二者同级，且没有更高职位。 */
    int LEVEL_ADMIN = 3;

    /**
     * 用户的职位。
     *
     * <p>未登记的用户按员工处理 —— 认不出来的人不应比员工更宽。
     */
    Role roleOf(long userId);

    /**
     * 用户的职位层级值，越大越高：
     * 「管理员 = 创始人(3) &gt; 部门老总(2) &gt; 团队长(1) &gt; 员工(0)」。
     *
     * <p>暴露层级值而不是只暴露比较结果，是因为「审核起始层」是一条集中配置：
     * 它需要拿一个<em>配置里的层级</em>与<em>具体用户的层级</em>相比，
     * 而配置里的那一端没有对应的用户可以用来调 {@link #isStrictlyHigher}。
     */
    int levelOf(long userId);

    /**
     * 操作者的职位是否<b>严格高于</b>另一用户。
     *
     * <p>审核资格的唯一判据：本人、同级与下级一律不合格。成为关联人、部门负责人
     * 或团队负责人都不改变这个结论。层级为
     * 「管理员 = 创始人 &gt; 部门老总 &gt; 团队长 &gt; 员工」。
     */
    boolean isStrictlyHigher(long actorUserId, long otherUserId);

    /**
     * 系统中是否存在职位严格高于给定用户的可审核账号。
     *
     * <p>用于规格的「没有可用上级时任务保持待审核并明确提示原因，不自动通过」。
     * 判据是<b>是否存在这样的账号</b>，不是「是否存在这样的职位」——
     * 一个职位再高，没有人担任也审不了。
     */
    boolean existsAccountStrictlyHigherThan(long userId);

    /**
     * 职位严格低于给定用户的用户标识。
     *
     * <p>用于把「自己或下级」的可见范围落到数据库查询上。判据与
     * {@link #isStrictlyHigher} 必须一致：两处若各判一次，集合里会出现按详情判定
     * 不该出现的条目 —— 而规格要求集合与详情对同一对象得出同一结论。
     */
    List<Long> userIdsStrictlyBelow(long userId);
}
