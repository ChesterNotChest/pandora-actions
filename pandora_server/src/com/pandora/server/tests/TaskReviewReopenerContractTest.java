package com.pandora.server.tests;

import com.pandora.server.repositories.TaskRepository;
import com.pandora.server.requests.TaskAccessSnapshot;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.services.ApiException;
import com.pandora.server.services.ErrorCode;
import com.pandora.server.services.TaskActorFacts;
import com.pandora.server.services.TaskNotificationService;
import com.pandora.server.services.TaskReviewPolicy;
import com.pandora.server.services.TaskReviewReopener;
import org.junit.jupiter.api.Test;

import java.util.Optional;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.*;

/** 编辑后统一重判接缝的正常、边界与并发冲突输入。 */
class TaskReviewReopenerContractTest {

    private static final long TASK = 10L;
    private static final long CREATOR = 5L;
    private static final long ACTOR = 4L;
    private static final long ADMIN = 1L;

    private final TaskRepository repository = mock(TaskRepository.class);
    private final TaskActorFacts actors = mock(TaskActorFacts.class);
    private final TaskNotificationService notifications = mock(TaskNotificationService.class);
    private final TaskReviewReopener reopener = new TaskReviewReopener(
            repository, actors, new TaskReviewPolicy(), notifications);

    private void task(TaskStatus status, long creator) {
        when(repository.findAccessSnapshotByIdForUpdate(TASK))
                .thenReturn(Optional.of(new TaskAccessSnapshot(TASK, creator, status)));
    }

    private void levels(int creatorLevel, int actorLevel) {
        when(actors.levelOf(CREATOR)).thenReturn(creatorLevel);
        when(actors.levelOf(ACTOR)).thenReturn(actorLevel);
        when(actors.levelOf(ADMIN)).thenReturn(TaskActorFacts.LEVEL_ADMIN);
    }

    @Test void legacyAfterEditMovesOrdinaryInProgressTaskBackToReview() {
        task(TaskStatus.IN_PROGRESS, CREATOR);
        levels(TaskActorFacts.LEVEL_EMPLOYEE, TaskActorFacts.LEVEL_TEAM_LEAD);
        when(repository.updateStatusIfCurrent(TASK, TaskStatus.IN_PROGRESS,
                TaskStatus.PENDING_REVIEW, null)).thenReturn(1);

        reopener.afterEdit(TASK);

        verify(repository).updateStatusIfCurrent(TASK, TaskStatus.IN_PROGRESS,
                TaskStatus.PENDING_REVIEW, null);
        verifyNoInteractions(notifications);
    }

    // 修改输入：改本方法两处 task(...) 的状态、levels(...) 的层级，以及 afterEdit(TASK) 的任务编号。
    // 本方法覆盖待审核与已驳回 no-op；改状态会改变是否发生更新。
    @Test void legacyAfterEditBoundaryPendingTaskAndRejectedTaskAreNoOps() {
        task(TaskStatus.PENDING_REVIEW, CREATOR);
        levels(TaskActorFacts.LEVEL_EMPLOYEE, TaskActorFacts.LEVEL_TEAM_LEAD);
        reopener.afterEdit(TASK);
        verify(repository, never()).updateStatusIfCurrent(anyLong(), any(), any(), any());

        reset(repository);
        task(TaskStatus.REJECTED, CREATOR);
        reopener.afterEdit(TASK);
        verify(repository, never()).updateStatusIfCurrent(anyLong(), any(), any(), any());
    }

    // 修改输入：改本方法 findAccessSnapshotByIdForUpdate(99L)、task(...) 状态/创建者、updateStatusIfCurrent 返回值和 afterEdit 的任务编号。
    // 前半段验证不存在，后半段验证条件更新 0 行；改返回值需同步调整错误码断言。
    @Test void legacyAfterEditRejectsMissingTaskAndLosingConditionalUpdate() {
        when(repository.findAccessSnapshotByIdForUpdate(99L)).thenReturn(Optional.empty());
        assertEquals(ErrorCode.NOT_FOUND, assertThrows(ApiException.class,
                () -> reopener.afterEdit(99L)).getCode());

        task(TaskStatus.IN_PROGRESS, CREATOR);
        levels(TaskActorFacts.LEVEL_EMPLOYEE, TaskActorFacts.LEVEL_TEAM_LEAD);
        when(repository.updateStatusIfCurrent(TASK, TaskStatus.IN_PROGRESS,
                TaskStatus.PENDING_REVIEW, null)).thenReturn(0);
        assertEquals(ErrorCode.STATE_CONFLICT, assertThrows(ApiException.class,
                () -> reopener.afterEdit(TASK)).getCode());
    }

    // 修改输入：改本方法 task(PENDING_REVIEW, CREATOR)、levels(...LEVEL_ADMIN)、updateStatusIfCurrent 返回值和 afterEdit(TASK, ADMIN)。
    // ADMIN/ACTOR 常量在类顶部；改操作者或层级需同步调整通过/请求断言。
    @Test void exemptActorApprovesPendingTaskAndNotifies() {
        task(TaskStatus.PENDING_REVIEW, CREATOR);
        levels(TaskActorFacts.LEVEL_EMPLOYEE, TaskActorFacts.LEVEL_ADMIN);
        when(repository.updateStatusIfCurrent(TASK, TaskStatus.PENDING_REVIEW,
                TaskStatus.IN_PROGRESS, null)).thenReturn(1);

        reopener.afterEdit(TASK, ADMIN);

        verify(notifications).approveImmediately(TASK, ADMIN);
        verify(notifications, never()).request(anyLong(), anyLong(), anyBoolean());
    }

    // 修改输入：改本方法两段 task(...) 状态、levels(...) 和 afterEdit(TASK, ACTOR/ADMIN)；第二段还改 update 验证的 no-op 分支。
    // ACTOR/ADMIN 常量在类顶部；两段分别覆盖普通编辑重审和豁免操作者即时通过。
    @Test void ordinaryEditorRequestsReviewAndExemptEditorOnInProgressApprovesImmediately() {
        task(TaskStatus.IN_PROGRESS, CREATOR);
        levels(TaskActorFacts.LEVEL_EMPLOYEE, TaskActorFacts.LEVEL_TEAM_LEAD);
        when(repository.updateStatusIfCurrent(TASK, TaskStatus.IN_PROGRESS,
                TaskStatus.PENDING_REVIEW, null)).thenReturn(1);
        reopener.afterEdit(TASK, ACTOR);
        verify(notifications).request(TASK, ACTOR, false);

        reset(repository, notifications);
        task(TaskStatus.IN_PROGRESS, CREATOR);
        levels(TaskActorFacts.LEVEL_EMPLOYEE, TaskActorFacts.LEVEL_ADMIN);
        reopener.afterEdit(TASK, ADMIN);
        verify(notifications).approveImmediately(TASK, ADMIN);
        verify(repository, never()).updateStatusIfCurrent(anyLong(), any(), any(), any());
    }

    // 修改输入：改本方法 task(...) 状态/创建者、levels(...)、updateStatusIfCurrent 返回值 0 和 afterEdit(TASK, ACTOR)。
    // 返回 0 是冲突前提；改返回值需同步调整 STATE_CONFLICT 断言。
    @Test void afterEditConflictFailsWholeEdit() {
        task(TaskStatus.IN_PROGRESS, CREATOR);
        levels(TaskActorFacts.LEVEL_EMPLOYEE, TaskActorFacts.LEVEL_TEAM_LEAD);
        when(repository.updateStatusIfCurrent(TASK, TaskStatus.IN_PROGRESS,
                TaskStatus.PENDING_REVIEW, null)).thenReturn(0);

        assertEquals(ErrorCode.STATE_CONFLICT, assertThrows(ApiException.class,
                () -> reopener.afterEdit(TASK, ACTOR)).getCode());
    }

    // 修改输入：改本方法 task(PENDING_REVIEW, CREATOR)、levels(...LEVEL_ADMIN)、updateStatusIfCurrent 返回值 0 和 afterRestore(TASK, ADMIN)。
    // 返回 0 是冲突前提；改返回值需同步调整 STATE_CONFLICT 断言。
    @Test void afterRestoreLosingConditionalUpdateIsStateConflict() {
        task(TaskStatus.PENDING_REVIEW, CREATOR);
        levels(TaskActorFacts.LEVEL_EMPLOYEE, TaskActorFacts.LEVEL_ADMIN);
        when(repository.updateStatusIfCurrent(TASK, TaskStatus.PENDING_REVIEW,
                TaskStatus.IN_PROGRESS, null)).thenReturn(0);

        assertEquals(ErrorCode.STATE_CONFLICT, assertThrows(ApiException.class,
                () -> reopener.afterRestore(TASK, ADMIN)).getCode());
    }

    // 修改输入：改本方法第一段 task(PENDING_REVIEW, CREATOR)/levels/afterRestore(TASK, ADMIN)，第二段 task(REJECTED, CREATOR)/afterRestore(TASK, ACTOR)，以及缺失任务编号 99L。
    // TASK/CREATOR/ACTOR/ADMIN 常量在类顶部；三段分别覆盖即时通过、已驳回 no-op 和不存在。
    @Test void afterRestoreReevaluatesAndRejectsMissingOrArchivedStatus() {
        task(TaskStatus.PENDING_REVIEW, CREATOR);
        levels(TaskActorFacts.LEVEL_EMPLOYEE, TaskActorFacts.LEVEL_ADMIN);
        when(repository.updateStatusIfCurrent(TASK, TaskStatus.PENDING_REVIEW,
                TaskStatus.IN_PROGRESS, null)).thenReturn(1);
        reopener.afterRestore(TASK, ADMIN);
        verify(notifications).approveImmediately(TASK, ADMIN);

        reset(repository, notifications);
        task(TaskStatus.REJECTED, CREATOR);
        reopener.afterRestore(TASK, ACTOR);
        verify(repository, never()).updateStatusIfCurrent(anyLong(), any(), any(), any());
        verifyNoInteractions(notifications);

        when(repository.findAccessSnapshotByIdForUpdate(99L)).thenReturn(Optional.empty());
        assertEquals(ErrorCode.NOT_FOUND, assertThrows(ApiException.class,
                () -> reopener.afterRestore(99L, ADMIN)).getCode());
    }
}
