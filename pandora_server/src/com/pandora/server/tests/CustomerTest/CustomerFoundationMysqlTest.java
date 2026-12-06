package com.pandora.server.tests.CustomerTest;

import com.pandora.server.repositories.CustomerMembershipRepository.CustomerMembershipRepository;
import com.pandora.server.repositories.CustomerRepository.CustomerRepository;
import com.pandora.server.repositories.CustomerTaskRepository.CustomerTaskRepository;
import com.pandora.server.repositories.CustomerUserRepository.CustomerUserRepository;
import com.pandora.server.repositories.MembershipRepository.MembershipRepository;
import com.pandora.server.schema.Customer;
import com.pandora.server.schema.CustomerMembership;
import com.pandora.server.schema.CustomerTask;
import com.pandora.server.schema.CustomerType;
import com.pandora.server.schema.CustomerUser;
import com.pandora.server.schema.Membership;
import com.pandora.server.tests.shared.TestDatabaseFixtures;
import jakarta.persistence.EntityManager;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.data.domain.PageRequest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.List;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 客户域持久化事实：当前会员关系严格四列、组合唯一、授权四项 bool 与既有 RESTRICT。
 *
 * <p>这里只验证实体/仓储与真实 MySQL 事实，不重复服务层权限/HTTP 场景。
 */
@SpringBootTest
@ActiveProfiles("test")
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
@Transactional
public class CustomerFoundationMysqlTest {

    private static final long GRANTOR_ID = 830000201L;
    private static final long TARGET_ID = 830000202L;
    private static final long TASK_ID = 830000211L;
    private static final int DEPARTMENT_ID = 830000221;

    @Autowired CustomerRepository customers;
    @Autowired MembershipRepository memberships;
    @Autowired CustomerMembershipRepository customerMemberships;
    @Autowired CustomerUserRepository customerUsers;
    @Autowired CustomerTaskRepository customerTasks;
    @Autowired JdbcTemplate jdbc;
    @Autowired EntityManager em;

    @Test
    @DisplayName("客户类型往返：企业与普通客户字段准确，客户表无会员 id 或资格缓存列")
    void customerTypeRoundTrip() {
        long enterpriseId = saveCustomer(new Customer("星河科技", CustomerType.ENTERPRISE,
                "张三", "13800000000", "上海市浦东新区", "重点客户")).getId();
        long ordinaryId = saveCustomer(new Customer("李四", CustomerType.ORDINARY)).getId();
        em.flush();
        em.clear();

        Customer enterprise = customers.findById(enterpriseId).orElseThrow();
        assertEquals(CustomerType.ENTERPRISE, enterprise.getCustomerType());
        assertEquals("星河科技", enterprise.getName());
        assertEquals("张三", enterprise.getContactName());
        assertEquals("13800000000", enterprise.getContactPhone());
        assertEquals("上海市浦东新区", enterprise.getAddress());
        assertEquals("重点客户", enterprise.getNotes());
        assertNotNull(enterprise.getCreatedAt());
        assertNotNull(enterprise.getUpdatedAt());
        assertTrue(enterprise.getCreatedAt().getNano() % 1_000_000 == 0, "UTC 毫秒精度");

        Customer ordinary = customers.findById(ordinaryId).orElseThrow();
        assertEquals(CustomerType.ORDINARY, ordinary.getCustomerType());
        assertNull(ordinary.getContactName());
        assertNull(ordinary.getContactPhone());
        assertNull(ordinary.getAddress());
        assertNull(ordinary.getNotes());

        // 客户表不得复制会员/资格/编辑派生字段。
        assertEquals(0, jdbc.queryForObject(
                "select count(*) from information_schema.columns "
                        + "where table_schema=database() and table_name='customer' "
                        + "and column_name in ('membership_id','current_member_id','is_member',"
                        + "'current_membership_id','can_edit','department_id')",
                Integer.class));
    }

    @Test
    @DisplayName("会员定义往返：名称与 4000 码点权益正文按定义保存，目录 id ASC")
    void membershipDefinitionRoundTrip() {
        String benefits = "益".repeat(4000);
        Membership first = memberships.save(new Membership("银卡".repeat(32), benefits));
        Membership second = memberships.save(new Membership("金卡", "机场贵宾厅"));
        em.flush();
        em.clear();

        Membership loaded = memberships.findById(first.getId()).orElseThrow();
        assertEquals("银卡".repeat(32), loaded.getName());
        assertEquals(4000, loaded.getBenefitsContent().codePointCount(0,
                loaded.getBenefitsContent().length()));
        assertEquals(benefits, loaded.getBenefitsContent());
        assertNotNull(loaded.getCreatedAt());
        assertNotNull(loaded.getUpdatedAt());
        List<Long> allIds = memberships.findAllByOrderByIdAsc().stream()
                .map(Membership::getId).toList();
        assertTrue(allIds.indexOf(first.getId()) < allIds.indexOf(second.getId()),
                "目录按 id ASC：" + allIds);
    }

    @Test
    @DisplayName("客户会员当前关系四列与唯一组合")
    void customerMembershipCurrentRelationHasFourColumnsAndUniquePair() {
        Customer customer = saveCustomer(new Customer("当前关系客户", CustomerType.ENTERPRISE));
        Membership firstMembership = memberships.save(new Membership("当前会员甲", "权益 A"));
        Membership secondMembership = memberships.save(new Membership("当前会员乙", "权益 B"));

        CustomerMembership first = customerMemberships.save(new CustomerMembership(
                customer.getId(), firstMembership.getId(),
                Instant.parse("2026-01-01T00:00:00.123Z")));
        CustomerMembership second = customerMemberships.save(new CustomerMembership(
                customer.getId(), secondMembership.getId(),
                Instant.parse("2026-01-02T00:00:00.456Z")));
        em.flush();
        em.clear();

        assertEquals(2, customerMemberships.countByCustomerId(customer.getId()));
        List<CustomerMembership> current = customerMemberships
                .findByCustomerIdOrderByUpdatedAtDescIdDesc(customer.getId(),
                        PageRequest.of(0, 20));
        assertEquals(List.of(second.getId(), first.getId()),
                current.stream().map(CustomerMembership::getId).toList(),
                "updatedAt DESC, id DESC");
        assertEquals(secondMembership.getId(), current.get(0).getMembershipId());
        assertEquals(Instant.parse("2026-01-02T00:00:00.456Z"),
                current.get(0).getUpdatedAt());
        assertEquals(1, jdbc.queryForObject(
                "select count(*) from customer_membership where customer_id=? and membership_id=?",
                Integer.class, customer.getId(), firstMembership.getId()));
        assertEquals(List.of("id", "customer_id", "membership_id", "updated_at"),
                jdbc.queryForList("select column_name from information_schema.columns "
                        + "where table_schema=database() and table_name='customer_membership' "
                        + "order by ordinal_position", String.class));
        assertThrows(DataIntegrityViolationException.class, () -> jdbc.update(
                "insert into customer_membership(customer_id,membership_id,updated_at) "
                        + "values (?,?,current_timestamp(3))",
                customer.getId(), firstMembership.getId()));
        assertEquals(2, customerMemberships.countByCustomerId(customer.getId()));
    }

    @Test
    @DisplayName("授权关系：四开关缺省 false，收回时刻谓词与窄删除")
    void customerUserDefaultsAndRevokeAtPredicate() {
        user(GRANTOR_ID, "customer_grantor");
        user(TARGET_ID, "customer_target");
        Customer customer = saveCustomer(new Customer("授权测试客户", CustomerType.ENTERPRISE));

        CustomerUser relation = customerUsers.save(CustomerUser.grant(
                customer.getId(), TARGET_ID, GRANTOR_ID, false, false, false, false));
        em.flush();
        em.clear();

        CustomerUser loaded = customerUsers.findByCustomerIdAndUserId(customer.getId(), TARGET_ID)
                .orElseThrow();
        assertEquals(relation.getId(), loaded.getId());
        assertTrue(loaded.isActiveAt(Instant.now()));
        assertFalse(loaded.isCanViewContact());
        assertFalse(loaded.isCanViewAddress());
        assertFalse(loaded.isCanViewNotes());
        assertFalse(loaded.isCanViewMembership());
        assertEquals(1, customerUsers.findActiveAtByCustomerIdOrderByUserIdAscIdAsc(
                customer.getId(), Instant.now()).size());

        Instant scheduledAt = Instant.parse("2026-05-06T07:08:09.123Z");
        loaded.applyGrants(true, false, false, true);
        loaded.updateRevokeAt(scheduledAt);
        customerUsers.save(loaded);
        em.flush();
        em.clear();

        CustomerUser scheduled = customerUsers.findByCustomerIdAndUserId(customer.getId(), TARGET_ID)
                .orElseThrow();
        assertEquals(scheduledAt, scheduled.getRevokeAt());
        assertTrue(scheduled.isCanViewContact());
        assertTrue(scheduled.isCanViewMembership());
        assertEquals(1, jdbc.queryForObject(
                "select count(*) from customer_user where customer_id=? and user_id=?",
                Integer.class, customer.getId(), TARGET_ID), "预约收回不提前删除关系行");
        assertTrue(scheduled.isActiveAt(scheduledAt.minusMillis(1)));
        assertFalse(scheduled.isActiveAt(scheduledAt));
        assertTrue(customerUsers.findActiveAtByCustomerIdOrderByUserIdAscIdAsc(
                customer.getId(), Instant.now()).isEmpty());
        assertEquals(0, jdbc.queryForObject(
                "select count(*) from information_schema.columns where table_schema=database() "
                        + "and table_name='customer_user' and column_name='disabled_at'",
                Integer.class), "disabled_at 列必须已移除");
        assertEquals(0, jdbc.queryForObject(
                "select count(*) from information_schema.columns where table_schema=database() "
                        + "and table_name='customer_user' and column_name='can_view_contract'",
                Integer.class));
    }

    @Test
    @DisplayName("客户用户唯一键：同一客户与用户不得出现第二行")
    void customerUserUniquePairRejectsSecondRow() {
        user(GRANTOR_ID, "customer_grantor");
        user(TARGET_ID, "customer_target");
        long customerId = saveCustomer(new Customer("唯一键客户", CustomerType.ORDINARY)).getId();
        customerUsers.save(CustomerUser.grant(
                customerId, TARGET_ID, GRANTOR_ID, true, false, false, false));
        em.flush();

        assertThrows(DataIntegrityViolationException.class, () -> jdbc.update(
                "insert into customer_user(customer_id,user_id,granted_by) values (?,?,?)",
                customerId, TARGET_ID, GRANTOR_ID));
    }

    @Test
    @DisplayName("任务客户关系：唯一键、disabled_at 解绑与真实任务/用户引用")
    void customerTaskUniquePairAndLogicalDisable() {
        user(GRANTOR_ID, "customer_task_grantor");
        task(TASK_ID, GRANTOR_ID);
        long customerId = saveCustomer(new Customer("任务客户", CustomerType.ENTERPRISE)).getId();

        CustomerTask relation = customerTasks.save(
                new CustomerTask(customerId, TASK_ID, GRANTOR_ID,
                        Instant.parse("2026-06-01T01:02:03.456Z")));
        em.flush();
        em.clear();

        CustomerTask loaded = customerTasks.findByCustomerIdAndTaskId(customerId, TASK_ID)
                .orElseThrow();
        assertEquals(relation.getId(), loaded.getId());
        assertTrue(loaded.isActive());
        assertEquals(Instant.parse("2026-06-01T01:02:03.456Z"), loaded.getBoundAt());
        assertEquals(1, customerTasks.findByTaskIdAndDisabledAtIsNullOrderByCustomerIdAsc(TASK_ID)
                .size());

        loaded.disable(Instant.parse("2026-06-02T01:02:03.456Z"));
        customerTasks.save(loaded);
        em.flush();
        em.clear();

        CustomerTask unbound = customerTasks.findByCustomerIdAndTaskId(customerId, TASK_ID)
                .orElseThrow();
        assertFalse(unbound.isActive());
        assertEquals(Instant.parse("2026-06-02T01:02:03.456Z"), unbound.getDisabledAt());
        assertEquals(1, jdbc.queryForObject(
                "select count(*) from customer_task where customer_id=? and task_id=?",
                Integer.class, customerId, TASK_ID), "逻辑解绑不得删除关系行");
    }

    @Test
    @DisplayName("任务客户唯一键：同一客户与任务不得出现第二行")
    void customerTaskUniquePairRejectsSecondRow() {
        user(GRANTOR_ID, "customer_task_grantor");
        task(TASK_ID, GRANTOR_ID);
        long customerId = saveCustomer(new Customer("任务唯一键客户", CustomerType.ORDINARY)).getId();
        customerTasks.save(new CustomerTask(customerId, TASK_ID, GRANTOR_ID,
                Instant.parse("2026-06-01T01:02:03.456Z")));
        em.flush();

        assertThrows(DataIntegrityViolationException.class, () -> jdbc.update(
                "insert into customer_task(customer_id,task_id,bound_by,bound_at) values (?,?,?,?)",
                customerId, TASK_ID, GRANTOR_ID, java.sql.Timestamp.valueOf("2026-06-01 01:02:03.456")));
    }

    @Test
    @DisplayName("真实外键全部 RESTRICT：被引用客户、会员、用户与任务均不可物理删除")
    void foreignKeysRestrictPhysicalDelete() {
        user(GRANTOR_ID, "customer_fk_grantor");
        user(TARGET_ID, "customer_fk_target");
        task(TASK_ID, GRANTOR_ID);
        Customer customer = saveCustomer(new Customer("外键客户", CustomerType.ENTERPRISE));
        Membership membership = memberships.save(new Membership("外键会员", "权益"));
        customerMemberships.save(new CustomerMembership(customer.getId(), membership.getId(),
                Instant.parse("2026-01-01T00:00:00Z")));
        customerUsers.save(CustomerUser.grant(
                customer.getId(), TARGET_ID, GRANTOR_ID, true, true, true, true));
        customerTasks.save(new CustomerTask(customer.getId(), TASK_ID, GRANTOR_ID,
                Instant.parse("2026-06-01T01:02:03.456Z")));
        em.flush();

        assertThrows(DataIntegrityViolationException.class, () -> jdbc.update(
                "delete from customer where id=?", customer.getId()));
        assertThrows(DataIntegrityViolationException.class, () -> jdbc.update(
                "delete from membership where id=?", membership.getId()));
        assertThrows(DataIntegrityViolationException.class, () -> jdbc.update(
                "delete from app_user where user_id=?", TARGET_ID));
        assertThrows(DataIntegrityViolationException.class, () -> jdbc.update(
                "delete from task where id=?", TASK_ID));

        assertEquals(1, jdbc.queryForObject(
                "select count(*) from customer where id=?", Integer.class, customer.getId()));
        assertEquals(1, jdbc.queryForObject(
                "select count(*) from customer_membership where customer_id=?",
                Integer.class, customer.getId()));
        assertEquals(1, jdbc.queryForObject(
                "select count(*) from customer_user where customer_id=?",
                Integer.class, customer.getId()));
        assertEquals(1, jdbc.queryForObject(
                "select count(*) from customer_task where customer_id=?",
                Integer.class, customer.getId()));
    }

    private Customer saveCustomer(Customer customer) {
        return customers.save(customer);
    }

    private void user(long userId, String username) {
        TestDatabaseFixtures.upsertUser(jdbc, userId, username, "客户测试用户", "员工");
    }

    private void task(long taskId, long responsibleUserId) {
        jdbc.update("insert into department(dept_id, dept_name, leader_id, status, created_at, updated_at) "
                        + "values (?, ?, null, 'ENABLED', current_timestamp(3), current_timestamp(3))",
                DEPARTMENT_ID, "客户测试部");
        jdbc.update("insert into task(id, name, detail, creator_id, department_id, responsible_user_id, "
                        + "start_time, end_time, effective_end_time, status, all_day, created_time) "
                        + "values (?, '客户测试任务', null, ?, ?, ?, "
                        + "'2026-06-01 00:00:00.000', '2026-06-02 00:00:00.000', "
                        + "'2026-06-02 00:00:00.000', 'IN_PROGRESS', false, '2026-06-01 00:00:00.000')",
                taskId, responsibleUserId, DEPARTMENT_ID, responsibleUserId);
    }
}
