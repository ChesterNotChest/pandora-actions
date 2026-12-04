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
import org.springframework.data.domain.Pageable;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.bean.override.mockito.MockitoSpyBean;
import org.springframework.transaction.annotation.Transactional;

import java.sql.Timestamp;
import java.time.Instant;
import java.util.List;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyLong;
import static org.mockito.Mockito.doReturn;

/**
 * 客户授权：默认四项全 false、创建与更新分离且重复创建 409、撤销后只能显式
 * 重授复用同一行、创始人专属维护、分页默认只取有效关系并批量返回真实姓名
 * （停用用户也保留姓名）。
 */
@SpringBootTest
@ActiveProfiles("test")
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
@Transactional
@Import(ModuleTestConfiguration.class)
public class CustomerUserMysqlTest {

    @Autowired CustomerUserService customerUsers;
    @Autowired CustomerService customers;
    @Autowired JdbcTemplate jdbc;
    @Autowired ModuleTestConfiguration.TestUsers users;
    @MockitoSpyBean CustomerUserRepository customerUserRepository;

    @Test
    @DisplayName("默认只见基本信息")
    void defaultGrantSeesOnlyBasicFields() {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        PermissionEvaluator.UserFact employee = users.create(Role.EMPLOYEE);
        long customerId = createCustomer(founder, "默认授权客户");

        // 四项开关与收回时间全部缺省：false + 长期有效。
        CustomerDtos.CustomerUserView granted = customerUsers.create(founder, customerId,
                new CustomerDtos.CustomerUserCreateRequest(
                        employee.id(), null, null, null, null, null));
        assertFalse(granted.canViewContact());
        assertFalse(granted.canViewAddress());
        assertFalse(granted.canViewNotes());
        assertFalse(granted.canViewMembership());
        assertTrue(granted.active());
        assertNull(granted.revokeAt());
        assertEquals("测试用户" + employee.id(), granted.name());

        Map<String, Object> detail = customers.get(employee, customerId);
        assertEquals(java.util.Set.of("id", "name", "customerType"), detail.keySet());
        CustomerDtos.UpdateRequest edit = new CustomerDtos.UpdateRequest();
        edit.setNotes("不能写");
        assertEquals(403, statusOf(() -> customers.patch(employee, customerId, edit)));

        PageResult<CustomerDtos.CustomerUserView> page =
                customerUsers.page(founder, customerId, 0, 20, false);
        assertEquals(1, page.total());
        assertEquals(employee.id(), page.items().get(0).userId());
        assertEquals("测试用户" + employee.id(), page.items().get(0).name());
    }

    @Test
    @DisplayName("撤销重授和组织变化")
    void revokeRegrantReusesRowAndOrganizationChangeDoesNotRestore() {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        PermissionEvaluator.UserFact secondFounder = users.create(Role.FOUNDER);
        PermissionEvaluator.UserFact employee = users.create(Role.EMPLOYEE);
        long customerId = createCustomer(founder, "重授客户");
        CustomerDtos.CustomerUserView first = customerUsers.create(founder, customerId,
                new CustomerDtos.CustomerUserCreateRequest(
                        employee.id(), true, false, false, false, null));
        long relationId = first.id();
        Timestamp createdAt = jdbc.queryForObject(
                "select created_at from customer_user where id=?", Timestamp.class, relationId);

        customerUsers.remove(founder, customerId, employee.id());
        Timestamp disabled = jdbc.queryForObject(
                "select disabled_at from customer_user where id=?", Timestamp.class, relationId);
        assertTrue(disabled != null);
        assertEquals(403, statusOf(() -> customers.get(employee, customerId)));

        // 组织职位变化不会补建或恢复关系；只有明确重授动作才恢复同一行。
        users.role(employee.id(), Role.DEPARTMENT_HEAD);
        assertEquals(403, statusOf(() -> customers.get(employee, customerId)));
        assertEquals(0, customerUsers.page(founder, customerId, 0, 20, false).total());

        CustomerDtos.CustomerUserView regranted = customerUsers.regrant(secondFounder,
                customerId, employee.id(),
                new CustomerDtos.CustomerUserWrite(false, true, true, false));
        assertEquals(relationId, regranted.id());
        assertTrue(regranted.active());
        assertEquals(secondFounder.id(), regranted.grantedBy());
        assertFalse(regranted.canViewContact());
        assertTrue(regranted.canViewAddress());
        assertTrue(regranted.canViewNotes());
        assertFalse(regranted.canViewMembership());
        assertEquals("测试用户" + employee.id(), regranted.name());
        assertEquals(createdAt, jdbc.queryForObject(
                "select created_at from customer_user where id=?", Timestamp.class, relationId));
        assertNull(jdbc.queryForObject(
                "select disabled_at from customer_user where id=?", Timestamp.class, relationId));
        assertEquals(1, jdbc.queryForObject(
                "select count(*) from customer_user where customer_id=? and user_id=?",
                Integer.class, customerId, employee.id()));
        assertEquals(1, customerUsers.page(founder, customerId, 0, 20, false).total());

        customerUsers.remove(founder, customerId, employee.id());
        Timestamp firstDisabled = jdbc.queryForObject(
                "select disabled_at from customer_user where id=?", Timestamp.class, relationId);
        customerUsers.remove(founder, customerId, employee.id());
        assertEquals(firstDisabled, jdbc.queryForObject(
                "select disabled_at from customer_user where id=?", Timestamp.class, relationId));
    }

    @Test
    @DisplayName("普通人与管理员不能授权")
    void nonFoundersCannotAuthorize() {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        PermissionEvaluator.UserFact admin = users.create(Role.ADMIN);
        PermissionEvaluator.UserFact employee = users.create(Role.EMPLOYEE);
        long customerId = createCustomer(founder, "禁止授权客户");

        assertEquals(403, statusOf(() -> customerUsers.create(admin, customerId,
                new CustomerDtos.CustomerUserCreateRequest(
                        employee.id(), true, true, true, true, null))));
        assertEquals(403, statusOf(() -> customerUsers.remove(admin, customerId, employee.id())));
        assertEquals(403, statusOf(() -> customerUsers.create(employee, customerId,
                new CustomerDtos.CustomerUserCreateRequest(
                        admin.id(), true, true, true, true, null))));
        assertEquals(0, jdbc.queryForObject(
                "select count(*) from customer_user where customer_id=?", Integer.class, customerId));
        assertEquals(403, statusOf(() -> customerUsers.page(admin, customerId, 0, 20, false)));
        assertEquals(403, statusOf(() -> customerUsers.page(employee, customerId, 0, 20, false)));
    }

    @Test
    @DisplayName("授权分页带真实姓名")
    void pageOrdersByUserAndCarriesRealNamesIncludingDisabledUsers() {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        long customerId = createCustomer(founder, "分页授权客户");
        PermissionEvaluator.UserFact first = users.create(Role.EMPLOYEE);
        PermissionEvaluator.UserFact second = users.create(Role.EMPLOYEE);
        PermissionEvaluator.UserFact third = users.create(Role.EMPLOYEE);

        customerUsers.create(founder, customerId, new CustomerDtos.CustomerUserCreateRequest(
                third.id(), false, false, false, false, null));
        customerUsers.create(founder, customerId, new CustomerDtos.CustomerUserCreateRequest(
                first.id(), false, false, false, true, null));
        customerUsers.create(founder, customerId, new CustomerDtos.CustomerUserCreateRequest(
                second.id(), false, false, false, false, null));
        customerUsers.remove(founder, customerId, second.id());
        // 人员停用不等于客户授权撤销：有效关系仍保留真实姓名。
        jdbc.update("update app_user set status='DISABLED' where user_id=?", first.id());

        PageResult<CustomerDtos.CustomerUserView> page =
                customerUsers.page(founder, customerId, 0, 20, false);
        assertEquals(2, page.total());
        assertEquals(List.of(first.id(), third.id()),
                page.items().stream().map(CustomerDtos.CustomerUserView::userId).toList());
        assertEquals("测试用户" + first.id(), page.items().get(0).name());
        assertEquals("测试用户" + third.id(), page.items().get(1).name());

        // 同一客户名单，不因停用用户而丢姓名。
        String stoppedName = jdbc.queryForObject(
                "select real_name from app_user where user_id=?", String.class, first.id());
        assertEquals(stoppedName, page.items().get(0).name());

        // app_user 外键 RESTRICT 使真实库无法留下缺失引用；用仓储行 [relation, null]
        // 验证服务映射不会伪造姓名，而前端对 null 显示中性“未知人员”。
        CustomerUser relation = customerUserRepository
                .findByCustomerIdAndUserId(customerId, first.id()).orElseThrow();
        doReturn(List.<Object[]>of(new Object[]{relation, null}))
                .when(customerUserRepository).findActiveRowsByCustomerId(anyLong(),
                        any(Instant.class), any(Pageable.class));
        PageResult<CustomerDtos.CustomerUserView> missingName =
                customerUsers.page(founder, customerId, 0, 20, false);
        assertEquals(1, missingName.items().size());
        assertNull(missingName.items().get(0).name());
    }

    @Test
    @DisplayName("真实用户与客户引用不存在时拒绝")
    void missingUserAndCustomerAreRejected() {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        long customerId = createCustomer(founder, "引用校验客户");
        long missingUser = Long.MAX_VALUE - 21;
        long missingCustomer = Long.MAX_VALUE - 22;

        assertEquals(404, statusOf(() -> customerUsers.create(founder, customerId,
                new CustomerDtos.CustomerUserCreateRequest(
                        missingUser, false, false, false, false, null))));
        assertEquals(404, statusOf(() -> customerUsers.create(founder, missingCustomer,
                new CustomerDtos.CustomerUserCreateRequest(
                        users.create(Role.EMPLOYEE).id(), false, false, false, false, null))));
        assertEquals(404, statusOf(() -> customerUsers.page(founder, missingCustomer, 0, 20, false)));
    }

    @Test
    @DisplayName("收回时间不得早于创建时间且允许过去时刻")
    void revokeAtMustNotPrecedeCreationAndAllowsPastMoments() {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        PermissionEvaluator.UserFact employee = users.create(Role.EMPLOYEE);
        long customerId = createCustomer(founder, "收回时间客户");

        // 新授权时收回时间早于本次写入时刻即早于创建时刻：拒绝且不写入。
        Instant beforeCreation = Instant.now().minusSeconds(3600);
        assertEquals(400, statusOf(() -> customerUsers.create(founder, customerId,
                new CustomerDtos.CustomerUserCreateRequest(
                        employee.id(), false, false, false, false, beforeCreation))));
        assertEquals(0, customerUsers.page(founder, customerId, 0, 20, false).total());

        CustomerDtos.CustomerUserView granted = customerUsers.create(founder, customerId,
                new CustomerDtos.CustomerUserCreateRequest(
                        employee.id(), false, false, false, false, null));
        assertNotNull(granted.createdAt());
        assertNull(granted.revokeAt());

        // 更新：早于当前时刻但晚于创建时间的过去值合法，保存即已到期。
        Instant pastRevoke = granted.createdAt()
                .truncatedTo(java.time.temporal.ChronoUnit.MILLIS).plusMillis(1);
        CustomerDtos.CustomerUserWrite pastDueEdit =
                new CustomerDtos.CustomerUserWrite(true, false, false, false);
        pastDueEdit.setRevokeAt(pastRevoke);
        CustomerDtos.CustomerUserView pastDue = customerUsers.update(founder, customerId,
                employee.id(), pastDueEdit);
        assertEquals(granted.id(), pastDue.id());
        assertEquals(pastRevoke, pastDue.revokeAt());
        assertTrue(pastDue.canViewContact());
        assertEquals(pastRevoke, jdbc.queryForObject(
                "select revoke_at from customer_user where id=?", Timestamp.class, granted.id())
                .toInstant());

        // 再次更新改期与显式清空均合法，全程同一行。
        CustomerDtos.CustomerUserWrite rescheduleEdit =
                new CustomerDtos.CustomerUserWrite(false, false, false, false);
        rescheduleEdit.setRevokeAt(Instant.now().plusSeconds(86400));
        CustomerDtos.CustomerUserView rescheduled = customerUsers.update(founder, customerId,
                employee.id(), rescheduleEdit);
        assertEquals(granted.id(), rescheduled.id());
        CustomerDtos.CustomerUserWrite clearEdit =
                new CustomerDtos.CustomerUserWrite(false, false, false, false);
        clearEdit.setRevokeAt(null);
        CustomerDtos.CustomerUserView cleared = customerUsers.update(founder, customerId,
                employee.id(), clearEdit);
        assertEquals(granted.id(), cleared.id());
        assertNull(cleared.revokeAt());
        assertNull(jdbc.queryForObject(
                "select revoke_at from customer_user where id=?", Timestamp.class, granted.id()));
        assertEquals(1, jdbc.queryForObject(
                "select count(*) from customer_user where customer_id=? and user_id=?",
                Integer.class, customerId, employee.id()));
    }

    @Test
    @DisplayName("重复创建 409，已分配的授权只能编辑复用同一行")
    void duplicateCreateConflictsAndEditReusesRow() {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        PermissionEvaluator.UserFact employee = users.create(Role.EMPLOYEE);
        long customerId = createCustomer(founder, "重复分配客户");
        long relationId = customerUsers.create(founder, customerId,
                new CustomerDtos.CustomerUserCreateRequest(
                        employee.id(), false, false, false, false, null)).id();
        Timestamp createdAt = jdbc.queryForObject(
                "select created_at from customer_user where id=?", Timestamp.class, relationId);

        // 一人不可同时有同一客户多个授权关系：重复创建冲突，不插入第二行。
        assertEquals(409, statusOf(() -> customerUsers.create(founder, customerId,
                new CustomerDtos.CustomerUserCreateRequest(
                        employee.id(), true, false, false, false, null))));
        assertEquals(1, jdbc.queryForObject(
                "select count(*) from customer_user where customer_id=? and user_id=?",
                Integer.class, customerId, employee.id()));

        // 已分配只能编辑：更新复用同一行并按新值生效。
        Instant scheduled = Instant.now()
                .truncatedTo(java.time.temporal.ChronoUnit.MILLIS).plusSeconds(3600);
        CustomerDtos.CustomerUserWrite edit =
                new CustomerDtos.CustomerUserWrite(true, true, false, false);
        edit.setRevokeAt(scheduled);
        CustomerDtos.CustomerUserView edited = customerUsers.update(founder, customerId,
                employee.id(), edit);
        assertEquals(relationId, edited.id());
        assertEquals(1, jdbc.queryForObject(
                "select count(*) from customer_user where customer_id=? and user_id=?",
                Integer.class, customerId, employee.id()));
        assertTrue(edited.canViewContact());
        assertTrue(edited.canViewAddress());
        assertEquals(scheduled, edited.revokeAt());
        assertEquals(createdAt, jdbc.queryForObject(
                "select created_at from customer_user where id=?", Timestamp.class, edited.id()));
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
}
