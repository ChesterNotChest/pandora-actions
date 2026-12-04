package com.pandora.server.tests.CustomerUserTest;

import com.pandora.server.repositories.CustomerUserRepository.CustomerUserRepository;
import com.pandora.server.requests.CustomerDtos;
import com.pandora.server.schema.Role;
import com.pandora.server.services.CustomerService;
import com.pandora.server.services.CustomerUserExpiryCleanupService;
import com.pandora.server.services.CustomerUserService;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.tests.shared.ModuleTestConfiguration;
import com.pandora.server.tests.shared.TestDatabaseFixtures;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.Timeout;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.mockito.stubbing.Answer;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.context.annotation.Import;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.bean.override.mockito.MockitoSpyBean;

import java.util.Collections;
import java.util.HashSet;
import java.util.Set;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicBoolean;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.anyLong;
import static org.mockito.Mockito.doAnswer;
import static org.mockito.Mockito.mockingDetails;

/**
 * 收回时间延期与到期删除的锁序并发回归。
 *
 * <p>延期更新先锁客户行再锁关系行，清理只锁关系行（D-C3 锁序）。更新先提交时
 * 清理锁后复核看到未来 revoke_at 而跳过；清理先删除时迟到更新统一 404 不重建。
 * 清理服务每行独立新事务，本测试不开启整体事务，用 @AfterEach 手工清理。
 */
@SpringBootTest
@ActiveProfiles("test")
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
@Import(ModuleTestConfiguration.class)
public class CustomerUserRevokeAtConcurrencyMysqlTest {

    @Autowired CustomerUserExpiryCleanupService cleanup;
    @Autowired CustomerUserService customerUsers;
    @Autowired CustomerService customers;
    @Autowired JdbcTemplate jdbc;
    @Autowired ModuleTestConfiguration.TestUsers users;

    @MockitoSpyBean CustomerUserRepository customerUserRepository;

    private final Set<Long> userIds = new HashSet<>();
    private final Set<Long> customerIds = new HashSet<>();
    private Answer<?> rowLockAnswer;

    @BeforeEach
    void captureSpy() {
        assertNotNull(mockingDetails(customerUserRepository).getMockCreationSettings(),
                "customerUserRepository 必须是 Mockito spy");
        rowLockAnswer = mockingDetails(customerUserRepository)
                .getMockCreationSettings().getDefaultAnswer();
        restoreRowLockDelegate();
    }

    @AfterEach
    void cleanup() {
        restoreRowLockDelegate();
        TestDatabaseFixtures.requireIsolatedDatabase(jdbc);
        if (!customerIds.isEmpty()) {
            Object[] ids = customerIds.toArray();
            String in = placeholders(ids.length);
            jdbc.update("delete from customer_task where customer_id in (" + in + ")", ids);
            jdbc.update("delete from customer_user where customer_id in (" + in + ")", ids);
            jdbc.update("delete from customer_membership where customer_id in (" + in + ")", ids);
            jdbc.update("delete from customer where id in (" + in + ")", ids);
        }
        if (!userIds.isEmpty()) {
            Object[] ids = userIds.toArray();
            String in = placeholders(ids.length);
            jdbc.update("delete from business_audit_log where actor_user_id in (" + in + ")", ids);
        }
        users.cleanupDatabase();
        userIds.clear();
        customerIds.clear();
    }

    @Test
    @Timeout(60)
    @DisplayName("延期先提交时清理锁后复核看到未来 revoke_at 并跳过")
    void cleanupSkipsRowPostponedWhileWaitingForRowLock() throws Exception {
        Fixture fixture = fixture();
        long relationId = expiredRow(fixture);

        Block block = blockNextRowLock();
        ExecutorService pool = Executors.newSingleThreadExecutor();
        try {
            Future<Integer> round = pool.submit(() -> cleanup.runOnce());
            assertTrue(block.entered().await(10, TimeUnit.SECONDS),
                    "清理应停在关系行锁之前");

            // 清理尚未持锁：更新先锁客户行再锁关系行，延期并提交。
            java.time.Instant postponed = java.time.Instant.now()
                    .truncatedTo(java.time.temporal.ChronoUnit.MILLIS).plusSeconds(86400);
            CustomerDtos.CustomerUserWrite postpone =
                    new CustomerDtos.CustomerUserWrite(false, false, false, false);
            postpone.setRevokeAt(postponed);
            customerUsers.update(fixture.founder(), fixture.customerId(),
                    fixture.employee().id(), postpone);
            assertEquals(postponed, jdbc.queryForObject(
                    "select revoke_at from customer_user where id=?",
                    java.sql.Timestamp.class, relationId).toInstant());

            block.release().countDown();
            assertEquals(0, round.get(20, TimeUnit.SECONDS),
                    "锁后复核看到未来收回时刻，本轮不删除任何行");

            assertEquals(1, count("select count(*) from customer_user where id=?", relationId),
                    "刚延期的行不得被删除");
        } finally {
            block.release().countDown();
            pool.shutdownNow();
        }
    }

    @Test
    @Timeout(60)
    @DisplayName("清理先删除后迟到更新统一 404 不重建")
    void lateUpdateAfterCleanupGetsNotFoundAndDoesNotRecreate() {
        Fixture fixture = fixture();
        long relationId = expiredRow(fixture);

        assertEquals(1, cleanup.runOnce());
        assertEquals(0, count("select count(*) from customer_user where id=?", relationId));

        CustomerDtos.CustomerUserWrite edit =
                new CustomerDtos.CustomerUserWrite(true, false, false, false);
        assertEquals(404, statusOf(() -> customerUsers.update(fixture.founder(),
                fixture.customerId(), fixture.employee().id(), edit)));
        assertEquals(0, count("select count(*) from customer_user where customer_id=? "
                + "and user_id=?", fixture.customerId(), fixture.employee().id()),
                "迟到更新不得静默重建或复用旧 id");

        java.util.Map<String, Object> lastAudit = jdbc.queryForMap(
                "select success from business_audit_log where action_code='CUSTOMER_USER_SET'"
                        + " and actor_user_id=? order by id desc limit 1", fixture.founder().id());
        assertEquals(false, lastAudit.get("success"), "404 更新不得留下审计成功记录");
    }

    /** 构造 revoke_at == created_at 的已到期现存行，返回关系 id。 */
    private long expiredRow(Fixture fixture) {
        long relationId = customerUsers.create(fixture.founder(), fixture.customerId(),
                new CustomerDtos.CustomerUserCreateRequest(
                        fixture.employee().id(), false, false, false, false, null)).id();
        java.time.Instant createdAt = customerUserRepository.findById(relationId)
                .orElseThrow().getCreatedAt();
        CustomerDtos.CustomerUserWrite expireNow =
                new CustomerDtos.CustomerUserWrite(false, false, false, false);
        expireNow.setRevokeAt(createdAt);
        customerUsers.update(fixture.founder(), fixture.customerId(),
                fixture.employee().id(), expireNow);
        assertNotNull(jdbc.queryForObject(
                "select revoke_at from customer_user where id=?",
                java.sql.Timestamp.class, relationId));
        return relationId;
    }

    /** 只拦第一次关系行锁：清理线程在持锁前停住，等待主线程先提交。 */
    private Block blockNextRowLock() {
        CountDownLatch entered = new CountDownLatch(1);
        CountDownLatch release = new CountDownLatch(1);
        AtomicBoolean block = new AtomicBoolean(true);
        doAnswer(invocation -> {
            if (block.compareAndSet(true, false)) {
                entered.countDown();
                assertTrue(release.await(10, TimeUnit.SECONDS), "等待延期事务提交超时");
            }
            return rowLockAnswer.answer(invocation);
        }).when(customerUserRepository).findRowByIdForUpdate(anyLong());
        return new Block(entered, release);
    }

    private void restoreRowLockDelegate() {
        if (rowLockAnswer != null) {
            doAnswer(rowLockAnswer).when(customerUserRepository)
                    .findRowByIdForUpdate(anyLong());
        }
    }

    private Fixture fixture() {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        userIds.add(founder.id());
        PermissionEvaluator.UserFact employee = users.create(Role.EMPLOYEE);
        userIds.add(employee.id());
        long customerId = ((Number) customers.create(founder, new CustomerDtos.CreateRequest(
                "延期删除并发客户", "ENTERPRISE", null, null, null, null)).get("id")).longValue();
        customerIds.add(customerId);
        return new Fixture(founder, employee, customerId);
    }

    private long count(String sql, Object... args) {
        Long value = jdbc.queryForObject(sql, Long.class, args);
        return value == null ? 0 : value;
    }

    private static int statusOf(Runnable work) {
        try {
            work.run();
            return 200;
        } catch (BusinessException ex) {
            return ex.status();
        }
    }

    private static String placeholders(int count) {
        return String.join(",", Collections.nCopies(count, "?"));
    }

    private record Fixture(PermissionEvaluator.UserFact founder,
                           PermissionEvaluator.UserFact employee,
                           long customerId) {
    }

    private record Block(CountDownLatch entered, CountDownLatch release) {
    }
}
