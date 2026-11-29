package com.pandora.server.tests.MembershipTest;

import com.pandora.server.requests.CustomerDtos;
import com.pandora.server.requests.MembershipDtos;
import com.pandora.server.requests.PageResult;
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
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.annotation.Transactional;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 会员定义目录：创始人 mng 维护，普通人员即使有客户权益 bool 也不能直接读目录。
 */
@SpringBootTest
@ActiveProfiles("test")
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
@Transactional
@Import(ModuleTestConfiguration.class)
public class MembershipMysqlTest {

    @Autowired
    MembershipService memberships;
    @Autowired
    CustomerService customers;
    @Autowired
    CustomerUserService customerUsers;
    @Autowired
    CustomerMembershipService customerMemberships;
    @Autowired
    ModuleTestConfiguration.TestUsers users;

    @Test
    @DisplayName("会员定义与客户投影分离")
    void directoryIsFounderOnlyButCustomerProjectionStillWorks() {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        MembershipDtos.View membership = memberships.create(founder,
                new MembershipDtos.Write("分离会员", "分离权益"));

        long customerId = ((Number) customers.create(founder, new CustomerDtos.CreateRequest(
                "分离客户", "ENTERPRISE", null, null, null, null)).get("id")).longValue();
        customerMemberships.create(founder, customerId, new CustomerDtos.CustomerMembershipWrite(
                membership.id(), "SEP-1", "2025-01-01", "2025-01-01", "2025-12-31"));
        PermissionEvaluator.UserFact employee = users.create(Role.EMPLOYEE);
        customerUsers.set(founder, customerId, employee.id(),
                new CustomerDtos.CustomerUserWrite(false, false, false, true, false));

        assertEquals(403, statusOf(() -> memberships.page(employee, 0, 20)));
        assertEquals(403, statusOf(() -> memberships.create(employee,
                new MembershipDtos.Write("不能建", "不能建"))));
        assertEquals(403, statusOf(() -> memberships.update(employee, membership.id(),
                new MembershipDtos.Write("不能改", "不能改"))));

        PageResult<MembershipDtos.View> founderPage = memberships.page(founder, 0, 20);
        assertTrue(founderPage.total() >= 1);
        assertTrue(founderPage.items().stream().anyMatch(item -> item.id() == membership.id()));

        // 员工只能通过被授权客户上下文读取权益，不能把客户 bool 当目录授权。
        @SuppressWarnings("unchecked")
        var detail = customers.get(employee, customerId);
        var benefits = (CustomerDtos.BenefitsGroup) detail.get("membershipBenefits");
        assertEquals(1, benefits.total());
        assertEquals("分离会员", benefits.items().get(0).name());
        assertTrue(detail.containsKey("membershipBenefits"));
        assertTrue(!detail.containsKey("membershipContracts"));
    }

    @Test
    @DisplayName("会员定义长度边界")
    void membershipLengthBoundariesRejectWithoutPartialWrite() {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        long before = memberships.page(founder, 0, 100).total();
        String name64 = "会".repeat(64);
        String benefits4000 = "权".repeat(4000);
        MembershipDtos.View saved = memberships.create(founder,
                new MembershipDtos.Write(name64, benefits4000));
        assertEquals(name64, saved.name());
        assertEquals(4000, saved.benefitsContent().codePointCount(0, saved.benefitsContent().length()));

        assertInvalid("name", () -> memberships.create(founder,
                new MembershipDtos.Write("会".repeat(65), "权益")));
        assertInvalid("benefitsContent", () -> memberships.create(founder,
                new MembershipDtos.Write("名称", "权".repeat(4001))));
        assertInvalid("name", () -> memberships.create(founder,
                new MembershipDtos.Write("   ", "权益")));
        assertInvalid("benefitsContent", () -> memberships.create(founder,
                new MembershipDtos.Write("名称", "   ")));
        assertEquals(before + 1, memberships.page(founder, 0, 100).total());

        assertInvalid("benefitsContent", () -> memberships.update(founder, saved.id(),
                new MembershipDtos.Write("名称", "权".repeat(4001))));
        MembershipDtos.View unchanged = memberships.page(founder, 0, 100).items().stream()
                .filter(item -> item.id() == saved.id()).findFirst().orElseThrow();
        assertEquals(name64, unchanged.name());
        assertEquals(4000, unchanged.benefitsContent().codePointCount(0,
                unchanged.benefitsContent().length()));
    }

    private static int statusOf(Runnable work) {
        try {
            work.run();
            return 200;
        } catch (BusinessException ex) {
            return ex.status();
        }
    }

    private static void assertInvalid(String field, Runnable work) {
        BusinessException ex = org.junit.jupiter.api.Assertions.assertThrows(
                BusinessException.class, work::run);
        assertEquals(400, ex.status());
        assertTrue(ex.fields().containsKey(field), ex.fields().toString());
    }
}