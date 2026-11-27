package com.pandora.server.tests.TaskTest;

import com.pandora.server.tests.*;

import com.pandora.server.requests.PersonalTopTasksRequest;
import com.pandora.server.requests.TaskDetailResponse;
import com.pandora.server.requests.TaskReviewRequest.ReviewDecision;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.services.ApiException;
import com.pandora.server.services.ErrorCode;
import org.junit.jupiter.api.Test;
import java.util.List;
import static com.pandora.server.tests.TaskTest.TaskFixture.*;
import static org.junit.jupiter.api.Assertions.*;
import com.pandora.server.requests.TaskReviewRequest;

public class TaskCloseReviewTest {
    private final TaskFixture fixture = new TaskFixture();

    private long executingTask() {
        long id = fixture.service.create(员工, createRequest("关闭申请", at(1), at(5))).task().id();
        // 待审核期间先设好关联人：接受之后再改关联人算编辑，会把任务送回待审核。
        fixture.service.replaceAssignees(员工, id, List.of(队长));
        setOrder(id, 队长, 1);
        fixture.service.review(队长, id, ReviewDecision.ACCEPT);
        return id;
    }

    // 修改输入：改本方法 executingTask 准备的任务内容与关联人，以及 terminate 的员工编号、review 的队长编号和 ACCEPT。
    // executingTask 中的 createRequest、replaceAssignees、review 参数在本文件内；默认任务请求在 TaskFixture 生成。
    @Test void approvalClosesOnlyAfterReviewAndPreservesRelations() {
        long id = executingTask();
        TaskDetailResponse before = fixture.service.detail(员工, id);
        List<String> relationsBefore = relationRows(id);
        assertHasOrder(relationsBefore);
        var pending = fixture.service.terminate(员工, id);
        assertEquals(TaskStatus.TO_BE_CLOSED, pending.status());
        assertNull(pending.completedTime());
        assertCorePreserved(before, pending);
        assertEquals(0, fixture.service.completionRate(null).completed());
        assertEquals(1, fixture.service.completionRate(null).executable());
        var closed = fixture.service.review(队长, id, ReviewDecision.ACCEPT);
        assertEquals(TaskStatus.CLOSED, closed.status());
        assertNotNull(closed.completedTime());
        assertCorePreserved(before, closed);
        assertEquals(relationsBefore, relationRows(id));
        assertEquals(1, fixture.service.completionRate(null).completed());
        conflict(() -> fixture.service.terminate(员工, id));
        conflict(() -> fixture.service.review(队长, id, ReviewDecision.REJECT));
        assertEquals(closed, fixture.service.detail(队长, id));
        assertEquals(relationsBefore, relationRows(id));
    }

    // 修改输入：改本方法 executingTask 的任务内容与关联人，以及 terminate 的员工编号、review 的队长编号和 REJECT。
    // executingTask 中的创建与接受参数在本文件内；把 REJECT 改成 ACCEPT 会改变关闭结果。
    @Test void rejectionRestoresExecutionAndAllowsAnotherRequest() {
        long id = executingTask();
        var before = fixture.service.detail(员工, id);
        fixture.service.terminate(员工, id);
        var rejected = fixture.service.review(队长, id, ReviewDecision.REJECT);
        assertEquals(before, fixture.service.detail(员工, id));
        assertNull(rejected.completedTime());
        assertEquals(0, fixture.service.completionRate(null).completed());
        assertEquals(1, fixture.service.completionRate(null).executable());
        assertEquals(TaskStatus.TO_BE_CLOSED, fixture.service.terminate(员工, id).status());
    }

    // 验证重复申请、编辑、重提和关联人替换均被状态冲突拒绝，任务/关联/顺序不变。
    @Test void pendingClosureRejectsMutationAndDuplicateRequest() {
        long id = executingTask();
        var pending = fixture.service.terminate(员工, id);
        List<String> relationsBefore = relationRows(id);
        assertHasOrder(relationsBefore);
        conflict(() -> fixture.service.terminate(员工, id));
        conflict(() -> fixture.service.edit(员工, id, editRequest("改审批内容", at(2), at(6))));
        conflict(() -> fixture.service.resubmit(员工, id, editRequest("重提", at(2), at(6))));
        conflict(() -> fixture.service.replaceAssignees(员工, id, List.of()));
        assertEquals(pending, fixture.service.detail(员工, id));
        assertEquals(relationsBefore, relationRows(id));
        assertEquals(TaskStatus.TO_BE_CLOSED, fixture.service.list(
                员工, List.of(TaskStatus.TO_BE_CLOSED), 0, 20).items().get(0).status());
    }

    @Test void closureRequiresCreatorAndCurrentReviewer() {
        long id = executingTask();
        assertEquals(ErrorCode.FORBIDDEN, assertThrows(ApiException.class,
                () -> fixture.service.terminate(队长, id)).getCode());
        fixture.service.terminate(员工, id);
        for (var decision : ReviewDecision.values()) {
            assertEquals(ErrorCode.FORBIDDEN, assertThrows(ApiException.class,
                    () -> fixture.service.review(员工, id, decision)).getCode());
        }
        assertEquals(TaskStatus.TO_BE_CLOSED, fixture.service.detail(员工, id).status());
    }

    // 验证创始人作为当前负责人自审关闭，以及 ADMIN 当前负责人必须由创始人审核关闭。
    @Test
    void founderSelfClosesAndAdminRequiresFounderReview() {
        long founderTask = rootTask(创始人, "创始人自审关闭");
        TaskDetailResponse founderBefore = fixture.service.detail(创始人, founderTask);
        List<String> founderRelations = relationRows(founderTask);
        assertHasOrder(founderRelations);
        assertEquals(TaskStatus.IN_PROGRESS, founderBefore.status());
        TaskDetailResponse founderClosed = fixture.service.terminate(创始人, founderTask);
        assertEquals(TaskStatus.CLOSED, founderClosed.status());
        assertNotNull(founderClosed.completedTime());
        assertCorePreserved(founderBefore, founderClosed);
        assertEquals(founderRelations, relationRows(founderTask));
        conflict(() -> fixture.service.terminate(创始人, founderTask));
        conflict(() -> fixture.service.review(创始人, founderTask, ReviewDecision.ACCEPT));
        assertEquals(founderRelations, relationRows(founderTask));

        long adminTask = rootTask(管理员, "管理员待创始人审核");
        assertEquals(TaskStatus.PENDING_REVIEW, fixture.service.detail(管理员, adminTask).status());
        assertEquals(ErrorCode.FORBIDDEN, assertThrows(ApiException.class,
                () -> fixture.service.review(管理员, adminTask, ReviewDecision.ACCEPT)).getCode());
        assertEquals(TaskStatus.IN_PROGRESS, fixture.service.review(
                创始人, adminTask, ReviewDecision.ACCEPT).status());
        TaskDetailResponse adminBeforeClose = fixture.service.terminate(管理员, adminTask);
        assertEquals(TaskStatus.TO_BE_CLOSED, adminBeforeClose.status());
        assertNull(adminBeforeClose.completedTime());
        List<String> adminRelations = relationRows(adminTask);
        assertHasOrder(adminRelations);
        assertEquals(ErrorCode.FORBIDDEN, assertThrows(ApiException.class,
                () -> fixture.service.review(管理员, adminTask, ReviewDecision.ACCEPT)).getCode());
        assertEquals(TaskStatus.TO_BE_CLOSED, fixture.service.detail(管理员, adminTask).status());
        TaskDetailResponse adminClosed = fixture.service.review(
                创始人, adminTask, ReviewDecision.ACCEPT);
        assertEquals(TaskStatus.CLOSED, adminClosed.status());
        assertNotNull(adminClosed.completedTime());
        assertCorePreserved(adminBeforeClose, adminClosed);
        assertEquals(adminRelations, relationRows(adminTask));
        conflict(() -> fixture.service.terminate(管理员, adminTask));
        conflict(() -> fixture.service.review(创始人, adminTask, ReviewDecision.ACCEPT));
        assertEquals(adminRelations, relationRows(adminTask));
    }

    @Test
    void oldTeamLeadCannotReviewClosureAfterTeamMove() {
        fixture.organization.user(6L);
        fixture.organization.role(6L, Role.TEAM_LEAD);
        fixture.orgFacts.person(6L, Role.TEAM_LEAD, true, 10, 21)
                .team(21, 10, 6L, true);
        long id = fixture.service.create(员工,
                createRequest("换组后的关闭审核", at(1), at(5), List.of(员工, 6L))).task().id();
        setOrder(id, 6L, 1);
        fixture.service.review(队长, id, ReviewDecision.ACCEPT);
        fixture.service.terminate(员工, id);
        fixture.orgFacts.person(员工, Role.EMPLOYEE, true, 10, 21);
        TaskDetailResponse before = fixture.service.detail(员工, id);
        List<String> relations = relationRows(id);
        assertHasOrder(relations);

        for (ReviewDecision decision : ReviewDecision.values()) {
            assertEquals(ErrorCode.FORBIDDEN, assertThrows(ApiException.class,
                    () -> fixture.service.review(队长, id, decision)).getCode(),
                    "旧团队负责人不再是当前唯一审核人: " + decision);
            assertEquals(before, fixture.service.detail(员工, id));
            assertEquals(relations, relationRows(id));
        }

        TaskDetailResponse closed = fixture.service.review(6L, id, ReviewDecision.ACCEPT);
        assertEquals(TaskStatus.CLOSED, closed.status());
        assertNotNull(closed.completedTime());
        assertCorePreserved(before, closed);
        assertEquals(relations, relationRows(id));
    }

    private long rootTask(long actor, String name) {
        long id = fixture.service.create(actor,
                createRequest(name, at(1), at(5), List.of(员工), 10)).task().id();
        setOrder(id, 员工, 1);
        return id;
    }

    private void setOrder(long taskId, long userId, int displayOrder) {
        fixture.taskUserService.replacePersonalTop(userId,
                List.of(new PersonalTopTasksRequest.Entry(taskId, displayOrder)));
    }

    private void assertHasOrder(List<String> rows) {
        assertTrue(rows.stream().anyMatch(row -> !row.endsWith("|null")),
                "至少一条关联人应有非空 displayOrder");
    }

    private List<String> relationRows(long taskId) {
        return fixture.taskUsers.findByTaskIdOrderByIdAsc(taskId).stream()
                .map(relation -> relation.getId() + "|" + relation.getTaskId() + "|"
                        + relation.getUserId() + "|" + relation.isDisabled() + "|"
                        + relation.getDisplayOrder())
                .toList();
    }

    private void assertCorePreserved(TaskDetailResponse before, TaskDetailResponse after) {
        assertEquals(before.name(), after.name());
        assertEquals(before.detail(), after.detail());
        assertEquals(before.creatorId(), after.creatorId());
        assertEquals(before.departmentId(), after.departmentId());
        assertEquals(before.responsibleUserId(), after.responsibleUserId());
        assertEquals(before.startTime(), after.startTime());
        assertEquals(before.endTime(), after.endTime());
        assertEquals(before.createdTime(), after.createdTime());
        assertEquals(before.assigneeIds(), after.assigneeIds());
        assertEquals(before.allDay(), after.allDay());
        assertEquals(before.tags(), after.tags());
    }

    private void conflict(Runnable action) {
        assertEquals(ErrorCode.STATE_CONFLICT, assertThrows(ApiException.class, action::run).getCode());
    }
}
