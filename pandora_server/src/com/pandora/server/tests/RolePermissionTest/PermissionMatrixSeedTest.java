package com.pandora.server.tests.RolePermissionTest;

import com.pandora.server.tests.TaskUserTest.FakeTaskUserRepository;

import com.pandora.server.tests.TaskTest.FakeTaskRepository;

import com.pandora.server.tests.TaskTest.FakeTaskOrganizationFacts;

import com.pandora.server.schema.PermissionCriterion;
import com.pandora.server.schema.PermissionOperation;
import com.pandora.server.schema.PermissionResource;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.Task;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.services.RolePermissionModule.OrganizationHierarchy;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.ResourceFacts;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import com.pandora.server.services.RolePermissionModule.PermissionRule;
import com.pandora.server.services.TaskModule.TaskPermission;
import com.pandora.server.services.TaskModule.TaskReviewerResolver;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Instant;
import java.util.EnumSet;
import java.util.HashMap;
import java.util.Map;
import java.util.Set;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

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
public class PermissionMatrixSeedTest {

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
            // V2 保留历史值；任务列的当前权威值由 V50 前向更新为 hie/slf。
            String effective = "task".equals(resource)
                    ? ("view".equals(operation) ? "hie" : "slf")
                    : criterion;
            assertEquals(PermissionCriterion.valueOf(effective),
                    mirror.criterion(Role.valueOf(role),
                            PermissionOperation.valueOf(operation),
                            PermissionResource.valueOf(resource)),
                    role + ":" + operation + ":" + resource);
            checked++;
        }

        assertEquals(20, checked, "任务与团队各 5 个职位 × 2 个操作");

        String v50 = Files.readString(
                Path.of("src/resources/db/migration/V50__task_owner_department.sql"),
                StandardCharsets.UTF_8);
        assertEquals(2, v50.split("UPDATE role_permission", -1).length - 1,
                "V50 只前向更新任务两列");
        assertTrue(v50.contains("SET permission_entity_name = 'hie:view:task'"));
        assertTrue(v50.contains("SET permission_entity_name = 'slf:edit:task'"));
        assertTrue(v50.contains("resource_name = 'task'"));
    }

    @Test
    void v50UpdatesExactlyTenTaskCellsAndLeavesNonTaskRowsUntouched() throws IOException {
        String v2 = Files.readString(
                Path.of("src/resources/db/migration/V2__role_permissions.sql"),
                StandardCharsets.UTF_8);
        Matcher rows = SEED_ROW.matcher(v2);
        Map<String, String> original = new HashMap<>();
        while (rows.find()) {
            original.put(rows.group(1) + ":" + rows.group(5) + ":" + rows.group(6),
                    rows.group(2));
        }
        assertEquals(70, original.size(), "V2 的 70 行是历史矩阵；V33 audit 再补 5 行");

        String v50 = Files.readString(
                Path.of("src/resources/db/migration/V50__task_owner_department.sql"),
                StandardCharsets.UTF_8);
        String[] updates = v50.split("UPDATE role_permission", -1);
        assertEquals(3, updates.length, "V50 只有 view/edit 两条 task 前向更新");
        for (int i = 1; i < updates.length; i++) {
            assertTrue(updates[i].contains("resource_name = 'task'"),
                    "V50 不得改写其他 resource：" + updates[i]);
        }

        Map<String, String> effective = new HashMap<>(original);
        for (Role role : Role.values()) {
            effective.put(role + ":view:task", "hie");
            effective.put(role + ":edit:task", "slf");
        }
        long taskCells = effective.keySet().stream().filter(key -> key.endsWith(":task")).count();
        assertEquals(10, taskCells);
        for (Map.Entry<String, String> entry : original.entrySet()) {
            if (!entry.getKey().endsWith(":task")) {
                assertEquals(entry.getValue(), effective.get(entry.getKey()),
                        "非 task 行不得被 V50 改写：" + entry.getKey());
            }
        }
        for (Role role : Role.values()) {
            assertEquals("hie", effective.get(role + ":view:task"));
            assertEquals("slf", effective.get(role + ":edit:task"));
        }
    }

    @Test
    @DisplayName("任务、团队、部门矩阵权威且任务编辑仍只认当前负责人")
    void taskMatrixAndResponsibleEdit() throws IOException {
        String sql = Files.readString(
                Path.of("src/resources/db/migration/V2__role_permissions.sql"), StandardCharsets.UTF_8);
        Matcher rows = SEED_ROW.matcher(sql);
        Map<String, String> cells = new HashMap<>();
        int checked = 0;
        while (rows.find()) {
            String role = rows.group(1);
            PermissionOperation operation = PermissionOperation.valueOf(rows.group(5));
            PermissionResource resource = PermissionResource.valueOf(rows.group(6));
            if (resource == PermissionResource.task
                    || resource == PermissionResource.team
                    || resource == PermissionResource.dept) {
                cells.put(role + ":" + operation + ":" + resource, rows.group(2));
                checked++;
            }
        }
        assertEquals(30, checked, "三个资源 × 5 个职位 × 2 个操作");

        assertEquals("hie", cells.get("EMPLOYEE:view:task"));
        assertEquals("crt", cells.get("EMPLOYEE:edit:task"));
        assertEquals("hie", cells.get("TEAM_LEAD:view:task"));
        assertEquals("crt", cells.get("TEAM_LEAD:edit:task"));
        assertEquals("hie", cells.get("DEPARTMENT_HEAD:view:task"));
        assertEquals("hie", cells.get("DEPARTMENT_HEAD:edit:task"));
        assertEquals("mng", cells.get("ADMIN:view:task"));
        assertEquals("mng", cells.get("ADMIN:edit:task"));
        assertEquals("mng", cells.get("FOUNDER:edit:task"));

        assertEquals("mng", cells.get("ADMIN:edit:dept"));
        assertEquals("mng", cells.get("FOUNDER:edit:dept"));
        assertEquals("crt", cells.get("DEPARTMENT_HEAD:edit:dept"));
        assertEquals("stp", cells.get("TEAM_LEAD:edit:dept"));
        assertEquals("stp", cells.get("EMPLOYEE:edit:dept"));
        assertEquals("stp", cells.get("EMPLOYEE:edit:team"));
        assertEquals("crt", cells.get("TEAM_LEAD:edit:team"));
        assertEquals("mng", cells.get("DEPARTMENT_HEAD:edit:team"));

        FakeTaskOrganizationFacts facts = new FakeTaskOrganizationFacts()
                .person(1, Role.ADMIN, true, null, null)
                .person(2, Role.FOUNDER, true, null, null)
                .person(3, Role.DEPARTMENT_HEAD, true, 10, null)
                .person(4, Role.TEAM_LEAD, true, 10, 20)
                .person(5, Role.EMPLOYEE, true, 10, 20)
                .person(6, Role.EMPLOYEE, true, 10, 20)
                .department(10, 3L, true)
                .team(20, 10, 4L, true);
        OrganizationHierarchy hierarchy = new OrganizationHierarchy(facts);
        FakeTaskRepository tasks = new FakeTaskRepository();
        TaskPermission permission = new TaskPermission(facts, hierarchy,
                new TaskReviewerResolver(facts, hierarchy), new FakeTaskUserRepository(tasks),
                FakePermissionCriteria.authoritativeMatrix());
        Instant at = Instant.parse("2026-10-01T00:00:00Z");
        Task task = tasks.seed(1, 5, TaskStatus.IN_PROGRESS, at, at.plusSeconds(3600),
                at, null, 10, 5L);

        assertTrue(permission.canEdit(5L, task));
        assertFalse(permission.canEdit(3L, task), "部门负责人即使矩阵为 hie 也不是维护主体");
        assertFalse(permission.canEdit(1L, task), "管理员完全放行也不能代替当前负责人");
        assertFalse(permission.canEdit(2L, task));
        assertFalse(permission.canEdit(4L, task));
        assertFalse(PermissionEvaluator.allows(new UserFact(5L, Role.EMPLOYEE),
                PermissionCriterion.crt, ResourceFacts.ownedBy(new UserFact(6L, Role.EMPLOYEE))));
    }

    @Test
    @DisplayName("既有八类与新增 cust/ectr 资源后缀均可解析，audt 仅用于审计读取")
    void parsesLegacyEightCustomerAndContractResources() {
        // 既有八类必须逐项保留，不能被新增资源替换或删减。
        EnumSet<PermissionResource> legacy = EnumSet.of(
                PermissionResource.user, PermissionResource.task,
                PermissionResource.dept, PermissionResource.team, PermissionResource.jrnl,
                PermissionResource.airp, PermissionResource.goal, PermissionResource.audt);
        assertEquals(8, legacy.size());
        assertEquals(EnumSet.of(PermissionResource.user, PermissionResource.task,
                        PermissionResource.dept, PermissionResource.team, PermissionResource.jrnl,
                        PermissionResource.airp, PermissionResource.goal, PermissionResource.audt,
                        PermissionResource.cust, PermissionResource.ectr),
                EnumSet.allOf(PermissionResource.class));
        assertEquals(10, PermissionResource.values().length);
        assertTrue(PermissionResource.values().length == legacy.size() + 2,
                "既有八类之外只新增 cust/ectr，memb 已退役");
        assertThrows(IllegalArgumentException.class,
                () -> PermissionResource.valueOf("memb"));
        for (PermissionResource resource : PermissionResource.values()) {
            PermissionRule rule = PermissionRule.parse("stp:view:" + resource.name());
            assertEquals(resource, rule.resource());
            assertEquals(PermissionOperation.view, rule.operation());
        }
    }

    @Test
    @DisplayName("既有后缀含义不变")
    void existingResourceMeaningsUnchanged() {
        assertEquals(new PermissionRule(PermissionCriterion.hie, PermissionOperation.edit,
                        PermissionResource.task),
                PermissionRule.parse("hie:edit:task"));
        assertEquals(new PermissionRule(PermissionCriterion.slf, PermissionOperation.edit,
                        PermissionResource.jrnl),
                PermissionRule.parse("slf:edit:jrnl"));
        assertEquals("hie:edit:task", PermissionRule.parse("hie:edit:task").entityName());
    }

    @Test
    @DisplayName("audt 种子只让管理员完全放行")
    void auditSuffixParsesAndSeedsAdminOnly() throws IOException {
        PermissionRule parsed = PermissionRule.parse("mng:view:audt");
        assertEquals(PermissionCriterion.mng, parsed.criterion());
        assertEquals(PermissionOperation.view, parsed.operation());
        assertEquals(PermissionResource.audt, parsed.resource());

        String sql = Files.readString(
                Path.of("src/resources/db/migration/V33__audit_permission.sql"), StandardCharsets.UTF_8);
        Matcher rows = SEED_ROW.matcher(sql);
        Map<Role, String> criteria = new HashMap<>();
        int count = 0;
        while (rows.find()) {
            assertEquals("audt", rows.group(6));
            assertEquals("view", rows.group(5));
            criteria.put(Role.valueOf(rows.group(1)), rows.group(2));
            count++;
        }
        assertEquals(5, count);
        assertEquals("mng", criteria.get(Role.ADMIN));
        for (Role role : Role.values()) {
            if (role != Role.ADMIN) {
                assertEquals("stp", criteria.get(role), role + " 的审计查看必须是拦截");
            }
        }
        assertTrue(criteria.values().stream().noneMatch("hie"::equals));
        assertNotNull(PermissionResource.valueOf("audt"));
    }
}
