package com.pandora.server.tests.CustomerMembershipTest;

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
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDate;
import java.util.List;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 客户会员关系：多次签约事实、两个 bool 独立、真实引用/日期校验与第二页稳定排序。
 */
@SpringBootTest
@ActiveProfiles("test")
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
@Transactional
@Import(ModuleTestConfiguration.class)
public class CustomerMembershipMysqlTest {

    @Autowired
    CustomerMembershipService customerMemberships;
    @Autowired
    CustomerService customers;
    @Autowired
    CustomerUserService customerUsers;
    @Autowired
    MembershipService memberships;
    @Autowired
    JdbcTemplate jdbc;
    @Autowired
    ModuleTestConfiguration.TestUsers users;

    @Test
    @DisplayName("多次签约与日期事实")
    void multipleContractsKeepSeparateFacts() {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        long customerId = createCustomer(founder, "多次签约客户");
        MembershipDtos.View first = memberships.create(founder,
                new MembershipDtos.Write("会员甲", "权益甲"));
        MembershipDtos.View second = memberships.create(founder,
                new MembershipDtos.Write("会员乙", "权益乙"));

        CustomerDtos.ManagementItem firstRelation = customerMemberships.create(founder, customerId,
                new CustomerDtos.CustomerMembershipWrite(first.id(), "HT-A",
                        "2024-12-01", "2025-01-01", "2025-12-31"));
        CustomerDtos.ManagementItem secondRelation = customerMemberships.create(founder, customerId,
                new CustomerDtos.CustomerMembershipWrite(second.id(), "HT-B",
                        "2025-01-02", "2025-02-01", "2026-01-31"));

        PageResult<CustomerDtos.ManagementItem> page =
                customerMemberships.management(founder, customerId, 0, 20);
        assertEquals(2, page.total());
        assertEquals(secondRelation.relationId(), page.items().get(0).relationId());
        assertEquals(second.id(), page.items().get(0).membershipId());
        assertEquals("HT-B", page.items().get(0).contractNo());
        assertEquals(LocalDate.of(2025, 2, 1), page.items().get(0).startsOn());
        assertEquals(firstRelation.relationId(), page.items().get(1).relationId());
        assertEquals(first.id(), page.items().get(1).membershipId());
        assertEquals(LocalDate.of(2024, 12, 1), page.items().get(1).signedOn());

        assertEquals(2, jdbc.queryForObject(
                "select count(*) from customer_membership where customer_id=?",
                Integer.class, customerId));
        assertEquals(0, jdbc.queryForObject(
                "select count(*) from information_schema.columns where table_schema=database() "
                        + "and table_name='customer' and column_name in "
                        + "('membership_id','current_membership_id','is_member')",
                Integer.class));

        CustomerDtos.ManagementItem changed = customerMemberships.update(founder, customerId,
                firstRelation.relationId(), new CustomerDtos.CustomerMembershipWrite(
                        second.id(), "HT-A2", "2025-01-05", "2025-03-01", "2025-12-31"));
        assertEquals(second.id(), changed.membershipId());
        assertEquals("HT-A2", changed.contractNo());
        assertEquals(second.id(), jdbc.queryForObject(
                "select membership_id from customer_membership where id=?",
                Long.class, firstRelation.relationId()));
        assertEquals(LocalDate.of(2025, 3, 1), jdbc.queryForObject(
                "select starts_on from customer_membership where id=?",
                LocalDate.class, firstRelation.relationId()));
    }

    @Test
    @DisplayName("两个授权维度独立")
    void benefitsAndContractsDoNotImplyEachOther() {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        long customerId = createCustomer(founder, "双维度客户");
        MembershipDtos.View membership = memberships.create(founder,
                new MembershipDtos.Write("双维度会员", "双维度权益"));
        customerMemberships.create(founder, customerId, new CustomerDtos.CustomerMembershipWrite(
                membership.id(), "DUAL-1", "2025-01-01", "2025-01-01", "2025-12-31"));

        PermissionEvaluator.UserFact contractOnly = users.create(Role.EMPLOYEE);
        PermissionEvaluator.UserFact benefitOnly = users.create(Role.EMPLOYEE);
        customerUsers.set(founder, customerId, contractOnly.id(),
                new CustomerDtos.CustomerUserWrite(false, false, false, false, true));
        customerUsers.set(founder, customerId, benefitOnly.id(),
                new CustomerDtos.CustomerUserWrite(false, false, false, true, false));

        assertEquals(403, statusOf(() -> customerMemberships.benefits(
                contractOnly, customerId, 0, 20)));
        PageResult<CustomerDtos.ContractItem> contracts = customerMemberships.contracts(
                contractOnly, customerId, 0, 20);
        assertEquals(1, contracts.total());
        assertEquals("DUAL-1", contracts.items().get(0).contractNo());
        assertEquals(LocalDate.of(2025, 1, 1), contracts.items().get(0).signedOn());
        assertFalse(hasComponent(CustomerDtos.ContractItem.class, "name"));

        assertEquals(403, statusOf(() -> customerMemberships.contracts(
                benefitOnly, customerId, 0, 20)));
        PageResult<CustomerDtos.BenefitsItem> benefits = customerMemberships.benefits(
                benefitOnly, customerId, 0, 20);
        assertEquals(1, benefits.total());
        assertEquals("双维度会员", benefits.items().get(0).name());
        assertEquals("双维度权益", benefits.items().get(0).benefitsContent());
        assertEquals(LocalDate.of(2025, 1, 1), benefits.items().get(0).startsOn());
        assertEquals(LocalDate.of(2025, 12, 31), benefits.items().get(0).endsOn());
        assertFalse(hasComponent(CustomerDtos.BenefitsItem.class, "contractNo"));
    }

    @Test
    @DisplayName("非法引用日期和编号不写入")
    void invalidReferencesDatesAndContractNoDoNotInsert() {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        long customerId = createCustomer(founder, "非法输入客户");
        MembershipDtos.View membership = memberships.create(founder,
                new MembershipDtos.Write("非法输入会员", "权益"));
        long before = count();
        long missingCustomer = Long.MAX_VALUE - 11;
        long missingMembership = Long.MAX_VALUE - 12;

        assertEquals(404, statusOf(() -> customerMemberships.create(founder, missingCustomer,
                new CustomerDtos.CustomerMembershipWrite(membership.id(), "HT-X",
                        "2025-01-01", "2025-01-01", "2025-12-31"))));
        assertEquals(404, statusOf(() -> customerMemberships.create(founder, customerId,
                new CustomerDtos.CustomerMembershipWrite(missingMembership, "HT-X",
                        "2025-01-01", "2025-01-01", "2025-12-31"))));
        assertInvalid("endsOn", () -> customerMemberships.create(founder, customerId,
                new CustomerDtos.CustomerMembershipWrite(membership.id(), "HT-X",
                        "2025-01-01", "2025-12-31", "2025-01-01")));
        assertInvalid("contractNo", () -> customerMemberships.create(founder, customerId,
                new CustomerDtos.CustomerMembershipWrite(membership.id(), "合".repeat(65),
                        "2025-01-01", "2025-01-01", "2025-12-31")));
        assertInvalid("signedOn", () -> customerMemberships.create(founder, customerId,
                new CustomerDtos.CustomerMembershipWrite(membership.id(), "HT-X",
                        null, "2025-01-01", "2025-12-31")));
        assertEquals(before, count());
    }

    @Test
    @DisplayName("投影跨页和维护隔离")
    void projectionsPageStablyAndMaintenanceIsFounderOnly() {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        long customerId = createCustomer(founder, "跨页客户");
        MembershipDtos.View membership = memberships.create(founder,
                new MembershipDtos.Write("跨页会员", "跨页权益"));
        for (int i = 0; i < 21; i++) {
            customerMemberships.create(founder, customerId,
                    new CustomerDtos.CustomerMembershipWrite(membership.id(), "PAGE-" + i,
                            "2025-01-01", "2025-01-01", "2025-12-31"));
        }

        PageResult<CustomerDtos.ManagementItem> firstPage =
                customerMemberships.management(founder, customerId, 0, 20);
        PageResult<CustomerDtos.ManagementItem> secondPage =
                customerMemberships.management(founder, customerId, 1, 20);
        assertEquals(21, firstPage.total());
        assertEquals(20, firstPage.items().size());
        assertFalse(firstPage.last());
        assertEquals(1, secondPage.items().size());
        assertTrue(secondPage.last());
        assertTrue(firstPage.items().get(0).relationId()
                > secondPage.items().get(0).relationId());
        for (int i = 1; i < firstPage.items().size(); i++) {
            assertTrue(firstPage.items().get(i - 1).relationId()
                    > firstPage.items().get(i).relationId());
        }

        PermissionEvaluator.UserFact contractOnly = users.create(Role.EMPLOYEE);
        PermissionEvaluator.UserFact benefitOnly = users.create(Role.EMPLOYEE);
        customerUsers.set(founder, customerId, contractOnly.id(),
                new CustomerDtos.CustomerUserWrite(false, false, false, false, true));
        customerUsers.set(founder, customerId, benefitOnly.id(),
                new CustomerDtos.CustomerUserWrite(false, false, false, true, false));

        PageResult<CustomerDtos.ContractItem> contracts =
                customerMemberships.contracts(contractOnly, customerId, 1, 20);
        assertEquals(21, contracts.total());
        assertEquals(1, contracts.items().size());
        PageResult<CustomerDtos.BenefitsItem> benefits =
                customerMemberships.benefits(benefitOnly, customerId, 1, 20);
        assertEquals(21, benefits.total());
        assertEquals(1, benefits.items().size());

        assertEquals(403, statusOf(() -> customerMemberships.management(
                contractOnly, customerId, 0, 20)));
        assertEquals(403, statusOf(() -> customerMemberships.create(contractOnly, customerId,
                new CustomerDtos.CustomerMembershipWrite(membership.id(), "NO",
                        "2025-01-01", "2025-01-01", "2025-12-31"))));
        assertEquals(403, statusOf(() -> customerMemberships.update(contractOnly, customerId,
                firstPage.items().get(0).relationId(),
                new CustomerDtos.CustomerMembershipWrite(membership.id(), "NO",
                        "2025-01-01", "2025-01-01", "2025-12-31"))));
    }

    private long createCustomer(PermissionEvaluator.UserFact founder, String name) {
        return ((Number) customers.create(founder, new CustomerDtos.CreateRequest(
                name, "ENTERPRISE", null, null, null, null)).get("id")).longValue();
    }

    private long count() {
        return jdbc.queryForObject("select count(*) from customer_membership", Long.class);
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
        BusinessException ex = assertThrows(BusinessException.class, work::run);
        assertEquals(400, ex.status());
        assertTrue(ex.fields().containsKey(field), ex.fields().toString());
    }

    private static boolean hasComponent(Class<?> type, String name) {
        return List.of(type.getRecordComponents()).stream()
                .anyMatch(component -> component.getName().equals(name));
    }
}