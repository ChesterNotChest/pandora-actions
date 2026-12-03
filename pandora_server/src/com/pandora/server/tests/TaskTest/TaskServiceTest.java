package com.pandora.server.tests.TaskTest;


import com.pandora.server.requests.PageResult;
import com.pandora.server.requests.TaskCreateRequest;
import com.pandora.server.requests.TaskSubmissionResponse;
import com.pandora.server.requests.TaskSummaryResponse;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.services.shared.ApiException;
import com.pandora.server.services.shared.ErrorCode;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.util.List;

import static com.pandora.server.tests.TaskTest.TaskFixture.创始人;
import static com.pandora.server.tests.TaskTest.TaskFixture.员工;
import static com.pandora.server.tests.TaskTest.TaskFixture.管理员;
import static com.pandora.server.tests.TaskTest.TaskFixture.老总;
import static com.pandora.server.tests.TaskTest.TaskFixture.队长;
import static com.pandora.server.tests.TaskTest.TaskFixture.at;
import static com.pandora.server.tests.TaskTest.TaskFixture.atInstant;
import static com.pandora.server.tests.TaskTest.TaskFixture.createRequest;
import static com.pandora.server.tests.TaskTest.TaskFixture.editRequest;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import com.pandora.server.requests.TaskReviewRequest;

/**
 * 任务的创建、读取与可见范围。
 *
 * <p>逐条对照 {@code backend--task} 的要求与场景，覆盖不到的部分（生产 JPQL 本身）
 * 见 {@link TaskRepositoryQueryContractTest} 与变更 design 的风险说明。
 */
public class TaskServiceTest {

    private final TaskFixture fixture = new TaskFixture();

    private TaskSubmissionResponse createTask(long actor, TaskCreateRequest request) {
        TaskCreateRequest normalized = request;
        if ((actor == 管理员 || actor == 创始人) && request.departmentId() == null) {
            normalized = new TaskCreateRequest(request.name(), request.detail(),
                    request.startTime(), request.endTime(), request.assigneeUserIds(),
                    10, request.allDay(), request.initialTagIds(), request.customerIds());
        }
        return fixture.service.create(actor, normalized);
    }

    private void person(long id, Role role, boolean active, Integer departmentId, Integer teamId) {
        fixture.orgFacts.person(id, role, active, departmentId, teamId);
        fixture.organization.role(id, role);
    }

    // ── 创建与审核范围 ───────────────────────────────────────────

    @Test
    @DisplayName("普通员工创建任务：接受并保存为待审核，不因职位低而被拒")
    // 修改输入：改本方法 createRequest("写周报", at(1), at(5)) 的名称和起止；创建者固定为员工。
    // 默认详情、关联人与 at 时间在 TaskFixture 生成；改创建者可切换审核状态断言。
    void employeeCreationEntersPendingReview() {
        TaskSubmissionResponse response = createTask(员工, createRequest("写周报", at(1), at(5)));

        assertEquals(TaskStatus.PENDING_REVIEW, response.task().status());
        assertEquals(员工, response.task().creatorId());
        assertNotNull(response.task().createdTime(), "创建时间由服务端写入");
        assertNull(response.notice(), "notice 为响应形状保留，当前恒为 null");
    }

    @Test
    @DisplayName("root 显式部门创建：ADMIN 由 FOUNDER 审核，FOUNDER 自审即时进行中")
    void topLevelCreatesInProgress() {
        assertEquals(TaskStatus.PENDING_REVIEW,
                createTask(管理员, createRequest("管理任务", at(1), at(5))).task().status(),
                "ADMIN 不是 FOUNDER，当前审核人是创始人");
        assertEquals(TaskStatus.IN_PROGRESS,
                createTask(创始人, createRequest("创始任务", at(1), at(6))).task().status(),
                "FOUNDER 自审通过");
    }

    @Test
    @DisplayName("部门老总创建任务也必须审核：不因职位较高而豁免")
    void departmentHeadCreationEntersPendingReview() {
        TaskSubmissionResponse response = createTask(
                老总, createRequest("老总任务", at(1), at(5)));

        assertEquals(TaskStatus.PENDING_REVIEW, response.task().status());
        assertNull(response.notice(), "notice 为响应形状保留，当前恒为 null");
    }

    @Test
    @DisplayName("没有更高审核人的创始人：显式部门创建后自审进行中")
    void topLevelWithoutActualSuperiorStaysInProgress() {
        TaskSubmissionResponse response = createTask(
                创始人, createRequest("没有更高账号的创始任务", at(1), at(5)));

        assertEquals(TaskStatus.IN_PROGRESS, response.task().status(), "创始人自审通过");
        assertNull(response.notice(), "不再按实际审核人数量生成提示");
    }

    @Test
    @DisplayName("团队长与员工创建任务：固定进入待审核")
    void teamLeadAndEmployeeCreationEntersPendingReview() {
        for (long creator : new long[]{队长, 员工}) {
            assertEquals(TaskStatus.PENDING_REVIEW,
                    createTask(creator, createRequest("需要审核", at(1), at(5))).task().status(),
                    "创建者 " + creator);
        }
    }

    @Test
    @DisplayName("组织任命变化不改写既有任务：之后按当前负责人和审核人解析")
    void currentRoleAppliesOnlyToLaterSubmissions() {
        long existing = createTask(老总, createRequest("老总的历史任务", at(1), at(5))).task().id();
        assertEquals(TaskStatus.PENDING_REVIEW, fixture.service.detail(老总, existing).status());

        person(老总, Role.TEAM_LEAD, true, 10, 20);
        person(队长, Role.DEPARTMENT_HEAD, true, 10, null);
        fixture.orgFacts.department(10, 队长, true);
        fixture.orgFacts.team(20, 10, 老总, true);

        assertEquals(TaskStatus.PENDING_REVIEW, fixture.service.detail(老总, existing).status(),
                "组织任命变化不追溯改写既有任务");
        TaskSubmissionResponse next = createTask(老总, createRequest("换岗后的新任务", at(1), at(6)));
        assertEquals(TaskStatus.PENDING_REVIEW, next.task().status(), "之后按当前组织事实送审");
        assertEquals(队长, fixture.reviewers.resolve(
                        fixture.repository.findById(next.task().id()).orElseThrow()).orElseThrow(),
                "当前部门负责人成为新的唯一审核人");
    }

    @Test
    @DisplayName("team20 负责人空缺且原队长为员工：员工任务由部门负责人老总审核，仍待审核")
    void employeeWithoutActualSuperiorStillEntersPendingReview() {
        person(队长, Role.EMPLOYEE, true, 10, 20);
        fixture.orgFacts.team(20, 10, null, true);
        TaskSubmissionResponse response = createTask(员工, createRequest("无实际账号", at(1), at(5)));

        assertEquals(TaskStatus.PENDING_REVIEW, response.task().status(), "不自动通过");
        assertNull(response.notice(), "不再按实际审核人数量生成提示");
        assertEquals(老总, fixture.reviewers.resolve(
                        fixture.repository.findById(response.task().id()).orElseThrow()).orElseThrow(),
                "team20 无负责人，由部门负责人老总审核");
    }

    @Test
    @DisplayName("部门负责人自身任务排除本人：缺更近负责人由创始人审核，仍待审核")
    void departmentHeadWithoutActualSuperiorStillEntersPendingReview() {
        TaskSubmissionResponse response = createTask(
                老总, createRequest("无实际账号的老总任务", at(1), at(5)));

        assertEquals(TaskStatus.PENDING_REVIEW, response.task().status(), "不自动通过");
        assertNull(response.notice(), "不再按实际审核人数量生成提示");
        assertEquals(创始人, fixture.reviewers.resolve(
                        fixture.repository.findById(response.task().id()).orElseThrow()).orElseThrow(),
                "负责人本人排除后由创始人兜底审核");
    }

    @Test
    @DisplayName("起止时间非法：结束早于开始被拒，且不写入任务")
    // 修改输入：改本方法 createRequest("倒挂", at(10), at(1)) 的名称和结束时间；保持结束早于开始才是倒挂。
    // 默认详情与 at 时间在 TaskFixture 生成。
    void invalidTimeRangeIsRejectedAndNothingIsWritten() {
        ApiException ex = assertThrows(ApiException.class,
                () -> createTask(员工, createRequest("倒挂", at(10), at(1))));

        assertEquals(ErrorCode.VALIDATION_FAILED, ex.getCode());
        assertTrue(ex.getFields().containsKey("endTime"), "指明失败字段");
        assertEquals(0, fixture.repository.all().size(), "校验失败不留下任务");
    }

    // ── 读取与权限 ───────────────────────────────────────────────

    @Test
    @DisplayName("读取不存在的任务：返回不存在语义，不用空对象冒充")
    // 修改输入：改本方法 detail(员工, 999L) 的不存在任务编号；操作者也可替换。
    // 编号应保持不存在，改值后仍应断言 NOT_FOUND。
    void missingTaskIsNotFound() {
        ApiException ex = assertThrows(ApiException.class, () -> fixture.service.detail(员工, 999L));

        assertEquals(ErrorCode.NOT_FOUND, ex.getCode());
    }

    @Test
    @DisplayName("无权查看他人任务：与不存在区分，且文案不透露任务内容")
    // 修改输入：改本方法 create(队长, createRequest("机密派发", at(1), at(5))) 的创建者/名称/起止，以及 detail(员工, taskId) 的查看者。
    // 查看者必须既非创建者也非关联人；改任务名称后同步调整消息不含内容断言。
    void forbiddenIsDistinctFromMissingAndLeaksNothing() {
        String previousMessage = null;
        for (String name : List.of("机密派发", "另一对象的保密任务")) {
            long taskId = createTask(队长, createRequest(name, at(1), at(5))).task().id();
            ApiException ex = assertThrows(ApiException.class, () -> fixture.service.detail(员工, taskId));
            assertEquals(ErrorCode.FORBIDDEN, ex.getCode());
            assertNotEquals(ErrorCode.NOT_FOUND, ex.getCode(), "无权限与不存在必须可区分");
            assertFalse(ex.getMessage().contains(name), "无权限文案不含任务内容");
            if (previousMessage != null) assertEquals(previousMessage, ex.getMessage());
            previousMessage = ex.getMessage();
        }
    }

    @Test
    @DisplayName("集合读取：无权对象不入集合，总数按收窄后的范围给出")
    void listExcludesTasksTheViewerMayNotSee() {
        createTask(员工, createRequest("员工一", at(1), at(5)));
        createTask(员工, createRequest("员工二", at(1), at(6)));
        createTask(队长, createRequest("队长的任务", at(1), at(7)));

        PageResult<TaskSummaryResponse> byEmployee = fixture.service.list(员工, null, 0, 10);
        assertEquals(2, byEmployee.total(), "员工看不到队长创建的任务");
        assertTrue(byEmployee.items().stream().allMatch(item -> item.creatorId() == 员工));

        PageResult<TaskSummaryResponse> byDepartmentHead = fixture.service.list(老总, null, 0, 10);
        assertEquals(3, byDepartmentHead.total(), "老总看自己或下级：三名下级创建的任务都可见");
    }

    @Test
    @DisplayName("集合读取：关键词对名称与详情 OR，大小写不敏感，trim 后生效")
    void listKeywordMatchesNameOrDetailCaseInsensitively() {
        long byName = createTask(管理员,
                createRequest("Alpha 计划", "名称与详情都含 Alpha", at(1), at(5), null)).task().id();
        long byDetail = createTask(管理员,
                createRequest("普通任务", "包含 ALPHA 说明", at(1), at(6), null)).task().id();
        createTask(管理员,
                createRequest("无关任务", "无匹配", at(1), at(7), null));

        PageResult<TaskSummaryResponse> found =
                fixture.service.list(管理员, null, " alpha ", null, null, 0, 10);

        assertEquals(2, found.total());
        assertTrue(found.items().stream().map(TaskSummaryResponse::id)
                .toList().containsAll(List.of(byName, byDetail)));
    }

    @Test
    @DisplayName("集合读取：% 与 _ 是字面量，不充当通配符")
    void listKeywordTreatsPercentAndUnderscoreLiterally() {
        long percent = createTask(管理员,
                createRequest("完成 100%", "普通", at(1), at(5), null)).task().id();
        createTask(管理员,
                createRequest("完成 100X", "普通", at(1), at(6), null));
        long underscore = createTask(管理员,
                createRequest("下划线_a", "普通", at(1), at(7), null)).task().id();

        PageResult<TaskSummaryResponse> percentFound =
                fixture.service.list(管理员, null, "%", null, null, 0, 10);
        PageResult<TaskSummaryResponse> underscoreFound =
                fixture.service.list(管理员, null, "_", null, null, 0, 10);

        assertEquals(List.of(percent), percentFound.items().stream().map(TaskSummaryResponse::id).toList());
        assertEquals(List.of(underscore), underscoreFound.items().stream().map(TaskSummaryResponse::id).toList());
    }

    @Test
    @DisplayName("集合读取：不搜索创建人姓名")
    void listKeywordDoesNotSearchCreatorName() {
        createTask(队长, createRequest("普通任务", "普通详情", at(1), at(5), null));

        PageResult<TaskSummaryResponse> found =
                fixture.service.list(管理员, null, "队长", null, null, 0, 10);

        assertEquals(0, found.total());
    }

    @Test
    @DisplayName("集合读取：日期区间按闭区间交集过滤，边界相等算相交")
    void listRangeUsesClosedIntersection() {
        long first = createTask(管理员,
                createRequest("一", "详情", at(1), at(2), null)).task().id();
        long second = createTask(管理员,
                createRequest("二", "详情", at(2), at(3), null)).task().id();
        long third = createTask(管理员,
                createRequest("三", "详情", at(3), at(4), null)).task().id();
        createTask(管理员,
                createRequest("四", "详情", at(4), at(5), null));

        PageResult<TaskSummaryResponse> found =
                fixture.service.list(管理员, null, null, atInstant(2), atInstant(3), 0, 10);

        assertEquals(3, found.total());
        assertEquals(List.of(first, second, third),
                found.items().stream().map(TaskSummaryResponse::id).toList());
    }

    @Test
    @DisplayName("集合读取：状态、关键词与日期同时 AND")
    void listCombinesStatusKeywordAndRangeWithAnd() {
        long target = createTask(创始人,
                createRequest("Alpha 目标", "详情", at(2), at(2), null)).task().id();
        createTask(创始人,
                createRequest("Alpha 范围外", "详情", at(10), at(10), null));
        createTask(创始人,
                createRequest("Beta 范围内", "详情", at(2), at(2), null));

        PageResult<TaskSummaryResponse> found = fixture.service.list(
                管理员, List.of(TaskStatus.IN_PROGRESS), "alpha", atInstant(1), atInstant(3), 0, 10);

        assertEquals(1, found.total());
        assertEquals(target, found.items().get(0).id());
    }

    @Test
    @DisplayName("集合读取：空白关键词等价于不搜索")
    void listBlankKeywordDoesNotFilter() {
        createTask(管理员, createRequest("一", "详情", at(1), at(5), null));
        createTask(管理员, createRequest("二", "详情", at(1), at(6), null));

        assertEquals(2, fixture.service.list(管理员, null, "   ", null, null, 0, 10).total());
    }

    @Test
    @DisplayName("集合读取：日期参数必须成对且起始不晚于结束")
    void listRejectsInvalidRangeParameters() {
        ApiException unpaired = assertThrows(ApiException.class, () ->
                fixture.service.list(管理员, null, null, atInstant(1), null, 0, 10));
        assertEquals(ErrorCode.VALIDATION_FAILED, unpaired.getCode());
        assertTrue(unpaired.getFields().containsKey("rangeStart"));
        assertTrue(unpaired.getFields().containsKey("rangeEnd"));

        ApiException reversed = assertThrows(ApiException.class, () ->
                fixture.service.list(管理员, null, null, atInstant(2), atInstant(1), 0, 10));
        assertEquals(ErrorCode.VALIDATION_FAILED, reversed.getCode());
        assertTrue(reversed.getFields().containsKey("rangeStart"));
        assertTrue(reversed.getFields().containsKey("rangeEnd"));
    }

    @Test
    @DisplayName("集合读取：关键词搜索仍受查看范围约束")
    void listKeywordStillHonorsViewScope() {
        createTask(队长, createRequest("队长 Alpha", "详情", at(1), at(5), null));
        long own = createTask(员工,
                createRequest("员工 Alpha", "详情", at(1), at(6), null)).task().id();

        PageResult<TaskSummaryResponse> found =
                fixture.service.list(员工, null, "alpha", null, null, 0, 10);

        assertEquals(1, found.total());
        assertEquals(own, found.items().get(0).id());
    }

    @Test
    @DisplayName("集合读取：当前负责人、有效关联与部门组织锚点可见；不向无关同级任务扩张")
    void listIncludesTasksAssociatedWithSelfOrSubordinates() {
        fixture.repository.seed(1, 队长, TaskStatus.IN_PROGRESS, at(1), at(5), at(1), null);
        fixture.repository.seed(2, 创始人, TaskStatus.IN_PROGRESS, at(1), at(6), at(1), null);
        fixture.taskUsers.seed(2, 老总, null);
        fixture.repository.seed(3, 创始人, TaskStatus.IN_PROGRESS, at(1), at(7), at(1), null);
        fixture.taskUsers.seed(3, 队长, null);
        fixture.orgFacts.department(11, null, true);
        fixture.repository.seed(4, 创始人, TaskStatus.IN_PROGRESS,
                atInstant(1), atInstant(8), atInstant(1), null, 11, 创始人);
        fixture.taskUsers.seed(4, 创始人, null);

        PageResult<TaskSummaryResponse> first = fixture.service.list(老总, null, 0, 2);
        PageResult<TaskSummaryResponse> second = fixture.service.list(老总, null, 1, 2);

        assertEquals(3, first.total(), "当前负责人、有效关联与部门锚点合并后的总数");
        assertEquals(2, first.items().size());
        assertFalse(first.last());
        assertEquals(3, second.total(), "分页 total 与过滤同源");
        assertEquals(List.of(3L), second.items().stream().map(TaskSummaryResponse::id).toList());
        assertTrue(second.last());

        assertEquals(2L, fixture.service.detail(老总, 2L).id(), "自己的有效关联可查看");
        assertEquals(3L, fixture.service.detail(老总, 3L).id(), "队长的有效关联/部门锚点可查看");
        assertEquals(ErrorCode.FORBIDDEN, assertThrows(ApiException.class,
                () -> fixture.service.detail(老总, 4L)).getCode(),
                "其他部门的同级任务不因关联或部门锚点放行");
    }

    @Test
    @DisplayName("员工经任务关联可查看创建者更高的任务，详情与列表一致")
    // 修改输入：改本方法 create(管理员, createRequest("派发给员工", at(1), at(5), List.of(员工))) 的创建者、名称、起止和关联人，以及 detail/list 的查看者。
    // 关联人决定可见性；改关联人后同步调整详情与列表总数断言。
    void employeeSeesTaskAssociatedByHigherCreator() {
        long taskId = createTask(管理员,
                createRequest("派发给员工", at(1), at(5), List.of(员工))).task().id();

        assertEquals(taskId, fixture.service.detail(员工, taskId).id());
        assertEquals(1, fixture.service.list(员工, null, 0, 10).total());
    }

    @Test
    @DisplayName("创建者准则不因关联放行编辑或关联人维护，审核资格也不因关联产生")
    // 修改输入：改本方法 create(管理员, createRequest("管理任务", at(1), at(5), List.of(队长))) 的创建者/名称/起止/关联人，以及 edit/replaceAssignees 的操作者。
    // 关联人只放行查看，不放行编辑；改关联人或操作者后同步调整 FORBIDDEN 断言。
    void associationDoesNotGrantCreatorCriterionActions() {
        long taskId = createTask(管理员,
                createRequest("管理任务", at(1), at(5), List.of(队长))).task().id();

        assertEquals(taskId, fixture.service.detail(队长, taskId).id(), "查看按 hie 放行");
        assertEquals(ErrorCode.FORBIDDEN, assertThrows(ApiException.class,
                () -> fixture.service.edit(队长, taskId, editRequest("越权", at(1), at(5)))).getCode());
        assertEquals(ErrorCode.FORBIDDEN, assertThrows(ApiException.class,
                () -> fixture.service.replaceAssignees(队长, taskId, List.of(员工))).getCode());
        assertEquals(List.of(队长), fixture.service.detail(管理员, taskId).assigneeIds(),
                "拒绝维护后关联集合保持不变");
        assertFalse(fixture.taskPermission.canReview(队长,
                        fixture.repository.findById(taskId).orElseThrow()),
                "关联人不因关联成为审核人");
    }

    @Test
    @DisplayName("关联给部门老总只授予查看，不授予编辑")
    void departmentHeadAssociationDoesNotGrantEdit() {
        long taskId = createTask(创始人,
                createRequest("创始任务", at(1), at(5), List.of(老总))).task().id();

        assertEquals(taskId, fixture.service.detail(老总, taskId).id(), "关联人可查看");
        assertEquals(ErrorCode.FORBIDDEN, assertThrows(ApiException.class,
                () -> fixture.service.edit(老总, taskId, editRequest("老总修改", at(1), at(6)))).getCode(),
                "关联人不是当前负责人，不得编辑");
    }

    @Test
    @DisplayName("关联给部门老总不授予关联人维护")
    void departmentHeadAssociationDoesNotGrantAssigneeMaintenance() {
        long taskId = createTask(创始人,
                createRequest("创始任务", at(1), at(5), List.of(老总))).task().id();

        assertEquals(ErrorCode.FORBIDDEN, assertThrows(ApiException.class,
                () -> fixture.service.replaceAssignees(老总, taskId, List.of())).getCode());
        assertEquals(List.of(老总), fixture.service.detail(创始人, taskId).assigneeIds(),
                "拒绝维护后关联集合保持不变");
    }

    @Test
    @DisplayName("创建资格不因请求体关联人提升：候选池无部门人员仍被拒")
    void creationQualificationCannotBeRaisedByAssignees() {
        long candidate = 500L;
        person(candidate, Role.EMPLOYEE, true, null, null);

        ApiException failure = assertThrows(ApiException.class, () -> createTask(
                candidate, createRequest("自我提升", at(1), at(5), List.of(candidate))));

        assertEquals(ErrorCode.VALIDATION_FAILED, failure.getCode());
        assertTrue(failure.getFields().containsKey("departmentId"));
        assertEquals(0, fixture.repository.all().size());
    }

    @Test
    @DisplayName("空结果是成功：没有可见任务时返回空集合而非错误")
    // 修改输入：改本方法 list(员工, null, 0, 10) 的操作者、状态、页码和每页条数；仓储保持无任务。
    // 任意过滤条件都不应改变空结果；改参数后同步调整 total、条数和末页断言。
    void emptyResultIsSuccess() {
        PageResult<TaskSummaryResponse> page = fixture.service.list(员工, null, 0, 10);

        assertEquals(0, page.total());
        assertTrue(page.items().isEmpty());
        assertTrue(page.last());
    }

    @Test
    @DisplayName("分页结束判据明确：末页 last 为 true，无需靠条数猜测")
    void lastPageIsExplicit() {
        createTask(员工, createRequest("一", at(1), at(5)));
        createTask(员工, createRequest("二", at(1), at(6)));
        createTask(员工, createRequest("三", at(1), at(7)));

        PageResult<TaskSummaryResponse> first = fixture.service.list(员工, null, 0, 2);
        assertEquals(3, first.total());
        assertEquals(2, first.items().size());
        assertFalse(first.last());

        PageResult<TaskSummaryResponse> second = fixture.service.list(员工, null, 1, 2);
        assertEquals(1, second.items().size());
        assertTrue(second.last(), "末页给出明确的结束判据");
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

    // 修改输入：改本方法三条 repository.seed 的状态/时间，以及新旧两个 list(...) 的状态集合与个人排序布尔值。
    // personalOrder=false 沿用默认重载的过滤与原排序；改 seed 后需同步调整两份任务编号和 total 断言。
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

        PageResult<TaskSummaryResponse> unpinned = fixture.service.list(
                员工, List.of(TaskStatus.IN_PROGRESS, TaskStatus.CLOSED),
                null, null, null, false, null, false, false, 0, 10);
        assertEquals(ids, unpinned.items().stream().map(TaskSummaryResponse::id).toList(),
                "personalOrder=false 保持默认过滤与原排序");
        assertEquals(2, unpinned.total(), "新重载的 total 与默认路径同源");
        assertTrue(unpinned.items().stream().noneMatch(TaskSummaryResponse::pinned),
                "未显式启用个人排序时条目不解锁置顶标记");
    }

    @Test
    @DisplayName("仅本人关联：包含本人创建并关联，排除未通过审核，只留已通过的关联任务")
    // 修改输入：改本方法五条 repository.seed 的任务编号/创建者/状态/时间/关联，以及 list(队长, List.of(IN_PROGRESS, CLOSED), null, null, null, true, 0, 10) 的参数。
    // 关联与状态共同决定结果；改 seed 或列表参数后同步调整任务编号和 total 断言。
    void associatedOnlyKeepsMyApprovedAssociations() {
        // 1 由本人创建且本人也被关联；应纳入集合。
        fixture.repository.seed(1, 队长, TaskStatus.IN_PROGRESS, at(1), at(5), at(1), null);
        fixture.taskUsers.seed(1, 队长, null);
        fixture.repository.seed(2, 创始人, TaskStatus.IN_PROGRESS, at(1), at(6), at(1), null);
        fixture.taskUsers.seed(2, 队长, null);
        fixture.repository.seed(3, 创始人, TaskStatus.PENDING_REVIEW, at(1), at(7), at(1), null);
        fixture.taskUsers.seed(3, 队长, null);
        fixture.repository.seed(4, 创始人, TaskStatus.REJECTED, at(1), at(8), at(1), null);
        fixture.taskUsers.seed(4, 队长, null);
        fixture.repository.seed(5, 创始人, TaskStatus.CLOSED, at(1), at(9), at(1), at(9));
        fixture.taskUsers.seed(5, 队长, null);

        PageResult<TaskSummaryResponse> filtered = fixture.service.list(队长,
                List.of(TaskStatus.IN_PROGRESS, TaskStatus.CLOSED), null, null, null, true, 0, 10);

        assertEquals(List.of(1L, 2L, 5L),
                filtered.items().stream().map(TaskSummaryResponse::id).toList(),
                "保留我有效关联且已通过审核的任务，包括本人创建");
        assertEquals(3, filtered.total(), "total 与过滤同源");
        assertEquals(5, fixture.service.list(队长, null, 0, 10).total(),
                "不提供 associatedOnly 时保持既有并集行为");
    }

    @Test
    @DisplayName("我的任务：只保留我创建或我有效关联")
    // 修改输入：改本方法四条 repository.seed 和两条 taskUsers.seed 的任务、创建者、状态与关联，以及两次 list(...true/false...) 的参数。
    // mineOnly 为 true 只留我创建或我关联；改 seed 或布尔值后同步调整任务编号列表断言。
    void mineOnlyNarrowsTheCollection() {
        // 1 由他人创建且未关联我：默认我的任务不含它。
        fixture.repository.seed(1, 员工, TaskStatus.IN_PROGRESS, at(1), at(5), at(1), null);
        // 2 由他人创建并关联我：属于我的任务。
        fixture.repository.seed(2, 员工, TaskStatus.IN_PROGRESS, at(1), at(6), at(1), null);
        fixture.taskUsers.seed(2, 队长, null);
        // 3 我创建但未关联我：属于我的任务。
        fixture.repository.seed(3, 队长, TaskStatus.IN_PROGRESS, at(1), at(7), at(2), null);
        // 4 我创建并关联我：属于我的任务。
        fixture.repository.seed(4, 队长, TaskStatus.IN_PROGRESS, at(1), at(8), at(3), null);
        fixture.taskUsers.seed(4, 队长, null);

        List<Long> mine = fixture.service
                .list(队长, null, null, null, null, false, null, true, 0, 10)
                .items().stream().map(TaskSummaryResponse::id).toList();
        assertEquals(List.of(2L, 3L, 4L), mine,
                "我的任务只含我创建或我有效关联，按截止时间升序");

        assertTrue(fixture.service
                        .list(队长, null, null, null, null, false, null, false, 0, 10)
                        .items().stream().map(TaskSummaryResponse::id).toList().contains(1L),
                "mineOnly=false 时回到既有可见范围，含他人创建且未关联我的任务");

        assertEquals(4, fixture.service.list(队长, null, 0, 10).total(),
                "不传 mineOnly 时保持既有可见范围口径");
    }

    @Test
    @DisplayName("我的任务与状态、关键词同一条谓词，不扩大可见范围")
    void mineOnlyComposesWithOtherFiltersWithoutWideningScope() {
        fixture.repository.seed(1, 员工, TaskStatus.IN_PROGRESS, at(1), at(5), at(1), null);
        fixture.taskUsers.seed(1, 队长, null);
        fixture.repository.seed(2, 员工, TaskStatus.CLOSED, at(1), at(6), at(1), at(6));
        fixture.taskUsers.seed(2, 队长, null);
        fixture.repository.seed(3, 队长, TaskStatus.IN_PROGRESS, at(1), at(7), at(1), null);

        PageResult<TaskSummaryResponse> result = fixture.service.list(队长,
                List.of(TaskStatus.IN_PROGRESS), null, null, null, false, null, true, 0, 10);

        assertEquals(List.of(1L, 3L),
                result.items().stream().map(TaskSummaryResponse::id).toList(),
                "状态边界仍生效，已关闭的我的任务不因默认口径被纳入");
        assertEquals(2, result.total(), "total 与组合条件同源");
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
    // 修改输入：改本方法 create(员工, createRequest("派发", at(1), at(5), List.of(创始人, 老总))) 的创建者、名称、起止和关联人，以及 detail 的查看者。
    // 关联人集合会原样写入并读回；改集合后同步调整两处关联人断言。
    void creationWithAssigneesWritesRelations() {
        TaskSubmissionResponse response = createTask(员工,
                createRequest("派发", at(1), at(5), List.of(创始人, 老总)));

        assertEquals(List.of(创始人, 老总), response.task().assigneeIds());
        assertEquals(List.of(创始人, 老总),
                fixture.service.detail(员工, response.task().id()).assigneeIds());
    }

    @Test
    @DisplayName("关联人不存在时整次创建失败，不留下只建了一半的任务")
    void creationWithUnknownAssigneeWritesNothing() {
        ApiException ex = assertThrows(ApiException.class, () -> createTask(
                员工, createRequest("派发", at(1), at(5), List.of(99L))));

        assertEquals(ErrorCode.NOT_FOUND, ex.getCode());
        assertEquals(0, fixture.repository.all().size(), "关联端不存在则任务也不应存在");
    }

    @Test
    @DisplayName("未指定关联人：详情返回空关联人列表")
    void creationWithoutAssigneesHasEmptyAssigneeList() {
        TaskSubmissionResponse response = createTask(
                员工, createRequest("无关联", at(1), at(5)));

        assertTrue(response.task().assigneeIds().isEmpty());
    }

    @Test
    @DisplayName("内容编辑以行锁读取任务，避免整行回写覆盖并发状态")
    void editReadsTaskUnderRowLock() {
        long taskId = createTask(员工, createRequest("并发", at(1), at(5))).task().id();

        fixture.service.edit(员工, taskId, editRequest("并发改名", at(1), at(5)));

        assertEquals(2, fixture.repository.lockedReads,
                "内容编辑与随后的重审判定都必须走 SELECT ... FOR UPDATE，而不是普通读取");
    }

    @Test
    @DisplayName("编辑读到并发终止后的已关闭状态时拒绝修改，不把已完成任务写回进行中")
    void editSeesConcurrentlyTerminatedState() {
        long taskId = createTask(创始人, createRequest("终止竞态", at(1), at(5))).task().id();
        fixture.repository.terminateOnNextLockedRead = true;

        ApiException ex = assertThrows(ApiException.class,
                () -> fixture.service.edit(创始人, taskId, editRequest("改名", at(1), at(5))));

        assertEquals(ErrorCode.STATE_CONFLICT, ex.getCode());
        assertEquals(TaskStatus.CLOSED,
                fixture.repository.findById(taskId).orElseThrow().getStatus(),
                "已关闭任务保持关闭");
    }

    @Test
    @DisplayName("已通过任务的关联人变化也重新判定：回到待审核")
    void assigneeChangeReopensReview() {
        long taskId = createTask(老总, createRequest("关联人变更重审", at(1), at(5))).task().id();
        fixture.service.review(创始人, taskId,
                com.pandora.server.requests.TaskReviewRequest.ReviewDecision.ACCEPT);

        var updated = fixture.service.replaceAssignees(老总, taskId, List.of(员工));

        assertEquals(TaskStatus.PENDING_REVIEW, updated.status(),
                "关联人也是编辑，需要审核的创建者要重新审核");
        assertEquals(List.of(员工), updated.assigneeIds());
    }

    @Test
    @DisplayName("原样重放关联人不触发重新判定")
    void unchangedAssigneeSetDoesNotRejudge() {
        long taskId = createTask(老总, createRequest("原样", at(1), at(5))).task().id();
        fixture.service.review(创始人, taskId,
                com.pandora.server.requests.TaskReviewRequest.ReviewDecision.ACCEPT);

        var updated = fixture.service.replaceAssignees(老总, taskId, List.of());

        assertEquals(TaskStatus.IN_PROGRESS, updated.status(),
                "一次没有改变集合的写入不应把已通过的任务送回待审核");
    }

    @Test
    @DisplayName("待审核与已驳回任务只改关联人均保持原状态")
    void assigneeChangesDoNotResubmitPendingOrRejectedTasks() {
        long taskId = createTask(员工, createRequest("关联调整", at(1), at(5))).task().id();

        assertEquals(TaskStatus.PENDING_REVIEW,
                fixture.service.replaceAssignees(员工, taskId, List.of(队长)).status());
        fixture.service.review(队长, taskId,
                com.pandora.server.requests.TaskReviewRequest.ReviewDecision.REJECT);

        var updated = fixture.service.replaceAssignees(员工, taskId, List.of(老总));

        assertEquals(TaskStatus.REJECTED, updated.status());
        assertEquals(List.of(老总), updated.assigneeIds());
    }

    @Test
    @DisplayName("不需要审核的创建者：关联人变化不改变进行中")
    void topLevelTaskStaysInProgressWhenAssigneesChange() {
        long taskId = createTask(创始人, createRequest("创始任务", at(1), at(5))).task().id();

        var updated = fixture.service.replaceAssignees(创始人, taskId, List.of(员工));

        assertEquals(TaskStatus.IN_PROGRESS, updated.status());
    }

    @Test
    @DisplayName("重新判定撞上并发状态变化：整次提交返回状态冲突")
    // 修改输入：改本方法 create(老总, createRequest("并发", at(1), at(5)))、review(创始人, id, ACCEPT)、repository.loseNextUpdateRace 和 edit(老总, id, editRequest(...)) 的参数。
    // 标志触发重判条件更新 0 行；去掉它需同步调整 STATE_CONFLICT 断言。
    void rejudgeRaceIsStateConflict() {
        long taskId = createTask(老总, createRequest("并发", at(1), at(5))).task().id();
        fixture.service.review(创始人, taskId,
                com.pandora.server.requests.TaskReviewRequest.ReviewDecision.ACCEPT);
        fixture.repository.loseNextUpdateRace = true;

        ApiException ex = assertThrows(ApiException.class,
                () -> fixture.service.edit(老总, taskId, editRequest("内容变化仍需重审", at(1), at(5))));

        assertEquals(ErrorCode.STATE_CONFLICT, ex.getCode());
    }

    // ── 详情审核资格投影 ─────────────────────────────────────────

    @Test
    @DisplayName("详情投影：待审核任务对当前组织内合格上级为 true")
    void reviewEligibilityTrueForEligiblePendingReviewer() {
        long taskId = createTask(员工, createRequest("投影待审", at(1), at(5))).task().id();

        assertTrue(fixture.service.detail(队长, taskId).reviewEligible());
    }

    @Test
    @DisplayName("详情投影：本人不能审核自己的任务")
    void reviewEligibilityFalseForCreator() {
        long taskId = createTask(员工, createRequest("本人待审", at(1), at(5))).task().id();

        assertFalse(fixture.service.detail(员工, taskId).reviewEligible());
        ApiException ex = assertThrows(ApiException.class,
                () -> fixture.service.review(员工, taskId,
                        com.pandora.server.requests.TaskReviewRequest.ReviewDecision.ACCEPT));
        assertEquals(ErrorCode.FORBIDDEN, ex.getCode());
    }

    @Test
    @DisplayName("详情投影：进行中、已驳回、已关闭均为 false")
    void reviewEligibilityFalseForNonReviewableStates() {
        long ongoing = createTask(员工, createRequest("进行中投影", at(1), at(5))).task().id();
        fixture.service.review(队长, ongoing,
                com.pandora.server.requests.TaskReviewRequest.ReviewDecision.ACCEPT);
        assertFalse(fixture.service.detail(队长, ongoing).reviewEligible());

        long rejected = createTask(员工, createRequest("驳回投影", at(1), at(6))).task().id();
        fixture.service.review(队长, rejected,
                com.pandora.server.requests.TaskReviewRequest.ReviewDecision.REJECT);
        assertFalse(fixture.service.detail(队长, rejected).reviewEligible());

        long closed = createTask(员工, createRequest("关闭投影", at(1), at(7))).task().id();
        fixture.service.review(队长, closed,
                com.pandora.server.requests.TaskReviewRequest.ReviewDecision.ACCEPT);
        fixture.service.terminate(员工, closed);
        fixture.service.review(队长, closed,
                com.pandora.server.requests.TaskReviewRequest.ReviewDecision.ACCEPT);
        assertEquals(TaskStatus.CLOSED, fixture.service.detail(员工, closed).status());
        assertFalse(fixture.service.detail(队长, closed).reviewEligible());
    }

    @Test
    @DisplayName("详情投影：待关闭任务对合格上级为 true")
    void reviewEligibilityTrueForEligibleClosureReviewer() {
        long taskId = createTask(员工, createRequest("待关闭投影", at(1), at(5))).task().id();
        fixture.service.review(队长, taskId,
                com.pandora.server.requests.TaskReviewRequest.ReviewDecision.ACCEPT);
        fixture.service.terminate(员工, taskId);

        assertEquals(TaskStatus.TO_BE_CLOSED, fixture.service.detail(员工, taskId).status());
        assertTrue(fixture.service.detail(队长, taskId).reviewEligible());
    }

    @Test
    @DisplayName("详情投影：有关联但组织范围拒绝的查看者为 false")
    void reviewEligibilityFalseForAssociatedButDeniedReviewer() {
        long taskId = createTask(员工,
                createRequest("关联但越权", "详情", at(1), at(5), List.of(队长))).task().id();
        person(600L, Role.TEAM_LEAD, true, 10, 20);
        fixture.orgFacts.team(20, 10, 600L, true);
        person(队长, Role.EMPLOYEE, true, 10, 20);

        assertFalse(fixture.service.detail(队长, taskId).reviewEligible());
    }

    @Test
    @DisplayName("详情投影：同级或更高创建者不授予审核")
    void reviewEligibilityFalseForPeerOrHigherCreator() {
        long peer = 6L;
        person(peer, Role.EMPLOYEE, true, 10, 20);
        long peerTask = createTask(员工,
                createRequest("同级创建", "详情", at(1), at(5), List.of(peer))).task().id();
        assertFalse(fixture.service.detail(peer, peerTask).reviewEligible());

        long higherTask = createTask(老总,
                createRequest("更高创建", "详情", at(1), at(6), List.of(员工))).task().id();
        assertFalse(fixture.service.detail(员工, higherTask).reviewEligible());
    }

    @Test
    @DisplayName("详情投影：职位变化后重新计算，不复用旧结果")
    void reviewEligibilityRecomputesAfterRoleChange() {
        long taskId = createTask(员工,
                createRequest("实时投影", "详情", at(1), at(5), List.of(队长))).task().id();
        assertTrue(fixture.service.detail(队长, taskId).reviewEligible());

        person(600L, Role.TEAM_LEAD, true, 10, 20);
        fixture.orgFacts.team(20, 10, 600L, true);
        person(队长, Role.EMPLOYEE, true, 10, 20);

        assertFalse(fixture.service.detail(队长, taskId).reviewEligible());
    }

    @Test
    @DisplayName("详情投影：为 false 时直接审核仍被服务端拒绝")
    void reviewEligibilityDoesNotBypassReviewAuthorization() {
        long taskId = createTask(员工,
                createRequest("投影不授权", "详情", at(1), at(5), List.of(队长))).task().id();
        person(600L, Role.TEAM_LEAD, true, 10, 20);
        fixture.orgFacts.team(20, 10, 600L, true);
        person(队长, Role.EMPLOYEE, true, 10, 20);
        assertFalse(fixture.service.detail(队长, taskId).reviewEligible());

        ApiException ex = assertThrows(ApiException.class,
                () -> fixture.service.review(队长, taskId,
                        com.pandora.server.requests.TaskReviewRequest.ReviewDecision.ACCEPT));
        assertEquals(ErrorCode.FORBIDDEN, ex.getCode());
    }
}
