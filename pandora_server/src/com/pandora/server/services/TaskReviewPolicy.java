package com.pandora.server.services;

import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.stereotype.Component;

/**
 * 任务创建审核的范围：一个集中配置的起始职位层级。
 *
 * <p>配置项为 {@code pandora.task.review-start-level}，取值为
 * {@link ReviewStartLevel} 的名字，默认 {@code DEPARTMENT_HEAD}（部门老总）。
 *
 * <p>这是<b>部署期配置</b>：改变它影响之后创建的任务，不改写已有任务的状态，
 * 且需要重启生效。是否需要在运行期可改，登记在 {@code QUESTIONS.md}。
 *
 * <p>判定只落在服务端这一处：不用部门成员关系代替，也不由前端隐藏按钮代替 ——
 * 前者会把「谁审谁」绑到组织归属上（规格明确组织归属不替代职位层级），
 * 后者只是不显示按钮。
 *
 * <p>见 openspec/specs/backend--task/spec.md 的「审核范围按职位起始层配置」。
 */
@Component
@ConfigurationProperties(prefix = "pandora.task")
public class TaskReviewPolicy {

    private ReviewStartLevel reviewStartLevel = ReviewStartLevel.DEPARTMENT_HEAD;

    public ReviewStartLevel getReviewStartLevel() {
        return reviewStartLevel;
    }

    public void setReviewStartLevel(ReviewStartLevel reviewStartLevel) {
        this.reviewStartLevel = reviewStartLevel;
    }

    /**
     * 该职位层级创建的任务是否需要上级审核。
     *
     * <p>判据是「创建者层级 ≤ 起始层层级」。管理员与创始人的层级高于任何合法的起始层，
     * 因而恒为 {@code false} —— 不是特判出来的，是从取值范围推出来的。
     */
    public boolean requiresReview(int creatorLevel) {
        return creatorLevel <= reviewStartLevel.level();
    }

    /**
     * 该用户创建的任务是否需要上级审核。
     *
     * <p>注意这里只回答「要不要审」，不回答「有没有人审」：没有可用审核人时任务
     * 仍然保持待审核并提示原因，而不是自动通过或降级为无审核流程。
     */
    public boolean requiresReview(TaskActorFacts actorFacts, long creatorId) {
        return requiresReview(actorFacts.levelOf(creatorId));
    }
}
