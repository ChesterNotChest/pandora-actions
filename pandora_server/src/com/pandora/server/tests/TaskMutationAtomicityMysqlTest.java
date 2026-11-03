package com.pandora.server.tests;

import com.pandora.server.repositories.TaskRepository;
import com.pandora.server.requests.TagView;
import com.pandora.server.requests.TagWrite;
import com.pandora.server.requests.TaskDetailResponse;
import com.pandora.server.requests.TaskReviewRequest.ReviewDecision;
import com.pandora.server.requests.TaskSubmissionResponse;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.TargetType;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.services.ApiException;
import com.pandora.server.services.BusinessException;
import com.pandora.server.services.ErrorCode;
import com.pandora.server.services.PermissionEvaluator.UserFact;
import com.pandora.server.services.TagService;
import com.pandora.server.services.TaskService;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.mockito.stubbing.Answer;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.context.annotation.Import;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.bean.override.mockito.MockitoSpyBean;

import java.time.LocalDateTime;
import java.util.Collections;
import java.util.HashSet;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutionException;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicBoolean;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertInstanceOf;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyLong;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.ArgumentMatchers.isNull;
import static org.mockito.Mockito.doAnswer;
import static org.mockito.Mockito.doReturn;
import static org.mockito.Mockito.mockingDetails;

/**
 * 任务变更原子性与并发边界的真实 MySQL 合同：已关闭/待关闭任务标签错误族、
 * 锁内重读，以及条件更新失败时内容/关联/标签与成功审计整体回滚、失败审计独立追加。
 */
@SpringBootTest
@ActiveProfiles("test")
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
@Import(ModuleTestConfiguration.class)
class TaskMutationAtomicityMysqlTest {

    private static final String TASK_MUTATION_PREFIX = "任务变更-" + UUID.randomUUID() + "-";

    @Autowired TaskService tasks;
    @Autowired TagService tags;
    @Autowired ModuleTestConfiguration.TestUsers users;
    @Autowired JdbcTemplate jdbc;
    @MockitoSpyBean TaskRepository taskRepository;

    private final Set<Long> taskIds = new HashSet<>();
    private final Set<Long> tagIds = new HashSet<>();
    private final Set<Long> userIds = new HashSet<>();
    private Answer<?> realRepositoryAnswer;

    @BeforeEach
    void captureRealRepositoryBehavior() {
        var settings = mockingDetails(taskRepository).getMockCreationSettings();
        assertNotNull(settings, "taskRepository 必须是 Mockito spy");
        realRepositoryAnswer = settings.getDefaultAnswer();
        assertNotNull(realRepositoryAnswer, "spy 必须保留原始 Spring Data 代理行为");
        restoreRepositoryDelegates();
    }

    @AfterEach
    void cleanup() {
        if (realRepositoryAnswer != null) {
            restoreRepositoryDelegates();
        }
        TestDatabaseFixtures.requireIsolatedDatabase(jdbc);
        if (!taskIds.isEmpty()) {
            Object[] ids = taskIds.toArray();
            String in = placeholders(ids.length);
            jdbc.update("delete from tag_target where target_type = 'TASK' and target_id in (" + in + ")", ids);
            jdbc.update("delete from task_user where task_id in (" + in + ")", ids);
            jdbc.update("delete from business_audit_log where target_type = 'TASK' and target_id in ("
                    + in + ")", ids);
            jdbc.update("delete from task where id in (" + in + ")", ids);
        }
        if (!tagIds.isEmpty()) {
            Object[] ids = tagIds.toArray();
            String in = placeholders(ids.length);
            jdbc.update("delete from tag_target where tag_id in (" + in + ")", ids);
            jdbc.update("delete from business_audit_log where target_type = 'TAG' and target_id in ("
                    + in + ")", ids);
            jdbc.update("delete from tag where tag_id in (" + in + ")", ids);
        }
        if (!userIds.isEmpty()) {
            Object[] ids = userIds.toArray();
            String in = placeholders(ids.length);
            jdbc.update("delete from task_user where user_id in (" + in + ")", ids);
            jdbc.update("delete from business_audit_log where actor_user_id in (" + in + ")", ids);
            jdbc.update("delete from app_user where user_id in (" + in + ")", ids);
        }
        taskIds.clear();
        tagIds.clear();
        userIds.clear();
    }

    @Test
    @DisplayName("真实 MySQL：已关闭任务标签写入按 403/404/409 区分，任务保持已关闭")
    void closedTaskTagWriteDistinguishesForbiddenNotFoundAndConflict() {
        ClosedFixture fixture = closedTaskWithTag();

        assertEquals("FORBIDDEN",
                failure(403, () -> tags.mark(fixture.outsider(), TargetType.TASK,
                        fixture.taskId(), fixture.tag().tagId(), true)).code());
        assertEquals("NOT_FOUND",
                failure(404, () -> tags.mark(fixture.owner(), TargetType.TASK,
                        987_654_321L, fixture.tag().tagId(), true)).code());
        assertEquals("STATE_CONFLICT",
                failure(409, () -> tags.mark(fixture.owner(), TargetType.TASK,
                        fixture.taskId(), fixture.tag().tagId(), true)).code());
        assertEquals("STATE_CONFLICT",
                failure(409, () -> tags.mark(fixture.owner(), TargetType.TASK,
                        fixture.taskId(), fixture.tag().tagId(), false)).code());

        assertEquals(TaskStatus.CLOSED,
                tasks.detail(fixture.owner().id(), fixture.taskId()).status());
        assertEquals(fixture.tagsBefore(),
                tags.selected(fixture.owner(), TargetType.TASK, fixture.taskId()));
    }

    @Test
    @DisplayName("真实 MySQL：已关闭任务标签增删失败后既有关系不变，且 editable=false")
    void closedTaskTagWriteKeepsRelations() {
        ClosedFixture fixture = closedTaskWithTag();

        failure(409, () -> tags.mark(fixture.owner(), TargetType.TASK,
                fixture.taskId(), fixture.tag().tagId(), false));
        failure(409, () -> tags.mark(fixture.owner(), TargetType.TASK,
                fixture.taskId(), fixture.tag().tagId(), true));

        assertEquals(fixture.tagsBefore(),
                tags.selected(fixture.owner(), TargetType.TASK, fixture.taskId()));
        assertFalse(tags.editable(fixture.owner(), TargetType.TASK, fixture.taskId()));
        assertEquals(TaskStatus.CLOSED,
                tasks.detail(fixture.owner().id(), fixture.taskId()).status());
    }

    @Test
    @DisplayName("真实 MySQL：待关闭任务标签增删 409，非空既有关系与内容不变")
    void toBeClosedTagWriteRejectsAndKeepsRelations() {
        UserFact employee = user(Role.EMPLOYEE);
        UserFact head = user(Role.DEPARTMENT_HEAD);
        UserFact founder = user(Role.FOUNDER);
        users.subordinate(head.id(), employee.id());
        long id = createPending(employee);
        tasks.review(head.id(), id, ReviewDecision.ACCEPT);
        TagView tag = createTag(founder);
        UserFact owner = new UserFact(employee.id(), Role.EMPLOYEE);
        tags.mark(owner, TargetType.TASK, id, tag.tagId(), true);
        tasks.review(head.id(), id, ReviewDecision.ACCEPT);
        tasks.terminate(employee.id(), id);

        TaskDetailResponse before = tasks.detail(employee.id(), id);
        List<TagView> tagsBefore = tags.selected(owner, TargetType.TASK, id);
        assertEquals(TaskStatus.TO_BE_CLOSED, before.status());

        failure(409, () -> tags.mark(owner, TargetType.TASK, id, tag.tagId(), true));
        failure(409, () -> tags.mark(owner, TargetType.TASK, id, tag.tagId(), false));

        assertEquals(before, tasks.detail(employee.id(), id));
        assertEquals(tagsBefore, tags.selected(owner, TargetType.TASK, id));
    }

    @Test
    @DisplayName("真实 MySQL：锁前已被审核通过的内容编辑按当前状态成功重判")
    void contentEditAfterConcurrentApprovalReadsCurrentState() throws Exception {
        UserFact employee = user(Role.EMPLOYEE);
        UserFact head = user(Role.DEPARTMENT_HEAD);
        users.subordinate(head.id(), employee.id());
        long id = createPending(employee);

        CountDownLatch editWaiting = new CountDownLatch(1);
        CountDownLatch continueEdit = new CountDownLatch(1);
        AtomicBoolean firstLockRead = new AtomicBoolean(true);
        blockFirstLockRead(firstLockRead, editWaiting, continueEdit);

        ExecutorService pool = Executors.newSingleThreadExecutor();
        try {
            Future<TaskSubmissionResponse> edit = pool.submit(() -> tasks.edit(employee.id(), id,
                    TaskFixture.editRequest("并发批准后改名", TaskFixture.at(2), TaskFixture.at(6))));
            assertTrue(editWaiting.await(10, TimeUnit.SECONDS), "编辑应停在锁读之前");
            tasks.review(head.id(), id, ReviewDecision.ACCEPT);
            continueEdit.countDown();

            TaskSubmissionResponse after = edit.get(20, TimeUnit.SECONDS);
            assertEquals(TaskStatus.PENDING_REVIEW, after.task().status(),
                    "锁内读到进行中后按创建者职位重新判定");
            assertEquals("并发批准后改名", tasks.detail(employee.id(), id).name());
        } finally {
            continueEdit.countDown();
            pool.shutdownNow();
        }
    }

    @Test
    @DisplayName("真实 MySQL：锁前任务已被删除的内容编辑返回 NOT_FOUND")
    void editAfterConcurrentDeletionReturnsNotFound() throws Exception {
        UserFact employee = user(Role.EMPLOYEE);
        UserFact head = user(Role.DEPARTMENT_HEAD);
        users.subordinate(head.id(), employee.id());
        long id = createPending(employee);
        tasks.review(head.id(), id, ReviewDecision.ACCEPT);

        CountDownLatch editWaiting = new CountDownLatch(1);
        CountDownLatch continueEdit = new CountDownLatch(1);
        AtomicBoolean firstLockRead = new AtomicBoolean(true);
        blockFirstLockRead(firstLockRead, editWaiting, continueEdit);

        ExecutorService pool = Executors.newSingleThreadExecutor();
        try {
            Future<?> edit = pool.submit(() -> tasks.edit(employee.id(), id,
                    TaskFixture.editRequest("删除后改名", TaskFixture.at(2), TaskFixture.at(6))));
            assertTrue(editWaiting.await(10, TimeUnit.SECONDS), "编辑应停在锁读之前");
            tasks.disable(employee.id(), id);
            continueEdit.countDown();

            ExecutionException failure = assertThrows(ExecutionException.class,
                    () -> edit.get(20, TimeUnit.SECONDS));
            ApiException cause = assertInstanceOf(ApiException.class, failure.getCause());
            assertEquals(ErrorCode.NOT_FOUND, cause.getCode());
            assertEquals(ErrorCode.NOT_FOUND,
                    assertThrows(ApiException.class, () -> tasks.detail(employee.id(), id)).getCode());
        } finally {
            continueEdit.countDown();
            pool.shutdownNow();
        }
    }

    @Test
    @DisplayName("真实 MySQL：内容重判条件更新失败时内容与成功审计回滚，失败审计独立追加")
    void rejudgeFailureRollsBackContentAndAudit() {
        UserFact employee = user(Role.EMPLOYEE);
        UserFact head = user(Role.DEPARTMENT_HEAD);
        users.subordinate(head.id(), employee.id());
        long id = createPending(employee);
        tasks.review(head.id(), id, ReviewDecision.ACCEPT);
        TaskDetailResponse before = tasks.detail(employee.id(), id);

        loseRejudgeUpdate(id);
        ApiException failure = assertThrows(ApiException.class, () -> tasks.edit(employee.id(), id,
                TaskFixture.editRequest("不应写入", TaskFixture.at(2), TaskFixture.at(6))));

        assertEquals(ErrorCode.STATE_CONFLICT, failure.getCode());
        assertEquals(before, tasks.detail(employee.id(), id));
        assertAudit("TASK_UPDATE", id, 0, 1, "STATE_CONFLICT");
    }

    @Test
    @DisplayName("真实 MySQL：关联人重判条件更新失败时关系回滚，失败审计独立追加")
    void rejudgeFailureRollsBackAssigneesAndAudit() {
        UserFact employee = user(Role.EMPLOYEE);
        UserFact head = user(Role.DEPARTMENT_HEAD);
        long teammate = realEmployee();
        users.subordinate(head.id(), employee.id());
        long id = tasks.create(employee.id(), TaskFixture.createRequest(
                TASK_MUTATION_PREFIX + "关联回滚-" + UUID.randomUUID(), TaskFixture.at(1), TaskFixture.at(5),
                List.of(teammate))).task().id();
        taskIds.add(id);
        tasks.review(head.id(), id, ReviewDecision.ACCEPT);
        TaskDetailResponse before = tasks.detail(employee.id(), id);

        loseRejudgeUpdate(id);
        ApiException failure = assertThrows(ApiException.class,
                () -> tasks.replaceAssignees(employee.id(), id, List.of()));

        assertEquals(ErrorCode.STATE_CONFLICT, failure.getCode());
        assertEquals(before.assigneeIds(), tasks.detail(employee.id(), id).assigneeIds());
        assertAudit("TASK_ASSIGNEES_REPLACE", id, 0, 1, "STATE_CONFLICT");
    }

    @Test
    @DisplayName("真实 MySQL：标签重判条件更新失败时标签关系回滚，失败审计独立追加")
    void rejudgeFailureRollsBackTagsAndAudit() {
        UserFact employee = user(Role.EMPLOYEE);
        UserFact head = user(Role.DEPARTMENT_HEAD);
        UserFact founder = user(Role.FOUNDER);
        users.subordinate(head.id(), employee.id());
        long id = createPending(employee);
        tasks.review(head.id(), id, ReviewDecision.ACCEPT);
        TagView tag = createTag(founder);
        UserFact owner = new UserFact(employee.id(), Role.EMPLOYEE);
        tags.mark(owner, TargetType.TASK, id, tag.tagId(), true);
        tasks.review(head.id(), id, ReviewDecision.ACCEPT);
        List<TagView> before = tags.selected(owner, TargetType.TASK, id);

        loseRejudgeUpdate(id);
        ApiException failure = assertThrows(ApiException.class,
                () -> tags.mark(owner, TargetType.TASK, id, tag.tagId(), false));

        assertEquals(ErrorCode.STATE_CONFLICT, failure.getCode());
        assertEquals(before, tags.selected(owner, TargetType.TASK, id));
        assertEquals(TaskStatus.IN_PROGRESS, tasks.detail(employee.id(), id).status());
        assertAudit("TAG_TARGET_REMOVE", id, 0, 1, "STATE_CONFLICT");
    }

    @Test
    @DisplayName("真实 MySQL：重判失败不覆盖已提交的状态动作")
    void rejudgeFailurePreservesCommittedStateAction() {
        UserFact employee = user(Role.EMPLOYEE);
        UserFact head = user(Role.DEPARTMENT_HEAD);
        users.subordinate(head.id(), employee.id());
        long id = createPending(employee);
        tasks.review(head.id(), id, ReviewDecision.ACCEPT);

        loseRejudgeUpdate(id);
        assertThrows(ApiException.class, () -> tasks.edit(employee.id(), id,
                TaskFixture.editRequest("不应覆盖", TaskFixture.at(2), TaskFixture.at(6))));

        TaskDetailResponse after = tasks.detail(employee.id(), id);
        assertEquals(TaskStatus.IN_PROGRESS, after.status());
        assertNull(after.completedTime());
    }

    private void blockFirstLockRead(AtomicBoolean firstLockRead,
                                    CountDownLatch editWaiting,
                                    CountDownLatch continueEdit) {
        Answer<?> answer = invocation -> {
            if (firstLockRead.compareAndSet(true, false)) {
                editWaiting.countDown();
                assertTrue(continueEdit.await(10, TimeUnit.SECONDS), "等待并发动作超时");
            }
            return realRepositoryAnswer.answer(invocation);
        };
        doAnswer(answer).when(taskRepository).findByIdAndDisabledFalseForUpdate(anyLong());
    }

    /** 恢复 spy 记录的原默认回答，由它把调用转发给真实 Spring Data 代理。 */
    private void restoreRepositoryDelegates() {
        doAnswer(realRepositoryAnswer).when(taskRepository)
                .findByIdAndDisabledFalseForUpdate(anyLong());
        doAnswer(realRepositoryAnswer).when(taskRepository)
                .updateStatusIfCurrent(anyLong(), any(), any(), any());
    }

    private void loseRejudgeUpdate(long taskId) {
        doReturn(0).when(taskRepository).updateStatusIfCurrent(
                eq(taskId), eq(TaskStatus.IN_PROGRESS), eq(TaskStatus.PENDING_REVIEW), isNull());
    }

    private void assertAudit(String action, long taskId, long success, long failure, String code) {
        assertEquals(success, jdbc.queryForObject(
                "select count(*) from business_audit_log where action_code=? and target_id=? and success=?",
                Long.class, action, taskId, true));
        assertEquals(failure, jdbc.queryForObject(
                "select count(*) from business_audit_log where action_code=? and target_id=? and success=?",
                Long.class, action, taskId, false));
        if (failure > 0) {
            assertEquals(code, jdbc.queryForObject(
                    "select error_code from business_audit_log where action_code=? and target_id=? "
                            + "and success=false order by id desc limit 1",
                    String.class, action, taskId));
        }
    }

    private ClosedFixture closedTaskWithTag() {
        UserFact employee = user(Role.EMPLOYEE);
        UserFact head = user(Role.DEPARTMENT_HEAD);
        UserFact founder = user(Role.FOUNDER);
        UserFact outsider = user(Role.EMPLOYEE);
        users.subordinate(head.id(), employee.id());
        long id = createPending(employee);
        TagView tag = createTag(founder);
        UserFact owner = new UserFact(employee.id(), Role.EMPLOYEE);

        // 待审核阶段写标签不改变状态；随后按正常关闭流程进入终态。
        tags.mark(owner, TargetType.TASK, id, tag.tagId(), true);
        tasks.review(head.id(), id, ReviewDecision.ACCEPT);
        tasks.terminate(employee.id(), id);
        tasks.review(head.id(), id, ReviewDecision.ACCEPT);
        assertEquals(TaskStatus.CLOSED, tasks.detail(employee.id(), id).status());

        return new ClosedFixture(id, owner, outsider, tag, tags.selected(owner, TargetType.TASK, id));
    }

    private long createPending(UserFact creator) {
        long id = tasks.create(creator.id(), TaskFixture.createRequest(
                TASK_MUTATION_PREFIX + "任务-" + UUID.randomUUID(), TaskFixture.at(1), TaskFixture.at(5),
                List.of())).task().id();
        taskIds.add(id);
        return id;
    }

    private UserFact user(Role role) {
        UserFact user = users.create(role);
        userIds.add(user.id());
        return user;
    }

    private TagView createTag(UserFact founder) {
        TagView tag = tags.create(new UserFact(founder.id(), Role.FOUNDER),
                new TagWrite(TASK_MUTATION_PREFIX + "标签-" + UUID.randomUUID(), "#123456"));
        tagIds.add(tag.tagId());
        return tag;
    }

    private long realEmployee() {
        long id = 8_300_000_000L + Math.floorMod(UUID.randomUUID().hashCode(), 1_000_000);
        userIds.add(id);
        TestDatabaseFixtures.upsertUser(jdbc, id, "task_mutation_" + UUID.randomUUID(),
                "任务变更测试员工", "员工");
        users.role(id, Role.EMPLOYEE);
        return id;
    }

    private static String placeholders(int count) {
        return String.join(",", Collections.nCopies(count, "?"));
    }

    private static BusinessException failure(int status, Runnable action) {
        BusinessException failure = assertThrows(BusinessException.class, action::run);
        assertEquals(status, failure.status());
        return failure;
    }

    private record ClosedFixture(long taskId, UserFact owner, UserFact outsider,
                                 TagView tag, List<TagView> tagsBefore) {
    }
}
