package com.pandora.server.tests;

import com.pandora.server.repositories.UserDepartmentRepository;
import com.pandora.server.repositories.DepartmentRepository;
import com.pandora.server.repositories.TeamRepository;
import com.pandora.server.repositories.UserTeamRepository;
import com.pandora.server.requests.TeamSummary;
import com.pandora.server.requests.UserDepartmentEntry;
import com.pandora.server.schema.Department;
import com.pandora.server.schema.RecordStatus;
import com.pandora.server.schema.Team;
import com.pandora.server.schema.UserDepartment;
import com.pandora.server.schema.UserTeam;
import jakarta.persistence.EntityManager;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.data.jpa.test.autoconfigure.DataJpaTest;
import org.springframework.boot.jdbc.test.autoconfigure.AutoConfigureTestDatabase;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.context.jdbc.Sql;

import java.util.List;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 有效组织结构读取的真实 SQL 验证：停用团队/部门的关系不返回，分页 total 同条件。
 *
 * <p>SQLite 只替代测试数据库；Flyway 关闭，表由测试 DDL 建立。不连接真实库。
 */
@DataJpaTest(properties = {
        "spring.config.import=",
        "spring.flyway.enabled=false",
        "spring.jpa.hibernate.ddl-auto=none",
        "spring.jpa.database-platform=org.hibernate.community.dialect.SQLiteDialect"
})
@AutoConfigureTestDatabase(replace = AutoConfigureTestDatabase.Replace.NONE)
@Sql(statements = {
        "DROP TABLE IF EXISTS user_team",
        "DROP TABLE IF EXISTS user_department",
        "DROP TABLE IF EXISTS team",
        "DROP TABLE IF EXISTS department",
        "CREATE TABLE department (dept_id INTEGER PRIMARY KEY AUTOINCREMENT, "
                + "dept_name VARCHAR(64) NOT NULL, leader_id BIGINT, "
                + "status VARCHAR(16) NOT NULL DEFAULT 'ENABLED', "
                + "created_at TIMESTAMP, updated_at TIMESTAMP)",
        "CREATE TABLE team (team_id INTEGER PRIMARY KEY AUTOINCREMENT, "
                + "team_name VARCHAR(64) NOT NULL, dept_id INTEGER NOT NULL, leader_id BIGINT, "
                + "status VARCHAR(16) NOT NULL DEFAULT 'ENABLED', "
                + "created_at TIMESTAMP, updated_at TIMESTAMP)",
        "CREATE TABLE user_department (id INTEGER PRIMARY KEY AUTOINCREMENT, "
                + "user_id BIGINT NOT NULL, dept_id INTEGER NOT NULL, "
                + "status VARCHAR(16) NOT NULL DEFAULT 'ENABLED', "
                + "created_at TIMESTAMP, updated_at TIMESTAMP, UNIQUE (user_id, dept_id))",
        "CREATE TABLE user_team (id INTEGER PRIMARY KEY AUTOINCREMENT, "
                + "user_id BIGINT NOT NULL, team_id INTEGER NOT NULL, "
                + "disabled BOOLEAN NOT NULL DEFAULT 0, UNIQUE (user_id, team_id))"
})
class OrganizationReadVisibilitySqliteTest {

    private static final String DATABASE_URL =
            "jdbc:sqlite:file:org-read-" + UUID.randomUUID() + "?mode=memory&cache=shared";

    @DynamicPropertySource
    static void sqliteDatabase(DynamicPropertyRegistry registry) {
        registry.add("spring.datasource.url", () -> DATABASE_URL);
        registry.add("spring.datasource.driver-class-name", () -> "org.sqlite.JDBC");
    }

    @Autowired
    private DepartmentRepository departments;

    @Autowired
    private TeamRepository teams;

    @Autowired
    private UserDepartmentRepository userDepartments;

    @Autowired
    private UserTeamRepository userTeams;

    @Autowired
    private EntityManager entityManager;

    @Test
    @DisplayName("真实 SQL：用户—部门读取排除停用部门，按停用部门查询返回空")
    void departmentReadsExcludeDisabledDepartments() {
        Department active = departments.save(new Department("研发部", null));
        Department disabled = departments.save(new Department("旧部门", null));
        disabled.setStatus(RecordStatus.DISABLED);
        departments.save(disabled);
        userDepartments.save(new UserDepartment(7L, active.getDeptId()));
        userDepartments.save(new UserDepartment(7L, disabled.getDeptId()));
        entityManager.flush();

        List<UserDepartmentEntry> byUser =
                userDepartments.findEntriesByUserId(7L, RecordStatus.ENABLED);
        assertEquals(List.of(new UserDepartmentEntry(7L, active.getDeptId())), byUser);
        assertTrue(userDepartments.findEntriesByDeptId(
                disabled.getDeptId(), RecordStatus.ENABLED).isEmpty());
        assertEquals(List.of(new UserDepartmentEntry(7L, active.getDeptId())),
                userDepartments.findEntriesByDeptId(active.getDeptId(), RecordStatus.ENABLED));
    }

    @Test
    @DisplayName("真实 SQL：用户—团队读取排除停用团队/部门，分页 total 与 items 同条件")
    void teamReadsExcludeDisabledTeamOrDepartment() {
        Department activeDept = departments.save(new Department("研发部", null));
        Department disabledDept = departments.save(new Department("旧部门", null));
        disabledDept.setStatus(RecordStatus.DISABLED);
        departments.save(disabledDept);

        Team visible = teams.save(new Team("平台组", activeDept.getDeptId(), null));
        Team disabledTeam = teams.save(new Team("旧团队", activeDept.getDeptId(), null));
        disabledTeam.setStatus(RecordStatus.DISABLED);
        teams.save(disabledTeam);
        Team teamUnderDisabledDept = teams.save(new Team("撤并团队", disabledDept.getDeptId(), null));

        userTeams.save(UserTeam.create(7L, visible.getTeamId()));
        userTeams.save(UserTeam.create(7L, disabledTeam.getTeamId()));
        userTeams.save(UserTeam.create(7L, teamUnderDisabledDept.getTeamId()));
        entityManager.flush();

        Page<UserTeam> byUser = userTeams.findReadableByUserIdOrderByIdAsc(
                7L, RecordStatus.ENABLED, PageRequest.of(0, 10));
        assertEquals(1, byUser.getTotalElements());
        assertEquals(List.of(visible.getTeamId()),
                byUser.getContent().stream().map(UserTeam::getTeamId).toList());
        assertTrue(userTeams.findReadableByTeamIdOrderByIdAsc(
                disabledTeam.getTeamId(), RecordStatus.ENABLED, PageRequest.of(0, 10))
                .getContent().isEmpty());
        assertTrue(userTeams.findReadableByTeamIdOrderByIdAsc(
                teamUnderDisabledDept.getTeamId(), RecordStatus.ENABLED, PageRequest.of(0, 10))
                .getContent().isEmpty());
        assertEquals(1, userTeams.findReadableByTeamIdOrderByIdAsc(
                visible.getTeamId(), RecordStatus.ENABLED, PageRequest.of(0, 10))
                .getTotalElements());
    }

    @Test
    @DisplayName("真实 SQL：团队摘要按名称过滤，total 与条目使用同一谓词")
    void teamSummaryQueryFiltersByNameAndKeepsTotalInSamePredicate() {
        Department dept = departments.save(new Department("研发部", null));
        teams.save(new Team("研发一队", dept.getDeptId(), null));
        teams.save(new Team("研发二队", dept.getDeptId(), null));
        teams.save(new Team("市场队", dept.getDeptId(), null));
        Team disabled = teams.save(new Team("研发旧队", dept.getDeptId(), null));
        disabled.setStatus(RecordStatus.DISABLED);
        teams.save(disabled);
        entityManager.flush();

        Page<TeamSummary> found = teams.findSummaries(
                RecordStatus.ENABLED, "研发", PageRequest.of(0, 20));

        assertEquals(2, found.getTotalElements());
        assertEquals(List.of("研发一队", "研发二队"),
                found.getContent().stream().map(TeamSummary::teamName).toList());

        Page<TeamSummary> none = teams.findSummaries(
                RecordStatus.ENABLED, "不存在", PageRequest.of(0, 20));
        assertTrue(none.getContent().isEmpty());
        assertEquals(0, none.getTotalElements());
    }
}
