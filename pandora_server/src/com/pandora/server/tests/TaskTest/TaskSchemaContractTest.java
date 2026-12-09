package com.pandora.server.tests.TaskTest;
import com.pandora.server.tests.NotificationTest.NotificationApiMysqlTest;
import com.pandora.server.tests.shared.TargetSchemaContractTest;

import com.pandora.server.repositories.NotificationRepository.NotificationUserRepository;
import com.pandora.server.repositories.UserRepository.AuthSessionRepository;
import com.pandora.server.services.shared.TargetSchemaContractValidator.ColumnFact;
import com.pandora.server.services.shared.TargetSchemaContractValidator.Route;
import java.io.InputStream;
import java.util.Optional;
import java.util.UUID;

import com.pandora.server.controller.TaskController;
import com.pandora.server.repositories.AIReportRepository.AIReportAttemptRepository;
import com.pandora.server.repositories.AIReportRepository.AIReportRepository;

import com.pandora.server.repositories.AdminAuditLogRepository.BusinessAuditLogRepository;
import com.pandora.server.repositories.CommentRepository.CommentRepository;
import com.pandora.server.repositories.DailyItemRepository.DailyItemRepository;
import com.pandora.server.repositories.DepartmentRepository.DepartmentRepository;
import com.pandora.server.repositories.GoalRepository.GoalHomeRepository;
import com.pandora.server.repositories.GoalRepository.GoalHomeSlotRepository;
import com.pandora.server.repositories.GoalRepository.GoalRepository;
import com.pandora.server.repositories.JournalRepository.JournalRepository;
import com.pandora.server.repositories.NotificationRepository.NotificationRepository;
import com.pandora.server.repositories.RolePermissionRepository.RolePermissionRepository;
import com.pandora.server.repositories.TagRepository.TagRepository;
import com.pandora.server.repositories.TagTargetRepository.TagTargetRepository;
import com.pandora.server.repositories.TaskUserRepository.TaskHomeRepository;
import com.pandora.server.repositories.TaskUserRepository.TaskHomeSlotRepository;
import com.pandora.server.repositories.TaskUserRepository.TaskPinRepository;
import com.pandora.server.repositories.TaskRepository.TaskRepository;
import com.pandora.server.repositories.TaskUserRepository.TaskUserRepository;
import com.pandora.server.repositories.TaskHistoryRepository.TaskVersionRepository;
import com.pandora.server.repositories.TeamRepository.TeamRepository;
import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.requests.TaskCreateRequest;
import com.pandora.server.requests.TaskDetailResponse;
import com.pandora.server.requests.TaskEditRequest;
import com.pandora.server.requests.TaskSummaryResponse;
import com.pandora.server.schema.AIReportAttempt;
import com.pandora.server.schema.Comment;
import com.pandora.server.schema.DailyItem;
import com.pandora.server.schema.Department;
import com.pandora.server.schema.Goal;
import com.pandora.server.schema.Journal;
import com.pandora.server.schema.Task;
import com.pandora.server.schema.TaskHome;
import com.pandora.server.schema.TaskHomeSlot;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.schema.TaskUser;
import com.pandora.server.schema.Team;
import com.pandora.server.schema.User;
import com.pandora.server.services.TaskService;
import com.pandora.server.services.shared.TargetSchemaContractValidator;
import com.pandora.server.services.shared.TargetSchemaContractValidator.ContractFacts;
import com.pandora.server.services.shared.TargetSchemaContractValidator.SchemaFacts;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Nested;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.data.jpa.test.autoconfigure.DataJpaTest;
import org.springframework.boot.jdbc.test.autoconfigure.AutoConfigureTestDatabase;
import org.springframework.test.context.jdbc.Sql;
import org.springframework.web.bind.annotation.DeleteMapping;

import java.io.IOException;
import java.io.UncheckedIOException;
import java.lang.reflect.Field;
import java.lang.reflect.Method;
import java.lang.reflect.RecordComponent;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.regex.Pattern;
import java.util.stream.Collectors;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;
import com.pandora.server.schema.AIReport;
import com.pandora.server.repositories.AdminAuditLogRepository.AuditActorFactsAdapter;
import com.pandora.server.schema.AuthSession;
import com.pandora.server.schema.BusinessAuditLog;
import com.pandora.server.schema.GoalHome;
import com.pandora.server.schema.GoalHomeSlot;
import com.pandora.server.repositories.shared.LogicalRepository;
import com.pandora.server.schema.Notification;
import com.pandora.server.schema.NotificationUser;
import com.pandora.server.repositories.UserDepartmentRepository.OrganizationWriteGuardRepository;
import com.pandora.server.schema.RolePermission;
import com.pandora.server.schema.TagTarget;
import com.pandora.server.repositories.TaskRepository.TaskOrganizationJdbcAdapter;
import com.pandora.server.schema.TaskPin;
import com.pandora.server.schema.TaskVersion;
import com.pandora.server.repositories.UserRepository.UserLifecycleLockAdapter;
import com.pandora.server.repositories.UserRepository.UserNamesAdapter;
import com.pandora.server.schema.Tag;

/**
 * 任务结构合同：五态取值集合、任务表没有来源/进度/优先级列、
 * 派生截止列不进入接口、审核范围没有部署期开关。
 */
public class TaskSchemaContractTest {

    @Test
    @DisplayName("任务状态恰好五态，且不存在优先级取值")
    void taskStatusValueSetIsClosed() {
        assertEquals(Set.of("PENDING_REVIEW", "REJECTED", "IN_PROGRESS", "TO_BE_CLOSED", "CLOSED"),
                Arrays.stream(TaskStatus.values()).map(Enum::name).collect(Collectors.toSet()));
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
    @DisplayName("任务归属列非空、负责人初始化且 disabled 已前向删除")
    void taskOwnershipColumnsAndResponsibleDefaults() throws Exception {
        Set<String> fields = Arrays.stream(Task.class.getDeclaredFields())
                .map(Field::getName).collect(Collectors.toSet());
        assertTrue(fields.contains("departmentId"));
        assertTrue(fields.contains("responsibleUserId"));
        assertFalse(fields.contains("disabled"), "独立删除字段必须退役");
        assertFalse(Arrays.stream(Task.class.getDeclaredMethods())
                        .anyMatch(method -> method.getName().equals("disable")
                                || method.getName().equals("isDisabled")),
                "任务实体不得保留独立删除方法");

        String v50 = resource("db/migration/V50__task_owner_department.sql");
        assertTrue(v50.contains("responsible_user_id = creator_id"));
        assertTrue(v50.contains("MODIFY COLUMN department_id INT UNSIGNED NOT NULL"));
        assertTrue(v50.contains("MODIFY COLUMN responsible_user_id BIGINT NOT NULL"));
        assertTrue(v50.contains("DROP COLUMN disabled"));
        assertFalse(v50.contains("' + '"), "MySQL 迁移不得用 + 拼接动态 SQL");
        assertTrue(v50.contains("USE_DEPARTMENT"));
        assertTrue(v50.contains("leader.team_id IS NULL"));
    }

    @Test
    @DisplayName("V50 只追加前向迁移，不改写既有任务迁移")
    void nonNullOwnershipAndMigrationCheck() throws Exception {
        String v16 = resource("db/migration/V16__task.sql");
        String v17 = resource("db/migration/V17__task_user.sql");
        String v50 = resource("db/migration/V50__task_owner_department.sql");
        assertTrue(v16.contains("disabled"));
        assertTrue(v17.contains("disabled"));
        assertTrue(v50.contains("task_responsible_backfill_check"));
        assertTrue(v50.contains("ck_task_department_unresolved"));
        assertTrue(v50.contains("fk_task_department"));
        assertTrue(v50.contains("fk_task_responsible_user"));
    }

    @Test
    @DisplayName("按创建者 rank 的旧审核策略类型与装配已真实退役")
    void reviewPolicyTypeIsRetired() throws Exception {
        Path retiredSource = Path.of("src/com/pandora/server/services/TaskReviewPolicy.java");
        assertFalse(Files.exists(retiredSource), "旧 TaskReviewPolicy 源文件必须删除，而非保留空兼容壳");

        try (var sources = Files.walk(Path.of("src/com/pandora/server"))) {
            List<String> references = sources
                    .filter(path -> path.toString().endsWith(".java"))
                    .filter(path -> !path.getFileName().toString()
                            .equals("TaskSchemaContractTest.java"))
                    .filter(path -> {
                        try {
                            String source = Files.readString(path, StandardCharsets.UTF_8);
                            return source.contains(
                                    "import com.pandora.server.services.TaskReviewPolicy;")
                                    || source.contains("new TaskReviewPolicy")
                                    || source.contains("TaskReviewPolicy.class")
                                    || source.contains("TaskReviewPolicy.");
                        } catch (IOException failure) {
                            throw new UncheckedIOException(failure);
                        }
                    })
                    .map(Path::toString)
                    .collect(Collectors.toList());
            assertTrue(references.isEmpty(), () -> "旧审核策略仍有生产/测试引用：" + references);
        }

        String config = resource("application.yml");
        assertFalse(config.lines().anyMatch(line ->
                        line.toLowerCase(Locale.ROOT).matches(".*review.*(start|level|layer).*")),
                "部署配置不应出现审核起始层");
    }

    @Test
    @DisplayName("目标 schema/契约启动校验：合法目标通过，半模型与旧入口逐项拒绝")
    void startupSchemaContractRejectsLegacyAndHalfModel() {
        FakeContract clean = new FakeContract();
        assertTrue(validate(FakeSchema.target(), clean).isEmpty(),
                "完整目标 schema 且无旧 bean/路由时应通过");

        assertRejected(FakeSchema.target().withoutColumn("app_user", "department_id"), clean,
                "app_user.department_id", "不存在");
        assertRejected(FakeSchema.target().withType("app_user", "team_id", "bigint"), clean,
                "app_user.team_id", "INT UNSIGNED");
        assertRejected(FakeSchema.target().withNullable("task", "responsible_user_id", true), clean,
                "task.responsible_user_id", "NOT NULL");
        assertRejected(FakeSchema.target().withTable("user_department"), clean,
                "user_department", "未退役");
        assertRejected(FakeSchema.target().withTable("user_team"), clean,
                "user_team", "未退役");
        assertRejected(FakeSchema.target().withColumn("task", "disabled", "tinyint", false), clean,
                "task.disabled", "未退役");
        assertRejected(FakeSchema.target(), new FakeContract().bean("userDepartmentRepository"),
                "userDepartmentRepository", "旧模型");
        assertRejected(FakeSchema.target(),
                new FakeContract().beanType("com.pandora.server.services.UserTeamService"),
                "UserTeamService", "旧模型");
        assertRejected(FakeSchema.target(), new FakeContract()
                        .route("GET", "/api/user-departments"),
                "GET /api/user-departments", "旧部门归属");
        assertRejected(FakeSchema.target(), new FakeContract()
                        .route("GET", "/api/users/{userId}/teams"),
                "GET /api/users/{userId}/teams", "旧用户团队");
        assertRejected(FakeSchema.target(), new FakeContract()
                        .route("POST", "/api/teams/{teamId}/members"),
                "POST /api/teams/{teamId}/members", "旧团队");
        assertRejected(FakeSchema.target(), new FakeContract()
                        .route("DELETE", "/api/tasks/{taskId}"),
                "DELETE /api/tasks/{taskId}", "独立删除");

        FakeSchema halfModel = FakeSchema.target()
                .withTable("user_department")
                .withColumn("task", "disabled", "tinyint", false);
        FakeContract legacyContract = new FakeContract()
                .bean("userTeamRepository")
                .route("GET", "/api/users/{userId}/teams");
        List<String> combined = validate(halfModel, legacyContract);
        assertTrue(combined.size() >= 3, () -> "并列事实应一次报告完整，而不是只报第一项：" + combined);

        // 新单值命令使用 UserTeam 字样与 /team 单数路由，不得被旧模型名单误伤。
        assertTrue(validate(FakeSchema.target(), new FakeContract()
                        .bean("userTeamCommandService")
                        .beanType("com.pandora.server.services.UserTeamCommandService")
                        .route("PUT", "/api/users/{userId}/team")
                        .route("PUT", "/api/users/{userId}/department")
                        .route("PUT", "/api/teams/{teamId}/leader")
                        .route("PUT", "/api/tasks/{taskId}/assignees")).isEmpty(),
                "目标新命令 bean/路由不是已退役的旧多值模型");
    }

    @Test
    @DisplayName("task.disabled 与任务 DELETE 路由退役，task_user.disabled 不受影响")
    void taskDisabledColumnIsRetired() {
        Set<String> fields = Arrays.stream(Task.class.getDeclaredFields())
                .map(Field::getName)
                .collect(Collectors.toSet());
        assertFalse(fields.contains("disabled"), "Task 不得保留 disabled 字段");
        assertFalse(Arrays.stream(Task.class.getDeclaredMethods())
                        .anyMatch(method -> method.getName().equals("disable")
                                || method.getName().equals("isDisabled")),
                "Task 不得保留独立删除方法");

        FakeSchema target = FakeSchema.target();
        assertTrue(target.column("task_user", "disabled").isPresent(),
                "task_user 自身的 disabled 不属于本次退役");
        assertTrue(target.column("notification_user", "deleted").isPresent(),
                "通知个人删除字段继续沿用既有列");
        assertTrue(validate(target, new FakeContract()).isEmpty());

        assertRejected(FakeSchema.target().withColumn("task", "disabled", "tinyint", false),
                new FakeContract(), "task.disabled", "未退役");
        assertRejected(FakeSchema.target(), new FakeContract()
                        .route("DELETE", "/api/tasks/{taskId}"),
                "DELETE /api/tasks/{taskId}", "独立删除");
        assertTrue(validate(FakeSchema.target(), new FakeContract()
                                .route("GET", "/api/tasks/{taskId}")).isEmpty(),
                "任务的普通 GET 路由不是独立删除接口");
    }

    @Test
    @DisplayName("任务归档只由部门删除派生，不新增任何独立归档列")
    void archiveDerivedOnlyFromDepartmentDeletion() {
        Set<String> fields = Arrays.stream(Task.class.getDeclaredFields())
                .map(Field::getName)
                .collect(Collectors.toSet());
        assertFalse(fields.stream().anyMatch(name -> name.toLowerCase(Locale.ROOT).startsWith("archive")),
                "Task 不得有 archived/archiveStatus/archivedAt 等独立归档字段");
        assertFalse(fields.contains("disabled"), "归档不通过任务自身的删除标记派生");
        assertTrue(fields.contains("departmentId"), "归档只能由 task.department_id 指向的部门事实派生");

        FakeSchema target = FakeSchema.target();
        assertTrue(target.column("department", "status").isPresent(),
                "部门自身的逻辑删除字段继续表达组织事实");
        assertTrue(validate(target, new FakeContract()).isEmpty());
        for (String column : List.of("archived", "archive_status", "archived_at", "archive_source")) {
            assertRejected(FakeSchema.target().withColumn("task", column, "varchar", true),
                    new FakeContract(), "task." + column, "归档");
        }
    }

    @Test
    @DisplayName("当前任务测试建表/fixture/查询不恢复 task.disabled，旧迁移与非法 target 负测除外")
    void currentFixturesDoNotRestoreTaskDisabled() throws Exception {
        List<String> violations = new ArrayList<>();
        try (var paths = Files.walk(Path.of("src/com/pandora/server/tests"))) {
            for (Path path : paths.filter(file -> file.toString().endsWith(".java"))
                    .sorted().toList()) {
                String name = path.getFileName().toString();
                if (name.equals("TaskSchemaContractTest.java")
                        || name.equals("TargetSchemaContractTest.java")) {
                    // 本类保留退役断言；TargetSchemaContractTest 故意构造非法 task.disabled
                    // 目标 schema 来验证启动校验拒绝，两者都不是当前 fixture 依赖。
                    continue;
                }
                String source = Files.readString(path, StandardCharsets.UTF_8);
                if (isImmutableMigrationTest(source)) {
                    // 迁移测试在 Flyway 的旧目标版本上构造历史数据，属于不可变旧迁移证据。
                    continue;
                }
                if (dependsOnTaskDisabled(source)) {
                    violations.add(name);
                }
            }
        }

        assertTrue(fieldNames(Tag.class).contains("disabled"),
                "Tag.disabled 是标签自身合同，不属于任务删除列退役");
        assertTrue(fieldNames(TaskUser.class).contains("disabled"),
                "task_user.disabled 是关系自身合同，不属于任务删除列退役");
        assertTrue(resource("db/migration/V16__task.sql").contains("disabled"),
                "既有 V16 迁移不可变，仍保留当时的 task.disabled 列");
        assertTrue(resource("db/migration/V50__task_owner_department.sql")
                        .contains("DROP COLUMN disabled"),
                "V50 前向迁移必须直接删除 task.disabled");

        assertTrue(violations.isEmpty(), () -> "当前任务测试仍依赖已退役 task.disabled："
                + violations
                + "。不可变旧迁移与故意构造非法 target schema 的负测已排除；"
                + "以上文件均需父审协调共享 fixture 修复，其中 NotificationApiMysqlTest 的 "
                + "update task set disabled=true 为已知项；本测试未跳过这些文件，也不以此虚绿。");
    }

    @Test
    @DisplayName("业务实体与 task_user 只做逻辑删除，Task 无 disabled 与独立删除入口")
    void logicalDeleteOnlyConstraints() {
        Set<String> taskFields = fieldNames(Task.class);
        assertFalse(taskFields.contains("disabled"), "Task 无独立删除字段");
        assertFalse(taskFields.contains("deleted"), "Task 不得以 deleted 变体恢复独立删除");

        Set<String> taskMethods = methodNames(Task.class);
        assertFalse(taskMethods.contains("disable"), "Task 无 disable()");
        assertFalse(taskMethods.contains("isDisabled"), "Task 无 isDisabled()");
        assertTrue(taskMethods.stream().noneMatch(name -> name.startsWith("delete")),
                "Task 无删除方法：" + taskMethods);

        assertTrue(fieldNames(TaskUser.class).contains("disabled"),
                "task_user 自身的失效字段仍在");
        assertTrue(methodNames(TaskUser.class).containsAll(Set.of("disable", "enable", "isDisabled")),
                "关系失效/复活仍走同一行的 disabled：" + methodNames(TaskUser.class));
        for (Class<?> entity : List.of(Tag.class, Journal.class, DailyItem.class,
                Goal.class, AIReportAttempt.class)) {
            assertTrue(fieldNames(entity).contains("disabled"),
                    entity.getSimpleName() + " 自身的失效字段不属于任务退役");
        }
        assertTrue(fieldNames(Comment.class).contains("legacyDisabled"),
                "评论旧 disabled 仅保留为只读历史过滤字段");
        assertTrue(fieldNames(Department.class).contains("status"),
                "部门逻辑删除字段继续表达组织事实");
        assertTrue(fieldNames(Team.class).contains("status"),
                "团队逻辑删除字段继续表达组织事实");
        assertTrue(fieldNames(User.class).contains("status"),
                "用户在职/离职字段继续表达人员事实");

        for (Class<?> repository : List.of(
                TaskRepository.class, TaskUserRepository.class, UserRepository.class,
                DepartmentRepository.class, TeamRepository.class,
                NotificationRepository.class, NotificationUserRepository.class,
                CommentRepository.class, JournalRepository.class, DailyItemRepository.class,
                GoalRepository.class, GoalHomeRepository.class, GoalHomeSlotRepository.class,
                AIReportRepository.class, AIReportAttemptRepository.class,
                TagRepository.class, TagTargetRepository.class, TaskPinRepository.class,
                TaskHomeRepository.class, TaskHomeSlotRepository.class,
                RolePermissionRepository.class,
                BusinessAuditLogRepository.class, AuthSessionRepository.class,
                TaskVersionRepository.class)) {
            assertNoPhysicalDelete(repository);
        }

        assertEquals(Set.of("id", "revision", "disabled"), fieldNames(TaskHome.class),
                "TaskHome 必须完整映射 V24 三列");
        assertEquals(Set.of("position", "taskId", "displayed", "disabled"),
                fieldNames(TaskHomeSlot.class), "TaskHomeSlot 必须完整映射 V24 四列");
        assertFalse(methodNames(TaskHome.class).stream().anyMatch(name -> name.startsWith("set")),
                "TaskHome 不得暴露 setter");
        assertFalse(methodNames(TaskHomeSlot.class).stream().anyMatch(name -> name.startsWith("set")),
                "TaskHomeSlot 不得暴露 setter");
        for (Class<?> repository : List.of(TaskHomeRepository.class, TaskHomeSlotRepository.class)) {
            assertTrue(methodNames(repository).stream().noneMatch(name ->
                            name.startsWith("save") || name.startsWith("update")
                                    || name.startsWith("delete") || name.startsWith("remove")),
                    repository.getSimpleName() + " 必须是窄只读仓储：" + methodNames(repository));
        }

        assertTrue(methodNames(TaskService.class).stream()
                        .noneMatch(name -> name.startsWith("delete") || name.equals("disable")
                                || name.equals("remove") || name.equals("purge")),
                "TaskService 无独立删除入口：" + methodNames(TaskService.class));
        assertTrue(Arrays.stream(TaskController.class.getDeclaredMethods())
                        .noneMatch(method -> method.isAnnotationPresent(DeleteMapping.class)),
                "TaskController 无任务 DELETE 映射");
    }

    @Test
    @DisplayName("32 张目标当前表各有唯一实体/仓储文件，旧 UserDepartment*/UserTeam* 退役")
    void activeTablesHaveEntityAndRepository() throws Exception {
        Map<String, List<String>> target = new LinkedHashMap<>();
        target.put("department", List.of("schema/Department.java",
                "repositories/DepartmentRepository/DepartmentRepository.java"));
        target.put("team", List.of("schema/Team.java", "repositories/TeamRepository/TeamRepository.java"));
        target.put("app_user", List.of("schema/User.java", "repositories/UserRepository/UserRepository.java"));
        target.put("task", List.of("schema/Task.java", "repositories/TaskRepository/TaskRepository.java"));
        target.put("task_user", List.of("schema/TaskUser.java",
                "repositories/TaskUserRepository/TaskUserRepository.java"));
        target.put("notification", List.of("schema/Notification.java",
                "repositories/NotificationRepository/NotificationRepository.java"));
        target.put("notification_user", List.of("schema/NotificationUser.java",
                "repositories/NotificationRepository/NotificationUserRepository.java"));
        target.put("task_pin", List.of("schema/TaskPin.java",
                "repositories/TaskUserRepository/TaskPinRepository.java"));
        target.put("task_version", List.of("schema/TaskVersion.java",
                "repositories/TaskHistoryRepository/TaskVersionRepository.java"));
        target.put("tag_target", List.of("schema/TagTarget.java",
                "repositories/TagTargetRepository/TagTargetRepository.java"));
        target.put("ai_report", List.of("schema/AIReport.java",
                "repositories/AIReportRepository/AIReportRepository.java"));
        target.put("ai_report_attempt", List.of("schema/AIReportAttempt.java",
                "repositories/AIReportRepository/AIReportAttemptRepository.java"));
        target.put("auth_session", List.of("schema/AuthSession.java",
                "repositories/UserRepository/AuthSessionRepository.java"));
        target.put("business_audit_log", List.of("schema/BusinessAuditLog.java",
                "repositories/AdminAuditLogRepository/BusinessAuditLogRepository.java"));
        target.put("comment", List.of("schema/Comment.java",
                "repositories/CommentRepository/CommentRepository.java"));
        target.put("daily_item", List.of("schema/DailyItem.java",
                "repositories/DailyItemRepository/DailyItemRepository.java"));
        target.put("goal", List.of("schema/Goal.java", "repositories/GoalRepository/GoalRepository.java"));
        target.put("goal_home", List.of("schema/GoalHome.java",
                "repositories/GoalRepository/GoalHomeRepository.java"));
        target.put("goal_home_slot", List.of("schema/GoalHomeSlot.java",
                "repositories/GoalRepository/GoalHomeSlotRepository.java"));
        target.put("journal", List.of("schema/Journal.java",
                "repositories/JournalRepository/JournalRepository.java"));
        target.put("role_permission", List.of("schema/RolePermission.java",
                "repositories/RolePermissionRepository/RolePermissionRepository.java"));
        target.put("tag", List.of("schema/Tag.java", "repositories/TagRepository/TagRepository.java"));
        target.put("task_home", List.of("schema/TaskHome.java",
                "repositories/TaskUserRepository/TaskHomeRepository.java"));
        target.put("task_home_slot", List.of("schema/TaskHomeSlot.java",
                "repositories/TaskUserRepository/TaskHomeSlotRepository.java"));
        target.put("task_handover_request", List.of("schema/TaskHandoverRequest.java",
                "repositories/TaskRepository/TaskHandoverRepository.java"));
        target.put("customer", List.of("schema/Customer.java",
                "repositories/CustomerRepository/CustomerRepository.java"));
        target.put("membership", List.of("schema/Membership.java",
                "repositories/MembershipRepository/MembershipRepository.java"));
        target.put("customer_membership", List.of("schema/CustomerMembership.java",
                "repositories/CustomerMembershipRepository/CustomerMembershipRepository.java"));
        target.put("customer_user", List.of("schema/CustomerUser.java",
                "repositories/CustomerUserRepository/CustomerUserRepository.java"));
        target.put("customer_task", List.of("schema/CustomerTask.java",
                "repositories/CustomerTaskRepository/CustomerTaskRepository.java"));
        target.put("employee_contract", List.of("schema/EmployeeContract.java",
                "repositories/EmployeeContractRepository/EmployeeContractRepository.java"));
        target.put("liaison", List.of("schema/Liaison.java",
                "repositories/CustomerLiaisonRepository/CustomerLiaisonRepository.java"));
        assertEquals(32, target.size(), "全目标当前表清单必须恰好 32 张");
        assertEquals(32, target.values().stream().map(files -> files.get(1)).distinct().count(),
                "每张目标表必须对应唯一仓储文件");

        for (Map.Entry<String, List<String>> entry : target.entrySet()) {
            String table = entry.getKey();
            Path entity = Path.of("src/com/pandora/server", entry.getValue().get(0));
            Path repository = Path.of("src/com/pandora/server", entry.getValue().get(1));
            assertTrue(Files.exists(entity), table + " 缺少唯一实体文件：" + entity);
            assertTrue(Files.exists(repository), table + " 缺少唯一仓储文件：" + repository);
            assertTrue(Files.readString(entity, StandardCharsets.UTF_8).contains("\"" + table + "\""),
                    entity + " 未声明 @Table(name = \"" + table + "\")");
            String entityName = entity.getFileName().toString().replace(".java", "");
            assertTrue(Files.readString(repository, StandardCharsets.UTF_8).contains(entityName),
                    repository + " 未访问对应实体 " + entityName);
        }

        Map<String, Long> entityCounts = new LinkedHashMap<>();
        try (var paths = Files.list(Path.of("src/com/pandora/server/schema"))) {
            for (Path path : paths.filter(file -> file.toString().endsWith(".java")).toList()) {
                String source = Files.readString(path, StandardCharsets.UTF_8);
                for (String table : target.keySet()) {
                    Pattern declaration = Pattern.compile(
                            "@Table\\s*\\(\\s*name\\s*=\\s*\"" + Pattern.quote(table) + "\"");
                    if (declaration.matcher(source).find()) {
                        entityCounts.merge(table, 1L, Long::sum);
                    }
                }
            }
        }
        for (String table : target.keySet()) {
            assertEquals(1L, entityCounts.getOrDefault(table, 0L),
                    table + " 必须有且仅有一个实体文件：" + entityCounts);
        }

        assertFalse(target.containsKey("user_department"), "旧归属表不属于目标当前表");
        assertFalse(target.containsKey("user_team"), "旧归属表不属于目标当前表");

        List<String> retired = List.of(
                "schema/UserDepartment.java",
                "schema/UserTeam.java",
                "repositories/UserDepartmentRepository.java",
                "repositories/UserDepartmentUpsertRepository.java",
                "repositories/UserDepartmentUpsertRepositoryImpl.java",
                "repositories/UserTeamRepository.java",
                "repositories/UserTeamUpsertRepository.java",
                "repositories/UserTeamUpsertRepositoryImpl.java");
        List<String> failures = new ArrayList<>();
        Set<String> expectedRepositories = new LinkedHashSet<>(
                target.values().stream()
                        .map(files -> Path.of(files.get(1)).getFileName().toString())
                        .toList());
        expectedRepositories.addAll(Set.of(
                "LogicalRepository.java", "package-info.java",
                "OrganizationWriteGuardRepository.java", "TaskOrganizationJdbcAdapter.java",
                "AuditActorFactsAdapter.java", "UserLifecycleLockAdapter.java", "UserNamesAdapter.java",
                "UserTeamMembershipAdapter.java", "PersistenceContextRepository.java",
                "SchemaFactsRepository.java"));
        Set<String> actualRepositories = new LinkedHashSet<>();
        try (var paths = Files.walk(Path.of("src/com/pandora/server/repositories"))) {
            paths.filter(file -> file.toString().endsWith(".java"))
                    .forEach(file -> actualRepositories.add(file.getFileName().toString()));
        }
        assertEquals(expectedRepositories, actualRepositories,
                "repositories 目录必须是一表一仓储，另仅允许既有基础设施文件；"
                        + "不得新增无对应表的业务查询仓储");
        for (String file : retired) {
            if (Files.exists(Path.of("src/com/pandora/server", file))) {
                failures.add("旧文件仍存在：" + file);
            }
        }
        try (var paths = Files.walk(Path.of("src/com/pandora/server/repositories"))) {
            for (Path path : paths.filter(file -> file.toString().endsWith(".java")).toList()) {
                String name = path.getFileName().toString();
                if (name.startsWith("UserDepartment") || name.startsWith("UserTeam")) {
                    continue;
                }
                String source = Files.readString(path, StandardCharsets.UTF_8);
                source = source.replaceAll("(?m)^package [\\w.]+;", "");
                if (Pattern.compile("\\b(?:UserDepartment|UserTeam)(?:UpsertRepositoryImpl|UpsertRepository|Repository)?\\b(?!\\.)")
                        .matcher(source).find()) {
                    failures.add("当前仓储仍引用旧模型：" + name);
                }
            }
        }
        assertTrue(failures.isEmpty(), () -> "A 外部依赖（data-access 旧模型未退役）："
                + failures
                + "；待 A 分块合入 V52 后删除。本批不删 A 文件、不实现 A、"
                + "不使用 skip/assume 绕过，也不声称目标已全完成。");
    }

    @Nested
    @DataJpaTest(properties = {
            "spring.config.import=",
            "spring.flyway.enabled=false",
            "spring.jpa.hibernate.ddl-auto=none",
            "spring.jpa.database-platform=org.hibernate.community.dialect.SQLiteDialect",
            "spring.datasource.url=jdbc:sqlite:file:task-home-mapping?mode=memory&cache=shared&busy_timeout=10000",
            "spring.datasource.driver-class-name=org.sqlite.JDBC",
            "spring.datasource.hikari.maximum-pool-size=2",
            "spring.datasource.hikari.minimum-idle=1",
            "spring.datasource.hikari.pool-name=pandora-task-home-schema-pool"
    })
    @AutoConfigureTestDatabase(replace = AutoConfigureTestDatabase.Replace.NONE)
    @Sql(statements = {
            "DROP TABLE IF EXISTS task_home_slot",
            "DROP TABLE IF EXISTS task_home",
            "DROP TABLE IF EXISTS task",
            "CREATE TABLE task_home (id BIGINT NOT NULL PRIMARY KEY, "
                    + "revision BIGINT NOT NULL DEFAULT 0, disabled BOOLEAN NOT NULL DEFAULT FALSE)",
            "CREATE TABLE task (id BIGINT NOT NULL PRIMARY KEY)",
            "CREATE TABLE task_home_slot (position INT NOT NULL PRIMARY KEY, task_id BIGINT NULL, "
                    + "displayed BOOLEAN NOT NULL DEFAULT TRUE, disabled BOOLEAN NOT NULL DEFAULT TRUE, "
                    + "CONSTRAINT fk_task_home_slot_task FOREIGN KEY(task_id) REFERENCES task(id), "
                    + "CONSTRAINT ck_task_home_slot_position CHECK(position BETWEEN 0 AND 9))",
            "INSERT INTO task_home(id, revision, disabled) VALUES (1, 7, 0)",
            "INSERT INTO task_home_slot(position, task_id, displayed, disabled) "
                    + "VALUES (0, NULL, 1, 1), (1, NULL, 0, 0)"
    })
    class TaskHomeMappingSqliteTest {

        @Autowired
        TaskHomeRepository homes;

        @Autowired
        TaskHomeSlotRepository slots;

        @Test
        void readsActualV24ColumnsThroughReadOnlyRepositories() {
            TaskHome home = homes.findById(1L).orElseThrow();
            assertEquals(1L, home.getId());
            assertEquals(7L, home.getRevision());
            assertFalse(home.isDisabled());

            TaskHomeSlot first = slots.findById(0).orElseThrow();
            assertEquals(0, first.getPosition());
            assertNull(first.getTaskId());
            assertTrue(first.isDisplayed());
            assertTrue(first.isDisabled());

            TaskHomeSlot second = slots.findById(1).orElseThrow();
            assertEquals(1, second.getPosition());
            assertNull(second.getTaskId());
            assertFalse(second.isDisplayed());
            assertFalse(second.isDisabled());
        }
    }

    private static List<String> validate(SchemaFacts schema, ContractFacts contract) {
        return TargetSchemaContractValidator.inspect(schema, contract);
    }

    private static void assertRejected(SchemaFacts schema, ContractFacts contract, String... fragments) {
        List<String> failures = validate(schema, contract);
        assertFalse(failures.isEmpty(), () -> "应拒绝但校验通过：" + fragments);
        assertTrue(failures.stream().anyMatch(failure -> containsAll(failure, fragments)),
                () -> "未找到同时包含 " + Arrays.toString(fragments) + " 的明确错误：" + failures);
    }

    private static Set<String> fieldNames(Class<?> type) {
        return Arrays.stream(type.getDeclaredFields())
                .map(Field::getName)
                .collect(Collectors.toSet());
    }

    private static Set<String> methodNames(Class<?> type) {
        return Arrays.stream(type.getDeclaredMethods())
                .map(Method::getName)
                .collect(Collectors.toSet());
    }

    private static void assertNoPhysicalDelete(Class<?> repository) {
        List<String> exposed = Arrays.stream(repository.getMethods())
                .map(Method::getName)
                .filter(name -> name.startsWith("delete") || name.startsWith("remove")
                        || name.startsWith("purge") || name.startsWith("truncate"))
                .toList();
        assertTrue(exposed.isEmpty(),
                repository.getSimpleName() + " 暴露业务实体/关系物理删除方法：" + exposed);
    }

    private static boolean isImmutableMigrationTest(String source) {
        return source.contains("Flyway.configure()") && source.contains(".target(");
    }

    private static boolean dependsOnTaskDisabled(String source) {
        String lower = source.toLowerCase(Locale.ROOT);
        Pattern createTask = Pattern.compile("create\\s+table\\s+task\\s*\\((.*?)\\)",
                Pattern.DOTALL);
        if (createTask.matcher(lower).results()
                .anyMatch(match -> match.group(1).contains("disabled"))) {
            return true;
        }
        Pattern mutation = Pattern.compile(
                "(?:insert\\s+into\\s+task|update\\s+task|alter\\s+table\\s+task)(?![A-Za-z0-9_])",
                Pattern.DOTALL);
        var matcher = mutation.matcher(lower);
        while (matcher.find()) {
            int end = lower.length();
            for (int index = matcher.start(); index < lower.length(); index++) {
                char current = lower.charAt(index);
                if (current == ';' || current == '"') {
                    end = index;
                    break;
                }
            }
            if (lower.substring(matcher.start(), end).contains("disabled")) {
                return true;
            }
        }
        return false;
    }

    private static boolean containsAll(String text, String... fragments) {
        for (String fragment : fragments) {
            if (!text.contains(fragment)) {
                return false;
            }
        }
        return true;
    }

    /** 仅测试用的目标 schema 事实；生产 schema 事实由真实 JDBC 读取。 */
    private static final class FakeSchema implements SchemaFacts {

        private final Set<String> tables = new LinkedHashSet<>();
        private final Map<String, Map<String, ColumnFact>> columns = new LinkedHashMap<>();

        static FakeSchema target() {
            return new FakeSchema()
                    .table("department")
                    .table("team")
                    .table("app_user")
                    .table("task")
                    .table("task_user")
                    .table("notification")
                    .table("notification_user")
                    .column("department", "status", "varchar", false)
                    .column("team", "status", "varchar", false)
                    .column("app_user", "department_id", "int unsigned", true)
                    .column("app_user", "team_id", "int unsigned", true)
                    .column("task", "department_id", "int unsigned", false)
                    .column("task", "responsible_user_id", "bigint", false)
                    .column("task_user", "disabled", "tinyint", false)
                    .column("notification_user", "deleted", "tinyint", false);
        }

        FakeSchema table(String table) {
            tables.add(table);
            columns.computeIfAbsent(table, ignored -> new LinkedHashMap<>());
            return this;
        }

        FakeSchema column(String table, String column, String type, boolean nullable) {
            table(table);
            columns.get(table).put(column, new ColumnFact(type, type, nullable));
            return this;
        }

        FakeSchema withTable(String table) {
            return table(table);
        }

        FakeSchema withColumn(String table, String column, String type, boolean nullable) {
            return column(table, column, type, nullable);
        }

        FakeSchema withoutColumn(String table, String column) {
            Map<String, ColumnFact> tableColumns = columns.get(table);
            if (tableColumns != null) {
                tableColumns.remove(column);
            }
            return this;
        }

        FakeSchema withType(String table, String column, String type) {
            ColumnFact previous = columns.get(table).get(column);
            columns.get(table).put(column, new ColumnFact(type, type, previous.nullable()));
            return this;
        }

        FakeSchema withNullable(String table, String column, boolean nullable) {
            ColumnFact previous = columns.get(table).get(column);
            columns.get(table).put(column,
                    new ColumnFact(previous.dataType(), previous.columnType(), nullable));
            return this;
        }

        @Override
        public boolean tableExists(String table) {
            return tables.contains(table);
        }

        @Override
        public Optional<ColumnFact> column(String table, String column) {
            return Optional.ofNullable(columns.getOrDefault(table, Map.of()).get(column));
        }

        @Override
        public Set<String> columnNames(String table) {
            return Set.copyOf(columns.getOrDefault(table, Map.of()).keySet());
        }
    }

    /** 仅测试用的运行时契约事实；生产契约由已启动的 Spring 容器读取。 */
    private static final class FakeContract implements ContractFacts {

        private final Set<String> beanNames = new LinkedHashSet<>();
        private final Set<String> beanTypeNames = new LinkedHashSet<>();
        private final Set<Route> routes = new LinkedHashSet<>();

        FakeContract bean(String name) {
            beanNames.add(name);
            return this;
        }

        FakeContract beanType(String typeName) {
            beanTypeNames.add(typeName);
            return this;
        }

        FakeContract route(String method, String path) {
            routes.add(new Route(path, method == null ? Set.of() : Set.of(method)));
            return this;
        }

        @Override
        public Set<String> beanNames() {
            return Set.copyOf(beanNames);
        }

        @Override
        public Set<String> beanTypeNames() {
            return Set.copyOf(beanTypeNames);
        }

        @Override
        public Set<Route> routes() {
            return Set.copyOf(routes);
        }
    }

    private static String resource(String name) throws IOException {
        try (InputStream input = TaskSchemaContractTest.class.getClassLoader().getResourceAsStream(name)) {
            assertNotNull(input, "缺少类路径资源：" + name);
            return new String(input.readAllBytes(), StandardCharsets.UTF_8);
        }
    }
}
