package com.pandora.server.tests;

import com.pandora.server.requests.PageResponse;
import com.pandora.server.requests.TaskSource;
import com.pandora.server.requests.TaskSubmissionResponse;
import com.pandora.server.requests.TaskSummaryResponse;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.services.ApiException;
import com.pandora.server.services.ErrorCode;
import com.pandora.server.services.ReviewStartLevel;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.util.List;

import static com.pandora.server.tests.TaskFixture.创始人;
import static com.pandora.server.tests.TaskFixture.员工;
import static com.pandora.server.tests.TaskFixture.管理员;
import static com.pandora.server.tests.TaskFixture.老总;
import static com.pandora.server.tests.TaskFixture.队长;
import static com.pandora.server.tests.TaskFixture.at;
import static com.pandora.server.tests.TaskFixture.createRequest;
import static com.pandora.server.tests.TaskFixture.editRequest;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 任务的创建、来源派生与读取。
 *
 * <p>逐条对照 {@code backend--task} 的要求与场景，覆盖不到的部分（生产 JPQL 本身）
 * 见 {@link TaskRepositoryQueryContractTest} 与变更 design 的风险说明。
 */
class TaskServiceTest {

    private final TaskFixture fixture = new TaskFixture();

    // ── 创建与审核起始层 ─────────────────────────────────────────

    @Test
    @DisplayName("普通员工创建任务：接受并保存为待审核，不因职位低而被拒")
    void employeeCreationEntersPendingReview() {
        TaskSubmissionResponse response = fixture.service.create(员工, createRequest("写周报", at(1), at(5)));

        assertEquals(TaskStatus.PENDING_REVIEW, response.task().status());
        assertEquals(员工, response.task().creatorId());
        assertNotNull(response.task().createdTime(), "创建时间由服务端写入");
        assertNull(response.notice(), "系统里有可用的审核人，不需要提示");
    }

    @Test
    @DisplayName("管理员与创始人没有更高职位：创建即进行中")
    void topLevelCreatesInProgress() {
        assertEquals(TaskStatus.IN_PROGRESS,
                fixture.service.create(管理员, createRequest("管理任务", at(1), at(5))).task().status());
        assertEquals(TaskStatus.IN_PROGRESS,
                fixture.service.create(创始人, createRequest("创始任务", at(1), at(6))).task().status());
    }

    @Test
    @DisplayName("默认起始层为部门老总：老总、队长、员工创建都待审核")
    void defaultStartLevelRequiresReviewUpToDepartmentHead() {
        for (long creator : new long[]{老总, 队长, 员工}) {
            assertEquals(TaskStatus.PENDING_REVIEW,
                    fixture.service.create(creator, createRequest("需要审核", at(1), at(5))).task().status(),
                    "创建者 " + creator);
        }
    }

    @Test
    @DisplayName("起始层调整为团队长：老总创建直接进行中，员工创建仍待审核")
    void adjustedStartLevelChangesWhoNeedsReview() {
        fixture.reviewPolicy.setReviewStartLevel(ReviewStartLevel.TEAM_LEAD);

        assertEquals(TaskStatus.IN_PROGRESS,
                fixture.service.create(老总, createRequest("老总任务", at(1), at(5))).task().status());
        assertEquals(TaskStatus.PENDING_REVIEW,
                fixture.service.create(员工, createRequest("员工任务", at(1), at(6))).task().status());
    }

    @Test
    @DisplayName("改变起始层不改写已有任务的状态")
    void changingStartLevelDoesNotRewriteExistingTasks() {
        long existing = fixture.service.create(老总, createRequest("老总的历史任务", at(1), at(5))).task().id();
        assertEquals(TaskStatus.PENDING_REVIEW, fixture.service.detail(老总, existing).status());

        fixture.reviewPolicy.setReviewStartLevel(ReviewStartLevel.TEAM_LEAD);

        assertEquals(TaskStatus.PENDING_REVIEW, fixture.service.detail(老总, existing).status(),
                "配置变化只影响之后的创建，不追溯改写已有任务");
    }

    @Test
    @DisplayName("没有可用审核人：任务照旧创建并保持待审核，原因随成功结果返回")
    void creationWithoutAvailableReviewerKeepsPendingAndExplainsWhy() {
        TaskFixture lonely = new TaskFixture(new FakeActorFacts().employee(员工));

        TaskSubmissionResponse response = lonely.service.create(员工, createRequest("无人可审", at(1), at(5)));

        assertEquals(TaskStatus.PENDING_REVIEW, response.task().status(), "不自动通过");
        assertNotNull(response.notice(), "必须说明为什么停在待审核");
        assertTrue(response.notice().contains("审核"), response.notice());
    }

    @Test
    @DisplayName("起止时间非法：结束早于开始被拒，且不写入任务")
    void invalidTimeRangeIsRejectedAndNothingIsWritten() {
        ApiException ex = assertThrows(ApiException.class,
                () -> fixture.service.create(员工, createRequest("倒挂", at(10), at(1))));

        assertEquals(ErrorCode.VALIDATION_FAILED, ex.getCode());
        assertTrue(ex.getFields().containsKey("endTime"), "指明失败字段");
        assertEquals(0, fixture.repository.all().size(), "校验失败不留下任务");
    }

    // ── 来源派生 ─────────────────────────────────────────────────

    @Test
    @DisplayName("来源相对查看者：同一条任务对创建者是个人、对上级是公司")
    void sourceIsRelativeToTheViewer() {
        long taskId = fixture.service.create(队长, createRequest("派发任务", at(1), at(5))).task().id();

        assertEquals(TaskSource.PERSONAL, fixture.service.detail(队长, taskId).source());
        assertEquals(TaskSource.COMPANY, fixture.service.detail(老总, taskId).source(),
                "同一条任务对上级是公司任务 —— 这正是它不能是存储列的原因");
    }

    // ── 读取与权限 ───────────────────────────────────────────────

    @Test
    @DisplayName("读取不存在的任务：返回不存在语义，不用空对象冒充")
    void missingTaskIsNotFound() {
        ApiException ex = assertThrows(ApiException.class, () -> fixture.service.detail(员工, 999L));

        assertEquals(ErrorCode.NOT_FOUND, ex.getCode());
    }

    @Test
    @DisplayName("无权查看他人任务：与不存在区分，且文案不透露任务内容")
    void forbiddenIsDistinctFromMissingAndLeaksNothing() {
        long taskId = fixture.service.create(队长, createRequest("机密派发", at(1), at(5))).task().id();

        ApiException ex = assertThrows(ApiException.class, () -> fixture.service.detail(员工, taskId));

        assertEquals(ErrorCode.FORBIDDEN, ex.getCode());
        assertNotEquals(ErrorCode.NOT_FOUND, ex.getCode(), "无权限与不存在必须可区分");
        assertFalse(ex.getMessage().contains("机密派发"), "无权限文案不含任务内容");
    }

    @Test
    @DisplayName("集合读取：无权对象不入集合，总数按收窄后的范围给出")
    void listExcludesTasksTheViewerMayNotSee() {
        fixture.service.create(员工, createRequest("员工一", at(1), at(5)));
        fixture.service.create(员工, createRequest("员工二", at(1), at(6)));
        fixture.service.create(队长, createRequest("队长的任务", at(1), at(7)));

        PageResponse<TaskSummaryResponse> byEmployee = fixture.service.list(员工, null, 0, 10);
        assertEquals(2, byEmployee.total(), "员工看不到队长创建的任务");
        assertTrue(byEmployee.items().stream().allMatch(item -> item.source() == TaskSource.PERSONAL));

        PageResponse<TaskSummaryResponse> byDepartmentHead = fixture.service.list(老总, null, 0, 10);
        assertEquals(3, byDepartmentHead.total(), "老总看自己或下级：三名下级创建的任务都可见");
    }

    @Test
    @DisplayName("空结果是成功：没有可见任务时返回空集合而非错误")
    void emptyResultIsSuccess() {
        PageResponse<TaskSummaryResponse> page = fixture.service.list(员工, null, 0, 10);

        assertEquals(0, page.total());
        assertTrue(page.items().isEmpty());
        assertFalse(page.hasNext());
    }

    @Test
    @DisplayName("分页结束判据明确：末页 hasNext 为 false，无需靠条数猜测")
    void lastPageIsExplicit() {
        fixture.service.create(员工, createRequest("一", at(1), at(5)));
        fixture.service.create(员工, createRequest("二", at(1), at(6)));
        fixture.service.create(员工, createRequest("三", at(1), at(7)));

        PageResponse<TaskSummaryResponse> first = fixture.service.list(员工, null, 0, 2);
        assertEquals(3, first.total());
        assertEquals(2, first.items().size());
        assertTrue(first.hasNext());

        PageResponse<TaskSummaryResponse> second = fixture.service.list(员工, null, 1, 2);
        assertEquals(1, second.items().size());
        assertFalse(second.hasNext(), "末页给出明确的结束判据");
    }

    @Test
    @DisplayName("分页参数越界被拒：校验失败并指明字段")
    void pagingBoundsAreValidated() {
        ApiException tooLarge = assertThrows(ApiException.class,
                () -> fixture.service.list(员工, null, 0, 1000));
        assertEquals(ErrorCode.VALIDATION_FAILED, tooLarge.getCode());
        assertTrue(tooLarge.getFields().containsKey("size"));

        ApiException negative = assertThrows(ApiException.class,
                () -> fixture.service.list(员工, null, -1, 10));
        assertTrue(negative.getFields().containsKey("page"));
    }

    // ── 过滤与排序 ───────────────────────────────────────────────

    @Test
    @DisplayName("先过滤后排序：状态边界决定集合，待审核不因排序需要被纳入")
    void statusBoundaryDecidesTheSetBeforeSorting() {
        fixture.repository.seed(1, 员工, TaskStatus.PENDING_REVIEW, at(1), at(2), at(1), null);
        fixture.repository.seed(2, 员工, TaskStatus.IN_PROGRESS, at(1), at(3), at(1), null);
        fixture.repository.seed(3, 员工, TaskStatus.CLOSED, at(1), at(4), at(1), at(4));

        List<Long> ids = fixture.service
                .list(员工, List.of(TaskStatus.IN_PROGRESS, TaskStatus.CLOSED), 0, 10)
                .items().stream().map(TaskSummaryResponse::id).toList();

        assertEquals(List.of(2L, 3L), ids, "待审核任务不因排序被纳入集合");
    }

    @Test
    @DisplayName("排序：进行中先于已关闭，不因已关闭任务截止更近而反转")
    void inProgressSortsBeforeClosed() {
        fixture.repository.seed(1, 员工, TaskStatus.CLOSED, at(1), at(2), at(1), at(2));
        fixture.repository.seed(2, 员工, TaskStatus.IN_PROGRESS, at(1), at(20), at(1), null);

        List<Long> ids = fixture.service
                .list(员工, List.of(TaskStatus.IN_PROGRESS, TaskStatus.CLOSED), 0, 10)
                .items().stream().map(TaskSummaryResponse::id).toList();

        assertEquals(List.of(2L, 1L), ids, "截止更远的进行中任务反而在前");
    }

    @Test
    @DisplayName("排序：同为进行中时结束时间近者先，相同则创建时间新者先")
    void sameStatusOrdersByEndTimeThenCreatedTime() {
        fixture.repository.seed(1, 员工, TaskStatus.IN_PROGRESS, at(1), at(20), at(1), null);
        fixture.repository.seed(2, 员工, TaskStatus.IN_PROGRESS, at(1), at(10), at(5), null);
        fixture.repository.seed(3, 员工, TaskStatus.IN_PROGRESS, at(1), at(10), at(8), null);

        List<Long> ids = fixture.service
                .list(员工, List.of(TaskStatus.IN_PROGRESS), 0, 10)
                .items().stream().map(TaskSummaryResponse::id).toList();

        assertEquals(List.of(3L, 2L, 1L), ids, "结束时间近者优先；相同则创建时间新者先");
    }

    // ── 关联人接入 ───────────────────────────────────────────────

    @Test
    @DisplayName("创建时指定关联人：关系与任务一同写入，详情返回关联人标识")
    void creationWithAssigneesWritesRelations() {
        TaskSubmissionResponse response = fixture.service.create(员工,
                createRequest("派发", at(1), at(5), List.of(创始人, 老总)));

        assertEquals(List.of(创始人, 老总), response.task().assigneeIds());
        assertEquals(List.of(创始人, 老总),
                fixture.service.detail(员工, response.task().id()).assigneeIds());
    }

    @Test
    @DisplayName("关联人不存在时整次创建失败，不留下只建了一半的任务")
    void creationWithUnknownAssigneeWritesNothing() {
        ApiException ex = assertThrows(ApiException.class, () -> fixture.service.create(
                员工, createRequest("派发", at(1), at(5), List.of(99L))));

        assertEquals(ErrorCode.NOT_FOUND, ex.getCode());
        assertEquals(0, fixture.repository.all().size(), "关联端不存在则任务也不应存在");
    }

    @Test
    @DisplayName("未指定关联人：详情返回空关联人列表")
    void creationWithoutAssigneesHasEmptyAssigneeList() {
        TaskSubmissionResponse response = fixture.service.create(
                员工, createRequest("无关联", at(1), at(5)));

        assertTrue(response.task().assigneeIds().isEmpty());
    }

    @Test
    @DisplayName("内容编辑以行锁读取任务，避免整行回写覆盖并发状态")
    void editReadsTaskUnderRowLock() {
        long taskId = fixture.service.create(员工, createRequest("并发", at(1), at(5))).task().id();

        fixture.service.edit(员工, taskId, editRequest("并发改名", at(1), at(5)));

        assertEquals(1, fixture.repository.lockedReads,
                "编辑必须走 SELECT ... FOR UPDATE，而不是普通读取");
    }

    @Test
    @DisplayName("编辑读到并发终止后的已关闭状态时拒绝修改，不把已完成任务写回进行中")
    void editSeesConcurrentlyTerminatedState() {
        long taskId = fixture.service.create(创始人, createRequest("终止竞态", at(1), at(5))).task().id();
        fixture.repository.terminateOnNextLockedRead = true;

        ApiException ex = assertThrows(ApiException.class,
                () -> fixture.service.edit(创始人, taskId, editRequest("改名", at(1), at(5))));

        assertEquals(ErrorCode.STATE_CONFLICT, ex.getCode());
        assertEquals(TaskStatus.CLOSED,
                fixture.repository.findByIdAndDisabledFalse(taskId).orElseThrow().getStatus(),
                "已关闭任务保持关闭");
    }

    @Test
    @DisplayName("已通过任务的关联人变化重新执行提交判定")
    void assigneeChangeRejudgesApprovedTask() {
        long taskId = fixture.service.create(老总, createRequest("需重审", at(1), at(5))).task().id();
        fixture.service.review(管理员, taskId,
                com.pandora.server.requests.TaskReviewRequest.ReviewDecision.ACCEPT);

        var updated = fixture.service.replaceAssignees(老总, taskId, List.of(员工));

        assertEquals(TaskStatus.PENDING_REVIEW, updated.status(),
                "已通过任务的关键内容变更后回到待审核");
        assertEquals(List.of(员工), updated.assigneeIds());
    }

    @Test
    @DisplayName("原样重放关联人不触发重新判定")
    void unchangedAssigneeSetDoesNotRejudge() {
        long taskId = fixture.service.create(老总, createRequest("原样", at(1), at(5))).task().id();
        fixture.service.review(管理员, taskId,
                com.pandora.server.requests.TaskReviewRequest.ReviewDecision.ACCEPT);

        var updated = fixture.service.replaceAssignees(老总, taskId, List.of());

        assertEquals(TaskStatus.IN_PROGRESS, updated.status(),
                "一次没有改变集合的写入不应把已通过的任务送回待审核");
    }

    @Test
    @DisplayName("不需要审核的创建者：关联人变化不改变进行中")
    void topLevelTaskStaysInProgressWhenAssigneesChange() {
        long taskId = fixture.service.create(创始人, createRequest("创始任务", at(1), at(5))).task().id();

        var updated = fixture.service.replaceAssignees(创始人, taskId, List.of(员工));

        assertEquals(TaskStatus.IN_PROGRESS, updated.status());
    }

    @Test
    @DisplayName("重新判定撞上并发状态变化：整次提交返回状态冲突")
    void rejudgeRaceIsStateConflict() {
        long taskId = fixture.service.create(老总, createRequest("并发", at(1), at(5))).task().id();
        fixture.service.review(管理员, taskId,
                com.pandora.server.requests.TaskReviewRequest.ReviewDecision.ACCEPT);
        fixture.repository.loseNextUpdateRace = true;

        ApiException ex = assertThrows(ApiException.class,
                () -> fixture.service.replaceAssignees(老总, taskId, List.of(员工)));

        assertEquals(ErrorCode.STATE_CONFLICT, ex.getCode());
    }
}
