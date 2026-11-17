package com.pandora.server.tests;

import com.pandora.server.ports.UserAffiliationFacts.Affiliations;
import com.pandora.server.repositories.DepartmentRepository;
import com.pandora.server.repositories.TeamRepository;
import com.pandora.server.repositories.UserDepartmentRepository;
import com.pandora.server.repositories.UserTeamRepository;
import com.pandora.server.requests.DepartmentSummary;
import com.pandora.server.requests.TeamSummary;
import com.pandora.server.schema.Department;
import com.pandora.server.schema.Position;
import com.pandora.server.schema.RecordStatus;
import com.pandora.server.schema.Team;
import com.pandora.server.schema.UserDepartment;
import com.pandora.server.schema.UserTeam;
import com.pandora.server.services.OrganizationAffiliationFacts;
import jakarta.persistence.EntityManager;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.data.jpa.test.autoconfigure.DataJpaTest;
import org.springframework.boot.jdbc.test.autoconfigure.AutoConfigureTestDatabase;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.context.jdbc.Sql;

import java.util.List;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 用户详情归属与职位上限窄事实的真实 SQL 验证。
 *
 * <p>SQLite 只替代测试数据库：Hibernate 仍解析生产 JPQL、生成并执行 SQL。
 * 本测试不连接开发库、业务库或任何外部数据库；Flyway 关闭，表结构由测试内
 * 的 DDL 建立。
 */
@DataJpaTest(properties = {
        "spring.config.import=",
        "spring.flyway.enabled=false",
        "spring.jpa.hibernate.ddl-auto=none",
        "spring.jpa.database-platform=org.hibernate.community.dialect.SQLiteDialect",
        "spring.datasource.hikari.maximum-pool-size=2",
        "spring.datasource.hikari.minimum-idle=1"
})
@AutoConfigureTestDatabase(replace = AutoConfigureTestDatabase.Replace.NONE)
@Sql(statements = {
        "DROP TABLE IF EXISTS user_team",
        "DROP TABLE IF EXISTS user_department",
        "DROP TABLE IF EXISTS team",
        "DROP TABLE IF EXISTS department",
        "CREATE TABLE department ("
                + "dept_id INTEGER PRIMARY KEY AUTOINCREMENT, "
                + "dept_name VARCHAR(64) NOT NULL, leader_id BIGINT, "
                + "status VARCHAR(16) NOT NULL DEFAULT 'ENABLED', "
                + "created_at TIMESTAMP, updated_at TIMESTAMP)",
        "CREATE TABLE team ("
                + "team_id INTEGER PRIMARY KEY AUTOINCREMENT, "
                + "team_name VARCHAR(64) NOT NULL, dept_id INTEGER NOT NULL, leader_id BIGINT, "
                + "status VARCHAR(16) NOT NULL DEFAULT 'ENABLED', "
                + "created_at TIMESTAMP, updated_at TIMESTAMP)",
        "CREATE TABLE user_department ("
                + "id INTEGER PRIMARY KEY AUTOINCREMENT, "
                + "user_id BIGINT NOT NULL, dept_id INTEGER NOT NULL, "
                + "status VARCHAR(16) NOT NULL DEFAULT 'ENABLED', "
                + "created_at TIMESTAMP, updated_at TIMESTAMP, "
                + "UNIQUE (user_id, dept_id))",
        "CREATE TABLE user_team ("
                + "id INTEGER PRIMARY KEY AUTOINCREMENT, "
                + "user_id BIGINT NOT NULL, team_id INTEGER NOT NULL, "
                + "disabled BOOLEAN NOT NULL DEFAULT 0, "
                + "UNIQUE (user_id, team_id))"
})
class UserAffiliationSqliteTest {

    private static final String DATABASE_URL =
            "jdbc:sqlite:file:user-affiliation-" + UUID.randomUUID() + "?mode=memory&cache=shared";

    @DynamicPropertySource
    static void sqliteDatabase(DynamicPropertyRegistry registry) {
        registry.add("spring.datasource.url", () -> DATABASE_URL);
        registry.add("spring.datasource.driver-class-name", () -> "org.sqlite.JDBC");
    }

    @Autowired
    private UserDepartmentRepository userDepartments;

    @Autowired
    private UserTeamRepository userTeams;

    @Autowired
    private DepartmentRepository departments;

    @Autowired
    private TeamRepository teams;

    @Autowired
    private EntityManager entityManager;

    private OrganizationAffiliationFacts facts() {
        return new OrganizationAffiliationFacts(userDepartments, userTeams, departments, teams);
    }

    @Test
    @DisplayName("真实关系：详情只投影有效成员归属，停用关系/停用组织不返回，负责人事实单独给出")
    void projectsOnlyActiveMemberAffiliations() {
        Department engineering = departments.save(new Department("研发部", 1L));
        Department market = departments.save(new Department("市场部", null));
        Department disabledDepartment = departments.save(new Department("已撤销部", null));
        disabledDepartment.setStatus(RecordStatus.DISABLED);
        departments.save(disabledDepartment);

        Team platform = teams.save(new Team("平台组", engineering.getDeptId(), 1L));
        Team growth = teams.save(new Team("增长组", market.getDeptId(), null));
        Team disabledTeam = teams.save(new Team("旧团队", engineering.getDeptId(), null));
        disabledTeam.setStatus(RecordStatus.DISABLED);
        teams.save(disabledTeam);

        userDepartments.save(new UserDepartment(1L, engineering.getDeptId()));
        UserDepartment disabledMembership = new UserDepartment(1L, market.getDeptId());
        disabledMembership.setStatus(RecordStatus.DISABLED);
        userDepartments.save(disabledMembership);
        userDepartments.save(new UserDepartment(1L, disabledDepartment.getDeptId()));

        userTeams.save(UserTeam.create(1L, platform.getTeamId()));
        userTeams.save(UserTeam.create(1L, growth.getTeamId()));
        UserTeam disabledTeamMembership = UserTeam.create(1L, disabledTeam.getTeamId());
        disabledTeamMembership.disable();
        userTeams.save(disabledTeamMembership);
        entityManager.flush();

        Affiliations affiliations = facts().find(1L);

        assertEquals(List.of(new DepartmentSummary(engineering.getDeptId(), "研发部", 1L)),
                affiliations.departments());
        assertEquals(List.of(
                        new TeamSummary(platform.getTeamId(), "平台组", engineering.getDeptId(), 1L),
                        new TeamSummary(growth.getTeamId(), "增长组", market.getDeptId(), null)),
                affiliations.teams());
        assertEquals(List.of(engineering.getDeptId()), affiliations.ledDepartmentIds());
        assertEquals(List.of(platform.getTeamId()), affiliations.ledTeamIds());

        Affiliations empty = facts().find(99L);
        assertTrue(empty.departments().isEmpty());
        assertTrue(empty.teams().isEmpty());
        assertTrue(empty.ledDepartmentIds().isEmpty());
        assertTrue(empty.ledTeamIds().isEmpty());
    }

    @Test
    @DisplayName("真实关系：普通成员上限不变，负责人必须精确匹配且可空/可负责多个组织")
    void positionLimitUsesMemberUpperBoundAndExactLeaderFacts() {
        Department engineering = departments.save(new Department("研发部", 5L));
        Department secondEngineering = departments.save(new Department("研发二部", 5L));
        Department ledBySix = departments.save(new Department("六部", 6L));
        Department emptyLeaderDepartment = departments.save(new Department("七部", null));
        Team platform = teams.save(new Team("平台组", engineering.getDeptId(), 6L));
        Team teamSeven = teams.save(new Team("七队", emptyLeaderDepartment.getDeptId(), 7L));

        // 用户 1：部门成员 + 团队成员；用户 2：只有部门成员；用户 3：只有团队成员。
        userDepartments.save(new UserDepartment(1L, engineering.getDeptId()));
        userDepartments.save(new UserDepartment(2L, engineering.getDeptId()));
        userTeams.save(UserTeam.create(1L, platform.getTeamId()));
        userTeams.save(UserTeam.create(3L, platform.getTeamId()));
        entityManager.flush();

        OrganizationAffiliationFacts facts = facts();

        // 普通成员 upper bound 不变：部门成员可到部门老总，团队成员可到团队长。
        assertFalse(facts.fitsPosition(1L, Position.ADMIN));
        assertFalse(facts.fitsPosition(1L, Position.DEPT_HEAD));
        assertTrue(facts.fitsPosition(1L, Position.TEAM_LEAD));

        assertFalse(facts.fitsPosition(2L, Position.ADMIN));
        assertTrue(facts.fitsPosition(2L, Position.DEPT_HEAD));
        assertTrue(facts.fitsPosition(2L, Position.TEAM_LEAD));

        assertFalse(facts.fitsPosition(3L, Position.DEPT_HEAD));
        assertTrue(facts.fitsPosition(3L, Position.TEAM_LEAD));
        assertTrue(facts.fitsPosition(3L, Position.STAFF));

        // 用户 4：无任何关系；用户 5：负责两个部门；用户 6：同时负责部门和团队；
        // 用户 7：只负责团队。
        assertTrue(facts.fitsPosition(4L, Position.ADMIN));
        assertFalse(facts.fitsPosition(5L, Position.ADMIN));
        assertTrue(facts.fitsPosition(5L, Position.DEPT_HEAD));
        assertFalse(facts.fitsPosition(5L, Position.TEAM_LEAD));
        assertFalse(facts.fitsPosition(5L, Position.STAFF));

        assertFalse(facts.fitsPosition(6L, Position.DEPT_HEAD));
        assertFalse(facts.fitsPosition(6L, Position.TEAM_LEAD));
        assertFalse(facts.fitsPosition(6L, Position.STAFF));

        assertFalse(facts.fitsPosition(7L, Position.DEPT_HEAD));
        assertTrue(facts.fitsPosition(7L, Position.TEAM_LEAD));
        assertFalse(facts.fitsPosition(7L, Position.STAFF));

        // 负责人关系来自 department.leader_id / team.leader_id，不依赖成员关系；
        // 负责人可空，且不限制一人负责多个组织。
        assertEquals(List.of(engineering.getDeptId(), secondEngineering.getDeptId()),
                facts.find(5L).ledDepartmentIds());
        assertEquals(List.of(ledBySix.getDeptId()), facts.find(6L).ledDepartmentIds());
        assertEquals(List.of(platform.getTeamId()), facts.find(6L).ledTeamIds());
        assertTrue(facts.find(7L).ledDepartmentIds().isEmpty());
        assertEquals(List.of(teamSeven.getTeamId()), facts.find(7L).ledTeamIds());
        assertTrue(facts.find(99L).ledDepartmentIds().isEmpty());
        assertTrue(facts.find(99L).ledTeamIds().isEmpty());
    }

    @Test
    @DisplayName("真实关系：已停用的部门/团队关系不参与详情投影与职位上限判定")
    void disabledRelationsDoNotAffectAffiliationOrPositionLimits() {
        Department engineering = departments.save(new Department("研发部", 1L));
        Team platform = teams.save(new Team("平台组", engineering.getDeptId(), 2L));
        UserDepartment membership = userDepartments.save(
                new UserDepartment(8L, engineering.getDeptId()));
        membership.setStatus(RecordStatus.DISABLED);
        userDepartments.save(membership);
        UserTeam teamMembership = userTeams.save(
                UserTeam.create(8L, platform.getTeamId()));
        teamMembership.disable();
        userTeams.save(teamMembership);
        entityManager.flush();

        OrganizationAffiliationFacts facts = facts();

        assertTrue(facts.find(8L).departments().isEmpty());
        assertTrue(facts.find(8L).teams().isEmpty());
        assertTrue(facts.fitsPosition(8L, Position.ADMIN),
                "失效关系不应再限制职位变更");
    }
}
