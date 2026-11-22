package com.pandora.server.tests;

import com.pandora.server.repositories.DepartmentRepository;
import com.pandora.server.repositories.TaskUserRepository;
import com.pandora.server.repositories.TeamRepository;
import com.pandora.server.repositories.UserTeamRepository;
import com.pandora.server.schema.Department;
import com.pandora.server.schema.PermissionCriterion;
import com.pandora.server.schema.PermissionOperation;
import com.pandora.server.schema.PermissionResource;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.TaskUser;
import com.pandora.server.schema.Team;
import com.pandora.server.schema.UserTeam;
import com.pandora.server.services.RelationLifecycleService;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.data.jpa.test.autoconfigure.DataJpaTest;
import org.springframework.boot.jdbc.test.autoconfigure.AutoConfigureTestDatabase;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.context.jdbc.Sql;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionTemplate;

import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 关系生命周期协调点的真实 SQLite 写入回归：只清理团队关系；
 * 任务关联与个人展示顺序在离职、失权重算和全量重算中都保留。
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
        "DROP TABLE IF EXISTS task_user",
        "DROP TABLE IF EXISTS task",
        "DROP TABLE IF EXISTS user_team",
        "DROP TABLE IF EXISTS team",
        "DROP TABLE IF EXISTS department",
        "CREATE TABLE task ("
                + "id INTEGER PRIMARY KEY AUTOINCREMENT, "
                + "name VARCHAR(200) NOT NULL, detail TEXT, creator_id BIGINT NOT NULL, "
                + "start_time TIMESTAMP NOT NULL, end_time TIMESTAMP NOT NULL, "
                + "completed_time TIMESTAMP, status VARCHAR(16) NOT NULL, "
                + "all_day BOOLEAN NOT NULL DEFAULT 0, "
                + "effective_end_time TIMESTAMP NOT NULL, "
                + "notification_revision BIGINT NOT NULL DEFAULT 0, active_request_notification_id BIGINT, "
                + "created_time TIMESTAMP NOT NULL)",
        "CREATE TABLE task_user ("
                + "id INTEGER PRIMARY KEY AUTOINCREMENT, task_id BIGINT NOT NULL, "
                + "user_id BIGINT NOT NULL, display_order INTEGER, "
                + "disabled BOOLEAN NOT NULL DEFAULT 0, "
                + "UNIQUE (task_id, user_id), UNIQUE (user_id, display_order))",
        "CREATE TABLE department ("
                + "dept_id INTEGER PRIMARY KEY AUTOINCREMENT, dept_name VARCHAR(64) NOT NULL, "
                + "leader_id BIGINT, status VARCHAR(16) NOT NULL DEFAULT 'ENABLED', "
                + "created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP, "
                + "updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP)",
        "CREATE TABLE team ("
                + "team_id INTEGER PRIMARY KEY AUTOINCREMENT, team_name VARCHAR(64) NOT NULL, "
                + "dept_id INTEGER NOT NULL, leader_id BIGINT, "
                + "status VARCHAR(16) NOT NULL DEFAULT 'ENABLED', "
                + "created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP, "
                + "updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP)",
        "CREATE TABLE user_team ("
                + "id INTEGER PRIMARY KEY AUTOINCREMENT, user_id BIGINT NOT NULL, "
                + "team_id INTEGER NOT NULL, disabled BOOLEAN NOT NULL DEFAULT 0, "
                + "UNIQUE (user_id, team_id))"
})
@Transactional(propagation = Propagation.NOT_SUPPORTED)
class RelationLifecycleSqliteTest {

    private static final long USER = 5L;

    private static final String DATABASE_URL = "jdbc:sqlite:file:relation-lifecycle-"
            + UUID.randomUUID() + "?mode=memory&cache=shared&busy_timeout=10000";

    @DynamicPropertySource
    static void sqliteDatabase(DynamicPropertyRegistry registry) {
        registry.add("spring.datasource.url", () -> DATABASE_URL);
        registry.add("spring.datasource.driver-class-name", () -> "org.sqlite.JDBC");
    }

    @Autowired TaskUserRepository taskUsers;
    @Autowired TeamRepository teams;
    @Autowired DepartmentRepository departments;
    @Autowired UserTeamRepository userTeams;
    @Autowired PlatformTransactionManager transactionManager;
    @Autowired JdbcTemplate jdbc;

    private FakeActorFacts actors;
    private FakePermissionCriteria criteria;
    private RelationLifecycleService lifecycle;

    @BeforeEach
    void setUp() {
        actors = new FakeActorFacts().employee(USER);
        criteria = FakePermissionCriteria.authoritativeMatrix();
        var facts = new FakeTaskOrganizationFacts()
                .person(USER, Role.EMPLOYEE, true, 10, 20)
                .person(3L, Role.TEAM_LEAD, true, 10, 20)
                .department(10, 3L, true)
                .team(20, 10, 3L, true);
        lifecycle = new RelationLifecycleService(userTeams, teams, departments, criteria, actors,
                new com.pandora.server.services.OrganizationHierarchy(facts),
                org.mockito.Mockito.mock(com.pandora.server.ports.OrganizationFactCorrection.class));
    }

    @Test
    @DisplayName("真实 SQL：离职/失权重算只清理团队关系，任务关联与展示顺序保留")
    void taskRelationsSurviveReconcileAndUserFactLoss() {
        long taskId = seedTaskRelation(3);
        int teamId = seedTeamMembership();
        criteria.put(Role.EMPLOYEE, PermissionOperation.view, PermissionResource.task,
                PermissionCriterion.stp);

        tx().executeWithoutResult(status -> lifecycle.reconcileUserViewRelations(USER));

        TaskUser retained = taskRelation(taskId);
        assertFalse(retained.isDisabled(), "任务关联不因查看权限重算而失效");
        assertEquals(3, retained.getDisplayOrder(), "个人展示顺序保留");

        actors.remove(USER).unknownUsersAreMissing();
        tx().executeWithoutResult(status -> lifecycle.reconcileUserViewRelations(USER));
        assertEquals(3, taskRelation(taskId).getDisplayOrder(), "用户事实缺失也不写任务关联");
        assertFalse(taskRelation(taskId).isDisabled());
    }

    @Test
    @DisplayName("真实 SQL：团队删除级联停用 user_team，行保留")
    void teamDeletionDisablesMembership() {
        int teamId = seedTeamMembership();
        tx().executeWithoutResult(status -> lifecycle.disableTeamRelationsForTeam(teamId, 1L));

        UserTeam relation = userTeam(teamId);
        assertTrue(relation.isDisabled());
        assertEquals(1, userTeams.findAll().size());
    }

    @Test
    @DisplayName("真实 SQL：部门删除级联停用其下团队的全部 user_team")
    void departmentDeletionDisablesMembershipsOfItsTeams() {
        int teamId = seedTeamMembership();
        Integer deptId = tx().execute(status -> teams.findByTeamIdAndStatus(teamId,
                com.pandora.server.schema.RecordStatus.ENABLED).orElseThrow().getDeptId());

        tx().executeWithoutResult(status -> lifecycle.disableTeamRelationsForDepartment(deptId, 1L));

        assertTrue(userTeam(teamId).isDisabled());
        assertEquals(1, userTeams.findAll().size());
    }

    @Test
    @DisplayName("真实 SQL：负团队编号影响0行，不误停用其他有效成员关系")
    void invalidTeamIdDoesNotDisableUnrelatedMembership() {
        int teamId = seedTeamMembership();
        assertEquals(0, tx().execute(
                status -> lifecycle.disableTeamRelationsForTeam(-1, 1L)).intValue());
        assertFalse(userTeam(teamId).isDisabled());
        assertEquals(1, userTeams.findAll().size());
    }

    @Test
    @DisplayName("真实 SQL：负部门编号影响0行，不误停用其他部门有效成员关系")
    void invalidDepartmentIdDoesNotDisableUnrelatedMembership() {
        int teamId = seedTeamMembership();
        assertEquals(0, tx().execute(
                status -> lifecycle.disableTeamRelationsForDepartment(-1, 1L)).intValue());
        assertFalse(userTeam(teamId).isDisabled());
        assertEquals(1, userTeams.findAll().size());
    }

    @Test
    @DisplayName("真实 SQL：hie 方向为上级命中下级团队，反向不命中")
    void hierarchyTeamAnchorUsesCorrectAsymmetricDirection() {
        int[] ids = tx().execute(status -> {
            Department department = departments.save(new Department("方向部", 3L));
            Team team = teams.save(new Team("方向组", department.getDeptId(), 4L));
            userTeams.save(UserTeam.create(3L, team.getTeamId()));
            return new int[]{department.getDeptId(), team.getTeamId()};
        });
        var facts = new FakeTaskOrganizationFacts()
                .person(3L, Role.DEPARTMENT_HEAD, true, ids[0], null)
                .person(4L, Role.TEAM_LEAD, true, ids[0], ids[1])
                .department(ids[0], 3L, true)
                .team(ids[1], ids[0], 4L, true);
        var hierarchy = new com.pandora.server.services.OrganizationHierarchy(facts);
        assertTrue(hierarchy.personAnchorHit(4L, 3L), "部门负责人命中下级团队负责人");
        assertFalse(hierarchy.personAnchorHit(3L, 4L), "下级不能反向命中上级");
        criteria.put(Role.DEPARTMENT_HEAD, PermissionOperation.view, PermissionResource.team,
                PermissionCriterion.hie);
        var directional = new RelationLifecycleService(userTeams, teams, departments, criteria,
                new FakeActorFacts().departmentHead(3L).teamLead(4L), hierarchy,
                org.mockito.Mockito.mock(com.pandora.server.ports.OrganizationFactCorrection.class));

        tx().executeWithoutResult(status -> directional.reconcileUserViewRelations(3L));

        assertFalse(userTeam(ids[1], 3L).isDisabled(),
                "canViewTeam 必须按 viewer→anchor 方向使用组织树");
    }

    @Test
    @DisplayName("真实 SQL：团队查看失权停用 user_team")
    void reconcileDisablesUserTeamWhenTeamViewLost() {
        int teamId = seedTeamMembership();
        criteria.put(Role.EMPLOYEE, PermissionOperation.view, PermissionResource.team,
                PermissionCriterion.stp);

        tx().executeWithoutResult(status -> lifecycle.reconcileUserViewRelations(USER));

        assertTrue(userTeam(teamId).isDisabled());
    }

    @Test
    @DisplayName("真实 SQL：用户事实缺失只停用团队关系，不触碰任务关系")
    void reconcileDisablesTeamRelationWhenUserFactMissing() {
        long taskId = seedTaskRelation(2);
        int teamId = seedTeamMembership();
        actors.remove(USER).unknownUsersAreMissing();

        tx().executeWithoutResult(status -> lifecycle.reconcileUserViewRelations(USER));

        assertEquals(2, taskRelation(taskId).getDisplayOrder());
        assertFalse(taskRelation(taskId).isDisabled());
        assertTrue(userTeam(teamId).isDisabled());
    }

    @Test
    @DisplayName("真实 SQL：全量重算停用无权团队关系，任务关系保持原样")
    void reconcileAllDoesNotTouchTaskRelations() {
        long taskId = seedTaskRelation(1);
        int teamId = seedTeamMembership();
        criteria.put(Role.EMPLOYEE, PermissionOperation.view, PermissionResource.team,
                PermissionCriterion.stp);

        tx().executeWithoutResult(status -> lifecycle.reconcileAllViewRelations());

        assertEquals(1, taskRelation(taskId).getDisplayOrder());
        assertFalse(taskRelation(taskId).isDisabled());
        assertTrue(userTeam(teamId).isDisabled());
    }

    @Test
    @DisplayName("真实 SQL：两个团队批量失效入口空集合返回 0，不制造关系行")
    void batchInvalidationIsEmptySafe() {
        assertEquals(0, tx().execute(
                status -> lifecycle.disableTeamRelationsForTeam(999, 1L)).intValue());
        assertEquals(0, tx().execute(
                status -> lifecycle.disableTeamRelationsForDepartment(999, 1L)).intValue());
        assertTrue(userTeams.findAll().isEmpty());
    }

    @Test
    @DisplayName("真实 SQL：两个团队批量失效入口重复调用幂等，不复活")
    void batchInvalidationRepeatsAreIdempotent() {
        int teamToDelete = seedTeamMembership();
        int teamInDeletedDepartment = seedTeamMembership();
        Integer deptId = tx().execute(status -> teams.findByTeamIdAndStatus(
                teamInDeletedDepartment, com.pandora.server.schema.RecordStatus.ENABLED)
                .orElseThrow().getDeptId());

        assertEquals(1, tx().execute(
                status -> lifecycle.disableTeamRelationsForTeam(teamToDelete, 1L)).intValue());
        assertEquals(0, tx().execute(
                status -> lifecycle.disableTeamRelationsForTeam(teamToDelete, 1L)).intValue());
        assertEquals(1, tx().execute(
                status -> lifecycle.disableTeamRelationsForDepartment(deptId, 1L)).intValue());
        assertEquals(0, tx().execute(
                status -> lifecycle.disableTeamRelationsForDepartment(deptId, 1L)).intValue());

        assertTrue(userTeam(teamToDelete).isDisabled());
        assertTrue(userTeam(teamInDeletedDepartment).isDisabled());
        assertEquals(2, userTeams.findAll().size());
    }

    private long seedTaskRelation(Integer displayOrder) {
        jdbc.update("insert into task(name,detail,creator_id,start_time,end_time,status,all_day,"
                        + "effective_end_time,notification_revision,created_time) "
                        + "values('生命周期任务','详情',?,CURRENT_TIMESTAMP,CURRENT_TIMESTAMP,"
                        + "'PENDING_REVIEW',0,CURRENT_TIMESTAMP,0,CURRENT_TIMESTAMP)",
                USER);
        Long taskId = jdbc.queryForObject("select max(id) from task", Long.class);
        jdbc.update("insert into task_user(task_id,user_id,display_order,disabled) values(?,?,?,0)",
                taskId, USER, displayOrder);
        return taskId;
    }

    private int seedTeamMembership() {
        return tx().execute(status -> {
            Department department = departments.save(new Department("生命周期部", null));
            Team team = teams.save(new Team("生命周期组", department.getDeptId(), null));
            userTeams.save(UserTeam.create(USER, team.getTeamId()));
            return team.getTeamId();
        });
    }

    private TaskUser taskRelation(long taskId) {
        return tx().execute(status -> taskUsers.findByTaskIdAndUserId(taskId, USER).orElseThrow());
    }

    private UserTeam userTeam(int teamId) {
        return userTeam(teamId, USER);
    }

    private UserTeam userTeam(int teamId, long userId) {
        return tx().execute(status -> userTeams.findByUserIdAndTeamId(userId, teamId).orElseThrow());
    }

    private TransactionTemplate tx() {
        return new TransactionTemplate(transactionManager);
    }
}
