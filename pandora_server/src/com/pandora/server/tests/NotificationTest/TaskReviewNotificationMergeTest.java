package com.pandora.server.tests.NotificationTest;

import com.pandora.server.tests.TaskTest.TestTaskWriteLocks;


import com.pandora.server.repositories.TaskRepository.TaskRepository;
import com.pandora.server.schema.Task;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.services.shared.ApiException;
import com.pandora.server.services.TaskNotificationService;
import com.pandora.server.services.TaskModule.TaskPermission;
import com.pandora.server.services.TaskModule.TaskReviewReopener;
import com.pandora.server.services.NotificationModule.NotificationOperations;
import org.junit.jupiter.api.Test;

import java.util.Optional;

import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyBoolean;
import static org.mockito.ArgumentMatchers.anyLong;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

/**
 * 编辑重判只发布一个终态通知：同一实际请求不重复开轮，冲突不残留终态。
 * 原 rank 免审场景已由自审规则替代，保留五个等价原子性/轮次语义。
 */
public class TaskReviewNotificationMergeTest {

    private final TaskRepository repository = mock(TaskRepository.class);
    private final TaskPermission permission = mock(TaskPermission.class);
    private final NotificationOperations notifications = mock(NotificationOperations.class);
    private final TaskReviewReopener reopener =
            new TaskReviewReopener(repository, permission, notifications,
                    TestTaskWriteLocks.with(repository));

    @Test
    void actualReopenPublishesOneRequestWithRealActor() {
        Task task = task(71, TaskStatus.IN_PROGRESS);
        allowEdit(task, 5L, 9L);
        when(repository.updateStatusIfCurrent(71L, TaskStatus.IN_PROGRESS,
                TaskStatus.PENDING_REVIEW, null)).thenReturn(1);

        reopener.afterEdit(71, 9);

        verify(notifications, times(1)).request(71, 9, false);
        verify(notifications, never()).approveImmediately(anyLong(), anyLong());
    }

    @Test
    void alreadyPendingDoesNotReplaceExistingNotificationRound() {
        Task task = task(72, TaskStatus.PENDING_REVIEW);
        allowEdit(task, 5L, 9L);

        reopener.afterEdit(72, 9);

        verify(notifications, never()).request(anyLong(), anyLong(), anyBoolean());
        verify(repository, never()).updateStatusIfCurrent(anyLong(), any(), any(), any());
    }

    @Test
    void selfReviewPublishesApprovalWithoutReviewRequest() {
        Task task = task(73, TaskStatus.IN_PROGRESS);
        allowEdit(task, 9L, 9L);

        reopener.afterEdit(73, 9);

        verify(notifications, times(1)).approveImmediately(73, 9);
        verify(notifications, never()).request(anyLong(), anyLong(), anyBoolean());
    }

    @Test
    void conflictingStateDoesNotLeaveNotification() {
        Task task = task(74, TaskStatus.IN_PROGRESS);
        allowEdit(task, 5L, 9L);
        when(repository.updateStatusIfCurrent(74L, TaskStatus.IN_PROGRESS,
                TaskStatus.PENDING_REVIEW, null)).thenReturn(0);

        assertThrows(ApiException.class, () -> reopener.afterEdit(74, 9));
        verify(notifications, never()).request(anyLong(), anyLong(), anyBoolean());
        verify(notifications, never()).approveImmediately(anyLong(), anyLong());
    }

    @Test
    void selfReviewApprovesPendingTaskWithoutAnotherRequest() {
        Task task = task(75, TaskStatus.PENDING_REVIEW);
        allowEdit(task, 9L, 9L);
        when(repository.updateStatusIfCurrent(75L, TaskStatus.PENDING_REVIEW,
                TaskStatus.IN_PROGRESS, null)).thenReturn(1);

        reopener.afterEdit(75, 9);

        verify(notifications, times(1)).approveImmediately(75, 9);
        verify(notifications, never()).request(anyLong(), anyLong(), anyBoolean());
    }

    private void allowEdit(Task task, long responsible, long actor) {
        when(repository.findByIdForUpdate(task.getId())).thenReturn(Optional.of(task));
        when(permission.canEdit(actor, task)).thenReturn(true);
        when(permission.currentReviewer(task)).thenReturn(Optional.of(
                responsible == 9L ? 9L : 5L));
    }

    private static Task task(long id, TaskStatus status) {
        Task task = mock(Task.class);
        when(task.getId()).thenReturn(id);
        when(task.getStatus()).thenReturn(status);
        return task;
    }
}
