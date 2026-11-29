package com.pandora.server.tests.CustomerUserTest;

import com.pandora.server.requests.CustomerDtos;
import com.pandora.server.requests.PageResult;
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
import java.util.List;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 客户授权：默认全 false、撤销/重授复用唯一行、创始人专属维护、分页只取有效关系。
 */
@SpringBootTest
@ActiveProfiles("test")
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
@Transactional
@Import(ModuleTestConfiguration.class)
public class CustomerUserMysqlTest {

    @Autowired
    CustomerUserService customerUsers;
    @Autowired
    CustomerService customers;
    @Autowired
    JdbcTemplate jdbc;
    @Autowired
    ModuleTestConfiguration.TestUsers users;

    @Test
    @DisplayName("默认只见基本信息")
    void defaultGrantSeesOnlyBasicFields() {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        PermissionEvaluator.UserFact employee = users.create(Role.EMPLOYEE);
        long customerId = createCustomer(founder, "默认授权客户");

        CustomerDtos.CustomerUserView granted = customerUsers.set(founder, customerId, employee.id(),
                new CustomerDtos.CustomerUserWrite(null, null, null, null, null));
        assertFalse(granted.canViewContact());
        assertFalse(granted.canViewAddress());
        assertFalse(granted.canViewNotes());
        assertFalse(granted.canViewMembership());
        assertFalse(granted.canViewContract());
        assertTrue(granted.active());

        Map<String, Object> detail = customers.get(employee, customerId);
        assertEquals(java.util.Set.of("id", "name", "customerType"), detail.keySet());
        CustomerDtos.UpdateRequest edit = new CustomerDtos.UpdateRequest();
        edit.setNotes("不能写");
        assertEquals(403, statusOf(() -> customers.patch(employee, customerId, edit)));

        PageResult<CustomerDtos.CustomerUserView> page =
                customerUsers.page(founder, customerId, 0, 20);
        assertEquals(1, page.total());
        assertEquals(employee.id(), page.items().get(0).userId());
    }

    @Test
    @DisplayName("撤销重授和组织变化")
    void revokeRegrantReusesRowAndOrganizationChangeDoesNotRestore() {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        PermissionEvaluator.UserFact secondFounder = users.create(Role.FOUNDER);
        PermissionEvaluator.UserFact employee = users.create(Role.EMPLOYEE);
        long customerId = createCustomer(founder, "重授客户");
        CustomerDtos.CustomerUserView first = customerUsers.set(founder, customerId, employee.id(),
                new CustomerDtos.CustomerUserWrite(true, false, false, false, true));
        long relationId = first.id();
        Timestamp createdAt = jdbc.queryForObject(
                "select created_at from customer_user where id=?", Timestamp.class, relationId);

        customerUsers.remove(founder, customerId, employee.id());
        Timestamp disabled = jdbc.queryForObject(
                "select disabled_at from customer_user where id=?", Timestamp.class, relationId);
        assertTrue(disabled != null);
        assertEquals(403, statusOf(() -> customers.get(employee, customerId)));

        // 组织职位变化不会补建或恢复关系；只有明确 PUT 才恢复同一行。
        users.role(employee.id(), Role.DEPARTMENT_HEAD);
        assertEquals(403, statusOf(() -> customers.get(employee, customerId)));
        assertEquals(0, customerUsers.page(founder, customerId, 0, 20).total());

        CustomerDtos.CustomerUserView regranted = customerUsers.set(secondFounder, customerId,
                employee.id(), new CustomerDtos.CustomerUserWrite(false, true, true, false, false));
        assertEquals(relationId, regranted.id());
        assertTrue(regranted.active());
        assertEquals(secondFounder.id(), regranted.grantedBy());
        assertFalse(regranted.canViewContact());
        assertTrue(regranted.canViewAddress());
        assertTrue(regranted.canViewNotes());
        assertFalse(regranted.canViewMembership());
        assertFalse(regranted.canViewContract());
        assertEquals(createdAt, jdbc.queryForObject(
                "select created_at from customer_user where id=?", Timestamp.class, relationId));
        assertNull(jdbc.queryForObject(
                "select disabled_at from customer_user where id=?", Timestamp.class, relationId));
        assertEquals(1, jdbc.queryForObject(
                "select count(*) from customer_user where customer_id=? and user_id=?",
                Integer.class, customerId, employee.id()));
        assertEquals(1, customerUsers.page(founder, customerId, 0, 20).total());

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

        assertEquals(403, statusOf(() -> customerUsers.set(admin, customerId, employee.id(),
                new CustomerDtos.CustomerUserWrite(true, true, true, true, true))));
        assertEquals(403, statusOf(() -> customerUsers.remove(admin, customerId, employee.id())));
        assertEquals(403, statusOf(() -> customerUsers.set(employee, customerId, admin.id(),
                new CustomerDtos.CustomerUserWrite(true, true, true, true, true))));
        assertEquals(0, jdbc.queryForObject(
                "select count(*) from customer_user where customer_id=?", Integer.class, customerId));
        assertEquals(403, statusOf(() -> customerUsers.page(admin, customerId, 0, 20)));
        assertEquals(403, statusOf(() -> customerUsers.page(employee, customerId, 0, 20)));
    }

    @Test
    @DisplayName("授权分页按 userId ASC,id ASC 且只含有效关系")
    void pageOrdersByUserAndExcludesRevoked() {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        long customerId = createCustomer(founder, "分页授权客户");
        PermissionEvaluator.UserFact first = users.create(Role.EMPLOYEE);
        PermissionEvaluator.UserFact second = users.create(Role.EMPLOYEE);
        PermissionEvaluator.UserFact third = users.create(Role.EMPLOYEE);

        customerUsers.set(founder, customerId, third.id(),
                new CustomerDtos.CustomerUserWrite(false, false, false, false, false));
        customerUsers.set(founder, customerId, first.id(),
                new CustomerDtos.CustomerUserWrite(false, false, false, true, false));
        customerUsers.set(founder, customerId, second.id(),
                new CustomerDtos.CustomerUserWrite(false, false, false, false, true));
        customerUsers.remove(founder, customerId, second.id());

        PageResult<CustomerDtos.CustomerUserView> page =
                customerUsers.page(founder, customerId, 0, 20);
        assertEquals(2, page.total());
        assertEquals(List.of(first.id(), third.id()),
                page.items().stream().map(CustomerDtos.CustomerUserView::userId).toList());
    }

    @Test
    @DisplayName("真实用户与客户引用不存在时拒绝")
    void missingUserAndCustomerAreRejected() {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        long customerId = createCustomer(founder, "引用校验客户");
        long missingUser = Long.MAX_VALUE - 21;
        long missingCustomer = Long.MAX_VALUE - 22;

        assertEquals(404, statusOf(() -> customerUsers.set(founder, customerId, missingUser,
                new CustomerDtos.CustomerUserWrite(false, false, false, false, false))));
        assertEquals(404, statusOf(() -> customerUsers.set(founder, missingCustomer,
                users.create(Role.EMPLOYEE).id(),
                new CustomerDtos.CustomerUserWrite(false, false, false, false, false))));
        assertEquals(404, statusOf(() -> customerUsers.page(founder, missingCustomer, 0, 20)));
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