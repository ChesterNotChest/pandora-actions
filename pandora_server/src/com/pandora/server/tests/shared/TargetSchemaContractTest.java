package com.pandora.server.tests.shared;


import com.pandora.server.services.shared.TargetSchemaContractValidator;
import com.pandora.server.repositories.shared.SchemaFactsRepository;
import com.pandora.server.controller.RuntimeContractFacts;
import org.springframework.jdbc.core.JdbcTemplate;
import com.pandora.server.services.shared.TargetSchemaContractValidator.ContractFacts;
import com.pandora.server.services.shared.TargetSchemaContractValidator.Route;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.context.annotation.Import;
import org.springframework.jdbc.datasource.DriverManagerDataSource;
import org.springframework.mock.web.MockServletContext;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestMethod;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.context.support.AnnotationConfigWebApplicationContext;
import org.springframework.web.servlet.config.annotation.EnableWebMvc;

import javax.sql.DataSource;
import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.ResultSet;
import java.sql.ResultSetMetaData;
import java.sql.SQLException;
import java.sql.Statement;
import java.util.ArrayDeque;
import java.util.Collections;
import java.util.Deque;
import java.util.IdentityHashMap;
import java.util.List;
import java.util.Set;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 真实 MySQL 目标 schema + 真实 JDBC validator + 真实 Spring 生命周期。
 *
 * <p>测试自建隔离库/用户并在结束时删除；不使用既有 pandora_test_* 库，也不依赖
 * Flyway 或应用主上下文。每个用例前重建目标 schema 并写入哨兵数据，校验前后对
 * information_schema 与全部表内容做快照，证明启动校验只读。
 *
 * <p>Spring 用例只装载 DataSource、真实 {@link TargetSchemaContractValidator} 与一个
 * 最小 MVC 上下文，以 {@code context.refresh()} 触发生产的
 * {@code SmartInitializingSingleton} 接线；不是字符串扫描或手工调用校验方法。
 *
 * <p>按仓库既有 MySQL 测试约定，仅在 {@code PANDORA_MYSQL_TEST=true} 时执行。
 */
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
public class TargetSchemaContractTest {

    private static final String DEFAULT_ADMIN_URL =
            "jdbc:mysql://" + env("DB_HOST", "127.0.0.1") + ":"
                    + env("DB_PORT", "3306") + "/?characterEncoding=UTF-8"
                    + "&connectionTimeZone=UTC&forceConnectionTimeZoneToSession=true"
                    + "&sslMode=DISABLED&allowPublicKeyRetrieval=true";
    private static final String ADMIN_URL = env("PANDORA_SCHEMA_TEST_ADMIN_URL", DEFAULT_ADMIN_URL);
    private static final String ADMIN_USER = env("PANDORA_SCHEMA_TEST_ADMIN_USER", env("DB_USER", "root"));
    private static final String ADMIN_PASSWORD = env("PANDORA_SCHEMA_TEST_ADMIN_PASSWORD", envOrEmpty("DB_PASSWORD"));

    private static final List<String> TABLES = List.of(
            "notification_user", "notification", "task_user", "task", "app_user", "team", "department");

    private static String databaseName;
    private static String userName;
    private static String userPassword;
    private static String jdbcUrl;
    private static DriverManagerDataSource dataSource;

    @BeforeAll
    static void createIsolatedDatabaseAndUser() throws Exception {
        String suffix = UUID.randomUUID().toString().replace("-", "").substring(0, 8);
        databaseName = "pandora_b_schema_" + suffix;
        userName = "pandora_b_schema_user_" + suffix;
        userPassword = UUID.randomUUID().toString().replace("-", "");

        try (Connection admin = DriverManager.getConnection(ADMIN_URL, ADMIN_USER, ADMIN_PASSWORD);
             Statement statement = admin.createStatement()) {
            statement.execute("CREATE DATABASE `" + databaseName + "` "
                    + "CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci");
            statement.execute("CREATE USER '" + userName + "'@'%' IDENTIFIED BY '" + userPassword + "'");
            statement.execute("GRANT ALL PRIVILEGES ON `" + databaseName + "`.* TO '"
                    + userName + "'@'%'");
            statement.execute("FLUSH PRIVILEGES");
        }

        jdbcUrl = databaseUrl(databaseName);
        dataSource = new DriverManagerDataSource(jdbcUrl, userName, userPassword);
    }

    @AfterAll
    static void dropIsolatedDatabaseAndUser() throws Exception {
        if (databaseName == null) {
            return;
        }
        try (Connection admin = DriverManager.getConnection(ADMIN_URL, ADMIN_USER, ADMIN_PASSWORD);
             Statement statement = admin.createStatement()) {
            statement.execute("DROP DATABASE IF EXISTS `" + databaseName + "`");
            statement.execute("DROP USER IF EXISTS '" + userName + "'@'%'");
        }
    }

    @BeforeEach
    void resetTargetSchema() {
        execute("SET FOREIGN_KEY_CHECKS=0");
        for (String table : TABLES) {
            execute("DROP TABLE IF EXISTS `" + table + "`");
        }
        execute("DROP TABLE IF EXISTS `user_team`");
        execute("DROP TABLE IF EXISTS `user_department`");
        execute("SET FOREIGN_KEY_CHECKS=1");
        execute(
                "CREATE TABLE department ("
                        + "dept_id INT UNSIGNED NOT NULL AUTO_INCREMENT,"
                        + "leader_id BIGINT NULL,"
                        + "status VARCHAR(16) NOT NULL DEFAULT 'ENABLED',"
                        + "PRIMARY KEY (dept_id)"
                        + ") ENGINE=InnoDB",
                "CREATE TABLE team ("
                        + "team_id INT UNSIGNED NOT NULL AUTO_INCREMENT,"
                        + "dept_id INT UNSIGNED NOT NULL,"
                        + "leader_id BIGINT NULL,"
                        + "status VARCHAR(16) NOT NULL DEFAULT 'ENABLED',"
                        + "PRIMARY KEY (team_id)"
                        + ") ENGINE=InnoDB",
                "CREATE TABLE app_user ("
                        + "user_id BIGINT NOT NULL AUTO_INCREMENT,"
                        + "department_id INT UNSIGNED NULL,"
                        + "team_id INT UNSIGNED NULL,"
                        + "status VARCHAR(16) NOT NULL DEFAULT 'ENABLED',"
                        + "PRIMARY KEY (user_id)"
                        + ") ENGINE=InnoDB",
                "CREATE TABLE task ("
                        + "id BIGINT NOT NULL AUTO_INCREMENT,"
                        + "department_id INT UNSIGNED NOT NULL,"
                        + "responsible_user_id BIGINT NOT NULL,"
                        + "creator_id BIGINT NOT NULL,"
                        + "status VARCHAR(16) NOT NULL,"
                        + "PRIMARY KEY (id),"
                        + "CONSTRAINT fk_task_department FOREIGN KEY (department_id) "
                        + "REFERENCES department (dept_id),"
                        + "CONSTRAINT fk_task_responsible_user FOREIGN KEY (responsible_user_id) "
                        + "REFERENCES app_user (user_id)"
                        + ") ENGINE=InnoDB",
                "CREATE TABLE task_user ("
                        + "id BIGINT NOT NULL AUTO_INCREMENT,"
                        + "task_id BIGINT NOT NULL,"
                        + "user_id BIGINT NOT NULL,"
                        + "disabled BOOLEAN NOT NULL DEFAULT FALSE,"
                        + "PRIMARY KEY (id)"
                        + ") ENGINE=InnoDB",
                "CREATE TABLE notification ("
                        + "id BIGINT NOT NULL AUTO_INCREMENT,"
                        + "event_type VARCHAR(32) NOT NULL,"
                        + "created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),"
                        + "PRIMARY KEY (id)"
                        + ") ENGINE=InnoDB",
                "CREATE TABLE notification_user ("
                        + "id BIGINT NOT NULL AUTO_INCREMENT,"
                        + "notification_id BIGINT NOT NULL,"
                        + "user_id BIGINT NOT NULL,"
                        + "read_state VARCHAR(16) NOT NULL DEFAULT 'UNREAD',"
                        + "deleted BOOLEAN NOT NULL DEFAULT FALSE,"
                        + "PRIMARY KEY (id)"
                        + ") ENGINE=InnoDB",
                "INSERT INTO department (dept_id, leader_id, status) VALUES (10, NULL, 'ENABLED')",
                "INSERT INTO team (team_id, dept_id, leader_id, status) VALUES (20, 10, NULL, 'ENABLED')",
                "INSERT INTO app_user (user_id, department_id, team_id, status) "
                        + "VALUES (1, 10, 20, 'ENABLED')",
                "UPDATE department SET leader_id = 1 WHERE dept_id = 10",
                "UPDATE team SET leader_id = 1 WHERE team_id = 20",
                "INSERT INTO task (id, department_id, responsible_user_id, creator_id, status) "
                        + "VALUES (100, 10, 1, 1, 'IN_PROGRESS')",
                "INSERT INTO task_user (id, task_id, user_id, disabled) "
                        + "VALUES (200, 100, 1, FALSE)",
                "INSERT INTO notification (id, event_type) VALUES (300, 'TASK_REVIEW')",
                "INSERT INTO notification_user (id, notification_id, user_id, read_state, deleted) "
                        + "VALUES (400, 300, 1, 'UNREAD', FALSE)");
    }

    @Test
    @DisplayName("真实目标 schema 通过，且校验前后 schema/数据快照完全一致")
    void targetSchemaPassesAndValidatorDoesNotWrite() {
        assertFalse(columnExists("notification_user", "delivery_active"),
                "通知不要求新增资格列");
        assertTrue(columnExists("department", "status"), "部门逻辑删除字段继续表达组织事实");
        assertTrue(columnExists("team", "status"), "团队逻辑删除字段继续表达组织事实");
        assertTrue(columnExists("task_user", "disabled"),
                "task_user 自身的 disabled 不受任务独立删除退役影响");
        assertTrue(columnExists("notification_user", "deleted"),
                "通知个人删除字段继续沿用");
        assertFalse(columnExists("task", "archived"), "任务不得有独立归档列");
        String before = databaseSnapshot();
        assertTrue(validator().inspect().isEmpty(),
                () -> "目标 schema 应通过，实际：" + validator().inspect());
        assertEquals(before, databaseSnapshot());
    }

    @Test
    @DisplayName("缺列真实拒绝，且不修复 schema")
    void missingColumnIsRejected() {
        execute("ALTER TABLE app_user DROP COLUMN department_id");
        String before = databaseSnapshot();
        assertRejected("app_user.department_id", "不存在");
        assertEquals(before, databaseSnapshot());
    }

    @Test
    @DisplayName("类型错误真实拒绝，且不修复 schema")
    void wrongColumnTypeIsRejected() {
        execute("ALTER TABLE app_user MODIFY COLUMN team_id BIGINT NULL");
        String before = databaseSnapshot();
        assertRejected("app_user.team_id", "INT UNSIGNED");
        assertEquals(before, databaseSnapshot());
    }

    @Test
    @DisplayName("可空性错误真实拒绝，且不修复 schema")
    void wrongNullabilityIsRejected() {
        execute("ALTER TABLE task DROP FOREIGN KEY fk_task_department");
        execute("ALTER TABLE task MODIFY COLUMN department_id INT UNSIGNED NULL");
        String before = databaseSnapshot();
        assertRejected("task.department_id", "NOT NULL");
        assertEquals(before, databaseSnapshot());
    }

    @Test
    @DisplayName("旧归属表存在真实拒绝")
    void legacyTablesAreRejected() {
        execute("CREATE TABLE user_department (id BIGINT PRIMARY KEY)");
        String beforeDepartment = databaseSnapshot();
        assertRejected("user_department", "未退役");
        assertEquals(beforeDepartment, databaseSnapshot());
        execute("CREATE TABLE user_team (id BIGINT PRIMARY KEY)");
        String beforeTeam = databaseSnapshot();
        assertRejected("user_team", "未退役");
        assertEquals(beforeTeam, databaseSnapshot());
    }

    @Test
    @DisplayName("残留 task.disabled/归档列真实拒绝，task_user.disabled 保留")
    void retiredTaskColumnsAreRejected() {
        execute("ALTER TABLE task ADD COLUMN disabled BOOLEAN NOT NULL DEFAULT FALSE");
        String beforeDisabled = databaseSnapshot();
        assertRejected("task.disabled", "未退役");
        assertEquals(beforeDisabled, databaseSnapshot());
        execute("ALTER TABLE task ADD COLUMN archived BOOLEAN NOT NULL DEFAULT FALSE");
        String beforeArchived = databaseSnapshot();
        assertRejected("task.archived", "归档");
        assertEquals(beforeArchived, databaseSnapshot());
        assertTrue(columnExists("task_user", "disabled"),
                "task_user 自身的 disabled 不属于任务删除列退役");
    }

    @Test
    @DisplayName("真实 Spring 启动在目标 schema 上通过且不写库")
    void springStartupPassesOnTargetSchema() {
        String before = databaseSnapshot();
        try (AnnotationConfigWebApplicationContext context = newContext(TargetConfig.class)) {
            context.refresh();
            assertTrue(context.getBean(TargetSchemaContractValidator.class).inspect().isEmpty());
            assertTrue(context.containsBean("requestMappingHandlerMapping"),
                    "校验必须读取真实 MVC handler mapping");
        }
        assertEquals(before, databaseSnapshot());
    }

    @Test
    @DisplayName("真实 Spring 启动因缺列失败，而不是仅字符串扫描")
    void springStartupFailsOnMissingColumn() {
        execute("ALTER TABLE app_user DROP COLUMN team_id");
        assertStartupRejected(TargetConfig.class, "app_user.team_id", "不存在");
    }

    @Test
    @DisplayName("真实 Spring 启动因全部旧归属路由失败")
    void springStartupFailsOnLegacyRoute() {
        assertStartupRejected(LegacyRouteConfig.class,
                "/api/user-departments",
                "/api/users/{userId}/teams",
                "/api/teams/{teamId}/members",
                "旧");
    }

    @Test
    @DisplayName("真实 Spring 启动因旧控制器类型 bean 失败")
    void springStartupFailsOnLegacyControllerType() {
        assertStartupRejected(LegacyTypeConfig.class, "UserDepartmentController", "旧模型");
    }

    @Test
    @DisplayName("真实 Spring 启动因旧仓储 bean 名失败")
    void springStartupFailsOnLegacyRepositoryBeanName() {
        assertStartupRejected(LegacyRepositoryConfig.class, "userDepartmentRepository", "旧模型");
    }

    @Test
    @DisplayName("真实 Spring 启动因任务 DELETE 路由失败")
    void springStartupFailsOnTaskDeleteRoute() {
        assertStartupRejected(TaskDeleteConfig.class, "DELETE /api/tasks/{taskId}", "独立删除");
    }

    private static TargetSchemaContractValidator validator() {
        return new TargetSchemaContractValidator(
                new SchemaFactsRepository(new JdbcTemplate(dataSource)),
                new EmptyContract());
    }

    private static void assertRejected(String... fragments) {
        List<String> failures = validator().inspect();
        assertFalse(failures.isEmpty(), () -> "应拒绝但校验通过：" + List.of(fragments));
        assertTrue(failures.stream().anyMatch(failure -> containsAll(failure, fragments)),
                () -> "未找到同时包含 " + List.of(fragments) + " 的明确错误：" + failures);
    }

    private static void assertStartupRejected(Class<?> configuration, String... fragments) {
        String before = databaseSnapshot();
        AnnotationConfigWebApplicationContext context = newContext(configuration);
        try {
            Exception failure = assertThrows(Exception.class, context::refresh,
                    "生产 Spring 接线应在 context.refresh() 阶段停止启动");
            String messages = allMessages(failure);
            assertTrue(containsAll(messages, fragments),
                    () -> "启动失败信息缺少 " + List.of(fragments) + "：" + messages);
        } finally {
            context.close();
        }
        assertEquals(before, databaseSnapshot(), "启动失败也不得修改 schema 或数据");
    }

    private static AnnotationConfigWebApplicationContext newContext(Class<?> configuration) {
        AnnotationConfigWebApplicationContext context = new AnnotationConfigWebApplicationContext();
        context.setServletContext(new MockServletContext());
        context.register(configuration);
        return context;
    }

    private static String allMessages(Throwable failure) {
        StringBuilder messages = new StringBuilder();
        Deque<Throwable> pending = new ArrayDeque<>();
        Set<Throwable> seen = Collections.newSetFromMap(new IdentityHashMap<>());
        pending.add(failure);
        while (!pending.isEmpty()) {
            Throwable current = pending.removeFirst();
            if (current == null || !seen.add(current)) {
                continue;
            }
            if (current.getMessage() != null) {
                messages.append(current.getMessage()).append('\n');
            }
            for (Throwable suppressed : current.getSuppressed()) {
                pending.addLast(suppressed);
            }
            if (current.getCause() != null) {
                pending.addLast(current.getCause());
            }
        }
        return messages.toString();
    }

    private static boolean containsAll(String text, String... fragments) {
        for (String fragment : fragments) {
            if (!text.contains(fragment)) {
                return false;
            }
        }
        return true;
    }

    private static boolean columnExists(String table, String column) {
        return new SchemaFactsRepository(new JdbcTemplate(dataSource))
                .column(table, column).isPresent();
    }

    private static String databaseSnapshot() {
        StringBuilder snapshot = new StringBuilder();
        try (Connection connection = dataSource.getConnection()) {
            appendQuery(connection, snapshot,
                    "SELECT TABLE_NAME FROM information_schema.TABLES "
                            + "WHERE TABLE_SCHEMA = DATABASE() ORDER BY TABLE_NAME");
            appendQuery(connection, snapshot,
                    "SELECT TABLE_NAME, COLUMN_NAME, COLUMN_TYPE, IS_NULLABLE, ORDINAL_POSITION "
                            + "FROM information_schema.COLUMNS "
                            + "WHERE TABLE_SCHEMA = DATABASE() "
                            + "ORDER BY TABLE_NAME, ORDINAL_POSITION");
            for (String table : TABLES) {
                appendQuery(connection, snapshot, "SELECT * FROM `" + table + "` ORDER BY 1");
            }
        } catch (SQLException failure) {
            throw new IllegalStateException("读取隔离库快照失败", failure);
        }
        return snapshot.toString();
    }

    private static void appendQuery(Connection connection, StringBuilder snapshot, String sql)
            throws SQLException {
        try (Statement statement = connection.createStatement();
             ResultSet rows = statement.executeQuery(sql)) {
            ResultSetMetaData meta = rows.getMetaData();
            snapshot.append("SQL:").append(sql).append('\n');
            while (rows.next()) {
                for (int index = 1; index <= meta.getColumnCount(); index++) {
                    snapshot.append(rows.getString(index)).append('|');
                }
                snapshot.append('\n');
            }
            snapshot.append("--\n");
        }
    }

    private static void execute(String... sqlStatements) {
        try (Connection connection = dataSource.getConnection();
             Statement statement = connection.createStatement()) {
            for (String sql : sqlStatements) {
                statement.execute(sql);
            }
        } catch (SQLException failure) {
            throw new IllegalStateException("执行隔离库 DDL/DML 失败", failure);
        }
    }

    private static String databaseUrl(String database) {
        String base = ADMIN_URL;
        String query = "";
        int queryIndex = base.indexOf('?');
        if (queryIndex >= 0) {
            query = base.substring(queryIndex);
            base = base.substring(0, queryIndex);
        }
        if (!base.endsWith("/")) {
            base += "/";
        }
        return base + database + query;
    }

    private static String env(String name, String fallback) {
        String value = System.getenv(name);
        return value == null || value.isBlank() ? fallback : value;
    }

    private static String envOrEmpty(String name) {
        String value = System.getenv(name);
        return value == null ? "" : value;
    }

    private static final class EmptyContract implements ContractFacts {
        @Override
        public Set<String> beanNames() {
            return Set.of();
        }

        @Override
        public Set<String> beanTypeNames() {
            return Set.of();
        }

        @Override
        public Set<Route> routes() {
            return Set.of();
        }
    }

    @Configuration
    @EnableWebMvc
    @Import({SchemaFactsRepository.class, RuntimeContractFacts.class, TargetSchemaContractValidator.class, TargetController.class})
    static class TargetConfig {
        @Bean
        JdbcTemplate jdbcTemplate() { return new JdbcTemplate(dataSource); }

        @Bean
        DataSource dataSource() {
            return dataSource;
        }
    }

    @RestController
    static class TargetController {
        @GetMapping("/api/tasks")
        void list() {
        }
    }

    @Configuration
    @EnableWebMvc
    @Import({SchemaFactsRepository.class, RuntimeContractFacts.class, TargetSchemaContractValidator.class, LegacyRoutesController.class})
    static class LegacyRouteConfig {
        @Bean
        JdbcTemplate jdbcTemplate() { return new JdbcTemplate(dataSource); }

        @Bean
        DataSource dataSource() {
            return dataSource;
        }
    }

    @RestController
    static class LegacyRoutesController {
        @RequestMapping(
                path = {"/api/user-departments", "/api/users/{userId}/teams",
                        "/api/teams/{teamId}/members"},
                method = {RequestMethod.GET, RequestMethod.POST})
        void legacy() {
        }
    }

    @Configuration
    @EnableWebMvc
    @Import({SchemaFactsRepository.class, RuntimeContractFacts.class, TargetSchemaContractValidator.class, UserDepartmentController.class})
    static class LegacyTypeConfig {
        @Bean
        JdbcTemplate jdbcTemplate() { return new JdbcTemplate(dataSource); }

        @Bean
        DataSource dataSource() {
            return dataSource;
        }
    }

    /** 旧 controller 的精确简单名；不引入旧 A 源码，避免 A 合入后测试无法编译。 */
    static class UserDepartmentController {
    }

    @Configuration
    @EnableWebMvc
    @Import({SchemaFactsRepository.class, RuntimeContractFacts.class, TargetSchemaContractValidator.class})
    static class LegacyRepositoryConfig {
        @Bean
        JdbcTemplate jdbcTemplate() { return new JdbcTemplate(dataSource); }

        @Bean
        DataSource dataSource() {
            return dataSource;
        }

        @Bean(name = "userDepartmentRepository")
        Object legacyRepository() {
            return new Object();
        }
    }

    @Configuration
    @EnableWebMvc
    @Import({SchemaFactsRepository.class, RuntimeContractFacts.class, TargetSchemaContractValidator.class, LegacyTaskDeleteController.class})
    static class TaskDeleteConfig {
        @Bean
        JdbcTemplate jdbcTemplate() { return new JdbcTemplate(dataSource); }

        @Bean
        DataSource dataSource() {
            return dataSource;
        }
    }

    @RestController
    static class LegacyTaskDeleteController {
        @DeleteMapping("/api/tasks/{taskId}")
        void delete() {
        }
    }
}
