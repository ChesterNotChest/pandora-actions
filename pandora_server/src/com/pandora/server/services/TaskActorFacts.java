package com.pandora.server.services;

import java.util.List;

/**
 * 任务模块对「操作者是谁、职位多高」的全部依赖，收成这一个接缝。
 *
 * <h2>⚠️ 这是一个临时接缝，不是最终设计</h2>
 *
 * <p>职位的权威来源是 {@code backend--user}（职位集合与人员），权限矩阵与审核资格的
 * 权威来源是 {@code backend--role-permission}。两者<b>尚未实现</b>，而任务模块无法在
 * 没有它们的情况下判定增改权限与审核资格 —— 因此这里先立一道缝，由
 * {@link ConfiguredTaskActorFacts} 暂以部署配置实现。
 *
 * <p>它们落地后，本接口的<b>实现</b>改为调用其服务层实现即可（把准则的来源从内置表
 * 换成「职位名 — 权限实体名」的配置读取），任务模块的对外行为不变。
 *
 * <p><b>接缝的边界</b>：本接口不读取请求上下文。当前操作者由控制层从请求中取出后
 * 作为参数传入 —— 服务层不感知 HTTP。
 *
 * <p>见 openspec/changes/implement-task-module/design.md 决策 D4/D5，以及根目录
 * {@code QUESTIONS.md} 中关于该接缝的登记条目。
 */
public interface TaskActorFacts {

    /**
     * 放行准则。取值与语义来自 {@code backend--role-permission} 的权限实体前缀。
     *
     * <p>准则的<b>解释</b>属于调用方：`crt` 对任务是「创建者」，对部门是「负责人」——
     * 只有任务模块知道任务的资源本身关联人是谁。故本接口给准则，不给结论。
     */
    enum Grant {

        /** 完全放行。 */
        MNG,

        /** 自己或下级相关。用户没有下级时等价于 {@link #SLF}。 */
        HIE,

        /** 自己相关（含多对多关联与资源本身关联人）。 */
        SLF,

        /** 仅资源本身关联人：任务为创建者。 */
        CRT,

        /** 拦截。 */
        STP
    }

    /** 操作类别。删除属逻辑删除，归入 {@link #EDIT}。 */
    enum Operation {
        VIEW,
        EDIT
    }

    /** 员工。层级最低。 */
    int LEVEL_EMPLOYEE = 0;

    /** 团队长。 */
    int LEVEL_TEAM_LEAD = 1;

    /** 部门老总。 */
    int LEVEL_DEPARTMENT_HEAD = 2;

    /** 管理员与创始人 —— 二者同级，且没有更高职位。 */
    int LEVEL_ADMIN = 3;

    /**
     * 用户的职位层级值，越大越高：
     * 「管理员 = 创始人(3) &gt; 部门老总(2) &gt; 团队长(1) &gt; 员工(0)」。
     *
     * <p>暴露层级值而不是只暴露比较结果，是因为「审核起始层」是一条集中配置：
     * 它需要拿一个<em>配置里的层级</em>与<em>具体用户的层级</em>相比，
     * 而配置里的那一端没有对应的用户可以用来调 {@link #isStrictlyHigher}。
     *
     * <p>未登记的用户按员工层处理 —— 认不出来的人不应比员工更宽。
     */
    int levelOf(long userId);

    /**
     * 给定用户对任务资源、给定操作类别的放行准则。
     *
     * <p>判据是「职位 × 任务 × 操作」的矩阵格。未知用户按最低职位处理 ——
     * 认不出来的人不应比员工更宽。
     */
    Grant grantFor(long userId, Operation operation);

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
