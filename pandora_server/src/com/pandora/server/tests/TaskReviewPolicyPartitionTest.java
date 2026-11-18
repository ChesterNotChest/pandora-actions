package com.pandora.server.tests;

import com.pandora.server.services.TaskActorFacts;
import com.pandora.server.services.TaskReviewPolicy;
import org.junit.jupiter.api.Test;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;

class TaskReviewPolicyPartitionTest {
    private final TaskActorFacts facts = mock(TaskActorFacts.class);
    private final TaskReviewPolicy policy = new TaskReviewPolicy();

    // 修改输入：改本方法 when(facts.levelOf(7L)) 的编号/层级和 requiresReview(facts, 7L) 的创建者编号。
    // 默认层级值来自 TaskActorFacts；改层级后同步调整 true/false 断言。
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

    // 修改输入：改本方法 levelOf(7L)、levelOf(8L) 的编号/层级和 requiresReview(facts, 7L, 8L) 的创建者、操作者编号。
    // 操作者层级决定是否豁免；改编号或层级需同步调整断言。
    @Test void requiresReviewForSubordinateActorNormal() {
        when(facts.levelOf(7L)).thenReturn(TaskActorFacts.LEVEL_EMPLOYEE);
        when(facts.levelOf(8L)).thenReturn(TaskActorFacts.LEVEL_TEAM_LEAD);
        assertTrue(policy.requiresReview(facts, 7L, 8L));
    }

    // 修改输入：改本方法 levelOf(8L) 的编号/管理员层级和 requiresReview(facts, 7L, 8L) 的创建者、操作者编号。
    // 本用例还验证未查询创建者层级；改调用编号需同步调整 verify。
    @Test void requiresReviewExemptTopActorBoundary() {
        when(facts.levelOf(8L)).thenReturn(TaskActorFacts.LEVEL_ADMIN);
        assertFalse(policy.requiresReview(facts, 7L, 8L));
        verify(facts, never()).levelOf(7L);
    }

    // 修改输入：改本方法 levelOf(7L) 的编号/层级和 requiresReview(facts, 7L, -1L) 的创建者、操作者编号。
    // 负操作者编号用于验证不查询；改编号需同步调整 verify。
    @Test void requiresReviewNegativeActorCannotExempt() {
        when(facts.levelOf(7L)).thenReturn(TaskActorFacts.LEVEL_EMPLOYEE);
        assertTrue(policy.requiresReview(facts, 7L, -1L));
        verify(facts, never()).levelOf(-1L);
    }

    // 修改输入：改本方法 levelOf(8L) 的编号/层级和 isExemptActor(facts, 8L) 的操作者编号。
    // 改层级后同步调整 false/true 断言。
    @Test void isExemptEmployeeNormal() {
        when(facts.levelOf(8L)).thenReturn(TaskActorFacts.LEVEL_EMPLOYEE);
        assertFalse(policy.isExemptActor(facts, 8L));
    }

    // 修改输入：改本方法 levelOf(8L) 的编号/管理员层级和 isExemptActor(facts, 8L) 的操作者编号。
    // 管理员层级返回免审；改值需同步调整断言。
    @Test void isExemptAtTopBoundary() {
        when(facts.levelOf(8L)).thenReturn(TaskActorFacts.LEVEL_ADMIN);
        assertTrue(policy.isExemptActor(facts, 8L));
    }

    // 修改输入：改本方法 isExemptActor(facts, -1L) 的负操作者编号，并保持不设置 facts 层级。
    // 若增加 levelOf 设置，需同步调整 verifyNoInteractions 断言。
    @Test void isExemptNegativeIdentityRejected() {
        assertFalse(policy.isExemptActor(facts, -1L));
        verifyNoInteractions(facts);
    }
}
