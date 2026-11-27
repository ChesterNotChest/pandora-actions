package com.pandora.server.tests.TaskUserTest;

import com.pandora.server.tests.TaskTest.TaskFixture;

import com.pandora.server.tests.*;

import com.pandora.server.requests.PageResult;
import com.pandora.server.requests.TaskSummaryResponse;
import com.pandora.server.schema.Role;
import com.pandora.server.services.ApiException;
import com.pandora.server.services.ErrorCode;
import org.junit.jupiter.api.Test;

import java.util.List;

import static com.pandora.server.tests.TaskTest.TaskFixture.at;
import static com.pandora.server.tests.TaskTest.TaskFixture.createRequest;
import static com.pandora.server.tests.TaskTest.TaskFixture.员工;
import static com.pandora.server.tests.TaskTest.TaskFixture.队长;
import static org.junit.jupiter.api.Assertions.*;

/**
 * 目标任务集合的人员级授权与参数冲突；真实 SQL 由 TaskTargetPersonMysqlTest 覆盖。
 */
public class TaskTargetPersonApiTest {

    private final TaskFixture fixture = new TaskFixture();

    private PageResult<TaskSummaryResponse> list(long actor, Long target) {
        return fixture.service.list(actor, null, null, null, null, false, target, 0, 20);
    }

    private void person(long id, Role role, boolean active, Integer departmentId, Integer teamId) {
        fixture.orgFacts.person(id, role, active, departmentId, teamId);
        fixture.organization.role(id, role);
    }

    @Test void targetWithNoTasksReturnsEmptyPage() {
        long target = 200L;
        person(target, Role.EMPLOYEE, true, 10, 20);
        PageResult<TaskSummaryResponse> result = list(target, target);
        assertTrue(result.items().isEmpty());
        assertEquals(0, result.total());
        assertTrue(result.last());
    }

    @Test void associatedUserAndAssociatedOnlyConflict() {
        ApiException failure = assertThrows(ApiException.class,
                () -> fixture.service.list(员工, null, null, null, null, true, 员工, 0, 20));
        assertEquals(ErrorCode.VALIDATION_FAILED, failure.getCode());
        assertTrue(failure.getFields().containsKey("associatedUserId"));
        assertTrue(failure.getFields().containsKey("associatedOnly"));
    }

    @Test void selfTargetIsAllowed() {
        fixture.service.create(员工, createRequest("本人目标", "详情", at(1), at(5), List.of(员工)));
        PageResult<TaskSummaryResponse> result = list(员工, 员工);
        assertEquals(1, result.total());
        assertEquals("本人目标", result.items().get(0).name());
    }

    @Test void peerOrHigherOtherTargetIsForbidden() {
        long peer = 101L;
        person(peer, Role.EMPLOYEE, true, 10, 20);
        assertEquals(ErrorCode.FORBIDDEN,
                assertThrows(ApiException.class, () -> list(员工, peer)).getCode());
        assertEquals(ErrorCode.FORBIDDEN,
                assertThrows(ApiException.class, () -> list(员工, 队长)).getCode());
    }

    @Test void missingOrDisabledTargetIsNotFound() {
        assertEquals(ErrorCode.NOT_FOUND,
                assertThrows(ApiException.class, () -> list(员工, 999_999L)).getCode());
        long disabled = 303L;
        person(disabled, Role.EMPLOYEE, false, 10, 20);
        assertEquals(ErrorCode.NOT_FOUND,
                assertThrows(ApiException.class, () -> list(员工, disabled)).getCode());
    }
}
