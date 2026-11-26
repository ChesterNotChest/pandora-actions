package com.pandora.server.tests.DailyItemTest;

import com.pandora.server.tests.*;

import com.fasterxml.jackson.annotation.JsonProperty;
import com.pandora.server.repositories.DailyItemRepository.DailyItemRepository;
import com.pandora.server.requests.DailyItemCreateRequest;
import com.pandora.server.requests.DailyItemEditRequest;
import com.pandora.server.requests.DailyItemView;
import com.pandora.server.schema.DailyItem;
import com.pandora.server.services.DailyItemService;
import com.pandora.server.services.PermissionEvaluator;
import com.pandora.server.services.PermissionService;
import com.pandora.server.schema.PermissionOperation;
import com.pandora.server.schema.PermissionResource;
import com.pandora.server.schema.Role;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.io.IOException;
import java.io.InputStream;
import java.lang.reflect.Constructor;
import java.lang.reflect.Field;
import java.lang.reflect.Method;
import java.lang.reflect.Parameter;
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

/** 每日事项结构合同：最小表/实体、无 API owner、Service 无角色依赖、仓储无物理删除。 */
class DailyItemSchemaContractTest {

    @Test
    @DisplayName("实体包含结束时间，V42 原始迁移保持不变")
    void tableAndEntityHaveNoEndTimeOrStatus() throws Exception {
        Set<String> fields = Arrays.stream(DailyItem.class.getDeclaredFields())
                .map(Field::getName)
                .collect(Collectors.toSet());
        assertEquals(Set.of("id", "ownerId", "content", "startTime",
                "createdAt", "updatedAt", "disabled", "endTime"), fields);

        String migration = resource("db/migration/V42__daily_item.sql");
        String sql = migration.lines()
                .filter(line -> !line.stripLeading().startsWith("--"))
                .collect(Collectors.joining("\n"))
                .toLowerCase(Locale.ROOT);
        assertTrue(sql.contains("create table daily_item"));
        assertTrue(sql.contains("index ix_daily_item_owner_range"));
        assertTrue(sql.contains("content varchar(200) not null"));
        assertTrue(sql.contains("disabled boolean not null default false"));
        for (String forbidden : List.of("end_time", "status", "assignee", "tag_id",
                "review", "restore", "deleted_at")) {
            assertFalse(sql.contains(forbidden), "V42 不应含字段：" + forbidden);
        }
    }

    @Test
    @DisplayName("API 形状没有 owner 或审计字段，start_time 固定 snake_case")
    void apiShapesExposeNoOwnerOrAuditColumns() {
        for (Class<?> type : List.of(
                DailyItemCreateRequest.class, DailyItemEditRequest.class, DailyItemView.class)) {
            Set<String> components = Arrays.stream(type.getRecordComponents())
                    .map(RecordComponent::getName)
                    .collect(Collectors.toSet());
            assertFalse(components.contains("ownerId"), type.getSimpleName());
            assertFalse(components.contains("owner_id"), type.getSimpleName());
            assertTrue(components.contains("endTime"), type.getSimpleName());
            assertFalse(components.contains("createdAt"), type.getSimpleName());
            assertFalse(components.contains("updatedAt"), type.getSimpleName());
            assertFalse(components.contains("disabled"), type.getSimpleName());
            assertTrue(components.contains("content"), type.getSimpleName());
            assertTrue(components.contains("startTime"), type.getSimpleName());
            RecordComponent startTime = Arrays.stream(type.getRecordComponents())
                    .filter(component -> component.getName().equals("startTime"))
                    .findFirst().orElseThrow();
            JsonProperty property = Arrays.stream(type.getDeclaredFields())
                    .filter(field -> field.getName().equals("startTime"))
                    .findFirst()
                    .map(field -> field.getAnnotation(JsonProperty.class))
                    .orElse(null);
            if (property == null) {
                property = startTime.getAccessor().getAnnotation(JsonProperty.class);
            }
            assertNotNull(property, type.getSimpleName() + " 的 startTime 必须有 @JsonProperty");
            assertEquals("start_time", property.value(), type.getSimpleName());
        }
    }

    @Test
    @DisplayName("Service 只有 owner id，不依赖角色或权限矩阵")
    void serviceHasNoRoleOrPermissionDependency() {
        for (Constructor<?> constructor : DailyItemService.class.getDeclaredConstructors()) {
            for (Parameter parameter : constructor.getParameters()) {
                assertFalse(isRoleOrPermissionType(parameter.getType()),
                        "Service 构造器不应依赖 " + parameter.getType().getSimpleName());
            }
        }
        for (Field field : DailyItemService.class.getDeclaredFields()) {
            assertFalse(isRoleOrPermissionType(field.getType()),
                    "Service 字段不应依赖 " + field.getType().getSimpleName());
        }
    }

    @Test
    @DisplayName("仓储没有物理删除方法")
    void repositoryExposesNoPhysicalDelete() {
        for (Method method : DailyItemRepository.class.getDeclaredMethods()) {
            String name = method.getName().toLowerCase(Locale.ROOT);
            assertFalse(name.startsWith("delete"), "仓储不应暴露 " + method.getName());
            assertFalse(name.startsWith("remove"), "仓储不应暴露 " + method.getName());
        }
    }

    private static boolean isRoleOrPermissionType(Class<?> type) {
        return type == PermissionService.class
                || type == PermissionEvaluator.class
                || type == Role.class
                || type == PermissionOperation.class
                || type == PermissionResource.class;
    }

    private static String resource(String name) throws IOException {
        try (InputStream input = DailyItemSchemaContractTest.class.getClassLoader()
                .getResourceAsStream(name)) {
            assertNotNull(input, "缺少类路径资源：" + name);
            return new String(input.readAllBytes(), StandardCharsets.UTF_8);
        }
    }
}
