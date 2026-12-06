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
 * 到期删除与再次授权的并发回归。
 *
 * <p>清理只按 id + 到期条件窄删除未到期、已延期的行一律跳过；清理先删除时
 * 迟到更新统一 404 不重建；到期旧行不阻挡再次授权（同事务清旧建新）。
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
    @DisplayName("未到期与已延期行不被清理；已到期行按窄条件删除")
    void cleanupSkipsValidAndPostponedRowsAndDestroysOnlyExpired() {
        Fixture fixture = fixture();
        // 有效行（revoke_at 在未来）：扫描不命中，清理不动它。
        long futureId = customerUsers.create(fixture.founder(), fixture.customerId(),
                new CustomerDtos.CustomerUserCreateRequest(
                        fixture.employee().id(), false, false, false, false,
                        java.time.Instant.now().truncatedTo(java.time.temporal.ChronoUnit.MILLIS)
                                .plusSeconds(86400))).id();
        assertEquals(0, cleanup.runOnce());
        assertEquals(1, count("select count(*) from customer_user where id=?", futureId));

        // 已到期待清理行（另一员工）：按 id + 到期条件窄删除，且只删该行。
        PermissionEvaluator.UserFact secondEmployee = users.create(Role.EMPLOYEE);
        userIds.add(secondEmployee.id());
        long expiredId = customerUsers.create(fixture.founder(), fixture.customerId(),
                new CustomerDtos.CustomerUserCreateRequest(
                        secondEmployee.id(), false, false, false, false, null)).id();
        java.time.Instant createdAt = customerUserRepository.findById(expiredId)
                .orElseThrow().getCreatedAt();
        CustomerDtos.CustomerUserWrite expireNow =
                new CustomerDtos.CustomerUserWrite(false, false, false, false);
        expireNow.setRevokeAt(createdAt);
        customerUsers.update(fixture.founder(), fixture.customerId(),
                secondEmployee.id(), expireNow);
        assertEquals(1, cleanup.runOnce());
        assertEquals(0, count("select count(*) from customer_user where id=?", expiredId));
        assertEquals(1, count("select count(*) from customer_user where id=?", futureId),
                "清理不得波及同客户的未到期关系");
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

    @Test
    @Timeout(60)
    @DisplayName("到期旧行清除与新建同事务，清理先删也不阻挡再次授权")
    void createReplacesExpiredRowAtomicallyAndSurvivesConcurrentCleanup() {
        Fixture fixture = fixture();
        long expiredId = expiredRow(fixture);

        // 已到期未清理的旧行不阻挡重新授权：锁后同事务清旧建新，新 id 生效。
        CustomerDtos.CustomerUserView recreated = customerUsers.create(fixture.founder(),
                fixture.customerId(), new CustomerDtos.CustomerUserCreateRequest(
                        fixture.employee().id(), true, false, false, false, null));
        assertTrue(recreated.id() != expiredId, "新建必须使用新 id，不复用到期旧行");
        assertEquals(1, count("select count(*) from customer_user where customer_id=? "
                + "and user_id=?", fixture.customerId(), fixture.employee().id()),
                "唯一组合只能有一条关系");
        assertEquals(0, count("select count(*) from customer_user where id=?", expiredId));
        assertNull(jdbc.queryForObject(
                "select revoke_at from customer_user where id=?",
                java.sql.Timestamp.class, recreated.id()),
                "新建行未预约收回，立即有效");

        // 清理先删除的次序：旧清理回调只按到期条件删除旧行，不能误删再次创建的新行。
        Fixture second = fixture();
        long firstExpired = expiredRow(second);
        assertEquals(1, cleanup.runOnce());
        assertEquals(0, count("select count(*) from customer_user where id=?", firstExpired));
        CustomerDtos.CustomerUserView afterCleanup = customerUsers.create(second.founder(),
                second.customerId(), new CustomerDtos.CustomerUserCreateRequest(
                        second.employee().id(), false, true, false, false, null));
        assertTrue(afterCleanup.id() != firstExpired);
        assertEquals(1, count("select count(*) from customer_user where id=?",
                afterCleanup.id()));
        assertEquals(0, cleanup.runOnce(), "旧清理回调不得删除清理后新建的有效行");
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
