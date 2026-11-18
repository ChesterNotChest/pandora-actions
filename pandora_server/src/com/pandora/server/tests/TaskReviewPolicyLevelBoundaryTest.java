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

    @Test void requiresReviewTreatsUnknownCreatorAsEmployee() {
        when(facts.levelOf(-1L)).thenReturn(TaskActorFacts.LEVEL_EMPLOYEE);
        assertTrue(policy.requiresReview(facts, -1L));
    }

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
