package com.pandora.server.tests;

import com.pandora.server.schema.PermissionCriterion;
import com.pandora.server.schema.PermissionOperation;
import com.pandora.server.schema.PermissionResource;
import com.pandora.server.schema.Role;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Set;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

import static org.junit.jupiter.api.Assertions.assertEquals;

/**
 * 测试替身与权威矩阵种子的一致性守卫。
 *
 * <p>{@link FakePermissionCriteria} 是 {@code role_permission} 的内存镜像。镜像本身不产生
 * 权限结论（生产读数据库），但镜像漂移会让任务/团队模块的测试在一个与权威矩阵不同的
 * 世界里变绿。本测试直接读 {@code V2__role_permissions.sql}，逐格对照任务与团队两列。
 *
 * <p>它守不住的是数据库实际执行结果 —— 那由 CI 的 MySQL 契约作业与权限模块的
 * MySQL 测试守卫；本测试只守「镜像与种子文本一致」。
 */
class PermissionMatrixSeedTest {

    private static final Pattern SEED_ROW = Pattern.compile(
            "\\('([A-Z_]+)', '([a-z]+):([a-z]+):([a-z]+)', '([a-z]+)', '([a-z]+)', FALSE\\)");

    @Test
    @DisplayName("替身逐格镜像种子中的任务与团队两列")
    void fakeMatrixMirrorsSeedForTaskAndTeam() throws IOException {
        String sql = Files.readString(
                Path.of("src/resources/db/migration/V2__role_permissions.sql"), StandardCharsets.UTF_8);
        Matcher rows = SEED_ROW.matcher(sql);
        FakePermissionCriteria mirror = FakePermissionCriteria.authoritativeMatrix();

        int checked = 0;
        while (rows.find()) {
            String role = rows.group(1);
            String criterion = rows.group(2);
            String operation = rows.group(5);
            String resource = rows.group(6);
            assertEquals(operation, rows.group(3), "权限实体的操作段与列值必须一致");
            if (!Set.of("task", "team").contains(resource)) {
                continue;
            }
            assertEquals(PermissionCriterion.valueOf(criterion),
                    mirror.criterion(Role.valueOf(role),
                            PermissionOperation.valueOf(operation),
                            PermissionResource.valueOf(resource)),
                    role + ":" + operation + ":" + resource);
            checked++;
        }

        assertEquals(20, checked, "任务与团队各 5 个职位 × 2 个操作");
    }
}
