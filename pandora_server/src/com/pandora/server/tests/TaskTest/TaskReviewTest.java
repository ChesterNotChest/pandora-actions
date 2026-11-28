package com.pandora.server.tests.TaskTest;


import com.pandora.server.services.TaskHistoryModule.TaskVersionRecorder;

import com.pandora.server.requests.PersonalTopTasksRequest;
import com.pandora.server.requests.TaskDetailResponse;
import com.pandora.server.requests.TaskReviewRequest.ReviewDecision;
import com.pandora.server.requests.TaskSubmissionResponse;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.services.shared.ApiException;
import com.pandora.server.services.shared.ErrorCode;
import org.junit.jupiter.api.DisplayName;
import java.util.List;
import org.junit.jupiter.api.Test;

import static com.pandora.server.tests.TaskTest.TaskFixture.创始人;
import static com.pandora.server.tests.TaskTest.TaskFixture.员工;
import static com.pandora.server.tests.TaskTest.TaskFixture.管理员;
import static com.pandora.server.tests.TaskTest.TaskFixture.老总;
import static com.pandora.server.tests.TaskTest.TaskFixture.队长;
import static com.pandora.server.tests.TaskTest.TaskFixture.at;
import static com.pandora.server.tests.TaskTest.TaskFixture.createRequest;
import static com.pandora.server.tests.TaskTest.TaskFixture.editRequest;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNotEquals;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import com.pandora.server.services.TaskResponsibleSuccessionService;
import com.pandora.server.requests.TaskReviewRequest;

/**
 * 状态转换矩阵、审核资格、驳回重提与终止。
 *
 * <p>逐格对照 {@code backend--task} 的状态转换表：创建、接受、驳回、修改并重新提交、
 * 终止五种动作，以及它们各自的操作者约束与目标状态。
 */
public class TaskReviewTest {

    private final TaskFixture fixture = new TaskFixture();

    // ── 审核 ─────────────────────────────────────────────────────

    @Test
    @DisplayName("上级接受待审核任务：原子转为进行中，不写完成时间且保留内容/归属/关联")
    // 修改输入：改本方法 review(队长, id, ReviewDecision.ACCEPT) 的操作者/决定；id 由 pendingTaskWithRelations 创建为待审核员工任务。
    // pendingTaskWithRelations 中的 createRequest 默认值在 TaskFixture 生成；改创建者或先审核会改变状态前提。
    void acceptMovesPendingToInProgress() {
        long id = pendingTaskWithRelations();
        TaskDetailResponse before = fixture.service.detail(员工, id);
        List<String> relationsBefore = relationRows(id);
        assertHasOrder(relationsBefore);

        TaskDetailResponse after = fixture.service.review(队长, id, ReviewDecision.ACCEPT);

        assertEquals(TaskStatus.IN_PROGRESS, after.status());
        assertNull(after.completedTime(), "接受不是完成");
        assertCorePreserved(before, after);
        assertEquals(relationsBefore, relationRows(id));
    }

    @Test
    @DisplayName("上级驳回待审核任务：转为已驳回，不记录完成且保留内容/归属/关联")
    // 修改输入：改本方法 review(队长, id, ReviewDecision.REJECT) 的操作者/决定；id 由 pendingTaskWithRelations 创建为待审核员工任务。
    // pendingTaskWithRelations 中的默认请求在 TaskFixture 生成；把 REJECT 改成 ACCEPT 会改变结果。
    void rejectMovesPendingToRejectedWithoutCompletionTime() {
        long id = pendingTaskWithRelations();
        TaskDetailResponse before = fixture.service.detail(员工, id);
        List<String> relationsBefore = relationRows(id);
        assertHasOrder(relationsBefore);

        TaskDetailResponse after = fixture.service.review(队长, id, ReviewDecision.REJECT);

        assertEquals(TaskStatus.REJECTED, after.status());
        assertNotEquals(TaskStatus.CLOSED, after.status(), "已驳回不是已关闭");
        assertNull(after.completedTime(), "驳回不填写表示实际完成的完成时间");
        assertCorePreserved(before, after);
        assertEquals(relationsBefore, relationRows(id));
    }

    @Test
    @DisplayName("非当前审核人不能真实审核待审核任务：历史创建人/普通关联/全局身份均拒绝")
    void nonCurrentIdentitiesCannotReviewPending() {
        long id = pendingTaskWithRelations();
        TaskDetailResponse before = fixture.service.detail(员工, id);
        List<String> relationsBefore = relationRows(id);
        assertHasOrder(relationsBefore);

        for (long actor : new long[]{员工, 6L, 管理员, 创始人}) {
            for (ReviewDecision decision : ReviewDecision.values()) {
                ApiException ex = assertThrows(ApiException.class,
                        () -> fixture.service.review(actor, id, decision));
                assertEquals(ErrorCode.FORBIDDEN, ex.getCode(), "actor=" + actor + " decision=" + decision);
                assertEquals(before, fixture.service.detail(员工, id));
                assertEquals(relationsBefore, relationRows(id));
            }
        }

        assertEquals(TaskStatus.IN_PROGRESS,
                fixture.service.review(队长, id, ReviewDecision.ACCEPT).status());
    }

    @Test
    @DisplayName("非当前审核人不能真实审核待关闭任务：历史创建人/普通关联/全局身份均拒绝")
    void nonCurrentIdentitiesCannotReviewClosure() {
        long id = pendingTaskWithRelations();
        fixture.service.review(队长, id, ReviewDecision.ACCEPT);
        fixture.service.terminate(员工, id);
        TaskDetailResponse beforeClose = fixture.service.detail(员工, id);
        List<String> relationsBefore = relationRows(id);
        assertHasOrder(relationsBefore);
        assertEquals(TaskStatus.TO_BE_CLOSED, beforeClose.status());

        for (long actor : new long[]{员工, 6L, 管理员, 创始人}) {
            for (ReviewDecision decision : ReviewDecision.values()) {
                ApiException ex = assertThrows(ApiException.class,
                        () -> fixture.service.review(actor, id, decision));
                assertEquals(ErrorCode.FORBIDDEN, ex.getCode(), "actor=" + actor + " decision=" + decision);
                assertEquals(beforeClose, fixture.service.detail(员工, id));
                assertEquals(relationsBefore, relationRows(id));
            }
        }

        TaskDetailResponse closed = fixture.service.review(队长, id, ReviewDecision.ACCEPT);
        assertEquals(TaskStatus.CLOSED, closed.status());
        assertNotNull(closed.completedTime());
        assertCorePreserved(beforeClose, closed);
        assertEquals(relationsBefore, relationRows(id));
    }

    @Test
    @DisplayName("同级不可审核：管理员审不了创始人创建的任务，完全放行不由审核资格绕过")
    void peersCannotReviewEachOther() {
        fixture.repository.seed(7, 创始人, TaskStatus.PENDING_REVIEW, at(1), at(5), at(1), null);

        ApiException ex = assertThrows(ApiException.class,
                () -> fixture.service.review(管理员, 7, ReviewDecision.ACCEPT));

        assertEquals(ErrorCode.FORBIDDEN, ex.getCode());
        assertEquals(TaskStatus.PENDING_REVIEW, fixture.service.detail(管理员, 7).status());
    }

    @Test
    @DisplayName("下级不可审核上级：严格更高是审核资格的唯一判据")
    // 修改输入：改本方法 repository.seed(8, 老总, PENDING_REVIEW, at(1), at(5), at(1), null) 的任务编号/创建者/状态/时间，以及 review(队长, 8, ACCEPT) 的操作者/任务/决定。
    // seed 的创建者层级直接决定审核资格；改创建者后同步调整 FORBIDDEN 断言。
    void subordinatesCannotReviewSuperiors() {
        fixture.repository.seed(8, 老总, TaskStatus.PENDING_REVIEW, at(1), at(5), at(1), null);

        ApiException ex = assertThrows(ApiException.class,
                () -> fixture.service.review(队长, 8, ReviewDecision.ACCEPT));

        assertEquals(ErrorCode.FORBIDDEN, ex.getCode());
    }

    @Test
    @DisplayName("并发审核：输掉的那一次得到状态冲突，且不改写数据")
    // 修改输入：改本方法 review(队长, id, ACCEPT) 的参数，并在 pendingTaskOfEmployee 后设置或取消 loseNextUpdateRace。
    // 该标志触发条件更新 0 行；去掉它需同步调整 STATE_CONFLICT 断言。
    void losingConcurrentReviewGetsStateConflict() {
        long id = pendingTaskOfEmployee();
        fixture.repository.loseNextUpdateRace = true;

        ApiException ex = assertThrows(ApiException.class,
                () -> fixture.service.review(队长, id, ReviewDecision.ACCEPT));

        assertEquals(ErrorCode.STATE_CONFLICT, ex.getCode());
        assertEquals(TaskStatus.PENDING_REVIEW, fixture.service.detail(员工, id).status(),
                "0 行的条件更新不改写任何数据");
    }

    @Test
    @DisplayName("已离开待审核后不再被审核改变：已完成的决定不被覆盖")
    // 修改输入：改本方法第一次 review(队长, id, ACCEPT) 和第二次 review(老总, id, REJECT) 的操作者/决定。
    // id 由 pendingTaskOfEmployee 创建为待审核员工任务；改第一次决定会改变第二次的状态前提。
    void reviewedTaskCannotBeReviewedAgain() {
        long id = pendingTaskOfEmployee();
        fixture.service.review(队长, id, ReviewDecision.ACCEPT);

        ApiException ex = assertThrows(ApiException.class,
                () -> fixture.service.review(队长, id, ReviewDecision.REJECT));

        assertEquals(ErrorCode.STATE_CONFLICT, ex.getCode());
        assertEquals(TaskStatus.IN_PROGRESS, fixture.service.detail(员工, id).status());
    }

    // ── 终止 ─────────────────────────────────────────────────────

    @Test
    @DisplayName("待审核任务不能直接完成：创建者终止被拒，审核仍须由有资格的上级执行")
    // 修改输入：改本方法 terminate(员工, id) 的操作者；id 由 pendingTaskOfEmployee 创建为待审核任务。
    // 若先审核或改创建者，需同步调整 STATE_CONFLICT 和状态断言。
    void pendingTaskCannotBeTerminated() {
        long id = pendingTaskOfEmployee();

        ApiException ex = assertThrows(ApiException.class, () -> fixture.service.terminate(员工, id));

        assertEquals(ErrorCode.STATE_CONFLICT, ex.getCode());
        assertEquals(TaskStatus.PENDING_REVIEW, fixture.service.detail(员工, id).status());
    }

    @Test
    @DisplayName("创建者申请关闭进行中的任务：进入待关闭且尚未记录完成时间")
    // 修改输入：改本方法 terminate(员工, id) 的操作者；id 由 inProgressTaskOfEmployee 先创建待审核任务再接受为进行中。
    // inProgressTaskOfEmployee 内的创建与审核参数需一起改，默认请求在 TaskFixture 生成。
    void creatorTerminatesInProgressTask() {
        long id = inProgressTaskOfEmployee();

        TaskDetailResponse after = fixture.service.terminate(员工, id);

        assertEquals(TaskStatus.TO_BE_CLOSED, after.status());
        assertNull(after.completedTime(), "关闭申请不是完成");
    }

    @Test
    @DisplayName("非创建者不能终止：管理员也不能替他人终止")
    // 修改输入：改本方法 terminate(管理员, id) 的非创建者操作者；id 由 inProgressTaskOfEmployee 创建并进行中。
    // 改操作者或创建者需同步调整 FORBIDDEN 和状态断言。
    void onlyCreatorCanTerminate() {
        long id = inProgressTaskOfEmployee();

        ApiException ex = assertThrows(ApiException.class, () -> fixture.service.terminate(管理员, id));

        assertEquals(ErrorCode.FORBIDDEN, ex.getCode());
        assertEquals(TaskStatus.IN_PROGRESS, fixture.service.detail(员工, id).status());
    }

    @Test
    @DisplayName("已驳回任务不能被终止为已关闭，也不记录完成时间")
    // 修改输入：改本方法 review(队长, id, REJECT) 的决定和 terminate(员工, id) 的操作者；id 由 pendingTaskOfEmployee 创建。
    // REJECT 使任务进入已驳回；改决定会改变终止前提。
    void rejectedTaskCannotBeTerminated() {
        long id = pendingTaskOfEmployee();
        fixture.service.review(队长, id, ReviewDecision.REJECT);

        ApiException ex = assertThrows(ApiException.class, () -> fixture.service.terminate(员工, id));

        assertEquals(ErrorCode.STATE_CONFLICT, ex.getCode());
        TaskDetailResponse after = fixture.service.detail(员工, id);
        assertEquals(TaskStatus.REJECTED, after.status());
        assertNull(after.completedTime());
    }

    // ── 一般编辑与重新判定 ───────────────────────────────────────

    @Test
    @DisplayName("一般编辑不改写状态：待审核仍是待审核，不能借编辑绕过审核")
    // 修改输入：改本方法 edit(员工, id, editRequest("改了名字", at(2), at(6))) 的操作者、名称和起止；id 由 pendingTaskOfEmployee 创建为待审核任务。
    // editRequest 的详情默认在 TaskFixture 生成；改内容或状态前提后同步调整断言。
    void editingCannotBypassReview() {
        long id = pendingTaskOfEmployee();

        TaskSubmissionResponse after = fixture.service.edit(员工, id, editRequest("改了名字", at(2), at(6)));

        assertEquals(TaskStatus.PENDING_REVIEW, after.task().status(), "状态不由编辑改写");
        assertEquals("改了名字", after.task().name(), "内容确实改了");
    }

    @Test
    @DisplayName("待审核任务实际编辑时当前审核人为本人则即时通过")
    void pendingEditByCurrentSelfReviewerImmediatelyApproves() {
        long id = 98001L;
        fixture.repository.seed(id, 创始人, TaskStatus.PENDING_REVIEW,
                at(1), at(5), at(1), null);
        assertEquals(创始人, fixture.taskPermission.currentReviewer(
                fixture.repository.findById(id).orElseThrow()).orElseThrow());
        var updated = fixture.service.edit(创始人, id,
                editRequest("自审实际修改", at(2), at(6)));
        assertEquals(TaskStatus.IN_PROGRESS, updated.task().status());
        assertEquals("自审实际修改", updated.task().name());
    }

    @Test
    @DisplayName("一般编辑不改写已驳回状态：驳回后须走重新提交入口")
    // 修改输入：改本方法 review(队长, id, REJECT) 的决定和 edit(员工, id, editRequest("改了但没重提", at(2), at(7))) 的名称/起止。
    // id 由 pendingTaskOfEmployee 创建；驳回后再编辑，改状态操作会改变前提。
    void editingRejectedTaskKeepsRejected() {
        long id = pendingTaskOfEmployee();
        fixture.service.review(队长, id, ReviewDecision.REJECT);

        TaskSubmissionResponse after = fixture.service.edit(员工, id, editRequest("改了但没重提", at(2), at(7)));

        assertEquals(TaskStatus.REJECTED, after.task().status());
    }

    @Test
    @DisplayName("已通过任务的关键内容变更后重新判定：需要审核则回到待审核")
    // 修改输入：改本方法 edit(员工, id, editRequest("改了名称", at(2), at(6))) 的名称和起止；id 由 inProgressTaskOfEmployee 创建并审核为进行中。
    // 改内容或创建者职位会改变重审结果；默认请求在 TaskFixture 生成。
    void contentChangeOnApprovedTaskReopensReview() {
        long id = inProgressTaskOfEmployee();

        TaskSubmissionResponse after = fixture.service.edit(员工, id, editRequest("改了名称", at(2), at(6)));

        assertEquals(TaskStatus.PENDING_REVIEW, after.task().status(), "按当前负责人与当前审核人重新判定");
    }

    @Test
    @DisplayName("当前审核人为本人时实际关联变更即时通过")
    void associationChangeBySelfReviewerStaysInProgress() {
        long id = fixture.service.create(创始人,
                createRequest("自审关联", at(1), at(5), List.of(员工), 10)).task().id();
        assertEquals(TaskStatus.IN_PROGRESS, fixture.service.detail(创始人, id).status());
        var after = fixture.service.replaceAssignees(创始人, id, List.of(老总));
        assertEquals(TaskStatus.IN_PROGRESS, after.status());
        assertEquals(List.of(老总), after.assigneeIds());
    }

    @Test
    @DisplayName("同部门换团队后实际内容编辑按新团队负责人重判，旧审核人无权、新审核人可接受")
    void contentChangeAfterSameDepartmentTeamMoveUsesNewTeamLead() {
        fixture.organization.user(6L);
        fixture.orgFacts
                .person(6L, Role.TEAM_LEAD, true, 10, 21)
                .team(21, 10, 6L, true);
        long id = fixture.service.create(员工, createRequest(
                "同部门换组", at(1), at(5), List.of(员工, 队长, 6L))).task().id();
        setOrder(id, 6L, 1);
        fixture.service.review(队长, id, ReviewDecision.ACCEPT);

        // 创建人、部门与角色不变，只把普通负责人从团队 20 调到同部门团队 21。
        fixture.orgFacts.person(员工, Role.EMPLOYEE, true, 10, 21);

        TaskSubmissionResponse after = fixture.service.edit(员工, id,
                editRequest("换组后改名", at(2), at(6)));

        assertEquals(TaskStatus.PENDING_REVIEW, after.task().status(),
                "实际内容编辑重新解析团队 21 的当前负责人");
        TaskDetailResponse pending = fixture.service.detail(员工, id);
        List<String> relationsBefore = relationRows(id);
        assertHasOrder(relationsBefore);
        for (ReviewDecision decision : ReviewDecision.values()) {
            assertEquals(ErrorCode.FORBIDDEN, assertThrows(ApiException.class,
                    () -> fixture.service.review(队长, id, decision)).getCode(),
                    "旧团队负责人不再是当前唯一审核人: " + decision);
            assertEquals(pending, fixture.service.detail(员工, id));
            assertEquals(relationsBefore, relationRows(id));
        }
        assertEquals(TaskStatus.IN_PROGRESS,
                fixture.service.review(6L, id, ReviewDecision.ACCEPT).status(),
                "新团队负责人具备当前审核资格");
    }

    @Test
    @DisplayName("关键内容未变的编辑不触发重新审核")
    // 修改输入：改本方法 edit(员工, id, editRequest("员工任务", at(1), at(5))) 的名称和起止，必须与创建时一致才是未变。
    // id 由 inProgressTaskOfEmployee 创建；改任意一项都会触发重审。
    void unchangedContentDoesNotReopenReview() {
        long id = inProgressTaskOfEmployee();

        TaskSubmissionResponse after = fixture.service.edit(员工, id,
                editRequest("员工任务", at(1), at(5)));

        assertEquals(TaskStatus.IN_PROGRESS, after.task().status(), "只是重新保存了一遍");
    }

    @Test
    @DisplayName("编辑重判不查询实际上级账号：即使只剩创建者，仍按职位进入待审核")
    void reopenedReviewDoesNotQueryActualReviewerAccounts() {
        long id = inProgressTaskOfEmployee();
        fixture.actors.remove(管理员).remove(创始人).remove(老总).remove(队长);
        fixture.actors.failOnActualAccountCollectionQuery();

        TaskSubmissionResponse after = fixture.service.edit(员工, id,
                editRequest("改了名称", at(2), at(6)));

        assertEquals(TaskStatus.PENDING_REVIEW, after.task().status());
        assertNull(after.notice(), "不再按实际审核人数量生成提示");
    }

    @Test
    @DisplayName("已关闭的任务不可再修改")
    // 修改输入：改本方法 terminate(员工, id)、review(队长, id, ACCEPT) 和 edit(员工, id, editRequest("改已关闭的", at(1), at(5))) 的参数。
    // id 由 inProgressTaskOfEmployee 创建；先终止再接受才成为已关闭，改顺序会改变状态前提。
    void closedTaskIsFinal() {
        long id = inProgressTaskOfEmployee();
        fixture.service.terminate(员工, id);
        fixture.service.review(队长, id, ReviewDecision.ACCEPT);

        ApiException ex = assertThrows(ApiException.class,
                () -> fixture.service.edit(员工, id, editRequest("改已关闭的", at(1), at(5))));

        assertEquals(ErrorCode.STATE_CONFLICT, ex.getCode());
    }

    // ── 驳回后修改并重新提交 ─────────────────────────────────────

    @Test
    @DisplayName("驳回后修改并重新提交：保留同一任务标识，按当前负责人与当前审核人重新判定")
    // 修改输入：改本方法 review(队长, id, REJECT) 的决定和 resubmit(员工, id, editRequest("整改后的任务", at(2), at(7))) 的名称/起止。
    // id 由 pendingTaskOfEmployee 创建；重提前必须已驳回，默认请求在 TaskFixture 生成。
    void resubmitKeepsIdentityAndReevaluates() {
        long id = pendingTaskOfEmployee();
        fixture.service.review(队长, id, ReviewDecision.REJECT);

        TaskSubmissionResponse response = fixture.service.resubmit(员工, id,
                editRequest("整改后的任务", at(2), at(7)));

        assertEquals(id, response.task().id(), "保留同一任务标识");
        assertEquals("整改后的任务", response.task().name());
        assertEquals(TaskStatus.PENDING_REVIEW, response.task().status());
    }

    @Test
    @DisplayName("重新提交不查询实际上级账号：即使只剩创建者，仍按职位进入待审核")
    void resubmitDoesNotQueryActualReviewerAccounts() {
        long id = pendingTaskOfEmployee();
        fixture.service.review(队长, id, ReviewDecision.REJECT);
        fixture.actors.remove(管理员).remove(创始人).remove(老总).remove(队长);
        fixture.actors.failOnActualAccountCollectionQuery();

        TaskSubmissionResponse response = fixture.service.resubmit(员工, id,
                editRequest("整改后仍待审核", at(2), at(7)));

        assertEquals(TaskStatus.PENDING_REVIEW, response.task().status());
        assertNull(response.notice(), "不再按实际审核人数量生成提示");
    }

    @Test
    @DisplayName("负责人失效顺延到既有创始人后，由新 owner 重提自审；旧 creator 回来后不能重提")
    void resubmitAfterSuccessionToFounderUsesCurrentOwnerSelfReview() {
        long id = fixture.service.create(员工,
                createRequest("顺延重提", at(1), at(5))).task().id();
        fixture.service.review(队长, id, ReviewDecision.REJECT);

        // 负责人失效且部门负责人槽为空，合法顺延到既有创始人；根身份不改变。
        fixture.orgFacts.person(员工, Role.EMPLOYEE, false, 10, 20);
        fixture.orgFacts.department(10, null, true);
        var succession = new com.pandora.server.services.TaskResponsibleSuccessionService(
                fixture.repository, fixture.orgFacts, fixture.hierarchy,
                org.mockito.Mockito.mock(com.pandora.server.services.TaskHistoryModule.TaskVersionRecorder.class),
                TestTaskWriteLocks.with(fixture.repository));
        var result = succession.succeedIfInvalid(id, 创始人);
        assertTrue(result.changed());
        assertEquals(创始人, result.responsibleUserId());
        assertNull(fixture.taskUsers.rowOf(id, 员工),
                "顺延不得自动为原负责人/创建人新建普通关联");

        TaskSubmissionResponse response = fixture.service.resubmit(创始人, id,
                editRequest("顺延后整改", at(2), at(7)));
        assertEquals(TaskStatus.IN_PROGRESS, response.task().status(),
                "创始人作为当前 owner 且是唯一审核人本人，重提自审通过");

        // 旧 creator 复职不恢复负责人身份，不能凭创建身份重提。
        fixture.orgFacts.person(员工, Role.EMPLOYEE, true, 10, 20);
        assertEquals(ErrorCode.FORBIDDEN, assertThrows(ApiException.class,
                () -> fixture.service.resubmit(员工, id,
                        editRequest("旧创建人重提", at(2), at(7)))).getCode());
        assertFalse(fixture.taskPermission.canView(员工,
                fixture.repository.findById(id).orElseThrow()),
                "没有普通关联时旧 creator 不能凭历史身份查看");
        assertFalse(fixture.taskPermission.canEdit(员工,
                fixture.repository.findById(id).orElseThrow()));
        assertNull(fixture.taskUsers.rowOf(id, 员工), "原负责人复职仍不自动建关联");
        assertEquals(ErrorCode.FORBIDDEN, assertThrows(ApiException.class,
                () -> fixture.taskUserService.listAssigneeIds(员工, id)).getCode());

        // 当前 owner 手工关联后才获得查看，仍不恢复编辑权或负责人身份。
        fixture.taskUserService.replaceAssignees(创始人, id, List.of(员工));
        fixture.taskUserService.replacePersonalTop(员工,
                List.of(new PersonalTopTasksRequest.Entry(id, 3)));
        TaskDetailResponse associated = fixture.service.detail(创始人, id);
        assertTrue(fixture.taskPermission.canView(员工,
                fixture.repository.findById(id).orElseThrow()));
        assertFalse(fixture.taskPermission.canEdit(员工,
                fixture.repository.findById(id).orElseThrow()));
        assertEquals(创始人, associated.responsibleUserId());
        assertFalse(fixture.taskUsers.rowOf(id, 员工).isDisabled());
        assertEquals(3, fixture.taskUsers.rowOf(id, 员工).getDisplayOrder());

        // 新 owner 可走到 CLOSED；creator、关联及顺序保持不变。
        TaskDetailResponse ended = fixture.service.terminate(创始人, id);
        assertEquals(TaskStatus.CLOSED, ended.status(),
                "FOUNDER 当前 owner 且是当前审核人本人，terminate 必须直接关闭");
        assertNotNull(ended.completedTime(), "CLOSED 必须记录完成时间");
        var closed = fixture.repository.findById(id).orElseThrow();
        assertEquals(TaskStatus.CLOSED, closed.getStatus());
        assertEquals(员工, closed.getCreatorId(), "creator 不因顺延/关闭改写");
        assertEquals(创始人, closed.getResponsibleUserId(), "owner 仍为新 founder");
        var retained = fixture.taskUsers.rowOf(id, 员工);
        assertFalse(retained.isDisabled(), "关闭不清普通关联");
        assertEquals(3, retained.getDisplayOrder(), "关闭不清个人顺序");
    }

    @Test
    @DisplayName("非创建者不能重新提交他人被驳回的任务")
    // 修改输入：改本方法 review(队长, id, REJECT) 和 resubmit(队长, id, editRequest("越权整改", at(2), at(7))) 的操作者/名称/起止。
    // id 由 pendingTaskOfEmployee 创建；要验证其他权限分支，替换重提操作者。
    void onlyCreatorCanResubmit() {
        long id = pendingTaskOfEmployee();
        fixture.service.review(队长, id, ReviewDecision.REJECT);

        ApiException ex = assertThrows(ApiException.class,
                () -> fixture.service.resubmit(队长, id, editRequest("越权整改", at(2), at(7))));

        assertEquals(ErrorCode.FORBIDDEN, ex.getCode());
    }

    // ── 构造 ─────────────────────────────────────────────────────

    private long pendingTaskOfEmployee() {
        return fixture.service.create(员工, createRequest("员工任务", at(1), at(5))).task().id();
    }

    private long inProgressTaskOfEmployee() {
        long id = pendingTaskOfEmployee();
        fixture.service.review(队长, id, ReviewDecision.ACCEPT);
        return id;
    }

    private long pendingTaskWithRelations() {
        fixture.organization.user(6L);
        fixture.organization.role(6L, Role.EMPLOYEE);
        fixture.orgFacts.person(6L, Role.EMPLOYEE, true, 10, 20);
        long id = fixture.service.create(员工,
                createRequest("员工任务", at(1), at(5), List.of(员工, 6L))).task().id();
        setOrder(id, 6L, 1);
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
}
