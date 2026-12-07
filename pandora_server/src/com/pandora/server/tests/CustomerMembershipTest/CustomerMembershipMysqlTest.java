package com.pandora.server.tests.CustomerMembershipTest;

import com.pandora.server.repositories.CustomerMembershipRepository.CustomerMembershipRepository;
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

import java.lang.reflect.Method;
import java.sql.Timestamp;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.Set;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 客户当前会员关系：严格四列、多对多、直接增删、幂等、客户行锁并发与稳定分页。
 *
 * <p>真实 MySQL 服务；不用类级测试事务，确保并发请求分别在独立事务提交。
 */
@SpringBootTest
@ActiveProfiles("test")
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
@Import(ModuleTestConfiguration.class)
public class CustomerMembershipMysqlTest {

    @Autowired CustomerMembershipService customerMemberships;
    @Autowired CustomerService customers;
    @Autowired CustomerUserService customerUsers;
    @Autowired MembershipService memberships;
    @Autowired CustomerMembershipRepository relations;
    @Autowired JdbcTemplate jdbc;
    @Autowired ModuleTestConfiguration.TestUsers users;

    private final Set<Long> userIds = new HashSet<>();
    private final Set<Long> customerIds = new HashSet<>();
    private final Set<Long> membershipIds = new HashSet<>();
    private PermissionEvaluator.UserFact founder;

    @AfterEach
    void cleanup() {
        TestDatabaseFixtures.requireIsolatedDatabase(jdbc);
        if (!customerIds.isEmpty()) {
            Object[] ids = customerIds.toArray();
            String in = placeholders(ids.length);
            jdbc.update("delete from customer_task where customer_id in (" + in + ")", ids);
            jdbc.update("delete from customer_user where customer_id in (" + in + ")", ids);
            jdbc.update("delete from customer_membership where customer_id in (" + in + ")", ids);
            jdbc.update("delete from customer where id in (" + in + ")", ids);
        }
        if (!membershipIds.isEmpty()) {
            Object[] ids = membershipIds.toArray();
            jdbc.update("delete from membership where id in (" + placeholders(ids.length) + ")", ids);
        }
        if (!userIds.isEmpty()) {
            Object[] ids = userIds.toArray();
            jdbc.update("delete from business_audit_log where actor_user_id in ("
                    + placeholders(ids.length) + ")", ids);
        }
        users.cleanupDatabase();
        userIds.clear();
        customerIds.clear();
        membershipIds.clear();
    }

    @Test
    @DisplayName("同一客户多个会员")
    void sameCustomerCanKeepMultipleCurrentMemberships() {
        Fixture fixture = fixture();
        MembershipDtos.View first = membership("会员甲", "权益甲");
        MembershipDtos.View second = membership("会员乙", "权益乙");

        CustomerDtos.BenefitsItem firstRelation = customerMemberships.add(fixture.founder(),
                fixture.customerId(), first.id());
        CustomerDtos.BenefitsItem secondRelation = customerMemberships.add(fixture.founder(),
                fixture.customerId(), second.id());

        PageResult<CustomerDtos.BenefitsItem> page = customerMemberships.list(fixture.founder(),
                fixture.customerId(), 0, 20);
        assertEquals(2, page.total());
        assertEquals(Set.of(firstRelation.relationId(), secondRelation.relationId()),
                page.items().stream().map(CustomerDtos.BenefitsItem::relationId)
                        .collect(java.util.stream.Collectors.toSet()));
        assertTrue(page.items().stream().anyMatch(item -> item.name().equals("会员甲")));
        assertTrue(page.items().stream().anyMatch(item -> item.name().equals("会员乙")));

        assertEquals(List.of("id", "customer_id", "membership_id", "updated_at"),
                jdbc.queryForList(
                        "select column_name from information_schema.columns "
                                + "where table_schema=database() and table_name='customer_membership' "
                                + "order by ordinal_position", String.class));
        assertEquals(2, jdbc.queryForObject(
                "select count(*) from customer_membership where customer_id=?",
                Integer.class, fixture.customerId()));
        assertEquals(2, jdbc.queryForObject(
                "select count(distinct membership_id) from customer_membership where customer_id=?",
                Integer.class, fixture.customerId()));
    }

    @Test
    @DisplayName("重复组合与非法引用")
    void duplicatePairIsUniqueAndMissingReferencesAreRejected() {
        Fixture fixture = fixture();
        MembershipDtos.View membership = membership("重复会员", "权益");
        CustomerDtos.BenefitsItem first = customerMemberships.add(fixture.founder(),
                fixture.customerId(), membership.id());
        CustomerDtos.BenefitsItem repeated = customerMemberships.add(fixture.founder(),
                fixture.customerId(), membership.id());

        assertEquals(first.relationId(), repeated.relationId());
        assertEquals(1, jdbc.queryForObject(
                "select count(*) from customer_membership where customer_id=? and membership_id=?",
                Integer.class, fixture.customerId(), membership.id()));
        long before = count();
        long missingCustomer = Long.MAX_VALUE - 11;
        long missingMembership = Long.MAX_VALUE - 12;
        assertEquals(404, statusOf(() -> customerMemberships.add(fixture.founder(), missingCustomer,
                membership.id())));
        assertEquals(404, statusOf(() -> customerMemberships.add(fixture.founder(),
                fixture.customerId(), missingMembership)));
        assertEquals(404, statusOf(() -> customerMemberships.remove(fixture.founder(),
                missingCustomer, membership.id())));
        assertEquals(404, statusOf(() -> customerMemberships.remove(fixture.founder(),
                fixture.customerId(), missingMembership)));
        assertEquals(before, count());
    }

    @Test
    @DisplayName("新增幂等与移除重加")
    void addIsIdempotentAndRemoveThenAddCreatesNewRelation() {
        Fixture fixture = fixture();
        MembershipDtos.View membership = membership("重加会员", "权益");
        CustomerDtos.BenefitsItem first = customerMemberships.add(fixture.founder(),
                fixture.customerId(), membership.id());
        CustomerDtos.BenefitsItem duplicate = customerMemberships.add(fixture.founder(),
                fixture.customerId(), membership.id());
        assertEquals(first.relationId(), duplicate.relationId());
        assertEquals(first.updatedAt(), duplicate.updatedAt());

        customerMemberships.remove(fixture.founder(), fixture.customerId(), membership.id());
        assertEquals(0, jdbc.queryForObject(
                "select count(*) from customer_membership where customer_id=? and membership_id=?",
                Integer.class, fixture.customerId(), membership.id()));

        CustomerDtos.BenefitsItem readded = customerMemberships.add(fixture.founder(),
                fixture.customerId(), membership.id());
        assertNotEquals(first.relationId(), readded.relationId());
        assertFalse(readded.updatedAt().isBefore(first.updatedAt()),
                "更新时间取本次服务端毫秒时刻，同一毫秒允许相等");
        assertEquals(1, jdbc.queryForObject(
                "select count(*) from customer_membership where customer_id=?",
                Integer.class, fixture.customerId()));
    }

    @Test
    @DisplayName("删除不存在组合幂等成功且不伪造已删除")
    void deletingMissingRelationSucceedsWithoutFabricatingDeletion() {
        Fixture fixture = fixture();
        MembershipDtos.View present = membership("存在会员", "权益");
        MembershipDtos.View absent = membership("未加入会员", "权益");
        CustomerDtos.BenefitsItem relation = customerMemberships.add(fixture.founder(),
                fixture.customerId(), present.id());

        customerMemberships.remove(fixture.founder(), fixture.customerId(), absent.id());

        assertEquals(1, jdbc.queryForObject(
                "select count(*) from customer_membership where customer_id=?",
                Integer.class, fixture.customerId()));
        assertEquals(1, jdbc.queryForObject(
                "select count(*) from business_audit_log where action_code='CUSTOMER_MEMBERSHIP_REMOVE' "
                        + "and target_type='CUSTOMER' and target_id=? and success=true",
                Integer.class, fixture.customerId()));
        assertEquals(1, jdbc.queryForObject(
                "select count(*) from business_audit_log where action_code='CUSTOMER_MEMBERSHIP_REMOVE' "
                        + "and target_type='CUSTOMER' and target_id=? "
                        + "and JSON_EXTRACT(after_json,'$.relationId') is null",
                Integer.class, fixture.customerId()));
        customerMemberships.remove(fixture.founder(), fixture.customerId(), present.id());
        assertEquals(0, jdbc.queryForObject(
                "select count(*) from customer_membership where id=?",
                Integer.class, relation.relationId()));
    }

    @Test
    @Timeout(60)
    @DisplayName("并发加入同组合按客户锁串行且各一条成功审计")
    void concurrentAddsSerializeOnCustomerLockAndEachAuditsSuccess() throws Exception {
        Fixture fixture = fixture();
        MembershipDtos.View membership = membership("并发会员", "权益");
        CountDownLatch start = new CountDownLatch(1);
        ExecutorService pool = Executors.newFixedThreadPool(2);
        try {
            Future<CustomerDtos.BenefitsItem> left = pool.submit(() -> {
                start.await(10, TimeUnit.SECONDS);
                return customerMemberships.add(fixture.founder(), fixture.customerId(),
                        membership.id());
            });
            Future<CustomerDtos.BenefitsItem> right = pool.submit(() -> {
                start.await(10, TimeUnit.SECONDS);
                return customerMemberships.add(fixture.founder(), fixture.customerId(),
                        membership.id());
            });
            start.countDown();
            CustomerDtos.BenefitsItem first = left.get(30, TimeUnit.SECONDS);
            CustomerDtos.BenefitsItem second = right.get(30, TimeUnit.SECONDS);
            assertEquals(first.relationId(), second.relationId());
        } finally {
            pool.shutdownNow();
        }

        assertEquals(1, jdbc.queryForObject(
                "select count(*) from customer_membership where customer_id=? and membership_id=?",
                Integer.class, fixture.customerId(), membership.id()));
        assertEquals(1, jdbc.queryForObject(
                "select count(distinct membership_id) from customer_membership where customer_id=?",
                Integer.class, fixture.customerId()));
        assertEquals(2, jdbc.queryForObject(
                "select count(*) from business_audit_log where action_code='CUSTOMER_MEMBERSHIP_ADD' "
                        + "and target_type='CUSTOMER' and target_id=? and success=true",
                Integer.class, fixture.customerId()));
        assertEquals(0, jdbc.queryForObject(
                "select count(*) from business_audit_log where action_code='CUSTOMER_MEMBERSHIP_ADD' "
                        + "and target_type='CUSTOMER' and target_id=? and success=false",
                Integer.class, fixture.customerId()));
    }

    @Test
    @DisplayName("非创始人与非法引用拒绝")
    void nonFoundersAndInvalidWritesAreRejectedWithoutRows() {
        Fixture fixture = fixture();
        MembershipDtos.View membership = membership("拒绝会员", "权益");
        long before = count();
        for (Role role : List.of(Role.EMPLOYEE, Role.ADMIN, Role.DEPARTMENT_HEAD,
                Role.TEAM_LEAD)) {
            PermissionEvaluator.UserFact actor = user(role);
            assertEquals(403, statusOf(() -> customerMemberships.add(actor,
                    fixture.customerId(), membership.id())));
            assertEquals(403, statusOf(() -> customerMemberships.remove(actor,
                    fixture.customerId(), membership.id())));
        }
        assertEquals(before, count());
        assertEquals(0, jdbc.queryForObject(
                "select count(*) from customer_membership where customer_id=?",
                Integer.class, fixture.customerId()));
        assertFalse(customerMemberships.list(fixture.founder(), fixture.customerId(), 0, 20)
                .items().stream().findAny().isPresent());
    }

    @Test
    @DisplayName("多会员可见与第二页")
    void multipleMembershipsPageStablyAndEmployeeSeesWhitelistedFields() {
        Fixture fixture = fixture();
        List<MembershipDtos.View> definitions = new ArrayList<>();
        for (int i = 0; i < 21; i++) {
            definitions.add(membership("分页会员 " + i, "分页权益 " + i));
        }
        for (int i = 0; i < 21; i++) {
            customerMemberships.add(fixture.founder(), fixture.customerId(),
                    definitions.get(i).id());
            jdbc.update("update customer_membership set updated_at=? where customer_id=? "
                            + "and membership_id=?",
                    Timestamp.from(java.time.Instant.parse("2026-01-01T00:00:00Z")
                            .plusSeconds(i)), fixture.customerId(), definitions.get(i).id());
        }

        PageResult<CustomerDtos.BenefitsItem> first = customerMemberships.list(
                fixture.founder(), fixture.customerId(), 0, 20);
        PageResult<CustomerDtos.BenefitsItem> second = customerMemberships.list(
                fixture.founder(), fixture.customerId(), 1, 20);
        assertEquals(21, first.total());
        assertEquals(20, first.items().size());
        assertFalse(first.last());
        assertEquals(1, second.items().size());
        assertTrue(second.last());
        assertEquals("分页会员 20", first.items().get(0).name());
        assertEquals("分页会员 1", first.items().get(19).name());
        assertEquals("分页会员 0", second.items().get(0).name());
        for (int i = 1; i < first.items().size(); i++) {
            assertFalse(first.items().get(i).updatedAt()
                    .isAfter(first.items().get(i - 1).updatedAt()));
        }

        PermissionEvaluator.UserFact employee = user(Role.EMPLOYEE);
        customerUsers.create(fixture.founder(), fixture.customerId(), new CustomerDtos.CustomerUserCreateRequest(employee.id(), false, false, false, true, null));
        PageResult<CustomerDtos.BenefitsItem> employeePage = customerMemberships.list(employee,
                fixture.customerId(), 1, 20);
        assertEquals(1, employeePage.items().size());
        CustomerDtos.BenefitsItem item = employeePage.items().get(0);
        assertEquals("分页会员 0", item.name());
        assertEquals("分页权益 0", item.benefitsContent());
        assertTrue(java.util.Arrays.stream(CustomerDtos.BenefitsItem.class.getRecordComponents())
                .noneMatch(component -> List.of("contractNo", "signedOn", "startsOn", "endsOn",
                        "disabledAt", "status").contains(component.getName())));
        assertEquals(403, statusOf(() -> customerMemberships.list(
                user(Role.EMPLOYEE), fixture.customerId(), 0, 20)));
    }

    @Test
    @DisplayName("仓储仅暴露deleteByCustomerIdAndMembershipId且无通用delete")
    void repositoryExposesOnlyNarrowPhysicalDelete() {
        List<String> deletes = java.util.Arrays.stream(CustomerMembershipRepository.class.getMethods())
                .map(Method::getName)
                .filter(name -> name.toLowerCase(java.util.Locale.ROOT).contains("delete"))
                .toList();
        assertEquals(List.of("deleteByCustomerIdAndMembershipId"), deletes);
        assertTrue(java.util.Arrays.stream(CustomerMembershipRepository.class.getMethods())
                .noneMatch(method -> method.getName().equals("delete")
                        || method.getName().equals("deleteById")
                        || method.getName().equals("deleteAll")));
    }

    @Test
    @DisplayName("移除关系物理删除且无停用历史")
    void removePhysicallyDeletesOnlyThePairAndLeavesOtherFacts() {
        Fixture fixture = fixture();
        MembershipDtos.View first = membership("物理移除甲", "权益甲");
        MembershipDtos.View second = membership("物理移除乙", "权益乙");
        CustomerDtos.BenefitsItem firstRelation = customerMemberships.add(fixture.founder(),
                fixture.customerId(), first.id());
        CustomerDtos.BenefitsItem secondRelation = customerMemberships.add(fixture.founder(),
                fixture.customerId(), second.id());

        customerMemberships.remove(fixture.founder(), fixture.customerId(), first.id());

        assertEquals(0, jdbc.queryForObject(
                "select count(*) from customer_membership where id=?",
                Integer.class, firstRelation.relationId()));
        assertEquals(1, jdbc.queryForObject(
                "select count(*) from customer_membership where id=?",
                Integer.class, secondRelation.relationId()));
        assertEquals(1, jdbc.queryForObject(
                "select count(*) from customer where id=?", Integer.class, fixture.customerId()));
        assertEquals(2, jdbc.queryForObject(
                "select count(*) from membership where id in (?,?)", Integer.class,
                first.id(), second.id()));
        assertEquals(0, jdbc.queryForObject(
                "select count(*) from information_schema.columns where table_schema=database() "
                        + "and table_name='customer_membership' and column_name in "
                        + "('disabled_at','created_at','contract_no','signed_on','starts_on','ends_on')",
                Integer.class));
        assertEquals(0, customerMemberships.list(fixture.founder(), fixture.customerId(), 0, 20)
                .items().stream().filter(item -> item.relationId() == firstRelation.relationId())
                .count());
    }

    private Fixture fixture() {
        founder = user(Role.FOUNDER);
        long customerId = ((Number) customers.create(founder, new CustomerDtos.CreateRequest(
                "当前会员客户", "ENTERPRISE", "联系人", "13800000000", null, null))
                .get("id")).longValue();
        customerIds.add(customerId);
        return new Fixture(founder, customerId);
    }

    private PermissionEvaluator.UserFact user(Role role) {
        PermissionEvaluator.UserFact user = users.create(role);
        userIds.add(user.id());
        return user;
    }

    private MembershipDtos.View membership(String name, String benefits) {
        MembershipDtos.View membership = memberships.create(founder,
                new MembershipDtos.Write(name, benefits));
        membershipIds.add(membership.id());
        return membership;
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

    private static String placeholders(int count) {
        return String.join(",", java.util.Collections.nCopies(count, "?"));
    }

    private record Fixture(PermissionEvaluator.UserFact founder, long customerId) {
    }
}
