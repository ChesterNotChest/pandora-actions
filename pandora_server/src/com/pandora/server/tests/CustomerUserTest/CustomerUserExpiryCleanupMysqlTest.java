package com.pandora.server.tests.CustomerUserTest;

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
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.Timeout;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.context.annotation.Import;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;

import java.time.Instant;
import java.util.HashSet;
import java.util.Set;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 客户授权到期自动销毁的真实 MySQL 回归。
 *
 * <p>清理服务每行独立新事务（REQUIRES_NEW），本测试不开启整体事务，
 * 用 @AfterEach 手工清理，保证服务事务能看到已提交的关系行。
 * 类级 batch-size=2、max-pages=1 收紧批次：同时覆盖有界批量与游标推进。
 */
@SpringBootTest(properties = {
        "pandora.customer-user.expiry-cleanup-batch-size=2",
        "pandora.customer-user.expiry-cleanup-max-pages=1"})
@ActiveProfiles("test")
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
@Import(ModuleTestConfiguration.class)
public class CustomerUserExpiryCleanupMysqlTest {

    @Autowired CustomerUserExpiryCleanupService cleanup;
    @Autowired CustomerUserService customerUsers;
    @Autowired CustomerService customers;
    @Autowired JdbcTemplate jdbc;
    @Autowired ModuleTestConfiguration.TestUsers users;
    @Autowired org.springframework.transaction.PlatformTransactionManager transactionManager;

    private final Set<Long> userIds = new HashSet<>();
    private final Set<Long> customerIds = new HashSet<>();

    @AfterEach
    void cleanup() {
        TestDatabaseFixtures.requireIsolatedDatabase(jdbc);
        if (!customerIds.isEmpty()) {
            Object[] ids = customerIds.toArray();
            String in = placeholders(ids.length);
            jdbc.update("delete from customer_user where customer_id in (" + in + ")", ids);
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
    @DisplayName("到期一律删除含已撤销行且不写审计")
    void expiredRowsDestroyedIncludingDisabledWithoutAudit() {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        userIds.add(founder.id());
        PermissionEvaluator.UserFact expiredUser = users.create(Role.EMPLOYEE);
        userIds.add(expiredUser.id());
        PermissionEvaluator.UserFact revokedUser = users.create(Role.EMPLOYEE);
        userIds.add(revokedUser.id());
        PermissionEvaluator.UserFact futureUser = users.create(Role.EMPLOYEE);
        userIds.add(futureUser.id());
        long customerId = createCustomer(founder);

        Instant now = Instant.now();
        // 有效且已到期：清理物理删除。收回时间不得早于创建时间，
        // 已到期行用 revoke_at = created_at 构造（下一毫秒即到期）。
        long expiredId = createExpired(founder, customerId, expiredUser.id(), true);
        // 已人工撤销且收回时间同样已过：一律删除，不设永久保留例外。
        // 夹具顺序必须先撤销写 disabled_at、再安排到期：到期后 remove 已幂等，
        // 不能靠“先过期后撤销”构造该状态。
        long revokedId = createExpiredAfterRevoke(founder, customerId, revokedUser.id(), false);
        // 未到期：保留。
        long futureId = create(founder, customerId, futureUser.id(),
                false, now.plusSeconds(86400));

        int destroyed = cleanup.runOnce();
        assertEquals(2, destroyed, "本轮销毁两条到期关系（含已撤销行）");
        assertEquals(0, count("select count(*) from customer_user where id=?", expiredId));
        assertEquals(0, count("select count(*) from customer_user where id=?", revokedId));
        assertEquals(1, count("select count(*) from customer_user where id=?", futureId));
        assertEquals(1, customerUsers.page(founder, customerId, 0, 20, false).total());

        // 自动到期是系统清理：不写任何 CUSTOMER_USER_EXPIRE 审计。
        assertEquals(0, count("select count(*) from business_audit_log "
                + "where action_code='CUSTOMER_USER_EXPIRE'"));

        // 被销毁者本人不再可见该客户；未到期者仍可见。
        assertEquals(403, statusOf(() -> customers.get(expiredUser, customerId)));
        assertEquals(200, statusOf(() -> customers.get(futureUser, customerId)));

        // 删除后重新授权是新的创建，不复用旧 id。
        var recreated = customerUsers.create(founder, customerId,
                new CustomerDtos.CustomerUserCreateRequest(
                        expiredUser.id(), true, false, false, false, null));
        assertNotEquals(expiredId, recreated.id());
        assertTrue(recreated.active());
    }

    @Test
    @Timeout(60)
    @DisplayName("有界批量下游标推进分轮处理且失败行不阻塞其后到期行")
    void boundedBatchAdvancesCursorAcrossRounds() {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        userIds.add(founder.id());
        PermissionEvaluator.UserFact first = users.create(Role.EMPLOYEE);
        userIds.add(first.id());
        PermissionEvaluator.UserFact second = users.create(Role.EMPLOYEE);
        userIds.add(second.id());
        PermissionEvaluator.UserFact third = users.create(Role.EMPLOYEE);
        userIds.add(third.id());
        long customerId = createCustomer(founder);

        Instant now = Instant.now();
        long firstId = createExpired(founder, customerId, first.id(), false);
        long secondId = createExpired(founder, customerId, second.id(), false);
        long thirdId = createExpired(founder, customerId, third.id(), false);

        // batch-size=2、max-pages=1：首轮只处理一个批次（前两行），游标停在其后。
        assertEquals(2, cleanup.runOnce());
        assertEquals(0, count("select count(*) from customer_user where id=?", firstId));
        assertEquals(0, count("select count(*) from customer_user where id=?", secondId));
        assertEquals(1, count("select count(*) from customer_user where id=?", thirdId));

        // 第二轮从游标越过处继续，销毁剩余到期行后重置游标。
        assertEquals(1, cleanup.runOnce());
        assertEquals(0, count("select count(*) from customer_user where id=?", thirdId));
        assertEquals(0, customerUsers.page(founder, customerId, 0, 20, false).total());

        // 游标已重置：再来一轮从开头重扫，全部行已删除则无事可做。
        assertEquals(0, cleanup.runOnce());

        // 单行销毁判定复核当前事实：不存在的 id 幂等返回 0；未到期行返回 0 且保留。
        // 锁行查询需要活动事务：与生产路径一致，用 REQUIRES_NEW 模板执行。
        org.springframework.transaction.support.TransactionTemplate singleRowTx =
                new org.springframework.transaction.support.TransactionTemplate(transactionManager);
        singleRowTx.setPropagationBehavior(
                org.springframework.transaction.TransactionDefinition.PROPAGATION_REQUIRES_NEW);
        int missing = singleRowTx.execute(status ->
                cleanup.destroyIfExpired(Long.MAX_VALUE - 7, Instant.now()));
        assertEquals(0, missing);
        var kept = customerUsers.create(founder, customerId,
                new CustomerDtos.CustomerUserCreateRequest(
                        first.id(), false, false, false, false,
                        Instant.now().plusSeconds(86400)));
        int keptResult = singleRowTx.execute(status ->
                cleanup.destroyIfExpired(kept.id(), Instant.now()));
        assertEquals(0, keptResult);
        assertEquals(1, count("select count(*) from customer_user where id=?", kept.id()));
    }

    /** 创建后把 revoke_at 设为 created_at：下一毫秒即到期，等待清理。 */
    private long createExpired(PermissionEvaluator.UserFact founder, long customerId,
                               long userId, boolean canViewContact) {
        long id = customerUsers.create(founder, customerId, new CustomerDtos.CustomerUserCreateRequest(
                userId, canViewContact, false, false, false, null)).id();
        expireNow(founder, customerId, userId, id);
        return id;
    }

    /** 先撤销写首次 disabled_at，再安排到期：真正构造“已人工撤销且到期”的夹具行。 */
    private long createExpiredAfterRevoke(PermissionEvaluator.UserFact founder, long customerId,
                                          long userId, boolean canViewContact) {
        long id = customerUsers.create(founder, customerId, new CustomerDtos.CustomerUserCreateRequest(
                userId, canViewContact, false, false, false, null)).id();
        customerUsers.remove(founder, customerId, userId);
        expireNow(founder, customerId, userId, id);
        return id;
    }

    private void expireNow(PermissionEvaluator.UserFact founder, long customerId,
                           long userId, long id) {
        Instant createdAt = jdbc.queryForObject(
                "select created_at from customer_user where id=?", java.sql.Timestamp.class, id)
                .toInstant();
        CustomerDtos.CustomerUserWrite edit =
                new CustomerDtos.CustomerUserWrite(false, false, false, false);
        edit.setRevokeAt(createdAt);
        customerUsers.update(founder, customerId, userId, edit);
    }

    private long create(PermissionEvaluator.UserFact founder, long customerId, long userId,
                        boolean canViewContact, Instant revokeAt) {
        return customerUsers.create(founder, customerId, new CustomerDtos.CustomerUserCreateRequest(
                userId, canViewContact, false, false, false, revokeAt)).id();
    }

    private long createCustomer(PermissionEvaluator.UserFact founder) {
        return ((Number) customers.create(founder, new CustomerDtos.CreateRequest(
                "到期销毁客户", "ENTERPRISE", null, null, null, null)).get("id")).longValue();
    }

    private static int statusOf(Runnable work) {
        try {
            work.run();
            return 200;
        } catch (BusinessException ex) {
            return ex.status();
        }
    }

    private long count(String sql, Object... args) {
        Long value = jdbc.queryForObject(sql, Long.class, args);
        return value == null ? 0 : value;
    }

    private static String placeholders(int count) {
        return String.join(",", java.util.Collections.nCopies(count, "?"));
    }
}
