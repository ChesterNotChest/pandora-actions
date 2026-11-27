package com.pandora.server.tests.TaskTest;

import com.pandora.server.tests.*;

import com.pandora.server.requests.TaskDetailResponse;
import com.pandora.server.requests.TaskReviewRequest.ReviewDecision;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.services.ApiException;
import com.pandora.server.services.ErrorCode;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.util.List;

import static com.pandora.server.tests.TaskTest.TaskFixture.员工;
import static com.pandora.server.tests.TaskTest.TaskFixture.管理员;
import static com.pandora.server.tests.TaskTest.TaskFixture.队长;
import static com.pandora.server.tests.TaskTest.TaskFixture.at;
import static com.pandora.server.tests.TaskTest.TaskFixture.createRequest;
import static com.pandora.server.tests.TaskTest.TaskFixture.editRequest;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import com.pandora.server.requests.TaskReviewRequest;

/**
 * 已关闭任务的终态合同：不能一般编辑、重新提交、审核、终止或替换关联人，
 * 也不能借这些动作重新打开；逻辑删除仍按既有删除合同保留。
 */
public class TaskClosedLifecycleTest {

    private final TaskFixture fixture = new TaskFixture();

    @Test
    @DisplayName("已关闭任务拒绝编辑、重提、审核、终止与关联人变更，内容与关系不变")
    void closedTaskRejectsAllLifecycleMutations() {
        long taskId = closedTask();
        TaskDetailResponse before = fixture.service.detail(员工, taskId);

        assertCode(ErrorCode.STATE_CONFLICT, () -> fixture.service.edit(
                员工, taskId, editRequest("改已关闭任务", at(2), at(6))));
        assertCode(ErrorCode.STATE_CONFLICT, () -> fixture.service.resubmit(
                员工, taskId, editRequest("重提已关闭任务", at(2), at(6))));
        assertCode(ErrorCode.STATE_CONFLICT, () -> fixture.service.review(
                队长, taskId, ReviewDecision.ACCEPT));
        assertCode(ErrorCode.STATE_CONFLICT, () -> fixture.service.terminate(员工, taskId));
        assertCode(ErrorCode.STATE_CONFLICT, () -> fixture.service.replaceAssignees(
                员工, taskId, List.of(员工)));

        assertEquals(before, fixture.service.detail(员工, taskId),
                "失败后任务内容、状态、完成时间与关联关系都不变");
    }

    @Test
    @DisplayName("已关闭任务的无权请求仍是 403，不因终态被误报为 409")
    void closedTaskKeepsForbiddenForUnauthorizedCallers() {
        long taskId = closedTask();
        TaskDetailResponse before = fixture.service.detail(员工, taskId);

        assertCode(ErrorCode.FORBIDDEN, () -> fixture.service.edit(
                队长, taskId, editRequest("越权修改", at(2), at(6))));
        assertCode(ErrorCode.FORBIDDEN, () -> fixture.service.resubmit(
                队长, taskId, editRequest("越权重提", at(2), at(6))));
        assertCode(ErrorCode.FORBIDDEN, () -> fixture.service.review(
                员工, taskId, ReviewDecision.ACCEPT));
        assertCode(ErrorCode.FORBIDDEN, () -> fixture.service.terminate(队长, taskId));
        assertCode(ErrorCode.FORBIDDEN, () -> fixture.service.replaceAssignees(
                队长, taskId, List.of(员工)));

        assertEquals(before, fixture.service.detail(员工, taskId),
                "无权请求不改变任务与关系");
    }

    @Test
    @DisplayName("已关闭任务的动作对不存在任务返回 404，与 403/409 区分")
    void missingTaskIsNotFoundForClosedActions() {
        long missing = 987654L;

        assertCode(ErrorCode.NOT_FOUND, () -> fixture.service.edit(
                员工, missing, editRequest("不存在", at(2), at(6))));
        assertCode(ErrorCode.NOT_FOUND, () -> fixture.service.resubmit(
                员工, missing, editRequest("不存在", at(2), at(6))));
        assertCode(ErrorCode.NOT_FOUND, () -> fixture.service.review(
                管理员, missing, ReviewDecision.ACCEPT));
        assertCode(ErrorCode.NOT_FOUND, () -> fixture.service.terminate(员工, missing));
        assertCode(ErrorCode.NOT_FOUND, () -> fixture.service.replaceAssignees(
                员工, missing, List.of(员工)));
    }

    private long closedTask() {
        long taskId = fixture.service.create(
                员工, createRequest("已关闭任务", at(1), at(5))).task().id();
        // 关联人在接受之前设好：接受后再改会按编辑重新判定，任务回到待审核。
        fixture.service.replaceAssignees(员工, taskId, List.of(队长));
        fixture.service.review(队长, taskId, ReviewDecision.ACCEPT);
        fixture.service.terminate(员工, taskId);
        fixture.service.review(队长, taskId, ReviewDecision.ACCEPT);
        assertEquals(TaskStatus.CLOSED, fixture.service.detail(员工, taskId).status());
        return taskId;
    }

    private static void assertCode(ErrorCode expected, Runnable action) {
        ApiException failure = assertThrows(ApiException.class, action::run);
        assertEquals(expected, failure.getCode());
    }
}
