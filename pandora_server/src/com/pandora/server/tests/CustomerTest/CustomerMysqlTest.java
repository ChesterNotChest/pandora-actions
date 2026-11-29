package com.pandora.server.tests.CustomerTest;

import com.pandora.server.requests.CustomerDtos;
import com.pandora.server.requests.MembershipDtos;
import com.pandora.server.requests.PageResult;
import com.pandora.server.schema.Role;
import com.pandora.server.services.CustomerMembershipService;
import com.pandora.server.services.CustomerService;
import com.pandora.server.services.CustomerUserService;
import com.pandora.server.services.MembershipService;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.services.shared.ApiException;
import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.services.shared.ErrorCode;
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

import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 客户列表的范围、字面关键词、稳定排序与分页边界。
 *
 * <p>领域场景的权限/投影断言在 {@link CustomerPermissionMysqlTest}；这里只补
 * “先过滤再分页/count”和跨页稳定性，避免重复镜像同一组断言。
 */
@SpringBootTest
@ActiveProfiles("test")
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
@Transactional
@Import(ModuleTestConfiguration.class)
public class CustomerMysqlTest {

    @Autowired
    CustomerService customers;
    @Autowired
    CustomerUserService customerUsers;
    @Autowired
    MembershipService memberships;
    @Autowired
    CustomerMembershipService customerMemberships;
    @Autowired
    JdbcTemplate jdbc;
    @Autowired
    ModuleTestConfiguration.TestUsers users;

    @Test
    @DisplayName("列表先按关系过滤再分页，关键词按字面包含")
    void listFiltersBeforePagingAndEscapesLikeWildcards() {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        PermissionEvaluator.UserFact employee = users.create(Role.EMPLOYEE);

        for (int i = 0; i < 25; i++) {
            create(founder, "批量客户-" + String.format("%02d", i));
        }
        long first = id(create(founder, "百分%客户"));
        long second = id(create(founder, "百分X客户"));
        long underline = id(create(founder, "下划_客户"));
        long underlineOther = id(create(founder, "下划X客户"));
        for (long id : List.of(first, second, underline, underlineOther)) {
            customerUsers.set(founder, id, employee.id(),
                    new CustomerDtos.CustomerUserWrite(false, false, false, false, false));
        }

        PageResult<CustomerDtos.Summary> employeePage = customers.page(employee, null, 0, 2);
        assertEquals(4, employeePage.total());
        assertEquals(2, employeePage.items().size());

        PageResult<CustomerDtos.Summary> percent = customers.page(employee, "%", 0, 20);
        assertEquals(1, percent.total());
        assertEquals(first, percent.items().get(0).id());

        PageResult<CustomerDtos.Summary> underscore = customers.page(employee, "_", 0, 20);
        assertEquals(1, underscore.total());
        assertEquals(underline, underscore.items().get(0).id());

        assertEquals(4, customers.page(employee, "  ", 0, 20).total());
        BusinessException tooLong = assertThrows(BusinessException.class,
                () -> customers.page(founder, "客".repeat(129), 0, 20));
        assertEquals(400, tooLong.status());
        assertTrue(tooLong.fields().containsKey("keyword"));
    }

    @Test
    @DisplayName("同名客户按 id 兜底稳定跨页，page/size 上限明确")
    void stableNameIdOrderAndPageBounds() {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        long lower = id(create(founder, "同序客户"));
        long upper = id(create(founder, "同序客户"));

        PageResult<CustomerDtos.Summary> page0 = customers.page(founder, "同序客户", 0, 1);
        PageResult<CustomerDtos.Summary> page1 = customers.page(founder, "同序客户", 1, 1);
        assertEquals(2, page0.total());
        assertEquals(lower, page0.items().get(0).id());
        assertEquals(upper, page1.items().get(0).id());
        Set<Long> ids = new HashSet<>();
        ids.add(page0.items().get(0).id());
        ids.add(page1.items().get(0).id());
        assertEquals(2, ids.size());

        ApiException negative = assertThrows(ApiException.class,
                () -> customers.page(founder, null, -1, 20));
        assertEquals(ErrorCode.VALIDATION_FAILED, negative.getCode());
        assertTrue(negative.getFields().containsKey("page"));
        ApiException tooLarge = assertThrows(ApiException.class,
                () -> customers.page(founder, null, 0, 101));
        assertEquals(ErrorCode.VALIDATION_FAILED, tooLarge.getCode());
        assertTrue(tooLarge.getFields().containsKey("size"));
    }

    @Test
    @DisplayName("客户/会员/合同/授权成功审计同事务且不写敏感正文")
    void successAuditsUseFixedActionsAndSafeSnapshots() {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        PermissionEvaluator.UserFact employee = users.create(Role.EMPLOYEE);
        Map<String, Object> created = customers.create(founder, new CustomerDtos.CreateRequest(
                "审计客户", "ENTERPRISE", "敏感联系人", "13900000000",
                "敏感地址", "敏感备注"));
        long customerId = ((Number) created.get("id")).longValue();
        assertAudit("CUSTOMER_CREATE", "CUSTOMER", customerId, "{}",
                "13900000000", "敏感联系人", "敏感地址", "敏感备注");

        CustomerDtos.UpdateRequest update = new CustomerDtos.UpdateRequest();
        update.setNotes("新的敏感备注");
        customers.patch(founder, customerId, update);
        assertAudit("CUSTOMER_UPDATE", "CUSTOMER", customerId, null, "新的敏感备注");

        MembershipDtos.View membership = memberships.create(founder,
                new MembershipDtos.Write("审计会员", "机密权益正文"));
        assertAudit("MEMBERSHIP_CREATE", "MEMBERSHIP", membership.id(), "{}", "机密权益正文");
        memberships.update(founder, membership.id(),
                new MembershipDtos.Write("审计会员二", "新的机密权益正文"));
        assertAudit("MEMBERSHIP_UPDATE", "MEMBERSHIP", membership.id(), null,
                "新的机密权益正文");

        CustomerDtos.ManagementItem relation = customerMemberships.create(founder, customerId,
                new CustomerDtos.CustomerMembershipWrite(membership.id(), "AUDIT-1",
                        "2025-01-01", "2025-01-01", "2025-12-31"));
        assertAudit("CUSTOMER_MEMBERSHIP_CREATE", "CUSTOMER_MEMBERSHIP",
                relation.relationId(), "{}");
        customerMemberships.update(founder, customerId, relation.relationId(),
                new CustomerDtos.CustomerMembershipWrite(membership.id(), "AUDIT-2",
                        "2025-01-02", "2025-02-01", "2025-12-31"));
        assertAudit("CUSTOMER_MEMBERSHIP_UPDATE", "CUSTOMER_MEMBERSHIP",
                relation.relationId(), null);

        CustomerDtos.CustomerUserView grant = customerUsers.set(founder, customerId, employee.id(),
                new CustomerDtos.CustomerUserWrite(true, false, false, true, false));
        assertAudit("CUSTOMER_USER_SET", "CUSTOMER_USER", grant.id(), "{}");
        customerUsers.remove(founder, customerId, employee.id());
        assertAudit("CUSTOMER_USER_REMOVE", "CUSTOMER_USER", grant.id(), null);
    }

    private void assertAudit(String action, String targetType, long targetId,
                             String beforeJson, String... forbiddenText) {
        Map<String, Object> row = jdbc.queryForMap(
                "select target_type,target_id,before_json,after_json from business_audit_log "
                        + "where action_code=? order by id desc limit 1", action);
        assertEquals(targetType, row.get("target_type"));
        assertEquals(targetId, ((Number) row.get("target_id")).longValue());
        if (beforeJson != null) {
            assertEquals(beforeJson, row.get("before_json"));
        }
        String snapshots = String.valueOf(row.get("before_json"))
                + String.valueOf(row.get("after_json"));
        for (String forbidden : forbiddenText) {
            assertTrue(!snapshots.contains(forbidden), action + " leaked " + forbidden);
        }
    }

    private java.util.Map<String, Object> create(PermissionEvaluator.UserFact founder, String name) {
        return customers.create(founder, new CustomerDtos.CreateRequest(
                name, "ENTERPRISE", null, null, null, null));
    }

    private static long id(java.util.Map<String, Object> customer) {
        return ((Number) customer.get("id")).longValue();
    }
}