package com.pandora.server.services;

import org.springframework.stereotype.Component;

/**
 * 任务创建审核范围：固定按创建者当前职位判定。
 *
 * <p>部门老总、团队长与员工创建任务都需要上级审核；管理员与创始人没有更高职位，
 * 创建任务无需审核并直接进行中。这个范围<b>不是配置</b>：不存在部署期属性、运行期开关
 * 或管理入口，判定只取决于创建者提交时的当前职位。
 *
 * <p>审核范围只看职位层级，不看系统账号集合：不存在职位更高的实际账号，也不会让
 * 需要审核的任务免审，也不会生成缺审核人提示。
 *
 * <p>见 openspec/specs/backend--task/spec.md 的「审核范围按创建者当前职位判定」。
 */
@Component
public class TaskReviewPolicy {

    /**
     * 该用户创建的任务是否需要上级审核。
     *
     * <p>判据是「创建者层级低于最顶层」：部门老总、团队长与员工都低于管理员/创始人，
     * 因而都需要审核；管理员与创始人同级且没有更高职位，因而不需要审核。
     */
    public boolean requiresReview(TaskActorFacts actorFacts, long creatorId) {
        return actorFacts.levelOf(creatorId) < TaskActorFacts.LEVEL_ADMIN;
    }

    /** 仅决定审核去向，不授予写权限；调用者须先完成动作授权。 */
    public boolean requiresReview(TaskActorFacts actorFacts, long creatorId, long actorId) {
        return !isExemptActor(actorFacts, actorId) && requiresReview(actorFacts, creatorId);
    }

    public boolean isExemptActor(TaskActorFacts actorFacts, long actorId) {
        return actorId >= 0 && actorFacts.levelOf(actorId) >= TaskActorFacts.LEVEL_ADMIN;
    }
}
