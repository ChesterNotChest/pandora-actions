package com.pandora.server.tests;

import com.pandora.server.schema.TaskStatus;
import com.pandora.server.services.ApiException;
import com.pandora.server.services.ErrorCode;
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
}
