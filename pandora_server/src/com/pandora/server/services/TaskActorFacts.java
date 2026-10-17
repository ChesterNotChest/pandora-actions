package com.pandora.server.services;

import com.pandora.server.schema.Role;

import java.util.List;
import java.util.Optional;
import com.pandora.server.services.PermissionEvaluator.UserFact;

/**
 * 任务与关系模块对「操作者是谁、职位多高」的全部依赖，收成这一个接缝。
 *
 * <p>职位的权威来源是 {@code backend--user}：生产实现
 * {@link UserTaskActorFacts} 读取共享 {@code UserFactsPort}，不再使用部署配置
 * 或客户端自报身份。矩阵不在本接口里 ——「职位 × 资源 × 操作 → 放行准则」来自
 * {@code role_permission} 表，经 {@link PermissionCriteria} 读取；本接口只回答
 * 「这个人是什么职位」以及由职位导出的账号范围。
 *
 * <p><b>接缝的边界</b>：本接口不读取请求上下文。当前操作者由控制层经共享
 * {@code CurrentActorPort} 解析后，把标识作为参数传入 —— 服务层不感知 HTTP。
 *
 * <p>见 openspec/specs/backend--task/spec.md 与
 * openspec/specs/backend--role-permission/spec.md。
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

    /** 有效用户的资源事实；生产实现须保留共享用户接口的缺席语义。 */
    default Optional<UserFact> findUserFact(long userId) {
        return Optional.of(new UserFact(userId, roleOf(userId)));
    }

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
