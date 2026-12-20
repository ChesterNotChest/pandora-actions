package com.pandora.server.tests.TaskTest;
import com.pandora.server.tests.TaskHistoryTest.TaskHistoryMysqlTest;
import com.pandora.server.tests.shared.ModuleTestConfiguration;
import com.pandora.server.tests.shared.TestDatabaseFixtures;

import com.pandora.server.services.NotificationModule.OrganizationResourceRepairPort;
import com.pandora.server.repositories.UserRepository.UserRepository;

import java.sql.DriverManager;
import java.time.OffsetDateTime;
import com.pandora.server.services.UserModule.SessionRevocation;
import com.pandora.server.repositories.DepartmentRepository.DepartmentRepository;
import com.pandora.server.repositories.TaskRepository.TaskRepository;
import com.pandora.server.repositories.TaskUserRepository.TaskUserRepository;
import com.pandora.server.requests.PersonalTopTasksRequest;
import com.pandora.server.requests.TaskEditRequest;
import com.pandora.server.requests.TaskReviewRequest.ReviewDecision;
import com.pandora.server.schema.AuditAction;
import com.pandora.server.schema.PermissionCriterion;
import com.pandora.server.schema.PermissionOperation;
import com.pandora.server.schema.PermissionResource;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.Task;
import com.pandora.server.services.AdminAuditLogModule.AdminAuditRecorder;
import com.pandora.server.services.DepartmentService;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import com.pandora.server.services.PermissionService;
import com.pandora.server.services.TaskModule.TaskResponsibleSuccession;
import com.pandora.server.services.TaskService;
import com.pandora.server.services.TaskTopOrderService;
import com.pandora.server.services.TaskUserService;
import com.pandora.server.services.UserModule.UserFacts;
import com.pandora.server.services.TaskHistoryModule.TaskVersionRecorder;
import com.pandora.server.services.TaskModule.TaskWriteDepartmentLock;
import com.pandora.server.tests.TaskTest.FocusedTaskMysqlApplication;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.context.annotation.AnnotationConfigApplicationContext;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.context.annotation.Primary;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;

import javax.sql.DataSource;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.Statement;
import java.time.ZoneOffset;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicInteger;
import java.util.concurrent.atomic.AtomicReference;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.anyLong;
import static org.mockito.Mockito.doAnswer;
import static org.mockito.Mockito.spy;
import static org.mockito.Mockito.when;
import com.pandora.server.services.shared.ApiException;
import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.services.RolePermissionModule.OrganizationCommandPermission;
import com.pandora.server.services.OrganizationPersonnelService;
import com.pandora.server.repositories.UserDepartmentRepository.OrganizationWriteGuardRepository;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.repositories.TeamRepository.TeamRepository;
import com.pandora.server.services.UserDepartmentModule.OrganizationPersonnelOperations;

/**
 * 真实 MySQL：生产 TaskService.edit 入口自行取得部门锁；helper 只 spy 真实锁并在取得后暂停。
 *
 * <p>计划 locator 的辅助断言类；由 OrganizationConcurrencyMysqlTest 的同名 planned
 * method 直接调用。不是空壳：生产入口锁与真实事务/数据库均在此执行。
 */
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
public class TaskArchiveWriteSerializationMysqlTest {

    private static final AtomicInteger SEQ = new AtomicInteger();
    private static final AtomicInteger DEPT_SEQ = new AtomicInteger();
    private static final AtomicReference<SpyControl> CONTROL = new AtomicReference<>();

    @Test
    void departmentArchiveSerializesTaskWrites() throws Exception {
        run();
    }

    @Test
    void departmentArchiveClearsDisplayOrdersAndFreesSlots() throws Exception {
        runArchiveOrderCleanupScenario(false);
    }

    @Test
    void departmentArchiveOrderCleanupRollsBackAndIsIdempotent() throws Exception {
        runArchiveOrderCleanupScenario(true);
    }

    /** 供既有 planned method 调用；使用独立 focused 图，不启动生产 root。 */
    static void run() throws Exception {
        String url = databaseUrl();
        String user = System.getenv().getOrDefault("DB_USER", "root");
        String password = System.getenv().getOrDefault("DB_PASSWORD", "");
        List<String> keys = List.of("spring.datasource.url", "spring.datasource.username",
                "spring.datasource.password", "spring.datasource.driver-class-name",
                "spring.jpa.hibernate.ddl-auto", "spring.jpa.database-platform",
                "spring.flyway.enabled", "spring.main.web-application-type");
        Map<String, String> previous = new HashMap<>();
        for (String key : keys) previous.put(key, System.getProperty(key));
        System.setProperty("spring.datasource.url", url);
        System.setProperty("spring.datasource.username", user);
        System.setProperty("spring.datasource.password", password);
        System.setProperty("spring.datasource.driver-class-name", "com.mysql.cj.jdbc.Driver");
        System.setProperty("spring.jpa.hibernate.ddl-auto", "none");
        System.setProperty("spring.jpa.database-platform", "org.hibernate.dialect.MySQLDialect");
        System.setProperty("spring.flyway.enabled", "false");
        System.setProperty("spring.main.web-application-type", "none");
        CONTROL.set(new SpyControl());
        try (AnnotationConfigApplicationContext context = new AnnotationConfigApplicationContext()) {
            context.registerBean(SpyLockConfig.class, SpyLockConfig::new);
            context.register(FocusedTaskMysqlApplication.class,
                    TaskHistoryMysqlTest.Beans.class, ModuleTestConfiguration.class);
            context.refresh();
            TaskService service = context.getBean(TaskService.class);
            TaskUserService people = context.getBean(TaskUserService.class);
            DepartmentService departments = context.getBean(DepartmentService.class);
            TaskRepository tasks = context.getBean(TaskRepository.class);
            TaskVersionRecorder versions = context.getBean(TaskVersionRecorder.class);
            TaskResponsibleSuccession succession = context.getBean(TaskResponsibleSuccession.class);
            TaskWriteDepartmentLock writeLock = context.getBean(TaskWriteDepartmentLock.class);
            PlatformTransactionManager tx = context.getBean(PlatformTransactionManager.class);
            JdbcTemplate jdbc = context.getBean(JdbcTemplate.class);
            DataSource ds = context.getBean(DataSource.class);
            TestDatabaseFixtures.requireIsolatedDatabase(jdbc);
            Seed seed = seed(jdbc);
            var identities = context.getBean(ModuleTestConfiguration.TestUsers.class);
            identities.role(seed.admin, Role.ADMIN);
            identities.role(seed.founder, Role.FOUNDER);
            identities.actAs(new UserFact(seed.admin, Role.ADMIN));
            try {
                verifyBFirst(service, tasks, versions, writeLock, tx, ds, seed,
                        seed.founder, "IN_PROGRESS", "founder-b-first");
                verifyBFirst(service, tasks, versions, writeLock, tx, ds, seed,
                        seed.admin, "PENDING_REVIEW", "admin-b-first");
                verifyCachedThenArchive(service, tasks, versions, tx, ds, seed,
                        seed.founder, "IN_PROGRESS", "founder-a-first");
                verifyCachedThenArchive(service, tasks, versions, tx, ds, seed,
                        seed.admin, "PENDING_REVIEW", "admin-a-first");
                verifyArchivedSuccessionSkips(succession, tx, ds, seed);
                verifyPersonalOrderQuery(people, departments, ds, seed);
                verifySharedDepartment(service, tasks, versions, writeLock, tx, ds, seed);
            } finally {
                cleanup(jdbc, seed);
            }
        } finally {
            CONTROL.set(null);
            for (String key : keys) {
                String value = previous.get(key);
                if (value == null) System.clearProperty(key);
                else System.setProperty(key, value);
            }
        }
    }

    @Test
    void differentDepartmentsWriteConcurrentlyWithoutGlobalGuard() throws Exception {
        runExtendedScenario("different");
    }

    @Test
    void staleResponsibleLockCoverageReturnsConflictWithoutWriting() throws Exception {
        runExtendedScenario("stale");
    }

    @Test
    void organizationChangeSerializesWithTaskWriteThroughUserAndDepartmentLocks() throws Exception {
        runExtendedScenario("organization");
    }

    /** 新锁序的真实 MySQL/事务场景共用的聚焦上下文；每个场景独立建库连接。 */
    private static void runExtendedScenario(String scenario) throws Exception {
        String url = databaseUrl();
        String user = System.getenv().getOrDefault("DB_USER", "root");
        String password = System.getenv().getOrDefault("DB_PASSWORD", "");
        List<String> keys = List.of("spring.datasource.url", "spring.datasource.username",
                "spring.datasource.password", "spring.datasource.driver-class-name",
                "spring.jpa.hibernate.ddl-auto", "spring.jpa.database-platform",
                "spring.flyway.enabled", "spring.main.web-application-type");
        Map<String, String> previous = new HashMap<>();
        for (String key : keys) previous.put(key, System.getProperty(key));
        System.setProperty("spring.datasource.url", url);
        System.setProperty("spring.datasource.username", user);
        System.setProperty("spring.datasource.password", password);
        System.setProperty("spring.datasource.driver-class-name", "com.mysql.cj.jdbc.Driver");
        System.setProperty("spring.jpa.hibernate.ddl-auto", "none");
        System.setProperty("spring.jpa.database-platform", "org.hibernate.dialect.MySQLDialect");
        System.setProperty("spring.flyway.enabled", "false");
        System.setProperty("spring.main.web-application-type", "none");
        CONTROL.set(new SpyControl());
        try (AnnotationConfigApplicationContext context = new AnnotationConfigApplicationContext()) {
            context.registerBean(SpyLockConfig.class, SpyLockConfig::new);
            context.register(FocusedTaskMysqlApplication.class,
                    TaskHistoryMysqlTest.Beans.class, ModuleTestConfiguration.class);
            context.refresh();
            TaskService service = context.getBean(TaskService.class);
            PlatformTransactionManager tx = context.getBean(PlatformTransactionManager.class);
            JdbcTemplate jdbc = context.getBean(JdbcTemplate.class);
            DataSource ds = context.getBean(DataSource.class);
            TestDatabaseFixtures.requireIsolatedDatabase(jdbc);
            Seed seed = seed(jdbc);
            var identities = context.getBean(ModuleTestConfiguration.TestUsers.class);
            identities.role(seed.admin, Role.ADMIN);
            identities.role(seed.founder, Role.FOUNDER);
            identities.actAs(new UserFact(seed.admin, Role.ADMIN));
            try {
                switch (scenario) {
                    case "different" -> verifyDifferentDepartmentsWriteConcurrently(
                            service, tx, ds, seed);
                    case "stale" -> verifyStaleResponsibleLockCoverage(
                            service, tx, ds, jdbc, seed);
                    case "organization" -> verifyOrganizationChangeSerializes(
                            context, service, tx, ds, jdbc, seed);
                    default -> throw new IllegalArgumentException("unknown scenario " + scenario);
                }
            } finally {
                cleanup(jdbc, seed);
            }
        } finally {
            CONTROL.set(null);
            for (String key : keys) {
                String value = previous.get(key);
                if (value == null) System.clearProperty(key);
                else System.setProperty(key, value);
            }
        }
    }

    private static void verifyDifferentDepartmentsWriteConcurrently(
            TaskService service, PlatformTransactionManager tx, DataSource ds, Seed seed)
            throws Exception {
        int firstDept = nextDept();
        int secondDept = nextDept();
        seed.deptIds.add(firstDept);
        seed.deptIds.add(secondDept);
        long first = task(ds, firstDept, seed.founder, "IN_PROGRESS", "different-department-a");
        long second = task(ds, secondDept, seed.admin, "IN_PROGRESS", "different-department-b");
        seed.taskIds.add(first);
        seed.taskIds.add(second);
        SpyControl control = CONTROL.get();
        control.reset(1, true);
        AtomicReference<String> firstResult = new AtomicReference<>("NOT_RUN");
        AtomicReference<String> secondResult = new AtomicReference<>("NOT_RUN");
        ExecutorService pool = Executors.newFixedThreadPool(2);
        try {
            Future<?> firstWrite = pool.submit(
                    () -> edit(service, tx, ds, first, seed.founder, firstResult));
            assertTrue(control.locked.await(10, TimeUnit.SECONDS),
                    "第一个不同部门任务写应在持有本部门锁后暂停");
            Future<?> secondWrite = pool.submit(
                    () -> edit(service, tx, ds, second, seed.admin, secondResult));
            secondWrite.get(30, TimeUnit.SECONDS);
            assertEquals("COMMITTED", secondResult.get(),
                    "不同部门的第二个任务写不应等待全局组织写门闩");
            control.attempted.countDown();
            firstWrite.get(30, TimeUnit.SECONDS);
            assertEquals("COMMITTED", firstResult.get());
            assertTask(ds, first, "B-edited-name", "B-edited-detail", seed.founder,
                    "IN_PROGRESS", firstDept, 1);
            assertTask(ds, second, "B-edited-name", "B-edited-detail", seed.admin,
                    "PENDING_REVIEW", secondDept, 1);
        } finally {
            control.attempted.countDown();
            pool.shutdownNow();
        }
    }

    private static void verifyStaleResponsibleLockCoverage(
            TaskService service, PlatformTransactionManager tx, DataSource ds,
            JdbcTemplate jdbc, Seed seed) throws Exception {
        int dept = nextDept();
        seed.deptIds.add(dept);
        long task = task(ds, dept, seed.founder, "IN_PROGRESS", "stale-responsible");
        seed.taskIds.add(task);
        SpyControl control = CONTROL.get();
        control.reset(1, true);
        AtomicReference<String> editResult = new AtomicReference<>("NOT_RUN");
        ExecutorService pool = Executors.newSingleThreadExecutor();
        try {
            Future<?> write = pool.submit(
                    () -> edit(service, tx, ds, task, seed.founder, editResult));
            assertTrue(control.locked.await(10, TimeUnit.SECONDS),
                    "任务写应在持有相关用户与部门锁后、取得任务行前暂停");
            assertEquals(1, jdbc.update(
                    "update task set responsible_user_id=? where id=?", seed.admin, task));
            control.attempted.countDown();
            write.get(30, TimeUnit.SECONDS);
            assertTrue(editResult.get().contains("STATE_CONFLICT"), editResult.get());
            assertTask(ds, task, "stale-responsible", "orig", seed.admin,
                    "IN_PROGRESS", dept, 0);
            assertEquals(0, jdbc.queryForObject(
                    "select count(*) from notification where target_type='TASK' and target_id=?",
                    Integer.class, task));
            assertEquals(0, jdbc.queryForObject(
                    "select count(*) from task_user where task_id=?", Integer.class, task));
        } finally {
            control.attempted.countDown();
            pool.shutdownNow();
        }
    }

    private static void verifyOrganizationChangeSerializes(
            AnnotationConfigApplicationContext context, TaskService service,
            PlatformTransactionManager tx, DataSource ds, JdbcTemplate jdbc, Seed seed)
            throws Exception {
        int dept = nextDept();
        seed.deptIds.add(dept);
        jdbc.update("insert into department(dept_id,dept_name,leader_id,status) "
                + "values (?,?,NULL,'ENABLED')", dept, "organization-lock-" + dept);
        var identities = context.getBean(ModuleTestConfiguration.TestUsers.class);
        long responsible = employee(jdbc, identities, seed, "org-lock-responsible", dept,
                Role.EMPLOYEE);
        long leader = employee(jdbc, identities, seed, "org-lock-leader", dept,
                Role.DEPARTMENT_HEAD);
        jdbc.update("update department set leader_id=? where dept_id=?", leader, dept);
        long task = task(ds, dept, responsible, "PENDING_REVIEW", "organization-leader-change");
        seed.taskIds.add(task);

        long admin = seed.admin;
        var userRepository = context.getBean(UserRepository.class);
        var departmentRepository = context.getBean(DepartmentRepository.class);
        var teamRepository = context.getBean(com.pandora.server.repositories.TeamRepository.TeamRepository.class);
        var guard = context.getBean(
                com.pandora.server.repositories.UserDepartmentRepository.OrganizationWriteGuardRepository.class);
        var userLocks = context.getBean(
                com.pandora.server.services.UserModule.UserLifecycleLockPort.class);
        var entityManager = context.getBean(jakarta.persistence.EntityManager.class);
        var organization = new OrganizationPersonnelOperations(
                userRepository, departmentRepository, teamRepository, guard, userLocks,
                new com.pandora.server.repositories.shared.PersistenceContextRepository(entityManager),
                new OrganizationCommandPermission(),
                org.mockito.Mockito.mock(OrganizationResourceRepairPort.class),
                org.mockito.Mockito.mock(SessionRevocation.class),
                AdminAuditRecorder.NOOP,
                org.mockito.Mockito.mock(TaskTopOrderService.class));

        Connection control = ds.getConnection();
        control.setAutoCommit(false);
        ExecutorService pool = Executors.newFixedThreadPool(2);
        AtomicReference<String> organizationResult = new AtomicReference<>("NOT_RUN");
        AtomicReference<String> reviewResult = new AtomicReference<>("NOT_RUN");
        try {
            try (PreparedStatement lock = control.prepareStatement(
                    "select dept_id from department where dept_id=? for share")) {
                lock.setInt(1, dept);
                try (ResultSet held = lock.executeQuery()) {
                    assertTrue(held.next(), "控制事务必须持有任务部门共享锁");
                }
            }
            Future<?> organizationChange = pool.submit(() -> {
                try {
                    new TransactionTemplate(tx).executeWithoutResult(status -> {
                        try {
                            organization.clearDepartmentLeader(
                                    new UserFact(admin, Role.ADMIN), dept);
                            organizationResult.set("COMMITTED");
                        } catch (RuntimeException e) {
                            organizationResult.set(root(e));
                            status.setRollbackOnly();
                        }
                    });
                } catch (RuntimeException e) {
                    organizationResult.set(root(e));
                }
            });
            assertTrue(awaitLockWaiter(jdbc, "department"),
                    "组织变更应在用户行锁之后等待任务部门排他锁");
            Future<?> review = pool.submit(() -> {
                try {
                    service.review(leader, task, ReviewDecision.ACCEPT);
                    reviewResult.set("COMMITTED");
                } catch (RuntimeException e) {
                    reviewResult.set(root(e));
                }
            });
            assertTrue(awaitLockWaiter(jdbc, "app_user"),
                    "旧部门负责人的任务审核应等待其用户行锁，而不是全局组织门闩");
            control.rollback();
            control.close();
            control = null;
            organizationChange.get(30, TimeUnit.SECONDS);
            review.get(30, TimeUnit.SECONDS);
            assertEquals("COMMITTED", organizationResult.get());
            assertTrue(reviewResult.get().contains("FORBIDDEN"), reviewResult.get());
            assertNull(jdbc.queryForObject(
                    "select leader_id from department where dept_id=?", Long.class, dept));
            assertTask(ds, task, "organization-leader-change", "orig", responsible,
                    "PENDING_REVIEW", dept, 0);
        } finally {
            if (control != null) {
                try {
                    control.rollback();
                } finally {
                    control.close();
                }
            }
            pool.shutdownNow();
        }
    }

    private static long employee(JdbcTemplate jdbc, ModuleTestConfiguration.TestUsers identities,
                                 Seed seed, String name, int dept, Role role) {
        long id = 9_600_000_000L + SEQ.incrementAndGet();
        TestDatabaseFixtures.upsertUser(jdbc, id, name + "_" + id,
                "组织锁测试" + id, role == Role.DEPARTMENT_HEAD ? "部门老总" : "员工");
        identities.role(id, role);
        jdbc.update("update app_user set department_id=?, team_id=null, status='ENABLED' "
                + "where user_id=?", dept, id);
        seed.userIds.add(id);
        return id;
    }

    private static boolean awaitLockWaiter(JdbcTemplate jdbc, String objectName)
            throws InterruptedException {
        long deadline = System.nanoTime() + TimeUnit.SECONDS.toNanos(10);
        while (System.nanoTime() < deadline) {
            Integer count = jdbc.queryForObject("""
                    SELECT COUNT(DISTINCT w.REQUESTING_ENGINE_TRANSACTION_ID)
                    FROM performance_schema.data_lock_waits w
                    JOIN performance_schema.data_locks l
                      ON l.ENGINE_LOCK_ID = w.REQUESTING_ENGINE_LOCK_ID
                    WHERE l.OBJECT_SCHEMA = DATABASE() AND l.OBJECT_NAME = ?
                    """, Integer.class, objectName);
            if (count != null && count > 0) {
                return true;
            }
            Thread.sleep(20);
        }
        return false;
    }

    private static void runArchiveOrderCleanupScenario(boolean injectFailure) throws Exception {
        String url = databaseUrl();
        String user = System.getenv().getOrDefault("DB_USER", "root");
        String password = System.getenv().getOrDefault("DB_PASSWORD", "");
        List<String> keys = List.of("spring.datasource.url", "spring.datasource.username",
                "spring.datasource.password", "spring.datasource.driver-class-name",
                "spring.jpa.hibernate.ddl-auto", "spring.jpa.database-platform",
                "spring.flyway.enabled", "spring.main.web-application-type");
        Map<String, String> previous = new HashMap<>();
        for (String key : keys) previous.put(key, System.getProperty(key));
        System.setProperty("spring.datasource.url", url);
        System.setProperty("spring.datasource.username", user);
        System.setProperty("spring.datasource.password", password);
        System.setProperty("spring.datasource.driver-class-name", "com.mysql.cj.jdbc.Driver");
        System.setProperty("spring.jpa.hibernate.ddl-auto", "none");
        System.setProperty("spring.jpa.database-platform", "org.hibernate.dialect.MySQLDialect");
        System.setProperty("spring.flyway.enabled", "false");
        System.setProperty("spring.main.web-application-type", "none");
        try (AnnotationConfigApplicationContext context = new AnnotationConfigApplicationContext()) {
            context.register(FocusedTaskMysqlApplication.class,
                    TaskHistoryMysqlTest.Beans.class, ModuleTestConfiguration.class);
            context.refresh();
            DepartmentService departments = context.getBean(DepartmentService.class);
            TaskUserService people = context.getBean(TaskUserService.class);
            TaskTopOrderService cleaner = context.getBean(TaskTopOrderService.class);
            PlatformTransactionManager tx = context.getBean(PlatformTransactionManager.class);
            JdbcTemplate jdbc = context.getBean(JdbcTemplate.class);
            DataSource ds = context.getBean(DataSource.class);
            TestDatabaseFixtures.requireIsolatedDatabase(jdbc);
            Seed seed = seed(jdbc);
            var identities = context.getBean(ModuleTestConfiguration.TestUsers.class);
            identities.role(seed.admin, Role.ADMIN);
            identities.role(seed.founder, Role.FOUNDER);
            identities.actAs(new UserFact(seed.admin, Role.ADMIN));
            try {
                int archivedDept = nextDept();
                int otherDept = nextDept();
                int activeDept = nextDept();
                seed.deptIds.add(archivedDept);
                seed.deptIds.add(otherDept);
                seed.deptIds.add(activeDept);
                long archived = task(ds, archivedDept, seed.admin, "IN_PROGRESS",
                        "archive-order-cleanup");
                long other = task(ds, otherDept, seed.founder, "IN_PROGRESS",
                        "other-department-order");
                long active = task(ds, activeDept, seed.admin, "IN_PROGRESS",
                        "reuse-order-after-archive");
                seed.taskIds.add(archived);
                seed.taskIds.add(other);
                seed.taskIds.add(active);
                try (Connection c = ds.getConnection();
                     PreparedStatement s = c.prepareStatement(
                             "insert into task_user(task_id,user_id,display_order,disabled) "
                                     + "values(?,?,?,0)")) {
                    s.setLong(1, archived);
                    s.setLong(2, seed.admin);
                    s.setInt(3, 1);
                    s.executeUpdate();
                    s.setLong(1, archived);
                    s.setLong(2, seed.founder);
                    s.setInt(3, 2);
                    s.executeUpdate();
                    s.setLong(1, other);
                    s.setLong(2, seed.founder);
                    s.setInt(3, 1);
                    s.executeUpdate();
                    s.setLong(1, active);
                    s.setLong(2, seed.admin);
                    s.setObject(3, null);
                    s.executeUpdate();
                }
                Map<String, Object> archivedTaskBefore = jdbc.queryForMap(
                        "select * from task where id=?", archived);

                if (injectFailure) {
                    TaskUserRepository relationRepository = context.getBean(TaskUserRepository.class);
                    DepartmentRepository departmentRepository = context.getBean(DepartmentRepository.class);
                    com.pandora.server.repositories.TeamRepository.TeamRepository teamRepository =
                            context.getBean(com.pandora.server.repositories.TeamRepository.TeamRepository.class);
                    jakarta.persistence.EntityManager entityManager =
                            context.getBean(jakarta.persistence.EntityManager.class);
                    TaskTopOrderService failingCleaner = new TaskTopOrderService(relationRepository) {
                        @Override
                        public int clearArchivedDepartment(int departmentId) {
                            throw new IllegalStateException("forced order cleanup failure");
                        }
                    };
                    PermissionService permissions = org.mockito.Mockito.mock(PermissionService.class);
                    when(permissions.criterion(Role.ADMIN, PermissionOperation.edit,
                            PermissionResource.dept)).thenReturn(PermissionCriterion.mng);
                    com.pandora.server.repositories.UserDepartmentRepository.OrganizationWriteGuardRepository guard =
                            org.mockito.Mockito.mock(
                                    com.pandora.server.repositories.UserDepartmentRepository.OrganizationWriteGuardRepository.class);
                    when(guard.lock()).thenReturn(1);
                    com.pandora.server.services.UserDepartmentModule.OrganizationPersonnelOperations failingPersonnel =
                            new com.pandora.server.services.UserDepartmentModule.OrganizationPersonnelOperations(
                                    context.getBean(com.pandora.server.repositories.UserRepository.UserRepository.class),
                                    departmentRepository, teamRepository, guard, ignored -> {
                                    }, new com.pandora.server.repositories.shared.PersistenceContextRepository(entityManager),
                                    new com.pandora.server.services.RolePermissionModule.OrganizationCommandPermission(),
                                    org.mockito.Mockito.mock(
                                            com.pandora.server.services.NotificationModule.OrganizationResourceRepairPort.class),
                                    org.mockito.Mockito.mock(
                                            com.pandora.server.services.UserModule.SessionRevocation.class),
                                    AdminAuditRecorder.NOOP, failingCleaner);
                    DepartmentService failingService = new DepartmentService(
                            departmentRepository, org.mockito.Mockito.mock(UserFacts.class),
                            permissions, () -> new UserFact(seed.admin, Role.ADMIN), failingPersonnel,
                            new com.pandora.server.services.RolePermissionModule.OrganizationCommandPermission(),
                            AdminAuditRecorder.NOOP);
                    new TransactionTemplate(tx).executeWithoutResult(status -> {
                        assertThrows(IllegalStateException.class,
                                () -> failingService.deleteDepartment(archivedDept));
                        status.setRollbackOnly();
                    });
                    assertEquals("ENABLED", jdbc.queryForObject(
                            "select status from department where dept_id=?", String.class,
                            archivedDept), "清理失败必须回滚部门归档");
                    assertEquals(1, jdbc.queryForObject(
                            "select display_order from task_user where task_id=? and user_id=?",
                            Integer.class, archived, seed.admin), "清理失败必须回滚顺序");
                    assertEquals(archivedTaskBefore, jdbc.queryForMap(
                            "select * from task where id=?", archived));
                }

                departments.deleteDepartment(archivedDept);
                assertEquals("DISABLED", jdbc.queryForObject(
                        "select status from department where dept_id=?", String.class,
                        archivedDept));
                assertEquals(archivedTaskBefore, jdbc.queryForMap(
                        "select * from task where id=?", archived), "归档不写任务");
                assertEquals(0, jdbc.queryForObject(
                        "select count(*) from task_user where task_id=? and display_order is not null",
                        Integer.class, archived), "归档清空本部门全部非空顺序");
                assertEquals(2, jdbc.queryForObject(
                        "select count(*) from task_user where task_id=?", Integer.class, archived),
                        "关系行保留");
                assertEquals(1, jdbc.queryForObject(
                        "select display_order from task_user where task_id=? and user_id=?",
                        Integer.class, other, seed.founder), "其他部门顺序保留");
                assertTrue(people.personalTop(seed.admin).isEmpty());
                assertNotNull(jdbc.queryForObject(
                        "select id from task where id=?", Long.class, active), "active 任务保留");

                new TransactionTemplate(tx).executeWithoutResult(status -> {
                    assertEquals(0, cleaner.clearArchivedDepartment(archivedDept));
                    assertEquals(0, cleaner.clearArchivedDepartment(archivedDept));
                });
                people.replacePersonalTop(seed.admin,
                        List.of(new PersonalTopTasksRequest.Entry(active, 1)));
                assertEquals(1, jdbc.queryForObject(
                        "select display_order from task_user where task_id=? and user_id=?",
                        Integer.class, active, seed.admin), "归档释放的 order1 可由活跃任务复用");
            } finally {
                cleanup(jdbc, seed);
            }
        } finally {
            for (String key : keys) {
                String value = previous.get(key);
                if (value == null) System.clearProperty(key);
                else System.setProperty(key, value);
            }
        }
    }

    private static void verifyBFirst(TaskService service, TaskRepository tasks,
                                     TaskVersionRecorder versions,
                                     TaskWriteDepartmentLock writeLock,
                                     PlatformTransactionManager tx, DataSource ds, Seed seed,
                                     long owner, String status, String name) throws Exception {
        int dept = nextDept();
        seed.deptIds.add(dept);
        long task = task(ds, dept, owner, status, name);
        seed.taskIds.add(task);
        seedVersion(tx, versions, owner, task);
        long sentinelTag = sentinel(ds, task, owner, seed);
        SpyControl control = CONTROL.get();
        control.reset(1, true);
        TaskEditRequest request = editRequest(ds, task);
        AtomicReference<String> bResult = new AtomicReference<>("NOT_RUN");
        AtomicReference<String> aResult = new AtomicReference<>("NOT_RUN");
        ExecutorService pool = Executors.newFixedThreadPool(2);
        try {
            Future<?> b = pool.submit(() -> {
                try {
                    new TransactionTemplate(tx).executeWithoutResult(status1 -> {
                        try {
                            service.edit(owner, task, request);
                            bResult.set("COMMITTED");
                        } catch (RuntimeException e) {
                            bResult.set(root(e));
                            status1.setRollbackOnly();
                        }
                    });
                } catch (RuntimeException e) {
                    bResult.set(root(e));
                }
            });
            Thread a = new Thread(() -> {
                try {
                    if (!control.locked.await(10, TimeUnit.SECONDS)) {
                        aResult.set("B_ENTRY_LOCK_TIMEOUT");
                        return;
                    }
                    control.attempted.countDown();
                    aResult.set(archiveNow(ds, dept));
                } catch (InterruptedException e) {
                    Thread.currentThread().interrupt();
                    aResult.set("INTERRUPTED");
                }
            });
            a.start();
            b.get(30, TimeUnit.SECONDS);
            a.join(30000);
            assertTrue("COMMITTED".equals(bResult.get()), bResult.get());
            assertTrue("COMMITTED".equals(aResult.get()), aResult.get());
            assertTask(ds, task, "B-edited-name", "B-edited-detail", owner, status, dept, 2);
            assertSentinelUnchanged(ds, task, sentinelTag, owner);
            assertTrue(departmentDisabled(ds, dept), "A 应在 B 提交后归档");
        } finally {
            pool.shutdownNow();
        }
    }

    private static void verifyCachedThenArchive(TaskService service, TaskRepository tasks,
                                                TaskVersionRecorder versions,
                                                PlatformTransactionManager tx, DataSource ds,
                                                Seed seed, long owner, String status, String name)
            throws Exception {
        int dept = nextDept();
        seed.deptIds.add(dept);
        long task = task(ds, dept, owner, status, name);
        seed.taskIds.add(task);
        seedVersion(tx, versions, owner, task);
        TaskEditRequest request = editRequest(ds, task);
        CONTROL.get().reset(0, false);
        AtomicReference<String> edit = new AtomicReference<>("NOT_RUN");
        AtomicReference<Boolean> cached = new AtomicReference<>(false);
        new TransactionTemplate(tx).executeWithoutResult(txStatus -> {
            try {
                Task loaded = tasks.findById(task).orElse(null);
                cached.set(loaded != null);
                if (loaded == null) {
                    edit.set("CACHED_MISSING");
                    return;
                }
                String archived = archiveNow(ds, dept);
                if (!"COMMITTED".equals(archived)) {
                    edit.set("ARCHIVE_FAILED:" + archived);
                    txStatus.setRollbackOnly();
                    return;
                }
                service.edit(owner, task, request);
                edit.set("COMMITTED");
            } catch (RuntimeException e) {
                edit.set(root(e));
                txStatus.setRollbackOnly();
            }
        });
        assertTrue(cached.get());
        assertTrue(edit.get().contains("NOT_FOUND"),
                "A 先归档后生产 edit 必须在写入口拒绝: " + edit.get());
        assertTask(ds, task, name, "orig", owner, status, dept, 1);
    }

    private static void verifyArchivedSuccessionSkips(TaskResponsibleSuccession succession,
                                                       PlatformTransactionManager tx,
                                                       DataSource ds, Seed seed) throws Exception {
        int dept = nextDept();
        seed.deptIds.add(dept);
        long task = task(ds, dept, seed.founder, "IN_PROGRESS", "succession-archived");
        seed.taskIds.add(task);
        archiveNow(ds, dept);
        TaskResponsibleSuccession.Result archived = succession.succeedIfInvalid(task, seed.admin);
        assertEquals(TaskResponsibleSuccession.Outcome.SKIPPED, archived.outcome());
        TaskResponsibleSuccession.Result missing = succession.succeedIfInvalid(
                task + 9_000_000L, seed.admin);
        assertEquals(TaskResponsibleSuccession.Outcome.SKIPPED, missing.outcome());
        assertTask(ds, task, "succession-archived", "orig", seed.founder,
                "IN_PROGRESS", dept, 0);
    }

    private static void verifyPersonalOrderQuery(TaskUserService people,
                                                 DepartmentService departments,
                                                 DataSource ds, Seed seed)
            throws Exception {
        CONTROL.get().reset(0, false);
        int activeDept = nextDept();
        int archivedDept = nextDept();
        seed.deptIds.add(activeDept);
        seed.deptIds.add(archivedDept);
        long active = task(ds, activeDept, seed.founder, "IN_PROGRESS", "personal-active");
        long archived = task(ds, archivedDept, seed.founder, "IN_PROGRESS", "personal-archived");
        seed.taskIds.add(active);
        seed.taskIds.add(archived);
        try (Connection c = ds.getConnection();
             PreparedStatement s = c.prepareStatement(
                     "insert into task_user(task_id,user_id,display_order,disabled) values(?,?,?,0)")) {
            s.setLong(1, active);
            s.setLong(2, seed.founder);
            s.setInt(3, 1);
            s.executeUpdate();
            s.setLong(1, archived);
            s.setLong(2, seed.founder);
            s.setInt(3, 2);
            s.executeUpdate();
        }
        departments.deleteDepartment(archivedDept);
        people.replacePersonalTop(seed.founder,
                List.of(new PersonalTopTasksRequest.Entry(active, 1)));
        try (Connection c = ds.getConnection(); Statement s = c.createStatement();
             ResultSet r = s.executeQuery("select task_id,display_order from task_user "
                     + "where user_id=" + seed.founder + " and task_id in (" + active + ","
                     + archived + ") order by task_id")) {
            assertTrue(r.next());
            assertEquals(active, r.getLong(1));
            assertEquals(1, r.getInt(2));
            assertTrue(r.next());
            assertEquals(archived, r.getLong(1));
            r.getLong(2);
            assertTrue(r.wasNull(), "部门归档后旧个人顺序必须为 NULL");
        }
    }

    private static void verifySharedDepartment(TaskService service, TaskRepository tasks,
                                               TaskVersionRecorder versions,
                                               TaskWriteDepartmentLock writeLock,
                                               PlatformTransactionManager tx, DataSource ds,
                                               Seed seed) throws Exception {
        int dept = nextDept();
        seed.deptIds.add(dept);
        long first = task(ds, dept, seed.founder, "IN_PROGRESS", "shared-one");
        long second = task(ds, dept, seed.founder, "IN_PROGRESS", "shared-two");
        seed.taskIds.add(first);
        seed.taskIds.add(second);
        seedVersion(tx, versions, seed.founder, first);
        seedVersion(tx, versions, seed.founder, second);
        SpyControl control = CONTROL.get();
        control.reset(2, true);
        AtomicReference<String> one = new AtomicReference<>("NOT_RUN");
        AtomicReference<String> two = new AtomicReference<>("NOT_RUN");
        ExecutorService pool = Executors.newFixedThreadPool(2);
        try {
            // 部门共享锁本身允许不同任务并行；生产写命令另须遵守相关用户行锁与锁后覆盖复核。
            Future<?> lock1 = pool.submit(() -> new TransactionTemplate(tx).executeWithoutResult(
                    status -> writeLock.lockTaskForWrite(first)));
            Future<?> lock2 = pool.submit(() -> new TransactionTemplate(tx).executeWithoutResult(
                    status -> writeLock.lockTaskForWrite(second)));
            assertTrue(control.locked.await(10, TimeUnit.SECONDS),
                    "同部门不同任务必须能同时取得共享部门锁");
            control.attempted.countDown();
            lock1.get(30, TimeUnit.SECONDS);
            lock2.get(30, TimeUnit.SECONDS);
            control.reset(0, false);
            // 两个真实业务命令同时发起，经过当前门闩和锁序后都应提交完整内容与版本。
            Future<?> f1 = pool.submit(() -> edit(service, tx, ds, first, seed.founder, one));
            Future<?> f2 = pool.submit(() -> edit(service, tx, ds, second, seed.founder, two));
            f1.get(30, TimeUnit.SECONDS);
            f2.get(30, TimeUnit.SECONDS);
            assertEquals("COMMITTED", one.get());
            assertEquals("COMMITTED", two.get());
            assertTask(ds, first, "B-edited-name", "B-edited-detail", seed.founder,
                    "IN_PROGRESS", dept, 2);
            assertTask(ds, second, "B-edited-name", "B-edited-detail", seed.founder,
                    "IN_PROGRESS", dept, 2);
        } finally {
            control.attempted.countDown();
            pool.shutdownNow();
        }
    }

    private static void edit(TaskService service, PlatformTransactionManager tx, DataSource ds,
                             long task, long actor, AtomicReference<String> result) {
        try {
            new TransactionTemplate(tx).executeWithoutResult(status -> {
                try {
                    service.edit(actor, task, editRequest(ds, task));
                    result.set("COMMITTED");
                } catch (Exception e) {
                    result.set(root(e));
                    status.setRollbackOnly();
                }
            });
        } catch (RuntimeException e) {
            result.set(root(e));
        }
    }

    private static Seed seed(JdbcTemplate jdbc) {
        String suffix = UUID.randomUUID().toString().replace("-", "").substring(0, 10);
        Long existingAdmin = jdbc.query(
                "select user_id from app_user where position_name='管理员' "
                        + "and legacy_admin=false order by user_id limit 1",
                rs -> rs.next() ? rs.getLong(1) : null);
        boolean createdAdmin = existingAdmin == null;
        long admin = createdAdmin ? 9_600_000_000L + SEQ.incrementAndGet() : existingAdmin;
        long founder = 9_600_000_000L + SEQ.incrementAndGet();
        if (createdAdmin) {
            TestDatabaseFixtures.upsertUser(jdbc, admin, "arch_admin_" + suffix,
                    "归档并发管理员", "管理员");
        } else {
            jdbc.update("update app_user set position_name='管理员', status='ENABLED' "
                    + "where user_id=?", admin);
        }
        TestDatabaseFixtures.upsertUser(jdbc, founder, "arch_founder_" + suffix,
                "归档并发创始人", "创始人");
        return new Seed(admin, founder, createdAdmin);
    }

    private static int nextDept() {
        return 9_700_000 + DEPT_SEQ.incrementAndGet();
    }

    private static long task(DataSource ds, int dept, long owner, String status, String name)
            throws Exception {
        try (Connection c = ds.getConnection();
             PreparedStatement department = c.prepareStatement(
                     "insert ignore into department(dept_id,dept_name,leader_id,status) "
                             + "values(?,?,NULL,'ENABLED')")) {
            department.setInt(1, dept);
            department.setString(2, "archive-lock-" + dept);
            department.executeUpdate();
        }
        try (Connection c = ds.getConnection();
             PreparedStatement s = c.prepareStatement(
                     "insert into task(name,detail,creator_id,department_id,responsible_user_id,"
                             + "start_time,end_time,effective_end_time,status,all_day,created_time,"
                             + "notification_revision) values(?, 'orig', ?, ?, ?, "
                             + "utc_timestamp(3), date_add(utc_timestamp(3), interval 2 hour), "
                             + "date_add(utc_timestamp(3), interval 2 hour), ?, 0, "
                             + "utc_timestamp(3), 0)",
                     Statement.RETURN_GENERATED_KEYS)) {
            s.setString(1, name);
            s.setLong(2, owner);
            s.setInt(3, dept);
            s.setLong(4, owner);
            s.setString(5, status);
            s.executeUpdate();
            try (ResultSet keys = s.getGeneratedKeys()) {
                keys.next();
                return keys.getLong(1);
            }
        }
    }

    private static void seedVersion(PlatformTransactionManager tx, TaskVersionRecorder versions,
                                    long actor, long task) {
        new TransactionTemplate(tx).executeWithoutResult(status ->
                versions.record(actor, AuditAction.TASK_CREATE, task, null));
    }

    private static TaskEditRequest editRequest(DataSource ds, long task) throws Exception {
        try (Connection c = ds.getConnection();
             PreparedStatement s = c.prepareStatement("select start_time,end_time from task where id=?")) {
            s.setLong(1, task);
            try (ResultSet r = s.executeQuery()) {
                r.next();
                return new TaskEditRequest("B-edited-name", "B-edited-detail",
                        r.getTimestamp(1).toInstant().atOffset(ZoneOffset.ofHours(8)),
                        r.getTimestamp(2).toInstant().atOffset(ZoneOffset.ofHours(8)), false);
            }
        }
    }

    private static String archiveNow(DataSource ds, int dept) {
        try (Connection c = ds.getConnection()) {
            c.setAutoCommit(false);
            try (Statement s = c.createStatement()) {
                s.execute("set innodb_lock_wait_timeout=10");
                s.executeUpdate("update department set status='DISABLED' where dept_id=" + dept);
                c.commit();
                return "COMMITTED";
            } catch (RuntimeException e) {
                c.rollback();
                return root(e);
            }
        } catch (Exception e) {
            return root(e);
        }
    }

    private static long sentinel(DataSource ds, long task, long owner, Seed seed) throws Exception {
        try (Connection c = ds.getConnection()) {
            long tag;
            try (PreparedStatement s = c.prepareStatement(
                    "insert into tag(content,color_tag_HEX,disabled) values(?,'#123456',0)",
                    Statement.RETURN_GENERATED_KEYS)) {
                s.setString(1, "sentinel-" + task);
                s.executeUpdate();
                try (ResultSet keys = s.getGeneratedKeys()) {
                    keys.next();
                    tag = keys.getLong(1);
                }
            }
            try (PreparedStatement s = c.prepareStatement(
                    "insert into tag_target(tag_id,target_type,target_id,selection_order,disabled) "
                            + "values(?,'TASK',?,1,0)")) {
                s.setLong(1, tag);
                s.setLong(2, task);
                s.executeUpdate();
            }
            try (PreparedStatement s = c.prepareStatement(
                    "insert into task_user(task_id,user_id,display_order,disabled) "
                            + "values(?,?,null,0)")) {
                s.setLong(1, task);
                s.setLong(2, owner);
                s.executeUpdate();
            }
            seed.tagIds.add(tag);
            return tag;
        }
    }

    private static void assertSentinelUnchanged(DataSource ds, long task, long tag, long owner)
            throws Exception {
        try (Connection c = ds.getConnection(); Statement s = c.createStatement();
             ResultSet r = s.executeQuery(
                     "select (select count(*) from tag_target where tag_id=" + tag
                             + " and target_type='TASK' and target_id=" + task + " and disabled=0),"
                             + "(select count(*) from task_user where task_id=" + task
                             + " and user_id=" + owner + " and disabled=0),"
                             + "(select count(*) from business_audit_log where action_code='TASK_UPDATE'"
                             + " and target_id=" + task + ")")) {
            assertTrue(r.next());
            assertEquals(1, r.getInt(1));
            assertEquals(1, r.getInt(2));
            assertTrue(r.getInt(3) > 0, "真实 edit 应留下 audit 且不误删关联/标签");
        }
    }

    private static boolean departmentDisabled(DataSource ds, int dept) throws Exception {
        try (Connection c = ds.getConnection(); Statement s = c.createStatement();
             ResultSet r = s.executeQuery("select status from department where dept_id=" + dept)) {
            return r.next() && "DISABLED".equals(r.getString(1));
        }
    }

    private static void assertTask(DataSource ds, long id, String name, String detail, long owner,
                                   String status, int dept, int versions) throws Exception {
        try (Connection c = ds.getConnection(); Statement s = c.createStatement();
             ResultSet r = s.executeQuery("select name,detail,responsible_user_id,status,"
                     + "department_id,(select count(*) from task_version where task_id=" + id
                     + ") from task where id=" + id)) {
            assertTrue(r.next(), "task " + id);
            assertEquals(name, r.getString(1));
            assertEquals(detail, r.getString(2));
            assertEquals(owner, r.getLong(3));
            assertEquals(status, r.getString(4));
            assertEquals(dept, r.getInt(5));
            assertEquals(versions, r.getInt(6));
        }
    }

    private static void cleanup(JdbcTemplate jdbc, Seed seed) {
        for (long task : seed.taskIds) {
            jdbc.update("delete from task_version where task_id=?", task);
            jdbc.update("delete from task_user where task_id=?", task);
            jdbc.update("delete from tag_target where target_type='TASK' and target_id=?", task);
            jdbc.update("delete from task where id=?", task);
        }
        for (long tag : seed.tagIds) {
            jdbc.update("delete from tag where tag_id=?", tag);
        }
        for (int dept : seed.deptIds) {
            jdbc.update("delete from department where dept_id=?", dept);
        }
        jdbc.update("delete from app_user where user_id=?", seed.founder);
        if (seed.createdAdmin) {
            jdbc.update("delete from app_user where user_id=?", seed.admin);
        }
        for (long userId : seed.userIds) {
            jdbc.update("delete from app_user where user_id=?", userId);
        }
    }

    private static String databaseUrl() {
        String name = System.getenv("TEST_DB_NAME");
        if (name == null || name.isBlank()) name = System.getenv("DB_NAME");
        if (name == null || name.isBlank()) name = "pandora_test";
        if (!(name.startsWith("pandora_test") || name.startsWith("pandora_ci"))) {
            throw new IllegalStateException("需要隔离测试库，got " + name);
        }
        String host = System.getenv().getOrDefault("DB_HOST", "127.0.0.1");
        String port = System.getenv().getOrDefault("DB_PORT", "3306");
        return "jdbc:mysql://" + host + ":" + port + "/" + name
                + "?characterEncoding=UTF-8&connectionTimeZone=UTC&forceConnectionTimeZoneToSession=true"
                + "&sslMode=DISABLED&allowPublicKeyRetrieval=true";
    }

    private static String root(Throwable value) {
        Throwable cause = value;
        while (cause.getCause() != null) cause = cause.getCause();
        if (cause instanceof com.pandora.server.services.shared.ApiException api) {
            return "CODE=" + api.getCode() + ":" + api.getMessage();
        }
        if (cause instanceof com.pandora.server.services.shared.BusinessException business) {
            return "CODE=" + business.code() + ":" + business.getMessage();
        }
        return cause.getClass().getSimpleName() + ":" + cause.getMessage();
    }

    static final class SpyControl {
        final AtomicInteger pauseRemaining = new AtomicInteger();
        volatile boolean waitForAttempt;
        volatile CountDownLatch locked = new CountDownLatch(0);
        volatile CountDownLatch attempted = new CountDownLatch(1);

        void reset(int pauses, boolean wait) {
            pauseRemaining.set(pauses);
            waitForAttempt = wait;
            locked = new CountDownLatch(pauses);
            attempted = new CountDownLatch(1);
        }

        boolean pause() {
            return pauseRemaining.getAndUpdate(value -> value > 0 ? value - 1 : 0) > 0;
        }
    }

    @Configuration(proxyBeanMethods = false)
    static class SpyLockConfig {
        @Bean
        @Primary
        TaskWriteDepartmentLock taskWriteDepartmentLockSpy(TaskRepository tasks,
                                                           DepartmentRepository departments) {
            TaskWriteDepartmentLock real = new TaskWriteDepartmentLock(tasks, departments);
            TaskWriteDepartmentLock spy = spy(real);
            doAnswer(call -> {
                Object result = call.callRealMethod();
                SpyControl control = CONTROL.get();
                if (control != null && control.pause()) {
                    control.locked.countDown();
                    if (control.waitForAttempt) {
                        try {
                            control.attempted.await(15, TimeUnit.SECONDS);
                        } catch (InterruptedException e) {
                            Thread.currentThread().interrupt();
                            throw new IllegalStateException(e);
                        }
                    }
                }
                return result;
            }).when(spy).lockTaskForWrite(anyLong());
            return spy;
        }

        @Bean
        @Primary
        com.pandora.server.services.UserModule.UserLifecycleLockPort realUserLifecycleLocks(
                UserRepository users, jakarta.persistence.EntityManager entityManager) {
            return new com.pandora.server.repositories.UserRepository.UserLifecycleLockAdapter(
                    users, entityManager);
        }
    }

    private static final class Seed {
        final long admin;
        final long founder;
        final boolean createdAdmin;
        final List<Long> taskIds = new ArrayList<>();
        final List<Integer> deptIds = new ArrayList<>();
        final List<Long> tagIds = new ArrayList<>();
        final List<Long> userIds = new ArrayList<>();

        Seed(long admin, long founder, boolean createdAdmin) {
            this.admin = admin;
            this.founder = founder;
            this.createdAdmin = createdAdmin;
        }
    }
}
