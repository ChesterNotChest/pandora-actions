package com.pandora.server.services;

/**
 * 任务创建审核的起始职位层级。
 *
 * <p>范围是「该层及以下」：起始层取部门老总时，部门老总、团队长与员工创建任务都要审核，
 * 而管理员与创始人不审核。
 *
 * <p><b>刻意不含管理员与创始人。</b>规格写的是「管理员与创始人没有更高职位，
 * SHALL 不要求审核」—— 这不是一个可配置项。若把起始层也做成可选最高层，
 * 就等于允许配置出一套「管理员的任务等谁来审」的无解流程：没有比管理员更高的职位，
 * 那些任务会永远停在待审核。把这两个值从枚举里去掉，那种配置在类型上就不存在。
 *
 * <p>层级取值与 {@link TaskActorFacts} 的层级常量一致；比较用
 * {@link TaskActorFacts#levelOf(long)}。
 *
 * <p>见 openspec/specs/backend--task/spec.md 的「审核范围按职位起始层配置」。
 */
public enum ReviewStartLevel {

    /** 从员工层开始审核：只有员工创建的任务需要审核。 */
    EMPLOYEE(TaskActorFacts.LEVEL_EMPLOYEE),

    /** 从团队长层开始审核：团队长与员工创建的任务需要审核。 */
    TEAM_LEAD(TaskActorFacts.LEVEL_TEAM_LEAD),

    /** 从部门老总层开始审核：部门老总、团队长与员工创建的任务需要审核。默认值。 */
    DEPARTMENT_HEAD(TaskActorFacts.LEVEL_DEPARTMENT_HEAD);

    private final int level;

    ReviewStartLevel(int level) {
        this.level = level;
    }

    /** 该起始层对应的职位层级值。 */
    public int level() {
        return level;
    }
}
