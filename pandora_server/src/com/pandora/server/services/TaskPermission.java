package com.pandora.server.services;

import com.pandora.server.schema.PermissionCriterion;
import com.pandora.server.schema.PermissionOperation;
import com.pandora.server.schema.PermissionResource;
import com.pandora.server.schema.Role;
import com.pandora.server.services.PermissionEvaluator.ResourceFacts;
import com.pandora.server.services.PermissionEvaluator.UserFact;
import org.springframework.stereotype.Component;

import java.util.ArrayList;
import java.util.List;

/**
 * 任务模块的资源权限与审核资格判定。
 *
 * <p>判定走两条<b>互不替代</b>的路径：
 * <ul>
 *   <li><b>查看与增改</b>取权威矩阵「任务」两列的放行准则 —— 准则从
 *       {@code role_permission} 表读取，本类只负责把它落到任务这一种资源上；</li>
 *   <li><b>审核</b>取独立资格 —— 严格高于创建者职位。成为关联人、部门负责人或团队负责人
 *       都不授予它，一般编辑权限也不授予它。</li>
 * </ul>
 *
 * <p>把「审核」和「增改」分成两个方法而不是让审核复用增改，是因为两者的失败语义不同：
 * 一名团队长不能编辑下属创建的任务（员工与团队长用 `crt` 准则），却<em>可以</em>审核它。
 * 合并成一个「有没有权限」的布尔值，这个区别就消失了。
 *
 * <p>准则的解释放在这里而不是 {@link PermissionCriteria} 里：`crt` 对任务是「创建者」、
 * 对部门是「负责人」—— 只有任务模块知道任务的资源本身关联人是谁。
 *
 * <p><b>已知缺口</b>：`slf`（自己相关）在任务上还应包含经任务—用户关系产生的关联人；
 * 本判定只比较创建者，见 {@code QUESTIONS.md} Q-87。当前矩阵的任务看列没有 `slf`，
 * 因此暂无可见差异。
 *
 * <p>见 openspec/specs/backend--role-permission/spec.md 的权威矩阵与
 * openspec/specs/backend--task/spec.md 的审核合同。
 */
@Component
public class TaskPermission {

    private final TaskActorFacts actorFacts;
    private final PermissionCriteria criteria;

    public TaskPermission(TaskActorFacts actorFacts, PermissionCriteria criteria) {
        this.actorFacts = actorFacts;
        this.criteria = criteria;
    }

    /** 任务 看。 */
    public boolean canView(long actorId, long creatorId) {
        return allows(actorId, PermissionOperation.view, creatorId);
    }

    /** 任务 增改。删除是逻辑删除，与新增、修改同属此类。 */
    public boolean canEdit(long actorId, long creatorId) {
        return allows(actorId, PermissionOperation.edit, creatorId);
    }

    /**
     * 审核资格：操作者职位严格高于创建者职位。
     *
     * <p>刻意<b>不</b>复用 {@link #canEdit}：管理员与创始人同级，因而管理员审不了创始人
     * 创建的任务 —— 若复用完全放行的增改准则，这条资格就被绕过了。
     */
    public boolean canReview(long actorId, long creatorId) {
        return PermissionEvaluator.canAudit(fact(actorId), fact(creatorId));
    }

    /**
     * 是否存在可用的审核人。
     *
     * <p>用于「没有可用上级账号时任务保持待审核并提示原因」——
     * 判据是账号，不是职位。
     */
    public boolean hasAvailableReviewer(long creatorId) {
        return actorFacts.existsAccountStrictlyHigherThan(creatorId);
    }

    /**
     * 查看权限对应的创建者范围。
     *
     * <p>{@code null} 表示不受创建者限制；空集合表示一条也看不到。集合读取与详情
     * 判定必须同源：两处若各判一次，集合里就会出现按详情判定不该出现的条目，
     * 而规格要求两者对同一对象得出同一结论。
     *
     * <p>{@code slf} 与 {@code hie} 的关联人一侧尚未接入集合查询，见 Q-87：
     * 当前按「创建者是自己或下级」收窄。
     */
    public List<Long> visibleCreatorIds(long actorId) {
        return switch (criterion(actorId, PermissionOperation.view)) {
            case mng -> null;
            case hie -> {
                List<Long> ids = new ArrayList<>();
                ids.add(actorId);
                ids.addAll(actorFacts.userIdsStrictlyBelow(actorId));
                yield List.copyOf(ids);
            }
            case slf, crt -> List.of(actorId);
            case stp -> List.of();
        };
    }

    private boolean allows(long actorId, PermissionOperation operation, long creatorId) {
        return PermissionEvaluator.allows(
                fact(actorId), criterion(actorId, operation), ResourceFacts.ownedBy(fact(creatorId)));
    }

    private PermissionCriterion criterion(long actorId, PermissionOperation operation) {
        return criteria.criterion(actorFacts.roleOf(actorId), operation, PermissionResource.task);
    }

    private UserFact fact(long userId) {
        Role role = actorFacts.roleOf(userId);
        return new UserFact(userId, role);
    }
}
