package com.pandora.server.tests;

import com.pandora.server.repositories.DepartmentRepository;
import com.pandora.server.repositories.TeamRepository;
import com.pandora.server.repositories.UserDepartmentRepository;
import com.pandora.server.requests.UserTeamRelationResponse;
import com.pandora.server.schema.Department;
import com.pandora.server.schema.RecordStatus;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.Team;
import com.pandora.server.schema.UserDepartment;
import com.pandora.server.services.ApiException;
import com.pandora.server.services.DepartmentService;
import com.pandora.server.services.ErrorCode;
import com.pandora.server.services.UserTeamService;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.context.annotation.Import;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.context.bean.override.mockito.MockitoSpyBean;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;

import java.util.UUID;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicReference;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertInstanceOf;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.anyInt;
import static org.mockito.Mockito.doAnswer;

/**
 * 团队成员新增的负责人改任并发回归：真实 JPA、真实 MySQL、两个独立事务与独立持久化上下文。
 *
 * <p>本测试用闩锁确定性编排时序，不依赖线程调度，也不以观测 MySQL 行锁等待作为断言：
 * <ol>
 *   <li>旧团队长请求先锁目标用户，并完成锁部门之前的团队探测。</li>
 *   <li>它在 {@link DepartmentService#lockEnabledDepartment(Integer)} 入口暂停；此时另一
 *       真实事务取得同一部门锁、把团队负责人改为新团队长并完整提交。</li>
 *   <li>释放旧请求后，它才真正进入部门锁并做锁后重查；旧持久化上下文里若已有旧 Team，
 *       授权会按旧负责人放行；修复后锁前只做标量探测，锁后才首次载入 Team，必须 403
 *       且不写关系。</li>
 * </ol>
 *
 * <p>测试落在专用测试库，库名按既有 MySQL 测试约定从 TEST_DB_NAME/DB_NAME 读取；
 * 只按本次生成的部门、团队与用户标识清理，不触碰其它 schema 或业务库。
 */
@SpringBootTest(properties = {
        "spring.config.import=",
        "spring.datasource.hikari.maximum-pool-size=8",
        "spring.datasource.hikari.minimum-idle=1"
})
@ActiveProfiles("test")
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
@Import(ModuleTestConfiguration.class)
class TeamMaintainerConcurrencyMysqlTest {

    private static final String DATABASE_NAME = resolveTestDatabaseName();

    @DynamicPropertySource
    static void testDatabase(DynamicPropertyRegistry registry) {
        String host = env("DB_HOST", "127.0.0.1");
        String port = env("DB_PORT", "3306");
        String url = "jdbc:mysql://" + host + ":" + port + "/" + DATABASE_NAME
                + "?characterEncoding=UTF-8&connectionTimeZone=UTC&forceConnectionTimeZoneToSession=true"
                + "&sslMode=DISABLED&allowPublicKeyRetrieval=true";
        registry.add("spring.datasource.url", () -> url);
        registry.add("spring.datasource.username", () -> env("DB_USER", "root"));
        registry.add("spring.datasource.password", () -> env("DB_PASSWORD", ""));
    }

    /** 与既有 MySQL 测试和 {@link TestDatabaseFixtures} 相同的隔离库守卫。 */
    private static String resolveTestDatabaseName() {
        String name = env("TEST_DB_NAME", env("DB_NAME", "pandora_test"));
        if (!(name.startsWith("pandora_test") || name.startsWith("pandora_ci"))) {
            throw new IllegalStateException("并发回归必须落在专用测试库，实际为：" + name);
        }
        return name;
    }

    private static String env(String key, String fallback) {
        String value = System.getenv(key);
        return value == null ? fallback : value;
    }

    @Autowired
    private UserTeamService userTeamService;

    @Autowired
    private TeamRepository teams;

    @Autowired
    private DepartmentRepository departmentsRepository;

    @Autowired
    private UserDepartmentRepository userDepartments;

    @Autowired
    private PlatformTransactionManager transactionManager;

    @Autowired
    private JdbcTemplate jdbc;

    @Autowired
    private ModuleTestConfiguration.TestUsers users;

    @MockitoSpyBean
    private DepartmentService departments;

    private Integer departmentId;

    private Integer teamId;

    private Long oldLeaderId;

    private Long newLeaderId;

    private Long targetUserId;

    @AfterEach
    void removeOnlyThisTestRows() {
        TestDatabaseFixtures.requireIsolatedDatabase(jdbc);
        if (teamId != null) {
            jdbc.update("delete from user_team where team_id = ?", teamId);
        }
        if (departmentId != null) {
            jdbc.update("delete from user_department where dept_id = ?", departmentId);
        }
        if (teamId != null) {
            jdbc.update("delete from team where team_id = ?", teamId);
        }
        if (departmentId != null) {
            jdbc.update("delete from department where dept_id = ?", departmentId);
        }
    }

    @Test
    @DisplayName("真实 MySQL：旧团队长在部门锁前暂停，改任提交后锁后重查必须 403 且不写关系")
    void oldLeaderRecheckedAfterAnotherTransactionCommitsLeaderChange() throws Exception {
        seed();

        CountDownLatch readerAtDepartmentLock = new CountDownLatch(1);
        CountDownLatch writerCommitted = new CountDownLatch(1);
        AtomicReference<Thread> readerThread = new AtomicReference<>();

        // 只在部门锁入口挂调度钩子；仓储、实体与授权全部走真实实现。
        // 入口处调用真实方法前暂停旧请求，保证它已完成锁前团队探测。
        new TransactionTemplate(transactionManager).executeWithoutResult(status ->
                doAnswer(invocation -> {
                    if (Thread.currentThread() == readerThread.get()) {
                        readerAtDepartmentLock.countDown();
                        await(writerCommitted);
                    }
                    return invocation.callRealMethod();
                }).when(departments).lockEnabledDepartment(anyInt()));

        ExecutorService pool = Executors.newFixedThreadPool(2);
        try {
            Future<ReaderOutcome> reader = pool.submit(() -> {
                readerThread.set(Thread.currentThread());
                try {
                    return new ReaderOutcome(
                            userTeamService.addMember(oldLeaderId, teamId, targetUserId), null);
                } catch (Throwable failure) {
                    return new ReaderOutcome(null, failure);
                }
            });

            assertTrue(readerAtDepartmentLock.await(15, TimeUnit.SECONDS),
                    "旧负责人请求未到达部门锁入口");

            // 另一真实事务在旧请求暂停期间取得同一部门锁、改任并提交。
            Future<?> writer = pool.submit(() -> {
                try {
                    new TransactionTemplate(transactionManager).executeWithoutResult(status -> {
                        assertEquals(1, departments.lockDepartmentOfTeam(teamId),
                                "改任事务必须锁住团队当前部门");
                        Team team = teams.findByTeamIdAndStatus(teamId, RecordStatus.ENABLED)
                                .orElseThrow();
                        team.setLeaderId(newLeaderId);
                        teams.save(team);
                    });
                } finally {
                    writerCommitted.countDown();
                }
            });
            writer.get(20, TimeUnit.SECONDS);

            ReaderOutcome outcome = reader.get(20, TimeUnit.SECONDS);

            assertEquals(newLeaderId, currentLeader(teamId), "负责人改任必须已提交");
            assertNull(outcome.response(), "旧负责人请求不能返回成功");
            assertInstanceOf(ApiException.class, outcome.failure());
            assertEquals(ErrorCode.FORBIDDEN, ((ApiException) outcome.failure()).getCode());
            assertFalse(relationExists(teamId, targetUserId), "403 后不得写入成员关系");
        } finally {
            writerCommitted.countDown();
            pool.shutdownNow();
            assertTrue(pool.awaitTermination(20, TimeUnit.SECONDS), "并发事务线程未退出");
        }
    }

    private void seed() {
        oldLeaderId = users.create(Role.TEAM_LEAD).id();
        newLeaderId = users.create(Role.TEAM_LEAD).id();
        targetUserId = users.create(Role.EMPLOYEE).id();
        String suffix = UUID.randomUUID().toString().replace("-", "").substring(0, 8);

        new TransactionTemplate(transactionManager).executeWithoutResult(status -> {
            Department department = departmentsRepository.save(
                    new Department("并发维护部-" + suffix, null));
            departmentId = department.getDeptId();
            userDepartments.save(new UserDepartment(targetUserId, departmentId));
            userDepartments.save(new UserDepartment(newLeaderId, departmentId));
            Team team = teams.save(new Team("并发维护队-" + suffix, departmentId, oldLeaderId));
            teamId = team.getTeamId();
        });
        assertTrue(departmentId != null && teamId != null, "测试组织数据未建立");
    }

    private Long currentLeader(int id) {
        return jdbc.queryForObject("select leader_id from team where team_id = ?", Long.class, id);
    }

    private boolean relationExists(int id, long userId) {
        Integer count = jdbc.queryForObject(
                "select count(*) from user_team where team_id = ? and user_id = ? and disabled = 0",
                Integer.class, id, userId);
        return count != null && count > 0;
    }

    private static void await(CountDownLatch latch) {
        try {
            assertTrue(latch.await(15, TimeUnit.SECONDS), "并发事务时序等待超时");
        } catch (InterruptedException ex) {
            Thread.currentThread().interrupt();
            throw new AssertionError("并发事务时序等待被中断", ex);
        }
    }

    private record ReaderOutcome(UserTeamRelationResponse response, Throwable failure) {
    }
}
