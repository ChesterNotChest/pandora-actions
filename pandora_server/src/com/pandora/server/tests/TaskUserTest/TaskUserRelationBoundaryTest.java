package com.pandora.server.tests.TaskUserTest;

import com.pandora.server.tests.TaskTest.TaskFixture;

import com.pandora.server.tests.*;

import com.pandora.server.requests.PersonalTopTasksRequest;
import com.pandora.server.requests.TaskDetailResponse;
import com.pandora.server.schema.PermissionCriterion;
import com.pandora.server.schema.PermissionOperation;
import com.pandora.server.schema.PermissionResource;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.Task;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.schema.TaskUser;
import com.pandora.server.services.ApiException;
import com.pandora.server.services.ErrorCode;
import com.pandora.server.services.TagTargetModule.TagProjection;
import com.pandora.server.services.TaskModule.TaskPermission;
import com.pandora.server.services.TaskUserService;
import org.junit.jupiter.api.Test;

import java.util.Arrays;
import java.util.List;

import static com.pandora.server.tests.TaskTest.TaskFixture.at;
import static com.pandora.server.tests.TaskTest.TaskFixture.createRequest;
import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;
import com.pandora.server.requests.TaskReviewRequest;

/** 任务用户关系核心方法的直接输入分区，补足仅有间接调用的路径。 */
public class TaskUserRelationBoundaryTest {

    private final TaskFixture fixture = new TaskFixture();

    @Test void lockAssigneesIgnoresNullsDeduplicatesAndSorts() {
        fixture.taskUserService.lockAssignees(Arrays.asList(3L, null, 1L, 3L));
        assertEquals(List.of(1L, 3L), fixture.lifecycleLock.locked());

        fixture.lifecycleLock.clear();
        fixture.taskUserService.lockAssignees(null);
        fixture.taskUserService.lockAssignees(List.of());
        assertTrue(fixture.lifecycleLock.locked().isEmpty());
    }

    @Test void assignForNewTaskWritesDistinctRelationsAndReplaysIdempotently() {
        fixture.taskUserService.assignForNewTask(55L, Arrays.asList(5L, 3L, 5L));
        assertEquals(List.of(5L, 3L), fixture.taskUserService.listAssigneeIds(55L));

        fixture.taskUserService.assignForNewTask(55L, List.of(3L));
        assertEquals(List.of(3L), fixture.taskUserService.listAssigneeIds(55L),
                "整组替换后旧关联失效");
        assertEquals(1, fixture.taskUserService.relatedTaskIdsOfUser(3L).size());

        ApiException missing = assertThrows(ApiException.class,
                () -> fixture.taskUserService.assignForNewTask(56L, List.of(99L)));
        assertEquals(ErrorCode.NOT_FOUND, missing.getCode());
        assertTrue(fixture.taskUserService.listAssigneeIds(56L).isEmpty(),
                "未知关联人不得留下半写关系");
    }

    @Test void requireUsersExistRejectsNullElementAndUnknownUserWithoutWriting() {
        fixture.taskUserService.requireUsersExist(List.of(5L, 3L));
        fixture.taskUserService.requireUsersExist(List.of());
        fixture.taskUserService.requireUsersExist(null);

        ApiException nullId = assertThrows(ApiException.class,
                () -> fixture.taskUserService.requireUsersExist(Arrays.asList(5L, null)));
        assertEquals(ErrorCode.VALIDATION_FAILED, nullId.getCode());

        ApiException missing = assertThrows(ApiException.class,
                () -> fixture.taskUserService.requireUsersExist(List.of(99L)));
        assertEquals(ErrorCode.NOT_FOUND, missing.getCode());
        assertTrue(fixture.taskUserService.listAssigneeIds(99L).isEmpty());
    }

    @Test void assigneeReadsCoverPermissionMissingTaskAndEmptyBoundary() {
        long taskId = fixture.service.create(TaskFixture.员工,
                createRequest("关联读取", at(1), at(5))).task().id();
        fixture.taskUserService.assignForNewTask(taskId, List.of(TaskFixture.队长));

        assertEquals(List.of(TaskFixture.队长),
                fixture.taskUserService.listAssigneeIds(TaskFixture.员工, taskId));
        assertEquals(ErrorCode.NOT_FOUND, assertThrows(ApiException.class,
                () -> fixture.taskUserService.listAssigneeIds(TaskFixture.员工, 999L)).getCode());
        for (long invalid : new long[]{0L, -1L}) {
            assertEquals(ErrorCode.NOT_FOUND, assertThrows(ApiException.class,
                    () -> fixture.taskUserService.listAssigneeIds(TaskFixture.员工, invalid)).getCode());
        }
        fixture.actors.employee(6L);
        assertEquals(ErrorCode.FORBIDDEN, assertThrows(ApiException.class,
                () -> fixture.taskUserService.listAssigneeIds(6L, taskId)).getCode());

        assertEquals(List.of(), fixture.taskUserService.listAssigneeIds(999L));
    }

    @Test void relatedTaskIdsExcludeDisabledRelationsAndEmptyUser() {
        fixture.taskUserService.assignForNewTask(1L, List.of(TaskFixture.员工));
        fixture.taskUserService.assignForNewTask(2L, List.of(TaskFixture.员工));
        fixture.taskUserService.assignForNewTask(2L, List.of(TaskFixture.队长));

        assertEquals(List.of(1L), fixture.taskUserService.relatedTaskIdsOfUser(TaskFixture.员工));
        assertEquals(List.of(2L), fixture.taskUserService.relatedTaskIdsOfUser(TaskFixture.队长));
        assertEquals(List.of(), fixture.taskUserService.relatedTaskIdsOfUser(999L));
    }

    @Test void listAssigneeIdsWithoutPermissionCheckReturnsActiveRowsOnly() {
        Task task = fixture.repository.seed(31L, TaskFixture.员工,
                com.pandora.server.schema.TaskStatus.IN_PROGRESS, at(1), at(5), at(1), null);
        fixture.taskUserService.assignForNewTask(task.getId(), List.of(TaskFixture.队长));
        assertEquals(List.of(TaskFixture.队长), fixture.taskUserService.listAssigneeIds(task.getId()));

        fixture.taskUserService.assignForNewTask(task.getId(), List.of());
        assertEquals(List.of(), fixture.taskUserService.listAssigneeIds(task.getId()));
    }

    @Test void replacePersonalTopAcceptsEmptyAndTenItemBoundaries() {
        List<PersonalTopTasksRequest.Entry> ten = new java.util.ArrayList<>();
        for (int i = 1; i <= 10; i++) {
            long taskId = fixture.service.create(TaskFixture.员工,
                    createRequest("个人名单" + i, at(1), at(i))).task().id();
            fixture.taskUserService.assignForNewTask(taskId, List.of(TaskFixture.员工));
            ten.add(new PersonalTopTasksRequest.Entry(taskId, i));
        }

        var saved = fixture.taskUserService.replacePersonalTop(TaskFixture.员工, ten);
        assertEquals(10, saved.size());
        assertEquals(10, fixture.taskUserService.personalTop(TaskFixture.员工).size());

        assertTrue(fixture.taskUserService.replacePersonalTop(TaskFixture.员工, List.of()).isEmpty());
        assertTrue(fixture.taskUserService.personalTop(TaskFixture.员工).isEmpty());
    }

    @Test void deniedViewScopeKeepsStoredOrderButReturnsEmptyPortalsAndRejectsSelection() {
        long taskId = fixture.service.create(TaskFixture.管理员,
                createRequest("离职门户", at(1), at(20), null, 10)).task().id();
        fixture.taskUserService.replaceAssignees(TaskFixture.管理员, taskId,
                List.of(TaskFixture.员工));
        fixture.taskUserService.replacePersonalTop(TaskFixture.员工,
                List.of(new PersonalTopTasksRequest.Entry(taskId, 1)));

        fixture.orgFacts.person(TaskFixture.员工, Role.EMPLOYEE, false, 10, 20);

        assertTrue(fixture.taskUserService.homeTopTen(TaskFixture.员工).isEmpty());
        assertTrue(fixture.taskUserService.upcomingHome(TaskFixture.员工).isEmpty());
        assertTrue(fixture.taskUserService.personalTop(TaskFixture.员工).isEmpty());
        assertTrue(fixture.taskUserService.candidateTasks(TaskFixture.员工, 0, 20).items().isEmpty());
        assertEquals(ErrorCode.FORBIDDEN, assertThrows(ApiException.class, () ->
                fixture.taskUserService.replacePersonalTop(TaskFixture.员工,
                        List.of(new PersonalTopTasksRequest.Entry(taskId, 1)))).getCode());

        var retained = fixture.taskUsers.findByTaskIdAndUserId(taskId, TaskFixture.员工)
                .orElseThrow();
        assertFalse(retained.isDisabled());
        assertEquals(1, retained.getDisplayOrder(), "离职后不读时删除既有顺序");

        fixture.orgFacts.person(TaskFixture.员工, Role.EMPLOYEE, true, 10, 20);
        assertEquals(List.of(taskId), fixture.taskUserService.homeTopTen(TaskFixture.员工)
                .stream().map(row -> row.id()).toList());
        assertEquals(List.of(taskId), fixture.taskUserService.personalTop(TaskFixture.员工)
                .stream().map(row -> row.task().id()).toList());
    }

    @Test void replaceAssigneesRejectsMissingTaskAndCompletedState() {
        assertEquals(ErrorCode.NOT_FOUND, assertThrows(ApiException.class,
                () -> fixture.taskUserService.replaceAssignees(TaskFixture.管理员, 999L,
                        List.of(TaskFixture.员工))).getCode());

        Task closed = fixture.repository.seed(32L, TaskFixture.员工,
                com.pandora.server.schema.TaskStatus.CLOSED, at(1), at(5), at(1), at(5));
        assertEquals(ErrorCode.STATE_CONFLICT, assertThrows(ApiException.class,
                () -> fixture.taskUserService.replaceAssignees(TaskFixture.员工, closed.getId(),
                        List.of(TaskFixture.员工))).getCode());
        assertTrue(fixture.taskUserService.listAssigneeIds(closed.getId()).isEmpty());
    }

    @Test void replacePersonalTopAcceptsFiveAndNineItemLists() {
        List<PersonalTopTasksRequest.Entry> nine = new java.util.ArrayList<>();
        List<Long> nineIds = new java.util.ArrayList<>();
        for (int i = 1; i <= 9; i++) {
            long taskId = fixture.service.create(TaskFixture.员工,
                    createRequest("容量名单" + i, at(1), at(i))).task().id();
            fixture.taskUserService.assignForNewTask(taskId, List.of(TaskFixture.员工));
            nine.add(new PersonalTopTasksRequest.Entry(taskId, i));
            nineIds.add(taskId);
        }

        var five = fixture.taskUserService.replacePersonalTop(
                TaskFixture.员工, nine.subList(0, 5));
        assertEquals(5, five.size());
        assertEquals(nineIds.subList(0, 5),
                fixture.taskUserService.personalTop(TaskFixture.员工).stream()
                        .map(entry -> entry.task().id()).toList());

        var savedNine = fixture.taskUserService.replacePersonalTop(TaskFixture.员工, nine);
        assertEquals(9, savedNine.size());
        assertEquals(nineIds, fixture.taskUserService.personalTop(TaskFixture.员工).stream()
                .map(entry -> entry.task().id()).toList(), "9 项名单全部保存且顺序一致");
    }

    @Test
    void relationWriteReviewBoundary() {
        Task owned = fixture.repository.seed(410L, TaskFixture.员工, TaskStatus.IN_PROGRESS,
                atInstant(1), atInstant(5), atInstant(1), null, 10, TaskFixture.队长);
        long taskId = owned.getId();
        fixture.taskUsers.seed(taskId, TaskFixture.员工, 1);
        List<RelationRow> before = relationRows(
                fixture.taskUsers.findByTaskIdOrderByIdAsc(taskId));
        long owner = owned.getResponsibleUserId();

        for (long actor : List.of(TaskFixture.员工, TaskFixture.管理员, TaskFixture.老总)) {
            ApiException failure = assertThrows(ApiException.class,
                    () -> fixture.service.replaceAssignees(actor, taskId,
                            List.of(TaskFixture.队长)));
            assertEquals(ErrorCode.FORBIDDEN, failure.getCode(),
                    "有效关联人/历史创建人/审核人/管理员都不能绕过当前负责人");
            assertEquals(owner, fixture.repository.findById(taskId).orElseThrow()
                    .getResponsibleUserId());
            assertSameRelationRows(before, relationRows(
                    fixture.taskUsers.findByTaskIdOrderByIdAsc(taskId)));
        }
        assertTrue(fixture.taskPermission.canView(TaskFixture.员工, owned),
                "历史创建人兼普通关联人仍可查看");
        assertFalse(fixture.taskPermission.canEdit(TaskFixture.员工, owned),
                "普通关联/历史创建人不获得编辑权");
        assertEquals(TaskFixture.老总, fixture.taskPermission.currentReviewer(owned).orElseThrow(),
                "当前唯一审核人仍由现组织事实解析，不按 rank 提升");

        TaskDetailResponse changed = fixture.service.replaceAssignees(TaskFixture.队长, taskId,
                List.of(TaskFixture.创始人));
        assertEquals(TaskStatus.PENDING_REVIEW, changed.status(),
                "实际变化按当前唯一审核人老总重判为待审核");
        assertEquals(List.of(TaskFixture.创始人), changed.assigneeIds());
        assertEquals(TaskFixture.队长, changed.responsibleUserId());
        List<RelationRow> afterChange = relationRows(
                fixture.taskUsers.findByTaskIdOrderByIdAsc(taskId));
        assertEquals(TaskFixture.老总,
                fixture.taskPermission.currentReviewer(
                        fixture.repository.findById(taskId).orElseThrow()).orElseThrow());

        TaskDetailResponse replay = fixture.service.replaceAssignees(TaskFixture.队长, taskId,
                List.of(TaskFixture.创始人));
        assertEquals(TaskStatus.PENDING_REVIEW, replay.status(), "原样重放不触发重判");
        assertEquals(List.of(TaskFixture.创始人), replay.assigneeIds());
        assertSameRelationRows(afterChange, relationRows(
                fixture.taskUsers.findByTaskIdOrderByIdAsc(taskId)));

        Task selfPending = fixture.repository.seed(411L, TaskFixture.员工,
                TaskStatus.PENDING_REVIEW, atInstant(1), atInstant(5), atInstant(1),
                null, 10, TaskFixture.创始人);
        assertEquals(TaskFixture.员工, selfPending.getCreatorId(),
                "历史创建人仍为员工，不是当前负责人");
        assertEquals(TaskFixture.创始人, selfPending.getResponsibleUserId(),
                "历史自动顺延后的负责人保持不变");
        fixture.taskUsers.seed(selfPending.getId(), TaskFixture.员工, 1);
        TaskDetailResponse selfReplay = fixture.service.replaceAssignees(
                TaskFixture.创始人, selfPending.getId(), List.of(TaskFixture.员工));
        assertEquals(TaskStatus.PENDING_REVIEW, selfReplay.status(),
                "负责人即当前审核人时，原样重放仍不得被重判");

        TaskDetailResponse selfChanged = fixture.service.replaceAssignees(
                TaskFixture.创始人, selfPending.getId(),
                List.of(TaskFixture.员工, TaskFixture.队长));
        assertEquals(TaskStatus.IN_PROGRESS, selfChanged.status(),
                "实际变化且负责人就是当前审核人时，按现有规则即时通过");
        assertEquals(TaskFixture.创始人, selfChanged.responsibleUserId());
    }

    @Test
    void completionPreservesAssociationsAndOrder() {
        long taskId = fixture.service.create(TaskFixture.员工,
                createRequest("完成保留关联", at(1), at(5))).task().id();
        fixture.taskUserService.replaceAssignees(TaskFixture.员工, taskId,
                List.of(TaskFixture.员工, TaskFixture.队长));
        fixture.taskUserService.replacePersonalTop(TaskFixture.员工,
                List.of(new PersonalTopTasksRequest.Entry(taskId, 1)));
        fixture.taskUserService.replacePersonalTop(TaskFixture.队长,
                List.of(new PersonalTopTasksRequest.Entry(taskId, 2)));

        List<RelationRow> relationsBefore = relationRows(
                fixture.taskUsers.findByTaskIdOrderByIdAsc(taskId));
        TaskDetailResponse detailBefore = fixture.service.detail(TaskFixture.员工, taskId);
        fixture.service.review(TaskFixture.队长, taskId,
                com.pandora.server.requests.TaskReviewRequest.ReviewDecision.ACCEPT);
        fixture.service.terminate(TaskFixture.员工, taskId);
        TaskDetailResponse toClose = fixture.service.detail(TaskFixture.员工, taskId);
        assertEquals(TaskStatus.TO_BE_CLOSED, toClose.status());
        assertNull(toClose.completedTime());
        fixture.service.review(TaskFixture.队长, taskId,
                com.pandora.server.requests.TaskReviewRequest.ReviewDecision.ACCEPT);

        TaskDetailResponse detailAfter = fixture.service.detail(TaskFixture.员工, taskId);
        List<TaskUser> relationsAfter = fixture.taskUsers.findByTaskIdOrderByIdAsc(taskId);
        assertEquals(TaskStatus.CLOSED, detailAfter.status());
        assertNotNull(detailAfter.completedTime());
        assertEquals(TaskFixture.员工, detailAfter.responsibleUserId(),
                "完成时负责人保持完成时的值");
        assertEquals(detailBefore.name(), detailAfter.name());
        assertEquals(detailBefore.detail(), detailAfter.detail());
        assertEquals(detailBefore.startTime(), detailAfter.startTime());
        assertEquals(detailBefore.endTime(), detailAfter.endTime());
        assertEquals(detailBefore.creatorId(), detailAfter.creatorId());
        assertEquals(detailBefore.departmentId(), detailAfter.departmentId());
        assertEquals(detailBefore.assigneeIds(), detailAfter.assigneeIds());
        assertSameRelationRows(relationsBefore, relationRows(relationsAfter));
        assertEquals(List.of(TaskFixture.员工, TaskFixture.队长),
                relationsAfter.stream().map(TaskUser::getUserId).toList());
        assertEquals(List.of(1, 2),
                relationsAfter.stream().map(TaskUser::getDisplayOrder).toList());
        assertTrue(relationsAfter.stream().noneMatch(TaskUser::isDisabled),
                "完成不额外停用任何普通关联");
    }

    private record RelationRow(Long id, Long taskId, Long userId, Integer displayOrder,
                               boolean disabled) {
    }

    private static List<RelationRow> relationRows(List<TaskUser> rows) {
        return rows.stream()
                .map(row -> new RelationRow(row.getId(), row.getTaskId(), row.getUserId(),
                        row.getDisplayOrder(), row.isDisabled()))
                .toList();
    }

    private static void assertSameRelationRows(List<RelationRow> expected,
                                               List<RelationRow> actual) {
        assertEquals(expected, actual, "关联行全字段不变");
    }

    private static java.time.Instant atInstant(int day) {
        return at(day).toInstant(java.time.ZoneOffset.ofHours(8));
    }
}
