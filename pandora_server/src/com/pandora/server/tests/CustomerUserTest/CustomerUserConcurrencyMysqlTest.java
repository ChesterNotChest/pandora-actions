package com.pandora.server.tests.CustomerUserTest;

import com.pandora.server.repositories.CustomerRepository.CustomerRepository;
import com.pandora.server.requests.CustomerDtos;
import com.pandora.server.schema.Role;
import com.pandora.server.services.CustomerService;
import com.pandora.server.services.CustomerUserService;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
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

import java.sql.Timestamp;
import java.util.Collections;
import java.util.HashSet;
import java.util.Map;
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
 * 客户授权人工收回的真实 MySQL 锁后当前读回归。
 *
 * <p>收回线程先通过权限矩阵并停在 customer 锁之前；另一事务在此期间新建/编辑并
 * 提交。收回随后必须看到当前行并物理删除它，不能按等待前的 RR 快照直接幂等返回。
 */
@SpringBootTest
@ActiveProfiles("test")
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
@Import(ModuleTestConfiguration.class)
public class CustomerUserConcurrencyMysqlTest {

    @Autowired CustomerUserService customerUsers;
    @Autowired CustomerService customers;
    @Autowired JdbcTemplate jdbc;
    @Autowired ModuleTestConfiguration.TestUsers users;

    @MockitoSpyBean CustomerRepository customerRepository;

    private final Set<Long> userIds = new HashSet<>();
    private final Set<Long> customerIds = new HashSet<>();
    private Answer<?> customerRepositoryAnswer;

    @BeforeEach
    void captureSpy() {
        assertNotNull(mockingDetails(customerRepository).getMockCreationSettings(),
                "customerRepository 必须是 Mockito spy");
        customerRepositoryAnswer = mockingDetails(customerRepository)
                .getMockCreationSettings().getDefaultAnswer();
        restoreLockDelegate();
    }

    @AfterEach
    void cleanup() {
        restoreLockDelegate();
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
    @DisplayName("收回等待客户锁时新建授权先提交，收回必须删除新行")
    void removeSeesRelationCreatedWhileWaitingForCustomerLock() throws Exception {
        Fixture fixture = fixture();

        Block block = blockNextCustomerLock();
        ExecutorService pool = Executors.newSingleThreadExecutor();
        try {
            Future<Throwable> remove = pool.submit(() -> {
                try {
                    customerUsers.remove(fixture.founder(), fixture.customerId(),
                            fixture.employee().id());
                    return null;
                } catch (Throwable failure) {
                    return failure;
                }
            });
            assertTrue(block.entered().await(10, TimeUnit.SECONDS),
                    "收回应停在 customer 锁之前");

            // 等待期间另一事务新建授权并提交。
            customerUsers.create(fixture.founder(), fixture.customerId(),
                    new CustomerDtos.CustomerUserCreateRequest(
                            fixture.employee().id(), true, false, false, false, null));
            Map<String, Object> created = relation(fixture.customerId(), fixture.employee().id());
            long relationId = ((Number) created.get("id")).longValue();

            block.release().countDown();
            Throwable failure = remove.get(20, TimeUnit.SECONDS);
            assertNull(failure, "收回应成功完成");

            // 收回必须作用于等待期间新建的当前行：组合窄删除物理移除。
            assertEquals(0, count("select count(*) from customer_user where customer_id=? and user_id=?",
                    fixture.customerId(), fixture.employee().id()));
        } finally {
            block.release().countDown();
            pool.shutdownNow();
        }
    }

    @Test
    @Timeout(60)
    @DisplayName("收回等待客户锁时编辑先提交，收回必须删除编辑后的当前行")
    void removeSeesUpdateCommittedWhileWaitingForCustomerLock() throws Exception {
        Fixture fixture = fixture();
        long relationId = customerUsers.create(fixture.founder(), fixture.customerId(),
                new CustomerDtos.CustomerUserCreateRequest(
                        fixture.employee().id(), false, false, false, false, null)).id();

        Block block = blockNextCustomerLock();
        ExecutorService pool = Executors.newSingleThreadExecutor();
        try {
            Future<Throwable> remove = pool.submit(() -> {
                try {
                    customerUsers.remove(fixture.founder(), fixture.customerId(),
                            fixture.employee().id());
                    return null;
                } catch (Throwable failure) {
                    return failure;
                }
            });
            assertTrue(block.entered().await(10, TimeUnit.SECONDS),
                    "收回应停在 customer 锁之前");

            customerUsers.update(fixture.founder(), fixture.customerId(),
                    fixture.employee().id(),
                    new CustomerDtos.CustomerUserWrite(true, true, false, false));

            block.release().countDown();
            Throwable failure = remove.get(20, TimeUnit.SECONDS);
            assertNull(failure, "收回应成功完成");

            assertEquals(0, count("select count(*) from customer_user where customer_id=? and user_id=?",
                    fixture.customerId(), fixture.employee().id()),
                    "收回必须删除等待期间编辑后的当前行");
        } finally {
            block.release().countDown();
            pool.shutdownNow();
        }
    }

    @Test
    @Timeout(60)
    @DisplayName("并发提交同一客户用户串行复用同一行且均按编辑生效")
    void concurrentGrantsSerializeOnCustomerLockAndReuseSameRow() throws Exception {        Fixture fixture = fixture();
        long relationId = customerUsers.create(fixture.founder(), fixture.customerId(),
                new CustomerDtos.CustomerUserCreateRequest(
                        fixture.employee().id(), false, false, false, false, null)).id();
        Timestamp createdAt = jdbc.queryForObject(
                "select created_at from customer_user where id=?", Timestamp.class, relationId);

        // 第二个请求先停在 customer 锁之前；第一个请求在此期间提交新开关与收回时间。
        Block block = blockNextCustomerLock();
        ExecutorService pool = Executors.newSingleThreadExecutor();
        java.time.Instant scheduled = java.time.Instant.now().plusSeconds(3600);
        try {
            Future<Throwable> second = pool.submit(() -> {
                try {
                    // 已分配只能编辑：第二个请求是同一行的更新，不碰收回时间。
                    customerUsers.update(fixture.founder(), fixture.customerId(),
                            fixture.employee().id(),
                            new CustomerDtos.CustomerUserWrite(false, false, false, true));
                    return null;
                } catch (Throwable failure) {
                    return failure;
                }
            });
            assertTrue(block.entered().await(10, TimeUnit.SECONDS),
                    "第二个请求应停在 customer 锁之前");

            CustomerDtos.CustomerUserWrite firstEdit =
                    new CustomerDtos.CustomerUserWrite(true, false, false, false);
            firstEdit.setRevokeAt(scheduled);
            customerUsers.update(fixture.founder(), fixture.customerId(),
                    fixture.employee().id(), firstEdit);

            block.release().countDown();
            Throwable failure = second.get(20, TimeUnit.SECONDS);
            assertNull(failure, "第二个请求应成功完成，按编辑复用同一行");

            Map<String, Object> after = relation(fixture.customerId(), fixture.employee().id());
            assertEquals(relationId, ((Number) after.get("id")).longValue(),
                    "并发提交必须复用同一关系行");
            assertEquals(createdAt, jdbc.queryForObject(
                    "select created_at from customer_user where id=?", Timestamp.class,
                    relationId));
            assertEquals(1, count("select count(*) from customer_user where customer_id=? and user_id=?",
                    fixture.customerId(), fixture.employee().id()));
            java.sql.Timestamp revokeAt = jdbc.queryForObject(
                    "select revoke_at from customer_user where id=?", Timestamp.class, relationId);
            assertNotNull(revokeAt, "最后一个提交的收回时间必须生效");
        } finally {
            block.release().countDown();
            pool.shutdownNow();
        }
    }

    private Fixture fixture() {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        userIds.add(founder.id());
        PermissionEvaluator.UserFact employee = users.create(Role.EMPLOYEE);
        userIds.add(employee.id());
        long customerId = ((Number) customers.create(founder, new CustomerDtos.CreateRequest(
                "并发授权客户", "ENTERPRISE", null, null, null, null)).get("id")).longValue();
        customerIds.add(customerId);
        return new Fixture(founder, employee, customerId);
    }

    private Block blockNextCustomerLock() {
        CountDownLatch entered = new CountDownLatch(1);
        CountDownLatch release = new CountDownLatch(1);
        AtomicBoolean block = new AtomicBoolean(true);
        doAnswer(invocation -> {
            if (block.compareAndSet(true, false)) {
                entered.countDown();
                assertTrue(release.await(10, TimeUnit.SECONDS), "等待另一事务提交超时");
            }
            return customerRepositoryAnswer.answer(invocation);
        }).when(customerRepository).lockById(anyLong());
        return new Block(entered, release);
    }

    private void restoreLockDelegate() {
        if (customerRepositoryAnswer != null) {
            doAnswer(customerRepositoryAnswer).when(customerRepository).lockById(anyLong());
        }
    }

    private Map<String, Object> relation(long customerId, long userId) {
        return jdbc.queryForMap("select id, revoke_at from customer_user"
                + " where customer_id=? and user_id=?", customerId, userId);
    }

    private long count(String sql, Object... args) {
        Long value = jdbc.queryForObject(sql, Long.class, args);
        return value == null ? 0 : value;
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
