package com.pandora.server.tests.TaskTest;


import com.pandora.server.repositories.TaskRepository.TaskRepository;
import com.pandora.server.schema.Task;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.services.shared.ApiException;
import com.pandora.server.services.shared.ErrorCode;
import com.pandora.server.services.TaskNotificationService;
import com.pandora.server.services.TaskModule.TaskPermission;
import com.pandora.server.services.TaskModule.TaskReviewReopener;
import com.pandora.server.services.NotificationModule.NotificationOperations;
import org.junit.jupiter.api.Test;

import java.util.Optional;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

/** 编辑后重判只认实际操作者是否当前唯一审核人，不按职位豁免。 */
public class TaskReviewReopenerContractTest {

    private final TaskRepository repository = mock(TaskRepository.class);
    private final TaskPermission permission = mock(TaskPermission.class);
    private final NotificationOperations notifications = mock(NotificationOperations.class);
    private final TaskReviewReopener reopener =
            new TaskReviewReopener(repository, permission, notifications,
                    TestTaskWriteLocks.with(repository));

    @Test
    void selfReviewerEditingPendingTaskApprovesImmediately() {
        Task task = task(71, TaskStatus.PENDING_REVIEW);
        when(repository.findByIdForUpdate(71L)).thenReturn(Optional.of(task));
        when(permission.canEdit(9, task)).thenReturn(true);
        when(permission.currentReviewer(task)).thenReturn(Optional.of(9L));
        when(repository.updateStatusIfCurrent(71L, TaskStatus.PENDING_REVIEW,
                TaskStatus.IN_PROGRESS, null)).thenReturn(1);

        reopener.afterEdit(71, 9);

        verify(notifications).approveImmediately(71, 9);
    }

    @Test
    void nonReviewerEditingInProgressReopensReview() {
        Task task = task(72, TaskStatus.IN_PROGRESS);
        when(repository.findByIdForUpdate(72L)).thenReturn(Optional.of(task));
        when(permission.canEdit(9, task)).thenReturn(true);
        when(permission.currentReviewer(task)).thenReturn(Optional.of(5L));
        when(repository.updateStatusIfCurrent(72L, TaskStatus.IN_PROGRESS,
                TaskStatus.PENDING_REVIEW, null)).thenReturn(1);

        reopener.afterEdit(72, 9);

        verify(notifications).request(72, 9, false);
    }

    @Test
    void nonReviewerEditingPendingStaysPending() {
        Task task = task(73, TaskStatus.PENDING_REVIEW);
        when(repository.findByIdForUpdate(73L)).thenReturn(Optional.of(task));
        when(permission.canEdit(9, task)).thenReturn(true);
        when(permission.currentReviewer(task)).thenReturn(Optional.of(5L));

        reopener.afterEdit(73, 9);

        verify(repository, never()).updateStatusIfCurrent(anyLong(), any(), any(), any());
        verify(notifications, never()).request(anyLong(), anyLong(), anyBoolean());
    }

    @Test
    void unauthorizedOrMissingTaskFailsClosed() {
        when(repository.findByIdForUpdate(99L)).thenReturn(Optional.empty());
        assertEquals(ErrorCode.NOT_FOUND, assertThrows(ApiException.class,
                () -> reopener.afterEdit(99L, 9)).getCode());

        Task task = task(74, TaskStatus.IN_PROGRESS);
        when(repository.findByIdForUpdate(74L)).thenReturn(Optional.of(task));
        when(permission.canEdit(9, task)).thenReturn(false);
        assertEquals(ErrorCode.FORBIDDEN, assertThrows(ApiException.class,
                () -> reopener.afterEdit(74, 9)).getCode());
    }

    @Test
    void conditionalUpdateLossIsStateConflict() {
        Task task = task(75, TaskStatus.IN_PROGRESS);
        when(repository.findByIdForUpdate(75L)).thenReturn(Optional.of(task));
        when(permission.canEdit(9, task)).thenReturn(true);
        when(permission.currentReviewer(task)).thenReturn(Optional.of(5L));
        when(repository.updateStatusIfCurrent(75L, TaskStatus.IN_PROGRESS,
                TaskStatus.PENDING_REVIEW, null)).thenReturn(0);

        assertEquals(ErrorCode.STATE_CONFLICT, assertThrows(ApiException.class,
                () -> reopener.afterEdit(75, 9)).getCode());
    }

    private static Task task(long id, TaskStatus status) {
        Task task = mock(Task.class);
        when(task.getId()).thenReturn(id);
        when(task.getStatus()).thenReturn(status);
        when(task.getDepartmentId()).thenReturn(10);
        when(task.getResponsibleUserId()).thenReturn(5L);
        return task;
    }

    private static long anyLong() {
        return org.mockito.ArgumentMatchers.anyLong();
    }

    private static <T> T any() {
        return org.mockito.ArgumentMatchers.any();
    }

    private static boolean anyBoolean() {
        return org.mockito.ArgumentMatchers.anyBoolean();
    }
}
