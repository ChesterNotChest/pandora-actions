package com.pandora.server.tests.CustomerTaskTest;

import com.pandora.server.repositories.CustomerRepository.CustomerRepository;
import com.pandora.server.repositories.CustomerTaskRepository.CustomerTaskRepository;
import com.pandora.server.repositories.CustomerUserRepository.CustomerUserRepository;
import com.pandora.server.repositories.TaskRepository.TaskRepository;
import com.pandora.server.requests.CustomerDtos;
import com.pandora.server.requests.TaskAccessSnapshot;
import com.pandora.server.requests.TaskCreateRequest;
import com.pandora.server.requests.TaskSubmissionResponse;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.services.AdminAuditLogModule.AuditAppender;
import com.pandora.server.services.CustomerService;
import com.pandora.server.services.CustomerTaskService;
import com.pandora.server.services.CustomerUserService;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.services.TagService;
import com.pandora.server.services.TaskService;
import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.tests.TaskTest.TaskFixture;
import com.pandora.server.tests.shared.ModuleTestConfiguration;
import com.pandora.server.tests.shared.TestDatabaseFixtures;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.Timeout;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.mockito.stubbing.Answer;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.context.annotation.Import;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.bean.override.mockito.MockitoSpyBean;

import java.time.ZoneOffset;
import java.util.Collections;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicBoolean;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyLong;
import static org.mockito.ArgumentMatchers.argThat;
import static org.mockito.Mockito.doAnswer;
import static org.mockito.Mockito.mockingDetails;
import static org.mockito.Mockito.verify;

/**
 * 创建任务原子写入客户关系的真实 MySQL 场景。
 *
 * <p>任务、关联人、初始标签与客户关系走同一服务事务；本类验证提交、回滚、
 * 锁后授权复核、任务 edit 错误保持既有类别，以及客户写入不制造审核/通知事实。
 * 仅在隔离的 {@code pandora_feature_a_test} 库运行，绝不触碰共享库。
 */
@SpringBootTest
@ActiveProfiles("test")
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
@Import(ModuleTestConfiguration.class)
public class TaskCreateCustomerTransactionMysqlTest {

    @Autowired TaskService tasks;
    @Autowired CustomerTaskService customerTasks;
    @Autowired CustomerService customers;
    @Autowired CustomerUserService customerUsers;
    @Autowired TagService tags;
    @Autowired JdbcTemplate jdbc;
    @Autowired ModuleTestConfiguration.TestUsers users;

    @MockitoSpyBean CustomerRepository customerRepository;
    @MockitoSpyBean CustomerUserRepository customerUserRepository;
    @MockitoSpyBean CustomerTaskRepository customerTaskRepository;
    @MockitoSpyBean TaskRepository taskRepository;
    @MockitoSpyBean AuditAppender auditAppender;

    private final String prefix = "fix-create-customers-" + UUID.randomUUID() + "-";
    private final Set<Long> userIds = new HashSet<>();
    private final Set<Long> taskIds = new HashSet<>();
    private final Set<Long> customerIds = new HashSet<>();
    private final Set<Long> tagIds = new HashSet<>();

    private Answer<?> customerUserDefaultAnswer;
    private Answer<?> taskDefaultAnswer;

    @BeforeEach
    void captureDelegates() {
        assertNotNull(mockingDetails(customerRepository).getMockCreationSettings());
        assertNotNull(mockingDetails(customerUserRepository).getMockCreationSettings());
        assertNotNull(mockingDetails(customerTaskRepository).getMockCreationSettings());
        assertNotNull(mockingDetails(taskRepository).getMockCreationSettings());
        assertNotNull(mockingDetails(auditAppender).getMockCreationSettings());
        customerUserDefaultAnswer = mockingDetails(customerUserRepository)
                .getMockCreationSettings().getDefaultAnswer();
        taskDefaultAnswer = mockingDetails(taskRepository)
                .getMockCreationSettings().getDefaultAnswer();
    }

    @AfterEach
    void cleanup() {
        TestDatabaseFixtures.requireIsolatedDatabase(jdbc);
        if (!taskIds.isEmpty()) {
            Object[] ids = taskIds.toArray();
            String in = placeholders(ids.length);
            jdbc.update("delete from notification_user where notification_id in "
                    + "(select id from notification where target_id in (" + in + "))", ids);
            jdbc.update("delete from notification where target_id in (" + in + ")", ids);
            jdbc.update("delete from task_version where task_id in (" + in + ")", ids);
            jdbc.update("delete from customer_task where task_id in (" + in + ")", ids);
            jdbc.update("delete from tag_target where target_type='TASK' and target_id in ("
                    + in + ")", ids);
            jdbc.update("delete from task_user where task_id in (" + in + ")", ids);
            jdbc.update("delete from business_audit_log where target_type='TASK' and target_id in ("
                    + in + ")", ids);
            jdbc.update("delete from business_audit_log where related_type='TASK' and related_id in ("
                    + in + ")", ids);
            jdbc.update("delete from task where id in (" + in + ")", ids);
        }
        if (!customerIds.isEmpty()) {
            Object[] ids = customerIds.toArray();
            String in = placeholders(ids.length);
            jdbc.update("delete from customer_task where customer_id in (" + in + ")", ids);
            jdbc.update("delete from customer_user where customer_id in (" + in + ")", ids);
            jdbc.update("delete from customer where id in (" + in + ")", ids);
            jdbc.update("delete from business_audit_log where target_type='CUSTOMER' and target_id in ("
                    + in + ")", ids);
        }
        if (!tagIds.isEmpty()) {
            Object[] ids = tagIds.toArray();
            String in = placeholders(ids.length);
            jdbc.update("delete from tag_target where tag_id in (" + in + ")", ids);
            jdbc.update("delete from tag where tag_id in (" + in + ")", ids);
        }
        if (!userIds.isEmpty()) {
            Object[] ids = userIds.toArray();
            jdbc.update("delete from business_audit_log where actor_user_id in ("
                    + placeholders(ids.length) + ")", ids);
        }
        users.cleanupDatabase();
        taskIds.clear();
        customerIds.clear();
        tagIds.clear();
        userIds.clear();
    }

    @Test
    @DisplayName("合法客户随创建写入")
    void authorizedCustomersWrittenWithTaskAtomically() {
        Fixture f = fixture();
        long first = customer(f.founder(), "创建客户甲");
        long second = customer(f.founder(), "创建客户乙");
        grantAll(f.founder(), first, f.owner());
        grantAll(f.founder(), second, f.owner());
        long tagId = tag(f.founder(), "创建初始标签");

        TaskSubmissionResponse created = tasks.create(f.owner().id(),
                request(f.owner().id(), f.assignee().id(),
                        List.of(tagId), List.of(first, second)));
        taskIds.add(created.task().id());

        assertEquals(1, count("select count(*) from task where id=?", created.task().id()));
        assertEquals(1, count("select count(*) from task_user where task_id=? and disabled=0",
                created.task().id()));
        assertEquals(1, count("select count(*) from tag_target where target_type='TASK' "
                + "and target_id=? and tag_id=? and disabled=0", created.task().id(), tagId));
        assertEquals(2, count("select count(*) from customer_task where task_id=?",
                created.task().id()));
        assertEquals(2, customerTasks.customers(f.owner().id(), created.task().id(), 0, 20)
                .total());

        // 创建请求是唯一写入路径：没有额外调用创建后绑定端点，关系已随任务提交。
        assertEquals(List.of(first, second), jdbc.queryForList(
                "select customer_id from customer_task where task_id=? order by customer_id",
                Long.class, created.task().id()));
    }

    @Test
    @DisplayName("空数组或缺省 customerIds 不建关系")
    void omittedOrEmptyCustomerIdsCreateTaskWithoutRelations() {
        Fixture f = fixture();
        TaskSubmissionResponse omitted = tasks.create(f.owner().id(),
                rawRequest(f.owner().id(), f.assignee().id(), null));
        taskIds.add(omitted.task().id());
        TaskSubmissionResponse empty = tasks.create(f.owner().id(),
                rawRequest(f.owner().id(), f.assignee().id(), List.of()));
        taskIds.add(empty.task().id());

        assertEquals(0, count("select count(*) from customer_task where task_id in (?,?)",
                omitted.task().id(), empty.task().id()));
    }

    @Test
    @DisplayName("重复customerIds去重后写一条")
    void duplicateCustomerIdsCreateOneRelation() {
        Fixture f = fixture();
        long customerId = customer(f.founder(), "重复客户");
        grantAll(f.founder(), customerId, f.owner());

        TaskSubmissionResponse created = tasks.create(f.owner().id(),
                request(f.owner().id(), f.assignee().id(), null,
                        List.of(customerId, customerId)));
        taskIds.add(created.task().id());

        assertEquals(1, count("select count(*) from customer_task where task_id=? and customer_id=?",
                created.task().id(), customerId));
    }

    @Test
    @DisplayName("混合customerIds按首次出现保序")
    void mixedDuplicateCustomerIdsKeepFirstOccurrenceSet() {
        Fixture f = fixture();
        long first = customer(f.founder(), "混合客户甲");
        long second = customer(f.founder(), "混合客户乙");
        long third = customer(f.founder(), "混合客户丙");
        grantAll(f.founder(), first, f.owner());
        grantAll(f.founder(), second, f.owner());
        grantAll(f.founder(), third, f.owner());

        TaskSubmissionResponse created = tasks.create(f.owner().id(),
                request(f.owner().id(), f.assignee().id(), null,
                        List.of(first, second, first, third)));
        taskIds.add(created.task().id());

        assertEquals(3, count("select count(*) from customer_task where task_id=?",
                created.task().id()));
        assertEquals(1, count("select count(*) from customer_task where task_id=? and customer_id=?",
                created.task().id(), first));
        assertEquals(List.of(first, second, third), jdbc.queryForList(
                "select customer_id from customer_task where task_id=? order by customer_id",
                Long.class, created.task().id()));
    }

    @Test
    @DisplayName("任一客户无权整单回滚")
    void anyUnauthorizedCustomerRollsBackWholeCreate() {
        Fixture f = fixture();
        long granted = customer(f.founder(), "回滚客户甲");
        long unauthorized = customer(f.founder(), "回滚客户乙");
        grantAll(f.founder(), granted, f.owner());
        long tagId = tag(f.founder(), "回滚标签");
        String name = prefix + "回滚";

        BusinessException failure = assertThrows(BusinessException.class,
                () -> tasks.create(f.owner().id(),
                        requestNamed(name, f.owner().id(), f.assignee().id(),
                                List.of(tagId), List.of(granted, unauthorized))));
        assertEquals(400, failure.status());
        assertEquals("VALIDATION_FAILED", failure.code());
        assertTrue(failure.fields().containsKey("customerIds"));

        assertNoCreatedFacts(name);
    }

    @Test
    @Timeout(60)
    @DisplayName("预检后撤销并发返回客户字段错误")
    void revocationAfterPrecheckIsRejectedByLockedGrantRead() throws Exception {
        Fixture f = fixture();
        long preserved = customer(f.founder(), "并发保留客户");
        long revoked = customer(f.founder(), "并发撤销客户");
        grantAll(f.founder(), preserved, f.owner());
        grantAll(f.founder(), revoked, f.owner());
        long tagId = tag(f.founder(), "并发回滚标签");
        String name = prefix + "并发撤销";

        CountDownLatch prechecked = new CountDownLatch(1);
        CountDownLatch releaseCreate = new CountDownLatch(1);
        AtomicBoolean block = new AtomicBoolean(true);
        doAnswer(invocation -> {
            Object result = customerUserDefaultAnswer.answer(invocation);
            if (block.compareAndSet(true, false)) {
                prechecked.countDown();
                assertTrue(releaseCreate.await(10, TimeUnit.SECONDS), "等待并发撤销超时");
            }
            return result;
        }).when(customerUserRepository).findActiveGrantSnapshots(anyLong(), any(), any());

        ExecutorService pool = Executors.newSingleThreadExecutor();
        try {
            Future<Throwable> pending = pool.submit(() -> {
                try {
                    // 保序 [preserved, revoked]：先写入有效关系，再在迟到撤销上整单回滚。
                    tasks.create(f.owner().id(), requestNamed(name, f.owner().id(),
                            f.assignee().id(), List.of(tagId), List.of(preserved, revoked)));
                    return null;
                } catch (Throwable failure) {
                    return failure;
                }
            });
            assertTrue(prechecked.await(10, TimeUnit.SECONDS), "创建应已通过锁前授权预检");
            customerUsers.remove(f.founder(), revoked, f.owner().id());
            assertEquals(0, jdbc.queryForObject(
                    "select count(*) from customer_user where customer_id=? and user_id=?",
                    Long.class, revoked, f.owner().id()),
                    "人工收回必须物理删除关系行");
            releaseCreate.countDown();

            Throwable failure = pending.get(20, TimeUnit.SECONDS);
            assertNotNull(failure, "撤销先提交后创建必须失败");
            assertTrue(failure instanceof BusinessException, "实际失败为 " + failure);
            BusinessException business = (BusinessException) failure;
            assertEquals(400, business.status());
            assertEquals("VALIDATION_FAILED", business.code());
            assertTrue(business.fields().containsKey("customerIds"));
            // 证明首个有效客户关系曾在失败前被写入，事务随后整体回滚。
            verify(customerTaskRepository).save(argThat(relation ->
                    relation.getCustomerId() == preserved));
            assertNoCreatedFacts(name);
            assertEquals(0, count("select count(*) from customer_task where customer_id in (?,?)",
                    preserved, revoked));
            assertEquals(0, count("select count(*) from tag_target where tag_id=?", tagId));
        } finally {
            releaseCreate.countDown();
            pool.shutdownNow();
        }
    }

    @Test
    @DisplayName("任务edit冲突保持状态冲突")
    void taskEditConflictKeepsExistingConflictCategory() {
        Fixture f = fixture();
        long customerId = customer(f.founder(), "任务冲突客户");
        grantAll(f.founder(), customerId, f.owner());
        String name = prefix + "任务冲突";

        AtomicBoolean injectConflict = new AtomicBoolean(true);
        doAnswer(invocation -> {
            Optional<?> result = (Optional<?>) taskDefaultAnswer.answer(invocation);
            if (!injectConflict.compareAndSet(true, false) || result.isEmpty()) {
                return result;
            }
            TaskAccessSnapshot real = (TaskAccessSnapshot) result.get();
            return Optional.of(new TaskAccessSnapshot(real.id(), real.creatorId(),
                    real.departmentId(), real.responsibleUserId(), TaskStatus.CLOSED));
        }).when(taskRepository).findAccessSnapshotByIdForUpdate(anyLong());

        BusinessException failure = assertThrows(BusinessException.class,
                () -> tasks.create(f.owner().id(), requestNamed(name, f.owner().id(),
                        f.assignee().id(), null, List.of(customerId))));
        assertEquals(409, failure.status());
        assertEquals("STATE_CONFLICT", failure.code());
        assertFalse(failure.fields().containsKey("customerIds"));
        assertNoCreatedFacts(name);
    }

    @Test
    @DisplayName("创始人不能使用全量客户")
    void founderCannotUseCustomerOutsideOwnGrant() {
        Fixture f = fixture();
        long outside = customer(f.founder(), "创始人目录外客户");
        String name = prefix + "创始人越权";

        BusinessException failure = assertThrows(BusinessException.class,
                () -> tasks.create(f.founder().id(), requestNamed(name, f.founder().id(),
                        f.assignee().id(), null, List.of(outside))));
        assertEquals(400, failure.status());
        assertTrue(failure.fields().containsKey("customerIds"));
        assertNoCreatedFacts(name);
        assertEquals(0, count("select count(*) from customer_user where customer_id=? and user_id=?",
                outside, f.founder().id()));
    }

    @Test
    @DisplayName("客户写入不改变审核与通知")
    void customerWriteDoesNotAddReviewOrNotificationFacts() {
        Fixture f = fixture();
        long customerId = customer(f.founder(), "通知不变客户");
        grantAll(f.founder(), customerId, f.owner());

        TaskSubmissionResponse baseline = tasks.create(f.owner().id(),
                rawRequest(f.owner().id(), f.assignee().id(), null));
        taskIds.add(baseline.task().id());
        TaskSubmissionResponse withCustomer = tasks.create(f.owner().id(),
                request(f.owner().id(), f.assignee().id(), null, List.of(customerId)));
        taskIds.add(withCustomer.task().id());

        Map<String, Object> baselineFacts = taskFacts(baseline.task().id());
        Map<String, Object> customerFacts = taskFacts(withCustomer.task().id());
        assertEquals(baselineFacts.get("status"), customerFacts.get("status"));
        assertEquals(baselineFacts.get("responsible_user_id"),
                customerFacts.get("responsible_user_id"));
        assertEquals(baselineFacts.get("completed_time"), customerFacts.get("completed_time"));
        assertEquals(baselineFacts.get("notification_revision"),
                customerFacts.get("notification_revision"));
        assertEquals(count("select count(*) from task_version where task_id=?",
                        baseline.task().id()),
                count("select count(*) from task_version where task_id=?",
                        withCustomer.task().id()));
        assertEquals(count("select count(*) from notification where target_id=?",
                        baseline.task().id()),
                count("select count(*) from notification where target_id=?",
                        withCustomer.task().id()));

        assertEquals(1, count("select count(*) from customer_task where task_id=?",
                withCustomer.task().id()));
    }

    private Fixture fixture() {
        PermissionEvaluator.UserFact founder = user(Role.FOUNDER);
        PermissionEvaluator.UserFact owner = user(Role.EMPLOYEE);
        PermissionEvaluator.UserFact assignee = user(Role.EMPLOYEE);
        PermissionEvaluator.UserFact reviewer = user(Role.DEPARTMENT_HEAD);
        users.subordinate(reviewer.id(), owner.id());
        return new Fixture(founder, owner, assignee, reviewer);
    }

    private PermissionEvaluator.UserFact user(Role role) {
        PermissionEvaluator.UserFact user = users.create(role);
        userIds.add(user.id());
        return user;
    }

    private long customer(PermissionEvaluator.UserFact founder, String name) {
        long id = ((Number) customers.create(founder, new CustomerDtos.CreateRequest(
                name + "-" + UUID.randomUUID(), "ENTERPRISE", "Alice", "13800000000",
                "Road", "Note")).get("id")).longValue();
        customerIds.add(id);
        return id;
    }

    private void grantAll(PermissionEvaluator.UserFact founder, long customerId,
                          PermissionEvaluator.UserFact target) {
        try {
            customerUsers.create(founder, customerId, new CustomerDtos.CustomerUserCreateRequest(
                    target.id(), true, true, true, true, null));
        } catch (BusinessException conflict) {
            if (conflict.status() != 409) {
                throw conflict;
            }
            // 已有有效行：按编辑整单替换四项开关。
            customerUsers.update(founder, customerId, target.id(),
                    new CustomerDtos.CustomerUserWrite(true, true, true, true));
        }
    }

    private long tag(PermissionEvaluator.UserFact founder, String name) {
        long id = tags.create(founder, new com.pandora.server.requests.TagWrite(
                name + "-" + UUID.randomUUID(), "#123456")).tagId();
        tagIds.add(id);
        return id;
    }

    private TaskCreateRequest request(long creator, long assignee, List<Long> tagIds,
                                      List<Long> customerIds) {
        return requestNamed(prefix + "原子-" + UUID.randomUUID(), creator, assignee,
                tagIds, customerIds);
    }

    private TaskCreateRequest requestNamed(String name, long creator, long assignee,
                                           List<Long> tagIds, List<Long> customerIds) {
        return users.inDepartment(creator, rawNamed(name, creator, assignee, tagIds, customerIds));
    }

    private TaskCreateRequest rawRequest(long creator, long assignee, List<Long> customerIds) {
        return rawNamed(prefix + "无客户-" + UUID.randomUUID(), creator, assignee, null, customerIds);
    }

    private TaskCreateRequest rawNamed(String name, long creator, long assignee,
                                       List<Long> tagIds, List<Long> customerIds) {
        return new TaskCreateRequest(name, "详情",
                TaskFixture.at(1).atOffset(ZoneOffset.ofHours(8)),
                TaskFixture.at(5).atOffset(ZoneOffset.ofHours(8)),
                List.of(assignee), null, false, tagIds, customerIds);
    }

    private void assertNoCreatedFacts(String taskName) {
        assertEquals(0, count("select count(*) from task where name=?", taskName));
        assertEquals(0, count("select count(*) from task_user tu join task t on t.id=tu.task_id "
                + "where t.name=?", taskName));
        assertEquals(0, count("select count(*) from tag_target tt join task t on t.id=tt.target_id "
                + "where tt.target_type='TASK' and t.name=?", taskName));
        assertEquals(0, count("select count(*) from customer_task ct join task t on t.id=ct.task_id "
                + "where t.name=?", taskName));
        assertEquals(0, count("select count(*) from notification n join task t on t.id=n.target_id "
                + "where t.name=?", taskName));
    }

    private Map<String, Object> taskFacts(long taskId) {
        return jdbc.queryForMap("select status, responsible_user_id, completed_time,"
                + " notification_revision from task where id=?", taskId);
    }

    private long count(String sql, Object... args) {
        Long value = jdbc.queryForObject(sql, Long.class, args);
        return value == null ? 0 : value;
    }

    private static String placeholders(int count) {
        return String.join(",", Collections.nCopies(count, "?"));
    }

    private record Fixture(PermissionEvaluator.UserFact founder,
                           PermissionEvaluator.UserFact owner,
                           PermissionEvaluator.UserFact assignee,
                           PermissionEvaluator.UserFact reviewer) {
    }
}
