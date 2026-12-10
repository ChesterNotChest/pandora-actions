package com.pandora.server.tests.CustomerTaskTest;

import com.pandora.server.repositories.CustomerRepository.CustomerRepository;
import com.pandora.server.repositories.CustomerTaskRepository.CustomerTaskRepository;
import com.pandora.server.repositories.CustomerUserRepository.CustomerUserRepository;
import com.pandora.server.repositories.TaskRepository.TaskRepository;
import com.pandora.server.requests.CustomerDtos;
import com.pandora.server.requests.PageResult;
import com.pandora.server.requests.TaskCreateRequest;
import com.pandora.server.requests.TaskReviewRequest.ReviewDecision;
import com.pandora.server.requests.TaskSubmissionResponse;
import com.pandora.server.schema.CustomerTask;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.services.AdminAuditLogModule.AuditAppender;
import com.pandora.server.services.CustomerService;
import com.pandora.server.services.CustomerTaskService;
import com.pandora.server.services.CustomerUserService;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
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
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.bean.override.mockito.MockitoSpyBean;

import java.time.Clock;
import java.time.Instant;
import java.util.ArrayList;
import java.util.Collections;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicBoolean;
import java.util.concurrent.atomic.AtomicReference;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyLong;
import static org.mockito.Mockito.clearInvocations;
import static org.mockito.Mockito.doAnswer;
import static org.mockito.Mockito.doCallRealMethod;
import static org.mockito.Mockito.doThrow;
import static org.mockito.Mockito.mockingDetails;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;

/**
 * 任务—客户连接的真实 MySQL 场景。
 *
 * <p>夹具与断言都走真实服务、事务、Repository 与 MySQL；本类不使用外层测试事务，
 * 这样并发用例能由两条独立连接真实提交/回滚，失败审计也能在业务回滚后独立落库。
 * 每个用例结束只清理本用例建立的关系、客户、任务与测试身份。
 */
@SpringBootTest
@ActiveProfiles("test")
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
@Import(ModuleTestConfiguration.class)
public class CustomerTaskMysqlTest {

    @Autowired CustomerTaskService customerTasks;
    @Autowired CustomerService customers;
    @Autowired CustomerUserService customerUsers;
    @Autowired TaskService tasks;
    @Autowired JdbcTemplate jdbc;
    @Autowired ModuleTestConfiguration.TestUsers users;

    @MockitoSpyBean CustomerRepository customerRepository;
    @MockitoSpyBean CustomerUserRepository customerUserRepository;
    @MockitoSpyBean CustomerTaskRepository customerTaskRepository;
    @MockitoSpyBean AuditAppender auditAppender;
    @MockitoSpyBean TaskRepository taskRepository;
    @MockitoSpyBean Clock clock;

    private final Set<Long> userIds = new HashSet<>();
    private final Set<Long> customerIds = new HashSet<>();
    private final Set<Long> taskIds = new HashSet<>();

    private Answer<?> customerRepositoryAnswer;
    private Answer<?> customerUserRepositoryAnswer;
    private Answer<?> customerTaskRepositoryAnswer;
    private Answer<?> auditAppenderAnswer;

    @BeforeEach
    void captureSpyDelegates() {
        assertNotNull(mockingDetails(customerRepository).getMockCreationSettings(),
                "customerRepository 必须是 Mockito spy");
        assertNotNull(mockingDetails(customerUserRepository).getMockCreationSettings(),
                "customerUserRepository 必须是 Mockito spy");
        assertNotNull(mockingDetails(customerTaskRepository).getMockCreationSettings(),
                "customerTaskRepository 必须是 Mockito spy");
        assertNotNull(mockingDetails(auditAppender).getMockCreationSettings(),
                "auditAppender 必须是 Mockito spy");
        assertNotNull(mockingDetails(taskRepository).getMockCreationSettings(),
                "taskRepository 必须是 Mockito spy");
        customerRepositoryAnswer = mockingDetails(customerRepository)
                .getMockCreationSettings().getDefaultAnswer();
        customerUserRepositoryAnswer = mockingDetails(customerUserRepository)
                .getMockCreationSettings().getDefaultAnswer();
        customerTaskRepositoryAnswer = mockingDetails(customerTaskRepository)
                .getMockCreationSettings().getDefaultAnswer();
        auditAppenderAnswer = mockingDetails(auditAppender)
                .getMockCreationSettings().getDefaultAnswer();
        restoreDelegates();
    }

    @AfterEach
    void cleanup() {
        restoreDelegates();
        TestDatabaseFixtures.requireIsolatedDatabase(jdbc);
        if (!customerIds.isEmpty()) {
            Object[] ids = customerIds.toArray();
            String in = placeholders(ids.length);
            jdbc.update("delete from customer_task where customer_id in (" + in + ")", ids);
            jdbc.update("delete from customer_user where customer_id in (" + in + ")", ids);
            jdbc.update("delete from customer where id in (" + in + ")", ids);
            jdbc.update("delete from business_audit_log where target_type='CUSTOMER' and target_id in ("
                    + in + ")", ids);
        }
        if (!taskIds.isEmpty()) {
            Object[] ids = taskIds.toArray();
            String in = placeholders(ids.length);
            jdbc.update("delete from customer_task where task_id in (" + in + ")", ids);
            jdbc.update("delete from business_audit_log where target_type='TASK' and target_id in ("
                    + in + ")", ids);
            jdbc.update("delete from business_audit_log where related_type='TASK' and related_id in ("
                    + in + ")", ids);
        }
        if (!userIds.isEmpty()) {
            Object[] ids = userIds.toArray();
            String in = placeholders(ids.length);
            jdbc.update("delete from business_audit_log where actor_user_id in (" + in + ")", ids);
        }
        users.cleanupDatabase();
        userIds.clear();
        customerIds.clear();
        taskIds.clear();
    }

    @Test
    @DisplayName("负责人绑定后不重审")
    void bindingDoesNotReopenOrVersionTask() {
        PermissionEvaluator.UserFact founder = user(Role.FOUNDER);
        PermissionEvaluator.UserFact owner = user(Role.EMPLOYEE);
        PermissionEvaluator.UserFact reviewer = user(Role.DEPARTMENT_HEAD);
        long customerId = customer(founder, "绑定不重审客户");
        grantAll(founder, customerId, owner);
        long taskId = ownerTask(owner, reviewer, "绑定不重审任务");
        tasks.review(reviewer.id(), taskId, ReviewDecision.ACCEPT);

        Map<String, Object> before = taskFacts(taskId);
        long versionsBefore = count("select count(*) from task_version where task_id=?", taskId);
        long notificationsBefore = count("select count(*) from notification where target_id=?", taskId);

        customerTasks.bind(owner.id(), taskId, customerId);
        Map<String, Object> bound = relation(customerId, taskId);
        assertNull(bound.get("disabled_at"));
        assertEquals(owner.id(), ((Number) bound.get("bound_by")).longValue());
        assertNotNull(bound.get("bound_at"));

        customerTasks.unbind(owner.id(), taskId, customerId);
        Map<String, Object> unbound = relation(customerId, taskId);
        assertEquals(bound.get("id"), unbound.get("id"));
        assertNotNull(unbound.get("disabled_at"));
        assertEquals(1, count("select count(*) from customer_task where customer_id=? and task_id=?",
                customerId, taskId));

        assertEquals(before, taskFacts(taskId));
        assertEquals(versionsBefore, count("select count(*) from task_version where task_id=?", taskId));
        assertEquals(notificationsBefore,
                count("select count(*) from notification where target_id=?", taskId));
        assertEquals(TaskStatus.IN_PROGRESS,
                TaskStatus.valueOf((String) taskFacts(taskId).get("status")));
    }

    @Test
    @DisplayName("审核人和缺关联的创始人被拒")
    void reviewerAndFounderWithoutCustomerRelationAreRejected() {
        PermissionEvaluator.UserFact founder = user(Role.FOUNDER);
        PermissionEvaluator.UserFact owner = user(Role.EMPLOYEE);
        PermissionEvaluator.UserFact reviewer = user(Role.DEPARTMENT_HEAD);
        long customerId = customer(founder, "拒绝越权客户");
        grantAll(founder, customerId, owner);
        long ownerTaskId = ownerTask(owner, reviewer, "审核人无权任务");
        tasks.review(reviewer.id(), ownerTaskId, ReviewDecision.ACCEPT);

        assertStatus(403, () -> customerTasks.bind(reviewer.id(), ownerTaskId, customerId));
        assertStatus(403, () -> customerTasks.unbind(reviewer.id(), ownerTaskId, customerId));
        assertEquals(0, count("select count(*) from customer_task where task_id=?", ownerTaskId));

        // 创始人确实能编辑自己的任务，但客户 mng 不替代本人 customer_user 关系。
        long founderTaskId = founderTask(founder, "创始人无权任务");
        tasks.edit(founder.id(), founderTaskId, TaskFixture.editRequest(
                "创始人可编辑但仍不能绑客户", TaskFixture.at(2), TaskFixture.at(6)));
        assertStatus(403, () -> customerTasks.bind(founder.id(), founderTaskId, customerId));
        assertStatus(403, () -> customerTasks.unbind(founder.id(), founderTaskId, customerId));
        assertEquals(0, count("select count(*) from customer_task where task_id=?", founderTaskId));
        assertEquals(0, count("select count(*) from customer_user where customer_id=? and user_id=?",
                customerId, founder.id()));
    }

    @Test
    @DisplayName("重复调用与只读任务")
    void duplicateCallsAndReadOnlyTasks() {
        PermissionEvaluator.UserFact founder = user(Role.FOUNDER);
        PermissionEvaluator.UserFact owner = user(Role.EMPLOYEE);
        PermissionEvaluator.UserFact reviewer = user(Role.DEPARTMENT_HEAD);
        long customerId = customer(founder, "幂等客户");
        grantAll(founder, customerId, owner);
        long taskId = ownerTask(owner, reviewer, "幂等任务");
        tasks.review(reviewer.id(), taskId, ReviewDecision.ACCEPT);

        customerTasks.bind(owner.id(), taskId, customerId);
        Map<String, Object> first = relation(customerId, taskId);
        customerTasks.bind(owner.id(), taskId, customerId);
        Map<String, Object> second = relation(customerId, taskId);
        assertEquals(first.get("id"), second.get("id"));
        assertEquals(first.get("bound_by"), second.get("bound_by"));
        assertEquals(first.get("bound_at"), second.get("bound_at"));
        assertEquals(1, count("select count(*) from customer_task where customer_id=? and task_id=?",
                customerId, taskId));

        customerTasks.unbind(owner.id(), taskId, customerId);
        Object firstDisabled = relation(customerId, taskId).get("disabled_at");
        assertNotNull(firstDisabled);
        customerTasks.unbind(owner.id(), taskId, customerId);
        assertEquals(firstDisabled, relation(customerId, taskId).get("disabled_at"));

        for (TaskStatus readOnly : List.of(TaskStatus.CLOSED, TaskStatus.TO_BE_CLOSED)) {
            long statusTask = ownerTask(owner, reviewer, "只读-" + readOnly);
            tasks.review(reviewer.id(), statusTask, ReviewDecision.ACCEPT);
            customerTasks.bind(owner.id(), statusTask, customerId);
            if (readOnly == TaskStatus.CLOSED) {
                tasks.terminate(owner.id(), statusTask);
                tasks.review(reviewer.id(), statusTask, ReviewDecision.ACCEPT);
            } else {
                tasks.terminate(owner.id(), statusTask);
            }
            assertEquals(readOnly, TaskStatus.valueOf(
                    (String) taskFacts(statusTask).get("status")));
            assertStatus(409, () -> customerTasks.bind(owner.id(), statusTask, customerId));
            assertStatus(409, () -> customerTasks.unbind(owner.id(), statusTask, customerId));
            assertNull(relation(customerId, statusTask).get("disabled_at"));
        }

        PermissionEvaluator.UserFact archivedOwner = user(Role.EMPLOYEE);
        long archivedTaskId = archivedTask(archivedOwner, "归档只读任务");
        customerTaskRepository.save(new CustomerTask(customerId, archivedTaskId,
                archivedOwner.id(), Instant.now()));
        assertStatus(404, () -> customerTasks.bind(archivedOwner.id(), archivedTaskId, customerId));
        assertStatus(404, () -> customerTasks.unbind(archivedOwner.id(), archivedTaskId, customerId));
        assertNull(relation(customerId, archivedTaskId).get("disabled_at"));
        verify(taskRepository, never()).findArchivedSnapshotById(anyLong());
    }

    @Test
    @DisplayName("审核人看任务不看客户")
    void reviewerSeesTaskButNotCustomers() {
        PermissionEvaluator.UserFact founder = user(Role.FOUNDER);
        PermissionEvaluator.UserFact owner = user(Role.EMPLOYEE);
        PermissionEvaluator.UserFact reviewer = user(Role.DEPARTMENT_HEAD);
        long customerId = customer(founder, "审核人不可见客户");
        grantAll(founder, customerId, owner);
        long taskId = ownerTask(owner, reviewer, "审核人可见任务");
        customerTasks.bind(owner.id(), taskId, customerId);

        assertNotNull(tasks.detail(reviewer.id(), taskId));
        PageResult<Map<String, Object>> visible = customerTasks.customers(reviewer.id(), taskId,
                0, 20);
        assertEquals(0, visible.total());
        assertTrue(visible.items().isEmpty());
        assertEquals(1, count("select count(*) from customer_task where task_id=?", taskId));
        assertEquals(0, count("select count(*) from customer_user where customer_id=? and user_id=?",
                customerId, reviewer.id()));

        tasks.review(reviewer.id(), taskId, ReviewDecision.REJECT);
        assertEquals(TaskStatus.REJECTED,
                TaskStatus.valueOf((String) taskFacts(taskId).get("status")));
        assertEquals(0, customerTasks.customers(reviewer.id(), taskId, 0, 20).total());
    }

    @Test
    @DisplayName("任务与客户双侧失权")
    void losingTaskOrCustomerViewFiltersTheList() {
        PermissionEvaluator.UserFact founder = user(Role.FOUNDER);
        PermissionEvaluator.UserFact owner = user(Role.EMPLOYEE);
        PermissionEvaluator.UserFact reviewer = user(Role.DEPARTMENT_HEAD);
        long customerId = customer(founder, "双侧失权客户");
        grantAll(founder, customerId, owner);
        long taskId = ownerTask(owner, reviewer, "双侧失权任务");
        tasks.review(reviewer.id(), taskId, ReviewDecision.ACCEPT);
        customerTasks.bind(owner.id(), taskId, customerId);

        assertEquals(1, customerTasks.customers(owner.id(), taskId, 0, 20).total());
        Map<String, Object> factsBefore = taskFacts(taskId);
        long versionsBefore = count("select count(*) from task_version where task_id=?", taskId);
        long notificationsBefore = count("select count(*) from notification where target_id=?", taskId);

        customerUsers.remove(founder, customerId, owner.id());
        PageResult<Map<String, Object>> afterCustomerRevoke = customerTasks.customers(owner.id(),
                taskId, 0, 20);
        assertEquals(0, afterCustomerRevoke.total());
        assertTrue(afterCustomerRevoke.items().isEmpty());
        assertEquals(1, count("select count(*) from customer_task where task_id=?", taskId));
        assertNull(relation(customerId, taskId).get("disabled_at"));

        grantAll(founder, customerId, owner);
        assertEquals(1, customerTasks.customers(owner.id(), taskId, 0, 20).total());

        // 以移出任务部门的事实撤销 task view；任务本身与审核事实不动。
        jdbc.update("update app_user set department_id=null, team_id=null where user_id=?",
                owner.id());
        assertStatus(403, () -> customerTasks.customers(owner.id(), taskId, 0, 20));
        assertEquals(factsBefore, taskFacts(taskId));
        assertEquals(versionsBefore, count("select count(*) from task_version where task_id=?", taskId));
        assertEquals(notificationsBefore,
                count("select count(*) from notification where target_id=?", taskId));
    }

    @Test
    @Timeout(60)
    @DisplayName("收回时刻边界：单次集合读取共用同一 now，不因内部采时差异报 500")
    void singleNowKeepsCollectionTotalAndProjectionConsistentAtExpiryBoundary() {
        PermissionEvaluator.UserFact founder = user(Role.FOUNDER);
        PermissionEvaluator.UserFact owner = user(Role.EMPLOYEE);
        PermissionEvaluator.UserFact reviewer = user(Role.DEPARTMENT_HEAD);
        long customerId = customer(founder, "采时边界客户");
        grantAll(founder, customerId, owner);
        long taskId = ownerTask(owner, reviewer, "采时边界任务");
        tasks.review(reviewer.id(), taskId, ReviewDecision.ACCEPT);
        customerTasks.bind(owner.id(), taskId, customerId);
        // 收回时刻取真实时钟之后的未来值：定时清理按真实时钟不会抢先删除该行。
        Instant expiry = clock.instant().truncatedTo(java.time.temporal.ChronoUnit.MILLIS)
                .plusSeconds(3600);
        CustomerDtos.CustomerUserWrite schedule =
                new CustomerDtos.CustomerUserWrite(true, true, true, true);
        schedule.setRevokeAt(expiry);
        customerUsers.update(founder, customerId, owner.id(), schedule);

        // 时钟停在收回时刻前 1 毫秒；分页返回后、授权投影前推过收回时刻。
        // 旧实现在 count/分页/投影分别采样：客户已进入 rows 但 grants 为空，
        // requireGrant 抛 IllegalStateException（500）；单次读取不受影响。
        AtomicReference<Instant> sampled = new AtomicReference<>(expiry.minusMillis(1));
        doAnswer(invocation -> sampled.get()).when(clock).instant();
        try {
            doAnswer(invocation -> {
                Object result = customerRepositoryAnswer.answer(invocation);
                sampled.set(expiry);
                return result;
            }).when(customerRepository).findTaskCustomers(anyLong(), anyLong(), any(), any());

            PageResult<Map<String, Object>> boundary = customerTasks.customers(owner.id(),
                    taskId, 0, 20);
            assertEquals(1, boundary.total());
            assertEquals(1, boundary.items().size());
            assertEquals(customerId, ((Number) boundary.items().get(0).get("id")).longValue());
            assertNotNull(boundary.items().get(0).get("contact"),
                    "投影必须按同一时刻的授权快照携带资料，不得因采时差异丢失");

            // now == revoke_at 即失权：同一集合读取即时为空，集合/total 一致且不报错。
            sampled.set(expiry);
            PageResult<Map<String, Object>> afterExpiry = customerTasks.customers(owner.id(),
                    taskId, 0, 20);
            assertEquals(0, afterExpiry.total());
            assertTrue(afterExpiry.items().isEmpty());
        } finally {
            doAnswer(customerRepositoryAnswer).when(customerRepository)
                    .findTaskCustomers(anyLong(), anyLong(), any(), any());
            doCallRealMethod().when(clock).instant();
        }
    }

    @Test
    @Timeout(60)
    @DisplayName("绑定与撤销并发")
    void revocationCommittedFirstRejectsLateBind() throws Exception {
        PermissionEvaluator.UserFact founder = user(Role.FOUNDER);
        PermissionEvaluator.UserFact owner = user(Role.EMPLOYEE);
        PermissionEvaluator.UserFact reviewer = user(Role.DEPARTMENT_HEAD);
        long customerId = customer(founder, "并发撤销客户");
        grantAll(founder, customerId, owner);
        long taskId = ownerTask(owner, reviewer, "并发撤销任务");
        tasks.review(reviewer.id(), taskId, ReviewDecision.ACCEPT);

        CountDownLatch precheckCompleted = new CountDownLatch(1);
        CountDownLatch releaseBind = new CountDownLatch(1);
        AtomicBoolean blockPrecheck = new AtomicBoolean(true);
        doAnswer(invocation -> {
            // 先执行真实的非锁定标量预检（此时仍看到有效授权），再让出线程。
            Object result = customerUserRepositoryAnswer.answer(invocation);
            if (blockPrecheck.compareAndSet(true, false)) {
                precheckCompleted.countDown();
                assertTrue(releaseBind.await(10, TimeUnit.SECONDS), "等待撤销事务提交超时");
            }
            return result;
        }).when(customerUserRepository).findActiveGrantSnapshot(anyLong(), anyLong(), any());

        ExecutorService pool = Executors.newSingleThreadExecutor();
        try {
            Future<Throwable> bind = pool.submit(() -> {
                try {
                    customerTasks.bind(owner.id(), taskId, customerId);
                    return null;
                } catch (Throwable failure) {
                    return failure;
                }
            });
            assertTrue(precheckCompleted.await(10, TimeUnit.SECONDS),
                    "绑定应已通过锁前授权预检");

            // 撤销在绑定取得任何写锁之前提交；绑定随后必须按锁后当前事实拒绝。
            customerUsers.remove(founder, customerId, owner.id());
            assertEquals(0, count("select count(*) from customer_user "
                    + "where customer_id=? and user_id=?", customerId, owner.id()),
                    "人工收回必须在释放绑定线程前已物理删除关系行");
            releaseBind.countDown();

            Throwable failure = bind.get(20, TimeUnit.SECONDS);
            assertNotNull(failure, "撤销先提交后绑定必须失败");
            assertTrue(failure instanceof BusinessException,
                    "失败应为稳定业务错误，实际为 " + failure.getClass().getName() + ": " + failure);
            assertEquals(403, ((BusinessException) failure).status());
            assertEquals(0, count("select count(*) from customer_task where task_id=?", taskId));
            assertEquals(0, count("select count(*) from customer_user "
                    + "where customer_id=? and user_id=?", customerId, owner.id()));
            assertEquals(1, count("select count(*) from business_audit_log where action_code="
                    + "'CUSTOMER_TASK_BIND' and success=false and actor_user_id=?"
                    + " and target_type='CUSTOMER' and target_id=? and related_type='TASK'"
                    + " and related_id=? and error_code='FORBIDDEN'",
                    owner.id(), customerId, taskId));

            // 反向顺序：绑定先提交，随后撤销只影响读取资格，不删除任务关系。
            grantAll(founder, customerId, owner);
            customerTasks.bind(owner.id(), taskId, customerId);
            customerUsers.remove(founder, customerId, owner.id());
            assertNull(relation(customerId, taskId).get("disabled_at"));
            assertEquals(0, customerTasks.customers(owner.id(), taskId, 0, 20).total());
        } finally {
            releaseBind.countDown();
            pool.shutdownNow();
        }
    }

    @Test
    @Timeout(60)
    @DisplayName("解绑后重绑保留唯一行")
    void rebindKeepsOriginalRowAndConcurrentReplayIsIdempotent() throws Exception {
        PermissionEvaluator.UserFact founder = user(Role.FOUNDER);
        PermissionEvaluator.UserFact owner = user(Role.EMPLOYEE);
        PermissionEvaluator.UserFact secondOwner = user(Role.EMPLOYEE);
        PermissionEvaluator.UserFact reviewer = user(Role.DEPARTMENT_HEAD);
        long customerId = customer(founder, "重绑客户");
        grantAll(founder, customerId, owner);
        grantAll(founder, customerId, secondOwner);
        long taskId = ownerTask(owner, reviewer, "重绑任务");
        tasks.review(reviewer.id(), taskId, ReviewDecision.ACCEPT);

        customerTasks.bind(owner.id(), taskId, customerId);
        Map<String, Object> first = relation(customerId, taskId);
        long relationId = ((Number) first.get("id")).longValue();
        customerTasks.unbind(owner.id(), taskId, customerId);
        assertNotNull(relation(customerId, taskId).get("disabled_at"));

        // 新的当前负责人具备任务 edit 与本人客户关系，重绑必须刷新绑定事实。
        Integer departmentId = jdbc.queryForObject(
                "select department_id from task where id=?", Integer.class, taskId);
        jdbc.update("update app_user set department_id=?, team_id=null where user_id=?",
                departmentId, secondOwner.id());
        jdbc.update("update task set responsible_user_id=? where id=?", secondOwner.id(), taskId);
        Map<String, Object> beforeRebind = taskFacts(taskId);
        long versionsBefore = count("select count(*) from task_version where task_id=?", taskId);
        long notificationsBefore = count("select count(*) from notification where target_id=?", taskId);

        customerTasks.bind(secondOwner.id(), taskId, customerId);
        Map<String, Object> rebound = relation(customerId, taskId);
        assertEquals(relationId, ((Number) rebound.get("id")).longValue());
        assertEquals(secondOwner.id(), ((Number) rebound.get("bound_by")).longValue());
        assertNull(rebound.get("disabled_at"));
        assertNotNull(rebound.get("bound_at"));
        assertEquals(1, count("select count(*) from customer_task where customer_id=? and task_id=?",
                customerId, taskId));
        assertEquals(beforeRebind, taskFacts(taskId));
        assertEquals(versionsBefore, count("select count(*) from task_version where task_id=?", taskId));
        assertEquals(notificationsBefore,
                count("select count(*) from notification where target_id=?", taskId));

        Object boundAt = rebound.get("bound_at");
        ExecutorService pool = Executors.newFixedThreadPool(2);
        CountDownLatch start = new CountDownLatch(1);
        List<Future<?>> replays = new ArrayList<>();
        try {
            for (int i = 0; i < 2; i++) {
                replays.add(pool.submit(() -> {
                    start.await();
                    customerTasks.bind(secondOwner.id(), taskId, customerId);
                    return null;
                }));
            }
            start.countDown();
            for (Future<?> replay : replays) {
                replay.get(20, TimeUnit.SECONDS);
            }
        } finally {
            pool.shutdownNow();
        }
        Map<String, Object> afterReplay = relation(customerId, taskId);
        assertEquals(relationId, ((Number) afterReplay.get("id")).longValue());
        assertEquals(secondOwner.id(), ((Number) afterReplay.get("bound_by")).longValue());
        assertEquals(boundAt, afterReplay.get("bound_at"));
        assertNull(afterReplay.get("disabled_at"));
        assertEquals(1, count("select count(*) from customer_task where customer_id=? and task_id=?",
                customerId, taskId));
        assertEquals(beforeRebind, taskFacts(taskId));
    }

    @Test
    @DisplayName("分页补序与候选输入边界")
    void stablePagingAndCandidateKeywordBoundary() {
        PermissionEvaluator.UserFact founder = user(Role.FOUNDER);
        PermissionEvaluator.UserFact owner = user(Role.EMPLOYEE);
        PermissionEvaluator.UserFact reviewer = user(Role.DEPARTMENT_HEAD);
        long taskId = ownerTask(owner, reviewer, "分页排序任务");
        tasks.review(reviewer.id(), taskId, ReviewDecision.ACCEPT);

        long first = customer(founder, "同序客户");
        long second = customer(founder, "同序客户");
        long third = customer(founder, "同序客户");
        for (long id : List.of(first, second, third)) {
            grantAll(founder, id, owner);
            customerTasks.bind(owner.id(), taskId, id);
        }

        PageResult<CustomerDtos.Summary> candidate0 = customerTasks.candidates(owner.id(), taskId,
                "同序客户", 0, 2);
        PageResult<CustomerDtos.Summary> candidate1 = customerTasks.candidates(owner.id(), taskId,
                "同序客户", 1, 2);
        assertEquals(3, candidate0.total());
        assertEquals(3, candidate1.total());
        assertEquals(List.of(first, second), candidate0.items().stream()
                .map(CustomerDtos.Summary::id).toList());
        assertEquals(List.of(third), candidate1.items().stream()
                .map(CustomerDtos.Summary::id).toList());

        PageResult<Map<String, Object>> taskPage0 = customerTasks.customers(owner.id(), taskId, 0, 2);
        PageResult<Map<String, Object>> taskPage1 = customerTasks.customers(owner.id(), taskId, 1, 2);
        assertEquals(3, taskPage0.total());
        assertEquals(3, taskPage1.total());
        assertEquals(List.of(first, second), taskPage0.items().stream()
                .map(item -> ((Number) item.get("id")).longValue()).toList());
        assertEquals(List.of(third), taskPage1.items().stream()
                .map(item -> ((Number) item.get("id")).longValue()).toList());

        String keyword128 = "客".repeat(128);
        long longest = customer(founder, keyword128);
        grantAll(founder, longest, owner);
        PageResult<CustomerDtos.Summary> accepted = customerTasks.candidates(owner.id(), taskId,
                keyword128, 0, 20);
        assertEquals(1, accepted.total());
        assertEquals(longest, accepted.items().get(0).id());

        clearInvocations(customerRepository);
        BusinessException tooLong = assertThrows(BusinessException.class,
                () -> customerTasks.candidates(owner.id(), taskId, "客".repeat(129), 0, 20));
        assertEquals(400, tooLong.status());
        assertTrue(tooLong.fields().containsKey("keyword"));
        verify(customerRepository, never()).findAuthorizedCandidates(any(), anyLong(), any(), any());

        // 客户用户目录的稳定分页仍按 userId ASC,id ASC；同名展示名不影响 userId 顺序。
        PermissionEvaluator.UserFact sameNameFirst = user(Role.EMPLOYEE);
        PermissionEvaluator.UserFact sameNameSecond = user(Role.EMPLOYEE);
        jdbc.update("update app_user set real_name='同名员工' where user_id in (?,?)",
                sameNameFirst.id(), sameNameSecond.id());
        long directoryCustomer = customer(founder, "同名用户目录客户");
        grantAll(founder, directoryCustomer, sameNameFirst);
        grantAll(founder, directoryCustomer, sameNameSecond);
        PageResult<CustomerDtos.CustomerUserView> user0 = customerUsers.page(founder,
                directoryCustomer, 0, 1);
        PageResult<CustomerDtos.CustomerUserView> user1 = customerUsers.page(founder,
                directoryCustomer, 1, 1);
        long lower = Math.min(sameNameFirst.id(), sameNameSecond.id());
        long upper = Math.max(sameNameFirst.id(), sameNameSecond.id());
        assertEquals(lower, user0.items().get(0).userId());
        assertEquals(upper, user1.items().get(0).userId());
    }

    @Test
    @DisplayName("任务内客户六项权限裁剪")
    void 任务内客户六项权限裁剪() {
        PermissionEvaluator.UserFact founder = user(Role.FOUNDER);
        PermissionEvaluator.UserFact owner = user(Role.EMPLOYEE);
        PermissionEvaluator.UserFact reviewer = user(Role.DEPARTMENT_HEAD);
        long customerId = customerWithStats(founder, "任务内六项裁剪客户");
        grantAll(founder, customerId, owner);
        long taskId = ownerTask(owner, reviewer, "任务内六项裁剪任务");
        tasks.review(reviewer.id(), taskId, ReviewDecision.ACCEPT);
        customerTasks.bind(owner.id(), taskId, customerId);

        for (int mask = 0; mask < 4; mask++) {
            boolean activity = (mask & 1) != 0;
            boolean noWin = (mask & 2) != 0;
            customerUsers.update(founder, customerId, owner.id(),
                    new CustomerDtos.CustomerUserWrite(true, true, true, true,
                            activity, noWin));
            Map<String, Object> item = customerTasks.customers(
                    owner.id(), taskId, 0, 20).items().get(0);
            assertEquals(customerId, ((Number) item.get("id")).longValue());
            assertTrue(item.containsKey("contact"));
            assertTrue(item.containsKey("address"));
            assertTrue(item.containsKey("notes"));
            assertTrue(item.containsKey("membershipExpiresOn"));
            assertTrue(item.containsKey("benefitsReturnedAmount"));
            assertEquals(activity, item.containsKey("activityParticipationCount"),
                    "task activity mask=" + mask);
            assertEquals(noWin, item.containsKey("noWinCount"), "task noWin mask=" + mask);
            if (activity) {
                assertEquals(4, item.get("activityParticipationCount"));
            }
            if (noWin) {
                assertEquals(2, item.get("noWinCount"));
            }
            assertFalse(item.containsKey("membershipBenefits"));
        }

        // 创始人客户 mng 不绕过任务内本人有效客户关联。
        assertEquals(0, customerTasks.customers(founder.id(), taskId, 0, 20).total());
    }

    @Test
    @DisplayName("创建前候选只含本人授权")
    void creationCandidatesOnlyContainOwnGrants() {
        PermissionEvaluator.UserFact founder = user(Role.FOUNDER);
        PermissionEvaluator.UserFact owner = user(Role.EMPLOYEE);
        long founderCustomer = customer(founder, "创始人本人候选");
        grantAll(founder, founderCustomer, founder);
        long ownerCustomer = customer(founder, "普通本人候选");
        grantAll(founder, ownerCustomer, owner);
        long outside = customer(founder, "不属于任何创建人的目录客户");

        PageResult<CustomerDtos.Summary> founderPage = customerTasks.creationCandidates(
                founder.id(), null, 0, 20);
        assertEquals(1, founderPage.total());
        assertEquals(founderCustomer, founderPage.items().get(0).id());
        assertFalse(founderPage.items().stream()
                .anyMatch(item -> item.id() == outside));

        PageResult<CustomerDtos.Summary> ownerPage = customerTasks.creationCandidates(
                owner.id(), null, 0, 20);
        assertEquals(1, ownerPage.total());
        assertEquals(ownerCustomer, ownerPage.items().get(0).id());
    }

    @Test
    @DisplayName("创建前候选分页排序与关键词边界")
    void creationCandidatePagingSortAndKeywordBoundary() {
        PermissionEvaluator.UserFact founder = user(Role.FOUNDER);
        PermissionEvaluator.UserFact owner = user(Role.EMPLOYEE);
        long first = customer(founder, "创建候选同名");
        long second = customer(founder, "创建候选同名");
        long third = customer(founder, "创建候选同名");
        for (long customerId : List.of(first, second, third)) {
            grantAll(founder, customerId, owner);
        }

        PageResult<CustomerDtos.Summary> page0 = customerTasks.creationCandidates(
                owner.id(), "创建候选同名", 0, 2);
        PageResult<CustomerDtos.Summary> page1 = customerTasks.creationCandidates(
                owner.id(), "创建候选同名", 1, 2);
        assertEquals(3, page0.total());
        assertEquals(3, page1.total());
        assertEquals(List.of(first, second),
                page0.items().stream().map(CustomerDtos.Summary::id).toList());
        assertEquals(List.of(third),
                page1.items().stream().map(CustomerDtos.Summary::id).toList());

        String keyword128 = "客".repeat(128);
        long longest = customer(founder, keyword128);
        grantAll(founder, longest, owner);
        PageResult<CustomerDtos.Summary> accepted = customerTasks.creationCandidates(
                owner.id(), keyword128, 0, 20);
        assertEquals(1, accepted.total());
        assertEquals(longest, accepted.items().get(0).id());

        clearInvocations(customerRepository);
        BusinessException tooLong = assertThrows(BusinessException.class,
                () -> customerTasks.creationCandidates(owner.id(), "客".repeat(129), 0, 20));
        assertEquals(400, tooLong.status());
        assertTrue(tooLong.fields().containsKey("keyword"));
        verify(customerRepository, never()).findAuthorizedCandidates(any(), anyLong(), any(), any());
    }

    @Test
    @DisplayName("创建前候选不写关系")
    void creationCandidateReadsDoNotWriteFacts() {
        PermissionEvaluator.UserFact owner = user(Role.EMPLOYEE);
        PermissionEvaluator.UserFact founder = user(Role.FOUNDER);
        long customerId = customer(founder, "只读候选客户");
        grantAll(founder, customerId, owner);

        long relationsBefore = count("select count(*) from customer_task");
        long tasksBefore = count("select count(*) from task");
        long customersBefore = count("select count(*) from customer where id=?", customerId);
        long grantsBefore = count(
                "select count(*) from customer_user where customer_id=?", customerId);

        assertEquals(1, customerTasks.creationCandidates(owner.id(), null, 0, 20).total());
        assertEquals(1, customerTasks.creationCandidates(owner.id(), null, 0, 20).total());

        assertEquals(relationsBefore, count("select count(*) from customer_task"));
        assertEquals(tasksBefore, count("select count(*) from task"));
        assertEquals(customersBefore,
                count("select count(*) from customer where id=?", customerId));
        assertEquals(grantsBefore,
                count("select count(*) from customer_user where customer_id=?", customerId));
    }

    @Test
    @DisplayName("关系写失败回滚且失败审计独立记录")
    void relationWriteFailureRollsBackAndAuditsAfterRollback() {
        PermissionEvaluator.UserFact founder = user(Role.FOUNDER);
        PermissionEvaluator.UserFact owner = user(Role.EMPLOYEE);
        PermissionEvaluator.UserFact reviewer = user(Role.DEPARTMENT_HEAD);
        long customerId = customer(founder, "写失败客户");
        grantAll(founder, customerId, owner);
        long taskId = ownerTask(owner, reviewer, "写失败任务");
        tasks.review(reviewer.id(), taskId, ReviewDecision.ACCEPT);

        doThrow(new DataIntegrityViolationException("注入关系写入失败"))
                .when(customerTaskRepository).save(any(CustomerTask.class));

        assertThrows(DataIntegrityViolationException.class,
                () -> customerTasks.bind(owner.id(), taskId, customerId));
        assertEquals(0, count("select count(*) from customer_task where task_id=?", taskId));
        assertEquals(1, count("select count(*) from business_audit_log where action_code="
                + "'CUSTOMER_TASK_BIND' and success=false and actor_user_id=?"
                + " and target_type='CUSTOMER' and target_id=? and related_type='TASK'"
                + " and related_id=?", owner.id(), customerId, taskId));
        assertEquals("INTERNAL_ERROR", jdbc.queryForObject(
                "select error_code from business_audit_log where action_code='CUSTOMER_TASK_BIND'"
                        + " and success=false and actor_user_id=? order by id desc limit 1",
                String.class, owner.id()));
    }

    @Test
    @DisplayName("成功审计追加失败回滚业务且失败审计独立记录")
    void successAuditFailureRollsBackRelationship() {
        PermissionEvaluator.UserFact founder = user(Role.FOUNDER);
        PermissionEvaluator.UserFact owner = user(Role.EMPLOYEE);
        PermissionEvaluator.UserFact reviewer = user(Role.DEPARTMENT_HEAD);
        long customerId = customer(founder, "审计失败客户");
        grantAll(founder, customerId, owner);
        long taskId = ownerTask(owner, reviewer, "审计失败任务");
        tasks.review(reviewer.id(), taskId, ReviewDecision.ACCEPT);

        doThrow(new IllegalStateException("注入成功审计追加失败"))
                .when(auditAppender).appendSuccess(anyLong(), any(), any(), any(), any(), any(),
                        any(), any());

        assertThrows(IllegalStateException.class,
                () -> customerTasks.bind(owner.id(), taskId, customerId));
        assertEquals(0, count("select count(*) from customer_task where task_id=?", taskId));
        assertEquals(1, count("select count(*) from business_audit_log where action_code="
                + "'CUSTOMER_TASK_BIND' and success=false and actor_user_id=?"
                + " and target_type='CUSTOMER' and target_id=? and related_type='TASK'"
                + " and related_id=?", owner.id(), customerId, taskId));
    }

    private void restoreDelegates() {
        if (customerRepositoryAnswer != null) {
            doAnswer(customerRepositoryAnswer).when(customerRepository).lockById(anyLong());
        }
        if (customerUserRepositoryAnswer != null) {
            doAnswer(customerUserRepositoryAnswer).when(customerUserRepository)
                    .findActiveGrantSnapshot(anyLong(), anyLong(), any());
        }
        if (customerTaskRepositoryAnswer != null) {
            doAnswer(customerTaskRepositoryAnswer).when(customerTaskRepository)
                    .save(any(CustomerTask.class));
        }
        if (auditAppenderAnswer != null) {
            doAnswer(auditAppenderAnswer).when(auditAppender).appendSuccess(anyLong(), any(),
                    any(), any(), any(), any(), any(), any());
        }
    }

    private PermissionEvaluator.UserFact user(Role role) {
        PermissionEvaluator.UserFact user = users.create(role);
        userIds.add(user.id());
        return user;
    }

    private long customer(PermissionEvaluator.UserFact founder, String name) {
        long id = ((Number) customers.create(founder, new CustomerDtos.CreateRequest(
                name, "ENTERPRISE", "Alice", "13800000000", "Road", "Note")).get("id")).longValue();
        customerIds.add(id);
        return id;
    }

    private long customerWithStats(PermissionEvaluator.UserFact founder, String name) {
        long id = ((Number) customers.create(founder, new CustomerDtos.CreateRequest(
                name, "ENTERPRISE", "Alice", "13800000000", "Road", "Note",
                java.time.LocalDate.parse("2027-03-31"), "12.34", 4, 2)).get("id")).longValue();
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

    private long ownerTask(PermissionEvaluator.UserFact owner,
                           PermissionEvaluator.UserFact reviewer, String name) {
        users.subordinate(reviewer.id(), owner.id());
        TaskCreateRequest request = users.inDepartment(owner.id(),
                TaskFixture.createRequest(name, TaskFixture.at(1), TaskFixture.at(5), List.of()));
        TaskSubmissionResponse created = tasks.create(owner.id(), request);
        long id = created.task().id();
        taskIds.add(id);
        return id;
    }

    private long founderTask(PermissionEvaluator.UserFact founder, String name) {
        TaskCreateRequest request = users.inDepartment(founder.id(),
                TaskFixture.createRequest(name, TaskFixture.at(1), TaskFixture.at(5), List.of()));
        TaskSubmissionResponse created = tasks.create(founder.id(), request);
        long id = created.task().id();
        taskIds.add(id);
        return id;
    }

    private long archivedTask(PermissionEvaluator.UserFact worker, String name) {
        Integer departmentId = jdbc.queryForObject(
                "select coalesce(max(dept_id),0)+1 from department", Integer.class);
        jdbc.update("insert into department(dept_id,dept_name,status,created_at,updated_at) "
                        + "values(?,?,'ENABLED',current_timestamp(3),current_timestamp(3))",
                departmentId, "test-dept-archive-" + UUID.randomUUID());
        jdbc.update("update app_user set department_id=?, team_id=null where user_id=?",
                departmentId, worker.id());
        TaskSubmissionResponse created = tasks.create(worker.id(), TaskFixture.createRequest(
                name, TaskFixture.at(1), TaskFixture.at(5), List.of(), departmentId));
        long id = created.task().id();
        taskIds.add(id);
        jdbc.update("update department set status='DISABLED' where dept_id=?", departmentId);
        return id;
    }

    private Map<String, Object> taskFacts(long taskId) {
        return jdbc.queryForMap("select status, responsible_user_id, completed_time,"
                + " notification_revision from task where id=?", taskId);
    }

    private Map<String, Object> relation(long customerId, long taskId) {
        return jdbc.queryForMap("select id, bound_by, bound_at, disabled_at from customer_task"
                + " where customer_id=? and task_id=?", customerId, taskId);
    }

    private long count(String sql, Object... args) {
        Long value = jdbc.queryForObject(sql, Long.class, args);
        return value == null ? 0 : value;
    }

    private static void assertStatus(int expected, Runnable work) {
        BusinessException failure = assertThrows(BusinessException.class, work::run);
        assertEquals(expected, failure.status());
    }

    private static String placeholders(int count) {
        return String.join(",", Collections.nCopies(count, "?"));
    }
}
