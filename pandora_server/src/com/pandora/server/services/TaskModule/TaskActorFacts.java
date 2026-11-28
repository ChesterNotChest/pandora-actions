package com.pandora.server.services.TaskModule;
import com.pandora.server.services.RolePermissionModule.PermissionCriteria;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.services.UserModule.UserTaskActorFacts;

import com.pandora.server.services.*;




import com.pandora.server.services.UserModule.UserFactsPort;
import com.pandora.server.services.UserModule.CurrentActorPort;
import com.pandora.server.schema.Role;

import java.util.List;
import java.util.Optional;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;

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
     * <p>暴露层级值而不是只暴露比较结果，是因为审核范围要按「创建者当前职位是否低于
     * 最顶层」判定：需要拿具体用户的层级与最顶层比较，而最顶层没有对应的用户可以用来调
     * {@link #isStrictlyHigher}。
     */
    int levelOf(long userId);

    /**
     * 另一用户是否为操作者当前有效组织范围内的下级。
     *
     * <p>保留原方法名以兼容端口；同时要求较低职位与统一组织范围。
     * 本人、同级及组织范围外人员不成立，任务关联不替代此判断。
     */
    boolean isStrictlyHigher(long actorUserId, long otherUserId);

    /**
     * 给定用户当前有效下级的标识（职位与组织范围交集）。
     *
     * <p>用于把「自己或下级」的可见范围落到数据库查询上。判据与
     * {@link #isStrictlyHigher} 必须一致：两处若各判一次，集合里会出现按详情判定
     * 不该出现的条目 —— 而规格要求集合与详情对同一对象得出同一结论。
     */
    List<Long> userIdsStrictlyBelow(long userId);
}
