package com.pandora.server.tests.CustomerUserTest;

import com.pandora.server.repositories.CustomerUserRepository.CustomerUserRepository;
import com.pandora.server.requests.CustomerDtos;
import com.pandora.server.requests.PageResult;
import com.pandora.server.schema.CustomerUser;
import com.pandora.server.schema.Role;
import com.pandora.server.services.CustomerMembershipService;
import com.pandora.server.services.CustomerService;
import com.pandora.server.services.CustomerUserService;
import com.pandora.server.services.MembershipService;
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

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 收回时间（revoke_at）的边界与统一物理删除回归。
 *
 * <p>边界：不得早于创建时间（等于、过去 1 毫秒、未来均可），到达收回时刻即时
 * 失权（now == revoke_at 已无授权）。三态请求体：NULL 长期有效、编辑缺键保持、
 * 显式 NULL 清空。人工收回与到期都以物理删除结束关系：人工收回按组合窄删除
 * （含已到期待清理行），重复删除幂等且不新增成功审计；名单只展示有效关系。
 */
@SpringBootTest
@ActiveProfiles("test")
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
@Transactional
@Import(ModuleTestConfiguration.class)
public class CustomerUserRevokeAtMysqlTest {

    @Autowired CustomerUserService customerUsers;
    @Autowired CustomerService customers;
    @Autowired CustomerMembershipService memberships;
    @Autowired MembershipService membershipDefinitions;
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

        // 未来时刻可保存；到期前有效。
        CustomerDtos.CustomerUserWrite futureEdge =
                new CustomerDtos.CustomerUserWrite(false, false, false, false);
        futureEdge.setRevokeAt(createdAt.plusSeconds(60));
        customerUsers.update(founder, customerId, employee.id(), futureEdge);
        assertEquals(createdAt.plusSeconds(60), dbRevokeAt(customerId, employee.id()));

        // 等于创建时间可保存；到达收回时刻即已到期，无需等待后台清理。
        CustomerDtos.CustomerUserWrite atCreation =
                new CustomerDtos.CustomerUserWrite(false, false, false, false);
        atCreation.setRevokeAt(createdAt);
        CustomerDtos.CustomerUserView due = customerUsers.update(founder, customerId,
                employee.id(), atCreation);
        assertEquals(createdAt, due.revokeAt());
        assertEquals(0, customerUsers.page(founder, customerId, 0, 20).total(),
                "now >= revoke_at 即无授权");
        assertEquals(403, statusOf(() -> customers.get(employee, customerId)));

        // 谓词语义：now == revoke_at 失效，往前 1 毫秒仍有效。
        CustomerUser row = customerUserRepository
                .findByCustomerIdAndUserId(customerId, employee.id()).orElseThrow();
        assertFalse(row.isActiveAt(row.getRevokeAt()));
        assertTrue(row.isActiveAt(row.getRevokeAt().minusMillis(1)));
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
        assertEquals(1, customerUsers.page(founder, customerId, 0, 20).total());

        // 更新缺键：保持 NULL。
        customerUsers.update(founder, customerId, employee.id(),
                new CustomerDtos.CustomerUserWrite(true, false, false, false));
        assertNull(dbRevokeAt(customerId, employee.id()));
        assertEquals(1, jdbc.queryForObject(
                "select count(*) from customer_user where id=?", Long.class, relationId));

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
    }

    @Test
    @DisplayName("人工收回立即删除且重复幂等")
    void manualRevokeDeletesImmediatelyAndIsIdempotent() {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        PermissionEvaluator.UserFact employee = users.create(Role.EMPLOYEE);
        long customerId = createCustomer(founder, "撤销客户");
        long relationId = customerUsers.create(founder, customerId,
                new CustomerDtos.CustomerUserCreateRequest(
                        employee.id(), false, false, false, false, null)).id();

        // 人工收回物理删除关系行；客户保持。
        customerUsers.remove(founder, customerId, employee.id());
        assertEquals(0, jdbc.queryForObject(
                "select count(*) from customer_user where id=?", Long.class, relationId));
        assertEquals(1, jdbc.queryForObject(
                "select count(*) from customer where id=?", Long.class, customerId));
        assertEquals(403, statusOf(() -> customers.get(employee, customerId)));

        // 首次删除记录一条成功撤销审计。
        long successAudits = jdbc.queryForObject(
                "select count(*) from business_audit_log "
                        + "where action_code='CUSTOMER_USER_REMOVE' and target_id=? "
                        + "and success=true", Long.class, relationId);
        assertEquals(1, successAudits);

        // 重复删除幂等成功，不新增成功审计。
        customerUsers.remove(founder, customerId, employee.id());
        assertEquals(0, jdbc.queryForObject(
                "select count(*) from customer_user where id=?", Long.class, relationId));
        assertEquals(successAudits, jdbc.queryForObject(
                "select count(*) from business_audit_log "
                        + "where action_code='CUSTOMER_USER_REMOVE' and target_id=? "
                        + "and success=true", Long.class, relationId));
    }

    @Test
    @DisplayName("创建重复与更新缺失")
    void duplicateCreateConflictsAndMissingUpdateNotFound() {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        PermissionEvaluator.UserFact admin = users.create(Role.ADMIN);
        PermissionEvaluator.UserFact employee = users.create(Role.EMPLOYEE);
        long customerId = createCustomer(founder, "重复缺失客户");

        // 有效行存在：创建 409，不插入第二行。
        long relationId = customerUsers.create(founder, customerId,
                new CustomerDtos.CustomerUserCreateRequest(
                        employee.id(), false, false, false, false, null)).id();
        assertEquals(409, statusOf(() -> customerUsers.create(founder, customerId,
                new CustomerDtos.CustomerUserCreateRequest(
                        employee.id(), true, false, false, false, null))));
        assertEquals(1, jdbc.queryForObject(
                "select count(*) from customer_user where customer_id=? and user_id=?",
                Long.class, customerId, employee.id()));

        // 从未创建过的对：更新 404，不插入。
        assertEquals(404, statusOf(() -> customerUsers.update(founder, customerId,
                admin.id(), new CustomerDtos.CustomerUserWrite(true, false, false, false))));
        assertEquals(0, jdbc.queryForObject(
                "select count(*) from customer_user where customer_id=? and user_id=?",
                Long.class, customerId, admin.id()));

        // 已到期未清理的行：编辑统一 404，不能插入或恢复。
        Instant createdAt = customerUserRepository.findById(relationId).orElseThrow()
                .getCreatedAt().truncatedTo(java.time.temporal.ChronoUnit.MILLIS);
        CustomerDtos.CustomerUserWrite expireNow =
                new CustomerDtos.CustomerUserWrite(false, false, false, false);
        expireNow.setRevokeAt(createdAt);
        customerUsers.update(founder, customerId, employee.id(), expireNow);
        assertEquals(404, statusOf(() -> customerUsers.update(founder, customerId,
                employee.id(), new CustomerDtos.CustomerUserWrite(true, false, false, false))));
        assertEquals(1, jdbc.queryForObject(
                "select count(*) from customer_user where id=?", Long.class, relationId),
                "到期行保留至后台清理，编辑不恢复也不删除");
        assertEquals(createdAt, dbRevokeAt(customerId, employee.id()),
                "迟到编辑不得清空期限恢复授权");
    }

    @Test
    @DisplayName("人工收回包含已到期待清理行")
    void manualRevokeDeletesExpiredRowPhysically() {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        PermissionEvaluator.UserFact employee = users.create(Role.EMPLOYEE);
        long customerId = createCustomer(founder, "到期收回客户");
        long relationId = customerUsers.create(founder, customerId,
                new CustomerDtos.CustomerUserCreateRequest(
                        employee.id(), false, false, false, false, null)).id();

        // 构造已到期未清理行：revoke_at = created_at。
        Instant createdAt = customerUserRepository.findById(relationId).orElseThrow()
                .getCreatedAt().truncatedTo(java.time.temporal.ChronoUnit.MILLIS);
        CustomerDtos.CustomerUserWrite expireNow =
                new CustomerDtos.CustomerUserWrite(false, false, false, false);
        expireNow.setRevokeAt(createdAt);
        customerUsers.update(founder, customerId, employee.id(), expireNow);

        // 人工收回删除现存关系，包含已到期待清理行，并记录成功撤销审计。
        customerUsers.remove(founder, customerId, employee.id());
        assertEquals(0, jdbc.queryForObject(
                "select count(*) from customer_user where id=?", Long.class, relationId));
        assertEquals(1, jdbc.queryForObject(
                "select count(*) from business_audit_log "
                        + "where action_code='CUSTOMER_USER_REMOVE' and target_id=? "
                        + "and success=true", Long.class, relationId));

        // 再次授权走新建，生成新 id 与创建时刻。
        CustomerDtos.CustomerUserView recreated = customerUsers.create(founder, customerId,
                new CustomerDtos.CustomerUserCreateRequest(
                        employee.id(), true, false, false, false, null));
        assertTrue(recreated.id() != relationId);
        assertEquals(1, customerUsers.page(founder, customerId, 0, 20).total());
    }

    @Test
    @DisplayName("有效名单只展示有效关系")
    void pageShowsOnlyActiveRelations() {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        PermissionEvaluator.UserFact activeUser = users.create(Role.EMPLOYEE);
        PermissionEvaluator.UserFact removedUser = users.create(Role.EMPLOYEE);
        PermissionEvaluator.UserFact expiredUser = users.create(Role.EMPLOYEE);
        long customerId = createCustomer(founder, "有效名单客户");

        customerUsers.create(founder, customerId, new CustomerDtos.CustomerUserCreateRequest(
                activeUser.id(), false, false, false, false, null));
        customerUsers.create(founder, customerId, new CustomerDtos.CustomerUserCreateRequest(
                removedUser.id(), false, false, false, false, null));
        customerUsers.remove(founder, customerId, removedUser.id());
        customerUsers.create(founder, customerId, new CustomerDtos.CustomerUserCreateRequest(
                expiredUser.id(), false, false, false, false, null));
        // 构造到期待清理行：revoke_at 等于 created_at。
        CustomerUser expiredRow = customerUserRepository
                .findByCustomerIdAndUserId(customerId, expiredUser.id()).orElseThrow();
        CustomerDtos.CustomerUserWrite expireNow = new CustomerDtos.CustomerUserWrite(
                false, false, false, false);
        expireNow.setRevokeAt(expiredRow.getCreatedAt());
        customerUsers.update(founder, customerId, expiredUser.id(), expireNow);

        // 名单只含有效行：人工收回与已到期行即时消失，无历史分组。
        PageResult<CustomerDtos.CustomerUserView> activeOnly =
                customerUsers.page(founder, customerId, 0, 20);
        assertEquals(1, activeOnly.total());
        assertEquals(activeUser.id(), activeOnly.items().get(0).userId());
        assertNull(activeOnly.items().get(0).revokeAt());
    }

    @Test
    @DisplayName("客户目录与详情即时收束")
    void customerDirectoryAndDetailCollapseImmediately() {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        PermissionEvaluator.UserFact employee = users.create(Role.EMPLOYEE);
        long customerId = createCustomer(founder, "目录收束客户");
        customerUsers.create(founder, customerId, new CustomerDtos.CustomerUserCreateRequest(
                employee.id(), false, false, false, false, null));

        // 授权内：目录可见、详情可读。
        assertEquals(1, customers.page(employee, null, 0, 20).total());
        assertEquals(200, statusOf(() -> customers.get(employee, customerId)));

        // 人工收回后：列表、搜索与 total 即时排除，不等待清理。
        customerUsers.remove(founder, customerId, employee.id());
        assertEquals(0, customers.page(employee, null, 0, 20).total());
        assertEquals(0, customers.page(employee, "目录收束", 0, 20).total());
        assertEquals(403, statusOf(() -> customers.get(employee, customerId)));
    }

    @Test
    @DisplayName("会员读取与过期授权")
    void membershipReadRejectsWithoutGrant() {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        PermissionEvaluator.UserFact employee = users.create(Role.EMPLOYEE);
        long customerId = createCustomer(founder, "会员读取客户");
        var definition = createMembership(founder, "会员读取权益");
        customerUsers.create(founder, customerId, new CustomerDtos.CustomerUserCreateRequest(
                employee.id(), false, false, false, true, null));
        memberships.add(founder, customerId, definition.id());

        // 有会员权益授权：可读。
        assertEquals(200, statusOf(() -> memberships.list(employee, customerId, 0, 20)));

        // 收回后按无授权拒绝，不返回会员名称、权益或 total。
        customerUsers.remove(founder, customerId, employee.id());
        assertEquals(403, statusOf(() -> memberships.list(employee, customerId, 0, 20)));
    }

    private com.pandora.server.requests.MembershipDtos.View createMembership(
            PermissionEvaluator.UserFact founder, String name) {
        return membershipDefinitions.create(founder,
                new com.pandora.server.requests.MembershipDtos.Write(name, "权益内容"));
    }

    private Instant dbRevokeAt(long customerId, long userId) {
        Timestamp value = jdbc.queryForObject(
                "select revoke_at from customer_user where customer_id=? and user_id=?",
                Timestamp.class, customerId, userId);
        return value == null ? null : value.toInstant();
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
