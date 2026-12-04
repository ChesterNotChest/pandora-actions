package com.pandora.server.tests.CustomerTest;

import com.pandora.server.requests.CustomerDtos;
import com.pandora.server.requests.MembershipDtos;
import com.pandora.server.schema.Role;
import com.pandora.server.services.CustomerMembershipService;
import com.pandora.server.services.CustomerService;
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

import java.util.HashSet;
import java.util.Map;
import java.util.Set;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 客户当前会员关系增删审计：固定动作/客户目标、真实终态、拒绝与幂等不伪造成功。
 */
@SpringBootTest
@ActiveProfiles("test")
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
@Import(ModuleTestConfiguration.class)
public class CustomerMembershipAuditTest {

    @Autowired CustomerMembershipService customerMemberships;
    @Autowired CustomerService customers;
    @Autowired MembershipService memberships;
    @Autowired JdbcTemplate jdbc;
    @Autowired ModuleTestConfiguration.TestUsers users;

    private final Set<Long> userIds = new HashSet<>();
    private final Set<Long> customerIds = new HashSet<>();
    private final Set<Long> membershipIds = new HashSet<>();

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
    @DisplayName("增删各一条审计且目标为客户")
    void addAndRemoveEachWriteOneAuditTargetingCustomer() {
        Fixture fixture = fixture();
        MembershipDtos.View membership = membership(fixture.founder(), "审计关系会员", "机密权益正文");

        CustomerDtos.BenefitsItem relation = customerMemberships.add(fixture.founder(),
                fixture.customerId(), membership.id());
        Map<String, Object> added = latestAudit("CUSTOMER_MEMBERSHIP_ADD", fixture.founder().id());
        assertEquals(true, added.get("success"));
        assertEquals("CUSTOMER", added.get("target_type"));
        assertEquals(fixture.customerId(), ((Number) added.get("target_id")).longValue());
        assertEquals("{}", added.get("before_json"));
        String addAfter = String.valueOf(added.get("after_json"));
        assertTrue(addAfter.contains("\"relationId\":" + relation.relationId()));
        assertTrue(addAfter.contains("\"membershipId\":" + membership.id()));
        assertTrue(addAfter.contains("\"name\":\"审计关系会员\""));
        assertFalse(addAfter.contains("机密权益正文"));
        assertFalse(addAfter.contains("contractNo"));
        assertFalse(addAfter.contains("signedOn"));
        assertFalse(addAfter.contains("startsOn"));
        assertFalse(addAfter.contains("endsOn"));

        customerMemberships.remove(fixture.founder(), fixture.customerId(), membership.id());
        Map<String, Object> removed = latestAudit("CUSTOMER_MEMBERSHIP_REMOVE",
                fixture.founder().id());
        assertEquals(true, removed.get("success"));
        assertEquals("CUSTOMER", removed.get("target_type"));
        assertEquals(fixture.customerId(), ((Number) removed.get("target_id")).longValue());
        String removeBefore = String.valueOf(removed.get("before_json"));
        assertTrue(removeBefore.contains("\"relationId\":" + relation.relationId()));
        assertTrue(removeBefore.contains("\"membershipId\":" + membership.id()));
        assertFalse(removeBefore.contains("机密权益正文"));
        assertNull(removed.get("after_json"));
        assertEquals(1, count("select count(*) from business_audit_log "
                + "where action_code='CUSTOMER_MEMBERSHIP_ADD' and target_id=? and success=true",
                fixture.customerId()));
        assertEquals(1, count("select count(*) from business_audit_log "
                + "where action_code='CUSTOMER_MEMBERSHIP_REMOVE' and target_id=? and success=true",
                fixture.customerId()));
    }

    @Test
    @DisplayName("非创始人拒绝与幂等请求审计真实结果")
    void rejectedAndIdempotentRequestsAuditTheirTrueOutcome() {
        Fixture fixture = fixture();
        MembershipDtos.View membership = membership(fixture.founder(), "幂等审计会员", "权益");
        PermissionEvaluator.UserFact employee = user(Role.EMPLOYEE);

        assertEquals(403, statusOf(() -> customerMemberships.add(employee,
                fixture.customerId(), membership.id())));
        Map<String, Object> rejectedAdd = latestAudit("CUSTOMER_MEMBERSHIP_ADD", employee.id());
        assertEquals(false, rejectedAdd.get("success"));
        assertEquals("FORBIDDEN", rejectedAdd.get("error_code"));
        assertEquals("CUSTOMER", rejectedAdd.get("target_type"));
        assertEquals(fixture.customerId(), ((Number) rejectedAdd.get("target_id")).longValue());
        assertNull(rejectedAdd.get("after_json"));

        assertEquals(403, statusOf(() -> customerMemberships.remove(employee,
                fixture.customerId(), membership.id())));
        Map<String, Object> rejectedRemove = latestAudit("CUSTOMER_MEMBERSHIP_REMOVE",
                employee.id());
        assertEquals(false, rejectedRemove.get("success"));
        assertEquals("FORBIDDEN", rejectedRemove.get("error_code"));

        long missingMembership = Long.MAX_VALUE - 71;
        assertEquals(404, statusOf(() -> customerMemberships.add(fixture.founder(),
                fixture.customerId(), missingMembership)));
        Map<String, Object> missing = latestAudit("CUSTOMER_MEMBERSHIP_ADD",
                fixture.founder().id());
        assertEquals(false, missing.get("success"));
        assertEquals("NOT_FOUND", missing.get("error_code"));
        assertEquals(0, count("select count(*) from customer_membership where customer_id=?",
                fixture.customerId()));

        CustomerDtos.BenefitsItem relation = customerMemberships.add(fixture.founder(),
                fixture.customerId(), membership.id());
        customerMemberships.add(fixture.founder(), fixture.customerId(), membership.id());
        assertEquals(1, count("select count(*) from customer_membership where customer_id=?",
                fixture.customerId()));
        assertEquals(2, count("select count(*) from business_audit_log "
                        + "where action_code='CUSTOMER_MEMBERSHIP_ADD' and target_id=? and success=true",
                fixture.customerId()));

        customerMemberships.remove(fixture.founder(), fixture.customerId(), membership.id());
        customerMemberships.remove(fixture.founder(), fixture.customerId(), membership.id());
        assertEquals(0, count("select count(*) from customer_membership where customer_id=?",
                fixture.customerId()));
        assertEquals(2, count("select count(*) from business_audit_log "
                        + "where action_code='CUSTOMER_MEMBERSHIP_REMOVE' and target_id=? and success=true",
                fixture.customerId()));
        assertEquals(2, count("select count(*) from business_audit_log "
                        + "where action_code='CUSTOMER_MEMBERSHIP_REMOVE' and target_id=? "
                        + "and success=true and after_json is null", fixture.customerId()));
        assertEquals(1, count("select count(*) from business_audit_log "
                        + "where action_code='CUSTOMER_MEMBERSHIP_REMOVE' and target_id=? "
                        + "and success=true and before_json='{}'", fixture.customerId()));
        assertEquals(1, count("select count(*) from business_audit_log "
                        + "where action_code='CUSTOMER_MEMBERSHIP_REMOVE' and target_id=? "
                        + "and success=true and JSON_EXTRACT(before_json,'$.relationId') is not null",
                fixture.customerId()));
        assertNotNull(relation);
    }

    @Test
    @Timeout(60)
    @DisplayName("并发正常请求各一条成功审计且关系唯一")
    void concurrentAddsCreateOneRelationAndOneAuditPerRequest() throws Exception {
        Fixture fixture = fixture();
        MembershipDtos.View membership = membership(fixture.founder(), "并发审计会员", "权益");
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
            assertEquals(left.get(30, TimeUnit.SECONDS).relationId(),
                    right.get(30, TimeUnit.SECONDS).relationId());
        } finally {
            pool.shutdownNow();
        }
        assertEquals(1, count("select count(*) from customer_membership where customer_id=? "
                + "and membership_id=?", fixture.customerId(), membership.id()));
        assertEquals(2, count("select count(*) from business_audit_log "
                        + "where action_code='CUSTOMER_MEMBERSHIP_ADD' and target_id=? and success=true",
                fixture.customerId()));
        assertEquals(0, count("select count(*) from business_audit_log "
                        + "where action_code='CUSTOMER_MEMBERSHIP_ADD' and target_id=? and success=false",
                fixture.customerId()));
    }

    private Fixture fixture() {
        PermissionEvaluator.UserFact founder = user(Role.FOUNDER);
        long customerId = ((Number) customers.create(founder, new CustomerDtos.CreateRequest(
                "审计关系客户", "ENTERPRISE", null, "13800000000", null, null))
                .get("id")).longValue();
        customerIds.add(customerId);
        return new Fixture(founder, customerId);
    }

    private PermissionEvaluator.UserFact user(Role role) {
        PermissionEvaluator.UserFact user = users.create(role);
        userIds.add(user.id());
        return user;
    }

    private MembershipDtos.View membership(PermissionEvaluator.UserFact founder, String name,
                                           String benefits) {
        MembershipDtos.View membership = memberships.create(founder,
                new MembershipDtos.Write(name, benefits));
        membershipIds.add(membership.id());
        return membership;
    }

    private Map<String, Object> latestAudit(String action, long actorId) {
        return jdbc.queryForMap("select success,error_code,target_type,target_id,before_json,"
                + "after_json from business_audit_log where action_code=? and actor_user_id=? "
                + "order by id desc limit 1", action, actorId);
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
        return String.join(",", java.util.Collections.nCopies(count, "?"));
    }

    private record Fixture(PermissionEvaluator.UserFact founder, long customerId) {
    }
}
