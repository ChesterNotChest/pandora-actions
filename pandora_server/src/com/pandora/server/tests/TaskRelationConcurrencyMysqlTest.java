package com.pandora.server.tests;

import com.pandora.server.adapters.UserLifecycleLockAdapter;
import com.pandora.server.ports.UserLifecycleLockPort;
import com.pandora.server.requests.TaskCreateRequest;
import com.pandora.server.requests.TaskDetailResponse;
import com.pandora.server.requests.TaskReviewRequest.ReviewDecision;
import com.pandora.server.requests.UserDtos;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.services.ApiException;
import com.pandora.server.services.ErrorCode;
import com.pandora.server.services.TaskService;
import com.pandora.server.services.UserService;
import com.pandora.server.services.PermissionEvaluator.UserFact;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Import;
import org.springframework.context.annotation.Primary;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

import java.sql.Timestamp;
import java.time.LocalDateTime;
import java.time.ZoneOffset;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutionException;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertInstanceOf;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 关联替换与用户生命周期/任务删除的真实 MySQL 并发回归。
 *
 * <p>锁序约定：用户行（按标识升序）→ 任务行 → {@code task_user}。离职与职位变更
 * 也先取用户行再清 {@code task_user}，因此不允许关联替换先锁任务再锁用户。测试用
 * 两个独立事务与闩锁同时发起，验证不出现死锁且不留下已离职用户的有效关系。
 *
 * <p>另覆盖 REPEATABLE READ 下锁前普通读快照与锁后当前读的差异：审核状态、
 * 关联人集合都必须以锁内读取为准；锁后新出现的未加生命周期锁用户则以状态冲突拒绝。
 */
@SpringBootTest(properties = {
        "spring.config.import=",
        "spring.datasource.hikari.maximum-pool-size=8",
        "spring.datasource.hikari.minimum-idle=1"
})
@ActiveProfiles("test")
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
@Import({ModuleTestConfiguration.class, TaskRelationConcurrencyMysqlTest.BlockingLockConfig.class})
@Transactional(propagation = Propagation.NOT_SUPPORTED)
class TaskRelationConcurrencyMysqlTest {

    private static final String DATABASE_NAME = resolveTestDatabaseName();

    @DynamicPropertySource
    static void testDatabase(DynamicPropertyRegistry registry) {
        String host = env("DB_HOST", "127.0.0.1");
        String port = env("DB_PORT", "3306");
        String url = "jdbc:mysql://" + host + ":" + port + "/" + DATABASE_NAME
                + "?characterEncoding=UTF-8&connectionTimeZone=UTC"
                + "&forceConnectionTimeZoneToSession=true"
                + "&sslMode=DISABLED&allowPublicKeyRetrieval=true";
        registry.add("spring.datasource.url", () -> url);
        registry.add("spring.datasource.username", () -> env("DB_USER", "root"));
        registry.add("spring.datasource.password", () -> env("DB_PASSWORD", ""));
    }

    private static String resolveTestDatabaseName() {
        String name = env("TEST_DB_NAME", env("DB_NAME", "pandora_test"));
        if (!(name.startsWith("pandora_test") || name.startsWith("pandora_ci"))) {
            throw new IllegalStateException("并发回归必须落在专用测试库，实际为：" + name);
        }
        return name;
    }

    private static String env(String key, String fallback) {
        String value = System.getenv(key);
        return value == null || value.isBlank() ? fallback : value;
    }

    @Autowired
    private TaskService tasks;

    @Autowired
    private UserService users;

    @Autowired
    private JdbcTemplate jdbc;

    @Autowired
    private ModuleTestConfiguration.TestUsers identities;

    @Autowired
    private BlockingLifecycleLock userLifecycleLock;

    private String suffix;

    private long admin;

    private long employee;

    private long teamLead;

    @AfterEach
    void cleanup() {
        TestDatabaseFixtures.requireIsolatedDatabase(jdbc);
        if (suffix == null) {
            return;
        }
        jdbc.update("delete from task_user where task_id in "
                + "(select id from task where name like ?)", "并发关系-" + suffix + "%");
        jdbc.update("delete from task where name like ?", "并发关系-" + suffix + "%");
        for (long id : new long[]{admin, employee, teamLead}) {
            if (id > 0) {
                jdbc.update("delete from auth_session where user_id = ?", id);
                jdbc.update("delete from app_user where user_id = ?", id);
            }
        }
    }

    @Test
    @DisplayName("真实 MySQL：关联替换与离职并发不死锁，不留下已离职用户的有效关系")
    void replaceAssigneesAndDepartureDoNotDeadlockOrLeaveActiveRelation() throws Exception {
        seedUsers();
        long taskId = createTask(employee, List.of(employee));

        ExecutorService pool = Executors.newFixedThreadPool(2);
        CountDownLatch start = new CountDownLatch(1);
        try {
            Future<?> replace = pool.submit(() -> {
                await(start);
                try {
                    tasks.replaceAssignees(employee, taskId, List.of(teamLead));
                } catch (ApiException expected) {
                    // 离职先提交时替换看到用户已离职或任务不可写；允许。
                }
                return null;
            });
            Future<?> departure = pool.submit(() -> {
                await(start);
                users.disable(new UserFact(admin, Role.ADMIN), employee);
                return null;
            });
            start.countDown();
            replace.get(20, TimeUnit.SECONDS);
            departure.get(20, TimeUnit.SECONDS);
        } finally {
            pool.shutdownNow();
        }

        assertEquals(1, disabledOf(taskId, employee),
                "已离职用户的关联必须已被置失效（行可保留）");
        assertNoActiveAssignee(taskId, employee);
    }

    @Test
    @DisplayName("真实 MySQL：关联替换与职位变更并发不死锁；职位变化后关系按当前矩阵处理")
    void replaceAssigneesAndPositionChangeDoNotDeadlock() throws Exception {
        seedUsers();
        long taskId = createTask(employee, List.of(employee));

        ExecutorService pool = Executors.newFixedThreadPool(2);
        CountDownLatch start = new CountDownLatch(1);
        try {
            Future<?> replace = pool.submit(() -> {
                await(start);
                tasks.replaceAssignees(employee, taskId, List.of(teamLead));
                return null;
            });
            Future<?> position = pool.submit(() -> {
                await(start);
                users.update(new UserFact(admin, Role.ADMIN), employee,
                        new UserDtos.UpdateRequest(null, null, null, "团队长", null, null));
                return null;
            });
            start.countDown();
            replace.get(20, TimeUnit.SECONDS);
            position.get(20, TimeUnit.SECONDS);
        } finally {
            pool.shutdownNow();
        }

        assertEquals(0, disabledOf(taskId, teamLead), "仍可见的显式关联保持有效");
        assertNoActiveAssignee(taskId, employee);
    }

    @Test
    @DisplayName("真实 MySQL：关联替换与任务删除并发不死锁，最终无有效关联")
    void replaceAssigneesAndTaskDeletionDoNotDeadlock() throws Exception {
        seedUsers();
        long taskId = createTask(employee, List.of(employee));
        // 待审核任务不允许删除：先通过审核，让本用例只测并发死锁而不测状态门槛。
        tasks.review(teamLead, taskId, ReviewDecision.ACCEPT);

        ExecutorService pool = Executors.newFixedThreadPool(2);
        CountDownLatch start = new CountDownLatch(1);
        try {
            Future<?> replace = pool.submit(() -> {
                await(start);
                try {
                    tasks.replaceAssignees(employee, taskId, List.of(teamLead));
                } catch (ApiException expected) {
                    // 删除先提交时替换看到任务不存在；允许。
                }
                return null;
            });
            Future<?> deletion = pool.submit(() -> {
                await(start);
                tasks.disable(employee, taskId);
                return null;
            });
            start.countDown();
            replace.get(20, TimeUnit.SECONDS);
            deletion.get(20, TimeUnit.SECONDS);
        } finally {
            pool.shutdownNow();
        }

        assertTrue(jdbc.queryForObject(
                "select disabled from task where id = ?", Integer.class, taskId) == 1);
        assertNoActiveAssignee(taskId, teamLead);
        assertNoActiveAssignee(taskId, employee);
    }

    @Test
    @DisplayName("真实 MySQL：等用户锁期间任务被关闭，锁后快照必须拒绝写入")
    void taskClosedWhileWaitingForUserLockIsRejected() throws Exception {
        seedUsers();
        long taskId = createTask(employee, List.of(employee));
        userLifecycleLock.block(employee);
        CountDownLatch atUserLock = userLifecycleLock.at();
        CountDownLatch releaseUserLock = userLifecycleLock.releaseLatch();

        ExecutorService pool = Executors.newSingleThreadExecutor();
        Future<Throwable> replacement = pool.submit(() -> {
            try {
                tasks.replaceAssignees(employee, taskId, List.of(employee));
                return null;
            } catch (Throwable failure) {
                return failure;
            }
        });
        try {
            assertTrue(atUserLock.await(20, TimeUnit.SECONDS),
                    "关联替换应先读快照，再停在用户锁");
            // 此时替换事务尚未取得任务行锁；另一连接关闭任务并提交。
            jdbc.update("update task set status = 'CLOSED', completed_time = ? where id = ?",
                    Timestamp.valueOf(LocalDateTime.now()), taskId);
            releaseUserLock.countDown();

            Throwable failure = replacement.get(20, TimeUnit.SECONDS);
            assertInstanceOf(ApiException.class, failure,
                    "锁后读到 CLOSED 必须返回业务冲突，而不是按旧快照写入");
            assertEquals(ErrorCode.STATE_CONFLICT, ((ApiException) failure).getCode());
            assertEquals(0, disabledOf(taskId, employee),
                    "拒绝写入时 task_user 不得被改动");
            assertEquals("CLOSED", taskStatus(taskId));
        } finally {
            userLifecycleLock.release();
            pool.shutdownNow();
        }
    }

    @Test
    @DisplayName("真实 MySQL：等锁期间审核通过后，重审判定读取锁内真实状态")
    void assigneeEditAfterConcurrentApprovalReadsCurrentStatus() throws Exception {
        seedUsers();
        long taskId = createTask(employee, List.of(employee));

        userLifecycleLock.block(employee);
        CountDownLatch atUserLock = userLifecycleLock.at();
        CountDownLatch releaseUserLock = userLifecycleLock.releaseLatch();

        ExecutorService pool = Executors.newSingleThreadExecutor();
        Future<TaskDetailResponse> replacement = pool.submit(
                () -> tasks.replaceAssignees(employee, taskId, List.of(teamLead)));
        try {
            assertTrue(atUserLock.await(20, TimeUnit.SECONDS),
                    "关联替换应先读状态与旧集合，再停在用户锁");
            // 任务最初是待审核；等用户锁期间审核通过，真实状态变成进行中。
            tasks.review(admin, taskId, ReviewDecision.ACCEPT);
            releaseUserLock.countDown();

            TaskDetailResponse result = replacement.get(20, TimeUnit.SECONDS);
            assertEquals(TaskStatus.PENDING_REVIEW, result.status(),
                    "锁后读到进行中且关联人真实变化，必须重新审核，不能沿用锁前待审核快照");
            assertEquals(List.of(teamLead), result.assigneeIds());
            assertEquals("PENDING_REVIEW", taskStatus(taskId));
        } finally {
            userLifecycleLock.release();
            pool.shutdownNow();
        }
    }

    @Test
    @DisplayName("真实 MySQL：关联人比较读取锁内当前集合，不被锁前快照掩盖")
    void assigneeReplayComparesCurrentSetInsideTaskLock() throws Exception {
        seedUsers();
        long taskId = createTask(employee, List.of(employee, teamLead));
        tasks.review(admin, taskId, ReviewDecision.ACCEPT);

        userLifecycleLock.block(employee);
        CountDownLatch atUserLock = userLifecycleLock.at();
        CountDownLatch releaseUserLock = userLifecycleLock.releaseLatch();

        ExecutorService pool = Executors.newSingleThreadExecutor();
        Future<TaskDetailResponse> replay = pool.submit(
                () -> tasks.replaceAssignees(employee, taskId, List.of(employee, teamLead)));
        try {
            assertTrue(atUserLock.await(20, TimeUnit.SECONDS),
                    "关联替换应先读旧集合，再停在用户锁");
            // 两名用户都在锁前 affected 集合里，生命周期锁已覆盖；只改变有效集合。
            // 替换事务若按锁前快照比较，会误以为这次重放没有变化。
            jdbc.update("update task_user set disabled = true, display_order = null "
                    + "where task_id = ? and user_id = ? and disabled = false", taskId, teamLead);
            releaseUserLock.countDown();

            TaskDetailResponse result = replay.get(20, TimeUnit.SECONDS);
            assertEquals(TaskStatus.PENDING_REVIEW, result.status(),
                    "实际集合被等锁期间的事务改变，锁内比较必须识别为编辑并重审");
            assertEquals(List.of(employee, teamLead), result.assigneeIds());
            assertEquals("PENDING_REVIEW", taskStatus(taskId));
        } finally {
            userLifecycleLock.release();
            pool.shutdownNow();
        }
    }

    @Test
    @DisplayName("真实 MySQL：锁后出现未加生命周期锁的新关联人时拒绝写入")
    void newActiveAssigneeAfterPreLockReadIsRejected() throws Exception {
        seedUsers();
        long taskId = createTask(employee, List.of(employee));
        tasks.review(admin, taskId, ReviewDecision.ACCEPT);

        userLifecycleLock.block(employee);
        CountDownLatch atUserLock = userLifecycleLock.at();
        CountDownLatch releaseUserLock = userLifecycleLock.releaseLatch();

        ExecutorService pool = Executors.newSingleThreadExecutor();
        Future<TaskDetailResponse> replay = pool.submit(
                () -> tasks.replaceAssignees(employee, taskId, List.of(employee)));
        try {
            assertTrue(atUserLock.await(20, TimeUnit.SECONDS),
                    "关联替换应先读旧集合并锁定用户，再停在用户锁");
            // teamLead 不在锁前 affectedUserIds 里，生命周期锁没有覆盖；另一事务把它加了进来。
            jdbc.update("update task_user set disabled = true, display_order = null "
                    + "where task_id = ? and user_id = ? and disabled = false", taskId, employee);
            jdbc.update("insert into task_user(task_id, user_id, display_order, disabled) "
                    + "values (?, ?, null, false) "
                    + "on duplicate key update disabled = false, display_order = null",
                    taskId, teamLead);
            releaseUserLock.countDown();

            ExecutionException failure = assertThrows(ExecutionException.class,
                    () -> replay.get(20, TimeUnit.SECONDS));
            assertInstanceOf(ApiException.class, failure.getCause());
            assertEquals(ErrorCode.STATE_CONFLICT, ((ApiException) failure.getCause()).getCode(),
                    "锁后新出现且未加锁的关联人必须整次拒绝，而不是绕过生命周期锁写入");
            assertEquals("IN_PROGRESS", taskStatus(taskId));
            assertNoActiveAssignee(taskId, employee);
            assertEquals(1, activeAssigneeCount(taskId, teamLead),
                    "拒绝写入时并发编辑者提交的关联保持不变");
        } finally {
            userLifecycleLock.release();
            pool.shutdownNow();
        }
    }

    private void seedUsers() {
        suffix = UUID.randomUUID().toString().replace("-", "").substring(0, 8);
        TestDatabaseFixtures.upsertUser(jdbc, 9_000_000L, "ci-relation-audit-admin",
                "关系审计管理员", "管理员");
        admin = users.create(new UserFact(9_000_000L, Role.ADMIN),
                        new UserDtos.CreateRequest("rel_admin_" + suffix, "并发管理员", TestIdCards.next(), null, "管理员", null, null))
                .userId();
        employee = users.create(new UserFact(admin, Role.ADMIN),
                        new UserDtos.CreateRequest("rel_emp_" + suffix, "并发员工", TestIdCards.next(), null, "员工", null, null))
                .userId();
        teamLead = users.create(new UserFact(admin, Role.ADMIN),
                        new UserDtos.CreateRequest("rel_lead_" + suffix, "并发团队长", TestIdCards.next(), null, "团队长", null, null))
                .userId();
        identities.role(admin, Role.ADMIN);
        identities.role(employee, Role.EMPLOYEE);
        identities.role(teamLead, Role.TEAM_LEAD);
        identities.manage(new UserFact(teamLead,Role.TEAM_LEAD),new UserFact(employee,Role.EMPLOYEE));
    }

    private long createTask(long creator, List<Long> assignees) {
        return tasks.create(creator, new TaskCreateRequest(
                "并发关系-" + suffix + "-" + UUID.randomUUID(),
                "并发关系测试",
                LocalDateTime.of(2026, 12, 1, 9, 0).atOffset(ZoneOffset.ofHours(8)),
                LocalDateTime.of(2026, 12, 5, 18, 0).atOffset(ZoneOffset.ofHours(8)),
                assignees)).task().id();
    }

    private String taskStatus(long taskId) {
        return jdbc.queryForObject("select status from task where id = ?", String.class, taskId);
    }

    private int disabledOf(long taskId, long userId) {
        Integer disabled = jdbc.queryForObject(
                "select disabled from task_user where task_id = ? and user_id = ?",
                Integer.class, taskId, userId);
        return disabled == null ? -1 : disabled;
    }

    private int activeAssigneeCount(long taskId, long userId) {
        return jdbc.queryForObject(
                "select count(*) from task_user where task_id = ? and user_id = ? and disabled = false",
                Integer.class, taskId, userId);
    }

    private void assertNoActiveAssignee(long taskId, long userId) {
        Integer active = jdbc.queryForObject(
                "select count(*) from task_user where task_id = ? and user_id = ? and disabled = 0",
                Integer.class, taskId, userId);
        assertEquals(0, active);
    }

    private static void await(CountDownLatch latch) {
        try {
            assertTrue(latch.await(10, TimeUnit.SECONDS), "并发起跑闩锁超时");
        } catch (InterruptedException ex) {
            Thread.currentThread().interrupt();
            throw new IllegalStateException(ex);
        }
    }

    @TestConfiguration(proxyBeanMethods = false)
    static class BlockingLockConfig {

        @Bean
        @Primary
        BlockingLifecycleLock blockingLifecycleLock(UserLifecycleLockAdapter delegate) {
            return new BlockingLifecycleLock(delegate);
        }
    }

    /** 在真实用户行锁前插入可控停顿；停顿后仍调用真实 adapter。 */
    static final class BlockingLifecycleLock implements UserLifecycleLockPort {

        private final UserLifecycleLockPort delegate;

        private volatile long blockedId = Long.MIN_VALUE;

        private volatile CountDownLatch at;

        private volatile CountDownLatch release;

        BlockingLifecycleLock(UserLifecycleLockPort delegate) {
            this.delegate = delegate;
        }

        void block(long userId) {
            this.blockedId = userId;
            this.at = new CountDownLatch(1);
            this.release = new CountDownLatch(1);
        }

        CountDownLatch at() {
            return at;
        }

        CountDownLatch releaseLatch() {
            return release;
        }

        void release() {
            if (release != null) {
                release.countDown();
            }
        }

        @Override
        public void lock(long id) {
            if (id == blockedId) {
                at.countDown();
                try {
                    if (!release.await(10, TimeUnit.SECONDS)) {
                        throw new IllegalStateException("用户锁释放闩锁超时");
                    }
                } catch (InterruptedException ex) {
                    Thread.currentThread().interrupt();
                    throw new IllegalStateException(ex);
                }
            }
            delegate.lock(id);
        }
    }
}
