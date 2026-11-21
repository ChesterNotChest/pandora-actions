package com.pandora.server.tests;

import com.pandora.server.controller.TaskController;
import com.pandora.server.requests.TaskReviewRequest.ReviewDecision;
import com.pandora.server.schema.Task;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.services.ApiException;
import com.pandora.server.services.ErrorCode;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.web.bind.annotation.DeleteMapping;

import java.lang.reflect.Method;
import java.util.Arrays;
import java.util.List;

import static com.pandora.server.tests.TaskFixture.员工;
import static com.pandora.server.tests.TaskFixture.队长;
import static com.pandora.server.tests.TaskFixture.at;
import static com.pandora.server.tests.TaskFixture.createRequest;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertThrows;

/**
 * 任务独立删除退役与完成冻结：任务没有 disabled 列/方法/接口，
 * 完成只经验收，保留任务、负责人、关联和完成时间。
 */
class TaskDeletionTest {

    private final TaskFixture fixture = new TaskFixture();

    @Test
    @DisplayName("任务实体、服务与控制器无独立删除能力")
    void taskDeleteSurfaceIsRetired() {
        assertFalse(Arrays.stream(Task.class.getDeclaredFields())
                        .anyMatch(field -> field.getName().equals("disabled")),
                "任务不存在 disabled 列/字段");
        assertFalse(Arrays.stream(Task.class.getDeclaredMethods())
                        .anyMatch(method -> method.getName().equals("disable")
                                || method.getName().equals("isDisabled")),
                "任务实体不存在独立删除方法");
        assertFalse(Arrays.stream(TaskController.class.getDeclaredMethods())
                        .anyMatch(TaskDeletionTest::isTaskDeleteMapping),
                "控制器没有任务 DELETE");
    }

    @Test
    @DisplayName("任务完成保留记录、负责人和关联，已完成不可编辑")
    void completionPreservesTaskAndAssociations() {
        long id = fixture.service.create(员工,
                createRequest("完成保留", at(1), at(5), List.of(队长))).task().id();
        fixture.service.review(队长, id, ReviewDecision.ACCEPT);
        fixture.service.terminate(员工, id);
        fixture.service.review(队长, id, ReviewDecision.ACCEPT);

        var closed = fixture.service.detail(员工, id);
        assertEquals(TaskStatus.CLOSED, closed.status());
        assertNotNull(closed.completedTime());
        assertEquals(员工, closed.responsibleUserId());
        assertEquals(List.of(队长), closed.assigneeIds());
        assertEquals(ErrorCode.STATE_CONFLICT, assertThrows(ApiException.class,
                () -> fixture.service.edit(员工, id,
                        TaskFixture.editRequest("完成后改名", at(2), at(6)))).getCode());
    }

    private static boolean isTaskDeleteMapping(Method method) {
        DeleteMapping mapping = method.getAnnotation(DeleteMapping.class);
        return mapping != null && Arrays.asList(mapping.value()).contains("/{taskId}");
    }
}
