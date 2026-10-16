package com.pandora.server.services;

import com.pandora.server.services.TaskActorFacts.Grant;
import com.pandora.server.services.TaskActorFacts.Operation;
import org.springframework.stereotype.Component;

/**
 * 任务模块的资源权限与审核资格判定。
 *
 * <p>判定走两条<b>互不替代</b>的路径：
 * <ul>
 *   <li><b>查看与增改</b>取权威矩阵「任务」两列的放行准则；</li>
 *   <li><b>审核</b>取独立资格 —— 严格高于创建者职位。成为关联人、部门负责人或团队负责人
 *       都不授予它，一般编辑权限也不授予它。</li>
 * </ul>
 *
 * <p>把「审核」和「增改」分成两个方法而不是让审核复用增改，是因为两者的失败语义不同：
 * 一名团队长不能编辑下属创建的任务（员工与团队长用 `crt` 准则），却<em>可以</em>审核它。
 * 合并成一个「有没有权限」的布尔值，这个区别就消失了。
 *
 * <p>准则的解释放在这里而不是 {@link TaskActorFacts} 里：`crt` 对任务是「创建者」、
 * 对部门是「负责人」—— 只有任务模块知道任务的资源本身关联人是谁。
 *
 * <p>见 openspec/specs/backend--role-permission/spec.md 的权威矩阵与
 * openspec/specs/backend--task/spec.md 的审核合同。
 */
@Component
public class TaskPermission {

    private final TaskActorFacts actorFacts;

    public TaskPermission(TaskActorFacts actorFacts) {
        this.actorFacts = actorFacts;
    }

    /** 任务 看。 */
    public boolean canView(long actorId, long creatorId) {
        return allowed(actorFacts.grantFor(actorId, Operation.VIEW), actorId, creatorId);
    }

    /** 任务 增改。删除是逻辑删除，与新增、修改同属此类。 */
    public boolean canEdit(long actorId, long creatorId) {
        return allowed(actorFacts.grantFor(actorId, Operation.EDIT), actorId, creatorId);
    }

    /**
     * 审核资格：操作者职位严格高于创建者职位。
     *
     * <p>刻意<b>不</b>复用 {@link #canEdit}：管理员与创始人同级，因而管理员审不了创始人
     * 创建的任务 —— 若复用完全放行的增改准则，这条资格就被绕过了。
     */
    public boolean canReview(long actorId, long creatorId) {
        return actorFacts.isStrictlyHigher(actorId, creatorId);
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
     * 把放行准则落到任务这一种资源上。
     *
     * <p>{@code SLF}（自己相关）在任务上还应包含经任务—用户关系产生的关联人，
     * 但该关系表属 {@code backend--task-user}，本变更未实现它 ——
     * 因此当前 {@code SLF} 与 {@code CRT} 一样只认创建者。这条差距登记在
     * {@code QUESTIONS.md}，不是「已实现」。
     */
    private boolean allowed(Grant grant, long actorId, long creatorId) {
        return switch (grant) {
            case MNG -> true;
            case HIE -> isSelfOrSubordinate(actorId, creatorId);
            case SLF, CRT -> actorId == creatorId;
            case STP -> false;
        };
    }

    /** 「自己或下级」。用户没有下级时退化为「自己」，这是规格明确认可的行为。 */
    private boolean isSelfOrSubordinate(long actorId, long creatorId) {
        return actorId == creatorId || actorFacts.isStrictlyHigher(actorId, creatorId);
    }
}
