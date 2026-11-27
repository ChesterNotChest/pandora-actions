package com.pandora.server.tests.TaskTest;

import com.pandora.server.tests.*;

import com.pandora.server.controller.TaskController;
import com.pandora.server.repositories.TaskRepository.TaskRepository;
import com.pandora.server.requests.TaskReviewRequest.ReviewDecision;
import com.pandora.server.schema.Task;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.services.ApiException;
import com.pandora.server.services.ErrorCode;
import com.pandora.server.services.TaskService;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestMethod;

import java.lang.reflect.Method;
import java.util.Arrays;
import java.util.List;
import java.util.Set;
import java.util.stream.Collectors;

import static com.pandora.server.tests.TaskTest.TaskFixture.员工;
import static com.pandora.server.tests.TaskTest.TaskFixture.队长;
import static com.pandora.server.tests.TaskTest.TaskFixture.at;
import static com.pandora.server.tests.TaskTest.TaskFixture.createRequest;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import com.pandora.server.requests.TaskReviewRequest;

/**
 * 任务独立删除退役与完成冻结的架构面守卫。
 *
 * <p>这里只用实体字段、方法名与控制器/仓储注解证明“没有独立删除入口”；
 * 不启动数据库，也不声称覆盖了真实 SQL 事务。任务进入 CLOSED 仍由既有验收流程完成。
 */
public class TaskDeletionTest {

    private final TaskFixture fixture = new TaskFixture();

    @Test
    @DisplayName("Task 无 disabled/disable/isDisabled，服务、控制器与仓储无任务 DELETE 面")
    void taskDeleteSurfaceIsRetired() {
        Set<String> taskFields = Arrays.stream(Task.class.getDeclaredFields())
                .map(java.lang.reflect.Field::getName)
                .collect(Collectors.toSet());
        assertFalse(taskFields.contains("disabled"), "任务不存在 disabled 列/字段");
        assertFalse(taskFields.contains("deleted"), "任务不得用 deleted 变体恢复删除标记");

        Set<String> taskMethods = Arrays.stream(Task.class.getDeclaredMethods())
                .map(Method::getName)
                .collect(Collectors.toSet());
        assertFalse(taskMethods.contains("disable"), "任务实体不存在 disable()");
        assertFalse(taskMethods.contains("isDisabled"), "任务实体不存在 isDisabled()");
        assertTrue(taskMethods.stream().noneMatch(name -> name.startsWith("delete")),
                "任务实体不存在删除方法：" + taskMethods);

        Set<String> serviceMethods = Arrays.stream(TaskService.class.getDeclaredMethods())
                .map(Method::getName)
                .collect(Collectors.toSet());
        for (String forbidden : List.of("delete", "deleteById", "disable", "remove", "purge")) {
            assertFalse(serviceMethods.contains(forbidden),
                    "TaskService 不得保留独立删除方法：" + forbidden);
        }
        assertTrue(serviceMethods.stream().noneMatch(name -> name.startsWith("delete")),
                "TaskService 不得保留 delete* 方法：" + serviceMethods);
        assertTrue(serviceMethods.contains("terminate"),
                "申请验收/完成路径仍应是 terminate，而不是删除");

        for (Method method : TaskController.class.getDeclaredMethods()) {
            assertFalse(method.isAnnotationPresent(DeleteMapping.class),
                    "TaskController 不得注册 DELETE 映射：" + method.getName());
            RequestMapping mapping = method.getAnnotation(RequestMapping.class);
            if (mapping != null) {
                assertFalse(Arrays.asList(mapping.method()).contains(RequestMethod.DELETE),
                        "TaskController 不得以 RequestMapping 注册 DELETE：" + method.getName());
            }
            assertFalse(method.getName().equals("delete") || method.getName().equals("disable"),
                    "TaskController 不得保留删除/停用方法：" + method.getName());
        }

        Set<String> repositoryMethods = Arrays.stream(TaskRepository.class.getMethods())
                .map(Method::getName)
                .collect(Collectors.toSet());
        assertTrue(repositoryMethods.stream().noneMatch(name -> name.startsWith("delete")),
                "TaskRepository 不得暴露 delete*：" + repositoryMethods);
        assertTrue(repositoryMethods.stream().noneMatch(name -> name.startsWith("remove")),
                "TaskRepository 不得暴露 remove*：" + repositoryMethods);
    }

    @Test
    @DisplayName("CLOSED 仍存在且是生命周期状态，不是独立删除状态")
    void closedIsLifecycleStateNotDeleteState() {
        assertEquals("CLOSED", TaskStatus.CLOSED.name(), "CLOSED 仍是五态之一");
        assertTrue(TaskStatus.CLOSED.enteredExecution(), "已完成为执行阶段终点");

        Set<String> states = Arrays.stream(TaskStatus.values())
                .map(Enum::name)
                .collect(Collectors.toSet());
        assertEquals(Set.of("PENDING_REVIEW", "REJECTED", "IN_PROGRESS", "TO_BE_CLOSED", "CLOSED"),
                states, "任务状态仍是既有五态");
        assertTrue(states.stream().noneMatch(name -> name.contains("DELETE")
                        || name.contains("DISABLE") || name.contains("REMOVE")
                        || name.contains("TRASH")),
                "不存在独立删除状态：" + states);

        assertNotNull(TaskStatus.valueOf("CLOSED"), "CLOSED 仍可通过持久化名字读取");
        assertEquals(TaskStatus.CLOSED, TaskStatus.valueOf(TaskStatus.CLOSED.name()),
                "CLOSED 的持久化名字必须稳定");
    }

    @Test
    @DisplayName("服务层完成保留负责人和关联且已完成不可编辑（测试替身，不是 SQL 事务证据）")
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
}
