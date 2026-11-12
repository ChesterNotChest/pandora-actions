package com.pandora.server.tests;

import com.pandora.server.repositories.TaskRepository;
import com.pandora.server.requests.TaskAccessSnapshot;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.services.*;
import java.util.Optional;
import org.junit.jupiter.api.Test;
import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;

class TaskReviewNotificationMergeTest {
    final TaskRepository tasks=mock(TaskRepository.class);
    final TaskActorFacts actors=mock(TaskActorFacts.class);
    final TaskReviewPolicy policy=mock(TaskReviewPolicy.class);
    final TaskNotificationService notifications=mock(TaskNotificationService.class);
    final TaskReviewReopener reopener=new TaskReviewReopener(tasks,actors,policy,notifications);
    void current(TaskStatus status) {
        when(tasks.findAccessSnapshotByIdForUpdate(71L)).thenReturn(Optional.of(new TaskAccessSnapshot(71,5,status)));
    }
    @Test void actualReopenPublishesOneRequestWithRealActor() {
        current(TaskStatus.IN_PROGRESS);
        when(policy.requiresReview(actors,5,6)).thenReturn(true);
        when(tasks.updateStatusIfCurrent(71L,TaskStatus.IN_PROGRESS,TaskStatus.PENDING_REVIEW,null)).thenReturn(1);
        reopener.afterEdit(71,6);
        verify(notifications).request(71,6,false);
        verifyNoMoreInteractions(notifications);
    }
    @Test void alreadyPendingDoesNotReplaceExistingNotificationRound() {
        current(TaskStatus.PENDING_REVIEW);
        reopener.afterEdit(71,6);
        verifyNoInteractions(notifications);
        verify(policy).isExemptActor(actors,6);
        verifyNoMoreInteractions(policy);
    }
    @Test void exemptCreatorPublishesApprovalWithoutReviewRequest() {
        current(TaskStatus.IN_PROGRESS);
        reopener.afterEdit(71,6);
        verify(notifications).approveImmediately(71,6);
        verify(notifications,never()).request(anyLong(),anyLong(),anyBoolean());
        verifyNoMoreInteractions(notifications);
    }
    @Test void conflictingStateDoesNotLeaveNotification() {
        current(TaskStatus.IN_PROGRESS);
        when(policy.requiresReview(actors,5,6)).thenReturn(true);
        assertEquals(ErrorCode.STATE_CONFLICT,assertThrows(ApiException.class,()->reopener.afterEdit(71,6)).getCode());
        verifyNoInteractions(notifications);
    }
    @Test void exemptActorApprovesPendingTaskWithoutAnotherRequest() {
        current(TaskStatus.PENDING_REVIEW);
        when(policy.isExemptActor(actors,6)).thenReturn(true);
        when(tasks.updateStatusIfCurrent(71L,TaskStatus.PENDING_REVIEW,TaskStatus.IN_PROGRESS,null)).thenReturn(1);
        reopener.afterEdit(71,6);
        verify(notifications).approveImmediately(71,6);
        verifyNoMoreInteractions(notifications);
    }
}
