package com.pandora.server.tests;

import com.pandora.server.repositories.DepartmentRepository;
import com.pandora.server.repositories.TeamRepository;
import com.pandora.server.repositories.UserDepartmentRepository;
import com.pandora.server.requests.DepartmentSummary;
import com.pandora.server.requests.TeamSummary;
import com.pandora.server.requests.UserDepartmentEntry;
import com.pandora.server.schema.Department;
import com.pandora.server.schema.RecordStatus;
import com.pandora.server.schema.Team;
import com.pandora.server.schema.UserDepartment;
import jakarta.persistence.EntityManager;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.autoconfigure.ImportAutoConfiguration;
import org.springframework.boot.data.jpa.test.autoconfigure.DataJpaTest;
import org.springframework.boot.flyway.autoconfigure.FlywayAutoConfiguration;
import org.springframework.boot.jdbc.test.autoconfigure.AutoConfigureTestDatabase;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;

import java.util.List;
import java.util.Locale;

import static org.assertj.core.api.Assertions.assertThat;

/**
 * 组织三模块集合查询的数据库侧验证。
 *
 * <p>这里不 mock 仓储：测试在真实 MySQL 上按 Flyway 迁移建好表，写入数据后调用仓储，
 * 再对着 Hibernate 实际发出的 SQL 断言两件事 —— 选择列表只有摘要列（没有 {@code status}、
 * {@code created_at}、{@code updated_at}），以及排序键由数据库执行。若有人把集合读取改回
 * 「先取回完整实体再裁剪」，选择列表会变宽，这里的断言就会失败。
 *
 * <p>测试库名固定为 {@code pandora_test}（可用 {@code TEST_DB_NAME} 覆盖），不与开发库共用。
 * CI 由 backend 作业的 MySQL 服务提供同名库。
 */
@DataJpaTest(properties =
        "spring.jpa.properties.hibernate.session_factory.statement_inspector="
                + "com.pandora.server.tests.SqlCaptureStatementInspector")
@AutoConfigureTestDatabase(replace = AutoConfigureTestDatabase.Replace.NONE)
@ImportAutoConfiguration(FlywayAutoConfiguration.class)
@ActiveProfiles("test")
class OrganizationSummaryQueryTest {

    private static final String DATABASE_NAME = resolveTestDatabaseName();

    @Autowired
    private DepartmentRepository departmentRepository;

    @Autowired
    private TeamRepository teamRepository;

    @Autowired
    private UserDepartmentRepository userDepartmentRepository;

    @Autowired
    private EntityManager entityManager;

    @DynamicPropertySource
    static void testDatabase(DynamicPropertyRegistry registry) {
        String host = System.getenv().getOrDefault("DB_HOST", "127.0.0.1");
        String port = System.getenv().getOrDefault("DB_PORT", "3306");
        registry.add("spring.datasource.url", () -> "jdbc:mysql://" + host + ":" + port + "/" + DATABASE_NAME
                + "?characterEncoding=UTF-8&connectionTimeZone=UTC&forceConnectionTimeZoneToSession=true"
                + "&sslMode=DISABLED&allowPublicKeyRetrieval=true");
    }

    /**
     * 测试只允许落在专用测试库上。
     *
     * <p>把库名钉死并做一次名字检查，避免本机 {@code .env} 里的 {@code DB_NAME} 让测试
     * 连上开发库 —— 测试库复用开发库会写坏别人的数据，也会让结论不可信。
     */
    private static String resolveTestDatabaseName() {
        String name = System.getenv().getOrDefault("TEST_DB_NAME", "pandora_test");
        if (!name.contains("test") && !name.startsWith("pandora_ci")) {
            throw new IllegalStateException("测试库名必须是专用测试库，实际为：" + name);
        }
        return name;
    }

    @BeforeEach
    void resetCapturedStatements() {
        SqlCaptureStatementInspector.clear();
    }

    @Test
    @DisplayName("部门集合读取只取摘要列，并由数据库按名称与标识排序")
    void departmentSummariesSelectSummaryColumnsAndOrderByKeys() {
        Department first = persist(new Department("Alpha", null));
        Department second = persist(new Department("Alpha", 30L));
        persist(new Department("Beta", 20L));
        Department stopped = persist(new Department("Alpha-archived", 40L));
        stopped.setStatus(RecordStatus.DISABLED);
        flushAndClear();
        SqlCaptureStatementInspector.clear();

        Page<DepartmentSummary> page = departmentRepository.findSummaries(
                RecordStatus.ENABLED, "Alpha", PageRequest.of(0, 10));

        assertThat(page.getContent()).containsExactly(
                new DepartmentSummary(first.getDeptId(), "Alpha", null),
                new DepartmentSummary(second.getDeptId(), "Alpha", 30L));
        assertThat(page.getTotalElements()).isEqualTo(2);

        String sql = selectOf("from department ");
        assertThat(selectListOf(sql))
                .contains("dept_id", "dept_name", "leader_id")
                .doesNotContain("status", "created_at", "updated_at");
        assertThat(orderByOf(sql)).contains("dept_name").contains("dept_id");
    }

    @Test
    @DisplayName("部门集合分页：总数与下一页判据由数据库查询给出")
    void departmentSummariesArePagedByDatabase() {
        Department first = persist(new Department("Alpha", null));
        Department second = persist(new Department("Alpha", 30L));
        Department third = persist(new Department("Beta", 20L));
        flushAndClear();

        Page<DepartmentSummary> firstPage = departmentRepository.findSummaries(
                RecordStatus.ENABLED, "", PageRequest.of(0, 2));
        Page<DepartmentSummary> lastPage = departmentRepository.findSummaries(
                RecordStatus.ENABLED, "", PageRequest.of(1, 2));

        assertThat(firstPage.getContent()).containsExactly(
                new DepartmentSummary(first.getDeptId(), "Alpha", null),
                new DepartmentSummary(second.getDeptId(), "Alpha", 30L));
        assertThat(firstPage.getTotalElements()).isEqualTo(3);
        assertThat(firstPage.hasNext()).isTrue();
        assertThat(lastPage.getContent())
                .containsExactly(new DepartmentSummary(third.getDeptId(), "Beta", 20L));
        assertThat(lastPage.hasNext()).isFalse();
    }

    @Test
    @DisplayName("团队集合读取只取摘要列（含显式部门），并由数据库按名称与标识排序")
    void teamSummariesSelectSummaryColumnsAndOrderByKeys() {
        Department department = persist(new Department("研发部", null));
        Team alpha = persist(new Team("Alpha队", department.getDeptId(), null));
        Team beta = persist(new Team("Beta队", department.getDeptId(), 20L));
        Team stopped = persist(new Team("Alpha-archived", department.getDeptId(), 30L));
        stopped.setStatus(RecordStatus.DISABLED);
        flushAndClear();
        SqlCaptureStatementInspector.clear();

        Page<TeamSummary> page = teamRepository.findSummaries(
                RecordStatus.ENABLED, "", PageRequest.of(0, 10));

        assertThat(page.getContent()).containsExactly(
                new TeamSummary(alpha.getTeamId(), "Alpha队", department.getDeptId(), null),
                new TeamSummary(beta.getTeamId(), "Beta队", department.getDeptId(), 20L));
        assertThat(page.getTotalElements()).isEqualTo(2);

        String sql = selectOf("from team ");
        assertThat(selectListOf(sql))
                .contains("team_id", "team_name", "dept_id", "leader_id")
                .doesNotContain("status", "created_at", "updated_at");
        assertThat(orderByOf(sql)).contains("team_name").contains("team_id");
    }

    @Test
    @DisplayName("用户—部门关系读取只取两端标识，并按另一端排序")
    void relationEntriesSelectOnlyBothEnds() {
        Department firstDepartment = persist(new Department("关系部门一", null));
        Department secondDepartment = persist(new Department("关系部门二", null));
        Department stoppedDepartment = persist(new Department("关系部门三", null));
        persist(new UserDepartment(77L, firstDepartment.getDeptId()));
        persist(new UserDepartment(77L, secondDepartment.getDeptId()));
        UserDepartment stopped = persist(new UserDepartment(77L, stoppedDepartment.getDeptId()));
        stopped.setStatus(RecordStatus.DISABLED);
        flushAndClear();
        SqlCaptureStatementInspector.clear();

        List<UserDepartmentEntry> entries =
                userDepartmentRepository.findEntriesByUserId(77L, RecordStatus.ENABLED);

        assertThat(entries).containsExactly(
                new UserDepartmentEntry(77L, firstDepartment.getDeptId()),
                new UserDepartmentEntry(77L, secondDepartment.getDeptId()));

        String sql = selectOf("from user_department ");
        assertThat(selectListOf(sql))
                .contains("user_id", "dept_id")
                .doesNotContain("status", "created_at", "updated_at");
        assertThat(orderByOf(sql)).contains("dept_id");

        SqlCaptureStatementInspector.clear();
        List<UserDepartmentEntry> byDepartment =
                userDepartmentRepository.findEntriesByDeptId(firstDepartment.getDeptId(), RecordStatus.ENABLED);

        assertThat(byDepartment).containsExactly(
                new UserDepartmentEntry(77L, firstDepartment.getDeptId()));
        String departmentSideSql = selectOf("from user_department ");
        assertThat(selectListOf(departmentSideSql))
                .contains("user_id", "dept_id")
                .doesNotContain("status", "created_at", "updated_at");
        assertThat(orderByOf(departmentSideSql)).contains("user_id");
    }

    private <T> T persist(T entity) {
        entityManager.persist(entity);
        return entity;
    }

    private void flushAndClear() {
        entityManager.flush();
        entityManager.clear();
    }

    /** 取该表上第一条内容查询（排除计数查询）的 SQL。 */
    private static String selectOf(String tableClause) {
        return SqlCaptureStatementInspector.statements().stream()
                .map(sql -> sql.replaceAll("\\s+", " ").trim().toLowerCase(Locale.ROOT))
                .filter(sql -> sql.startsWith("select "))
                .filter(sql -> !sql.startsWith("select count("))
                .filter(sql -> sql.contains(tableClause))
                .findFirst()
                .orElseThrow(() -> new AssertionError(
                        "没有捕获到 " + tableClause + " 的查询：" + SqlCaptureStatementInspector.statements()));
    }

    private static String selectListOf(String sql) {
        int from = sql.indexOf(" from ");
        if (from < 0) {
            throw new AssertionError("查询缺少 from 子句：" + sql);
        }
        return sql.substring(0, from);
    }

    private static String orderByOf(String sql) {
        int at = sql.indexOf(" order by ");
        if (at < 0) {
            throw new AssertionError("查询缺少排序键：" + sql);
        }
        return sql.substring(at + " order by ".length());
    }
}
