package com.pandora.server.tests.TaskUserTest;
import com.pandora.server.tests.RolePermissionTest.FakeActorFacts;
import com.pandora.server.tests.TaskTest.TaskFixture;



import com.pandora.server.requests.PersonalTopTaskResponse;
import com.pandora.server.requests.PersonalTopTasksRequest;
import com.pandora.server.requests.TaskSummaryResponse;
import com.pandora.server.schema.PermissionCriterion;
import com.pandora.server.schema.PermissionOperation;
import com.pandora.server.schema.PermissionResource;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.Task;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.schema.TaskUser;
import com.pandora.server.services.shared.ApiException;
import com.pandora.server.services.shared.ErrorCode;
import com.pandora.server.services.TaskTopOrderService;
import com.pandora.server.services.TaskUserService;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.time.Clock;
import java.time.Instant;
import java.time.LocalDateTime;
import java.time.ZoneId;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.Set;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import com.pandora.server.requests.TaskReviewRequest;

/**
 * 任务—用户关系的服务层行为：关联人写入、本人关联任务读取与个人十大任务名单。
 *
 * <p>判定的是<b>服务层</b>的行为：权限、去重、原子性前提、优先级与状态如实返回。
 * 数据库层的唯一约束与 JPQL 由仓储契约测试与迁移脚本审阅守卫，本测试不假装覆盖它们。
 */
public class TaskUserServiceTest {

    private final TaskFixture fixture = new TaskFixture();
    private long nextSeedId = 1000;

    // ── 关联人写入 ───────────────────────────────────────────────

    @Test
    @DisplayName("整组替换关联人：新增、保留与移除在同一次写入内完成")
    void replacesAssigneeSetAsAWhole() {
        long taskId = createTaskAs(TaskFixture.员工, 5);

        TaskUserService.AssigneeReplacement first = fixture.taskUserService.replaceAssignees(
                TaskFixture.员工, taskId, List.of(TaskFixture.创始人, TaskFixture.老总));
        assertTrue(first.changed(), "从空集合写入两名关联人属于实际变化");
        assertEquals(List.of(TaskFixture.创始人, TaskFixture.老总), first.assigneeIds());

        TaskUserService.AssigneeReplacement second = fixture.taskUserService.replaceAssignees(
                TaskFixture.员工, taskId, List.of(TaskFixture.老总, TaskFixture.队长));
        assertTrue(second.changed(), "成员替换属于实际变化");
        assertEquals(List.of(TaskFixture.老总, TaskFixture.队长), second.assigneeIds());

        TaskUserService.AssigneeReplacement replay = fixture.taskUserService.replaceAssignees(
                TaskFixture.员工, taskId, List.of(TaskFixture.队长, TaskFixture.老总));
        assertFalse(replay.changed(), "同一集合换序重放不构成编辑");

        TaskUser removed = fixture.taskUsers.rowOf(taskId, TaskFixture.创始人);
        assertNotNull(removed, "被移除的关联保留关系行，只置失效");
        assertTrue(removed.isDisabled());
        assertNull(removed.getDisplayOrder());
    }

    @Test
    @DisplayName("重复提交同一关联人按一条处理，幂等成功")
    void deduplicatesRepeatedAssignees() {
        long taskId = createTaskAs(TaskFixture.员工, 5);

        TaskUserService.AssigneeReplacement result = fixture.taskUserService.replaceAssignees(
                TaskFixture.员工, taskId,
                List.of(TaskFixture.创始人, TaskFixture.创始人, TaskFixture.老总));

        assertTrue(result.changed());
        assertEquals(List.of(TaskFixture.创始人, TaskFixture.老总), result.assigneeIds());
        assertEquals(2, fixture.taskUsers.findByTaskIdOrderByIdAsc(taskId).size(),
                "一对标识只有一条关系");
    }

    @Test
    @DisplayName("重新关联复活同一行，不新增第二条同键记录")
    void reEnablesTheSameRelationRow() {
        long taskId = createTaskAs(TaskFixture.员工, 5);
        fixture.taskUserService.replaceAssignees(TaskFixture.员工, taskId, List.of(TaskFixture.创始人));
        fixture.taskUserService.replaceAssignees(TaskFixture.员工, taskId, List.of());
        fixture.taskUserService.replaceAssignees(TaskFixture.员工, taskId, List.of(TaskFixture.创始人));

        List<TaskUser> rows = fixture.taskUsers.findByTaskIdOrderByIdAsc(taskId);
        assertEquals(1, rows.size());
        assertFalse(rows.get(0).isDisabled());
    }

    @Test
    @DisplayName("无任务增改权限时拒绝关联写入，关系不变")
    void rejectsRelationWriteWithoutEditPermission() {
        long taskId = createTaskAs(TaskFixture.员工, 5);
        fixture.taskUserService.replaceAssignees(TaskFixture.员工, taskId, List.of(TaskFixture.创始人));

        ApiException failure = assertThrows(ApiException.class, () ->
                fixture.taskUserService.replaceAssignees(
                        TaskFixture.队长, taskId, List.of(TaskFixture.员工)));

        assertEquals(ErrorCode.FORBIDDEN, failure.getCode());
        List<Long> unchanged = fixture.taskUserService.listAssigneeIds(
                TaskFixture.员工, taskId);
        assertEquals(List.of(TaskFixture.创始人), unchanged);
    }

    @Test
    @DisplayName("关联人不存在时返回 NOT_FOUND，且不写入任何关系")
    void rejectsUnknownAssignee() {
        long taskId = createTaskAs(TaskFixture.员工, 5);

        ApiException failure = assertThrows(ApiException.class, () ->
                fixture.taskUserService.replaceAssignees(TaskFixture.员工, taskId, List.of(99L)));

        assertEquals(ErrorCode.NOT_FOUND, failure.getCode());
        assertTrue(fixture.taskUsers.findByTaskIdOrderByIdAsc(taskId).isEmpty());
    }

    @Test
    @DisplayName("任务不存在时返回 NOT_FOUND")
    void rejectsUnknownTask() {
        ApiException failure = assertThrows(ApiException.class, () ->
                fixture.taskUserService.replaceAssignees(TaskFixture.员工, 999L, List.of()));

        assertEquals(ErrorCode.NOT_FOUND, failure.getCode());
    }

    @Test
    @DisplayName("按任务与按用户查询得到同一批有效关系，方向不改变归属事实")
    void queriesFromBothEndsAgree() {
        long first = createTaskAs(TaskFixture.员工, 1);
        long second = createTaskAs(TaskFixture.员工, 2);
        fixture.taskUserService.replaceAssignees(
                TaskFixture.员工, first, List.of(TaskFixture.员工, TaskFixture.队长));
        fixture.taskUserService.replaceAssignees(
                TaskFixture.员工, second, List.of(TaskFixture.员工));

        assertEquals(List.of(TaskFixture.员工, TaskFixture.队长),
                fixture.taskUserService.listAssigneeIds(first));
        assertTrue(fixture.taskUserService.relatedTaskIdsOfUser(TaskFixture.员工)
                .containsAll(List.of(first, second)), "用户端读到完整有效关系");
        assertEquals(List.of(first),
                fixture.taskUserService.relatedTaskIdsOfUser(TaskFixture.队长));
    }

    @Test
    @DisplayName("关联人标识为空时校验失败，不静默丢弃")
    void nullAssigneeIsRejected() {
        long taskId = createTaskAs(TaskFixture.员工, 1);

        ApiException failure = assertThrows(ApiException.class, () ->
                fixture.taskUserService.replaceAssignees(
                        TaskFixture.员工, taskId, java.util.Arrays.asList(TaskFixture.员工, null)));

        assertEquals(ErrorCode.VALIDATION_FAILED, failure.getCode());
        assertTrue(fixture.taskUsers.findByTaskIdOrderByIdAsc(taskId).isEmpty());
    }

    @Test
    @DisplayName("读取关联人核验任务查看权限：有效关联人可读，无关且创建者更高者被拒")
    void listingAssigneesRequiresViewPermission() {
        long taskId = createTaskAs(TaskFixture.管理员, 5);
        fixture.taskUserService.replaceAssignees(
                TaskFixture.管理员, taskId, List.of(TaskFixture.管理员));

        assertEquals(List.of(TaskFixture.管理员),
                fixture.taskUserService.listAssigneeIds(TaskFixture.管理员, taskId),
                "创建者与管理端完全放行");

        ApiException failure = assertThrows(ApiException.class, () ->
                fixture.taskUserService.listAssigneeIds(TaskFixture.员工, taskId));

        assertEquals(ErrorCode.FORBIDDEN, failure.getCode(),
                "员工既非创建者、也非关联人，创建者职位还高于自己");
    }

    @Test
    @DisplayName("经任务关联可查看创建者更高的任务：详情、列表与本人关联任务同源")
    void associationGrantsViewOnTaskCreatedByHigherRole() {
        long taskId = createTaskAs(TaskFixture.管理员, 5);
        fixture.taskUserService.replaceAssignees(
                TaskFixture.管理员, taskId, List.of(TaskFixture.员工));

        assertEquals(taskId, fixture.service.detail(TaskFixture.员工, taskId).id(),
                "员工经关联获得查看权限");
        assertTrue(fixture.service.list(TaskFixture.员工, null, 0, 10).items().stream()
                        .anyMatch(item -> item.id() == taskId),
                "集合读取与详情同源");
        assertEquals(List.of(taskId), fixture.taskUserService.homeTopTen(TaskFixture.员工)
                .stream().map(TaskSummaryResponse::id).toList());
        assertEquals(1, fixture.taskUserService
                .candidateTasks(TaskFixture.员工, 0, 20).total());
        assertEquals(List.of(TaskFixture.员工),
                fixture.taskUserService.listAssigneeIds(TaskFixture.员工, taskId),
                "关联人读取也使用同一查看判定");
    }

    @Test
    @DisplayName("关联失效后立即失去查看：详情、列表与本人关联任务都不再放行")
    void disabledRelationNoLongerGrantsView() {
        long taskId = createTaskAs(TaskFixture.管理员, 5);
        fixture.taskUserService.replaceAssignees(
                TaskFixture.管理员, taskId, List.of(TaskFixture.员工));
        fixture.service.detail(TaskFixture.员工, taskId);

        fixture.taskUserService.replaceAssignees(TaskFixture.管理员, taskId, List.of());

        ApiException failure = assertThrows(ApiException.class, () ->
                fixture.service.detail(TaskFixture.员工, taskId));
        assertEquals(ErrorCode.FORBIDDEN, failure.getCode());
        assertTrue(fixture.service.list(TaskFixture.员工, null, 0, 10).items().isEmpty());
        assertTrue(fixture.taskUserService.homeTopTen(TaskFixture.员工).isEmpty());
        assertThrows(ApiException.class, () ->
                fixture.taskUserService.listAssigneeIds(TaskFixture.员工, taskId));
    }

    @Test
    @DisplayName("移除关联人时在同一事务清空其展示顺序")
    void removingAssigneeClearsItsDisplayOrder() {
        long taskId = createTaskAs(TaskFixture.员工, 5);
        fixture.taskUserService.replaceAssignees(TaskFixture.员工, taskId, List.of(TaskFixture.队长));
        fixture.taskUserService.replacePersonalTop(TaskFixture.队长,
                List.of(new PersonalTopTasksRequest.Entry(taskId, 3)));

        fixture.taskUserService.replaceAssignees(TaskFixture.员工, taskId, List.of());

        TaskUser relation = fixture.taskUsers.rowOf(taskId, TaskFixture.队长);
        assertTrue(relation.isDisabled());
        assertNull(relation.getDisplayOrder(), "关联失效必须同时清空展示顺序");
    }

    @Test
    @DisplayName("关系写入本身不改变任务状态：重新判定是任务侧的动作")
    void relationWriteDoesNotChangeTaskStatus() {
        long taskId = createTaskAs(TaskFixture.创始人, 5);   // 创始人无需审核 → 进行中

        fixture.taskUserService.replaceAssignees(
                TaskFixture.创始人, taskId, List.of(TaskFixture.老总));

        assertEquals(TaskStatus.IN_PROGRESS,
                fixture.service.detail(TaskFixture.创始人, taskId).status(),
                "关系写入保持状态中立，重新判定由任务侧的入口执行");
    }

    @Test
    @DisplayName("待关闭任务不可替换关联人：409 且既有关系不变")
    void toBeClosedTaskCannotReplaceAssignees() {
        Task task = seedTask(fixture, TaskFixture.员工, TaskStatus.TO_BE_CLOSED, TaskFixture.at(5));
        assign(fixture, task, TaskFixture.队长);

        ApiException failure = assertThrows(ApiException.class, () ->
                fixture.taskUserService.replaceAssignees(
                        TaskFixture.员工, task.getId(), List.of(TaskFixture.员工)));

        assertEquals(ErrorCode.STATE_CONFLICT, failure.getCode());
        assertEquals(List.of(TaskFixture.队长),
                fixture.taskUserService.listAssigneeIds(TaskFixture.员工, task.getId()),
                "拒绝写入后既有关系不变");
    }

    // ── 主页前十条 ───────────────────────────────────────────────

    @Test
    @DisplayName("本人关联不足十条时返回实际条数，不补足、不重复")
    void homeReturnsFewerThanTenWhenFewerAreAssigned() {
        long taskId = createTaskAs(TaskFixture.员工, 4);
        fixture.taskUserService.replaceAssignees(TaskFixture.员工, taskId,
                List.of(TaskFixture.员工, TaskFixture.员工));

        List<TaskSummaryResponse> home = fixture.taskUserService.homeTopTen(TaskFixture.员工);

        assertEquals(1, home.size());
        assertEquals(taskId, home.get(0).id());
    }

    @Test
    @DisplayName("主页最多返回十条，并按任务查询口径排序")
    void homeReturnsAtMostTenInTaskOrder() {
        List<Long> ids = new ArrayList<>();
        for (int day = 1; day <= 12; day++) {
            long taskId = createTaskAs(TaskFixture.员工, day);
            fixture.taskUserService.replaceAssignees(
                    TaskFixture.员工, taskId, List.of(TaskFixture.员工));
            ids.add(taskId);
        }

        List<TaskSummaryResponse> home = fixture.taskUserService.homeTopTen(TaskFixture.员工);

        assertEquals(10, home.size());
        // 结束时间近者先：day 1..10 依次在前，末两条被十条上限截掉。
        assertEquals(ids.subList(0, 10), home.stream().map(TaskSummaryResponse::id).toList());
    }

    @Test
    @DisplayName("待审核与已驳回状态如实返回，不被伪装成进行中或已关闭")
    void homeKeepsPendingAndRejectedStatusesTruthful() {
        long pending = createTaskAs(TaskFixture.员工, 5);
        long rejected = createTaskAs(TaskFixture.员工, 6);
        fixture.service.review(TaskFixture.队长, rejected,
                com.pandora.server.requests.TaskReviewRequest.ReviewDecision.REJECT);
        fixture.taskUserService.replaceAssignees(TaskFixture.员工, pending, List.of(TaskFixture.员工));
        fixture.taskUserService.replaceAssignees(TaskFixture.员工, rejected, List.of(TaskFixture.员工));

        List<TaskSummaryResponse> home = fixture.taskUserService.homeTopTen(TaskFixture.员工);

        assertEquals(TaskStatus.PENDING_REVIEW, statusOf(home, pending));
        assertEquals(TaskStatus.REJECTED, statusOf(home, rejected));
    }

    @Test
    @DisplayName("本人创建但未关联本人的任务不进入本人关联任务")
    void tasksCreatedButNotAssignedAreExcluded() {
        long taskId = createTaskAs(TaskFixture.员工, 5);

        assertTrue(fixture.taskUserService.homeTopTen(TaskFixture.员工).isEmpty());
        assertTrue(fixture.taskUserService.personalTop(TaskFixture.员工).isEmpty());
        assertEquals(0, fixture.taskUserService.candidateTasks(TaskFixture.员工, 0, 20).total());
        ApiException failure = assertThrows(ApiException.class, () ->
                fixture.taskUserService.replacePersonalTop(TaskFixture.员工,
                        List.of(new PersonalTopTasksRequest.Entry(taskId, 1))));
        assertEquals(ErrorCode.NOT_FOUND, failure.getCode());
    }

    @Test
    @DisplayName("跨部门失效关联仍保留行与顺序，但不进入个人门户，也不能被显式选入名单")
    void unviewableAssignedTasksRemainStoredButAreExcludedFromPortals() {
        long taskId = createTaskAs(TaskFixture.管理员, 20);
        fixture.taskUserService.replaceAssignees(TaskFixture.管理员, taskId,
                List.of(TaskFixture.员工));
        fixture.taskUserService.replacePersonalTop(TaskFixture.员工,
                List.of(new PersonalTopTasksRequest.Entry(taskId, 1)));

        fixture.orgFacts
                .person(TaskFixture.员工, Role.EMPLOYEE, true, 11, 21)
                .department(11, TaskFixture.员工, true);

        assertTrue(fixture.taskUserService.homeTopTen(TaskFixture.员工).isEmpty());
        assertTrue(fixture.taskUserService.upcomingHome(TaskFixture.员工).isEmpty());
        assertTrue(fixture.taskUserService.personalTop(TaskFixture.员工).isEmpty());
        assertTrue(fixture.taskUserService.candidateTasks(TaskFixture.员工, 0, 20).items().isEmpty());
        ApiException denied = assertThrows(ApiException.class, () ->
                fixture.taskUserService.replacePersonalTop(TaskFixture.员工,
                        List.of(new PersonalTopTasksRequest.Entry(taskId, 1))));
        assertEquals(ErrorCode.FORBIDDEN, denied.getCode());

        var retained = fixture.taskUsers.findByTaskIdAndUserId(taskId, TaskFixture.员工)
                .orElseThrow();
        assertFalse(retained.isDisabled(), "跨部门不读时删除关联行");
        assertEquals(1, retained.getDisplayOrder(), "既有展示顺序保留");

        fixture.orgFacts.person(TaskFixture.员工, Role.EMPLOYEE, true, 10, 20);
        assertEquals(List.of(taskId), ids(fixture.taskUserService.homeTopTen(TaskFixture.员工)));
        assertEquals(List.of(taskId), fixture.taskUserService.personalTop(TaskFixture.员工)
                .stream().map(row -> row.task().id()).toList());
        assertFalse(fixture.taskUsers.findByTaskIdAndUserId(taskId, TaskFixture.员工)
                .orElseThrow().isDisabled(), "资格恢复后既有关系重新生效");
    }

    @Test
    @DisplayName("排序复用任务口径：进行中先于待审核，即使结束时间更晚")
    void homeOrdersInProgressBeforeOtherStatuses() {
        long founderTask = createTaskAs(TaskFixture.创始人, 20);   // 无需审核 → 进行中
        long employeeTask = createTaskAs(TaskFixture.员工, 2);      // 需要审核 → 待审核
        fixture.taskUserService.replaceAssignees(
                TaskFixture.创始人, founderTask, List.of(TaskFixture.创始人));
        fixture.taskUserService.replaceAssignees(
                TaskFixture.员工, employeeTask, List.of(TaskFixture.创始人));

        List<TaskSummaryResponse> home = fixture.taskUserService.homeTopTen(TaskFixture.创始人);

        assertEquals(2, home.size());
        assertEquals(TaskStatus.IN_PROGRESS, home.get(0).status());
        assertEquals(TaskStatus.PENDING_REVIEW, home.get(1).status());
    }

    // ── 首页公司十大任务（按截止时间） ───────────────────────────

    @Test
    @DisplayName("公司十大任务以东八区业务日零点为界：今天早时刻保留，昨天排除")
    void upcomingHomeUsesBusinessDayStartNotCurrentInstant() {
        Task yesterday = seedTask(fixture, TaskFixture.员工, TaskStatus.IN_PROGRESS,
                LocalDateTime.of(2026, 10, 15, 23, 59, 59));
        Task midnight = seedTask(fixture, TaskFixture.员工, TaskStatus.IN_PROGRESS,
                LocalDateTime.of(2026, 10, 16, 0, 0));
        Task todayEarly = seedTask(fixture, TaskFixture.员工, TaskStatus.IN_PROGRESS,
                LocalDateTime.of(2026, 10, 16, 8, 0));
        Task tomorrow = seedTask(fixture, TaskFixture.员工, TaskStatus.IN_PROGRESS,
                LocalDateTime.of(2026, 10, 17, 9, 0));
        for (Task task : List.of(yesterday, midnight, todayEarly, tomorrow)) {
            assign(fixture, task, TaskFixture.员工);
        }

        // 固定时钟为 2026-10-16 10:00 +08:00：今天 08:00 已过，仍属于今天。
        List<Long> ids = ids(fixture.taskUserService.upcomingHome(TaskFixture.员工));

        assertEquals(List.of(midnight.getId(), todayEarly.getId(), tomorrow.getId()), ids);
    }

    @Test
    @DisplayName("东八区午夜整点属于新业务日，前一秒仍属昨天")
    void upcomingHomeHonorsEastEightMidnightBoundary() {
        Clock atMidnight = Clock.fixed(
                Instant.parse("2026-10-15T16:00:00Z"), ZoneId.of("Asia/Shanghai"));
        TaskFixture aroundMidnight = new TaskFixture(
                new FakeActorFacts().employee(TaskFixture.员工), atMidnight);
        Task previousSecond = seedTask(aroundMidnight, TaskFixture.员工, TaskStatus.IN_PROGRESS,
                LocalDateTime.of(2026, 10, 15, 23, 59, 59));
        Task exactMidnight = seedTask(aroundMidnight, TaskFixture.员工, TaskStatus.IN_PROGRESS,
                LocalDateTime.of(2026, 10, 16, 0, 0));
        assign(aroundMidnight, previousSecond, TaskFixture.员工);
        assign(aroundMidnight, exactMidnight, TaskFixture.员工);

        assertEquals(List.of(exactMidnight.getId()),
                ids(aroundMidnight.taskUserService.upcomingHome(TaskFixture.员工)));
    }

    @Test
    @DisplayName("只取进行中任务，按截止时间升序、id 兜底；左下主页排序不被改变")
    void upcomingHomeOnlyKeepsInProgressAndOrdersByDeadline() {
        Task lateInProgress = seedTask(fixture, TaskFixture.员工, TaskStatus.IN_PROGRESS,
                LocalDateTime.of(2026, 10, 20, 9, 0));
        Task earlyInProgress = seedTask(fixture, TaskFixture.员工, TaskStatus.IN_PROGRESS,
                LocalDateTime.of(2026, 10, 18, 9, 0));
        Task earlyPending = seedTask(fixture, TaskFixture.员工, TaskStatus.PENDING_REVIEW,
                LocalDateTime.of(2026, 10, 17, 9, 0));
        Task earlyClosed = seedTask(fixture, TaskFixture.员工, TaskStatus.CLOSED,
                LocalDateTime.of(2026, 10, 17, 9, 0));
        Task earlyRejected = seedTask(fixture, TaskFixture.员工, TaskStatus.REJECTED,
                LocalDateTime.of(2026, 10, 17, 8, 0));
        for (Task task : List.of(
                lateInProgress, earlyInProgress, earlyPending, earlyClosed, earlyRejected)) {
            assign(fixture, task, TaskFixture.员工);
        }

        List<Long> home = ids(fixture.taskUserService.homeTopTen(TaskFixture.员工));
        assertEquals(5, home.size(), "左下仍返回全部状态，不因右上进行中口径而收窄");
        assertEquals(List.of(earlyInProgress.getId(), lateInProgress.getId()),
                home.subList(0, 2),
                "左下仍按进行中优先，再按截止时间、创建时间、id");
        assertEquals(List.of(earlyInProgress.getId(), lateInProgress.getId()),
                ids(fixture.taskUserService.upcomingHome(TaskFixture.员工)),
                "右上只取进行中，按截止时间升序；待审核/已驳回/已关闭都不进入");
    }

    @Test
    @DisplayName("非进行中任务排在前面也不会挤掉进行中任务：先过滤再截断")
    void upcomingHomeFiltersStatusBeforeLimit() {
        // 12 条更早到期的关闭任务：若先取十条再筛状态，进行中任务会被全部挤掉。
        for (int day = 17; day <= 28; day++) {
            Task closed = seedTask(fixture, TaskFixture.员工, TaskStatus.CLOSED,
                    LocalDateTime.of(2026, 10, day, 9, 0));
            assign(fixture, closed, TaskFixture.员工);
        }
        Task first = seedTask(fixture, TaskFixture.员工, TaskStatus.IN_PROGRESS,
                LocalDateTime.of(2026, 10, 20, 9, 0));
        Task second = seedTask(fixture, TaskFixture.员工, TaskStatus.IN_PROGRESS,
                LocalDateTime.of(2026, 10, 21, 9, 0));
        assign(fixture, first, TaskFixture.员工);
        assign(fixture, second, TaskFixture.员工);

        assertEquals(List.of(first.getId(), second.getId()),
                ids(fixture.taskUserService.upcomingHome(TaskFixture.员工)),
                "状态过滤在 SQL 内先于 limit，不先取十条再筛掉非进行中任务");
    }

    @Test
    @DisplayName("超过十条时先过滤排序再截断，返回截止时间最早的十条")
    void upcomingHomeFiltersAndSortsBeforeLimit() {
        List<Long> all = new ArrayList<>();
        for (int day = 17; day <= 28; day++) {
            Task task = seedTask(fixture, TaskFixture.员工, TaskStatus.IN_PROGRESS,
                    LocalDateTime.of(2026, 10, day, 9, 0));
            assign(fixture, task, TaskFixture.员工);
            all.add(task.getId());
        }

        assertEquals(all.subList(0, 10),
                ids(fixture.taskUserService.upcomingHome(TaskFixture.员工)));
    }

    @Test
    @DisplayName("无关联、无查看权限、已删除、失效关联与昨日任务都不进入公司十大任务")
    void upcomingHomeOnlyKeepsActiveAssignedAndViewableTasks() {
        Task valid = seedTask(fixture, TaskFixture.员工, TaskStatus.IN_PROGRESS,
                LocalDateTime.of(2026, 10, 17, 9, 0));
        Task noRelation = seedTask(fixture, TaskFixture.员工, TaskStatus.IN_PROGRESS,
                LocalDateTime.of(2026, 10, 16, 9, 0));
        Task noPermission = seedTask(fixture, TaskFixture.管理员, TaskStatus.IN_PROGRESS,
                LocalDateTime.of(2026, 10, 16, 1, 0));
        Task invalidRelation = seedTask(fixture, TaskFixture.员工, TaskStatus.IN_PROGRESS,
                LocalDateTime.of(2026, 10, 16, 3, 0));
        Task yesterday = seedTask(fixture, TaskFixture.员工, TaskStatus.IN_PROGRESS,
                LocalDateTime.of(2026, 10, 15, 23, 59));

        assign(fixture, valid, TaskFixture.员工);
        assign(fixture, yesterday, TaskFixture.员工);
        fixture.taskUsers.seedDisabled(invalidRelation.getId(), TaskFixture.员工);

        assertEquals(List.of(valid.getId()),
                ids(fixture.taskUserService.upcomingHome(TaskFixture.员工)));
        assertFalse(ids(fixture.taskUserService.upcomingHome(TaskFixture.员工))
                .contains(noRelation.getId()));
    }

    @Test
    @DisplayName("公司十大任务只含本人有效关联，完全放行的管理员也不会看到未关联任务")
    void upcomingHomeNeverIncludesUnassociatedTasks() {
        seedTask(fixture, TaskFixture.管理员, TaskStatus.IN_PROGRESS,
                LocalDateTime.of(2026, 10, 17, 9, 0));

        assertTrue(fixture.taskUserService.upcomingHome(TaskFixture.管理员).isEmpty());
    }

    @Test
    @DisplayName("不足十条返回实际进行中条数，不补足、不重复，也不拿其它状态补位")
    void upcomingHomeReturnsActualCountBelowLimit() {
        Task first = seedTask(fixture, TaskFixture.员工, TaskStatus.IN_PROGRESS,
                LocalDateTime.of(2026, 10, 17, 9, 0));
        Task closed = seedTask(fixture, TaskFixture.员工, TaskStatus.CLOSED,
                LocalDateTime.of(2026, 10, 18, 9, 0));
        Task pending = seedTask(fixture, TaskFixture.员工, TaskStatus.PENDING_REVIEW,
                LocalDateTime.of(2026, 10, 19, 9, 0));
        assign(fixture, first, TaskFixture.员工);
        assign(fixture, closed, TaskFixture.员工);
        assign(fixture, pending, TaskFixture.员工);

        assertEquals(List.of(first.getId()),
                ids(fixture.taskUserService.upcomingHome(TaskFixture.员工)),
                "只返回唯一进行中任务，不用其它状态补位");
    }

    // ── 候选 ─────────────────────────────────────────────────────

    @Test
    @DisplayName("候选分页返回全量，不受十条上限截断，跨页不重不漏")
    void candidatesPageThroughEverything() {
        Set<Long> expected = new HashSet<>();
        for (int day = 1; day <= 15; day++) {
            long taskId = createTaskAs(TaskFixture.员工, day);
            fixture.taskUserService.replaceAssignees(
                    TaskFixture.员工, taskId, List.of(TaskFixture.员工));
            expected.add(taskId);
        }

        var firstPage = fixture.taskUserService.candidateTasks(TaskFixture.员工, 0, 10);
        var secondPage = fixture.taskUserService.candidateTasks(TaskFixture.员工, 1, 10);

        assertEquals(10, firstPage.items().size());
        assertFalse(firstPage.last());
        assertEquals(15, firstPage.total());
        assertEquals(5, secondPage.items().size());
        assertTrue(secondPage.last());

        Set<Long> union = new HashSet<>();
        firstPage.items().forEach(item -> union.add(item.id()));
        secondPage.items().forEach(item -> union.add(item.id()));
        assertEquals(expected, union);
    }

    @Test
    @DisplayName("候选分页参数越界返回校验失败")
    void candidatesRejectInvalidPaging() {
        ApiException zeroSize = assertThrows(ApiException.class, () ->
                fixture.taskUserService.candidateTasks(TaskFixture.员工, 0, 0));
        assertEquals(ErrorCode.VALIDATION_FAILED, zeroSize.getCode());

        ApiException tooLarge = assertThrows(ApiException.class, () ->
                fixture.taskUserService.candidateTasks(TaskFixture.员工, 0, 101));
        assertEquals(ErrorCode.VALIDATION_FAILED, tooLarge.getCode());

        ApiException negative = assertThrows(ApiException.class, () ->
                fixture.taskUserService.candidateTasks(TaskFixture.员工, -1, 10));
        assertEquals(ErrorCode.VALIDATION_FAILED, negative.getCode());
    }

    @Test
    @DisplayName("候选分页偏移溢出在仓储查询前拒绝")
    void candidateTasksRejectsOverflowingOffsetBeforeQuery() {
        int callsBefore = fixture.repository.assignedRowsFilteredCalls;
        ApiException failure = assertThrows(ApiException.class, () ->
                fixture.taskUserService.candidateTasks(TaskFixture.员工, Integer.MAX_VALUE, 20));
        assertEquals(ErrorCode.VALIDATION_FAILED, failure.getCode());
        assertTrue(failure.getFields().containsKey("page"));
        assertEquals(callsBefore, fixture.repository.assignedRowsFilteredCalls,
                "偏移溢出不得调用候选分页仓储");
    }

    // ── 个人十大任务 ─────────────────────────────────────────────

    @Test
    @DisplayName("选择与重排只改本人展示顺序，读回保持一致")
    void selectsAndReordersPersonalTop() {
        long first = createTaskAs(TaskFixture.员工, 1);
        long second = createTaskAs(TaskFixture.员工, 2);
        long third = createTaskAs(TaskFixture.员工, 3);
        for (long taskId : List.of(first, second, third)) {
            fixture.taskUserService.replaceAssignees(
                    TaskFixture.员工, taskId, List.of(TaskFixture.员工));
        }

        List<PersonalTopTaskResponse> selected = fixture.taskUserService.replacePersonalTop(
                TaskFixture.员工, List.of(
                        new PersonalTopTasksRequest.Entry(third, 1),
                        new PersonalTopTasksRequest.Entry(first, 2)));
        assertEquals(List.of(third, first), taskIds(selected));

        List<PersonalTopTaskResponse> reordered = fixture.taskUserService.replacePersonalTop(
                TaskFixture.员工, List.of(
                        new PersonalTopTasksRequest.Entry(first, 1),
                        new PersonalTopTasksRequest.Entry(third, 2)));
        assertEquals(List.of(first, third), taskIds(reordered));
        assertEquals(List.of(first, third), taskIds(fixture.taskUserService.personalTop(TaskFixture.员工)));
    }

    @Test
    @DisplayName("取消展示只清空展示顺序，关联事实保留")
    void cancelingDisplayKeepsTheRelation() {
        long taskId = createTaskAs(TaskFixture.员工, 1);
        fixture.taskUserService.replaceAssignees(TaskFixture.员工, taskId, List.of(TaskFixture.员工));
        fixture.taskUserService.replacePersonalTop(TaskFixture.员工,
                List.of(new PersonalTopTasksRequest.Entry(taskId, 1)));

        List<PersonalTopTaskResponse> cleared = fixture.taskUserService.replacePersonalTop(
                TaskFixture.员工, List.of());

        assertTrue(cleared.isEmpty());
        TaskUser relation = fixture.taskUsers.rowOf(taskId, TaskFixture.员工);
        assertNotNull(relation);
        assertFalse(relation.isDisabled(), "取消展示不等于取消关联");
        assertNull(relation.getDisplayOrder());
    }

    @Test
    @DisplayName("完整名单替换清除未提交条目的顺序并保留全部关联")
    void replacementClearsOmittedPreferencesButKeepsAssociations() {
        long first = createTaskAs(TaskFixture.员工, 1);
        long second = createTaskAs(TaskFixture.员工, 2);
        for (long taskId : List.of(first, second)) {
            fixture.taskUserService.replaceAssignees(TaskFixture.员工, taskId, List.of(TaskFixture.员工));
        }
        fixture.taskUserService.replacePersonalTop(TaskFixture.员工, List.of(
                new PersonalTopTasksRequest.Entry(first, 1),
                new PersonalTopTasksRequest.Entry(second, 2)));

        var saved = fixture.taskUserService.replacePersonalTop(TaskFixture.员工,
                List.of(new PersonalTopTasksRequest.Entry(second, 1)));

        assertEquals(List.of(second), taskIds(saved));
        assertNull(fixture.taskUsers.rowOf(first, TaskFixture.员工).getDisplayOrder());
        assertFalse(fixture.taskUsers.rowOf(first, TaskFixture.员工).isDisabled());
        assertEquals(Integer.valueOf(1), fixture.taskUsers.rowOf(second, TaskFixture.员工).getDisplayOrder());
    }

    @Test
    @DisplayName("不同任务在同次提交中重复顺序为校验失败且原名单不变")
    void duplicateOrderWithinRequestIsValidationFailure() {
        long first = createTaskAs(TaskFixture.员工, 1);
        long second = createTaskAs(TaskFixture.员工, 2);
        for (long taskId : List.of(first, second)) {
            fixture.taskUserService.replaceAssignees(TaskFixture.员工, taskId, List.of(TaskFixture.员工));
        }
        fixture.taskUserService.replacePersonalTop(TaskFixture.员工,
                List.of(new PersonalTopTasksRequest.Entry(first, 1)));

        assertValidation(() -> fixture.taskUserService.replacePersonalTop(TaskFixture.员工, List.of(
                new PersonalTopTasksRequest.Entry(first, 1),
                new PersonalTopTasksRequest.Entry(second, 1))));

        assertEquals(List.of(first), taskIds(fixture.taskUserService.personalTop(TaskFixture.员工)));
        assertNull(fixture.taskUsers.rowOf(second, TaskFixture.员工).getDisplayOrder());
    }

    @Test
    @DisplayName("超过十条整次失败，原名单保持不变")
    void rejectsMoreThanTenEntries() {
        List<Long> taskIds = new ArrayList<>();
        for (int day = 1; day <= 11; day++) {
            long taskId = createTaskAs(TaskFixture.员工, day);
            fixture.taskUserService.replaceAssignees(
                    TaskFixture.员工, taskId, List.of(TaskFixture.员工));
            taskIds.add(taskId);
        }
        fixture.taskUserService.replacePersonalTop(TaskFixture.员工,
                List.of(new PersonalTopTasksRequest.Entry(taskIds.get(0), 1)));

        List<PersonalTopTasksRequest.Entry> eleven = new ArrayList<>();
        for (int index = 0; index < 11; index++) {
            eleven.add(new PersonalTopTasksRequest.Entry(taskIds.get(index), index + 1));
        }

        ApiException failure = assertThrows(ApiException.class, () ->
                fixture.taskUserService.replacePersonalTop(TaskFixture.员工, eleven));

        assertEquals(ErrorCode.VALIDATION_FAILED, failure.getCode());
        assertEquals(List.of(taskIds.get(0)),
                taskIds(fixture.taskUserService.personalTop(TaskFixture.员工)),
                "原名单不变");
    }

    @Test
    @DisplayName("重复任务、重复顺序与越界顺序都是校验失败")
    void rejectsMalformedEntries() {
        long taskId = createTaskAs(TaskFixture.员工, 1);
        fixture.taskUserService.replaceAssignees(TaskFixture.员工, taskId, List.of(TaskFixture.员工));

        assertValidation(() -> fixture.taskUserService.replacePersonalTop(
                TaskFixture.员工, List.of(
                        new PersonalTopTasksRequest.Entry(taskId, 1),
                        new PersonalTopTasksRequest.Entry(taskId, 2))));
        assertValidation(() -> fixture.taskUserService.replacePersonalTop(
                TaskFixture.员工, List.of(
                        new PersonalTopTasksRequest.Entry(taskId, 0))));
        assertValidation(() -> fixture.taskUserService.replacePersonalTop(
                TaskFixture.员工, List.of(
                        new PersonalTopTasksRequest.Entry(taskId, 11))));
    }

    @Test
    @DisplayName("未与本人关联的任务不能被选入名单")
    void rejectsTaskWithoutRelation() {
        long taskId = createTaskAs(TaskFixture.员工, 1);

        ApiException failure = assertThrows(ApiException.class, () ->
                fixture.taskUserService.replacePersonalTop(
                        TaskFixture.员工,
                        List.of(new PersonalTopTasksRequest.Entry(taskId, 1))));

        assertEquals(ErrorCode.NOT_FOUND, failure.getCode());
    }

    @Test
    @DisplayName("普通员工无任务编辑权也能选择，只看本人关联与查看权限")
    void writingPersonalTopDoesNotRequireTaskEditPermission() {
        // 任务由员工创建、关联给队长：队长可查看下属任务，但不能编辑（增改准则为创建者）。
        long taskId = createTaskAs(TaskFixture.员工, 1);
        fixture.taskUserService.replaceAssignees(
                TaskFixture.员工, taskId, List.of(TaskFixture.队长));

        var permission = fixture.taskPermission;
        var task = fixture.repository.findById(taskId).orElseThrow();
        assertFalse(permission.canEdit(TaskFixture.队长, task));
        assertTrue(permission.canView(TaskFixture.队长, task));

        List<PersonalTopTaskResponse> saved = fixture.taskUserService.replacePersonalTop(
                TaskFixture.队长, List.of(new PersonalTopTasksRequest.Entry(taskId, 1)));

        assertEquals(List.of(taskId), taskIds(saved));
    }

    @Test
    void employeeCanSelectAssociatedViewableTaskWithoutEditPermission() {
        long taskId = createTaskAs(TaskFixture.管理员, 1);
        fixture.taskUserService.replaceAssignees(TaskFixture.管理员, taskId, List.of(TaskFixture.员工));

        var task = fixture.repository.findById(taskId).orElseThrow();
        assertFalse(fixture.taskPermission.canEdit(TaskFixture.员工, task));
        assertTrue(fixture.taskPermission.canView(TaskFixture.员工, task));
        assertEquals(List.of(taskId), fixture.taskUserService.candidateTasks(TaskFixture.员工, 0, 20)
                .items().stream().map(TaskSummaryResponse::id).toList());
        var saved = fixture.taskUserService.replacePersonalTop(TaskFixture.员工,
                List.of(new PersonalTopTasksRequest.Entry(taskId, 1)));
        assertEquals(List.of(taskId), taskIds(saved));
    }

    @Test
    @DisplayName("并发写入顺序槽冲突映射为 STATE_CONFLICT，不冒成 500")
    void concurrentDisplayOrderConflictMapsToStateConflict() {
        long taskId = createTaskAs(TaskFixture.员工, 1);
        fixture.taskUserService.replaceAssignees(TaskFixture.员工, taskId, List.of(TaskFixture.员工));
        fixture.taskUsers.conflictOnNextDisplayOrderWrite = true;

        ApiException failure = assertThrows(ApiException.class, () ->
                fixture.taskUserService.replacePersonalTop(TaskFixture.员工,
                        List.of(new PersonalTopTasksRequest.Entry(taskId, 1))));

        assertEquals(ErrorCode.STATE_CONFLICT, failure.getCode());
    }

    @Test
    @DisplayName("关联行失效后名单不再展示该任务")
    void disabledRelationDisappearsFromPersonalTop() {
        long taskId = createTaskAs(TaskFixture.员工, 1);
        fixture.taskUserService.replaceAssignees(TaskFixture.员工, taskId, List.of(TaskFixture.员工));
        fixture.taskUserService.replacePersonalTop(TaskFixture.员工,
                List.of(new PersonalTopTasksRequest.Entry(taskId, 1)));

        // 由另一条路径置失效（模拟关联被移除），顺序应在同一个对象操作里被清空。
        fixture.taskUsers.rowOf(taskId, TaskFixture.员工).disable();

        assertTrue(fixture.taskUserService.personalTop(TaskFixture.员工).isEmpty());
    }

    @Test
    @DisplayName("候选每页代表值：size=1/2/50/99/100 均在合法区间内正确分页")
    void candidatesAcceptSizeEndpoints() {
        Set<Long> expected = new HashSet<>();
        for (int day = 1; day <= 104; day++) {
            long taskId = fixture.service.create(TaskFixture.员工, TaskFixture.createRequest(
                    "候选任务" + day, TaskFixture.at(1), TaskFixture.at(((day - 1) % 28) + 1)))
                    .task().id();
            fixture.taskUserService.replaceAssignees(
                    TaskFixture.员工, taskId, List.of(TaskFixture.员工));
            expected.add(taskId);
        }

        var single = fixture.taskUserService.candidateTasks(TaskFixture.员工, 0, 1);
        assertEquals(1, single.items().size());
        assertEquals(104, single.total());
        assertFalse(single.last());

        var twoPer = fixture.taskUserService.candidateTasks(TaskFixture.员工, 0, 2);
        assertEquals(2, twoPer.items().size());
        assertEquals(104, twoPer.total());
        assertFalse(twoPer.last());

        var fifty = fixture.taskUserService.candidateTasks(TaskFixture.员工, 0, 50);
        assertEquals(50, fifty.items().size());
        assertEquals(104, fifty.total());
        assertFalse(fifty.last());

        var ninetyNine = fixture.taskUserService.candidateTasks(TaskFixture.员工, 0, 99);
        assertEquals(99, ninetyNine.items().size());
        assertEquals(104, ninetyNine.total());
        assertFalse(ninetyNine.last());

        var full = fixture.taskUserService.candidateTasks(TaskFixture.员工, 0, 100);
        assertEquals(100, full.items().size());
        assertEquals(104, full.total());
        assertFalse(full.last());
        Set<Long> firstHundred = new HashSet<>();
        full.items().forEach(item -> firstHundred.add(item.id()));
        assertTrue(expected.containsAll(firstHundred), "size=100 首页取回前 100 条候选");
    }

    @Test
    @DisplayName("主页恰好十条关联时返回十条：不越上限也不少返回")
    void homeReturnsExactlyTenAtLimitEndpoint() {
        List<Long> ids = new ArrayList<>();
        for (int day = 1; day <= 10; day++) {
            long taskId = createTaskAs(TaskFixture.员工, day);
            fixture.taskUserService.replaceAssignees(
                    TaskFixture.员工, taskId, List.of(TaskFixture.员工));
            ids.add(taskId);
        }

        List<TaskSummaryResponse> home = fixture.taskUserService.homeTopTen(TaskFixture.员工);

        assertEquals(10, home.size());
        assertEquals(ids, home.stream().map(TaskSummaryResponse::id).toList(),
                "恰好到上限时全部返回，按任务查询口径排序");
    }

    @Test
    @DisplayName("保留关联随人事资格恢复：不改关系与顺序，也不恢复编辑权")
    void retainedAssociationRegainsEligibilityWithoutReassignment() {
        long taskId = createTaskAs(TaskFixture.管理员, 20);
        fixture.taskUserService.replaceAssignees(TaskFixture.管理员, taskId,
                List.of(TaskFixture.员工));
        fixture.taskUserService.replacePersonalTop(TaskFixture.员工,
                List.of(new PersonalTopTasksRequest.Entry(taskId, 3)));
        TaskUser retained = fixture.taskUsers.rowOf(taskId, TaskFixture.员工);
        Task task = fixture.repository.findById(taskId).orElseThrow();

        fixture.orgFacts.department(11, null, true)
                .team(21, 11, null, true)
                .person(TaskFixture.员工, Role.EMPLOYEE, true, 11, 21);

        assertFalse(retained.isDisabled(), "跨部门只失去资格，不删除、不失效关系");
        assertEquals(3, retained.getDisplayOrder(), "跨部门不重写既有个人顺序");
        assertFalse(fixture.taskPermission.canView(TaskFixture.员工, task));
        assertFalse(fixture.taskPermission.canView(TaskFixture.队长, task),
                "关联人的上级人员锚点也不能跨部门命中");
        assertEquals(ErrorCode.FORBIDDEN, assertThrows(ApiException.class,
                () -> fixture.taskUserService.listAssigneeIds(TaskFixture.员工, taskId)).getCode());

        fixture.orgFacts.person(TaskFixture.员工, Role.EMPLOYEE, false, 10, 20);
        assertFalse(fixture.taskPermission.canView(TaskFixture.员工, task));
        assertFalse(fixture.taskPermission.canView(TaskFixture.队长, task));
        assertFalse(retained.isDisabled());
        assertEquals(3, retained.getDisplayOrder(), "离职只影响当前资格，不清关系或顺序");

        fixture.orgFacts.person(TaskFixture.员工, Role.EMPLOYEE, true, 10, 20);
        assertTrue(fixture.taskPermission.canView(TaskFixture.员工, task),
                "回原部门后同一关系行的查看锚点恢复");
        assertTrue(fixture.taskPermission.canView(TaskFixture.队长, task),
                "回原部门后上级人员锚点恢复");
        assertEquals(List.of(taskId), ids(fixture.taskUserService.homeTopTen(TaskFixture.员工)));
        assertEquals(List.of(taskId), fixture.taskUserService.personalTop(TaskFixture.员工)
                .stream().map(entry -> entry.task().id()).toList());
        assertFalse(fixture.taskPermission.canEdit(TaskFixture.员工, task),
                "普通关联恢复只提供查看，不恢复负责人或编辑权");
        assertEquals(TaskFixture.管理员, task.getResponsibleUserId(),
                "关联资格恢复不得改写任务负责人");
        assertEquals(ErrorCode.FORBIDDEN, assertThrows(ApiException.class,
                () -> fixture.service.replaceAssignees(TaskFixture.员工, taskId,
                        List.of(TaskFixture.队长))).getCode());
        assertFalse(retained.isDisabled());
        assertEquals(3, retained.getDisplayOrder());
    }

    @Test
    @DisplayName("显式移除清理 disabled 与顺序；人事恢复不自动重建关联")
    void explicitRemovalDoesNotReactivateOnPersonnelChange() {
        long taskId = createTaskAs(TaskFixture.管理员, 20);
        fixture.taskUserService.replaceAssignees(TaskFixture.管理员, taskId,
                List.of(TaskFixture.员工));
        fixture.taskUserService.replacePersonalTop(TaskFixture.员工,
                List.of(new PersonalTopTasksRequest.Entry(taskId, 2)));
        fixture.taskUserService.replaceAssignees(TaskFixture.管理员, taskId, List.of());

        TaskUser removed = fixture.taskUsers.rowOf(taskId, TaskFixture.员工);
        assertTrue(removed.isDisabled(), "显式移除必须置失效");
        assertNull(removed.getDisplayOrder(), "显式移除必须同时清空展示顺序");

        fixture.orgFacts.person(TaskFixture.员工, Role.EMPLOYEE, false, 10, 20);
        assertTrue(fixture.taskUserService.homeTopTen(TaskFixture.员工).isEmpty());
        assertTrue(fixture.taskUserService.personalTop(TaskFixture.员工).isEmpty());
        assertTrue(fixture.taskUserService.relatedTaskIdsOfUser(TaskFixture.员工).isEmpty());

        fixture.orgFacts.person(TaskFixture.员工, Role.EMPLOYEE, true, 10, 20);
        assertTrue(fixture.taskUserService.homeTopTen(TaskFixture.员工).isEmpty(),
                "复职不自动恢复已显式移除的关系");
        assertTrue(fixture.taskUserService.personalTop(TaskFixture.员工).isEmpty());
        assertTrue(fixture.taskUserService.relatedTaskIdsOfUser(TaskFixture.员工).isEmpty());
        assertEquals(ErrorCode.FORBIDDEN, assertThrows(ApiException.class,
                () -> fixture.taskUserService.listAssigneeIds(TaskFixture.员工, taskId)).getCode());
        assertEquals(ErrorCode.NOT_FOUND, assertThrows(ApiException.class,
                () -> fixture.taskUserService.replacePersonalTop(TaskFixture.员工,
                        List.of(new PersonalTopTasksRequest.Entry(taskId, 1)))).getCode());
        assertTrue(removed.isDisabled());
        assertNull(removed.getDisplayOrder());
        assertEquals(List.of(), fixture.taskUserService.listAssigneeIds(taskId));
    }

    // ── 部门归档个人顺序 ─────────────────────────────────────────

    @Test
    @DisplayName("归档清序保留关系行并释放跨用户唯一顺序位")
    void archiveCleanupKeepsRowsAndReleasesUniqueSlots() {
        Task archived = seedTask(fixture, TaskFixture.管理员, TaskStatus.IN_PROGRESS,
                LocalDateTime.of(2026, 10, 20, 18, 0));
        TaskUser employeeRelation = fixture.taskUsers.seed(
                archived.getId(), TaskFixture.员工, 1);
        TaskUser founderRelation = fixture.taskUsers.seed(
                archived.getId(), TaskFixture.创始人, 2);
        Task otherDepartment = fixture.repository.seed(nextSeedId++, TaskFixture.管理员,
                TaskStatus.IN_PROGRESS, TaskFixture.at(1).toInstant(java.time.ZoneOffset.ofHours(8)),
                TaskFixture.at(20).toInstant(java.time.ZoneOffset.ofHours(8)),
                TaskFixture.at(1).toInstant(java.time.ZoneOffset.ofHours(8)), null, 11,
                TaskFixture.管理员);
        TaskUser otherRelation = fixture.taskUsers.seed(
                otherDepartment.getId(), TaskFixture.队长, 1);

        TaskTopOrderService cleaner = new TaskTopOrderService(fixture.taskUsers);
        assertEquals(2, cleaner.clearArchivedDepartment(10));

        assertFalse(employeeRelation.isDisabled());
        assertFalse(founderRelation.isDisabled());
        assertNull(employeeRelation.getDisplayOrder());
        assertNull(founderRelation.getDisplayOrder());
        assertEquals(1, otherRelation.getDisplayOrder(), "其他部门顺序保留");

        Task reusable = seedTask(fixture, TaskFixture.管理员, TaskStatus.IN_PROGRESS,
                LocalDateTime.of(2026, 10, 21, 18, 0));
        fixture.taskUsers.seed(reusable.getId(), TaskFixture.员工, null);
        fixture.taskUserService.replacePersonalTop(TaskFixture.员工,
                List.of(new PersonalTopTasksRequest.Entry(reusable.getId(), 1)));
        assertEquals(1, fixture.taskUsers.rowOf(reusable.getId(), TaskFixture.员工)
                .getDisplayOrder(), "归档释放的 order1 可被活跃任务复用");
    }

    @Test
    @DisplayName("完成、团队停用、离职与普通读取不清个人顺序")
    void completionTeamDisableLeaveAndReadDoNotClearDisplayOrders() {
        Task completed = seedTask(fixture, TaskFixture.管理员, TaskStatus.CLOSED,
                LocalDateTime.of(2026, 10, 18, 18, 0));
        TaskUser completedRelation = fixture.taskUsers.seed(
                completed.getId(), TaskFixture.员工, 1);
        Task active = seedTask(fixture, TaskFixture.管理员, TaskStatus.IN_PROGRESS,
                LocalDateTime.of(2026, 10, 20, 18, 0));
        TaskUser activeRelation = fixture.taskUsers.seed(active.getId(), TaskFixture.员工, 2);

        fixture.taskUserService.personalTop(TaskFixture.员工);
        fixture.taskUserService.homeTopTen(TaskFixture.员工);
        fixture.taskUserService.relatedTaskIdsOfUser(TaskFixture.员工);
        assertEquals(1, completedRelation.getDisplayOrder());
        assertEquals(2, activeRelation.getDisplayOrder());

        fixture.orgFacts.team(20, 10, TaskFixture.队长, false);
        fixture.taskUserService.personalTop(TaskFixture.员工);
        assertEquals(1, completedRelation.getDisplayOrder());
        assertEquals(2, activeRelation.getDisplayOrder());

        fixture.orgFacts.team(20, 10, TaskFixture.队长, true);
        fixture.orgFacts.person(TaskFixture.员工, Role.EMPLOYEE, false, 10, 20);
        fixture.taskUserService.personalTop(TaskFixture.员工);
        assertEquals(1, completedRelation.getDisplayOrder());
        assertEquals(2, activeRelation.getDisplayOrder());

        fixture.orgFacts.person(TaskFixture.员工, Role.EMPLOYEE, true, 10, 20);
        assertEquals(2, activeRelation.getDisplayOrder(), "读取或恢复资格不写顺序");
    }

    // ── 辅助 ─────────────────────────────────────────────────────

    /** 以指定用户创建一条截止时间在 fixture 当月的任务，返回任务标识。 */
    private long createTaskAs(long actorId, int endDay) {
        Integer departmentId = actorId == TaskFixture.管理员 || actorId == TaskFixture.创始人
                ? 10 : null;
        return fixture.service.create(actorId, TaskFixture.createRequest(
                "任务" + endDay, TaskFixture.at(1), TaskFixture.at(endDay), null,
                departmentId)).task().id();
    }

    /** 直接播种一条历史任务，绕开创建入口的状态判定，用于构造明确的截止时间与状态。 */
    private Task seedTask(TaskFixture target,
                          long creatorId,
                          TaskStatus status,
                          LocalDateTime endTime) {
        return target.repository.seed(
                nextSeedId++,
                creatorId,
                status,
                endTime.minusHours(2),
                endTime,
                endTime.minusDays(1),
                status == TaskStatus.CLOSED ? endTime : null);
    }

    private static void assign(TaskFixture target, Task task, long userId) {
        target.taskUsers.seed(task.getId(), userId, null);
    }

    private static List<Long> ids(List<TaskSummaryResponse> items) {
        return items.stream().map(TaskSummaryResponse::id).toList();
    }

    private static List<Long> taskIds(List<PersonalTopTaskResponse> entries) {
        return entries.stream().map(entry -> entry.task().id()).toList();
    }

    private static TaskStatus statusOf(List<TaskSummaryResponse> items, long taskId) {
        return items.stream()
                .filter(item -> item.id() == taskId)
                .map(TaskSummaryResponse::status)
                .findFirst()
                .orElseThrow();
    }

    private static void assertValidation(Runnable action) {
        ApiException failure = assertThrows(ApiException.class, action::run);
        assertEquals(ErrorCode.VALIDATION_FAILED, failure.getCode());
    }
}
