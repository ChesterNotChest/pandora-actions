package com.pandora.server.tests;

import com.pandora.server.requests.TaskCreateRequest;
import com.pandora.server.requests.TaskDetailResponse;
import com.pandora.server.requests.TaskEditRequest;
import com.pandora.server.requests.TaskSummaryResponse;
import com.pandora.server.schema.Task;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.services.TargetSchemaContractValidator;
import com.pandora.server.services.TargetSchemaContractValidator.ColumnFact;
import com.pandora.server.services.TargetSchemaContractValidator.ContractFacts;
import com.pandora.server.services.TargetSchemaContractValidator.Route;
import com.pandora.server.services.TargetSchemaContractValidator.SchemaFacts;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.io.IOException;
import java.io.InputStream;
import java.io.UncheckedIOException;
import java.lang.reflect.Field;
import java.lang.reflect.RecordComponent;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Arrays;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.stream.Collectors;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 任务结构合同：五态取值集合、任务表没有来源/进度/优先级列、
 * 派生截止列不进入接口、审核范围没有部署期开关。
 */
class TaskSchemaContractTest {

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

    private static List<String> validate(SchemaFacts schema, ContractFacts contract) {
        return TargetSchemaContractValidator.inspect(schema, contract);
    }

    private static void assertRejected(SchemaFacts schema, ContractFacts contract, String... fragments) {
        List<String> failures = validate(schema, contract);
        assertFalse(failures.isEmpty(), () -> "应拒绝但校验通过：" + fragments);
        assertTrue(failures.stream().anyMatch(failure -> containsAll(failure, fragments)),
                () -> "未找到同时包含 " + Arrays.toString(fragments) + " 的明确错误：" + failures);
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
