package com.pandora.server.tests;

import com.pandora.server.requests.TaskReviewRequest.ReviewDecision;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.services.ApiException;
import com.pandora.server.services.ErrorCode;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.util.List;

import static com.pandora.server.tests.TaskFixture.*;
import static org.junit.jupiter.api.Assertions.*;

/** 管理端完整 CRUD 的删除路径必须真实停用记录，并沿用任务写权限。 */
class TaskDeletionTest {
    private final TaskFixture fixture = new TaskFixture();

    @Test
    void authorizedDeletionRemovesTaskFromDetailAndCollectionWithoutCompletingIt() {
        long id = fixture.service.create(管理员, createRequest("待删除", at(1), at(5))).task().id();
        var stored = fixture.repository.findByIdAndDisabledFalse(id).orElseThrow();
        fixture.service.disable(管理员, id);
        assertTrue(stored.isDisabled());
        assertEquals(TaskStatus.IN_PROGRESS, stored.getStatus());
        assertNull(stored.getCompletedTime());
        assertEquals(ErrorCode.NOT_FOUND,
                assertThrows(ApiException.class, () -> fixture.service.detail(管理员, id)).getCode());
        assertTrue(fixture.service.list(管理员, List.of(), 0, 20).items().isEmpty());
    }

    @Test
    void employeeCannotDeleteAnotherCreatorsTask() {
        long id = fixture.service.create(管理员, createRequest("保留", at(1), at(5))).task().id();
        assertEquals(ErrorCode.FORBIDDEN,
                assertThrows(ApiException.class, () -> fixture.service.disable(员工, id)).getCode());
        assertFalse(fixture.repository.findByIdAndDisabledFalse(id).orElseThrow().isDisabled());
    }

    @Test
    void missingTaskIsNotReportedAsSuccessfulDeletion() {
        assertEquals(ErrorCode.NOT_FOUND,
                assertThrows(ApiException.class, () -> fixture.service.disable(管理员, 987654L)).getCode());
    }

    @Test
    @DisplayName("待审核任务不能删除，状态与内容保持不变")
    void pendingReviewTaskCannotBeDeleted() {
        long id = fixture.service.create(员工, createRequest("待审待删除", at(1), at(5))).task().id();
        var stored = fixture.repository.findByIdAndDisabledFalse(id).orElseThrow();
        assertEquals(TaskStatus.PENDING_REVIEW, stored.getStatus());

        ApiException error = assertThrows(ApiException.class, () -> fixture.service.disable(员工, id));

        assertEquals(ErrorCode.STATE_CONFLICT, error.getCode());
        assertFalse(stored.isDisabled());
        assertEquals(TaskStatus.PENDING_REVIEW, fixture.service.detail(员工, id).status(),
                "拒绝删除后任务仍可读取，状态不变");
    }

    @Test
    @DisplayName("已驳回任务不能删除，需先修改并重新提交")
    void rejectedTaskCannotBeDeleted() {
        long id = fixture.service.create(员工, createRequest("驳回待删除", at(1), at(5))).task().id();
        fixture.service.review(队长, id, ReviewDecision.REJECT);
        var stored = fixture.repository.findByIdAndDisabledFalse(id).orElseThrow();
        assertEquals(TaskStatus.REJECTED, stored.getStatus());

        assertEquals(ErrorCode.STATE_CONFLICT,
                assertThrows(ApiException.class, () -> fixture.service.disable(员工, id)).getCode());
        assertFalse(stored.isDisabled());
        assertEquals(TaskStatus.REJECTED, fixture.service.detail(员工, id).status());
    }

    @Test
    @DisplayName("已关闭任务仍可逻辑删除，终态不扩大成禁止删除")
    void closedTaskCanStillBeLogicallyDeleted() {
        long id = fixture.service.create(管理员, createRequest("已关闭待删除", at(1), at(5))).task().id();
        fixture.repository.updateStatusIfCurrent(id, TaskStatus.IN_PROGRESS, TaskStatus.CLOSED,
                at(5).toInstant(java.time.ZoneOffset.ofHours(8)));
        var stored = fixture.repository.findByIdAndDisabledFalse(id).orElseThrow();
        assertEquals(TaskStatus.CLOSED, stored.getStatus());

        fixture.service.disable(管理员, id);

        assertTrue(stored.isDisabled());
        assertEquals(TaskStatus.CLOSED, stored.getStatus(), "删除不改变终态");
        assertNotNull(stored.getCompletedTime(), "删除不破坏完成时间");
        assertEquals(ErrorCode.NOT_FOUND,
                assertThrows(ApiException.class, () -> fixture.service.detail(管理员, id)).getCode());
    }
}
