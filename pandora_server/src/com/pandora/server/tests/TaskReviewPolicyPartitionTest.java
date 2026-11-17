package com.pandora.server.tests;

import com.pandora.server.services.TaskActorFacts;
import com.pandora.server.services.TaskReviewPolicy;
import org.junit.jupiter.api.Test;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;

class TaskReviewPolicyPartitionTest {
    private final TaskActorFacts facts = mock(TaskActorFacts.class);
    private final TaskReviewPolicy policy = new TaskReviewPolicy();

    @Test void requiresReviewForEmployeeNormal() {
        when(facts.levelOf(7L)).thenReturn(TaskActorFacts.LEVEL_EMPLOYEE);
        assertTrue(policy.requiresReview(facts, 7L));
    }

    @Test void requiresReviewBelowTopBoundary() {
        when(facts.levelOf(7L)).thenReturn(TaskActorFacts.LEVEL_DEPARTMENT_HEAD);
        assertTrue(policy.requiresReview(facts, 7L));
    }

    @Test void requiresReviewAtTopBoundary() {
        when(facts.levelOf(7L)).thenReturn(TaskActorFacts.LEVEL_ADMIN);
        assertFalse(policy.requiresReview(facts, 7L));
    }

    @Test void requiresReviewForSubordinateActorNormal() {
        when(facts.levelOf(7L)).thenReturn(TaskActorFacts.LEVEL_EMPLOYEE);
        when(facts.levelOf(8L)).thenReturn(TaskActorFacts.LEVEL_TEAM_LEAD);
        assertTrue(policy.requiresReview(facts, 7L, 8L));
    }

    @Test void requiresReviewExemptTopActorBoundary() {
        when(facts.levelOf(8L)).thenReturn(TaskActorFacts.LEVEL_ADMIN);
        assertFalse(policy.requiresReview(facts, 7L, 8L));
        verify(facts, never()).levelOf(7L);
    }

    @Test void requiresReviewNegativeActorCannotExempt() {
        when(facts.levelOf(7L)).thenReturn(TaskActorFacts.LEVEL_EMPLOYEE);
        assertTrue(policy.requiresReview(facts, 7L, -1L));
        verify(facts, never()).levelOf(-1L);
    }

    @Test void isExemptEmployeeNormal() {
        when(facts.levelOf(8L)).thenReturn(TaskActorFacts.LEVEL_EMPLOYEE);
        assertFalse(policy.isExemptActor(facts, 8L));
    }

    @Test void isExemptAtTopBoundary() {
        when(facts.levelOf(8L)).thenReturn(TaskActorFacts.LEVEL_ADMIN);
        assertTrue(policy.isExemptActor(facts, 8L));
    }

    @Test void isExemptNegativeIdentityRejected() {
        assertFalse(policy.isExemptActor(facts, -1L));
        verifyNoInteractions(facts);
    }
}
