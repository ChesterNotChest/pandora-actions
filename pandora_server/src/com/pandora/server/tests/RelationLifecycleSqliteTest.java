package com.pandora.server.tests;

import com.pandora.server.repositories.DepartmentRepository;
import com.pandora.server.repositories.TaskRepository;
import com.pandora.server.repositories.TaskUserRepository;
import com.pandora.server.repositories.TeamRepository;
import com.pandora.server.repositories.UserTeamRepository;
import com.pandora.server.schema.Department;
import com.pandora.server.schema.PermissionCriterion;
import com.pandora.server.schema.PermissionOperation;
import com.pandora.server.schema.PermissionResource;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.Task;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.schema.TaskUser;
import com.pandora.server.schema.Team;
import com.pandora.server.schema.UserTeam;
import com.pandora.server.services.RelationLifecycleService;
import com.pandora.server.services.TaskPermission;
import jakarta.persistence.EntityManager;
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

import java.time.LocalDateTime;
import java.time.ZoneOffset;
import java.util.List;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 关系生命周期协调点的真实 SQLite 写入回归：批量失效、按用户重算、恢复不自动复活。
 *
 * <p>只验证数据库事实，不把“读取时过滤”当成清理。矩阵用测试替身直接改格，
 * 与服务端真实 {@code PermissionCriteria} 的读取接缝一致。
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
                + "created_time TIMESTAMP NOT NULL, disabled BOOLEAN NOT NULL DEFAULT 0)",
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

    @Autowired
    private TaskRepository tasks;

    @Autowired
    private TaskUserRepository taskUsers;

    @Autowired
    private TeamRepository teams;

    @Autowired
    private DepartmentRepository departments;

    @Autowired
    private UserTeamRepository userTeams;

    @Autowired
    private PlatformTransactionManager transactionManager;

    @Autowired
    private EntityManager entityManager;

    @Autowired
    private JdbcTemplate jdbc;

    private FakeActorFacts actors;

    private FakePermissionCriteria criteria;

    private RelationLifecycleService lifecycle;

    @BeforeEach
    void setUp() {
        actors = new FakeActorFacts().employee(USER);
        criteria = FakePermissionCriteria.authoritativeMatrix();
        TaskPermission permission = new TaskPermission(actors, criteria, taskUsers);
        lifecycle = new RelationLifecycleService(
                taskUsers, userTeams, tasks, teams, departments, permission, criteria, actors,
                org.mockito.Mockito.mock(com.pandora.server.services.NotificationDeliveryCorrectionService.class));
    }

    @Test
    @DisplayName("真实 SQL：任务删除级联停用 task_user 并清空 displayOrder")
    void taskDeletionInvalidatesAndClearsOrder() {
        long taskId = seedTaskWithRelation(1);
        tx().executeWithoutResult(status -> lifecycle.disableTaskRelationsForTask(taskId));

        TaskUser relation = taskRelation(taskId);
        assertTrue(relation.isDisabled());
        assertNull(relation.getDisplayOrder());
    }

    @Test
    @DisplayName("真实 SQL：用户离职级联停用其 task_user 并清空 displayOrder")
    void userDepartureInvalidatesTaskRelations() {
        long taskId = seedTaskWithRelation(2);
        tx().executeWithoutResult(status -> lifecycle.disableTaskRelationsForUser(USER));

        TaskUser relation = taskRelation(taskId);
        assertTrue(relation.isDisabled());
        assertNull(relation.getDisplayOrder());
    }

    @Test
    @DisplayName("真实 SQL：团队删除级联停用 user_team，行保留")
    void teamDeletionDisablesMembership() {
        int teamId = seedTeamMembership();
        tx().executeWithoutResult(status -> lifecycle.disableTeamRelationsForTeam(teamId));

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

        tx().executeWithoutResult(status -> lifecycle.disableTeamRelationsForDepartment(deptId));

        assertTrue(userTeam(teamId).isDisabled());
        assertEquals(1, userTeams.findAll().size());
    }

    @Test
    @DisplayName("真实 SQL：负团队编号影响0行，不误停用其他有效成员关系")
    void invalidTeamIdDoesNotDisableUnrelatedMembership() {
        int teamId = seedTeamMembership();
        assertEquals(0, tx().execute(
                status -> lifecycle.disableTeamRelationsForTeam(-1)).intValue());
        assertFalse(userTeam(teamId).isDisabled());
        assertEquals(1, userTeams.findAll().size());
    }

    @Test
    @DisplayName("真实 SQL：负部门编号影响0行，不误停用其他部门的有效成员关系")
    void invalidDepartmentIdDoesNotDisableUnrelatedMembership() {
        int teamId = seedTeamMembership();
        assertEquals(0, tx().execute(
                status -> lifecycle.disableTeamRelationsForDepartment(-1)).intValue());
        assertFalse(userTeam(teamId).isDisabled());
        assertEquals(1, userTeams.findAll().size());
    }

    @Test
    @DisplayName("真实 SQL：四个批量失效入口在空集合上都返回 0 且不制造关系行")
    void batchInvalidationIsEmptySafe() {
        assertEquals(0, tx().execute(
                status -> lifecycle.disableTaskRelationsForTask(999L)).intValue());
        assertEquals(0, tx().execute(
                status -> lifecycle.disableTaskRelationsForUser(999L)).intValue());
        assertEquals(0, tx().execute(
                status -> lifecycle.disableTeamRelationsForTeam(999)).intValue());
        assertEquals(0, tx().execute(
                status -> lifecycle.disableTeamRelationsForDepartment(999)).intValue());

        assertTrue(taskUsers.findAll().isEmpty());
        assertTrue(userTeams.findAll().isEmpty());
    }

    @Test
    @DisplayName("真实 SQL：四个批量失效入口重复调用幂等，第二次影响 0 行且不复活")
    void batchInvalidationRepeatsAreIdempotent() {
        long taskToDelete = seedTaskWithRelation(1);
        long taskToDetach = seedTaskWithRelation(2);
        int teamToDelete = seedTeamMembership();
        int teamInDeletedDepartment = seedTeamMembership();
        Integer deptId = tx().execute(status -> teams.findByTeamIdAndStatus(
                teamInDeletedDepartment, com.pandora.server.schema.RecordStatus.ENABLED)
                .orElseThrow().getDeptId());

        assertEquals(1, tx().execute(
                status -> lifecycle.disableTaskRelationsForTask(taskToDelete)).intValue());
        assertEquals(0, tx().execute(
                status -> lifecycle.disableTaskRelationsForTask(taskToDelete)).intValue());
        assertEquals(1, tx().execute(
                status -> lifecycle.disableTaskRelationsForUser(USER)).intValue());
        assertEquals(0, tx().execute(
                status -> lifecycle.disableTaskRelationsForUser(USER)).intValue());
        assertEquals(1, tx().execute(
                status -> lifecycle.disableTeamRelationsForTeam(teamToDelete)).intValue());
        assertEquals(0, tx().execute(
                status -> lifecycle.disableTeamRelationsForTeam(teamToDelete)).intValue());
        assertEquals(1, tx().execute(
                status -> lifecycle.disableTeamRelationsForDepartment(deptId)).intValue());
        assertEquals(0, tx().execute(
                status -> lifecycle.disableTeamRelationsForDepartment(deptId)).intValue());

        TaskUser deletedTaskRelation = taskRelation(taskToDelete);
        assertTrue(deletedTaskRelation.isDisabled());
        assertNull(deletedTaskRelation.getDisplayOrder());
        TaskUser detachedTaskRelation = taskRelation(taskToDetach);
        assertTrue(detachedTaskRelation.isDisabled());
        assertNull(detachedTaskRelation.getDisplayOrder());
        assertTrue(userTeam(teamToDelete).isDisabled());
        assertTrue(userTeam(teamInDeletedDepartment).isDisabled());
        assertEquals(2, userTeams.findAll().size(), "级联失效必须保留关系行");
    }

    @Test
    @DisplayName("真实 SQL：用户失权重算只停用无权关系；恢复权限不自动复活")
    void reconcileDisablesLostViewAndDoesNotRevive() {
        long taskId = seedTaskWithRelation(1);
        criteria.put(Role.EMPLOYEE, PermissionOperation.view, PermissionResource.task,
                PermissionCriterion.stp);

        tx().executeWithoutResult(status -> lifecycle.reconcileUserViewRelations(USER));

        TaskUser lost = taskRelation(taskId);
        assertTrue(lost.isDisabled());
        assertNull(lost.getDisplayOrder());

        criteria.put(Role.EMPLOYEE, PermissionOperation.view, PermissionResource.task,
                PermissionCriterion.hie);
        tx().executeWithoutResult(status -> lifecycle.reconcileUserViewRelations(USER));
        assertTrue(taskRelation(taskId).isDisabled(), "权限恢复不得自动复活关系");

        // 显式重新关联才恢复；旧展示顺序保持清空。
        tx().executeWithoutResult(status -> {
            TaskUser relation = taskUsers.findByTaskIdAndUserId(taskId, USER).orElseThrow();
            relation.enable();
            taskUsers.save(relation);
        });
        TaskUser revived = taskRelation(taskId);
        assertFalse(revived.isDisabled());
        assertNull(revived.getDisplayOrder());
    }

    @Test
    @DisplayName("真实 SQL：团队查看失权同样停用 user_team")
    void reconcileDisablesUserTeamWhenTeamViewLost() {
        int teamId = seedTeamMembership();
        criteria.put(Role.EMPLOYEE, PermissionOperation.view, PermissionResource.team,
                PermissionCriterion.stp);

        tx().executeWithoutResult(status -> lifecycle.reconcileUserViewRelations(USER));

        assertTrue(userTeam(teamId).isDisabled());
    }

    @Test
    @DisplayName("真实 SQL：用户事实缺失时停用其任务与团队关系并释放展示顺序")
    void reconcileDisablesRelationsWhenUserFactMissing() {
        long taskId = seedTaskWithRelation(3);
        int teamId = seedTeamMembership();
        actors.remove(USER).unknownUsersAreMissing();

        tx().executeWithoutResult(status -> lifecycle.reconcileUserViewRelations(USER));

        TaskUser taskRelation = taskRelation(taskId);
        assertTrue(taskRelation.isDisabled());
        assertNull(taskRelation.getDisplayOrder());
        assertTrue(userTeam(teamId).isDisabled());
    }

    @Test
    @DisplayName("真实 SQL：全量重算入口在写事务内停用所有无权关系")
    void reconcileAllDisablesLostRelations() {
        long taskId = seedTaskWithRelation(1);
        int teamId = seedTeamMembership();
        criteria.put(Role.EMPLOYEE, PermissionOperation.view, PermissionResource.task,
                PermissionCriterion.stp);
        criteria.put(Role.EMPLOYEE, PermissionOperation.view, PermissionResource.team,
                PermissionCriterion.stp);

        tx().executeWithoutResult(status -> lifecycle.reconcileAllViewRelations());

        assertTrue(taskRelation(taskId).isDisabled());
        assertTrue(userTeam(teamId).isDisabled());
    }

    @Test
    @DisplayName("真实 SQL：全量重算跳过已失效关系，不复活也不清空历史展示顺序")
    void reconcileAllSkipsAlreadyDisabledRelations() {
        long taskId = seedTaskWithRelation(4);
        int teamId = seedTeamMembership();
        tx().executeWithoutResult(status -> {
            jdbc.update("update task_user set disabled=1, display_order=5 where task_id=?", taskId);
            jdbc.update("update user_team set disabled=1 where team_id=?", teamId);
        });

        tx().executeWithoutResult(status -> lifecycle.reconcileAllViewRelations());

        TaskUser skipped = taskRelation(taskId);
        assertTrue(skipped.isDisabled());
        assertEquals(5, skipped.getDisplayOrder(),
                "已失效行必须跳过，不能被重算再次 disable 而清空历史顺序");
        assertTrue(userTeam(teamId).isDisabled());
    }

    @Test
    @DisplayName("真实 SQL：全量重算在无任何关系时为空操作，不制造关系行")
    void reconcileAllOnEmptyStateCreatesNoRelations() {
        tx().executeWithoutResult(status -> lifecycle.reconcileAllViewRelations());

        assertTrue(taskUsers.findAll().isEmpty(), "空状态不制造任务关系行");
        assertTrue(userTeams.findAll().isEmpty(), "空状态不制造团队关系行");
    }

    private long seedTaskWithRelation(Integer displayOrder) {
        return tx().execute(status -> {
            Task task = tasks.save(Task.create(
                    "生命周期任务",
                    "详情",
                    USER,
                    LocalDateTime.of(2026, 10, 1, 9, 0).toInstant(ZoneOffset.ofHours(8)),
                    LocalDateTime.of(2026, 10, 5, 9, 0).toInstant(ZoneOffset.ofHours(8)),
                    TaskStatus.PENDING_REVIEW,
                    LocalDateTime.of(2026, 10, 1, 9, 0).toInstant(ZoneOffset.ofHours(8))));
            TaskUser relation = TaskUser.create(task.getId(), USER);
            if (displayOrder != null) {
                relation.showAt(displayOrder);
            }
            taskUsers.save(relation);
            return task.getId();
        });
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
        return tx().execute(status -> userTeams.findByUserIdAndTeamId(USER, teamId).orElseThrow());
    }

    private TransactionTemplate tx() {
        return new TransactionTemplate(transactionManager);
    }
}
