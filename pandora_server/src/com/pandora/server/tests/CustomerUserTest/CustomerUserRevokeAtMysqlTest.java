package com.pandora.server.tests.CustomerUserTest;

import com.pandora.server.repositories.CustomerUserRepository.CustomerUserRepository;
import com.pandora.server.requests.CustomerDtos;
import com.pandora.server.requests.PageResult;
import com.pandora.server.schema.CustomerUser;
import com.pandora.server.schema.Role;
import com.pandora.server.services.CustomerService;
import com.pandora.server.services.CustomerUserService;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.tests.shared.ModuleTestConfiguration;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.context.annotation.Import;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.annotation.Transactional;

import java.sql.Timestamp;
import java.time.Instant;
import java.util.List;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 收回时间（revoke_at）的边界、三态与名单三态分页回归。
 *
 * <p>边界：不得早于创建时间（等于、过去 1 毫秒、未来均可），到达收回时刻即时
 * 失权（now == revoke_at 已无授权）。三态：NULL 长期有效、更新缺键保持、
 * 显式 NULL 清空且不改写人工撤销。撤销动作只写首次 disabled_at，不删除。
 */
@SpringBootTest
@ActiveProfiles("test")
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
@Transactional
@Import(ModuleTestConfiguration.class)
public class CustomerUserRevokeAtMysqlTest {

    @Autowired CustomerUserService customerUsers;
    @Autowired CustomerService customers;
    @Autowired CustomerUserRepository customerUserRepository;
    @Autowired JdbcTemplate jdbc;
    @Autowired ModuleTestConfiguration.TestUsers users;

    @Test
    @DisplayName("收回时间边界与即时失权")
    void revokeAtBoundariesAndImmediateExpiry() {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        PermissionEvaluator.UserFact employee = users.create(Role.EMPLOYEE);
        long customerId = createCustomer(founder, "边界客户");
        CustomerDtos.CustomerUserView granted = customerUsers.create(founder, customerId,
                new CustomerDtos.CustomerUserCreateRequest(
                        employee.id(), false, false, false, false, null));
        // 落库精度为毫秒：边界一律按毫秒口径构造。
        Instant createdAt = granted.createdAt().truncatedTo(java.time.temporal.ChronoUnit.MILLIS);
        assertNotNull(createdAt);

        // 早于创建时间 1 毫秒：400 且不写。
        CustomerDtos.CustomerUserWrite tooEarly =
                new CustomerDtos.CustomerUserWrite(false, false, false, false);
        tooEarly.setRevokeAt(createdAt.minusMillis(1));
        BusinessException rejected = assertInvalid(() -> customerUsers.update(founder,
                customerId, employee.id(), tooEarly));
        assertEquals(400, rejected.status());
        assertTrue(rejected.fields().containsKey("revokeAt"));
        assertNull(dbRevokeAt(customerId, employee.id()));

        // 等于创建时间可保存；到达收回时刻即已到期。
        CustomerDtos.CustomerUserWrite atCreation =
                new CustomerDtos.CustomerUserWrite(false, false, false, false);
        atCreation.setRevokeAt(createdAt);
        CustomerDtos.CustomerUserView due = customerUsers.update(founder, customerId,
                employee.id(), atCreation);
        assertEquals(createdAt, due.revokeAt());
        assertEquals(0, customerUsers.page(founder, customerId, 0, 20, false).total(),
                "now >= revoke_at 即无授权");
        assertEquals(403, statusOf(() -> customers.get(employee, customerId)));

        // 谓词语义：now == revoke_at 失效，往前 1 毫秒仍有效。
        CustomerUser row = customerUserRepository
                .findByCustomerIdAndUserId(customerId, employee.id()).orElseThrow();
        assertFalse(row.isActiveAt(row.getRevokeAt()));
        assertTrue(row.isActiveAt(row.getRevokeAt().minusMillis(1)));

        // 未来 1 毫秒仍可保存；到期前有效。
        CustomerDtos.CustomerUserWrite futureEdge =
                new CustomerDtos.CustomerUserWrite(false, false, false, false);
        futureEdge.setRevokeAt(createdAt.plusMillis(1));
        customerUsers.update(founder, customerId, employee.id(), futureEdge);
        assertEquals(createdAt.plusMillis(1), dbRevokeAt(customerId, employee.id()));
    }

    @Test
    @DisplayName("NULL 长期有效与显式清空")
    void nullMeansIndefiniteAndExplicitNullClears() {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        PermissionEvaluator.UserFact employee = users.create(Role.EMPLOYEE);
        long customerId = createCustomer(founder, "长期客户");
        long relationId = customerUsers.create(founder, customerId,
                new CustomerDtos.CustomerUserCreateRequest(
                        employee.id(), false, false, false, false, null)).id();

        // NULL：长期有效。
        assertNull(dbRevokeAt(customerId, employee.id()));
        assertEquals(1, customerUsers.page(founder, customerId, 0, 20, false).total());

        // 更新缺键：保持 NULL。
        customerUsers.update(founder, customerId, employee.id(),
                new CustomerDtos.CustomerUserWrite(true, false, false, false));
        assertNull(dbRevokeAt(customerId, employee.id()));

        // 设置未来值后再显式清空：回到长期有效。
        CustomerDtos.CustomerUserWrite schedule =
                new CustomerDtos.CustomerUserWrite(false, false, false, false);
        schedule.setRevokeAt(Instant.now().plusSeconds(86400));
        customerUsers.update(founder, customerId, employee.id(), schedule);
        assertNotNull(dbRevokeAt(customerId, employee.id()));
        CustomerDtos.CustomerUserWrite clear =
                new CustomerDtos.CustomerUserWrite(false, false, false, false);
        clear.setRevokeAt(null);
        customerUsers.update(founder, customerId, employee.id(), clear);
        assertNull(dbRevokeAt(customerId, employee.id()));
        assertNull(dbDisabledAt(customerId, employee.id()));

        // 已人工撤销行显式清空收回时间后仍撤销：清空不恢复 disabled_at，也不删除。
        customerUsers.remove(founder, customerId, employee.id());
        Timestamp firstDisabled = dbDisabledAt(customerId, employee.id());
        customerUsers.update(founder, customerId, employee.id(), clear);
        assertNull(dbRevokeAt(customerId, employee.id()));
        assertEquals(firstDisabled, dbDisabledAt(customerId, employee.id()));
        assertEquals(1, jdbc.queryForObject(
                "select count(*) from customer_user where id=?", Long.class, relationId));
    }

    @Test
    @DisplayName("人工撤销动作不删除且重复撤销保持首次时刻")
    void manualRevokeOnlyWritesDisabledAt() {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        PermissionEvaluator.UserFact employee = users.create(Role.EMPLOYEE);
        long customerId = createCustomer(founder, "撤销客户");
        long relationId = customerUsers.create(founder, customerId,
                new CustomerDtos.CustomerUserCreateRequest(
                        employee.id(), false, false, false, false, null)).id();

        // 撤销只写首次 disabled_at；revoke_at 为空的行继续保留。
        customerUsers.remove(founder, customerId, employee.id());
        Timestamp firstDisabled = dbDisabledAt(customerId, employee.id());
        assertNotNull(firstDisabled);
        assertNull(dbRevokeAt(customerId, employee.id()));
        assertEquals(1, jdbc.queryForObject(
                "select count(*) from customer_user where id=?", Long.class, relationId));

        // 重复撤销不覆盖首次时刻。
        customerUsers.remove(founder, customerId, employee.id());
        assertEquals(firstDisabled, dbDisabledAt(customerId, employee.id()));

        // 收回时间未到期的行同样只撤销不删除。
        customerUsers.regrant(founder, customerId, employee.id(),
                new CustomerDtos.CustomerUserWrite(false, false, false, false));
        CustomerDtos.CustomerUserWrite schedule =
                new CustomerDtos.CustomerUserWrite(false, false, false, false);
        schedule.setRevokeAt(Instant.now().plusSeconds(86400));
        customerUsers.update(founder, customerId, employee.id(), schedule);
        customerUsers.remove(founder, customerId, employee.id());
        assertEquals(1, jdbc.queryForObject(
                "select count(*) from customer_user where id=?", Long.class, relationId));
        assertNotNull(dbDisabledAt(customerId, employee.id()));
        assertNotNull(dbRevokeAt(customerId, employee.id()));
    }

    @Test
    @DisplayName("创建重复 409 与更新缺失 404")
    void duplicateCreateConflictsAndMissingUpdateNotFound() {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        PermissionEvaluator.UserFact admin = users.create(Role.ADMIN);
        PermissionEvaluator.UserFact employee = users.create(Role.EMPLOYEE);
        long customerId = createCustomer(founder, "重复缺失客户");

        // 有效行存在：创建 409。
        customerUsers.create(founder, customerId, new CustomerDtos.CustomerUserCreateRequest(
                employee.id(), false, false, false, false, null));
        assertEquals(409, statusOf(() -> customerUsers.create(founder, customerId,
                new CustomerDtos.CustomerUserCreateRequest(
                        employee.id(), true, false, false, false, null))));
        assertEquals(1, jdbc.queryForObject(
                "select count(*) from customer_user where customer_id=? and user_id=?",
                Long.class, customerId, employee.id()));

        // 已人工撤销的行仍存在：创建同样 409，恢复只能走重授。
        customerUsers.remove(founder, customerId, employee.id());
        assertEquals(409, statusOf(() -> customerUsers.create(founder, customerId,
                new CustomerDtos.CustomerUserCreateRequest(
                        employee.id(), false, false, false, false, null))));

        // 从未创建过的对：更新 404，不插入。
        assertEquals(404, statusOf(() -> customerUsers.update(founder, customerId,
                admin.id(), new CustomerDtos.CustomerUserWrite(true, false, false, false))));
        assertEquals(0, jdbc.queryForObject(
                "select count(*) from customer_user where customer_id=? and user_id=?",
                Long.class, customerId, admin.id()));

        // 更新已撤销行不清 disabled_at。
        CustomerDtos.CustomerUserWrite edit =
                new CustomerDtos.CustomerUserWrite(true, true, true, true);
        customerUsers.update(founder, customerId, employee.id(), edit);
        assertNotNull(dbDisabledAt(customerId, employee.id()));
    }

    @Test
    @DisplayName("重授时收回时间已过：未给未来值或 NULL 返回 409")
    void regrantWithExpiredRevokeAtRequiresFutureOrNull() {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        PermissionEvaluator.UserFact employee = users.create(Role.EMPLOYEE);
        long customerId = createCustomer(founder, "重授过期客户");
        long relationId = customerUsers.create(founder, customerId,
                new CustomerDtos.CustomerUserCreateRequest(
                        employee.id(), false, false, false, false, null)).id();

        // 构造 revoke_at == created_at 的已过期现存行。
        Instant createdAt = customerUserRepository.findById((long) relationId).orElseThrow()
                .getCreatedAt();
        CustomerDtos.CustomerUserWrite expireNow =
                new CustomerDtos.CustomerUserWrite(false, false, false, false);
        expireNow.setRevokeAt(createdAt);
        customerUsers.update(founder, customerId, employee.id(), expireNow);

        // 缺键重授：requested=已过期原值 → 409，行未变化。
        assertEquals(409, statusOf(() -> customerUsers.regrant(founder, customerId,
                employee.id(), new CustomerDtos.CustomerUserWrite(true, false, false, false))));
        assertFalse(customerUserRepository.findById((long) relationId).orElseThrow()
                .isCanViewContact());
        assertNotNull(dbRevokeAt(customerId, employee.id()));

        // 显式 NULL 重授：清空收回时间后成功，仍为同一行且立即有效。
        CustomerDtos.CustomerUserWrite indefinite =
                new CustomerDtos.CustomerUserWrite(true, false, false, false);
        indefinite.setRevokeAt(null);
        CustomerDtos.CustomerUserView regranted = customerUsers.regrant(founder, customerId,
                employee.id(), indefinite);
        assertEquals(relationId, regranted.id());
        assertTrue(regranted.active());
        assertNull(dbRevokeAt(customerId, employee.id()));

        // 未来时间重授同样成功。
        CustomerDtos.CustomerUserWrite future =
                new CustomerDtos.CustomerUserWrite(false, true, false, false);
        future.setRevokeAt(Instant.now().plusSeconds(86400));
        CustomerDtos.CustomerUserView rescheduled = customerUsers.regrant(founder, customerId,
                employee.id(), future);
        assertEquals(relationId, rescheduled.id());
        assertTrue(rescheduled.active());
        assertNotNull(dbRevokeAt(customerId, employee.id()));

        // 已撤销且收回时刻已过的行：缺键重授 409 且不清 disabled_at；显式 NULL 成功恢复。
        customerUsers.remove(founder, customerId, employee.id());
        CustomerDtos.CustomerUserWrite past = new CustomerDtos.CustomerUserWrite(
                false, false, false, false);
        // 收回时间不得早于创建时间：用 created_at 本身构造已过期值。
        past.setRevokeAt(customerUserRepository.findById(relationId).orElseThrow()
                .getCreatedAt().truncatedTo(java.time.temporal.ChronoUnit.MILLIS));
        customerUsers.update(founder, customerId, employee.id(), past);
        Timestamp disabledAt = dbDisabledAt(customerId, employee.id());
        assertEquals(409, statusOf(() -> customerUsers.regrant(founder, customerId,
                employee.id(), new CustomerDtos.CustomerUserWrite(false, false, false, false))));
        assertEquals(disabledAt, dbDisabledAt(customerId, employee.id()));
        CustomerDtos.CustomerUserWrite restore = new CustomerDtos.CustomerUserWrite(
                true, false, false, false);
        restore.setRevokeAt(null);
        CustomerDtos.CustomerUserView recovered = customerUsers.regrant(founder, customerId,
                employee.id(), restore);
        assertEquals(relationId, recovered.id());
        assertTrue(recovered.active());
        assertNull(dbDisabledAt(customerId, employee.id()));
    }

    @Test
    @DisplayName("有效、撤销与到期待清理三态分页")
    void pageDistinguishesActiveRevokedAndExpired() {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        PermissionEvaluator.UserFact activeUser = users.create(Role.EMPLOYEE);
        PermissionEvaluator.UserFact revokedUser = users.create(Role.EMPLOYEE);
        PermissionEvaluator.UserFact expiredUser = users.create(Role.EMPLOYEE);
        long customerId = createCustomer(founder, "三态名单客户");

        customerUsers.create(founder, customerId, new CustomerDtos.CustomerUserCreateRequest(
                activeUser.id(), false, false, false, false, null));
        customerUsers.create(founder, customerId, new CustomerDtos.CustomerUserCreateRequest(
                revokedUser.id(), false, false, false, false, null));
        customerUsers.remove(founder, customerId, revokedUser.id());
        customerUsers.create(founder, customerId, new CustomerDtos.CustomerUserCreateRequest(
                expiredUser.id(), false, false, false, false, null));
        // 构造到期待清理行：revoke_at 等于 created_at。
        CustomerUser expiredRow = customerUserRepository
                .findByCustomerIdAndUserId(customerId, expiredUser.id()).orElseThrow();
        CustomerDtos.CustomerUserWrite expireNow = new CustomerDtos.CustomerUserWrite(
                false, false, false, false);
        expireNow.setRevokeAt(expiredRow.getCreatedAt());
        customerUsers.update(founder, customerId, expiredUser.id(), expireNow);

        // 默认名单只含有效行。
        PageResult<CustomerDtos.CustomerUserView> activeOnly =
                customerUsers.page(founder, customerId, 0, 20, false);
        assertEquals(1, activeOnly.total());
        assertEquals(activeUser.id(), activeOnly.items().get(0).userId());

        // includeInactive=true 返回三态并携带 active/disabledAt/revokeAt。
        PageResult<CustomerDtos.CustomerUserView> all =
                customerUsers.page(founder, customerId, 0, 20, true);
        assertEquals(3, all.total());
        List<CustomerDtos.CustomerUserView> items = all.items();
        for (CustomerDtos.CustomerUserView item : items) {
            if (item.userId() == activeUser.id()) {
                assertTrue(item.active());
                assertNull(item.disabledAt());
                assertNull(item.revokeAt());
            } else if (item.userId() == revokedUser.id()) {
                assertFalse(item.active());
                assertNotNull(item.disabledAt());
                assertNull(item.revokeAt());
            } else {
                assertFalse(item.active());
                assertNull(item.disabledAt(), "到期行 disabled_at 保持为空");
                assertNotNull(item.revokeAt());
            }
        }
        // 按 userId ASC、id ASC 稳定排序。
        assertTrue(items.get(0).userId() < items.get(1).userId()
                && items.get(1).userId() < items.get(2).userId());
    }

    @Test
    @DisplayName("已到期未清理行的 DELETE 幂等：不写撤销事实、无新成功撤销审计且仍可被清理")
    void deleteOnExpiredRowIsIdempotentAndRowRemainsCleanable() {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        PermissionEvaluator.UserFact employee = users.create(Role.EMPLOYEE);
        long customerId = createCustomer(founder, "到期幂等客户");
        long relationId = customerUsers.create(founder, customerId,
                new CustomerDtos.CustomerUserCreateRequest(
                        employee.id(), false, false, false, false, null)).id();

        // 构造已到期且 disabled_at 为空的行：revoke_at = created_at。
        Instant createdAt = customerUserRepository.findById(relationId).orElseThrow()
                .getCreatedAt().truncatedTo(java.time.temporal.ChronoUnit.MILLIS);
        CustomerDtos.CustomerUserWrite expireNow = new CustomerDtos.CustomerUserWrite(
                false, false, false, false);
        expireNow.setRevokeAt(createdAt);
        customerUsers.update(founder, customerId, employee.id(), expireNow);
        assertNull(dbDisabledAt(customerId, employee.id()));
        long revokeAuditsBefore = jdbc.queryForObject(
                "select count(*) from business_audit_log "
                        + "where action_code='CUSTOMER_USER_REMOVE' and target_id=? "
                        + "and success=true", Long.class, relationId);

        // 已到期未清理行上 DELETE：幂等无操作，行保留、disabled_at 不变、无新成功撤销审计。
        customerUsers.remove(founder, customerId, employee.id());
        assertEquals(1, jdbc.queryForObject(
                "select count(*) from customer_user where id=?", Long.class, relationId),
                "到期行只能由自动清理删除，人工 DELETE 不得改写或移除");
        assertNull(dbDisabledAt(customerId, employee.id()));
        assertEquals(revokeAuditsBefore, jdbc.queryForObject(
                "select count(*) from business_audit_log "
                        + "where action_code='CUSTOMER_USER_REMOVE' and target_id=? "
                        + "and success=true", Long.class, relationId));

        // 该行之后仍可被自动清理按窄条件删除。
        assertEquals(1, customerUserRepository.deleteExpiredById(relationId, Instant.now()));
        assertEquals(0, jdbc.queryForObject(
                "select count(*) from customer_user where id=?", Long.class, relationId));
    }

    private Instant dbRevokeAt(long customerId, long userId) {
        Timestamp value = jdbc.queryForObject(
                "select revoke_at from customer_user where customer_id=? and user_id=?",
                Timestamp.class, customerId, userId);
        return value == null ? null : value.toInstant();
    }

    private Timestamp dbDisabledAt(long customerId, long userId) {
        return jdbc.queryForObject(
                "select disabled_at from customer_user where customer_id=? and user_id=?",
                Timestamp.class, customerId, userId);
    }

    private long createCustomer(PermissionEvaluator.UserFact founder, String name) {
        return ((Number) customers.create(founder, new CustomerDtos.CreateRequest(
                name, "ENTERPRISE", null, null, null, null)).get("id")).longValue();
    }

    private static int statusOf(Runnable work) {
        try {
            work.run();
            return 200;
        } catch (BusinessException ex) {
            return ex.status();
        }
    }

    private static BusinessException assertInvalid(Runnable work) {
        try {
            work.run();
            throw new AssertionError("应拒绝该请求");
        } catch (BusinessException ex) {
            return ex;
        }
    }
}
