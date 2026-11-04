package com.pandora.server.tests;

import com.pandora.server.requests.TaskCreateRequest;
import com.pandora.server.requests.TaskDetailResponse;
import com.pandora.server.requests.TaskEditRequest;
import com.pandora.server.requests.TaskSource;
import com.pandora.server.requests.TaskSummaryResponse;
import com.pandora.server.schema.Task;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.services.TaskReviewPolicy;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.io.IOException;
import java.io.InputStream;
import java.lang.reflect.Field;
import java.lang.reflect.RecordComponent;
import java.nio.charset.StandardCharsets;
import java.util.Arrays;
import java.util.List;
import java.util.Locale;
import java.util.Set;
import java.util.stream.Collectors;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 任务结构合同：五态/两来源取值集合、任务表没有来源/进度/优先级列、
 * 派生截止列不进入接口、审核范围没有部署期开关。
 */
class TaskSchemaContractTest {

    @Test
    @DisplayName("任务状态恰好五态、来源恰好两值，且不存在优先级取值")
    void taskStatusAndSourceValueSetsAreClosed() {
        assertEquals(Set.of("PENDING_REVIEW", "REJECTED", "IN_PROGRESS", "TO_BE_CLOSED", "CLOSED"),
                Arrays.stream(TaskStatus.values()).map(Enum::name).collect(Collectors.toSet()));
        assertEquals(Set.of("COMPANY", "PERSONAL"),
                Arrays.stream(TaskSource.values()).map(Enum::name).collect(Collectors.toSet()));
    }

    @Test
    @DisplayName("任务表与实体没有来源、进度、优先级列，状态检查含五态")
    void taskTableHasNoSourceProgressOrPriorityColumn() throws Exception {
        Set<String> fields = Arrays.stream(Task.class.getDeclaredFields())
                .map(Field::getName)
                .collect(Collectors.toSet());
        assertFalse(fields.contains("source"), "来源是读取时派生的判定，不是存储列");
        assertFalse(fields.contains("progress"), "进度以状态表达，不落列");
        assertFalse(fields.contains("progressPercent"), "进度百分比不落列");
        assertFalse(fields.contains("priority"), "优先级字段已废除");

        String v16 = resource("db/migration/V16__task.sql");
        String v37 = resource("db/migration/V37__task_close_review.sql");
        assertTrue(v16.contains("CONSTRAINT ck_task_status"));
        assertTrue(v16.contains("'PENDING_REVIEW', 'REJECTED', 'IN_PROGRESS', 'CLOSED'"),
                "V16 状态约束必须限制在四态");
        assertTrue(v37.contains("'PENDING_REVIEW', 'REJECTED', 'IN_PROGRESS', 'TO_BE_CLOSED', 'CLOSED'"),
                "V37 状态约束必须补入待关闭并保持五态");
        for (String line : v16.lines().toList()) {
            String normalized = line.trim().toLowerCase(Locale.ROOT);
            assertFalse(normalized.matches("^(source|progress|progress_percent|priority)\\b.*"),
                    "任务表不能新增该列：" + line);
        }
    }

    @Test
    @DisplayName("派生截止列存在，但不是创建/编辑/详情/摘要的接口字段")
    void effectiveEndTimeIsNotPartOfApiRequestsOrResponses() {
        for (Class<?> type : List.of(TaskCreateRequest.class, TaskEditRequest.class,
                TaskDetailResponse.class, TaskSummaryResponse.class)) {
            Set<String> components = Arrays.stream(type.getRecordComponents())
                    .map(RecordComponent::getName)
                    .collect(Collectors.toSet());
            assertFalse(components.contains("effectiveEndTime"),
                    type.getSimpleName() + " 不应暴露派生截止列");
            assertFalse(components.contains("progressPercent"),
                    type.getSimpleName() + " 不应暴露进度百分比");
        }
        assertTrue(Arrays.stream(Task.class.getDeclaredFields())
                        .anyMatch(field -> field.getName().equals("effectiveEndTime")),
                "实体必须有物化的派生截止列");
    }

    @Test
    @DisplayName("审核范围没有可配置起始层：策略无字段、配置无 review start/level 键")
    void reviewPolicyHasNoConfigurableStartLevel() throws Exception {
        assertEquals(0, TaskReviewPolicy.class.getDeclaredFields().length,
                "审核范围策略不应持有可注入的起始层字段");
        assertTrue(Arrays.stream(TaskReviewPolicy.class.getDeclaredMethods())
                        .noneMatch(method -> method.getName().startsWith("set")),
                "审核范围策略不应暴露 setter");

        String config = resource("application.yml");
        assertFalse(config.lines().anyMatch(line ->
                        line.toLowerCase(Locale.ROOT).matches(".*review.*(start|level|layer).*")),
                "部署配置不应出现审核起始层");
    }

    private static String resource(String name) throws IOException {
        try (InputStream input = TaskSchemaContractTest.class.getClassLoader().getResourceAsStream(name)) {
            assertNotNull(input, "缺少类路径资源：" + name);
            return new String(input.readAllBytes(), StandardCharsets.UTF_8);
        }
    }
}
