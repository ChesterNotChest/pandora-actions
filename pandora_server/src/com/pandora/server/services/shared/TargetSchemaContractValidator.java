package com.pandora.server.services.shared;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.BeansException;
import org.springframework.beans.factory.SmartInitializingSingleton;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.ApplicationContext;
import org.springframework.stereotype.Component;
import org.springframework.web.bind.annotation.RequestMethod;
import org.springframework.web.servlet.mvc.method.RequestMappingInfo;
import org.springframework.web.servlet.mvc.method.annotation.RequestMappingHandlerMapping;

import javax.sql.DataSource;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.ArrayList;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Objects;
import java.util.Optional;
import java.util.Set;
import java.util.regex.Pattern;

/**
 * 目标 schema 与运行时契约的启动只读校验。
 *
 * <p>本类只回答两件事：目标数据库列/表是否已进入目标模型，以及旧模型是否还
 * 被 Spring 装配或注册了运行时路由。任一事实不符时在 Spring 单例全部就绪后、
 * Web 服务开放前抛出明确错误，阻止应用启动；它不建表、不改表、不回填字段，
 * 也不读取旧表或提供任何兼容/降级路径。
 *
 * <p>目标列：{@code app_user.department_id/team_id}（INT UNSIGNED NULL）与
 * {@code task.department_id}（INT UNSIGNED NOT NULL）、
 * {@code task.responsible_user_id}（BIGINT NOT NULL）。旧 {@code user_department}、
 * {@code user_team} 表与 {@code task.disabled} 必须已退役；任务也不得保留任何
 * {@code archive*} 独立归档列。
 *
 * <p>旧模型范围按原规格精确列举（不按 {@code UserDepartment}/{@code UserTeam} 子串
 * 泛匹配，避免误伤新单值命令）：{@code UserDepartmentController}/{@code UserTeamController}、
 * 旧 {@code UserDepartmentRepository}/{@code UserTeamRepository}（含 Spring Data
 * 默认 bean 名）以及它们的服务 bean；运行时不得出现
 * {@code /api/user-departments}、{@code /api/users/{userId}/teams}、
 * {@code /api/teams/{teamId}/members} 或旧的 DELETE {@code /api/tasks/{taskId}}。
 * 通知沿用既有收件关系、读态与个人删除字段，本校验不要求也不探测
 * {@code delivery_active} 之类的新资格列。
 *
 * <p>见 {@code standard--backend-data-model-common} 的「目标 schema 与契约启动校验」
 * 与 {@code standard--backend-data-access} 的「表结构由版本化迁移脚本演进」。
 */
@Component
public class TargetSchemaContractValidator implements SmartInitializingSingleton {

    private static final Logger log = LoggerFactory.getLogger(TargetSchemaContractValidator.class);

    private static final List<ExpectedColumn> REQUIRED_COLUMNS = List.of(
            new ExpectedColumn("app_user", "department_id", "int unsigned", true),
            new ExpectedColumn("app_user", "team_id", "int unsigned", true),
            new ExpectedColumn("task", "department_id", "int unsigned", false),
            new ExpectedColumn("task", "responsible_user_id", "bigint", false));

    /** 旧多值归属表被一次性迁移退役后，运行时不得再存在。 */
    private static final List<String> RETIRED_TABLES = List.of("user_department", "user_team");

    /** 按原规格枚举的旧模型 bean 名；不用 UserDepartment/UserTeam 子串泛匹配，避免误伤新单值命令。 */
    private static final Set<String> RETIRED_BEAN_NAMES = Set.of(
            "userDepartmentController", "userTeamController",
            "userDepartmentRepository", "userTeamRepository",
            "userDepartmentService", "userTeamService",
            "userTeamPermission");

    /** 旧模型类简单名；允许 Spring 代理/嵌套类后缀，不按子串匹配新命令类。 */
    private static final Set<String> RETIRED_TYPE_SIMPLE_NAMES = Set.of(
            "UserDepartmentController", "UserTeamController",
            "UserDepartmentRepository", "UserTeamRepository",
            "UserDepartmentUpsertRepository", "UserTeamUpsertRepository",
            "UserDepartmentUpsertRepositoryImpl", "UserTeamUpsertRepositoryImpl",
            "UserDepartmentService", "UserTeamService", "UserTeamPermission");

    private static final Pattern LEGACY_USER_DEPARTMENTS =
            Pattern.compile("^/api/user-departments(?:/.*)?$");
    private static final Pattern LEGACY_USER_TEAMS =
            Pattern.compile("^/api/users/[^/]+/teams(?:/.*)?$");
    private static final Pattern LEGACY_TEAM_MEMBERS =
            Pattern.compile("^/api/teams/[^/]+/members(?:/.*)?$");
    private static final Pattern TASK_ITEM =
            Pattern.compile("^/api/tasks/[^/]+$");

    private final SchemaFacts schema;
    private final ContractFacts contract;

    /** 生产接线：数据库事实来自当前 DataSource，运行时契约来自当前 Spring 容器。 */
    @Autowired
    public TargetSchemaContractValidator(DataSource dataSource, ApplicationContext applicationContext) {
        this(new JdbcSchemaFacts(dataSource), new SpringContractFacts(applicationContext));
    }

    /** 测试/显式事实入口；生产不使用该构造器。 */
    public TargetSchemaContractValidator(SchemaFacts schema, ContractFacts contract) {
        this.schema = Objects.requireNonNull(schema);
        this.contract = Objects.requireNonNull(contract);
    }

    /**
     * 在全部单例就绪后、Web 服务开放前执行。失败即抛出异常，由 Spring 停止启动；
     * 不捕获后继续，也不尝试修复 schema 或注册兼容路由。
     */
    @Override
    public void afterSingletonsInstantiated() {
        List<String> failures = inspect();
        if (!failures.isEmpty()) {
            throw new IllegalStateException(
                    "目标 schema 与运行时契约启动校验失败，已阻止开放业务接口：\n- "
                            + String.join("\n- ", failures));
        }
        log.info("目标 schema 与运行时契约启动校验通过（只读，未发现旧归属表/旧路由/旧模型 bean）");
    }

    /** 纯只读检查；返回全部失败事实，不修改任何数据库或容器状态。 */
    public List<String> inspect() {
        return inspect(schema, contract);
    }

    /** 纯只读检查入口，便于对目标 schema 与契约事实做隔离断言。 */
    public static List<String> inspect(SchemaFacts schema, ContractFacts contract) {
        Objects.requireNonNull(schema);
        Objects.requireNonNull(contract);
        List<String> failures = new ArrayList<>();
        try {
            inspectSchema(schema, failures);
        } catch (RuntimeException failure) {
            failures.add("schema.read：无法读取目标 schema（" + describe(failure) + "）");
        }
        try {
            inspectContract(contract, failures);
        } catch (RuntimeException failure) {
            failures.add("contract.read：无法读取运行时契约（" + describe(failure) + "）");
        }
        return List.copyOf(failures);
    }

    private static void inspectSchema(SchemaFacts schema, List<String> failures) {
        for (ExpectedColumn expected : REQUIRED_COLUMNS) {
            Optional<ColumnFact> actual = schema.column(expected.table(), expected.column());
            String name = expected.table() + "." + expected.column();
            if (actual.isEmpty()) {
                failures.add("schema.column.missing：" + name + " 不存在，目标 schema 未完成");
                continue;
            }
            ColumnFact column = actual.get();
            String actualType = normalizeType(column.columnType());
            if (!actualType.equals(expected.type())) {
                failures.add("schema.column.type：" + name + " 类型为 " + actualType
                        + "，目标为 " + expected.type().toUpperCase(Locale.ROOT));
            }
            if (column.nullable() != expected.nullable()) {
                failures.add("schema.column.nullable：" + name + " 为 "
                        + (column.nullable() ? "NULL" : "NOT NULL")
                        + "，目标为 " + (expected.nullable() ? "NULL" : "NOT NULL"));
            }
        }

        for (String table : RETIRED_TABLES) {
            if (schema.tableExists(table)) {
                failures.add("schema.table.retired：" + table
                        + " 仍存在，旧多值归属模型未退役");
            }
        }

        if (schema.tableExists("task")) {
            for (String column : schema.columnNames("task")) {
                String normalized = column.toLowerCase(Locale.ROOT);
                if (normalized.equals("disabled")) {
                    failures.add("schema.task.disabled：task.disabled 仍存在，任务独立删除列未退役");
                } else if (normalized.startsWith("archive")) {
                    failures.add("schema.task.archive：" + "task." + column
                            + " 仍存在，任务不得保存独立归档字段");
                }
            }
        }
    }

    private static void inspectContract(ContractFacts contract, List<String> failures) {
        for (String beanName : contract.beanNames()) {
            String normalized = beanName.replace("_", "").replace("-", "");
            for (String retired : RETIRED_BEAN_NAMES) {
                if (normalized.equalsIgnoreCase(retired)) {
                    failures.add("contract.bean.legacy：旧模型 bean " + beanName + " 仍被注册");
                    break;
                }
            }
        }

        for (String typeName : contract.beanTypeNames()) {
            for (String retired : RETIRED_TYPE_SIMPLE_NAMES) {
                if (isType(typeName, retired)) {
                    failures.add("contract.bean.legacyType：旧模型 bean 类型 " + typeName + " 仍被注册");
                    break;
                }
            }
        }

        for (Route route : contract.routes()) {
            String path = normalizePath(route.path());
            String methods = methodsLabel(route.methods());
            if (LEGACY_USER_DEPARTMENTS.matcher(path).matches()) {
                failures.add("contract.route.legacy：" + methods + " " + path
                        + " 仍被注册，旧部门归属接口未退役");
            } else if (LEGACY_USER_TEAMS.matcher(path).matches()) {
                failures.add("contract.route.legacy：" + methods + " " + path
                        + " 仍被注册，旧用户团队接口未退役");
            } else if (LEGACY_TEAM_MEMBERS.matcher(path).matches()) {
                failures.add("contract.route.legacy：" + methods + " " + path
                        + " 仍被注册，旧团队成员写/读接口未退役");
            } else if (TASK_ITEM.matcher(path).matches() && acceptsDelete(route.methods())) {
                failures.add("contract.route.taskDelete：" + methods + " " + path
                        + " 仍被注册，任务独立删除接口未退役");
            }
        }
    }

    private static boolean isType(String typeName, String retiredSimpleName) {
        return typeName.equals(retiredSimpleName)
                || typeName.endsWith("." + retiredSimpleName)
                || typeName.endsWith("$" + retiredSimpleName)
                || typeName.contains("$" + retiredSimpleName + "$");
    }

    private static boolean acceptsDelete(Set<String> methods) {
        // 未限定方法的映射同样会接受 DELETE；按最保守情况拒绝。
        return methods.isEmpty() || methods.contains(RequestMethod.DELETE.name());
    }

    private static String methodsLabel(Set<String> methods) {
        return methods.isEmpty() ? "ANY" : String.join(",", methods);
    }

    private static String normalizePath(String path) {
        String normalized = path == null ? "" : path.trim();
        while (normalized.length() > 1 && normalized.endsWith("/")) {
            normalized = normalized.substring(0, normalized.length() - 1);
        }
        return normalized;
    }

    private static String normalizeType(String type) {
        String normalized = type == null ? "" : type.toLowerCase(Locale.ROOT)
                .replaceAll("\\s+", " ")
                .replace(" signed", "")
                .trim();
        // 兼容旧 MySQL 可能回显的显示宽度（如 int(10) unsigned）；语义仍是 INT UNSIGNED。
        return normalized.replaceAll("\\(\\d+\\)", "").replaceAll("\\s+", " ").trim();
    }

    private static String describe(Throwable failure) {
        String message = failure.getMessage();
        return failure.getClass().getSimpleName() + (message == null || message.isBlank()
                ? "" : "：" + message);
    }

    private record ExpectedColumn(String table, String column, String type, boolean nullable) {
    }

    /** 一列的目标事实；nullability 用 YES/NO 解析后的布尔值表达。 */
    public record ColumnFact(String dataType, String columnType, boolean nullable) {
        public ColumnFact {
            Objects.requireNonNull(dataType);
            Objects.requireNonNull(columnType);
        }
    }

    /** 只读 schema 事实入口；生产实现查询 information_schema，不执行 DDL/DML。 */
    public interface SchemaFacts {
        boolean tableExists(String table);

        Optional<ColumnFact> column(String table, String column);

        Set<String> columnNames(String table);
    }

    /** 运行时一条已注册路由；methods 为空表示未限定 HTTP 方法。 */
    public record Route(String path, Set<String> methods) {
        public Route {
            Objects.requireNonNull(path);
            methods = methods == null ? Set.of() : Set.copyOf(methods);
        }
    }

    /** 只读运行时契约事实入口；生产实现读取 Spring 容器与 RequestMappingHandlerMapping。 */
    public interface ContractFacts {
        Set<String> beanNames();

        Set<String> beanTypeNames();

        Set<Route> routes();
    }

    /** 生产 schema 事实：只 SELECT information_schema，并对连接显式设置只读提示。 */
    public static final class JdbcSchemaFacts implements SchemaFacts {

        private final DataSource dataSource;

        public JdbcSchemaFacts(DataSource dataSource) {
            this.dataSource = Objects.requireNonNull(dataSource);
        }

        @Override
        public boolean tableExists(String table) {
            String sql = "SELECT COUNT(*) FROM information_schema.TABLES "
                    + "WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = ?";
            try (Connection connection = connection();
                 PreparedStatement statement = connection.prepareStatement(sql)) {
                statement.setString(1, table);
                try (ResultSet rows = statement.executeQuery()) {
                    return rows.next() && rows.getLong(1) > 0;
                }
            } catch (SQLException failure) {
                throw new IllegalStateException("读取表是否存在失败：" + table, failure);
            }
        }

        @Override
        public Optional<ColumnFact> column(String table, String column) {
            String sql = "SELECT DATA_TYPE, COLUMN_TYPE, IS_NULLABLE "
                    + "FROM information_schema.COLUMNS "
                    + "WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = ? AND COLUMN_NAME = ?";
            try (Connection connection = connection();
                 PreparedStatement statement = connection.prepareStatement(sql)) {
                statement.setString(1, table);
                statement.setString(2, column);
                try (ResultSet rows = statement.executeQuery()) {
                    if (!rows.next()) {
                        return Optional.empty();
                    }
                    return Optional.of(new ColumnFact(
                            rows.getString("DATA_TYPE"),
                            rows.getString("COLUMN_TYPE"),
                            "YES".equalsIgnoreCase(rows.getString("IS_NULLABLE"))));
                }
            } catch (SQLException failure) {
                throw new IllegalStateException("读取列事实失败：" + table + "." + column, failure);
            }
        }

        @Override
        public Set<String> columnNames(String table) {
            String sql = "SELECT COLUMN_NAME FROM information_schema.COLUMNS "
                    + "WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = ? "
                    + "ORDER BY ORDINAL_POSITION";
            try (Connection connection = connection();
                 PreparedStatement statement = connection.prepareStatement(sql)) {
                statement.setString(1, table);
                try (ResultSet rows = statement.executeQuery()) {
                    Set<String> names = new LinkedHashSet<>();
                    while (rows.next()) {
                        names.add(rows.getString(1));
                    }
                    return Set.copyOf(names);
                }
            } catch (SQLException failure) {
                throw new IllegalStateException("读取表列清单失败：" + table, failure);
            }
        }

        private Connection connection() throws SQLException {
            Connection connection = dataSource.getConnection();
            try {
                connection.setReadOnly(true);
            } catch (SQLException ignored) {
                // 校验语句本身只有 SELECT；驱动不支持只读提示时不改变只读行为。
            }
            return connection;
        }
    }

    /** 生产契约事实：只读取容器中已注册的 bean 与 handler mapping。 */
    public static final class SpringContractFacts implements ContractFacts {

        private final ApplicationContext applicationContext;

        public SpringContractFacts(ApplicationContext applicationContext) {
            this.applicationContext = Objects.requireNonNull(applicationContext);
        }

        @Override
        public Set<String> beanNames() {
            return Set.of(applicationContext.getBeanDefinitionNames());
        }

        @Override
        public Set<String> beanTypeNames() {
            Set<String> types = new LinkedHashSet<>();
            for (String beanName : applicationContext.getBeanDefinitionNames()) {
                try {
                    Class<?> type = applicationContext.getType(beanName);
                    if (type != null) {
                        types.add(type.getName());
                    }
                } catch (BeansException ignored) {
                    // 取不到类型的 bean 仍有 bean 名可判定；不让单个 FactoryBean 阻断启动检查。
                }
            }
            return Set.copyOf(types);
        }

        @Override
        public Set<Route> routes() {
            RequestMappingHandlerMapping mapping;
            try {
                mapping = applicationContext.getBean(
                        "requestMappingHandlerMapping", RequestMappingHandlerMapping.class);
            } catch (BeansException failure) {
                throw new IllegalStateException(
                        "缺少 requestMappingHandlerMapping，无法确认旧路由未注册", failure);
            }
            Set<Route> routes = new LinkedHashSet<>();
            for (Map.Entry<RequestMappingInfo, ?> entry : mapping.getHandlerMethods().entrySet()) {
                RequestMappingInfo info = entry.getKey();
                Set<String> methods = new LinkedHashSet<>();
                for (RequestMethod method : info.getMethodsCondition().getMethods()) {
                    methods.add(method.name());
                }
                for (String pattern : info.getPatternValues()) {
                    routes.add(new Route(pattern, methods));
                }
            }
            return Set.copyOf(routes);
        }
    }
}
