package com.pandora.server.tests;

import com.pandora.server.services.TaskActorFacts;
import com.pandora.server.services.TaskReviewPolicy;
import org.junit.jupiter.api.Test;

import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.Mockito.*;

/** 审核范围两参入口的边界输入：未登记/非法创建者仍按最低层处理。 */
class TaskReviewPolicyLevelBoundaryTest {

    private final TaskActorFacts facts = mock(TaskActorFacts.class);
    private final TaskReviewPolicy policy = new TaskReviewPolicy();

    // 修改输入：改本方法 when(facts.levelOf(-1L)) 的编号/层级和 requiresReview(facts, -1L) 的创建者编号。
    // facts 为测试内 mock；改层级后同步改预期 true/false。
    @Test void requiresReviewTreatsUnknownCreatorAsEmployee() {
        when(facts.levelOf(-1L)).thenReturn(TaskActorFacts.LEVEL_EMPLOYEE);
        assertTrue(policy.requiresReview(facts, -1L));
    }

    // 修改输入：改本方法五组 levelOf 编号与层级，以及下方对应的 requiresReview 创建者编号。
    // 5/4/3 为需审核层级，1/2 为管理员层级；改值需同步调整 true/false 断言。
    @Test void requiresReviewAtEachKnownLevel() {
        when(facts.levelOf(5L)).thenReturn(TaskActorFacts.LEVEL_EMPLOYEE);
        when(facts.levelOf(4L)).thenReturn(TaskActorFacts.LEVEL_TEAM_LEAD);
        when(facts.levelOf(3L)).thenReturn(TaskActorFacts.LEVEL_DEPARTMENT_HEAD);
        when(facts.levelOf(1L)).thenReturn(TaskActorFacts.LEVEL_ADMIN);
        when(facts.levelOf(2L)).thenReturn(TaskActorFacts.LEVEL_ADMIN);

        assertTrue(policy.requiresReview(facts, 5L));
        assertTrue(policy.requiresReview(facts, 4L));
        assertTrue(policy.requiresReview(facts, 3L));
        assertFalse(policy.requiresReview(facts, 1L));
        assertFalse(policy.requiresReview(facts, 2L));
    }
}
