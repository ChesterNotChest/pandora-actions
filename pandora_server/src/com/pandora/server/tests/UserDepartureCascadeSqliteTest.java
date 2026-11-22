package com.pandora.server.tests;

import com.pandora.server.adapters.UserDepartureRelationsAdapter;
import com.pandora.server.adapters.UserFactsAdapter;
import com.pandora.server.adapters.UserLifecycleLockAdapter;
import com.pandora.server.adapters.UserNamesAdapter;
import com.pandora.server.ports.UserFactsPort;
import com.pandora.server.ports.UserLifecycleLockPort;
import com.pandora.server.repositories.DepartmentRepository;
import com.pandora.server.repositories.RolePermissionRepository;
import com.pandora.server.repositories.TaskUserRepository;
import com.pandora.server.repositories.TeamRepository;
import com.pandora.server.repositories.UserDepartmentRepository;
import com.pandora.server.repositories.UserRepository;
import com.pandora.server.repositories.UserTeamRepository;
import com.pandora.server.requests.CreateUserDepartmentRequest;
import com.pandora.server.requests.UpdateDepartmentRequest;
import com.pandora.server.requests.UpdateTeamRequest;
import com.pandora.server.requests.UserDtos;
import com.pandora.server.schema.AccountStatus;
import com.pandora.server.schema.Department;
import com.pandora.server.schema.PermissionCriterion;
import com.pandora.server.schema.Position;
import com.pandora.server.schema.RecordStatus;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.RolePermission;
import com.pandora.server.schema.Team;
import com.pandora.server.schema.UserDepartment;
import com.pandora.server.schema.UserTeam;
import com.pandora.server.services.ApiException;
import com.pandora.server.services.BusinessException;
import com.pandora.server.services.CurrentOperatorProvider;
import com.pandora.server.services.DepartmentService;
import com.pandora.server.services.ErrorCode;
import com.pandora.server.services.OrganizationAffiliationFacts;
import com.pandora.server.services.OrganizationFacts;
import com.pandora.server.services.PermissionEvaluator.UserFact;
import com.pandora.server.services.PermissionService;
import com.pandora.server.services.RelationLifecycleService;
import com.pandora.server.services.SessionRevocation;
import com.pandora.server.services.TaskActorFacts;
import com.pandora.server.services.TeamMemberFacts;
import com.pandora.server.services.TeamService;
import com.pandora.server.services.UserDepartmentService;
import com.pandora.server.services.UserFacts;
import com.pandora.server.services.UserService;
import com.pandora.server.services.UserTeamPermission;
import com.pandora.server.services.UserTeamService;
import jakarta.persistence.EntityManager;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.data.jpa.test.autoconfigure.DataJpaTest;
import org.springframework.boot.jdbc.test.autoconfigure.AutoConfigureTestDatabase;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.context.jdbc.Sql;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionTemplate;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;
import java.util.Optional;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutionException;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicBoolean;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 离职级联、重复清理、失败回滚，以及离职/职位更新与组织新增/任命的真实并发。
 *
 * <p>使用文件 SQLite 与两个真实连接：所有服务都在真实事务内执行，用户锁与部门锁
 * 来自数据库写锁。测试不连接开发库、业务库或任何外部数据库；MySQL 的
 * REPEATABLE_READ/READ_COMMITTED 行锁与死锁检测无法在本机执行，见最终报告限制。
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
@Transactional(propagation = Propagation.NOT_SUPPORTED)
@Sql(statements = {
        "DROP TABLE IF EXISTS user_team",
        "DROP TABLE IF EXISTS user_department",
        "DROP TABLE IF EXISTS team",
        "DROP TABLE IF EXISTS department",
        "DROP TABLE IF EXISTS app_user",
        "CREATE TABLE app_user ("
                + "user_id INTEGER PRIMARY KEY AUTOINCREMENT, "
                + "username VARCHAR(64) NOT NULL, "
                + "password_hash VARCHAR(100) NOT NULL, "
                + "real_name VARCHAR(64) NOT NULL, "
                + "id_card VARCHAR(18), email VARCHAR(128), birthday DATE, "
                + "position_name VARCHAR(16) NOT NULL, "
                + "phone VARCHAR(32), mbti VARCHAR(4), avatar_path VARCHAR(255), "
                + "status VARCHAR(16) NOT NULL DEFAULT 'ENABLED', "
                + "created_at TIMESTAMP, updated_at TIMESTAMP, "
                + "UNIQUE (username))",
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
        "CREATE TABLE user_department ("
                + "id INTEGER PRIMARY KEY AUTOINCREMENT, user_id BIGINT NOT NULL, "
                + "dept_id INTEGER NOT NULL, status VARCHAR(16) NOT NULL DEFAULT 'ENABLED', "
                + "created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP, "
                + "updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP, "
                + "UNIQUE (user_id, dept_id))",
        "CREATE TABLE user_team ("
                + "id INTEGER PRIMARY KEY AUTOINCREMENT, user_id BIGINT NOT NULL, "
                + "team_id INTEGER NOT NULL, disabled BOOLEAN NOT NULL DEFAULT 0, "
                + "UNIQUE (user_id, team_id))"
})
class UserDepartureCascadeSqliteTest {

    private static final long ADMIN_ID = 100L;
    private static final long LEAVER_ID = 200L;
    private static final long OTHER_TEAM_LEAD_ID = 300L;
    private static final long OTHER_DEPT_HEAD_ID = 400L;
    private static final long TARGET_ID = 500L;

    private static final Path DATABASE_FILE = temporaryDatabase();

    @DynamicPropertySource
    static void sqliteDatabase(DynamicPropertyRegistry registry) {
        registry.add("spring.datasource.url", () -> "jdbc:sqlite:"
                + DATABASE_FILE.toString().replace('\\', '/') + "?busy_timeout=10000");
        registry.add("spring.datasource.driver-class-name", () -> "org.sqlite.JDBC");
    }

    @Autowired
    private UserRepository users;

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

    @Autowired
    private PlatformTransactionManager transactionManager;

    private int seededDeptId;
    private int deptOneId;
    private int deptTwoId;
    private int deptThreeId;
    private int teamPlatformId;
    private int teamDataId;
    private int teamOpsId;
    private int teamChannelId;
    private int teamHistoricalId;

    private static Path temporaryDatabase() {
        try {
            Path path = Files.createTempFile("pandora-departure-", ".db");
            path.toFile().deleteOnExit();
            return path;
        } catch (IOException ex) {
            throw new IllegalStateException("无法创建隔离 SQLite 测试库", ex);
        }
    }

    private TransactionTemplate tx() {
        return new TransactionTemplate(transactionManager);
    }

    // ── 离职完整清理与重复清理 ───────────────────────────────────

    @Test
    @DisplayName("离职一次清理：部门/团队关系、全部负责人引用清空，用户与组织记录保留")
    void disableCascadesAllReferencesAndKeepsEntities() {
        seedLeaverGraph();
        long userCount = countUsers();

        disable(LEAVER_ID);

        assertEquals(userCount, countUsers(), "用户记录不得被物理删除");
        assertUserStatus(LEAVER_ID, AccountStatus.DISABLED);
        assertUserStatus(ADMIN_ID, AccountStatus.ENABLED);

        assertDepartmentExistsAndLeader(deptOneId, null);
        assertDepartmentExistsAndLeader(deptTwoId, null);
        assertDepartmentExistsAndLeader(deptThreeId, OTHER_DEPT_HEAD_ID);

        assertTeamExistsAndLeader(teamPlatformId, null);
        assertTeamExistsAndLeader(teamDataId, null);
        assertTeamExistsAndLeader(teamOpsId, OTHER_TEAM_LEAD_ID);
        assertTeamExistsAndLeader(teamChannelId, null);

        assertRelationStatus(LEAVER_ID, deptOneId, RecordStatus.DISABLED);
        assertRelationStatus(LEAVER_ID, deptTwoId, RecordStatus.DISABLED);
        assertRelationStatus(OTHER_TEAM_LEAD_ID, deptOneId, RecordStatus.ENABLED);

        assertTrue(activeTeamIdsOf(LEAVER_ID).isEmpty(), "离职后不得留下有效团队关系");
        assertEquals(List.of(teamPlatformId, teamDataId, teamHistoricalId),
                historicalTeamIdsOf(LEAVER_ID),
                "自动级联置 disabled 并保留关系行，历史 disabled 行不被改写");
        assertEquals(List.of(teamOpsId), activeTeamIdsOf(OTHER_TEAM_LEAD_ID),
                "他人的有效团队关系不受影响");
    }

    @Test
    @DisplayName("重复离职：再次清理离职后遗留的有效关系与负责人引用，且不复活历史行")
    void repeatedDisableCleansLeftoverReferences() {
        seedLeaverGraph();
        disable(LEAVER_ID);

        // 模拟第一次离职后遗留或绕开服务直接写入的引用。
        tx().executeWithoutResult(status -> {
            UserDepartment leftover = userDepartments
                    .findByUserIdAndDeptId(LEAVER_ID, deptOneId).orElseThrow();
            leftover.setStatus(RecordStatus.ENABLED);
            userDepartments.save(leftover);
            UserTeam membership = userTeams
                    .findByUserIdAndTeamId(LEAVER_ID, teamPlatformId).orElseThrow();
            membership.enable();
            userTeams.save(membership);
            Department department = departments
                    .findByDeptIdAndStatus(deptOneId, RecordStatus.ENABLED).orElseThrow();
            department.setLeaderId(LEAVER_ID);
            departments.save(department);
            Team team = teams
                    .findByTeamIdAndStatus(teamPlatformId, RecordStatus.ENABLED).orElseThrow();
            team.setLeaderId(LEAVER_ID);
            teams.save(team);
        });

        disable(LEAVER_ID);

        assertRelationStatus(LEAVER_ID, deptOneId, RecordStatus.DISABLED);
        assertTrue(activeTeamIdsOf(LEAVER_ID).isEmpty());
        assertDepartmentExistsAndLeader(deptOneId, null);
        assertTeamExistsAndLeader(teamPlatformId, null);
        assertEquals(List.of(teamPlatformId, teamDataId, teamHistoricalId),
                historicalTeamIdsOf(LEAVER_ID));
    }

    @Test
    @DisplayName("事务内注入失败：用户状态、部门/团队关系与负责人引用全部回滚")
    void failureAfterCascadeRollsBackEverything() {
        seedLeaverGraph();
        Harness harness = new Harness(
                id -> {
                    throw new IllegalStateException("注入会话撤销失败");
                },
                new UserLifecycleLockAdapter(users, entityManager));

        assertThrows(IllegalStateException.class, () -> tx().executeWithoutResult(status -> {
            harness.userService.disable(harness.actor, LEAVER_ID);
        }));

        assertUserStatus(LEAVER_ID, AccountStatus.ENABLED);
        assertRelationStatus(LEAVER_ID, deptOneId, RecordStatus.ENABLED);
        assertRelationStatus(LEAVER_ID, deptTwoId, RecordStatus.ENABLED);
        assertEquals(List.of(teamPlatformId, teamDataId, teamHistoricalId),
                allTeamIdsOf(LEAVER_ID));
        assertDepartmentExistsAndLeader(deptOneId, LEAVER_ID);
        assertDepartmentExistsAndLeader(deptTwoId, LEAVER_ID);
        assertTeamExistsAndLeader(teamPlatformId, LEAVER_ID);
        assertTeamExistsAndLeader(teamDataId, LEAVER_ID);
        assertTeamExistsAndLeader(teamChannelId, LEAVER_ID);
    }

    // ── 离职 vs 新增部门/团队成员 ────────────────────────────────

    @Test
    @DisplayName("离职持用户锁时新增部门成员等待，提交后按已离职用户拒绝")
    void departureHoldingLockBlocksDepartmentMemberAdd() throws Exception {
        seedAdminAndDepartment();
        seedUser(TARGET_ID, "target", Position.STAFF);
        BlockingLock lock = new BlockingLock(
                new UserLifecycleLockAdapter(users, entityManager), TARGET_ID);
        Harness harness = new Harness(id -> {
        }, lock);
        CountDownLatch addStarted = new CountDownLatch(1);
        ExecutorService pool = Executors.newFixedThreadPool(2);

        try {
            Future<?> departure = pool.submit(() -> tx().executeWithoutResult(status ->
                    harness.userService.disable(harness.actor, TARGET_ID)));
            assertTrue(lock.awaitLocked(10));

            Future<?> add = pool.submit(() -> {
                addStarted.countDown();
                tx().executeWithoutResult(status -> harness.userDepartments.add(
                        new CreateUserDepartmentRequest(TARGET_ID, seededDeptId)));
            });
            assertTrue(addStarted.await(10, TimeUnit.SECONDS));
            Thread.sleep(300);
            assertFalse(add.isDone(), "新增部门成员必须等待同一用户锁");

            lock.release();
            departure.get(20, TimeUnit.SECONDS);
            ExecutionException failure = assertThrows(ExecutionException.class,
                    () -> add.get(20, TimeUnit.SECONDS));
            assertTrue(failure.getCause() instanceof BusinessException);
            assertEquals("NOT_FOUND", ((BusinessException) failure.getCause()).code());
        } finally {
            lock.release();
            pool.shutdownNow();
        }

        assertUserStatus(TARGET_ID, AccountStatus.DISABLED);
        assertFalse(relationExists(TARGET_ID, seededDeptId), "已离职用户不得新增部门关系");
    }

    @Test
    @DisplayName("离职持用户锁时新增团队成员等待，提交后按已离职用户拒绝")
    void departureHoldingLockBlocksTeamMemberAdd() throws Exception {
        seedAdminAndDepartment();
        seedUser(TARGET_ID, "target", Position.STAFF);
        int teamId = tx().execute(status -> teams.save(new Team("平台组", seededDeptId, null)).getTeamId());
        tx().executeWithoutResult(status ->
                userDepartments.save(new UserDepartment(TARGET_ID, seededDeptId)));
        BlockingLock lock = new BlockingLock(
                new UserLifecycleLockAdapter(users, entityManager), TARGET_ID);
        Harness harness = new Harness(id -> {
        }, lock);
        CountDownLatch addStarted = new CountDownLatch(1);
        ExecutorService pool = Executors.newFixedThreadPool(2);

        try {
            Future<?> departure = pool.submit(() -> tx().executeWithoutResult(status ->
                    harness.userService.disable(harness.actor, TARGET_ID)));
            assertTrue(lock.awaitLocked(10));

            Future<?> add = pool.submit(() -> {
                addStarted.countDown();
                tx().executeWithoutResult(status ->
                        harness.userTeams.addMember(ADMIN_ID, teamId, TARGET_ID));
            });
            assertTrue(addStarted.await(10, TimeUnit.SECONDS));
            Thread.sleep(300);
            assertFalse(add.isDone(), "新增团队成员必须等待同一用户锁");

            lock.release();
            departure.get(20, TimeUnit.SECONDS);
            ExecutionException failure = assertThrows(ExecutionException.class,
                    () -> add.get(20, TimeUnit.SECONDS));
            assertTrue(failure.getCause() instanceof ApiException);
            assertEquals(ErrorCode.NOT_FOUND, ((ApiException) failure.getCause()).getCode());
        } finally {
            lock.release();
            pool.shutdownNow();
        }

        assertUserStatus(TARGET_ID, AccountStatus.DISABLED);
        assertTrue(activeTeamIdsOf(TARGET_ID).isEmpty(), "已离职用户不得新增团队关系");
    }

    @Test
    @DisplayName("组织先提交时离职随后清理：部门成员与团队成员均被移除")
    void organizationWritesCommittedBeforeDepartureAreCleaned() throws Exception {
        seedAdminAndDepartment();
        seedUser(TARGET_ID, "target", Position.STAFF);
        int teamId = tx().execute(status -> teams.save(new Team("平台组", seededDeptId, null)).getTeamId());
        BlockingLock lock = new BlockingLock(
                new UserLifecycleLockAdapter(users, entityManager), TARGET_ID);
        Harness harness = new Harness(id -> {
        }, lock);
        CountDownLatch addStarted = new CountDownLatch(1);
        ExecutorService pool = Executors.newFixedThreadPool(2);

        try {
            Future<?> add = pool.submit(() -> {
                addStarted.countDown();
                tx().executeWithoutResult(status -> {
                    harness.userDepartments.add(
                            new CreateUserDepartmentRequest(TARGET_ID, seededDeptId));
                    harness.userTeams.addMember(ADMIN_ID, teamId, TARGET_ID);
                });
            });
            assertTrue(lock.awaitLocked(10));

            Future<?> departure = pool.submit(() -> tx().executeWithoutResult(status ->
                    harness.userService.disable(harness.actor, TARGET_ID)));
            Thread.sleep(300);
            assertFalse(departure.isDone(), "离职必须等待进行中的组织新增提交");

            lock.release();
            add.get(20, TimeUnit.SECONDS);
            departure.get(20, TimeUnit.SECONDS);
        } finally {
            lock.release();
            pool.shutdownNow();
        }

        assertUserStatus(TARGET_ID, AccountStatus.DISABLED);
        assertRelationStatus(TARGET_ID, seededDeptId, RecordStatus.DISABLED);
        assertTrue(activeTeamIdsOf(TARGET_ID).isEmpty());
    }

    // ── 离职 vs 任命 ────────────────────────────────────────────

    @Test
    @DisplayName("离职持用户锁时部门任命等待，提交后按已离职负责人拒绝")
    void departureHoldingLockBlocksDepartmentAppointment() throws Exception {
        seedAdminAndDepartment();
        seedUser(TARGET_ID, "target", Position.DEPT_HEAD);
        BlockingLock lock = new BlockingLock(
                new UserLifecycleLockAdapter(users, entityManager), TARGET_ID);
        Harness harness = new Harness(id -> {
        }, lock);
        CountDownLatch appointmentStarted = new CountDownLatch(1);
        ExecutorService pool = Executors.newFixedThreadPool(2);

        try {
            Future<?> departure = pool.submit(() -> tx().executeWithoutResult(status ->
                    harness.userService.disable(harness.actor, TARGET_ID)));
            assertTrue(lock.awaitLocked(10));

            Future<?> appointment = pool.submit(() -> {
                appointmentStarted.countDown();
                tx().executeWithoutResult(status -> harness.departments.updateDepartment(
                        seededDeptId, new UpdateDepartmentRequest("研发一部", TARGET_ID)));
            });
            assertTrue(appointmentStarted.await(10, TimeUnit.SECONDS));
            Thread.sleep(300);
            assertFalse(appointment.isDone(), "任命必须等待同一用户锁");

            lock.release();
            departure.get(20, TimeUnit.SECONDS);
            ExecutionException failure = assertThrows(ExecutionException.class,
                    () -> appointment.get(20, TimeUnit.SECONDS));
            assertTrue(failure.getCause() instanceof BusinessException);
            assertEquals("NOT_FOUND", ((BusinessException) failure.getCause()).code());
        } finally {
            lock.release();
            pool.shutdownNow();
        }

        assertDepartmentExistsAndLeader(seededDeptId, ADMIN_ID);
        assertEquals("研发部", departmentName(seededDeptId));
    }

    @Test
    @DisplayName("离职持用户锁时团队任命等待，提交后按已离职负责人拒绝")
    void departureHoldingLockBlocksTeamAppointment() throws Exception {
        seedAdminAndDepartment();
        seedUser(TARGET_ID, "target", Position.TEAM_LEAD);
        int teamId = tx().execute(status -> teams.save(new Team("平台组", seededDeptId, null)).getTeamId());
        BlockingLock lock = new BlockingLock(
                new UserLifecycleLockAdapter(users, entityManager), TARGET_ID);
        Harness harness = new Harness(id -> {
        }, lock);
        CountDownLatch appointmentStarted = new CountDownLatch(1);
        ExecutorService pool = Executors.newFixedThreadPool(2);

        try {
            Future<?> departure = pool.submit(() -> tx().executeWithoutResult(status ->
                    harness.userService.disable(harness.actor, TARGET_ID)));
            assertTrue(lock.awaitLocked(10));

            Future<?> appointment = pool.submit(() -> {
                appointmentStarted.countDown();
                tx().executeWithoutResult(status -> harness.teams.updateTeam(
                        teamId, new UpdateTeamRequest("平台一组", TARGET_ID, null)));
            });
            assertTrue(appointmentStarted.await(10, TimeUnit.SECONDS));
            Thread.sleep(300);
            assertFalse(appointment.isDone(), "任命必须等待同一用户锁");

            lock.release();
            departure.get(20, TimeUnit.SECONDS);
            ExecutionException failure = assertThrows(ExecutionException.class,
                    () -> appointment.get(20, TimeUnit.SECONDS));
            assertTrue(failure.getCause() instanceof BusinessException);
            assertEquals("NOT_FOUND", ((BusinessException) failure.getCause()).code());
        } finally {
            lock.release();
            pool.shutdownNow();
        }

        assertTeamExistsAndLeader(teamId, null);
        assertEquals("平台组", teamName(teamId));
    }

    // ── 职位变更 vs 任命 ────────────────────────────────────────

    @Test
    @DisplayName("职位变更持用户锁时任命等待，提交后按锁后新职位拒绝任命")
    void positionChangeHoldingLockForcesAppointmentToSeeLatestRole() throws Exception {
        seedAdminAndDepartment();
        seedUser(TARGET_ID, "target", Position.DEPT_HEAD);
        BlockingLock lock = new BlockingLock(
                new UserLifecycleLockAdapter(users, entityManager), TARGET_ID);
        Harness harness = new Harness(id -> {
        }, lock);
        CountDownLatch appointmentStarted = new CountDownLatch(1);
        ExecutorService pool = Executors.newFixedThreadPool(2);

        try {
            Future<?> positionChange = pool.submit(() -> tx().executeWithoutResult(status ->
                    harness.userService.update(harness.actor, TARGET_ID,
                            new UserDtos.UpdateRequest(null, null, null, "团队长", null, null))));
            assertTrue(lock.awaitLocked(10));

            Future<?> appointment = pool.submit(() -> {
                appointmentStarted.countDown();
                tx().executeWithoutResult(status -> harness.departments.updateDepartment(
                        seededDeptId, new UpdateDepartmentRequest("研发一部", TARGET_ID)));
            });
            assertTrue(appointmentStarted.await(10, TimeUnit.SECONDS));
            Thread.sleep(300);
            assertFalse(appointment.isDone(), "任命必须等待同一用户锁");

            lock.release();
            positionChange.get(20, TimeUnit.SECONDS);
            ExecutionException failure = assertThrows(ExecutionException.class,
                    () -> appointment.get(20, TimeUnit.SECONDS));
            assertTrue(failure.getCause() instanceof BusinessException);
            BusinessException rejected = (BusinessException) failure.getCause();
            assertEquals("VALIDATION_FAILED", rejected.code());
            assertTrue(rejected.fields().containsKey("leaderId"));
        } finally {
            lock.release();
            pool.shutdownNow();
        }

        assertEquals(Position.TEAM_LEAD, positionOf(TARGET_ID));
        assertDepartmentExistsAndLeader(seededDeptId, ADMIN_ID);
        assertEquals("研发部", departmentName(seededDeptId));
    }

    // ── 夹具与断言 ─────────────────────────────────────────────

    private void seedLeaverGraph() {
        tx().executeWithoutResult(status -> {
            seedUser(ADMIN_ID, "root", Position.ADMIN);
            seedUser(LEAVER_ID, "leaver", Position.TEAM_LEAD);
            seedUser(OTHER_TEAM_LEAD_ID, "other-lead", Position.TEAM_LEAD);
            seedUser(OTHER_DEPT_HEAD_ID, "other-head", Position.DEPT_HEAD);

            Department one = departments.save(new Department("研发部", LEAVER_ID));
            Department two = departments.save(new Department("市场部", LEAVER_ID));
            Department three = departments.save(new Department("财务部", OTHER_DEPT_HEAD_ID));
            deptOneId = one.getDeptId();
            deptTwoId = two.getDeptId();
            deptThreeId = three.getDeptId();

            teamPlatformId = teams.save(new Team("平台组", one.getDeptId(), LEAVER_ID)).getTeamId();
            teamDataId = teams.save(new Team("数据组", one.getDeptId(), LEAVER_ID)).getTeamId();
            teamOpsId = teams.save(new Team("运维组", one.getDeptId(), OTHER_TEAM_LEAD_ID)).getTeamId();
            teamChannelId = teams.save(new Team("渠道组", two.getDeptId(), LEAVER_ID)).getTeamId();
            teamHistoricalId = teams.save(new Team("旧平台组", one.getDeptId(), null)).getTeamId();

            userDepartments.save(new UserDepartment(LEAVER_ID, one.getDeptId()));
            userDepartments.save(new UserDepartment(LEAVER_ID, two.getDeptId()));
            userDepartments.save(new UserDepartment(OTHER_TEAM_LEAD_ID, one.getDeptId()));

            userTeams.save(UserTeam.create(LEAVER_ID, teamPlatformId));
            userTeams.save(UserTeam.create(LEAVER_ID, teamDataId));
            userTeams.save(UserTeam.create(OTHER_TEAM_LEAD_ID, teamOpsId));
            UserTeam historicalMembership = UserTeam.create(LEAVER_ID, teamHistoricalId);
            historicalMembership.disable();
            userTeams.save(historicalMembership);
        });
    }

    private void seedAdminAndDepartment() {
        tx().executeWithoutResult(status -> {
            seedUser(ADMIN_ID, "root", Position.ADMIN);
            seededDeptId = departments.save(new Department("研发部", ADMIN_ID)).getDeptId();
        });
    }

    private void seedUser(long id, String username, Position position) {
        // 显式主键走原生插入：实体使用 IDENTITY，若先给新实体赋 id 再 save，
        // Hibernate 会把它当作 detached 实体并走 merge。测试只读这些用户，不登录。
        tx().executeWithoutResult(status -> entityManager.createNativeQuery("insert into app_user "
                        + "(user_id, username, password_hash, real_name, position_name, status) "
                        + "values (:id, :username, :hash, :realName, :position, 'ENABLED')")
                .setParameter("id", id)
                .setParameter("username", username)
                .setParameter("hash", "not-a-real-hash")
                .setParameter("realName", username + "姓名")
                .setParameter("position", position.label())
                .executeUpdate());
    }

    private void disable(long userId) {
        Harness harness = new Harness(id -> {
        }, new UserLifecycleLockAdapter(users, entityManager));
        tx().executeWithoutResult(status -> harness.userService.disable(harness.actor, userId));
    }

    private long countUsers() {
        return tx().execute(status -> users.count());
    }

    private void assertUserStatus(long userId, AccountStatus expected) {
        AccountStatus actual = tx().execute(status ->
                users.findById(userId).orElseThrow().getStatus());
        assertEquals(expected, actual);
    }

    private Position positionOf(long userId) {
        return tx().execute(status -> users.findById(userId).orElseThrow().getPosition());
    }

    private void assertDepartmentExistsAndLeader(int deptId, Long expectedLeader) {
        Department department = tx().execute(status ->
                departments.findByDeptIdAndStatus(deptId, RecordStatus.ENABLED).orElseThrow());
        assertEquals(expectedLeader, department.getLeaderId());
    }

    private String departmentName(int deptId) {
        return tx().execute(status -> departments
                .findByDeptIdAndStatus(deptId, RecordStatus.ENABLED).orElseThrow().getDeptName());
    }

    private void assertTeamExistsAndLeader(int teamId, Long expectedLeader) {
        Team team = tx().execute(status ->
                teams.findByTeamIdAndStatus(teamId, RecordStatus.ENABLED).orElseThrow());
        assertEquals(expectedLeader, team.getLeaderId());
    }

    private String teamName(int teamId) {
        return tx().execute(status -> teams
                .findByTeamIdAndStatus(teamId, RecordStatus.ENABLED).orElseThrow().getTeamName());
    }

    private void assertRelationStatus(long userId, int deptId, RecordStatus expected) {
        RecordStatus actual = tx().execute(status -> userDepartments
                .findByUserIdAndDeptId(userId, deptId)
                .map(UserDepartment::getStatus)
                .orElse(null));
        assertEquals(expected, actual);
    }

    private boolean relationExists(long userId, int deptId) {
        return tx().execute(status -> userDepartments
                .findByUserIdAndDeptId(userId, deptId).isPresent());
    }

    private List<Integer> activeTeamIdsOf(long userId) {
        return tx().execute(status -> userTeams.findActiveTeamIdsByUserId(userId));
    }

    private List<Integer> historicalTeamIdsOf(long userId) {
        return tx().execute(status -> entityManager
                .createQuery("select ut.teamId from UserTeam ut "
                        + "where ut.userId = :userId and ut.disabled = true order by ut.id", Integer.class)
                .setParameter("userId", userId)
                .getResultList());
    }

    private List<Integer> allTeamIdsOf(long userId) {
        return tx().execute(status -> entityManager
                .createQuery("select ut.teamId from UserTeam ut "
                        + "where ut.userId = :userId order by ut.id", Integer.class)
                .setParameter("userId", userId)
                .getResultList());
    }

    // ── 测试装配 ────────────────────────────────────────────────

    private final class Harness {
        private final UserFact actor;
        private final PermissionService permissions;
        private final CurrentOperatorProvider operator;
        private final UserService userService;
        private final DepartmentService departments;
        private final UserDepartmentService userDepartments;
        private final TeamService teams;
        private final UserTeamService userTeams;

        private Harness(SessionRevocation revocation, UserLifecycleLockPort lock) {
            UserFactsPort factsPort = new UserFactsAdapter(users);
            this.actor = factsPort.find(ADMIN_ID).orElseThrow();
            this.permissions = new PermissionService(
                    new AdminMatrix(), authorization -> ADMIN_ID, factsPort);
            this.operator = () -> actor;

            UserFacts organizationUsers = new com.pandora.server.adapters.OrganizationUserFacts(
                    factsPort, new UserNamesAdapter(users));
            RelationLifecycleService relationLifecycle =
                    org.mockito.Mockito.mock(RelationLifecycleService.class);
            this.departments = new DepartmentService(
                    UserDepartureCascadeSqliteTest.this.departments,
                    UserDepartureCascadeSqliteTest.this.teams,
                    organizationUsers, permissions, operator, lock, entityManager,
                    relationLifecycle,
                    org.mockito.Mockito.mock(com.pandora.server.services.TaskTopOrderCleaner.class));
            TeamMemberFacts teamMemberFacts = new SqliteTeamMemberFacts();
            this.userDepartments = new UserDepartmentService(
                    UserDepartureCascadeSqliteTest.this.userDepartments,
                    this.departments, teamMemberFacts, organizationUsers, permissions, operator, lock);
            this.teams = new TeamService(
                    UserDepartureCascadeSqliteTest.this.teams,
                    this.departments, this.userDepartments, organizationUsers,
                    permissions, operator, lock, relationLifecycle);
            OrganizationFacts organizationFacts = new SqliteOrganizationFacts(factsPort);
            // 基准授权不读数据库：避免 SQLite 在取得用户写锁前先建立读事务，
            // 造成「读事务升级写锁」失败；角色仍是真实管理员，矩阵仍为 mng。
            TaskActorFacts actorFacts = new FixedActorFacts();
            UserTeamPermission teamPermission = new UserTeamPermission(
                    actorFacts,
                    (role, operation, resource) -> PermissionCriterion.mng,
                    organizationFacts);
            this.userTeams = new UserTeamService(
                    UserDepartureCascadeSqliteTest.this.userTeams, organizationFacts,
                    teamPermission, this.departments, this.userDepartments, permissions, lock);
            this.userService = new UserService(
                    users, permissions, revocation,
                    new OrganizationAffiliationFacts(
                            UserDepartureCascadeSqliteTest.this.userDepartments,
                            UserDepartureCascadeSqliteTest.this.userTeams,
                            UserDepartureCascadeSqliteTest.this.departments,
                            UserDepartureCascadeSqliteTest.this.teams),
                    lock,
                    new UserDepartureRelationsAdapter(
                            UserDepartureCascadeSqliteTest.this.departments,
                            UserDepartureCascadeSqliteTest.this.teams,
                            UserDepartureCascadeSqliteTest.this.userDepartments,
                            UserDepartureCascadeSqliteTest.this.userTeams,
                            relationLifecycle,
                            org.mockito.Mockito.mock(
                                    com.pandora.server.ports.OrganizationFactCorrection.class)),
                    TestBusinessDate.configured());
        }
    }

    private final class SqliteOrganizationFacts implements OrganizationFacts {
        private final UserFactsPort users;

        private SqliteOrganizationFacts(UserFactsPort users) {
            this.users = users;
        }

        @Override
        public boolean userExists(long userId) {
            return users.find(userId).isPresent();
        }

        @Override
        public Optional<UserFact> findUserFact(long userId) {
            return users.find(userId);
        }

        @Override
        public boolean teamExists(int teamId) {
            return tx().execute(status ->
                    teams.findByTeamIdAndStatus(teamId, RecordStatus.ENABLED).isPresent());
        }

        @Override
        public Integer departmentOfTeam(int teamId) {
            return tx().execute(status -> teams.findByTeamIdAndStatus(teamId, RecordStatus.ENABLED)
                    .map(Team::getDeptId).orElse(null));
        }

        @Override
        public boolean userInDepartment(long userId, int departmentId) {
            return tx().execute(status -> userDepartments
                    .existsByUserIdAndDeptIdAndStatus(userId, departmentId, RecordStatus.ENABLED));
        }

        @Override
        public boolean leadsDepartment(int departmentId, long userId) {
            return tx().execute(status -> departments
                    .findByDeptIdAndStatus(departmentId, RecordStatus.ENABLED)
                    .map(Department::getLeaderId)
                    .filter(leader -> leader != null && leader == userId)
                    .isPresent());
        }

        @Override
        public boolean ownsTeam(int teamId, long userId) {
            return tx().execute(status -> teams
                    .findByTeamIdAndStatus(teamId, RecordStatus.ENABLED)
                    .map(Team::getLeaderId)
                    .filter(leader -> leader != null && leader == userId)
                    .isPresent());
        }
    }

    private final class SqliteTeamMemberFacts implements TeamMemberFacts {
        @Override
        public boolean userInvolvedInDepartmentTeams(Long userId, Integer deptId) {
            if (userId == null || deptId == null) {
                return false;
            }
            return tx().execute(status -> teams
                    .existsByLeaderIdAndDeptIdAndStatus(userId, deptId, RecordStatus.ENABLED)
                    || userTeams.existsByUserIdAndTeamIdInAndDisabledFalse(
                    userId, teams.findByDeptIdAndStatus(deptId, RecordStatus.ENABLED)
                            .stream().map(Team::getTeamId).toList()));
        }

        @Override
        public boolean lockInvolvementInDepartmentTeams(Long userId, Integer deptId) {
            if (userId == null || deptId == null) {
                return false;
            }
            return tx().execute(status -> teams
                    .lockByLeaderIdAndDeptIdAndStatus(userId, deptId, RecordStatus.ENABLED) > 0
                    || userTeams.lockActiveByUserIdAndDepartmentId(userId, deptId) > 0);
        }

        @Override
        public boolean userLeadsTeamOfDepartment(Long userId, Integer deptId) {
            if (userId == null || deptId == null) {
                return false;
            }
            return tx().execute(status -> teams
                    .existsByLeaderIdAndDeptIdAndStatus(userId, deptId, RecordStatus.ENABLED));
        }
    }

    /** 组织维护基准事实：本测试的操作者固定是管理员，不读用户表。 */
    private static final class FixedActorFacts implements TaskActorFacts {
        @Override
        public Role roleOf(long userId) {
            return Role.ADMIN;
        }

        @Override
        public int levelOf(long userId) {
            return LEVEL_ADMIN;
        }

        @Override
        public boolean isStrictlyHigher(long actorUserId, long otherUserId) {
            return false;
        }

        @Override
        public List<Long> userIdsStrictlyBelow(long userId) {
            return List.of();
        }
    }

    /** 与权威矩阵同形的测试配置：管理员/创始人对组织资源完全放行。 */
    private static final class AdminMatrix implements RolePermissionRepository {
        @Override
        public Optional<RolePermission> findActive(Role role, String operation, String resource) {
            if (role == Role.ADMIN || role == Role.FOUNDER) {
                return Optional.of(OrganizationFixtures.config(role, "mng:edit:dept"));
            }
            return Optional.empty();
        }

        @Override
        public int insertIfAbsent(String role, String entity, String operation, String resource) {
            throw new UnsupportedOperationException("测试替身不写矩阵");
        }
    }

    /** 真实用户锁包装：第一次锁目标用户后暂停，制造确定的持锁窗口。 */
    private static final class BlockingLock implements UserLifecycleLockPort {
        private final UserLifecycleLockPort delegate;
        private final long targetUserId;
        private final CountDownLatch locked = new CountDownLatch(1);
        private final CountDownLatch release = new CountDownLatch(1);
        private final AtomicBoolean first = new AtomicBoolean();

        private BlockingLock(UserLifecycleLockPort delegate, long targetUserId) {
            this.delegate = delegate;
            this.targetUserId = targetUserId;
        }

        @Override
        public void lock(long id) {
            delegate.lock(id);
            if (id == targetUserId && first.compareAndSet(false, true)) {
                locked.countDown();
                await(release);
            }
        }

        private boolean awaitLocked(long seconds) throws InterruptedException {
            return locked.await(seconds, TimeUnit.SECONDS);
        }

        private void release() {
            release.countDown();
        }

        private static void await(CountDownLatch latch) {
            try {
                if (!latch.await(10, TimeUnit.SECONDS)) {
                    throw new IllegalStateException("等待并发交错超时");
                }
            } catch (InterruptedException ex) {
                Thread.currentThread().interrupt();
                throw new IllegalStateException("等待并发交错被中断", ex);
            }
        }
    }
}
